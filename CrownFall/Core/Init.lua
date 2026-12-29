-- CrownFall Init: the namespace, saved data per guild and your own settings, schema upgrades, events, the load check,
-- the record of what the game allowed (decision 32), clocks (decision 43) and the readable copy written into the saved
-- file at logout or reload (decision 92).
local ADDON, ns = ...
local L = ns.L
local E, C = ns.Engine, ns.Codec

ns.loaded = ns.loaded or {}
ns.loaded.Init = true
ns.loaded.Locale = ns.L and true or nil
ns.FILES = { "Locale", "Init", "Engine", "Codec", "Raid", "Sync", "Slash", "Main", "Dialogs", "Minimap" }
ns.SCHEMA = 1
ns.PREFIX = "CrownFall"

local getMeta = (C_AddOns and C_AddOns.GetAddOnMetadata) or GetAddOnMetadata
ns.VERSION = (getMeta and getMeta(ADDON, "Version")) or "?"

-- ---------------------------------------------------------------- events and messages

local frame = CreateFrame("Frame")
ns.frame = frame
local handlers = {}

function ns.Error(err)
	ns.lastError = tostring(err)
	local h = geterrorhandler and geterrorhandler()
	if h then h(err) end
end

function ns.On(event, fn)
	if not handlers[event] then
		handlers[event] = {}
		pcall(frame.RegisterEvent, frame, event)
	end
	local list = handlers[event]
	list[#list + 1] = fn
end

frame:SetScript("OnEvent", function(_, event, ...)
	local list = handlers[event]
	if not list then return end
	for i = 1, #list do
		local ok, err = pcall(list[i], event, ...)
		if not ok then ns.Error(err) end
	end
end)

local listeners = {}
function ns.Listen(msg, fn)
	listeners[msg] = listeners[msg] or {}
	local l = listeners[msg]
	l[#l + 1] = fn
end
function ns.Signal(msg, ...)
	local l = listeners[msg]
	if not l then return end
	for i = 1, #l do
		local ok, err = pcall(l[i], ...)
		if not ok then ns.Error(err) end
	end
end

function ns.After(secs, fn)
	if C_Timer and C_Timer.After then C_Timer.After(secs, function()
		local ok, err = pcall(fn)
		if not ok then ns.Error(err) end
	end) end
end

function ns.Print(msg)
	local f = DEFAULT_CHAT_FRAME
	if f and f.AddMessage then f:AddMessage("|cffe6b35a" .. L["CrownFall"] .. "|r: " .. tostring(msg)) end
end

-- A secret value is never read: an answer that can't be read is a no, never a yes
function ns.Plain(v)
	if issecretvalue and issecretvalue(v) then return nil end
	return v
end

-- A name with this realm's name on the end ("Thalos-Brightward-Forever") without it, so it matches the roster and the
-- Log (the self-audit's B12). A name from another realm keeps its realm.
function ns.StripRealm(name)
	if type(name) ~= "string" then return name end
	for _, realm in ipairs({ GetNormalizedRealmName and ns.Plain(GetNormalizedRealmName()),
		GetRealmName and type(ns.Plain(GetRealmName())) == "string" and ns.Plain(GetRealmName()):gsub("[%s%-]", "") or nil }) do
		if type(realm) == "string" and realm ~= "" and #name > #realm + 1 and name:sub(-#realm - 1):lower() == ("-" .. realm):lower() then
			return name:sub(1, -#realm - 2)
		end
	end
	return name
end

-- ---------------------------------------------------------------- combat and the game's restrictions

local R = Enum and Enum.AddOnRestrictionType
local function restricted(kind)
	if not (C_RestrictedActions and C_RestrictedActions.IsAddOnRestrictionActive and R and R[kind]) then return false end
	local ok, active = pcall(C_RestrictedActions.IsAddOnRestrictionActive, R[kind])
	return ok and active == true
end
ns.Restricted = restricted

-- In combat or a boss fight: CrownFall does nothing then
function ns.InFight()
	if InCombatLockdown and InCombatLockdown() then return true end
	if UnitAffectingCombat and ns.Plain(UnitAffectingCombat("player")) then return true end
	return restricted("Combat") or restricted("Encounter")
end

-- Addon messages can go out (decision 32: checked as it runs)
function ns.CanSend()
	return not ns.InFight() and not restricted("Chat")
end

-- ---------------------------------------------------------------- saved data

ns.YOU_DEFAULTS = {
	combat = "fade",       -- In combat: fade the window out, or keep it on screen, locked
	crown = "raids",       -- Show the crown button: always, raids, never (decision 45)
	mini = false,          -- the mini panel is open (Minimize or the crown's menu); it stays, across a reload, until closed (decision 96)
	keepCrown = false,     -- a click on the crown closed its panel: the crown stays until Close or Hide the crown (decision 141)
	crownLocked = false,   -- Lock the crown, from its right-click menu: it can't be dragged (decision 152)
	corner = "downright",  -- the way the mini panel opens from the crown: downright, downleft, upright, upleft (decision 112)
	winScale = 1,          -- the main window's size, with its pop-ups and Need or Pass: 0.8 to 1.25 (decision 153)
	crownScale = 1,        -- the crown and mini panel's size: 0.8 to 1.25 (decision 153)
	post = true,           -- Post the winner in raid chat for me (decision 89)
	callSound = true,      -- the ready check sound when Need or Pass comes up by itself (decision 150)
	watch = false,         -- Show who's bidding during every call (decision 214)
	postLoot = false,      -- Post boss loot in raid chat for me (decision 218)
	ourRaid = false,       -- Only our raid (decision 53)
	settingsTab = "guild", -- the last Settings sub tab
	minimap = { hide = false },
}

local function fill(t, defaults)
	for k, v in pairs(defaults) do
		if t[k] == nil then t[k] = E.Copy(v) end
	end
end

local function loadSaved()
	if type(CrownFallDB) ~= "table" then CrownFallDB = {} end
	local db = CrownFallDB
	db.schema = db.schema or ns.SCHEMA
	db.guilds = type(db.guilds) == "table" and db.guilds or {}
	db.you = type(db.you) == "table" and db.you or {}
	db.checks = type(db.checks) == "table" and db.checks or {}
	fill(db.you, ns.YOU_DEFAULTS)
	-- schema upgrades go here, one step at a time (schema 1 is the first)
	db.schema = ns.SCHEMA
	ns.db, ns.you = db, db.you
end

-- ---------------------------------------------------------------- who I am, my guild

function ns.Me()
	local first, last = UnitName("player")
	first, last = ns.Plain(first), ns.Plain(last)
	if first and last and last ~= "" then ns.me = E.Display(first .. " " .. last)
	elseif first then ns.me = E.Display(first) end
	return ns.me or "?"
end

function ns.GuildKey()
	if not (IsInGuild and IsInGuild()) then return nil end
	local name, _, rank, realm = GetGuildInfo("player")
	name, rank = ns.Plain(name), ns.Plain(rank)
	if not name then return ns.lastGuildKey end
	realm = ns.Plain(realm) or (GetNormalizedRealmName and GetNormalizedRealmName()) or ""
	ns.myRank = rank
	ns.guildName = name
	ns.lastGuildKey = name .. "-" .. realm
	return ns.lastGuildKey
end

local current, currentKey
-- The current guild's data, worked out from its Log once per session (nil outside a guild)
function ns.Guild()
	local key = ns.GuildKey()
	if not key or not ns.db then return nil end
	if currentKey == key and current then return current end
	local G = ns.db.guilds[key]
	if type(G) ~= "table" then
		G = E.NewGuild()
		ns.db.guilds[key] = G
	end
	G.log = G.log or {}
	G.held, G.unverified, G.heard = G.held or {}, G.unverified or {}, G.heard or {}
	G.waiting, G.from = G.waiting or {}, G.from or {}
	G.eraVouch = nil -- whose copies said they started over: this session's word only (decision 196)
	ns.SetAside(G, ns.Now())
	G.anchor = ns.WeekAnchor() or G.anchor
	E.Rebuild(G, ns.Now())
	current, currentKey = G, key
	return G
end

function ns.Now() return GetServerTime and GetServerTime() or 0 end

-- Damaged entries in the saved data (from an old bug, or a hand edit) are moved aside into G.setAside, kept, so the
-- rest of the guild's data loads (the self-audit's A6). Returns how many.
function ns.SetAside(G, now)
	local keep, n, dropped = {}, 0, 0
	G.setAside = type(G.setAside) == "table" and G.setAside or {}
	for _, e in ipairs(type(G.log) == "table" and G.log or {}) do
		local ok, why = E.ValidEntry(e, now)
		if ok then keep[#keep + 1] = e
		else
			n = n + 1
			if #G.setAside < 200 then G.setAside[#G.setAside + 1] = { why = why, e = e } end
		end
	end
	if n > 0 or type(G.log) ~= "table" then G.log = keep end
	for _, name in ipairs({ "held", "unverified", "waiting" }) do
		if type(G[name]) ~= "table" then G[name] = {} end
		for id, e in pairs(G[name]) do
			if not E.ValidEntry(e, now) or e.id ~= id then G[name][id] = nil; dropped = dropped + 1 end
		end
	end
	if type(G.heard) ~= "table" then G.heard = {} end
	if type(G.from) ~= "table" then G.from = {} end
	if n + dropped > 0 then ns.Check("saved entries readable", false, n .. " set aside, " .. dropped .. " dropped") end
	if n > 0 then
		ns.After(10, function()
			ns.Print(n == 1 and L["CrownFall skipped a damaged entry in your save file so the rest could load. Nothing else changed."]
				or string.format(L["CrownFall skipped %d damaged entries in your save file so the rest could load. Nothing else changed."], n))
		end)
	end
	return n
end

-- ---------------------------------------------------------------- the saved file check (decision 170)

-- Once each session, in the background and newest first, each saved Log entry's fingerprint is worked out again. One
-- that doesn't match was changed outside the game, by hand or by damage: it's set aside as a damaged one is (kept in
-- the saved file), the Lists are worked out without it, and the other copies are asked for the real one. The saved
-- fingerprint is the real one's, which this copy took before, so the real one counts when it comes back and nothing
-- else can. An entry with no fingerprint is skipped. It waits out combat and an open call for bids. Many that don't
-- match point to a CrownFall bug, not a hand edit: then nothing changes (the safety stop), and one alone never trips it.
ns.SAVED_CHECK = { wait = 20, every = 0.25, per = 8, most = 20, ratio = 20 }
local savedCheck = setmetatable({}, { __mode = "k" })

local function checkWaits()
	local call = ns.Sync and ns.Sync.call
	return ns.InFight() or (call and call.open) or false
end

local function finishCheck(job)
	job.over = true
	local G, bad, S = job.G, job.bad, ns.SAVED_CHECK
	local n = #bad
	if n > S.most or (n >= 2 and n * S.ratio > job.checked) then
		ns.Check("saved file check", false, string.format("stopped: %d of %d checked didn't match, nothing changed", n, job.checked))
		ns.Print(string.format(L["CrownFall couldn't check %d of your saved entries. Nothing was changed. Please tell your officers, and include what /cf checks shows."], n))
		return
	end
	-- only those still in the Log (a Start over may have dropped one since)
	local drop, ids = {}, {}
	for _, e in ipairs(bad) do
		local i = G.index and G.index[e.id]
		if i and G.log[i] == e then drop[e] = true; ids[#ids + 1] = e.id end
	end
	if #ids == 0 then
		ns.Check("saved file check", true, job.checked .. " checked")
		return
	end
	G.setAside = type(G.setAside) == "table" and G.setAside or {}
	local j = 0
	for i = 1, #G.log do
		local e = G.log[i]
		if drop[e] then
			if #G.setAside < 200 then G.setAside[#G.setAside + 1] = { why = "changed", e = e } end
			-- this copy took the real one before, and its saved fingerprint says which: only the real one matches it, so
			-- it counts as soon as any copy sends it back
			G.heard = type(G.heard) == "table" and G.heard or {}
			G.heard[e.h:sub(1, 12)] = true
		else
			j = j + 1
			G.log[j] = e
		end
	end
	for i = #G.log, j + 1, -1 do G.log[i] = nil end
	E.Rebuild(G, ns.Now())
	ns.Check("saved file check", false, string.format("%d of %d checked didn't match, set aside", #ids, job.checked))
	ns.Print(#ids == 1 and L["Your save file was edited outside the game, so CrownFall skipped 1 entry. It's asking your guild for the original."]
		or string.format(L["Your save file was edited outside the game, so CrownFall skipped %d entries. It's asking your guild for the originals."], #ids))
	-- twelve to a message (Sync.Fetch), a couple of seconds apart
	for k = 0, math.ceil(#ids / 12) - 1 do
		ns.After(k * 2, function() if ns.Sync and ns.Guild() == G then ns.Sync.Fetch(ids) end end)
	end
	ns.Signal("Entry", nil, false)
end

-- Start the check for this guild's data, once a session. Returns the job (for the tests).
function ns.SavedCheck(G)
	G = G or ns.Guild()
	if not G or savedCheck[G] then return G and savedCheck[G] end
	local todo = {}
	for i = #G.log, 1, -1 do
		local e = G.log[i]
		if type(e) == "table" and type(e.h) == "string" then todo[#todo + 1] = e end
	end
	local job = { G = G, todo = todo, at = 1, checked = 0, bad = {} }
	savedCheck[G] = job
	local S = ns.SAVED_CHECK
	local function step()
		if job.over then return end
		if ns.Guild() ~= G then job.over = true; return end
		if checkWaits() then ns.After(1, step); return end
		for _ = 1, S.per do
			local e = todo[job.at]
			if not e then return finishCheck(job) end
			job.at, job.checked = job.at + 1, job.checked + 1
			if C.Fingerprint(e) ~= e.h then
				job.bad[#job.bad + 1] = e
				if #job.bad > S.most then return finishCheck(job) end
			end
		end
		ns.After(S.every, step)
	end
	ns.After(0, step)
	return job
end

-- For the tests: as if a new session began, so the check runs again
function ns.SavedCheckForget() savedCheck = setmetatable({}, { __mode = "k" }) end

-- After login, once the guild is known (the roster can take a while)
local checkTries = 0
local function beginCheck()
	if ns.Guild() then ns.SavedCheck(); return end
	checkTries = checkTries + 1
	if checkTries < 10 then ns.After(30, beginCheck) end
end
ns.Listen("Login", function() ns.After(ns.SAVED_CHECK.wait, beginCheck) end)

function ns.WeekAnchor()
	if C_DateAndTime and C_DateAndTime.GetWeeklyResetStartTime then
		local ok, t = pcall(C_DateAndTime.GetWeeklyResetStartTime)
		if ok and type(t) == "number" and t > 0 then return t end
	end
	return nil
end
function ns.CurWeek()
	local G = ns.Guild()
	return E.Week(ns.Now(), G and G.anchor or ns.WeekAnchor())
end

function ns.Ctx()
	local G = ns.Guild()
	return { me = ns.Me(), now = ns.Now(), rank = ns.myRank, anchor = G and G.anchor, salt = math.random(1, 1000000) }
end

-- ---------------------------------------------------------------- officers (decision 79)

ns.roster = {}
function ns.ReadRoster()
	if not (GetNumGuildMembers and GetGuildRosterInfo) then return end
	local n = GetNumGuildMembers() or 0
	if n == 0 then return end
	local r = {}
	-- the officer note only when the game lets me see it (decision 95)
	local canOfficer = C_GuildInfo and C_GuildInfo.CanViewOfficerNote or CanViewOfficerNote
	local ok, seeOfficer = pcall(canOfficer or function() return false end)
	seeOfficer = ok and ns.Plain(seeOfficer) == true
	for i = 1, n do
		local name, rankName, rank, level, _, _, note, onote, online, _, class = GetGuildRosterInfo(i)
		name = ns.StripRealm(ns.Plain(name))
		if name then
			local key = E.Key(name)
			note, onote = ns.Plain(note), seeOfficer and ns.Plain(onote) or nil
			r[key] = { name = E.Display(name), rank = ns.Plain(rank), rankName = ns.Plain(rankName), class = ns.Plain(class), online = ns.Plain(online), level = ns.Plain(level),
				note = type(note) == "string" and note ~= "" and note or nil, onote = type(onote) == "string" and onote ~= "" and onote or nil }
		end
	end
	-- whose alt each member's notes say they are, among guild members (decision 95): a roster key, a suggestion only
	local first = {}
	for key in pairs(r) do
		local f = key:match("^(%S+)")
		if f then first[f] = first[f] == nil and key or false end
	end
	local function find(text)
		local k = E.Key(text)
		if not k then return nil end
		if r[k] then return k end
		return not k:find(" ") and first[k] or nil
	end
	for key, m in pairs(r) do
		if m.note or m.onote then m.noteMain = C.NoteMain(m.onote, find, key) or C.NoteMain(m.note, find, key) end
	end
	ns.roster = r
	ns.rosterRead = true
	ns.Signal("Roster")
end

-- true, false, or nil while the guild roster hasn't said
function ns.IsOfficer(name)
	local G = ns.Guild()
	local key = E.Key(name)
	if not G or not key then return nil end
	if key == E.Key(ns.Me()) and ns.myRank ~= nil then return E.IsOfficerRank(G, ns.myRank) end
	local m = ns.roster[key]
	if not m then
		if not ns.rosterRead then return nil end
		return false
	end
	return E.IsOfficerRank(G, m.rank)
end

-- For an entry's recorder (decision 98): true, false (on the roster with a rank that isn't an officer's), or nil when
-- CrownFall can't tell yet (no roster yet, no row for them, or a rank that can't be read)
function ns.RecorderIsOfficer(name)
	local key = E.Key(name)
	if key and key ~= E.Key(ns.Me()) then
		local m = ns.roster[key]
		if not m or m.rank == nil then return nil end
	end
	return ns.IsOfficer(name)
end

-- Someone's guild rank number today (0 is the guild master), or nil when it can't be told
function ns.RankOf(name)
	local key = E.Key(name)
	if not key then return nil end
	if key == E.Key(ns.Me()) and ns.myRank ~= nil then return ns.myRank end
	local m = ns.roster[key]
	return m and m.rank or nil
end

function ns.AmOfficer()
	local G = ns.Guild()
	return G and ns.myRank ~= nil and E.IsOfficerRank(G, ns.myRank) or false
end

-- The guild's ranks, in the guild's order: { { n = number, name = , count = } }
function ns.Ranks()
	local r = {}
	local num = GuildControlGetNumRanks and GuildControlGetNumRanks() or 0
	for i = 1, num do
		local name = GuildControlGetRankName and ns.Plain(GuildControlGetRankName(i))
		r[#r + 1] = { n = i - 1, name = name or (L["Rank"] .. " " .. i), count = 0 }
	end
	for _, m in pairs(ns.roster) do
		if m.rank and r[m.rank + 1] then r[m.rank + 1].count = r[m.rank + 1].count + 1 end
	end
	return r
end
C.RankName = function(n)
	local name = GuildControlGetRankName and ns.Plain(GuildControlGetRankName(n + 1))
	return name or (L["rank"] .. " " .. tostring(n))
end

-- ---------------------------------------------------------------- recording

-- Record an entry through an Engine action. Nothing in combat. Returns the entry, or nil and why.
function ns.Record(action, ...)
	local G = ns.Guild()
	if not G then return nil, "no-guild" end
	if ns.InFight() then return nil, "combat" end
	local fn = E[action]
	if not fn then return nil, "unknown" end
	local e, why, extra = fn(G, ns.Ctx(), ...)
	if e then ns.Signal("Entry", e, true) end
	return e, why, extra
end

-- Add entries that arrived or were imported
function ns.AddEntries(list, quiet)
	local G = ns.Guild()
	if not G or ns.InFight() then return 0 end
	local n = 0
	E.Batch(G, ns.Now(), function()
		for _, e in ipairs(list) do
			-- its fingerprint is worked out here, whatever the string says (decision 196)
			if type(e) == "table" then e.h = C.Fingerprint(e) or e.h end
			if E.Add(G, e, ns.Now()) then
				n = n + 1
				E.Vouch(G, e)
			end
		end
	end)
	if n > 0 and not quiet then ns.Signal("Entry", nil, false) end
	return n
end

-- A pasted string waits here until its import is signed off (decision 114); then its entries join, and they spread to
-- the other copies as any entry does. Withdrawn, or a week old, it's let go.
function ns.KeepImport(hash, log)
	local G = ns.Guild()
	if not G or type(hash) ~= "string" then return end
	G.imports = G.imports or {}
	G.imports[hash] = log
end
function ns.FlushImports()
	local G = ns.Guild()
	if not G or not G.imports or ns.InFight() then return 0 end
	local n = 0
	for hash, log in pairs(G.imports) do
		local a
		for _, x in pairs(G.asks or {}) do if x.what == "import" and x.hash == hash then a = x end end
		if a and a.done then
			G.imports[hash] = nil
			n = n + ns.AddEntries(log, true)
			ns.Print(string.format(L["Every sign-off is in, so %s's string was imported, with %s you didn't have."], tostring(a.from or "?"), ns.Codec.Entries(n)))
		elseif not a or not E.AskOpen(a, ns.Now()) then
			if a then G.imports[hash] = nil end
		end
	end
	if n > 0 then ns.Signal("Entry", nil, false) end
	return n
end
ns.Listen("Entry", function() if ns.Guild() and ns.Guild().imports and next(ns.Guild().imports) then ns.After(0, ns.FlushImports) end end)

-- ---------------------------------------------------------------- what the game allowed (decision 32)

function ns.Check(name, ok, detail)
	local db = ns.db
	if not db then return end
	local c = db.checks[name]
	if not c then c = { yes = 0, no = 0 }; db.checks[name] = c end
	if ok then c.yes = c.yes + 1 else c.no = c.no + 1 end
	c.last, c.t, c.ok = detail and tostring(detail) or nil, ns.Now(), ok and true or false
end

-- ---------------------------------------------------------------- clocks (decisions 43 and 65)

-- The realm's offset from the server clock, from the game's own calendar time
function ns.RealmOffset()
	if ns.offset then return ns.offset end
	if C_DateAndTime and C_DateAndTime.GetCurrentCalendarTime then
		local ok, c = pcall(C_DateAndTime.GetCurrentCalendarTime)
		if ok and type(c) == "table" and c.year then
			local realm = C.Epoch(c.year, c.month, c.monthDay, c.hour, c.minute)
			local off = realm - ns.Now()
			ns.offset = math.floor(off / 900 + 0.5) * 900
			ns.Check("realm offset", true, ns.offset)
			return ns.offset
		end
	end
	return 0
end

local function cvar(name)
	if C_CVar and C_CVar.GetCVarBool then return C_CVar.GetCVarBool(name) end
	if GetCVarBool then return GetCVarBool(name) end
	return false
end

function ns.ClockKind()
	return cvar("timeMgrUseLocalTime") and "local" or "realm", cvar("timeMgrUseMilitaryTime") and 24 or 12
end

local function hm(c, h24)
	if h24 then return string.format("%02d:%02d", c.hour, c.min) end
	local h = c.hour % 12
	if h == 0 then h = 12 end
	return string.format("%d:%02d %s", h, c.min, c.hour < 12 and L["am"] or L["pm"])
end

local function civilFor(t, kind)
	if kind == "local" and date then
		local d = date("*t", t)
		return { year = d.year, month = d.month, day = d.day, hour = d.hour, min = d.min, wday = d.wday - 1 }
	end
	return C.Civil(t, ns.RealmOffset())
end

-- A time the way your game clock shows it
function ns.Clock(t, kind)
	local k, hours = ns.ClockKind()
	return hm(civilFor(t, kind or k), hours == 24)
end
-- "Tue 1 Dec"
function ns.Day(t)
	local k = ns.ClockKind()
	local c = civilFor(t, k)
	return string.format("%s %d %s", L[C.DAYS[c.wday + 1]], c.day, L[C.MONTHS[c.month]])
end
-- "9:42 pm" today, else "Tue 1 Dec 9:42 pm" (decision 169)
function ns.When(t, now)
	local k = ns.ClockKind()
	local c, n = civilFor(t, k), civilFor(now or ns.Now(), k)
	if c.year == n.year and c.month == n.month and c.day == n.day then return ns.Clock(t) end
	return ns.Day(t) .. " " .. ns.Clock(t)
end
-- For a tooltip: the date and the other clock
function ns.ClockOther(t)
	local k, hours = ns.ClockKind()
	local other = k == "local" and "realm" or "local"
	local c = civilFor(t, other)
	return string.format(other == "local" and L["%s, %s your time"] or L["%s, %s realm time"], ns.Day(t), hm(c, hours == 24))
end

-- ---------------------------------------------------------------- the readable copy in the saved file (decision 92)

local function lines(text)
	local r = {}
	for line in (text .. "\n"):gmatch("(.-)\n") do r[#r + 1] = line end
	return r
end

function ns.WriteReadable()
	local G = current
	if not (G and ns.db and currentKey) then return end
	local ok, err = pcall(function()
		local off = ns.RealmOffset()
		local cur = E.Week(ns.Now(), G.anchor)
		ns.db.readable = {
			guild = currentKey,
			written = C.ISODate(ns.Now(), off) .. " " .. C.Time24(ns.Now(), off) .. " " .. L["realm time"],
			howTo = L["Each line is one row, with tabs between the columns. Paste the lines into a spreadsheet."],
			log = lines(C.Readable(G, { what = "log", offset = off })),
			positions = lines(C.Readable(G, { what = "positions", offset = off, curWeek = cur })),
			attendance = lines(C.Readable(G, { what = "attendance", offset = off })),
		}
	end)
	if not ok then ns.db.readable = { error = tostring(err) } end
end

-- Lookup tables that are rebuilt from the Log aren't saved (they'd be written twice)
local function trim(G)
	for _, k in ipairs(E.DERIVED) do G[k] = nil end
end

-- ---------------------------------------------------------------- startup

ns.On("ADDON_LOADED", function(_, name)
	if name ~= ADDON then return end
	loadSaved()
	ns.Signal("Loaded")
end)

-- The game sends the guild's roster only when asked. It says when there's news (someone's rank changed, someone joined):
-- then it's asked again, at most once a minute and not in a fight, so who counts as an officer is today's (decision 196)
ns.ROSTER_EVERY = 60
local rosterAsked, rosterSoon
local rosterOf -- the guild this session's roster is of
local function askRoster()
	rosterAsked, rosterSoon = GetTime(), false
	if C_GuildInfo and C_GuildInfo.GuildRoster then C_GuildInfo.GuildRoster() elseif GuildRoster then GuildRoster() end
end
local function rosterNews()
	if rosterSoon then return end
	rosterSoon = true
	local function go() if ns.InFight() then ns.After(10, go) else askRoster() end end
	ns.After(math.max(1, ns.ROSTER_EVERY - (GetTime() - (rosterAsked or -1e9))), go)
end

ns.On("PLAYER_LOGIN", function()
	ns.Me()
	ns.RealmOffset()
	askRoster()
	rosterOf = ns.GuildKey()
	-- the load check: each file marks itself loaded; a missing one means the game needs a full restart
	local missing = {}
	for _, f in ipairs(ns.FILES) do if not ns.loaded[f] then missing[#missing + 1] = f end end
	if #missing > 0 then
		ns.Print(string.format(L["Some of CrownFall's files didn't load: %s. Please restart the game fully, not just /reload."], table.concat(missing, ", ")))
	end
	ns.Signal("Login")
end)

ns.On("GUILD_ROSTER_UPDATE", function(_, news)
	ns.ReadRoster()
	if ns.Plain(news) then rosterNews() end
end)
ns.On("PLAYER_GUILD_UPDATE", function(_, unit)
	-- it comes for anyone in sight whose guild changes: only mine matters here
	unit = ns.Plain(unit)
	if unit and unit ~= "player" then return end
	current, currentKey = nil, nil
	local key = ns.GuildKey()
	if key then
		-- another guild's officers aren't this one's (decision 198)
		if rosterOf and rosterOf ~= key then
			ns.roster, ns.rosterRead = {}, false
			askRoster()
		end
		rosterOf = key
	end
	ns.Signal("GuildChanged")
end)

ns.On("PLAYER_LOGOUT", function()
	ns.WriteReadable()
	for _, G in pairs(ns.db and ns.db.guilds or {}) do trim(G) end
	-- (anything after this works the guild out again from its Log)
	current, currentKey = nil, nil
end)

-- For the tests: forget the cached guild
function ns.ResetCache() current, currentKey = nil, nil end
