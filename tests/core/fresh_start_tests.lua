-- Decision 122: a fresh start keeping the Lists. The guild master asks, the guild's sign-offs agree, and the Log
-- before it goes from every copy, while every List Set, List, Position, Player and alt stays, with the settings,
-- Loot lists and the last year's attendance, so missed weeks, away Guests, Shuffle and the tidying tasks read as
-- before. Real files, no mock client.
local core = require("cf_core")
local ns = core.load()
local E, C = ns.Engine, ns.Codec

local WEEK = 604800
local T0 = 20 * WEEK + 7200
local GM, BRAM, CORA = "Thalos Brightward", "Bram Oakhart", "Cora Vale"
local NAMES = { "A", "B", "C", "D", "E", "F" }
local function pid(G, n) return E.PlayerOfChar(G, n) end
local function weapon(G, sid) return E.ListByName(G, sid, "Weapon") end
local function copyOf(e)
	local c = {}
	for k, v in pairs(e) do c[k] = v end
	return c
end

-- A guild with history: weekly Raids with an Award each, a Guest, an alt, a note, a missed streak, an archived
-- List Set and one deleted for good
local function history(weeks)
	local G, ctx, sid = core.guild(ns, NAMES, GM, T0)
	ctx.rank = 0
	local function at(t) ctx.now = t; return ctx end
	assert(E.Link(G, at(T0 + 10), pid(G, "A"), "Aalt", "MAGE"))
	assert(E.SetNote(G, at(T0 + 20), pid(G, "B"), "tank"))
	local other = assert(E.CreateSet(G, at(T0 + 30), "Old Hall", { id = 2, name = "Old Hall" }, nil, { { name = "A" }, { name = "Z" } }, "paste")).set.id
	assert(E.DeleteSet(G, at(T0 + 40), other))
	local gone = assert(E.CreateSet(G, at(T0 + 50), "Gone Hall", { id = 3, name = "Gone Hall" }, nil, { { name = "Q" } }, "paste")).set.id
	assert(E.DeleteSet(G, at(T0 + 60), gone))
	G.listSets[gone].gone = { t = T0 + 70 } -- as a signed-off Delete for good leaves it (decision 114)
	local guest
	for w = 1, weeks do
		local t = T0 + w * WEEK
		local rid = assert(E.StartRaid(G, at(t), sid, { id = 1, name = "Barrow Deeps" })).raid
		if w == weeks - 6 then
			assert(E.RollIn(G, at(t + 5), sid, { name = "Gus", class = "ROGUE", guest = true }, "n" .. w, rid, "P"))
			guest = pid(G, "Gus")
		end
		-- E misses the last four weeks; the rest come
		local st = {}
		for _, n in ipairs(NAMES) do st[pid(G, n)] = (n == "E" and w > weeks - 4) and "A" or "P" end
		assert(E.SetStatus(G, at(t + 10), rid, st))
		local items = { { id = 100 + w, name = "Item" .. w, class = 2, sub = 7 } }
		assert(E.AddLoot(G, at(t + 20), rid, { name = "Wightlord Vexx" }, items))
		local up = E.UpNow(G, rid)
		local winner = NAMES[(w % #NAMES) + 1]
		if not (winner == "E" and w > weeks - 4) then
			assert(E.Award(G, at(t + 30), rid, up.key, weapon(G, sid), pid(G, winner), { pid(G, winner) }, nil))
		end
		assert(E.EndRaid(G, at(t + 3600), rid))
	end
	return G, ctx, sid, guest
end

-- Everything a player sees, as text: List Sets, Lists, Positions, members and when each joined, Players, alts, notes,
-- Guests, the settings, missed weeks, away Guests, Shuffle, last Raids and the tidying tasks
local function state(G, now)
	local out = {}
	local function add(s) out[#out + 1] = s end
	local cur = E.Week(now, G.anchor)
	local sids = {}
	for sid in pairs(G.listSets) do sids[#sids + 1] = sid end
	table.sort(sids)
	for _, sid in ipairs(sids) do
		local s = G.listSets[sid]
		-- one deleted for good is out of sight already, and a fresh start doesn't carry it
		if not s.gone then
			add(("set %s %s deleted=%s gone=%s last=%s"):format(sid, s.name, tostring(s.deleted ~= nil), tostring(s.gone ~= nil), tostring(E.LastRaidOf(G, sid))))
			for _, lid in ipairs(s.lists) do
				local l = G.lists[lid]
				add(("  list %s %s: %s shuffle=%s"):format(lid, l.name, table.concat(l.order, ","), tostring((E.CanShuffle(G, lid)))))
			end
			local pids = {}
			for p in pairs(s.members) do pids[#pids + 1] = p end
			table.sort(pids)
			for _, p in ipairs(pids) do add(("  member %s t=%s missed=%s"):format(p, tostring(s.members[p].t), tostring((E.Missed(G, sid, p, cur))))) end
			add("  guests off: " .. table.concat(E.GuestsToRemove(G, sid, cur), ","))
		end
	end
	local pids = {}
	for p in pairs(G.players) do pids[#pids + 1] = p end
	table.sort(pids)
	for _, p in ipairs(pids) do
		local pl = G.players[p]
		local keys = {}
		for k, c in pairs(pl.chars) do keys[#keys + 1] = k .. "=" .. tostring(c.class) end
		table.sort(keys)
		add(("player %s main=%s note=%s guest=%s chars=%s name=%s"):format(p, tostring(pl.main), pl.note, tostring(pl.guest), table.concat(keys, ","), E.PlayerName(G, p)))
	end
	local keys = {}
	for k, p in pairs(G.charIndex) do keys[#keys + 1] = k .. ">" .. p end
	table.sort(keys)
	add("chars " .. table.concat(keys, ","))
	add("settings " .. C.ToJSON(G.settings))
	add("lc " .. C.ToJSON(G.lcItems) .. " rules " .. C.ToJSON(G.lootRules))
	for _, f in ipairs(E.FinishedSets(G, now)) do add(("finished %s by %s %s %d"):format(f.sid, f.by, f.why, f.n)) end
	return table.concat(out, "\n")
end
local function diff(a, b)
	local x, y = {}, {}
	for l in a:gmatch("[^\n]+") do x[#x + 1] = l end
	for l in b:gmatch("[^\n]+") do y[#y + 1] = l end
	for i = 1, math.max(#x, #y) do if x[i] ~= y[i] then return ("line %d: %s | %s"):format(i, tostring(x[i]), tostring(y[i])) end end
	return "same"
end

-- ---------------------------------------------------------------- at one sign-off: the guild master's alone
do
	local G, ctx, sid, guest = history(12)
	assert(E.ChangeSetting(G, { me = GM, now = T0 + 13 * WEEK, rank = 0 }, "signoffs", 1))
	assert(E.ChangeSetting(G, { me = GM, now = T0 + 13 * WEEK + 1, rank = 0 }, "guestWeeks", 2))
	assert(E.MarkLC(G, { me = GM, now = T0 + 13 * WEEK + 2 }, { id = 77, name = "Heart" }, true, false))
	local now = T0 + 13 * WEEK + 100
	local before = state(G, now)
	check(before:find("missed=4", 1, true) and before:find("guests off: " .. guest, 1, true), "the history has a missed streak and an away Guest")
	local n = #G.log
	local size = #C.ToJSON(G.log)
	check(E.AskFreshStart(G, { me = BRAM, now = now, rank = 1 }) == nil, "only the guild master asks")
	local so = assert(E.AskFreshStart(G, { me = GM, now = now, rank = 0 }))
	check(so.k == "start-over" and so.mode == "keep" and E.ValidStartOver(so) and so.v == E.ENTRY_V, "at 1, the ask is followed at once by the fresh start")
	check(#G.log == 1 and G.log[1] == so and G.era and G.era.id == so.id and G.era.mode == "keep", "the Log before it is gone: " .. #G.log .. " entries, from " .. n)
	local after = state(G, now)
	check(after == before, "every List Set, List, Position, Player, alt and setting reads as before: " .. diff(before, after))
	check(#C.ToJSON(G.log) < size, ("the saved Log is smaller: %d bytes from %d"):format(#C.ToJSON(G.log), size))
	check(C.Describe(G, so):find("CrownFall trimmed the Log, signed off by " .. GM, 1, true), "the Log says so: " .. C.Describe(G, so))

	-- a copy with nothing gets the same from the one entry; one with the old Log drops it and gets the same
	local H = E.NewGuild()
	H.anchor = G.anchor
	E.Rebuild(H, now)
	check(E.Judge(H, copyOf(so), GM, function() return true end, now, nil, function() return 0 end, CORA) == "apply", "a new copy takes it")
	E.Add(H, copyOf(so), now)
	check(state(H, now) == before, "a new copy reads the same: " .. diff(before, state(H, now)))
	local O = history(12)
	assert(E.ChangeSetting(O, { me = GM, now = T0 + 13 * WEEK, rank = 0 }, "signoffs", 1))
	E.Add(O, copyOf(so), now)
	check(#O.log == 1 and state(O, now) == before, "a copy with the old Log drops it and reads the same: " .. diff(before, state(O, now)))
	E.Rebuild(O, now)
	check(state(O, now) == before, "and after a rebuild")

	-- life goes on: the next entry on a List names the fresh start before it
	local rid = assert(E.StartRaid(G, { me = GM, now = now + WEEK }, sid, { id = 1, name = "Barrow Deeps" })).raid
	local st = {}
	for _, nm in ipairs(NAMES) do st[pid(G, nm)] = "P" end
	assert(E.SetStatus(G, { me = GM, now = now + WEEK + 10 }, rid, st))
	assert(E.AddLoot(G, { me = GM, now = now + WEEK + 20 }, rid, { name = "Wightlord Vexx" }, { { id = 999, name = "New", class = 2, sub = 7 } }))
	local up = E.UpNow(G, rid)
	local top = G.lists[weapon(G, sid)].order[1]
	local aw = assert(E.Award(G, { me = GM, now = now + WEEK + 30 }, rid, up.key, weapon(G, sid), top, { top }, nil))
	check(aw.prev[weapon(G, sid)] == so.id and #E.MissingPrev(H, aw) == 0, "an Award after it names it as the one before")
	E.Add(H, copyOf(aw), now + WEEK + 40)
	check(H.lists[weapon(H, sid)].order[#H.lists[weapon(H, sid)].order] == top, "and moves the winner to the bottom on every copy")
	-- an entry from an officer's copy that hadn't heard of it yet, after it in time: its List's entry before it is gone,
	-- and it applies on top of the fresh start rather than waiting for ever
	local late = copyOf(aw)
	late.id, late.rec, late.t, late.s = "Cora Vale@" .. (now + 50) .. ".9", CORA, now + 50, 9
	late.prev = { [weapon(G, sid)] = G.log[1].asks[1].id }
	late.raid, late.key = nil, nil
	late.k = "move"
	check(#E.MissingPrev(H, late) == 0, "an entry before the start stands in for its List's earlier one")
	local older = copyOf(late)
	older.id, older.t = "Cora Vale@" .. (now - 50) .. ".8", now - 50
	local v = E.Judge(H, older, CORA, function() return true end, now + WEEK + 60, nil, function() return 1 end, GM)
	check(v == "refuse", "one from before it is refused: " .. tostring(v))
	check(not E.CanUndo(G, G.log[1].asks[1].id, { me = GM, now = now + WEEK + 70 }), "and nothing before it can be undone")
end

-- ---------------------------------------------------------------- at three: asked, then signed off
do
	local G, ctx, sid = history(3)
	local now = T0 + 4 * WEEK
	local before = state(G, now)
	local ask = assert(E.AskFreshStart(G, { me = GM, now = now, rank = 0 }))
	check(ask.k == "ask" and ask.what == "fresh-start" and ask.n and ask.n > 0, "at 3, an ask")
	check(C.Describe(G, ask):find("asked to trim the Log", 1, true) and C.Describe(G, ask):find("3 officers need to sign off, including the one who asked.", 1, true), "the Log says what it keeps and what it takes: " .. C.Describe(G, ask))
	check(select(2, E.AskStartOver(G, { me = GM, now = now + 1, rank = 0 }, "Guild")) == "already-asked", "one way of starting again at a time")
	check(select(2, E.AskFreshStart(G, { me = GM, now = now + 1, rank = 0 })) == "already-asked", "and one ask")
	local s1 = assert(E.SignAsk(G, { me = BRAM, now = now + 2 }, ask.id))
	check(s1.k == "sign" and C.Describe(G, s1):find("signed off on trimming the Log (2 of 3)", 1, true), "a sign-off: " .. C.Describe(G, s1))
	local so = assert(E.SignAsk(G, { me = CORA, now = now + 3 }, ask.id))
	check(so.k == "start-over" and so.mode == "keep" and #so.asks == 2 and E.ValidStartOver(so), "the third is the fresh start, carrying the ask and the sign-off")
	check(state(G, now + 3) == before, "the same Lists: " .. diff(before, state(G, now + 3)))
	-- a fresh start that says it keeps the Lists needs a fresh start's ask, and the other way round
	local wrong = copyOf(so); wrong.mode = nil
	check(not E.ValidStartOver(wrong), "a Start over carrying a fresh start's ask isn't valid")
	local odd = copyOf(so); odd.mode = "most"
	check(not E.ValidStartOver(odd), "nor is one with a mode it doesn't know")
	local H = history(3)
	local real = E.Judge(H, copyOf(so), CORA, function() return true end, now + 10, nil, function(n) return n == GM and 0 or 1 end, "Dren Ashfall")
	check(real == "hold", "a copy without Bram's sign-off waits for it: " .. tostring(real))
end

-- ---------------------------------------------------------------- a year's attendance, and each List Set's last Raid
do
	local G, ctx, sid = history(60)
	local now = T0 + 61 * WEEK
	assert(E.ChangeSetting(G, { me = GM, now = now - 10, rank = 0 }, "signoffs", 1))
	local before = state(G, now)
	local raids = 0
	for _ in pairs(G.raids) do raids = raids + 1 end
	local so = assert(E.AskFreshStart(G, { me = GM, now = now, rank = 0 }))
	local kept = 0
	for _, r in pairs(G.raids) do
		kept = kept + 1
		check(r.ended and r.kept and not E.IsRunning(G, r.id, now), "a kept Raid has ended")
	end
	check(raids == 60 and kept == E.KEEP_WEEKS, ("the last %d weeks' Raids are kept: %d of %d"):format(E.KEEP_WEEKS, kept, raids))
	check(state(G, now) == before, "missed weeks and the rest read the same: " .. diff(before, state(G, now)))
	-- exported and imported into a new copy, it's the same again
	local str = C.Export(G, "Guild-Forever", GM, now)
	local data = C.Import(str)
	local H = E.NewGuild()
	H.anchor = G.anchor
	E.Rebuild(H, now)
	for _, e in ipairs(data.log) do E.Add(H, e, now) end
	check(state(H, now) == before, "a backup string made after it brings back the same")
end
