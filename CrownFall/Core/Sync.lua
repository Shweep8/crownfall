-- CrownFall Sync: Log entries over the guild addon channel, catch-up from any copy, fingerprints heard from officers
-- (decision 48), and calls for bids with their answers over the group's addon channel (raid, or party for a group of
-- five), whispers to Present Players outside the group (decisions 46, 52). Nothing goes out in combat, a boss fight or
-- while the game refuses addon messages: it waits for the next chance (decision 32). Raiders carry, never record.
local ADDON, ns = ...
local L, E, C = ns.L, ns.Engine, ns.Codec
ns.loaded.Sync = true
local Sync = {}
ns.Sync = Sync

local AceComm = LibStub and LibStub("AceComm-3.0", true)
if AceComm then AceComm:Embed(Sync) end

local outbox = {}
Sync.peers = {}      -- [key] = version, for anyone heard from (who has CrownFall)
Sync.copies = {}     -- [key] = what an officer's copy said in its last hello: { name, n, lastT, top, at }
Sync.heard = {}      -- [key] = anyone's last hello: { name, era = the Start over it named, sf, n, lastT, officer, at }
Sync.status = "idle"

-- ---------------------------------------------------------------- the messages sent and received (decision 202)

-- For finding out where a change or an answer got stuck: the last MESSAGES of them, in memory only and never what they
-- say. /cf messages shows each in chat as it comes and goes, /cf messages copy the list, and so does Settings' Export tab
Sync.MESSAGES = 300
Sync.watching = false -- each one is shown in chat too
local traffic = {}
local KIND = {
	H = L["hello"], Q = L["request for missing changes"], R = L["request for certain changes"], S = L["offer to send"], J = L["offer to help send"], E = L["missing changes"],
	Y = L["request to confirm"], O = L["confirmation"], V = L["CrownFall version"],
	C = L["call for bids"], K = L["got the call"], A = L["Need or Pass"], B = L["Need or Pass, passed on"], P = L["Need, added by the Loot Master"],
	X = L["call closed"], Z = L["call reset"], W = L["call waits for combat"], U = L["call goes on after combat"],
}
local CHANNEL = { GUILD = L["the guild"], RAID = L["the raid"], PARTY = L["the party"] }

local function rowText(r)
	local time = date and date("%H:%M:%S", r.t) or ns.Clock(r.t)
	local who = r.out and (CHANNEL[r.channel] or r.who or "?") or r.who
	local more = {}
	if r.n then more[#more + 1] = C.Entries(r.n) end
	if r.pieces > 1 then more[#more + 1] = string.format(L["%d messages"], r.pieces) end
	if r.took >= 1 then more[#more + 1] = string.format(L["took %d s"], math.floor(r.took + 0.5)) end
	if r.held then more[#more + 1] = L["held back"] end
	if not r.out and r.channel == "WHISPER" then more[#more + 1] = L["by whisper"] end
	if r.bad then more[#more + 1] = L["couldn't be read"] end
	-- (AceComm says only that it was, a catch-up's pieces say the game's code too)
	if r.result then more[#more + 1] = type(r.result) == "number" and string.format(L["refused by the game, code %d"], r.result) or L["refused by the game"] end
	return string.format(r.out and L["%s to %s: %s"] or L["%s from %s: %s"], time, who, r.what)
		.. (#more > 0 and ", " .. table.concat(more, ", ") or "")
end
local function keep(r)
	traffic[#traffic + 1] = r
	if #traffic > Sync.MESSAGES + 50 then
		local new = {}
		for i = #traffic - Sync.MESSAGES + 1, #traffic do new[#new + 1] = traffic[i] end
		traffic = new
	end
end
local function show(r) if Sync.watching then ns.Print(rowText(r)) end end
local function whatIs(text)
	local kind = text and text:sub(1, 1) or "?"
	if kind == "E" and text:sub(1, 4) == "E|-|" then return L["new change"] end
	return KIND[kind] or kind
end
local PIECE = 254 -- what AceComm puts in each message of a longer one
local function pieceCount(text) return #text <= 255 and 1 or math.ceil(#text / PIECE) end

-- One of mine went out, or was refused (result: the game's code)
function Sync.NoteSent(m, text, result)
	local r = { t = ns.Now(), out = true, channel = m[2], who = m[3], what = not text and m.answer and KIND.E or whatIs(text), n = m.n,
		pieces = text and pieceCount(text) or 1, took = GetTime() - (m.at or GetTime()), held = m.held, result = result }
	m.held = nil
	keep(r); show(r)
end
-- One came in: kept before it's read, shown after (what it held is known then)
local function noteGot(sender, channel, text, began)
	local r = { t = ns.Now(), channel = channel, who = sender, what = whatIs(text), pieces = pieceCount(text), took = GetTime() - began }
	keep(r)
	return r
end
-- The list as text, oldest first
function Sync.MessagesText()
	local out = { "CrownFall " .. ns.VERSION .. ", " .. ns.Day(ns.Now()) }
	for i = math.max(1, #traffic - Sync.MESSAGES + 1), #traffic do out[#out + 1] = rowText(traffic[i]) end
	return table.concat(out, "\n"), #out - 1
end

-- ---------------------------------------------------------------- sending

local RESULT = Enum and Enum.SendAddonMessageResult or {}
local LOCKDOWN = RESULT.AddOnMessageLockdown or 11
local NOT_IN_GROUP = RESULT.NotInGroup or 5
Sync.TRIES = 3 -- a refused message is tried this many times in all

-- Did the game refuse it? The bundled AceComm passes on only sent or not (true or false) where the game gives a code;
-- another addon's copy of AceComm may pass the code itself. Either way a refusal is noticed (the self-audit's B4).
local function refused(result)
	return result ~= nil and result ~= true and result ~= 0 and result ~= RESULT.Success
end

-- A message over 255 bytes goes in pieces, which AceComm puts back together by sender and channel alone: two at once
-- from one copy mix, and nobody can read either. An officer's copy that was sending someone a catch-up spoiled that
-- officer's own changes that way, for minutes. So on the guild channel one long message goes at a time and the rest
-- wait here, a change recorded just now ahead of a catch-up (decision 198).
local long, longNow, longAt = {}, nil, 0
Sync.LONG_STUCK = 60 -- the game said nothing about its pieces for this long: the next one goes

-- The game takes about BURST messages from an addon at once and then about one a second, over every channel together.
-- What's over that is tried again, a catch-up before anything else, so a copy sending one held its player's own Need
-- back until all of it was through. So this copy keeps count of the room that's left, and sends a catch-up a piece at a
-- time, only while KEEP_FREE more would fit: those are for calls, answers and Awards (decision 199).
Sync.BURST, Sync.REFILL, Sync.KEEP_FREE = 10, 0.9, 4
Sync.HELD_BACK = 0.5 -- seconds: a message that took longer than this found no room
local room, roomAt = 0, GetTime and GetTime() or 0
function Sync.Room()
	local now = GetTime()
	room, roomAt = math.min(Sync.BURST, room + (now - roomAt) * Sync.REFILL), now
	return room
end
local function spend(n) room = Sync.Room() - n end
-- it went out: at once, or did the game (or another addon's messages) hold it back?
local function onTime(m, since)
	if GetTime() - since <= Sync.HELD_BACK then return true end
	room, m.held = math.min(Sync.Room(), 0), true
	return false
end

local sendNow, step
local function nextLong()
	if longNow or #long == 0 or not ns.CanSend() then return end
	sendNow(table.remove(long, 1))
end
-- What's live waits ahead of what this copy asks, and that ahead of what it sends someone who's behind. again: it had
-- begun, so it goes in front of the others of its kind
local function rank(m) return m[4] ~= "BULK" and 1 or not m.answer and 2 or 3 end
local function queue(m, again)
	local at, mine = 1, rank(m)
	while long[at] and (rank(long[at]) < mine or not again and rank(long[at]) == mine) do at = at + 1 end
	table.insert(long, at, m)
end
-- All of it went out
local function delivered(m, text)
	ns.Check("addon message " .. tostring(m[2]), true)
	Sync.lockdown = false
	Sync.NoteSent(m, text)
	if m.sent then m.sent() end
	-- a call that waited has gone out: the people it asks can answer after all
	local call = Sync.call
	if m.call and call and call.id == m.call and call.unreachable then call.unreachable = nil; ns.Signal("Call") end
end

local function stepIn(m, secs)
	if m.timer then return end
	m.timer = true
	ns.After(secs, function() m.timer = nil; step(m) end)
end
-- The next piece of the catch-up on its way (longNow, with its text and how far it is)
step = function(m)
	if longNow ~= m or m.flying then return end
	longAt = GetTime()
	-- in a fight it stops where it is; the check every second goes on with it
	if not ns.CanSend() then return end
	-- a change recorded just now goes first, unless this is nearly through: it would mix with it, so this begins again
	if long[1] and long[1][4] ~= "BULK" and (m.pos == 1 or #m.text - m.pos >= 3 * PIECE) then
		longNow, m.text, m.pos = nil, nil, nil
		queue(m, true)
		return nextLong()
	end
	local short = Sync.KEEP_FREE + 1 - Sync.Room()
	if short > 0 then return stepIn(m, short / Sync.REFILL + 0.01) end
	local size, from = #m.text, m.pos
	local whole = size <= 255
	local to = whole and size or math.min(from + PIECE - 1, size)
	local mark = whole and "" or from == 1 and "\001" or to == size and "\003" or "\002"
	local at = GetTime()
	m.flying = true
	spend(1)
	ChatThrottleLib:SendAddonMessage("BULK", ns.PREFIX, mark .. m.text:sub(from, to), m[2], m[3], ns.PREFIX, function(_, ok, result)
		m.flying = nil
		if longNow ~= m then return end
		longAt = GetTime()
		onTime(m, at)
		if not ok then
			longNow, m.text, m.pos = nil, nil, nil
			ns.After(0, nextLong)
			return Sync.Refused(m, result)
		end
		if to < size then m.pos = to + 1; return step(m) end
		local text = m.text
		-- the next long one goes on the next frame, so a long catch-up is packed a part at a time
		longNow, m.text, m.pos = nil, nil, nil
		ns.After(0, nextLong)
		delivered(m, text)
	end)
end

sendNow = function(m)
	if not Sync.SendCommMessage then return false end
	local pieces = m[2] == "GUILD" and (m.long or m[1] and #m[1] > 255)
	if pieces and longNow then
		queue(m)
		if longNow.text then step(longNow) end
		return true
	end
	local text = m.build and m.build(m) or m[1]
	-- nothing left to say (another copy sent it meanwhile)
	if not text then
		if m.sent then m.sent() end
		if pieces then ns.After(0, nextLong) end
		return true
	end
	if pieces then
		longNow, longAt = m, GetTime()
		if m[4] == "BULK" and ChatThrottleLib then
			m.text, m.pos = text, 1
			step(m)
			return true
		end
	end
	local told, at, first = false, GetTime(), true
	spend(pieceCount(text))
	Sync:SendCommMessage(ns.PREFIX, text, m[2], m[3], m[4] or "NORMAL", function(_, sent, total, result)
		if longNow == m then
			longAt = GetTime()
			-- the last piece is through, or refused: the next long one, on the next frame
			if sent >= total then longNow = nil; ns.After(0, nextLong) end
		end
		local ok = onTime(m, at)
		-- a call, an answer, an Award: did its first piece go at once?
		if first and m[4] == "ALERT" and not refused(result) then
			ns.Check("live message went at once", ok, not ok and string.format("%.1f s", GetTime() - at) or nil)
		end
		first, at = false, GetTime()
		if told then return end
		if refused(result) then
			told = true
			Sync.Refused(m, result)
		elseif sent == total then
			told = true
			delivered(m, text)
		end
	end)
	return true
end
-- The game refused a message: it waits in the outbox and is tried again (at most Sync.TRIES times in all); a call for
-- bids that didn't go out shows everyone it asks under Couldn't reach until it does (decision 73)
function Sync.Refused(m, result)
	ns.Check("addon message " .. tostring(m[2]), false, result)
	if m[2] ~= "WHISPER" then Sync.lockdown = true end
	local call = Sync.call
	if m.call and call and call.id == m.call and call.open then call.unreachable = true; ns.Signal("Call") end
	Sync.NoteSent(m, m[1], type(result) == "number" and result or true)
	if result == NOT_IN_GROUP then
		if m.lost then m.lost() end
		return
	end
	m.tries = (m.tries or 1) + 1
	if m.tries <= Sync.TRIES then
		m.due = GetTime() + Sync.RETRY_AFTER
		outbox[#outbox + 1] = m
		Sync.status = "waiting"
	else
		ns.Check("addon message given up", false, m[2])
		if m.lost then m.lost() end
	end
	ns.Signal("Sync")
end

-- Queue a message; it goes out as soon as the game allows. opts: { call = call ID (a call for bids), build = a
-- function that makes the text when it goes out, long = it's in pieces whatever build makes, answer = part of a
-- catch-up, sent = called once it has gone out, lost = called when it never will, n = how many entries it holds }
function Sync.Send(text, channel, target, prio, opts)
	if not channel then return end
	local m = { text, channel, target, prio, at = GetTime() }
	if opts then
		m.call, m.build, m.long, m.answer = opts.call, opts.build, opts.long, opts.answer
		m.sent, m.lost, m.n = opts.sent, opts.lost, opts.n
	end
	if ns.CanSend() and #outbox == 0 then
		sendNow(m)
	else
		outbox[#outbox + 1] = m
		Sync.status = "waiting"
	end
end

-- A refused message is tried again this many seconds later (the check every second would use up its tries at once);
-- what was queued after it waits behind it, in order (decision 156)
Sync.RETRY_AFTER = 5

function Sync.Flush()
	if longNow and longNow.text then step(longNow) end
	if longNow and GetTime() - longAt > Sync.LONG_STUCK then
		local lost = longNow.lost
		longNow = nil
		if lost then lost() end
	end
	nextLong()
	if #outbox == 0 or not ns.CanSend() then return end
	local list = outbox
	outbox = {}
	local now = GetTime()
	for i, m in ipairs(list) do
		if m.due and m.due > now then
			for j = i, #list do outbox[#outbox + 1] = list[j] end
			break
		end
		local call = Sync.call
		-- calls for a group you've left don't go out late, nor a call that has closed since
		if m[2] ~= "PARTY" and m[2] ~= "RAID" or ns.Raid.Channel() == m[2] then
			if not m.call or (call and call.id == m.call and call.open) then sendNow(m) end
		end
	end
	if #outbox == 0 then Sync.status = "idle" end
	-- the screen is told only when something went (the check runs every second while one waits)
	if #outbox ~= #list then ns.Signal("Sync") end
end

function Sync.Waiting() return #outbox end

-- What waited goes out as soon as a fight ends; the check every second (Login) catches what the game still held back
-- then, and anything that came in behind a message waiting to go again (decision 156)
ns.On("PLAYER_REGEN_ENABLED", function() ns.After(0.1, Sync.Flush) end)
ns.On("ADDON_RESTRICTION_STATE_CHANGED", function() Sync.lockdown = false; ns.After(0.1, Sync.Flush) end)
ns.On("ENCOUNTER_END", function() ns.After(0.5, Sync.Flush) end)
Sync.FLUSH_EVERY = 1

-- ---------------------------------------------------------------- the guild channel: entries, hello, catch-up

local function guildOK() return IsInGuild and IsInGuild() and ns.Guild() ~= nil end

-- A new entry recorded here goes to every copy in the guild
ns.Listen("Entry", function(e, mine)
	if not (e and mine and guildOK()) then return end
	Sync.Send(C.Pack("E", "-") .. "|" .. C.PackEntries({ e }), "GUILD", nil, "ALERT", { n = 1 })
	Sync.Announce()
end)

-- Hello: my version, how many entries, the newest time, and (officers) a short fingerprint of the newest entries
-- ask = true asks every officer's copy to say hello back, so Settings can show whether each has the same Log
local function sayHello(ask)
	local G = ns.Guild()
	if not G then return end
	local last = G.log[#G.log]
	local officer = ns.AmOfficer()
	local heads = officer and table.concat(E.Heads(G, 8), ",") or ""
	-- the Start over this copy's Log begins with, if any (decision 114): copies on different ones don't compare counts
	local era = G.era and G.era.id or ""
	-- my newest entry: my word for it, and through each entry's own one before it, for every one I made (decision 123)
	local mine = officer and G.mine and G.mine[ns.Me()] or ""
	-- that Start over's fingerprint, so this is this copy's word for that very one (decision 196)
	local start = E.StartOf(G)
	local sf = start and start.h and start.h:sub(1, 12) or ""
	Sync.Send(C.Pack("H", ns.VERSION, #G.log, last and last.t or 0, heads, ask and "?" or "", era, mine, sf), "GUILD", nil, "BULK")
end
-- In a fight nothing goes out, and everyone who logs in behind gives each copy a reason to say hello: this copy says one
-- once it's over, a moment apart from the others', and a raider's keeps quiet when an officer's has just said it all
-- (decision 198)
local helloDue
function Sync.Hello(ask)
	if not guildOK() then return end
	if ns.CanSend() then return sayHello(ask) end
	if helloDue then helloDue.ask = helloDue.ask or ask; return end
	helloDue = { ask = ask }
	local try
	try = function()
		if not helloDue then return end
		if not ns.CanSend() then return ns.After(1 + math.random() * 4, try) end
		local h = helloDue
		helloDue = nil
		if not h.ask and not ns.AmOfficer() and Sync.officerHelloAt and GetTime() - Sync.officerHelloAt < 10 then return end
		if guildOK() then sayHello(h.ask) end
	end
	ns.After(1 + math.random() * 4, try)
end

-- The governor (decision 156): this copy asks the others (the footer's refresh button, /cf sync, Settings' Check
-- again) at most once in ASK_EVERY seconds, its own catch-up asks included; each copy takes one ask from a person in
-- ANSWER_EVERY seconds, a little under, so a fair ask is never passed over and a copy asking more often (a macro, a
-- changed CrownFall) gets no more answers.
Sync.ASK_EVERY = 30
Sync.ANSWER_EVERY = 25

-- Seconds until this copy may ask again (0: now)
function Sync.AskWait()
	local last = math.max(Sync.requested or -1e9, Sync.checked or -1e9)
	return math.max(0, math.ceil(Sync.ASK_EVERY - (GetTime() - last)))
end

-- Ask the other copies now: every officer's says hello (so Settings and the footer compare), and whatever this copy
-- is missing comes. Returns true, or false and why: "fight", "guild" or the seconds to wait.
function Sync.AskNow()
	if ns.InFight() then return false, "fight" end
	if not guildOK() then return false, "guild" end
	local wait = Sync.AskWait()
	if wait > 0 then return false, wait end
	-- still behind though this copy asked from its usual time: what's missing is older, so ask for everything
	local wide = Sync.Standing() == "behind"
	Sync.checked = GetTime()
	Sync.requested = nil
	Sync.comingAt = nil
	Sync.Hello(true)
	Sync.RequestMore(wide, 120)
	return true
end
-- Ask for what's missing; wide: for everything when this copy has asked from its usual time this session, so what's
-- missing is older. Not twice in `every` seconds (600), nor more than WIDE_MOST times with nothing to show for it: on a
-- long Log the question alone is long.
Sync.WIDE_MOST = 5
function Sync.RequestMore(wide, every)
	wide = wide and Sync.askedSince and Sync.askedSince > 0 and not (Sync.wideAt and GetTime() - Sync.wideAt < (every or 600))
		and (every or (Sync.wideN or 0) < Sync.WIDE_MOST)
	if not Sync.Request(wide and 0 or nil) then return false end
	if wide then Sync.wideAt, Sync.wideN = GetTime(), (Sync.wideN or 0) + 1 end
	return true
end
Sync.CheckCopies = Sync.AskNow

-- How long until you can ask again, in words (decision 165: it said "1 seconds")
function Sync.AgainIn(n)
	return n == 1 and L["You can sync again in 1 second."] or string.format(L["You can sync again in %d seconds."], n)
end

-- One ask from each person in ANSWER_EVERY seconds: true when this one is passed over
local takenFrom = { Q = {}, ["?"] = {}, V = {}, era = {} }
local function passOver(kind, sender)
	local k, now = E.Key(sender), GetTime()
	local last = k and takenFrom[kind][k]
	if last and now - last < Sync.ANSWER_EVERY then return true end
	if k then takenFrom[kind][k] = now end
	return false
end
Sync.takenFrom = takenFrom

-- How an officer's copy compares with mine, from its last hello: "same", "behind", "ahead" or "differs"
function Sync.CopyState(c)
	local G = ns.Guild()
	if not (G and c) then return nil end
	-- copies that began with different Start overs don't compare counts: the one from before the other is behind
	-- (one that took an erase an officer here left out has nothing this one wants)
	if c.era and c.era ~= (G.era and G.era.id or "") then
		return (E.BeforeStart(G, c.era) or G.leftOut and c.sf and G.leftOut[c.sf]) and "behind" or "ahead"
	end
	local last = G.log[#G.log]
	local myT, myN = last and last.t or 0, #G.log
	-- one with more entries has some this copy lacks, whatever its newest is: a change that came in live while this copy
	-- was still catching up made the officers' copies look behind, and the footer said "Up to date" (decision 198)
	if c.lastT > myT or c.n > myN then return "ahead" end
	if c.lastT < myT or c.n < myN then return "behind" end
	local top = E.Heads(G, 1)[1]
	if top and c.top and c.top ~= top then return "differs" end
	return "same"
end

-- After recording, officers' heads go out (a little later, once a burst of entries is done)
function Sync.Announce()
	if Sync.announcing then return end
	Sync.announcing = true
	ns.After(5, function() Sync.announcing = false; Sync.Hello() end)
end

-- Short fingerprints of what I have since a time: my Log, and entries held for an earlier one (so no copy sends those
-- again; the self-audit's B5). Entries waiting on a vouch are left out, so an officer's copy sends them and vouches.
local function fp8s(G, since)
	local r = {}
	for i = #G.log, 1, -1 do
		local e = G.log[i]
		if e.t < since then break end
		r[#r + 1] = (e.h or C.Fingerprint(e) or ""):sub(1, 8)
	end
	for _, e in pairs(G.held) do
		if (e.t or 0) >= since and e.h then r[#r + 1] = e.h:sub(1, 8) end
	end
	return table.concat(r, ",")
end

-- Where catch-up starts: the newest entry when this session began (decision 48's day before it), so a copy away a
-- week that hears one new entry first still asks for the week (the self-audit's B2)
Sync.floorT = nil
local function newest(G)
	local last = G.log[#G.log]
	return last and last.t or 0
end

-- An ask says this copy reads entries packed tight, so an answer to it may be (decision 203). Copies before 0.5.0 don't
-- say so and get the answer the way they know.
local TIGHT = "T"

Sync.COMING = 45 -- seconds the next part of an answer may take
local function coming() return Sync.comingAt ~= nil and GetTime() - Sync.comingAt < Sync.COMING end
-- Ask for what I'm missing: everything since a day before my newest entry (or this session's first), minus what I have.
-- since = 0 asks for everything. Returns true when the ask went out.
function Sync.Request(since)
	local G = ns.Guild()
	if not G or not guildOK() then return end
	if Sync.requested and GetTime() - Sync.requested < Sync.ASK_EVERY then return end
	-- an answer is still coming in: asking again would have another copy send the rest of it as well (decision 198)
	if coming() then return end
	-- the last one hasn't gone out yet: on a long Log the question is long, and in a fight it waits (decision 199)
	if Sync.askOut and GetTime() - Sync.askOut < 120 then return end
	Sync.requested, Sync.askOut = GetTime(), GetTime()
	local floor = math.min(newest(G), Sync.floorT or newest(G))
	since = since or math.max(0, floor - 86400)
	local rid = E.Hex8(ns.Me() .. GetTime())
	Sync.myRequest = rid
	Sync.askedSince = since
	Sync.status = "catching up"
	-- for the footer: asked when, how many entries then, and when the last ones came in (decision 156)
	Sync.catching = { at = GetTime(), from = #G.log, last = GetTime() }
	Sync.Send(C.Pack("Q", rid, since, fp8s(G, since), TIGHT), "GUILD", nil, "BULK", { sent = function()
		if Sync.myRequest ~= rid then return end
		Sync.askOut, Sync.requested = nil, GetTime()
		if Sync.catching then Sync.catching.last = GetTime() end
	end })
	ns.Signal("Sync")
	return true
end

-- Answering a request or a fetch: one copy answers, the rest stay quiet. Officers' copies wait less than raiders'.
-- Before sending, a copy claims the answer (S) and gives the others a moment to stand down; when two claim at once
-- the name first in order answers (the self-audit's B5).
local answering = {}   -- [rid] = "waiting", "claimed", "helping" (another copy answers, this one with it)
Sync.answering = answering
Sync.CLAIM_WAIT = 0.6

-- When each entry last went over the guild channel, by its fingerprint: whoever asked before then has heard it, so an
-- answer leaves it out (decision 198). By when its message began: whoever logged in half way through one missed its
-- start and can't read it (decision 200). Kept a few minutes. plain: when it last went in a way every copy reads, for
-- an ask from one that can't read the tight way (decision 203). mine: when this copy itself sent it that way, for one
-- that asks this copy by name: before 0.5.0 a sign-off counts only from its own officer's copy.
local aired, plain, mine, airedSwept = {}, {}, {}, 0
local function air(e, began, tight)
	local now = GetTime()
	if e.h then
		aired[e.h] = math.max(aired[e.h] or 0, began or now)
		if not tight then plain[e.h] = math.max(plain[e.h] or 0, began or now) end
	end
	if now - airedSwept > 120 then
		airedSwept = now
		for _, t in ipairs({ aired, plain, mine }) do
			for h, at in pairs(t) do if now - at > 1800 then t[h] = nil end end
		end
	end
end
local function unheard(list, since, heard)
	local r = {}
	for _, e in ipairs(list) do
		local at = e.h and heard[e.h]
		if not at or at < since then r[#r + 1] = e end
	end
	return r
end

-- The copies sending someone what they're missing, this one too: [key] = { at = when it said it would, last = when it
-- last did }. The one that began first sends from the oldest on, the next from the newest back, a third from the middle:
-- each leaves out what the others have sent, so together they take a part of the time, and when one stops the others
-- send its share as well (decision 204).
local senders = {}
Sync.senders = senders
Sync.SENDER_GONE = 20 -- nothing from it for this long: it has stopped
local FROM = { 0, 1, 0.5, 0.25, 0.75 }
-- begins: it has just said it would send one
local function noteSender(key, begins)
	local now = GetTime()
	local x = senders[key]
	if x and not begins and now - x.last <= Sync.SENDER_GONE then x.last = now else senders[key] = { at = now, last = now } end
end
-- A long message comes in pieces, and with the game's limit on them it takes a while: when each began and when its last
-- piece came, by its sender and channel (decision 200)
local pieces = {}
-- How many other copies have a part of an answer on its way right now
local function onTheirWay()
	local n, now = 0, GetTime()
	for _, c in pairs(pieces) do if c.rid and c.rid ~= "-" and not c.done and now - c.last < 5 then n = n + 1 end end
	return n
end
-- Where in what's left this copy sends from: 0 the oldest, 1 the newest
local function whereFrom()
	local me, now, ahead = E.Key(ns.Me()), GetTime(), 0
	local mine = senders[me] and senders[me].at or now
	for key, x in pairs(senders) do
		if now - x.last > Sync.SENDER_GONE then senders[key] = nil
		-- (two that began within a second of each other can't tell who was first: by name then)
		elseif key ~= me and (x.at < mine - 1 or math.abs(x.at - mine) <= 1 and key < me) then ahead = ahead + 1 end
	end
	return FROM[ahead + 1] or math.random()
end

-- CHUNK entries at a time, each packed only as it goes out: a long Log packed in one go held the game up (decision 198).
-- Packed tight, twice as many take less room and no more time (decision 203)
Sync.CHUNK, Sync.TIGHT_CHUNK = 10, 20
local sending = {} -- [rid] = true while this copy sends the answer to it
Sync.sending = sending
local function sendEntries(rid, list, since, tight, heard)
	local size, me = tight and Sync.TIGHT_CHUNK or Sync.CHUNK, E.Key(ns.Me())
	sending[rid] = true
	noteSender(me)
	local part, wait -- the next one, chosen as it goes out; kept while it's tried again
	local function nextPart()
		part = nil
		if sending[rid] then ns.After(wait and 2 or 0, sending[rid]) end
	end
	sending[rid] = function()
		if not sending[rid] then return end
		Sync.Send(nil, "GUILD", nil, "BULK", { long = true, answer = true, build = function(m)
			if not sending[rid] then return nil end
			if not part then
				local left = unheard(list, since, heard)
				list = left
				if #left == 0 then sending[rid] = nil; return nil end
				-- what's left may be on its way from the others: seen again in a moment
				wait = tight and #left <= size * onTheirWay()
				if wait then return nil end
				local from = tight and #left > size and math.floor((#left - size) * whereFrom() + 0.5) or 0
				part = {}
				for i = from + 1, math.min(#left, from + size) do part[#part + 1] = left[i] end
			end
			noteSender(me)
			local text = tight and C.PackTight(part)
			for _, e in ipairs(part) do
				air(e, nil, text)
				if e.h and not text then mine[e.h] = GetTime() end
			end
			m.n = #part
			return C.Pack("E", rid) .. "|" .. (text or C.PackEntries(part))
		end, sent = nextPart, lost = nextPart })
	end
	sending[rid]()
end

-- The Loot Master of a running Raid leaves catch-ups to the other copies, so its calls for bids never queue behind
-- one; it answers only when nobody else has a few seconds in (decision 156)
Sync.LM_WAIT = 5
local function leading()
	return ns.Raid and ns.Raid.Mine and ns.Raid.Mine() ~= nil
end

Sync.SHARE, Sync.HELP_OVER = 3, 40
local at, helpWith = {}, {} -- by rid: { [key] = true } for the officers' copies sending an answer to it, and how this one helps
local function officerSends()
	for key, x in pairs(senders) do
		if GetTime() - x.last <= Sync.SENDER_GONE and ns.IsOfficer(key) == true then return true end
	end
	return false
end
-- One answer at a time: another copy can take the next, and it may have heard it all by then
local function busy()
	if next(sending) then return true end
	for _, state in pairs(answering) do if state == "claimed" then return true end end
	return false
end
-- byId: it asks for certain entries; byName: of this copy only
local function answerLater(rid, list, tight, byId, byName)
	if #list == 0 or answering[rid] then return end
	local heard = tight and aired or byName and mine or plain
	answering[rid] = "waiting"
	local asked = GetTime()
	local wait
	if leading() then wait = Sync.LM_WAIT + math.random() * 2
	elseif ns.AmOfficer() then wait = 0.3 + math.random() * 1.2
	else wait = 1.5 + math.random() * 2.5 end
	-- in a fight neither the claim nor the answer can go out, so every copy in the raid would send the same answer after
	-- it: this one waits, and stands down if another copy answers meanwhile (decision 194)
	local claim
	local function later() answering[rid] = "waiting"; ns.After(1 + math.random() * 4, claim) end
	claim = function()
		if answering[rid] ~= "waiting" then return end
		list = unheard(list, asked, heard)
		if #list == 0 then answering[rid] = nil; return end
		if not ns.CanSend() or busy() then return later() end
		-- an officer's copy is sending and comes to this one after: what it sends needs nobody's word (decision 204)
		if not byId and not ns.AmOfficer() and officerSends() then return later() end
		answering[rid] = "claimed"
		-- the wait for the others to stand down begins once the claim has really gone out: the game may slow it
		local gone = false
		local function sent()
			if gone then return end
			gone = true
			ns.After(Sync.CLAIM_WAIT, function()
				if answering[rid] ~= "claimed" then return end
				if not ns.CanSend() then return later() end
				answering[rid] = nil
				sendEntries(rid, list, asked, tight, heard)
			end)
		end
		noteSender(E.Key(ns.Me()), true)
		Sync.Send(C.Pack("S", rid), "GUILD", nil, "ALERT", { sent = sent })
		ns.After(10, sent)
	end
	ns.After(wait, claim)
	-- another copy said it would: with a lot to send, an officer's copy sends a share of it as soon as it's free, at most
	-- SHARE copies at once. The Loot Master's doesn't (decision 204)
	helpWith[rid] = tight and ns.AmOfficer() and function()
		answering[rid] = "helping"
		local try
		local function soon(secs) ns.After(secs + math.random() * secs, try) end
		try = function()
			if answering[rid] ~= "helping" then return end
			list = unheard(list, asked, heard)
			if #list <= Sync.HELP_OVER or leading() then answering[rid] = nil; return end
			local n = 0
			for key in pairs(at[rid] or {}) do
				local x = senders[key]
				if x and GetTime() - x.last <= Sync.SENDER_GONE and ns.IsOfficer(key) == true then n = n + 1 end
			end
			if n >= Sync.SHARE or not ns.CanSend() or busy() then return soon(3) end
			answering[rid] = nil
			local me = E.Key(ns.Me())
			noteSender(me, true)
			at[rid] = at[rid] or {}
			at[rid][me] = true
			sending[rid] = true
			Sync.Send(C.Pack("J", rid), "GUILD", nil, "ALERT")
			ns.After(Sync.CLAIM_WAIT, function() if sending[rid] then sendEntries(rid, list, asked, tight, heard) end end)
		end
		soon(1.1) -- over a second after the one that said it would answer, so it's behind that one for everybody
	end or nil
	ns.After(600, function() at[rid], helpWith[rid] = nil, nil end)
end

-- An officer's copy leaves an answer to another officer's, never to a raider's, so whoever asked is sure to get it from
-- one that has it all (decision 196). The Loot Master's leaves it to anyone.
local function standsDownFor(sender)
	return not ns.AmOfficer() or leading() or ns.IsOfficer(sender) == true
end
local function onClaim(sender, p)
	local rid = p[2]
	if not rid or rid == "" then return end
	noteSender(E.Key(sender), true)
	if not answering[rid] then return end
	at[rid] = at[rid] or {}
	at[rid][E.Key(sender)] = true
	if p[1] == "J" or answering[rid] == "helping" or not standsDownFor(sender) then return end
	if answering[rid] == "waiting" or E.Key(sender) < E.Key(ns.Me()) then
		answering[rid] = nil
		if helpWith[rid] and ns.IsOfficer(sender) == true then helpWith[rid]() end
	end
end

local function onRequest(sender, p)
	local G = ns.Guild()
	if not G then return end
	local rid, since, have = p[2], tonumber(p[3]) or 0, p[4] or ""
	if not rid or rid == "" or rid == "-" then return end
	if passOver("Q", sender) then return end
	local known = {}
	for f in have:gmatch("[^,]+") do known[f] = true end
	local list = {}
	for _, e in ipairs(G.log) do
		if e.t >= since and not known[(e.h or ""):sub(1, 8)] then list[#list + 1] = e end
	end
	answerLater(rid, list, p[5] == TIGHT)
end

-- Fetch entries by id: the earlier entries a held one needs, at most once a minute each
local fetched = {}
function Sync.Fetch(ids)
	local G = ns.Guild()
	if not G or not guildOK() then return end
	local ask = {}
	for _, id in ipairs(ids) do
		if not G.byId[id] and not (fetched[id] and GetTime() - fetched[id] < 60) then
			fetched[id] = GetTime()
			ask[#ask + 1] = id
			if #ask == 12 then break end
		end
	end
	if #ask == 0 then return end
	Sync.Send(C.Pack("R", E.Hex8("R" .. ns.Me() .. GetTime() .. ask[1]), table.concat(ask, ","), "", TIGHT), "GUILD", nil, "BULK")
end

-- Ask one officer's copy for its own sign-offs by id (decision 114): only theirs counts, so only theirs answers
local fetchedFrom = {}
function Sync.FetchFrom(name, ids)
	local G = ns.Guild()
	local key = E.Key(name)
	if not G or not key or not guildOK() then return end
	local ask = {}
	for _, id in ipairs(ids) do
		local k = key .. ">" .. id
		if not G.byId[id] and not (fetchedFrom[k] and GetTime() - fetchedFrom[k] < 60) then
			fetchedFrom[k] = GetTime()
			ask[#ask + 1] = id
			if #ask == 12 then break end
		end
	end
	if #ask == 0 then return end
	Sync.Send(C.Pack("R", E.Hex8("R" .. ns.Me() .. GetTime() .. ask[1]), table.concat(ask, ","), key, TIGHT), "GUILD", nil, "BULK")
end

-- The erases and trims that came in and don't count here yet, wherever they wait
function Sync.WaitingStarts(G)
	local r = {}
	for _, name in ipairs({ "held", "unverified", "waiting" }) do
		for _, e in pairs(G and G[name] or {}) do if e.k == "start-over" then r[#r + 1] = e end end
	end
	table.sort(r, E.Before)
	return r
end

-- Sign-offs here that wait for their own officer's copy: by officer, the ids to ask them for
function Sync.SignOffsWanted(G)
	local want = {}
	local function add(rec, id)
		local k = E.Key(rec)
		if k and id and not G.byId[id] then want[k] = want[k] or {}; want[k][#want[k] + 1] = id end
	end
	for _, e in pairs(G.unverified) do if E.SIGN_KINDS[e.k] then add(e.rec, e.id) end end
	for _, e in ipairs(Sync.WaitingStarts(G)) do
		for _, s in ipairs(E.StartSigners(e)) do if not s.own then add(s.rec, s.x.id) end end
	end
	return want
end

local function onFetch(sender, p)
	local G = ns.Guild()
	if not G then return end
	local rid, list = p[2], {}
	if not rid or rid == "" or rid == "-" then return end
	-- asked of one copy only (its own sign-offs, decision 114)
	if p[4] and p[4] ~= "" and p[4] ~= E.Key(ns.Me()) then return end
	for id in (p[3] or ""):gmatch("[^,]+") do
		if G.byId[id] then list[#list + 1] = G.byId[id] end
	end
	table.sort(list, E.Before)
	answerLater(rid, list, p[5] == TIGHT, true, (p[4] or "") ~= "")
end

-- What came in and couldn't be applied yet: held (waiting for an earlier entry), to check (carried, not vouched for, or
-- the roster can't say yet) and waiting (its recorder isn't an officer today; decision 98). Kept with the guild's data,
-- each at most this many (the oldest go first).
Sync.KEEP = { held = 2000, unverified = 500, waiting = 300 }
local BUCKET = { hold = "held", check = "unverified", wait = "waiting" }

local function cap(G, name)
	local b, n = G[name], 0
	for _ in pairs(b) do n = n + 1 end
	if n <= Sync.KEEP[name] then return end
	-- the oldest go first, from whoever sent the most, so there's room for what each copy brought
	local by = {}
	for id, e in pairs(b) do
		local who = E.Key(G.from[id]) or ""
		by[who] = by[who] or {}
		by[who][#by[who] + 1] = e
	end
	local lists = {}
	for _, list in pairs(by) do table.sort(list, E.Before); list.i = 1; lists[#lists + 1] = list end
	for _ = 1, n - Sync.KEEP[name] do
		local most
		for _, list in ipairs(lists) do if not most or #list - list.i > #most - most.i then most = list end end
		local id = most[most.i].id
		most.i = most.i + 1
		b[id] = nil; G.from[id] = nil
	end
end

-- Put an entry where its verdict says. Returns applied (true when it joined the Log) and changed (something moved
-- or a new fingerprint was vouched for, so the others are worth another look).
local function place(G, e, sender, verdict, why, now)
	local id = e.id
	if verdict == "apply" then
		G.held[id], G.unverified[id], G.waiting[id], G.from[id] = nil, nil, nil, nil
		E.Vouch(G, e)
		local added = E.Add(G, e, now)
		return added and true or false, true
	elseif BUCKET[verdict] then
		local into = BUCKET[verdict]
		local changed = false
		-- a held entry passed every check but the order: it vouches for the entries before it now (the self-audit's B1)
		-- An erase or trim waits for its sign-offs, not for its order, so it's nobody's word for anything yet (decision 196)
		if verdict == "hold" and e.k ~= "start-over" and E.Vouch(G, e) then changed = true end
		-- another version under the same id gives way to one an officer's copy sent
		if not G[into][id] or (G[into][id].h ~= e.h and ns.IsOfficer(sender) == true and ns.IsOfficer(G.from[id]) ~= true) then
			for _, b in pairs(BUCKET) do if b ~= into then G[b][id] = nil end end
			G[into][id] = e
			G.from[id] = sender
			changed = true
		end
		return false, changed
	end
	-- refused or a duplicate
	local was = G.held[id] or G.unverified[id] or G.waiting[id]
	G.held[id], G.unverified[id], G.waiting[id], G.from[id] = nil, nil, nil, nil
	if verdict == "refuse" then ns.Check("entry refused", false, (why or "?") .. " " .. tostring(e.rec)) end
	return false, was ~= nil
end

-- What to do with an entry, with this session's roster. An erase this copy missed waits for the Loot Master's own call and
-- its Award: the Lists don't go from under them half way through (decision 197).
local function noteMain(key) return ns.roster[key] and ns.roster[key].noteMain end
local function judge(G, e, sender, now)
	local verdict, why = E.Judge(G, e, sender, ns.IsOfficer, now, ns.RecorderIsOfficer, ns.RankOf, ns.Me(), noteMain)
	if verdict == "apply" and e.k == "start-over" and e.mode ~= "keep" and Sync.CallBusy() then return "hold", "call" end
	return verdict, why
end

-- Look at everything waiting again until nothing more settles. Returns how many joined the Log.
local settleNow
local function settle(G)
	G.from, G.waiting = G.from or {}, G.waiting or {}
	local now = ns.Now()
	return E.Batch(G, now, function() return settleNow(G, now) end)
end
settleNow = function(G, now)
	local applied, changed = 0, true
	-- the newest first once, as each is its officer's word for the ones before it, then the oldest first, as each needs
	-- the one before it: a long chain settles in a few rounds, where any order took a round for each (decision 194)
	local newestFirst = true
	while changed do
		changed = false
		for _, name in ipairs({ "held", "unverified", "waiting" }) do
			local list = {}
			for _, e in pairs(G[name]) do list[#list + 1] = e end
			table.sort(list, E.Before)
			for i = 1, #list do
				local id = list[newestFirst and #list + 1 - i or i].id
				local e = G[name][id]
				if e then
					local verdict, why = judge(G, e, G.from[id], now)
					local a, c = place(G, e, G.from[id], verdict, why, now)
					if a then applied = applied + 1 end
					if c then changed = true end
				end
			end
		end
		newestFirst = false
	end
	for name in pairs(Sync.KEEP) do cap(G, name) end
	return applied
end
Sync.Settle = settle

-- The earlier entries held ones need that nothing here has: fetched by id
local function missing(G)
	local out, seen = {}, {}
	for _, e in pairs(G.held) do
		for _, id in ipairs(E.MissingPrev(G, e)) do
			if not seen[id] and not G.held[id] and not G.unverified[id] and not G.waiting[id] then
				seen[id] = true
				out[#out + 1] = id
			end
		end
	end
	return out
end

-- Is there an officer's copy to ask: one heard from this session, whose officer is still on as far as the roster says?
local function officerThere()
	for key in pairs(Sync.peers) do
		if ns.IsOfficer(key) == true and not (ns.roster[key] and ns.roster[key].online == false) then return true end
	end
	return false
end

-- Ask the officers' copies whether they have entries nothing here vouches for yet (Y); an officer's copy that has
-- them says so (O), and they're taken (decisions 48 and 98). Each is asked about at most three times a session, and only
-- while there's an officer's copy to ask: with none on, the three were used up before one came (decision 198).
local askedAbout = {}
function Sync.AskOfficers()
	if Sync.askSoon or not officerThere() then return end
	Sync.askSoon = true
	ns.After(2 + math.random() * 3, function()
		Sync.askSoon = false
		local G = ns.Guild()
		if not G or not guildOK() then return end
		if Sync.askedAt and GetTime() - Sync.askedAt < 30 then
			ns.After(30 - (GetTime() - Sync.askedAt) + 0.5, Sync.AskOfficers)
			return
		end
		local list = {}
		for _, name in ipairs({ "unverified", "waiting" }) do
			for _, e in pairs(G[name]) do
				local f = e.h and e.h:sub(1, 12)
				if f and e.k ~= "start-over" and (askedAbout[f] or 0) < 3 then list[#list + 1] = e end
			end
		end
		-- an erase or trim too: an officer's copy says whether it began with that very one (decision 196)
		for _, e in ipairs(Sync.WaitingStarts(G)) do
			local f = e.h and e.h:sub(1, 12)
			if f and (askedAbout[f] or 0) < 3 then list[#list + 1] = e end
		end
		if #list == 0 then return end
		table.sort(list, E.Before)
		local fps = {}
		for i = #list, math.max(1, #list - 19), -1 do
			local f = list[i].h:sub(1, 12)
			askedAbout[f] = (askedAbout[f] or 0) + 1
			fps[#fps + 1] = f
		end
		Sync.askedAt = GetTime()
		Sync.Send(C.Pack("Y", table.concat(fps, ",")), "GUILD", nil, "BULK")
		if #list > 20 then ns.After(31, Sync.AskOfficers) end
	end)
end

-- [fingerprints] = { [f] = { rec = its recorder, n = how many officers said it since } } while this officer's copy waits
-- to say it has them
local vouching = {}
local function onAsk(sender, p)
	local G = ns.Guild()
	if not G or not ns.AmOfficer() then return end
	local want = {}
	for f in (p[2] or ""):gmatch("[^,]+") do want[f:sub(1, 12)] = true end
	local have, recs = {}, {}
	for _, e in ipairs(G.log) do
		local f = e.h and e.h:sub(1, 12)
		if f and want[f] then have[#have + 1] = f; recs[f] = { rec = E.Key(e.rec), n = 0 }; want[f] = nil end
	end
	if #have == 0 then return end
	local key = table.concat(have, ",")
	if vouching[key] then return end
	vouching[key] = recs
	ns.After(0.3 + math.random() * 1.7, function()
		if not vouching[key] then return end
		vouching[key] = nil
		Sync.Send(C.Pack("O", key), "GUILD", nil, "BULK")
	end)
end

local function onVouch(sender, p)
	local G = ns.Guild()
	if not G or ns.IsOfficer(sender) ~= true then return end
	local who = E.Key(sender)
	local said = {}
	for f in (p[2] or ""):gmatch("[^,]+") do E.VouchFor(G, f, who); said[f:sub(1, 12)] = true end
	-- other officers' copies said it first: this one stands down once each entry it would vouch for has been vouched for
	-- since by its own officer, or by as many as Sign-offs needed: copies before 0.4.3 want that many (decision 123)
	for key, recs in pairs(vouching) do
		local all = true
		for f, r in pairs(recs) do
			if said[f] then r.n = r.rec == who and E.Need(G) or r.n + 1 end
			if r.n < E.Need(G) then all = false end
		end
		if all then vouching[key] = nil end
	end
	if settle(G) > 0 then ns.Signal("Entry", nil, false) end
	ns.Signal("Sync")
end

-- The earlier entries that held ones wait for are asked for by id. Not while an answer is on its way, to anyone: with
-- several copies sending, what's earlier may come after (decision 204)
local fetchSoon = false
local function fetchMissing()
	local G = ns.Guild()
	local miss = G and missing(G) or {}
	if #miss == 0 or fetchSoon then return end
	if not coming() and onTheirWay() == 0 then return Sync.Fetch(miss) end
	fetchSoon = true
	ns.After(3, function() fetchSoon = false; fetchMissing() end)
end

-- After entries arrive: fetch what held ones need by id; a new live entry that was held means this copy may have
-- been away, so it asks for everything since it was last here (B2). Entries nothing vouches for: ask the officers.
local function afterArrivals(G, newLiveHold)
	fetchMissing()
	if newLiveHold then Sync.Request() end
	if next(G.unverified) or next(G.waiting) or #Sync.WaitingStarts(G) > 0 then Sync.AskOfficers() end
	-- sign-offs that wait for their own officer's copy: asked of those heard from this session (decision 114)
	for key, ids in pairs(Sync.SignOffsWanted(G)) do
		if Sync.peers[key] then Sync.FetchFrom(key, ids) end
	end
end

Sync.AT_ONCE = 3
local takeEntries
local function onEntries(sender, rid, payload, began, row)
	local G = ns.Guild()
	if not G then return end
	if rid ~= "-" then noteSender(E.Key(sender)) end
	if rid ~= "-" and standsDownFor(sender) and answering[rid] ~= "helping" then answering[rid] = nil end
	local list, tight = C.UnpackEntries(payload), payload:sub(1, 1) == "T"
	if type(list) ~= "table" then row.bad = true; ns.Check("entries arrived readable", false, sender); return end
	row.n = #list
	-- working out the fingerprints of a whole part in one go would hold the game up: one a frame, then it's taken
	local new = {}
	for _, e in ipairs(tight and list or {}) do
		if type(e) == "table" and not (e.id and G.byId[e.id]) then new[#new + 1] = e end
	end
	if #new <= Sync.AT_ONCE then return takeEntries(G, sender, rid, list, began, tight) end
	local i = 0
	local function nextOne()
		if ns.Guild() ~= G then return end
		i = i + 1
		if not new[i] then return takeEntries(G, sender, rid, list, began, tight) end
		E.PrintOf(new[i])
		ns.After(0, nextOne)
	end
	nextOne()
end
takeEntries = function(G, sender, rid, list, began, tight)
	G.from, G.waiting = G.from or {}, G.waiting or {}
	local now, applied, held, fresh = ns.Now(), 0, 0, 0
	local clashes, counts = {}, standsDownFor(sender)
	-- one message's entries, and what they settle, are worked out together: one rebuild at most (the scale profiling)
	E.Batch(G, now, function()
		local officer = ns.IsOfficer(sender) == true and E.Key(sender)
		for _, e in ipairs(list) do
			local verdict, why = judge(G, e, sender, now)
			-- an officer's copy passing it on is that officer's word for it, kept while it waits for more (decision 123)
			if officer and e.h and verdict ~= "refuse" and verdict ~= "duplicate" then E.VouchFor(G, e.h, officer) end
			if verdict ~= "refuse" then
				-- (one already in the Log wasn't checked against its fingerprint: the Log's own counts)
				-- An officer's copy goes by what officers' sent: a raider's needs their word still (decision 204)
				if counts then air(verdict == "duplicate" and G.byId[e.id] or e, began, tight) end
				if verdict ~= "duplicate" and not (G.held[e.id] or G.unverified[e.id] or G.waiting[e.id]) then fresh = fresh + 1 end
			end
			-- an officer here left it out: it stays out until an officer's copy says it holds it (decision 197)
			if (verdict == "check" or verdict == "wait" or e.k == "start-over" and verdict == "hold") and Sync.LeftOut(G, e) then verdict, why = "left-out", nil end
			if verdict == "hold" and not G.held[e.id] then held = held + 1 end
			local prev = verdict == "apply" and e.k == "setting" and e.key and e.key ~= "usual" and G.settingBy[e.key]
			if verdict ~= "left-out" and place(G, e, sender, verdict, why, now) then
				applied = applied + 1
				if prev then clashes[#clashes + 1] = { prev = prev, e = e } end
			end
		end
		applied = applied + settle(G)
	end)
	-- two officers changed one setting while out of touch: the later by server time is in force (decision 57)
	for _, x in ipairs(clashes) do
		local prev, e = x.prev, x.e
		if E.Key(prev.rec) ~= E.Key(e.rec) and math.abs((prev.t or 0) - e.t) < E.CLASH_WINDOW and ns.AmOfficer() then
			local cur = G.settingBy[e.key]
			local name = C.SettingWords(e.key, nil)
			ns.Print(string.format(L["%s and %s both changed %s at about the same time. %s's change came later, so that's the one in use. Both are in the Log."],
				prev.rec or "?", e.rec or "?", name, cur and cur.rec or "?"))
		end
	end
	-- a full part that brought something new: more of this answer may follow, whoever asked for it
	if rid ~= "-" and (rid == Sync.myRequest or fresh > 0) then Sync.comingAt = #list >= (tight and Sync.TIGHT_CHUNK or Sync.CHUNK) and fresh > 0 and GetTime() or nil end
	afterArrivals(G, rid == "-" and held > 0)
	if rid == Sync.myRequest then Sync.status = "idle" end
	if applied > 0 and Sync.catching then Sync.catching.last = GetTime() end
	if applied > 0 and rid ~= "-" then Sync.wideN = 0 end
	if applied > 0 then Sync.Recheck() end
	if applied > 0 then
		ns.Signal("Entry", nil, false)
		-- an officer's copy says hello once it has caught up, so other officers see it's in step
		if ns.AmOfficer() then Sync.Announce() end
	end
	ns.Signal("Sync")
end

-- The guild roster arrived or changed: entries that waited on it are looked at again (decision 98)
ns.Listen("Roster", function()
	local G = ns.Guild()
	if not G or not (next(G.held) or next(G.unverified) or next(G.waiting or {})) then return end
	if settle(G) > 0 then ns.Signal("Entry", nil, false) end
	afterArrivals(G, false)
	ns.Signal("Sync")
end)

-- A raider's copy tells one that missed a Start over, unless an officer's copy or enough raiders' said it meanwhile
local function raidersAnswer()
	if Sync.startSoon then return end
	Sync.startSoon = true
	local at = GetTime()
	ns.After(5 + math.random() * 5, function()
		Sync.startSoon = false
		local G = ns.Guild()
		local mine, n = G and G.era and G.era.id, 0
		if not mine then return end
		for _, h in pairs(Sync.heard) do
			if h.at >= at and h.era == mine then n = n + (h.officer and E.RAIDERS_WORD or 1) end
		end
		if n < E.RAIDERS_WORD then Sync.Hello() end
	end)
end

-- How much this copy holds in all, and its newest: the Log, what waits, and what an officer here left out
function Sync.Holding(G)
	local n, t = #G.log, newest(G)
	for name in pairs(Sync.KEEP) do
		for _, e in pairs(G[name] or {}) do n = n + 1; if (e.t or 0) > t then t = e.t end end
	end
	for _, at in pairs(G.leftOut or {}) do n = n + 1; if (tonumber(at) or 0) > t then t = at end end
	return n, t
end
-- Entries to check holds no more: with only raiders on, asking again would bring the same ones over and over
function Sync.CheckFull(G)
	for _, name in ipairs({ "unverified", "waiting" }) do
		local n = 0
		for _ in pairs(G[name] or {}) do n = n + 1 end
		if n >= Sync.KEEP[name] then return true end
	end
	return false
end

-- Another copy has more than this one. Everyone who hears the same hello may be missing the same change, so the asks are
-- spread out, except just after logging in, when it's most likely this copy alone; one that has it by then doesn't ask
-- (decision 198). old: an officer's copy has more, though nothing newer, so what's missing is older: ask for
-- everything, at most once in ten minutes, once this copy has asked from its usual time.
local askSoon
function Sync.AskIfBehind(key, old, heads)
	if askSoon then askSoon.old = askSoon.old or old; askSoon.heads = heads ~= "" and heads or askSoon.heads; askSoon.key = key; return end
	askSoon = { key = key, old = old, heads = heads }
	local wait = 0.3 + math.random() * 0.7
	if Sync.loginAt and GetTime() - Sync.loginAt > 60 then wait = 0.3 + math.random() * (ns.AmOfficer() and 1.5 or 6) end
	local function go()
		local a, G = askSoon, ns.Guild()
		local h = a and Sync.heard[a.key]
		if not G or not h or h.era ~= (G.era and G.era.id or "") then askSoon = nil; return end
		local n, t = #G.log, newest(G)
		if not h.officer then n, t = Sync.Holding(G) end
		local still = h.lastT > t or h.n > n
		if not still and h.officer and a.heads ~= "" then
			local have = {}
			for _, f in ipairs(E.Heads(G, 64)) do have[f] = true end
			for f in a.heads:gmatch("[^,]+") do if not have[f] then still = true; break end end
		end
		if not still then askSoon = nil; return end
		-- an older one: asked from the usual time, this once or a moment ago, it asks for everything as soon as it may, if
		-- that didn't bring it
		if a.old and not a.again then
			local wait = Sync.AskWait() > 0
			if wait or Sync.RequestMore(true) and Sync.askedSince > 0 then
				a.again = true
				ns.After(Sync.AskWait() + 1 + math.random() * 3, go)
				return
			end
		else
			Sync.RequestMore(a.old)
		end
		askSoon = nil
	end
	ns.After(wait, go)
end

local function onHello(sender, p)
	local G = ns.Guild()
	if not G then return end
	local ver, n, lastT, heads = Sync.CleanVersion(p[2]) or "?", tonumber(p[3]) or 0, tonumber(p[4]) or 0, p[5] or ""
	local sf = (p[9] or ""):sub(1, 12)
	Sync.peers[E.Key(sender)] = ver
	Sync.NewerVersion(ver, sender)
	local officer = ns.IsOfficer(sender) == true
	-- an officer's newest entries, and the newest they made: their word for each (decision 123)
	if officer then
		local who, new = E.Key(sender), false
		if p[8] and p[8] ~= "" then new = E.VouchFor(G, p[8], who) or new end
		for h in heads:gmatch("[^,]+") do new = E.VouchFor(G, h, who) or new end
		if new and settle(G) > 0 then ns.Signal("Entry", nil, false) end
	end
	if heads ~= "" and officer then
		Sync.copies[E.Key(sender)] = { name = E.Display(sender), n = n, lastT = lastT, top = heads:match("^[^,]+"), at = ns.Now(), era = p[7] or "", sf = sf }
		ns.Signal("Sync")
	end
	-- someone asked every officer's copy to answer (the footer's refresh button, Settings' Check again): one ask from
	-- each person in ANSWER_EVERY seconds (decision 156)
	local answer = p[6] == "?" and ns.AmOfficer() and not passOver("?", sender)
	-- a copy from before the Start over this one began with: it missed it, and nothing else would tell it (decision
	-- 193). The officers' copies say hello, which names the Start over and is their word for it there. The raiders' do
	-- when no officer's has in 5 to 10 seconds, as many as it takes. The older copy never answers back, so two copies
	-- can't keep each other talking.
	Sync.heard[E.Key(sender)] = { name = E.Display(sender), era = p[7] or "", sf = sf, n = n, lastT = lastT, officer = officer, at = GetTime() }
	-- an officer's copy to ask about what waits here
	if officer and (next(G.unverified) or next(G.waiting) or #Sync.WaitingStarts(G) > 0) then Sync.AskOfficers() end
	if E.BeforeStart(G, p[7]) and not passOver("era", sender) then
		if ns.AmOfficer() then answer = true else raidersAnswer() end
	end
	if answer and not Sync.answerSoon then
		Sync.answerSoon = true
		ns.After(0.5 + math.random() * 2, function() Sync.answerSoon = false; Sync.Hello() end)
	end
	-- a Start over (decision 114): their copy's hello says it started over with this one, by its id and, from 0.5.0, its
	-- fingerprint, which is their word for that very one (decision 196). A copy before 0.5.0 says only the id: it's asked
	-- whether it holds this one. One this copy hasn't seen is fetched, unless it's from before its own, which nobody
	-- needs any more; copies on different ones don't compare counts
	local era, mine = p[7] or "", G.era and G.era.id or ""
	if era ~= "" and era ~= mine and not E.BeforeStart(G, era) then
		local key = E.Key(sender)
		G.eraVouch = G.eraVouch or {}
		-- a copy begins with one Start over at a time, so each person's word is for one
		for id, by in pairs(G.eraVouch) do
			if id ~= era and by[key] ~= nil then by[key] = nil; if not next(by) then G.eraVouch[id] = nil end end
		end
		G.eraVouch[era] = G.eraVouch[era] or {}
		G.eraVouch[era][key] = sf ~= "" and sf or G.eraVouch[era][key] or false
		if officer and sf ~= "" then E.VouchFor(G, sf, key) end
		if settle(G) > 0 then ns.Signal("Entry", nil, false) end
		if not G.byId[era] and not (G.leftOut and G.leftOut[sf]) then
			if G.held[era] or G.unverified[era] or G.waiting[era] then
				if officer and sf == "" then Sync.AskOfficers() end
			else Sync.Fetch({ era }) end
		end
		mine = G.era and G.era.id or ""
	end
	-- their own sign-offs this copy waits for: asked of their copy (decision 114)
	local want = Sync.SignOffsWanted(G)[E.Key(sender)]
	if want then Sync.FetchFrom(sender, want) end
	if era ~= mine then return end
	local myT = newest(G)
	-- an officer's copy with all this one has: raiders' copies leave answering a copy that's behind to it
	if officer and heads ~= "" and lastT >= myT and n >= #G.log then Sync.officerHelloAt = GetTime() end
	Sync.Recheck()
	-- an officer's newest entries I don't have, though the count and time match ("Different newest change"): ask too
	local unknown = false
	if heads ~= "" and lastT >= myT and officer then
		local have = {}
		for _, h in ipairs(E.Heads(G, 64)) do have[h] = true end
		for h in heads:gmatch("[^,]+") do if not have[h] then unknown = true; break end end
	end
	-- what a raider's copy has and waits here for an officer's word, or was left out, has come in: no need to ask again
	local allN, allT = #G.log, myT
	if not officer then allN, allT = Sync.Holding(G) end
	local more = (lastT > allT or n > allN or unknown) and (officer or not Sync.CheckFull(G))
	if more then Sync.AskIfBehind(E.Key(sender), officer and lastT <= myT, heads) end
	if lastT < myT or (n < #G.log and not more) then
		-- they're behind: say hello so they ask. An officer's copy answers within two seconds; a raider's waits longer
		-- and stays quiet once an officer's copy has said it has all this one has (decision 156)
		if not Sync.helloSoon then
			Sync.helloSoon = true
			local at = GetTime()
			local wait = ns.AmOfficer() and (0.5 + math.random() * 1.5) or (5 + math.random() * 5)
			ns.After(wait, function()
				Sync.helloSoon = false
				if not ns.AmOfficer() and Sync.officerHelloAt and Sync.officerHelloAt >= at then return end
				Sync.Hello()
			end)
		end
	end
end

-- In step (decision 156): an officer's copy has been heard from and none has more than this one. The footer's "Up to
-- date as of" is the last time that held, this session or an earlier one; a catch-up that has got there is over.
function Sync.Recheck()
	local G = ns.Guild()
	if not G then return end
	local heard, ahead = false, false
	for _, c in pairs(Sync.copies) do
		heard = true
		local st = Sync.CopyState(c)
		if st == "ahead" or st == "differs" then ahead = true end
	end
	if heard and not ahead then
		Sync.inStepAt = ns.Now()
		-- kept in the saved file, so the footer still says when after a reload (decision 169)
		G.syncedAt = Sync.inStepAt
		-- and how new its Log was then: a later session asks from there, though a newer change came in before older ones
		-- did (decision 198)
		G.stepT = newest(G)
		Sync.floorT = G.stepT
		-- the next time it's behind, it starts from there again
		Sync.askedSince, Sync.wideN = nil, nil
		Sync.catching = nil
	end
end

-- This copy has just started over with the others, after missing it (decision 193): it asks for what they recorded
-- since, once it may ask. As the guild starts over live nobody has more yet, so nothing goes out.
local function askSinceStart()
	if Sync.sinceSoon then return end
	Sync.sinceSoon = true
	ns.After(Sync.AskWait() + 0.5 + math.random() * 0.5, function()
		Sync.sinceSoon = false
		local G = ns.Guild()
		local start = G and E.StartOf(G)
		if not start then return end
		local more, myT = false, newest(G)
		for _, h in pairs(Sync.heard) do
			if h.era == start.id and (h.lastT > myT or (h.lastT == myT and h.n > #G.log)) then more = true; break end
		end
		if more and Sync.AskWait() > 0 then return askSinceStart() end
		if more then Sync.Request(start.t) else Sync.Recheck(); ns.Signal("Sync") end
	end)
end
local startWas
local function noteStart()
	local G = ns.Guild()
	local id = G and G.era and G.era.id or nil
	if id ~= startWas then startWas = id; return true end
	return false
end
-- An erase this copy missed has just taken its Lists away: chat says so, so nobody wonders where they went, least of all a
-- Loot Master whose Raid was on them (decision 197)
local hadLog, hadRaid = false, false
local function mayMiss()
	local G = ns.Guild()
	hadLog = G and #G.log > 0 or false
	hadRaid = G and ns.Raid and ns.Raid.Mine and ns.Raid.Mine() ~= nil or false
end
local function sayErased()
	local G = ns.Guild()
	local start = G and E.StartOf(G)
	if not start or start.mode == "keep" or not hadLog or ns.Now() - start.t < 120 then return end
	ns.Print(string.format(L["Your guild erased all Lists and history on %s, and you hadn't gotten the update. Your old Lists are gone now, and the new ones will sync automatically."], ns.Day(start.t)))
	if hadRaid then ns.Print(L["The Raid you were running used the old Lists, so it's gone too. Start a new one once the new List Set shows up."]) end
end
ns.Listen("Entry", function()
	if noteStart() and startWas then sayErased(); askSinceStart() end
	mayMiss()
end)

-- What the footer says (decision 156): kind, and a time or counts. "catching" (entries coming in: got, of or nil),
-- "asking" (asked, nothing back yet), "behind", "inStep" (with the time) or "unheard".
Sync.QUIET = 8 -- a catch-up nothing has come in for this long is over
function Sync.Standing()
	local G = ns.Guild()
	if not G or not guildOK() then return nil end
	local c = Sync.catching
	if c and GetTime() - c.last < Sync.QUIET then
		local got = #G.log - c.from
		if got <= 0 then return "asking" end
		local of
		for _, x in pairs(Sync.copies) do if x.n > #G.log and (not of or x.n > of) then of = x.n end end
		return "catching", #G.log, of
	end
	for _, x in pairs(Sync.copies) do if Sync.CopyState(x) == "ahead" then return "behind" end end
	if Sync.inStepAt then return "inStep", Sync.inStepAt end
	-- the last time from an earlier session: "No officer's copy heard from yet" is for a copy that never was (decision 169)
	if tonumber(G.syncedAt) then return "inStep", tonumber(G.syncedAt) end
	return "unheard"
end

-- An answer can get lost: the copy that said it would send went into a fight or offline (decision 194). So while
-- another copy has more than this one, or began with a later Start over, this one asks again by itself: sooner at
-- first, then less and less often. Asked from its usual time and still behind: what's missing is older, so it asks for
-- everything (decision 198). With only raiders' copies to ask, what waits here for an officer's word has come in
-- already, and it tries a few times, no more. The copies don't all ask at once: jit is this one's own wait.
Sync.CHASE = { 45, 90, 180, 300, 600 }
Sync.CHASE_EVERY = 15
Sync.CHASE_RAIDERS = 3
local chase = { n = 0, at = 0, jit = 0 }
local startsShown = 0
function Sync.Chase()
	local G = ns.Guild()
	if not G then return end
	-- an erase or trim that has waited long enough to show: the screen hears of it
	local n = #Sync.StartsToCheck()
	if n ~= startsShown then startsShown = n; ns.Signal("Sync") end
	if not guildOK() or not ns.CanSend() then return end
	-- an erase that waited for my call and its Award
	if #Sync.WaitingStarts(G) > 0 and not Sync.CallBusy() and settle(G) > 0 then ns.Signal("Entry", nil, false); ns.Signal("Sync") end
	local mine, myN, myT = G.era and G.era.id or "", #G.log, newest(G)
	local have, haveT = Sync.Holding(G)
	-- what an officer's copy has that this one lacks, and what only raiders' have: entries, or a later Start over
	-- (start; from = an officer whose copy has it, when it's here already but nobody's word for it is)
	local officers, start, from, raiders, theirs
	for _, h in pairs(Sync.heard) do
		local off = ns.IsOfficer(h.name) == true
		if h.era == mine then
			if off then officers = officers or h.lastT > myT or h.n > myN
			else raiders = raiders or h.lastT > haveT or h.n > have end
		elseif h.era ~= "" and not E.BeforeStart(G, h.era) and not (G.leftOut and G.leftOut[h.sf]) then
			local here = G.held[h.era] or G.unverified[h.era] or G.waiting[h.era]
			if off then start, from = h.era, here and h.name or nil
			elseif not here then theirs = h.era end
		end
	end
	if raiders and Sync.CheckFull(G) then raiders = nil end
	local sure = officers or start
	if not (sure or raiders or theirs) then chase.mark = nil; return end
	local now, mark = GetTime(), (sure and myN or have) .. "|" .. mine
	-- something came in since: the wait begins again
	if chase.mark ~= mark then
		chase.n, chase.mark, chase.at, chase.jit = 0, mark, now, math.random() * (ns.AmOfficer() and 5 or 15)
		return
	end
	if not sure and chase.n >= Sync.CHASE_RAIDERS then return end
	if now - chase.at < Sync.CHASE[math.min(chase.n + 1, #Sync.CHASE)] + chase.jit or Sync.AskWait() > 0 then return end
	chase.n, chase.at = chase.n + 1, now
	if from then Sync.FetchFrom(from, { start })
	elseif start or theirs and not officers then Sync.Fetch({ start or theirs })
	else Sync.RequestMore(true) end
end

-- A version as CrownFall writes one, or nil: whatever else a message says there isn't shown (decision 196)
function Sync.CleanVersion(v)
	if type(v) ~= "string" or #v > 24 then return nil end
	return v:match("^%d+%.%d+%.%d+$") or v:match("^%d+%.%d+%.%d+%-beta%d+$")
end

-- A newer CrownFall than mine is out: chat says so once a session, and the window from then on, after a reload too, until
-- this copy is the newer one. An officer's copy says which there is: any other could name one there never was. A beta is
-- for those on one (decision 201).
function Sync.NewerVersion(ver, sender)
	ver = Sync.CleanVersion(ver)
	if not ver or ns.IsOfficer(sender) ~= true or Sync.CompareVersions(ver, ns.VERSION) ~= 1 then return end
	if ver:find("beta", 1, true) and not ns.VERSION:find("beta", 1, true) then return end
	if not Sync.newer or Sync.CompareVersions(ver, Sync.newer) == 1 then
		Sync.newer = ver
		if ns.db then ns.db.newer = ver end
		ns.Signal("Sync")
	end
	if Sync.toldNewer then return end
	Sync.toldNewer = true
	ns.Print(string.format(L["CrownFall %s is out. You have %s."], Sync.newer, ns.VERSION))
end
-- At login: what an officer's copy said in an earlier session, unless this copy has been updated since
local function keptNewer()
	local v = Sync.CleanVersion(ns.db and ns.db.newer)
	if v and Sync.CompareVersions(v, ns.VERSION) == 1 then Sync.newer = v elseif ns.db then ns.db.newer = nil end
end

-- Entries passed on by someone with no officer's fingerprint heard for them (decision 48): an officer is shown who
-- recorded what, and confirms them or leaves them out
function Sync.Unverified()
	local G = ns.Guild()
	local out = {}
	-- asks and sign-offs too (decision 197): with every officer who signed gone, a new guild master had no way to take
	-- them. An erase or a trim is on its own (Sync.StartsToCheck).
	for id, e in pairs(G and G.unverified or {}) do
		if e.k ~= "start-over" then out[#out + 1] = { e = e, from = G.from and G.from[id] } end
	end
	-- who counts as an officer and Sign-offs needed first: they matter most, and mustn't hide behind the rest
	local function first(e) return e.k == "setting" and (e.key == "officerRanks" or e.key == "signoffs") end
	table.sort(out, function(a, b)
		local x, y = first(a.e), first(b.e)
		if x ~= y then return x end
		return E.Before(a.e, b.e)
	end)
	return out
end

-- The erases and trims this officer may take or leave out: here a while, and no officer's copy has settled it since. Each
-- { e, from = whose copy sent it, unknown = the people it names whom this copy never knew as officers }
Sync.START_SHOWN = 60
local startSeen = {}
function Sync.StartsToCheck()
	local G, out = ns.Guild(), {}
	if not G or Sync.CallBusy() then return out end
	for _, e in ipairs(Sync.WaitingStarts(G)) do
		local k = e.h or e.id
		startSeen[k] = startSeen[k] or GetTime()
		if GetTime() - startSeen[k] >= Sync.START_SHOWN then
			out[#out + 1] = { e = e, from = G.from and G.from[e.id], unknown = E.UnknownSigners(G, e, ns.IsOfficer) }
		end
	end
	return out
end

-- What an officer here left out, by fingerprint, with the entry's time: it stays out when a raider's copy sends it again,
-- and comes in once an officer's copy says it holds it (decision 197). Kept with the guild's data, the newest 500.
Sync.LEFT_OUT = 500
function Sync.LeftOut(G, e) return e.h and G.leftOut and G.leftOut[e.h:sub(1, 12)] ~= nil end
local function leaveOut(G, e)
	if not e.h then return end
	G.leftOut = G.leftOut or {}
	G.leftOut[e.h:sub(1, 12)] = e.t or 0
	local list = {}
	for f, t in pairs(G.leftOut) do list[#list + 1] = { f = f, t = tonumber(t) or 0 } end
	if #list > Sync.LEFT_OUT then
		table.sort(list, function(a, b) return a.t < b.t end)
		for i = 1, #list - Sync.LEFT_OUT do G.leftOut[list[i].f] = nil end
	end
end
-- One that joined the Log after all, or is from before the guild started over, needn't be remembered
ns.Listen("Entry", function()
	local G = ns.Guild()
	if not G or not G.leftOut or not next(G.leftOut) then return end
	local start = E.StartOf(G)
	for _, e in ipairs(G.log) do if e.h then G.leftOut[e.h:sub(1, 12)] = nil end end
	if start then for f, t in pairs(G.leftOut) do if (tonumber(t) or 0) < start.t then G.leftOut[f] = nil end end end
end)

-- take: this officer vouches for them, and they join the Log (or wait for an earlier entry); else they're left out. only:
-- the ids it's about, those on screen (nil: all of Entries to check).
function Sync.Confirm(take, only)
	local G = ns.Guild()
	if not G or not ns.AmOfficer() or ns.InFight() then return 0 end
	local list = {}
	for _, x in ipairs(Sync.Unverified()) do if not only or only[x.e.id] then list[#list + 1] = x.e end end
	for _, e in ipairs(Sync.WaitingStarts(G)) do if only and only[e.id] then list[#list + 1] = e end end
	for _, e in ipairs(list) do
		if take and e.h then
			G.heard[e.h:sub(1, 12)] = true
			if G.leftOut then G.leftOut[e.h:sub(1, 12)] = nil end
		else
			leaveOut(G, e)
			for name in pairs(Sync.KEEP) do G[name][e.id] = nil end
			if G.from then G.from[e.id] = nil end
		end
	end
	local n = settle(G)
	if take then afterArrivals(G, false) end
	if n > 0 then ns.Signal("Entry", nil, false) end
	ns.Signal("Sync")
	return n
end

-- Two changes that moved the same Players after the same entry (a fork, decision 48). Every copy puts them in the
-- same order, so the Lists match; officers are told, so they can check the result and undo one if it's wrong.
function Sync.Forks()
	local G = ns.Guild()
	local out, seen = {}, ns.you and ns.you.seenForks or {}
	for _, c in ipairs(G and G.conflicts or {}) do
		if c.kind == "fork" and not seen[c.a .. ">" .. c.b] and G.byId[c.a] and G.byId[c.b] then out[#out + 1] = c end
	end
	return out
end

function Sync.SeenForks()
	if not ns.you then return end
	ns.you.seenForks = ns.you.seenForks or {}
	for _, c in ipairs(Sync.Forks()) do ns.you.seenForks[c.a .. ">" .. c.b] = true end
	ns.Signal("Sync")
end

-- ---------------------------------------------------------------- calls for bids (decision 52)

-- The call everyone in the group sees: { id, raid, item (ID), list (name), lm, secs, deadline (GetTime), paused,
-- open, raw = { [key] = { a, rep, auto, name } }, acks = { [key] = true } }. The Loot Master's copy also keeps the
-- Engine's call (for bidders) in call.e.
Sync.call = nil

local function groupChannel() return ns.Raid.Channel() end

local function sendGroup(msg, prio, opts)
	local ch = groupChannel()
	if ch then Sync.Send(msg, ch, nil, prio or "ALERT", opts) end
end

-- ---------------------------------------------------------------- who has CrownFall, and which (decision 178)

-- Shweep, 9 Dec: "can attendance notify if someone does not have crownfall or does not have the latest version of it?"
-- A copy says its version at login and on joining a group. An officer's copy also asks the group to say theirs, so a
-- reload doesn't leave it guessing. Someone who just came along gets VERSION_WAIT seconds before "No CrownFall".
Sync.VERSION_WAIT = 20
local function versionParts(v)
	if type(v) ~= "string" then return nil end
	local a, b, c, beta = v:match("^(%d+)%.(%d+)%.(%d+)%-?b?e?t?a?(%d*)")
	if not a then return nil end
	return { tonumber(a), tonumber(b), tonumber(c), tonumber(beta) or 999 }
end
-- -1, 0 or 1 as version a is older than, the same as or newer than b; nil when either isn't a version
function Sync.CompareVersions(a, b)
	local x, y = versionParts(a), versionParts(b)
	if not (x and y) then return nil end
	for i = 1, 4 do if x[i] ~= y[i] then return x[i] < y[i] and -1 or 1 end end
	return 0
end
-- The newest CrownFall heard from anyone, mine included
function Sync.NewestVersion()
	local best = versionParts(ns.VERSION) and ns.VERSION or nil
	for _, v in pairs(Sync.peers) do
		if versionParts(v) and (not best or Sync.CompareVersions(v, best) == 1) then best = v end
	end
	return best
end
-- A Player's CrownFall, from any of their characters: the newest version heard, "?" for a copy that answered a call
-- without saying which, or nil when none was heard
function Sync.VersionOf(G, pid)
	local pl = G and G.players[pid]
	if not pl then return nil end
	local found
	for key in pairs(pl.chars) do
		local v = key == E.Key(ns.Me()) and ns.VERSION or Sync.peers[key]
		if v and (not found or found == "?" or Sync.CompareVersions(v, found) == 1) then found = v end
	end
	return found
end
-- Say my version to the group; an officer's copy asks everyone in it to say theirs too
function Sync.SayVersion(ask)
	if not ns.Raid.InGroup() then return end
	ask = ask and ns.AmOfficer()
	if ask then Sync.versionAskAt = GetTime() end
	sendGroup(ask and C.Pack("V", ns.VERSION, "?") or C.Pack("V", ns.VERSION), "BULK")
end
-- Seconds left before a copy not heard from counts as none: after this copy's login, or its ask, the group gets
-- VERSION_WAIT seconds to answer
function Sync.VersionWait()
	local since = math.max(Sync.versionAskAt or 0, Sync.loginAt or 0)
	if since == 0 then return 0 end
	return math.max(0, Sync.VERSION_WAIT - (GetTime() - since))
end
local function onVersion(sender, p)
	local v = Sync.CleanVersion(p[2])
	if v then Sync.peers[E.Key(sender)] = v; Sync.NewerVersion(v, sender) end
	-- an ask: one answer from this copy covers every ask within a few seconds, and one ask from each person in
	-- ANSWER_EVERY seconds is taken
	if p[3] == "?" and E.Key(sender) ~= E.Key(ns.Me()) and not passOver("V", sender) and not Sync.versionSoon then
		Sync.versionSoon = true
		ns.After(1 + math.random() * 3, function()
			Sync.versionSoon = false
			Sync.SayVersion(false)
		end)
	end
	ns.Signal("Call")
end

-- The call's own messages after it opens (close, time left after a fight, reset) go to the group, and by whisper to
-- the Present Players outside it who were asked (the self-audit's B10)
local function sendCall(call, msg)
	sendGroup(msg)
	for _, who in ipairs(call and call.whispered or {}) do Sync.Send(msg, "WHISPER", who, "ALERT") end
end

-- Present Players of the Raid outside the group get the call by whisper (to their online character)
local function outsiders(G, r)
	local group = ns.Raid.Group()
	local out = {}
	for pid, st in pairs(r.status) do
		if st == "P" then
			local pl = G.players[pid]
			local inGroup = false
			for key in pairs(pl and pl.chars or {}) do if group[key] then inGroup = true end end
			if pl and not inGroup then
				for key, c in pairs(pl.chars) do
					local m = ns.roster[key]
					if m and m.online then out[#out + 1] = c.name:gsub(" ", "-"); break end
				end
			end
		end
	end
	return out
end

function Sync.Asked(G, r)
	local asked = {}
	for pid, st in pairs(r.status) do if st == "P" then asked[#asked + 1] = pid end end
	return asked
end

-- Does this Player have CrownFall (heard from any of their characters)?
function Sync.HasCF(G, pid)
	local pl = G.players[pid]
	if not pl then return false end
	for key in pairs(pl.chars) do
		if Sync.peers[key] or (Sync.call and Sync.call.acks[key]) then return true end
	end
	return E.Key(ns.Me()) and pl.chars[E.Key(ns.Me())] and true or false
end

-- Is this copy's own call open, or closed with its item still to be awarded? For five minutes at most (decision 197)
Sync.AWARD_WAIT = 300
function Sync.CallBusy()
	local call, G = Sync.call, ns.Guild()
	if not (call and call.e and G) then return false end
	if call.open then return true end
	local up = call.raid and G.raids[call.raid] and E.UpNow(G, call.raid)
	return (up and up.key == call.key and GetTime() - (call.closedAt or -1e9) < Sync.AWARD_WAIT) and true or false
end

-- The Loot Master calls for bids on the item up now
function Sync.StartCall(again, on)
	local G, r = ns.Guild(), ns.Raid.Mine()
	if not (G and r) then return nil, "not-running" end
	if ns.InFight() then return nil, "combat" end
	local up = E.UpNow(G, r.id)
	if not up then return nil, "no-item" end
	local lid = on or ns.Main and ns.Main.ListFor(up) or E.UsualList(G, r.set, up.item)
	if not lid then return nil, "no-list" end
	local secs = E.Fixed(G, r, "answerTime") or 60
	local call = Sync.call
	if not again or not call or call.key ~= up.key then
		local cid = E.Hex8(ns.Me() .. up.key .. GetTime())
		call = { id = cid, raid = r.id, key = up.key, item = up.item.id, istr = C.ItemString(up.item.link), itemRec = up.item,
			list = G.lists[lid].name, lid = lid, lm = ns.Me(), raw = {}, acks = {}, e = E.NewCall(cid, r.id, up.key, lid, up.item, secs) }
		Sync.call = call
	end
	call.open, call.paused, call.secs, call.deadline, call.resetBy = true, nil, secs, GetTime() + secs, nil
	call.afterFight, call.hold, call.holdUsed = nil, nil, nil
	call.unreachable = (Sync.lockdown or not ns.CanSend()) or nil
	call.e.open = true
	call.asked = Sync.Asked(G, r)
	-- raiders' copies say they have CrownFall within a few seconds; until then nobody counts as without it (decision 189)
	call.startedAt = GetTime()
	-- a call that waits (a fight, or the game refused it) goes out with the time left then, or not at all once closed
	local function msg() return C.Call(call.id, r.id, call.item, call.list, math.max(1, math.floor(Sync.Left() + 0.5)), again or false, call.istr) end
	sendGroup(msg(), nil, { call = call.id, build = msg })
	call.whispered = outsiders(G, r)
	for _, who in ipairs(call.whispered) do Sync.Send(msg(), "WHISPER", who, "ALERT", { call = call.id, build = msg }) end
	ns.Signal("Call")
	Sync.Tick()
	-- once the wait for raiders' copies is over, those not heard from show as No CrownFall, and the call may close
	ns.After(Sync.ACK_WAIT + 0.05, function()
		if Sync.call == call and call.open then
			ns.Signal("Call")
			Sync.MaybeCloseEarly()
		end
	end)
	-- my own answer, like any raider (decision 52: the Loot Master is asked too)
	Sync.OnCall(ns.Me(), { "C", call.id, r.id, tostring(call.item), call.list, tostring(secs), again and "1" or "", call.istr or "" })
	return call
end

-- Has anyone said Need: a bidder, someone the Loot Master pressed Need for, or someone not on the Lists yet?
function Sync.AnyNeed(call)
	for _, a in pairs(call.raw or {}) do if a.a == "N" then return true end end
	return call.e ~= nil and next(call.e.pressed or {}) ~= nil
end

-- Bidding ended and nobody said Need: the item goes up again on another List of the List Set, such as Off-spec, and
-- everyone Present is asked anew (decision 215; asked for on CurseForge). It's a call of its own, so every copy since
-- 0.1.0 shows it as any other; the Log keeps the first one's answers, in the entry a reset makes. The List its next
-- drop starts on stays as it was.
function Sync.CallOn(lid)
	local call, G, r = Sync.call, ns.Guild(), ns.Raid.Mine()
	if not (call and call.e and G and r) then return nil, "no-call" end
	if ns.InFight() then return nil, "combat" end
	if call.open then return nil, "call-open" end
	local up, l = E.UpNow(G, r.id), G.lists[lid]
	if not up or up.key ~= call.key then return nil, "no-item" end
	if not l or l.deleted or l.set ~= r.set or lid == call.e.list then return nil, "no-list" end
	if Sync.AnyNeed(call) then return nil, "has-need" end
	local was = G.lists[call.e.list]
	local e, why = ns.Record("ResetBids", r.id, call.key, Sync.Summary(G, call), lid, was and was.name or call.list)
	if not e then return nil, why end
	if ns.Main then ns.Main.pick[up.key] = lid end
	return Sync.StartCall(false, lid)
end

-- Everyone: a call arrived
function Sync.OnCall(sender, p)
	local c = C.ParseCall(p)
	local again = p[7] == "1"
	local G = ns.Guild()
	-- only the recording Loot Master's call opens the window, checked against the running Raid and the officer ranks
	local r = G and G.raids[c.raid]
	if G and r then
		if E.Key(r.lm) ~= E.Key(sender) and E.IsRunning(G, r.id, ns.Now()) then ns.Check("call from someone else", false, sender); return end
	elseif G and ns.IsOfficer(sender) == false then
		-- I'm a Guest in another guild's Raid (decision 221): the call is from someone in my group who isn't in my guild.
		-- Never while my own guild's Loot Master is in the group: a stranger there doesn't call for bids
		local group = ns.Raid.Group()
		local them = group[E.Key(sender)]
		if not (them and them.guild == false) then return end
		for _, o in ipairs(E.Running(G, ns.Now())) do if group[E.Key(o.lm)] then return end end
	end
	local call = Sync.call
	if not call or call.id ~= c.cid then
		call = { id = c.cid, raid = c.raid, item = c.item, list = c.list, lm = E.Display(sender), raw = {}, acks = {}, at = ns.Now() - 5 }
		Sync.call = call
	end
	call.istr = call.istr or c.istr
	call.open, call.secs, call.paused, call.resetBy, call.timeUp = true, c.secs, nil, nil, nil
	call.afterFight, call.held = nil, nil
	call.deadline = GetTime() + c.secs
	call.lid = G and r and E.ListForName(G, r.set, c.list)
	local me = E.Key(ns.Me())
	-- tell the Loot Master I have CrownFall
	if E.Key(sender) ~= me then Sync.Reply(C.Pack("K", c.cid)) end
	-- the item as it dropped, its affix included, when the Loot Master's copy sent it (decision 173)
	local item = ns.Raid.Item(call.istr or c.item)
	call.itemRec = item
	-- Present only: the Waitlist isn't asked (decision 83)
	local mine = G and E.PlayerOfChar(G, ns.Me())
	local st = r and mine and r.status[mine]
	call.myStatus = st
	call.notAsked = r and st ~= "P" or nil
	if call.notAsked or again and call.raw[me] then
		Sync.Watch(call)
		ns.Signal("Call")
		return
	end
	call.again = again
	-- the game may not have the item's details yet, such as a new tier token: they say which classes can use it, so
	-- wait for them, at most ITEM_WAIT seconds, before asking or passing (0.4.2)
	if not (item and item.name) then
		call.itemWait = true
		ns.Signal("Call")
		ns.After(Sync.ITEM_WAIT, function() if Sync.call == call and call.itemWait then Sync.Decide(call) end end)
		Sync.Tick()
		return
	end
	Sync.Decide(call)
end
Sync.ITEM_WAIT = 2

-- Whether I pass by myself or I'm asked, once the item's details are in or the wait for them is over
function Sync.Decide(call)
	call.itemWait = nil
	if Sync.call ~= call or not call.open then return end
	local G = ns.Guild()
	local r = G and G.raids[call.raid]
	local item = Sync.CallItem(call)
	-- still without them: look again when they come (Sync.ItemsIn)
	call.blind = not (item and item.name) or nil
	-- Can't use: pass automatically; Not their armor type: asked unless the guild turned that off (decision 52). When
	-- nobody in the group can use it, everyone passes by themselves and the Loot Master decides (decision 189)
	local use = item and ns.Raid.MyUse(item) or "yes"
	local ask = not G or E.Fixed(G, r, "askArmor") ~= false
	if use == "cant" or (use == "armor" and not ask) then
		Sync.Answer("P", use == "cant" and "cant" or "armor")
		Sync.Watch(call)
		return
	end
	call.myUse = use
	ns.Signal("Call")
	-- Call again asks once more, even someone who closed the window without answering
	local f = _G.CrownFallNeedOrPass
	if call.again and f and f.closedByMe == call.id then f.closedByMe = nil end
	if call.again then call.alerted = nil end
	Sync.PopUp(call)
	Sync.Tick()
end

-- The game sent item details: a call waiting for its item decides now. One decided without them passes by itself if
-- it turns out I can't use it and I haven't answered yet (0.4.2)
function Sync.ItemsIn()
	local call = Sync.call
	if not (call and call.open) then return end
	if call.itemWait then
		local it = Sync.CallItem(call)
		if it and it.name then Sync.Decide(call) end
	elseif call.blind then
		local it = Sync.CallItem(call)
		if not (it and it.name) then return end
		call.blind = nil
		if not call.raw[E.Key(ns.Me())] and ns.Raid.MyUse(it) == "cant" and Sync.Answer("P", "cant") and ns.Dialogs
			and not Sync.ShouldWatch(call) then
			ns.Dialogs.NeedOrPass(false)
		end
	end
end
ns.Listen("Items", Sync.ItemsIn)

-- The item a call is for, as it dropped (decision 173), looked up again until the game has it loaded
function Sync.CallItem(call)
	call = call or Sync.call
	if not call then return nil end
	local it = call.itemRec
	if not (it and it.name) then
		it = ns.Raid.Item(call.istr or call.item) or it
		call.itemRec = it
	end
	return it
end

-- The Need or Pass window comes up by itself: the first time for a call, and again for Call again, it plays the ready
-- check sound (unless you turned it off) and flashes the game's taskbar icon, so someone looking away doesn't miss it
-- (decision 150; Shweep, 9 Dec: "yes add the sound and flash"). Not for the Loot Master's own call: they just made it.
local READY_CHECK = 8960
function Sync.PopUp(call)
	call = call or Sync.call
	if not (ns.Dialogs and Sync.ShouldAsk(call)) then Sync.Watch(call); return end
	ns.Dialogs.NeedOrPass(true)
	if call.alerted or not ns.Dialogs.NeedOrPassShown() or E.Key(call.lm or "") == E.Key(ns.Me()) then return end
	call.alerted = true
	if not (ns.you and ns.you.callSound == false) and PlaySound then
		pcall(PlaySound, SOUNDKIT and SOUNDKIT.READY_CHECK or READY_CHECK, "Master")
	end
	if FlashClientIcon then pcall(FlashClientIcon) end
end

-- Show who's bidding during every call (decision 214; asked for on CurseForge: "Option to always show the bid window
-- when a call is open"): the window comes up without the buttons when I'm not asked or it passed for me, stays after I
-- answer, and goes shortly after bidding ends (D.CallEnded). No sound: it isn't asking anything. Closed, it stays
-- closed for that call.
function Sync.ShouldWatch(call)
	call = call or Sync.call
	if not (ns.you and ns.you.watch and call and call.open) or call.timeUp or call.itemWait then return false end
	local f = _G.CrownFallNeedOrPass
	return not (f and f.closedByMe and f.closedByMe == call.id)
end
function Sync.Watch(call)
	if not (ns.Dialogs and Sync.ShouldWatch(call)) then return end
	-- its time left counts down, and it closes by itself, though I'm not asked
	Sync.Tick()
	ns.Dialogs.NeedOrPass(true)
end

-- Should the Need or Pass window come up by itself for me? Not once I've answered or it passed by itself, not after
-- I closed it, not for the Waitlist, and not once the time is up (the self-audit's B9). Show Need or Pass still opens it.
function Sync.ShouldAsk(call)
	call = call or Sync.call
	if not (call and call.open) or call.timeUp or call.itemWait then return false end
	if call.myStatus and call.myStatus ~= "P" then return false end
	if call.raw[E.Key(ns.Me())] then return false end
	local f = _G.CrownFallNeedOrPass
	if f and f.closedByMe and f.closedByMe == call.id then return false end
	return true
end

-- Send to the group, or to the Loot Master by whisper when I'm outside the group
function Sync.Reply(msg)
	local call = Sync.call
	local inGroup = call and ns.Raid.Group()[E.Key(call.lm)]
	if inGroup and groupChannel() then sendGroup(msg)
	elseif call and call.lm and E.Key(call.lm) ~= E.Key(ns.Me()) then Sync.Send(msg, "WHISPER", call.lm:gsub(" ", "-"), "ALERT")
	elseif groupChannel() then sendGroup(msg) end
end

-- My answer: "N" or "P" (auto: why it passed by itself)
function Sync.Answer(ans, auto)
	local call = Sync.call
	if not call or not call.open then return false end
	local rep = ans == "N" and ns.Raid.Replaced(call.itemRec) or nil
	local me = ns.Me()
	Sync.OnAnswer(me, { "A", call.id, ans, rep or "", auto or "" })
	Sync.Reply(C.Answer(call.id, ans, rep, auto))
	return true
end

-- Everyone: an answer arrived (it counts only for its sender, only while the call is open). channel: how it came; the
-- Loot Master passes on to the group an answer whispered from outside it, so a copy that takes over has it (B7)
function Sync.OnAnswer(sender, p, channel)
	local a = C.ParseAnswer(p)
	local call = Sync.call
	if not call or call.id ~= a.cid or not call.open then return end
	if a.a ~= "N" and a.a ~= "P" then return end
	local key = E.Key(sender)
	local prev = call.raw[key]
	if prev and prev.a == a.a and prev.auto == a.auto then return end
	if channel == "WHISPER" and call.e then sendGroup(C.Pack("B", call.id, E.Display(sender), a.a, a.rep or "", a.auto or "")) end
	call.raw[key] = { a = a.a, rep = a.rep, auto = a.auto, name = E.Display(sender), changed = prev and prev.a == "N" and a.a == "P" or nil }
	call.acks[key] = true
	local G = ns.Guild()
	if call.e and G then E.Answer(G, call.e, sender, a.a, a.rep, a.auto) end
	-- their own answer wins over a Need pressed for them, on every copy, so a Take over agrees (decision 221)
	local pid = G and G.charIndex[key]
	if pid and call.pressed then call.pressed[pid] = nil end
	ns.Signal("Call")
	if call.e then Sync.MaybeCloseEarly() end
end

-- An answer the Loot Master passed on for someone outside the group: it counts for them, never for the Loot Master
function Sync.OnRelayed(sender, p)
	local call = Sync.call
	if not call or call.id ~= p[2] or E.Key(sender) ~= E.Key(call.lm) or not p[3] or p[3] == "" then return end
	if E.Key(p[3]) == E.Key(ns.Me()) then return end
	Sync.OnAnswer(p[3], { "A", p[2], p[4], p[5], p[6] })
end

-- The Loot Master pressed (or took back) Need for someone who said it in raid chat, without CrownFall (decision 73) or
-- whose answer never came (decision 221): every copy in the group keeps it, so a Take over carries it on (the self-audit's B7)
function Sync.PressNeed(pid)
	local call = Sync.call
	if not (call and call.e) or not E.PressNeed(call.e, pid) then return false end
	call.pressed = call.pressed or {}
	call.pressed[pid] = call.e.pressed[pid]
	sendGroup(C.Pack("P", call.id, pid, call.e.pressed[pid] and "1" or ""))
	ns.Signal("Call")
	return true
end

function Sync.OnPressed(sender, p)
	local call = Sync.call
	if not call or call.id ~= p[2] or E.Key(sender) ~= E.Key(call.lm) or not p[3] or p[3] == "" then return end
	call.pressed = call.pressed or {}
	call.pressed[p[3]] = p[4] == "1" or nil
	ns.Signal("Call")
end

function Sync.OnAck(sender, p)
	local call = Sync.call
	if call and call.id == p[2] then
		call.acks[E.Key(sender)] = true
		Sync.peers[E.Key(sender)] = Sync.peers[E.Key(sender)] or "?"
		ns.Signal("Call")
	end
end

local function hasAnswered(G, call, pid)
	if call.e and call.e.answers[pid] then return true end
	local pl = G.players[pid]
	for key in pairs(pl and pl.chars or {}) do if call.raw[key] then return true end end
	return false
end

-- How long a new call waits for raiders' copies to say they have CrownFall before it counts the rest as without it.
-- Without the wait, a call closed the moment it opened when the Loot Master's own copy passed by itself and no other
-- copy had been heard from yet (decision 189).
Sync.ACK_WAIT = 5

-- Closes early once everyone with CrownFall has answered
function Sync.MaybeCloseEarly()
	local call, G = Sync.call, ns.Guild()
	if not (call and call.e and call.open and G) then return end
	local early = Sync.AckWaiting(call)
	for _, pid in ipairs(call.asked or {}) do
		if (early or Sync.HasCF(G, pid)) and not hasAnswered(G, call, pid) then return end
	end
	Sync.Close("everyone")
end

-- Is a new call still waiting for raiders' copies to say they have CrownFall? Until then the call box lists them as
-- Waiting on, not No CrownFall (decision 189).
function Sync.AckWaiting(call)
	call = call or Sync.call
	return (call and call.startedAt and GetTime() - call.startedAt < Sync.ACK_WAIT) and true or false
end

function Sync.Close(how)
	local call = Sync.call
	if not call or not call.open or ns.InFight() then return end
	call.open = false
	call.closedHow, call.closedAt = how, GetTime()
	if call.e then
		E.Close(call.e)
		sendCall(call, C.Pack("X", call.id, how or ""))
	end
	if ns.Dialogs then ns.Dialogs.CallEnded() end
	ns.Signal("Call")
end

function Sync.OnClose(sender, p)
	local call = Sync.call
	if call and call.id == p[2] and E.Key(sender) == E.Key(call.lm) then
		call.open = false
		call.closedHow = p[3]
		if ns.Dialogs then ns.Dialogs.CallEnded() end
		ns.Signal("Call")
	end
end

-- Reset bids: every answer cleared, the window closes; the Log keeps what they said (decision 77)
function Sync.ResetBids()
	local call, G, r = Sync.call, ns.Guild(), ns.Raid.Mine()
	if not (call and call.e and G and r) then return nil, "no-call" end
	local summary = Sync.Summary(G, call)
	local e, why = ns.Record("ResetBids", r.id, call.key, summary)
	if not e then return nil, why end
	sendCall(call, C.Pack("Z", call.id, call.key))
	Sync.call = nil
	Sync.lastReset = { key = call.key, item = call.item, raid = call.raid, by = ns.Me(), at = ns.Now() }
	if ns.Dialogs then ns.Dialogs.NeedOrPass(false) end
	ns.Signal("Call")
	return e
end

function Sync.OnReset(sender, p)
	local call = Sync.call
	if call and call.id == p[2] and E.Key(sender) == E.Key(call.lm) then
		Sync.call = nil
		-- the item's key, from the message (beta4 and later) or the item up now
		local key = p[3] ~= "" and p[3] or nil
		local G = ns.Guild()
		local up = not key and G and call.raid and G.raids[call.raid] and E.UpNow(G, call.raid)
		if up and up.item and tostring(up.item.id) == tostring(call.item) then key = up.key end
		Sync.lastReset = { by = E.Display(sender), item = call.item, raid = call.raid, key = key, at = ns.Now() }
		if ns.Dialogs then ns.Dialogs.NeedOrPass(false) end
		ns.Signal("Call")
	end
end

-- The call's answers as kept in an entry, with the names of the items a Need would replace (decisions 52 and 73)
function Sync.Summary(G, call)
	local out = E.AnswerSummary(G, call.e, call.asked, Sync.NoCF(G, call))
	for _, a in ipairs(out) do
		if a.r then a.rname = ns.Raid.ReplacedNames(a.r) end
	end
	return out
end

-- Who has no CrownFall among those asked: { [pid] = true }
function Sync.NoCF(G, call)
	local r = {}
	for _, pid in ipairs(call.asked or {}) do if not Sync.HasCF(G, pid) then r[pid] = true end end
	return r
end

-- The countdown; a fight pauses it, and the Loot Master sends the time left when the fight ends (decision 80), at
-- least AFTER_FIGHT seconds (decision 157): a call that was nearly out of time when a fight started gives everyone
-- that long to answer after it, and says so. It still closes as soon as everyone has answered.
Sync.AFTER_FIGHT = 10

-- Raiders still in a fight (decision 158): the Loot Master's copy holds the countdown while anyone asked, with
-- CrownFall, who hasn't answered is in a fight, HOLD_MAX seconds a call at most in all, and tells the group who it
-- waits for ("W"). When they're out it sends the time left, at least AFTER_FIGHT seconds, as after its own fight.
Sync.HOLD_MAX = 30
-- The asked Players in the group who haven't answered and are in a fight, by name, sorted
function Sync.StillFighting(call)
	local G = ns.Guild()
	if not (G and call and call.e and UnitAffectingCombat) then return {} end
	local me = E.Key(ns.Me())
	local asked, seen, out = {}, {}, {}
	for _, pid in ipairs(call.asked or {}) do asked[pid] = true end
	for _, unit in ipairs(ns.Raid.Units()) do
		if unit ~= "player" and ns.Plain(UnitAffectingCombat(unit)) == true then
			local name = ns.Raid.UnitFullName(unit)
			local pid = name and E.Key(name) ~= me and E.PlayerOfChar(G, name)
			if pid and asked[pid] and not seen[pid] and not hasAnswered(G, call, pid) and Sync.HasCF(G, pid) then
				seen[pid] = true
				out[#out + 1] = name
			end
		end
	end
	table.sort(out)
	return out
end
-- Seconds of holding left for this call
local function holdLeft(call)
	return Sync.HOLD_MAX - (call.holdUsed or 0) - (call.hold and GetTime() - call.hold.at or 0)
end

local ticker
function Sync.Tick()
	if ticker then return end
	ticker = C_Timer and C_Timer.NewTicker and C_Timer.NewTicker(0.25, function()
		local call = Sync.call
		if not call or not call.open then
			if ticker then ticker:Cancel(); ticker = nil end
			return
		end
		if ns.InFight() then
			if not call.paused then
				call.paused = math.max(0, call.deadline - GetTime())
				if ns.Dialogs then ns.Dialogs.NeedOrPass(false, true) end
				ns.Signal("Call")
			end
			return
		end
		-- the Loot Master: hold for raiders still in a fight, or stop holding (decision 158)
		if call.e then
			local fighting = holdLeft(call) > 0 and Sync.StillFighting(call) or {}
			if #fighting > 0 then
				if not call.hold then
					call.hold = { at = GetTime() }
					if not call.paused then call.paused = math.max(0, call.deadline - GetTime()) end
				end
				local key = table.concat(fighting, ",")
				if call.hold.key ~= key then
					call.hold.key, call.hold.names, call.hold.n = key, fighting, #fighting
					sendCall(call, C.Pack("W", call.id, #fighting, table.concat(fighting, ",", 1, math.min(5, #fighting))))
					ns.Signal("Call")
				end
				return
			elseif call.hold then
				call.holdUsed = (call.holdUsed or 0) + (GetTime() - call.hold.at)
				call.hold = nil
			end
		end
		if call.paused then
			if call.e then
				-- the Loot Master: send the time that was left, or AFTER_FIGHT seconds when less was (the "1" says so)
				local left, given = call.paused, call.paused < Sync.AFTER_FIGHT
				if given then left = Sync.AFTER_FIGHT end
				call.afterFight = given and { given = left } or nil
				call.deadline = GetTime() + left
				sendCall(call, C.Pack("U", call.id, math.floor(left + 0.5), given and "1" or ""))
				call.paused = nil
				-- everyone may have answered during the fight
				ns.After(0, Sync.MaybeCloseEarly)
			elseif call.held then
				-- the Loot Master's copy holds the call for raiders still in a fight: its time left comes when they're
				-- out; if it never does, the countdown goes on by itself once the hold can't still be on
				if GetTime() - call.held.at > Sync.HOLD_MAX + 5 then
					call.deadline = GetTime() + math.max(call.paused, Sync.AFTER_FIGHT)
					call.paused, call.held = nil, nil
				end
			elseif not call.waitResume then
				call.waitResume = GetTime()
			elseif GetTime() - call.waitResume > 4 then
				call.deadline = GetTime() + call.paused
				call.paused, call.waitResume = nil, nil
			end
			if not call.paused then Sync.PopUp(call) end
			ns.Signal("Call")
			return
		end
		if GetTime() >= call.deadline then
			if call.e then Sync.Close("time") else
				call.timeUp = true
				if ns.Dialogs then ns.Dialogs.CallEnded() end
				ns.Signal("Call")
				if ticker then ticker:Cancel(); ticker = nil end
			end
			return
		end
		ns.Signal("CallTick")
	end)
end

function Sync.OnResume(sender, p)
	local call = Sync.call
	if call and call.id == p[2] and E.Key(sender) == E.Key(call.lm) then
		call.deadline = GetTime() + (tonumber(p[3]) or 0)
		-- the Loot Master's time left is the call's, though this copy's own countdown ran out meanwhile (decision 158)
		call.paused, call.waitResume, call.held, call.timeUp = nil, nil, nil, nil
		-- the Loot Master's copy gave everyone the least time after a fight (decision 157)
		call.afterFight = p[4] == "1" and { given = tonumber(p[3]) or Sync.AFTER_FIGHT } or nil
		if not ns.InFight() then Sync.PopUp(call) end
		ns.Signal("Call")
		Sync.Tick()
	end
end

-- Everyone else: the Loot Master's copy holds the call for raiders still in a fight (decision 158). The countdown
-- stops here too until its time left comes, and the window says who it waits for.
function Sync.OnHold(sender, p)
	local call = Sync.call
	if not (call and call.open and call.id == p[2] and not call.e and E.Key(sender) == E.Key(call.lm)) then return end
	if not call.paused then call.paused = math.max(0, (call.deadline or GetTime()) - GetTime()) end
	local names = {}
	for n in (p[4] or ""):gmatch("[^,]+") do names[#names + 1] = n end
	call.held = { at = GetTime(), n = tonumber(p[3]) or #names, names = names }
	call.timeUp, call.waitResume = nil, nil
	if not ns.InFight() then Sync.PopUp(call) end
	ns.Signal("Call")
	Sync.Tick()
end

-- Who the call waits for, "Kael Dusk and Dain Holt" or "A, B, C, D, E and 3 more"
local function waitingFor(names, n)
	names = names or {}
	n = math.max(n or #names, #names)
	if n > #names and #names > 0 then return string.format(L["%s and %d more"], table.concat(names, ", "), n - #names) end
	return C.AndList(names)
end

-- The line while the call is held for raiders still in a fight (decision 158), nil otherwise. lm: the Loot Master's
-- call box's longer words.
function Sync.HoldLine(lm)
	local call = Sync.call
	if not (call and call.open) then return nil end
	if call.e and call.hold then
		local who = waitingFor(call.hold.names, call.hold.n)
		if lm then
			return string.format(L["Paused for %s, still in combat. The countdown continues once they're out, or after %d seconds at most."], who, Sync.HOLD_MAX)
		end
		return string.format(L["Paused for %s, still in combat. The countdown continues once they're out."], who)
	elseif call.held and not call.e then
		return string.format(L["Paused for %s, still in combat. The countdown continues once they're out."], waitingFor(call.held.names, call.held.n))
	end
	return nil
end

-- A raider's copy: the call stays in view until its Award arrives (decision 80)
ns.Listen("Entry", function()
	local call, G = Sync.call, ns.Guild()
	if not (call and not call.e and G) then return end
	for i = #G.log, math.max(1, #G.log - 30), -1 do
		local e = G.log[i]
		if (e.k == "award" or e.k == "award-no-suicide") and e.raid == call.raid and (e.t or 0) >= (call.at or 0) and not G.undone[e.id] then
			Sync.Done(); return
		end
	end
end)

-- A reset's line goes once its item is settled: an Award or an Award Without Suicide of it, after a new call or with
-- none (the self-audit's C8)
ns.Listen("Entry", function()
	local lr, G = Sync.lastReset, ns.Guild()
	if not (lr and G) then return end
	for i = #G.log, math.max(1, #G.log - 50), -1 do
		local e = G.log[i]
		if (e.t or 0) < (lr.at or 0) - 5 then break end
		if (e.k == "award" or e.k == "award-no-suicide") and not G.undone[e.id] and e.raid == lr.raid
			and ((lr.key and e.key == lr.key) or (not lr.key and (e.t or 0) >= (lr.at or 0) and type(e.item) == "table" and tostring(e.item.id) == tostring(lr.item))) then
			Sync.lastReset = nil
			ns.Signal("Call")
			return
		end
	end
end)

-- After a Take over the open call carries on with its answers (decision 70): the new Loot Master's copy takes it up,
-- the old one's lets it go, and everyone follows the new Loot Master's close and reset
function Sync.FollowLM()
	local call, G = Sync.call, ns.Guild()
	if not (call and G) then return end
	local r = G.raids[call.raid]
	if not r or E.Key(r.lm) == E.Key(call.lm) then return end
	call.lm = r.lm
	if E.Key(r.lm) == E.Key(ns.Me()) then
		local up = E.UpNow(G, r.id)
		if up and tostring(up.item.id) == tostring(call.item) then
			local lid = call.lid or E.ListForName(G, r.set, call.list)
			call.key, call.lid = up.key, lid
			call.e = E.NewCall(call.id, r.id, up.key, lid, up.item, call.secs or 60)
			call.asked = Sync.Asked(G, r)
			call.whispered = outsiders(G, r)
			for _, a in pairs(call.raw) do E.Answer(G, call.e, a.name, a.a, a.rep, a.auto) end
			for pid, on in pairs(call.pressed or {}) do if on then call.e.pressed[pid] = true end end
			if not call.open then E.Close(call.e) end
		end
	else
		call.e, call.key = nil, nil
	end
	ns.Signal("Call")
end
ns.Listen("Entry", function() Sync.FollowLM() end)

-- After the Award: the call is done
function Sync.Done()
	Sync.call = nil
	Sync.lastReset = nil
	if ns.Dialogs then ns.Dialogs.NeedOrPass(false) end
	ns.Signal("Call")
end

-- The line for a call a fight paused near its end (decision 157), while it's open: nil otherwise
function Sync.AfterFightLine()
	local call = Sync.call
	local af = call and call.open and not call.timeUp and not call.paused and call.afterFight
	if not af then return nil end
	return string.format(L["Combat paused this call, so everyone gets %d seconds to answer."], af.given)
end

-- Seconds left in the call
function Sync.Left()
	local call = Sync.call
	if not call or not call.open then return 0 end
	if call.paused then return call.paused end
	return math.max(0, (call.deadline or 0) - GetTime())
end

-- ---------------------------------------------------------------- receiving

-- The next piece of an answer to this copy's own ask: it's still catching up
ns.On("CHAT_MSG_ADDON", function(_, prefix, text, channel, sender)
	if prefix ~= ns.PREFIX then return end
	text, sender = ns.Plain(text), ns.Plain(sender)
	if type(text) ~= "string" or type(sender) ~= "string" then return end
	local mark = text:byte(1)
	if mark ~= 1 and mark ~= 2 then return end
	local who = E.Key(ns.StripRealm(Ambiguate and Ambiguate(sender, "none") or sender))
	if not who then return end
	local k, now = who .. ">" .. tostring(channel), GetTime()
	if mark == 1 then pieces[k] = { at = now, rid = text:match("^E|([^|]*)|", 2) } end
	local c = pieces[k]
	if c then c.last = now end
	if c and c.rid and c.rid ~= "-" then noteSender(who) end
	if c and c.rid and c.rid == Sync.myRequest and Sync.catching then Sync.comingAt, Sync.catching.last = now, now end
end)

local GUILD_ONLY = { E = true, H = true, Q = true, R = true, S = true, J = true, Y = true, O = true }
function Sync:OnComm(prefix, text, channel, sender)
	if prefix ~= ns.PREFIX or type(text) ~= "string" then return end
	sender = ns.Plain(sender)
	if type(sender) ~= "string" then return end
	sender = E.Display(ns.StripRealm(sender))
	if not sender then return end
	if E.Key(sender) == E.Key(ns.Me()) then return end
	local kind = text:sub(1, 1)
	-- the guild's Log goes over the guild channel alone (decision 196)
	if GUILD_ONLY[kind] and channel ~= "GUILD" then return end
	local c = #text > 255 and pieces[E.Key(sender) .. ">" .. channel]
	local began = c and c.at or GetTime()
	if c then c.done = true end
	local row = noteGot(sender, channel, text, began)
	local ok, err = pcall(function()
		if kind == "E" then
			local rid, payload = text:match("^E|([^|]*)|(.*)$")
			if payload then onEntries(sender, rid, payload, began, row) end
			return
		end
		local _, p = C.Unpack(text)
		if kind == "H" then onHello(sender, p)
		elseif kind == "Q" then onRequest(sender, p)
		elseif kind == "C" then Sync.OnCall(sender, p)
		elseif kind == "A" then Sync.OnAnswer(sender, p, channel)
		elseif kind == "K" then Sync.OnAck(sender, p)
		elseif kind == "X" then Sync.OnClose(sender, p)
		elseif kind == "Z" then Sync.OnReset(sender, p)
		elseif kind == "U" then Sync.OnResume(sender, p)
		elseif kind == "W" then Sync.OnHold(sender, p)
		elseif kind == "V" then onVersion(sender, p)
		elseif kind == "R" then onFetch(sender, p)
		elseif kind == "S" or kind == "J" then onClaim(sender, p)
		elseif kind == "Y" then onAsk(sender, p)
		elseif kind == "O" then onVouch(sender, p)
		elseif kind == "B" then Sync.OnRelayed(sender, p)
		elseif kind == "P" then Sync.OnPressed(sender, p)
		end
	end)
	show(row)
	if not ok then ns.Error(err) end
end

local loggedIn, greeted
local function setFloor()
	local G = ns.Guild()
	Sync.floorT = G and math.min(newest(G), tonumber(G.stepT) or newest(G)) or nil
	noteStart()
	mayMiss()
end

-- Another guild: what was heard and asked belongs to the one before (decision 198)
local guildWas
local function newGuild()
	local key = ns.GuildKey()
	if key and guildWas and key ~= guildWas then
		Sync.peers, Sync.copies, Sync.heard = {}, {}, {}
		Sync.inStepAt, Sync.catching, Sync.askedSince, Sync.wideAt, Sync.requested, Sync.checked = nil, nil, nil, nil, nil, nil
		Sync.wideN, Sync.officerHelloAt, Sync.comingAt, Sync.myRequest, Sync.askedAt = nil, nil, nil, nil, nil
		Sync.askOut = nil
		for _, t in ipairs({ answering, fetched, fetchedFrom, askedAbout, vouching, aired, plain, mine, pieces, senders, sending, at, helpWith }) do
			for k in pairs(t) do t[k] = nil end
		end
		for _, t in pairs(takenFrom) do for k in pairs(t) do t[k] = nil end end
		for i = #long, 1, -1 do long[i] = nil end
		if longNow and longNow.text then longNow = nil end
		for i = #outbox, 1, -1 do if outbox[i][2] == "GUILD" then table.remove(outbox, i) end end
		greeted = false
	end
	guildWas = key or guildWas
	setFloor()
end
ns.Listen("GuildChanged", newGuild)

-- Hello at login (decision 156): once the guild roster is read, so this copy knows who the officers are, and at the
-- latest 8 seconds in. A copy with nothing in its Log yet (a fresh install) asks for everything at once rather than
-- waiting for a hello back.
local function greet()
	if greeted or not loggedIn or not guildOK() then return end
	greeted = true
	Sync.Hello()
	local G = ns.Guild()
	if G and #G.log == 0 and next(G.held) == nil then Sync.Request(0) end
end
local function greetSoon() if loggedIn and not greeted then ns.After(0.5, greet) end end
ns.Listen("Roster", greetSoon)
ns.Listen("GuildChanged", greetSoon)

ns.Listen("Login", function()
	newGuild()
	keptNewer()
	loggedIn = true
	Sync.loginAt = GetTime()
	if Sync.RegisterComm then Sync:RegisterComm(ns.PREFIX, "OnComm") end
	if ns.rosterRead then greetSoon() end
	ns.After(8, greet)
	ns.After(12, function() Sync.SayVersion(true) end)
	if C_Timer and C_Timer.NewTicker then
		C_Timer.NewTicker(Sync.FLUSH_EVERY, function() pcall(Sync.Flush) end)
		C_Timer.NewTicker(Sync.CHASE_EVERY, function() pcall(Sync.Chase) end)
	end
end)

-- Leaving an instance: compare copies (decision 48)
local wasInInstance
ns.On("PLAYER_ENTERING_WORLD", function()
	local inside = IsInInstance and IsInInstance()
	if wasInInstance and not inside then ns.After(5, Sync.Hello) end
	wasInInstance = inside
end)

-- Joining a group: say I have CrownFall, and which (an officer's copy asks the group too, decision 178)
ns.On("GROUP_JOINED", function() ns.After(3, function() Sync.SayVersion(true) end) end)
