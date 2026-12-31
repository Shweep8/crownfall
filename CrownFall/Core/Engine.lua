-- CrownFall Engine: the Lists, the suicide, undo, Raids, the loot order, calls for bids and the guild's settings.
-- No WoW API here: plain Lua 5.1, tested through lupa (tools/run_tests.py).
--
-- Everything is worked out from the Log. Each change is an entry; the Lists, Players, Raids, LC items and settings are
-- what you get by applying every entry in one fixed order (server time, then recorder, then the recorder's counter).
-- Any copy holding the same entries gets the same Lists, whatever order they arrived in. An undone entry is skipped
-- when the Log is applied: Undo is allowed only when no later entry moved the same Players, so skipping it is the same
-- as putting those Players back, and Players another group moved stay where they are (decision 42).
local ADDON, ns = ...
ns = ns or {}
local E = {}
ns.Engine = E

local floor, insert, remove, sort, concat = math.floor, table.insert, table.remove, table.sort, table.concat
local WEEK, AUTO_END = 604800, 21600
local function finite(v) return type(v) == "number" and v == v and v > -math.huge and v < math.huge end
local function word(v, max) return type(v) == "string" and v ~= "" and #v <= (max or 200) end

E.DEFAULTS = {
	officerRanks = { 0, 1 }, -- rank numbers, 0 = guild master (decision 79); the first officer picks them
	missedOn = true, flagAt = 3, topN = 5, guestWeeks = 4,
	legendaryLC = true, answerTime = 60, askArmor = true,
	minQuality = 3, -- the lowest item quality that joins the loot queue: 2 Uncommon, 3 Rare, 4 Epic (decision 102)
	signoffs = 3, -- officers' sign-offs for what can't be undone, the asker's included; the guild master's (decision 119)
}
-- Fixed while any Raid of the guild runs (decision 57)
E.LOCKED = { officerRanks = true, topN = true, legendaryLC = true, askArmor = true, answerTime = true, minQuality = true }
E.CLASH_WINDOW = 900
E.SETTING_ORDER = { "officerRanks", "signoffs", "topN", "minQuality", "legendaryLC", "answerTime", "askArmor", "missedOn", "flagAt", "guestWeeks" }
E.UNDOABLE = { award = true, ["award-no-suicide"] = true, move = true, ["roll-in"] = true }
-- An alt who was their own Player with their own spots, linked to their main (decision 219): the one link that has an
-- Undo, since Unlink doesn't bring the spots back. Second result: were any removed, not just taken over by the main.
function E.TookSpots(e)
	if type(e) ~= "table" or e.k ~= "link" or type(e.own) ~= "table" or type(e.ch) ~= "table" or next(e.ch) == nil then return false end
	for _, c in pairs(e.ch) do if type(c) == "table" and not (type(c.a) == "table" and c.a[1]) then return true, true end end
	return true, false
end
function E.CanBeUndone(e) return E.UNDOABLE[e.k] or E.TookSpots(e) or false end
E.WEEK, E.AUTO_END = WEEK, AUTO_END

-- ---------------------------------------------------------------- small helpers

local function copy(t)
	if type(t) ~= "table" then return t end
	local r = {}
	for k, v in pairs(t) do r[k] = copy(v) end
	return r
end
E.Copy = copy

local function indexOf(list, v)
	for i = 1, #list do if list[i] == v then return i end end
	return nil
end
E.IndexOf = indexOf

local function sortedKeys(t)
	local r = {}
	for k in pairs(type(t) == "table" and t or {}) do if type(k) == "string" then r[#r + 1] = k end end
	sort(r)
	return r
end

local function setOf(list)
	local s = {}
	for _, v in ipairs(list or {}) do s[v] = true end
	return s
end

-- djb2, 32 bits, arithmetic only
function E.Hash(s)
	local h = 5381
	s = tostring(s)
	for i = 1, #s do h = (h * 33 + s:byte(i)) % 4294967296 end
	return h
end
function E.Hex8(s) return string.format("%08x", E.Hash(s)) end

-- A seeded random number source (Park-Miller): the same seed gives the same numbers on every copy.
function E.Rand(seed)
	local state = E.Hash(seed) % 2147483646 + 1
	return function(n)
		state = (state * 16807) % 2147483647
		return (state % n) + 1
	end
end

function E.Shuffled(list, seed)
	local r, rnd = copy(list), E.Rand(seed)
	for i = #r, 2, -1 do
		local j = rnd(i)
		r[i], r[j] = r[j], r[i]
	end
	return r
end

-- ---------------------------------------------------------------- names (decision 39)

-- "First Last", "First-Last" and "first last" are the same Character.
function E.Display(name)
	if type(name) ~= "string" then return nil end
	local s = name:gsub("%-", " "):gsub("%s+", " "):match("^%s*(.-)%s*$")
	return s ~= "" and s or nil
end
function E.Key(name)
	local d = E.Display(name)
	return d and d:lower() or nil
end
function E.First(name)
	local d = E.Display(name)
	return d and d:match("^(%S+)") or nil
end

-- A List or List Set name, trimmed, with no "|": the game reads that bar as the start of a code, and calls for bids
-- carry the List's name in fields split by it, so a name must never hold one (self-audit A10)
function E.CleanName(name)
	if type(name) ~= "string" then return nil end
	local s = name:gsub("|", "/")
	s = s:match("^%s*(.-)%s*$")
	return s ~= "" and s or nil
end
local function cleanName(name) return E.CleanName(name) or name end

-- ---------------------------------------------------------------- classes and items (decision 38)

E.CLASSES = { "WARRIOR", "PALADIN", "HUNTER", "ROGUE", "PRIEST", "SHAMAN", "MAGE", "WARLOCK", "DRUID" }
local W, P, H, R, PR, S, M, WL, D = "WARRIOR", "PALADIN", "HUNTER", "ROGUE", "PRIEST", "SHAMAN", "MAGE", "WARLOCK", "DRUID"
local function who(...) return setOf({ ... }) end
-- The class table: who can wear or wield each type at max level. Checked as officers use it (decision 38).
E.ARMOR_OWN = { [W] = 4, [P] = 4, [H] = 3, [S] = 3, [R] = 2, [D] = 2, [PR] = 1, [M] = 1, [WL] = 1 }
E.WEAPON = {
	[0] = who(W, P, H, R, S),              -- one-handed axes (Rogues too in Forever, decision 209)
	[1] = who(W, P, H, S),                 -- two-handed axes
	[2] = who(W, H, R),                    -- bows
	[3] = who(W, H, R),                    -- guns
	[4] = who(W, P, R, PR, S, D),          -- one-handed maces
	[5] = who(W, P, S, D),                 -- two-handed maces
	[6] = who(W, P, H, D),                 -- polearms (Druids too in Forever, decision 209)
	[7] = who(W, P, H, R, M, WL),          -- one-handed swords
	[8] = who(W, P, H),                    -- two-handed swords
	[10] = who(W, H, PR, S, M, WL, D),     -- staves
	[13] = who(W, H, R, S, D),             -- fist weapons
	[15] = who(W, H, R, PR, S, M, WL, D),  -- daggers
	[16] = who(W, H, R),                   -- thrown
	[18] = who(W, H, R),                   -- crossbows
	[19] = who(PR, M, WL),                 -- wands
}
E.ARMOR_SPECIAL = { [6] = who(W, P, S), [7] = who(P), [8] = who(D), [9] = who(S) } -- shields, librams, idols, totems

-- item: { class = itemClassID, sub = subclassID, loc = equip slot, classes = { CLASS = true } from a Classes line }
-- Returns "yes", "cant" (Can't use) or "armor" (Not their armor type). Unknown classes and items: "yes", never blocked.
function E.CanUse(class, item)
	if type(class) ~= "string" or type(item) ~= "table" then return "yes" end
	if type(item.classes) == "table" and next(item.classes) then return item.classes[class] and "yes" or "cant" end
	if item.class == 2 then
		local t = E.WEAPON[item.sub]
		if t then return t[class] and "yes" or "cant" end
		return "yes"
	elseif item.class == 4 then
		if type(item.sub) == "number" and item.sub >= 1 and item.sub <= 4 and item.loc ~= "INVTYPE_CLOAK" then
			local own = E.ARMOR_OWN[class]
			if not own then return "yes" end
			if item.sub > own then return "cant" elseif item.sub < own then return "armor" end
			return "yes"
		end
		local t = E.ARMOR_SPECIAL[item.sub]
		if t then return t[class] and "yes" or "cant" end
	end
	return "yes"
end

-- Kinds of items an officer can send to a List of their own (decision 108), in the order the New List box shows them,
-- each with the List it goes to unless an officer picks another
E.ITEM_KINDS = {
	{ "onehand", "Weapon" }, { "twohand", "Weapon" }, { "ranged", "Weapon" }, { "offhand", "Armor" },
	{ "relic", "Armor" }, { "head", "Armor" }, { "shoulder", "Armor" }, { "chest", "Armor" }, { "wrist", "Armor" },
	{ "hands", "Armor" }, { "waist", "Armor" }, { "legs", "Armor" }, { "feet", "Armor" }, { "neck", "Armor" },
	{ "cloak", "Armor" }, { "ring", "Armor" }, { "trinket", "Armor" }, { "token", "Tier" },
}
E.KIND_DEFAULT = {}
for _, k in ipairs(E.ITEM_KINDS) do E.KIND_DEFAULT[k[1]] = k[2] end
local KIND_OF_LOC = {
	INVTYPE_WEAPON = "onehand", INVTYPE_WEAPONMAINHAND = "onehand", INVTYPE_WEAPONOFFHAND = "onehand",
	INVTYPE_2HWEAPON = "twohand", INVTYPE_RANGED = "ranged", INVTYPE_RANGEDRIGHT = "ranged", INVTYPE_THROWN = "ranged",
	INVTYPE_SHIELD = "offhand", INVTYPE_HOLDABLE = "offhand", INVTYPE_RELIC = "relic", INVTYPE_HEAD = "head",
	INVTYPE_SHOULDER = "shoulder", INVTYPE_CHEST = "chest", INVTYPE_ROBE = "chest", INVTYPE_WRIST = "wrist",
	INVTYPE_HAND = "hands", INVTYPE_WAIST = "waist", INVTYPE_LEGS = "legs", INVTYPE_FEET = "feet", INVTYPE_NECK = "neck",
	INVTYPE_CLOAK = "cloak", INVTYPE_FINGER = "ring", INVTYPE_TRINKET = "trinket",
}
function E.ItemKind(item)
	if type(item) ~= "table" then return nil end
	local k = item.loc and KIND_OF_LOC[item.loc]
	if k then return k end
	if type(item.classes) == "table" and next(item.classes) then return "token" end
	return nil
end

-- The Lists an item goes to, by name, first choice first (decisions 34 and 108): the one remembered for its item ID,
-- then the one its kind was sent to, then weapons Weapon, armor Armor, tokens Tier. A List Set takes the first it has.
-- byKind: as if the item had no List of its own
function E.UsualListNames(G, item, byKind)
	local r = {}
	if type(item) ~= "table" then return r end
	local s = G.settings or {}
	local u = s.usual and item.id and s.usual[tostring(item.id)]
	if type(u) == "string" and u ~= "" and not byKind then r[#r + 1] = u end
	local kind = E.ItemKind(item)
	local k = kind and s.kinds and s.kinds[kind]
	if type(k) == "table" and k.list then r[#r + 1] = k.list end
	if item.class == 2 then r[#r + 1] = "Weapon"
	elseif item.class == 4 then r[#r + 1] = "Armor"
	elseif type(item.classes) == "table" and next(item.classes) then r[#r + 1] = "Tier" end
	return r
end
function E.UsualListName(G, item, byKind) return E.UsualListNames(G, item, byKind)[1] end
function E.UsualList(G, sid, item, byKind)
	for _, name in ipairs(E.UsualListNames(G, item, byKind)) do
		local lid = E.ListForName(G, sid, name)
		if lid then return lid end
	end
	return nil
end
-- The List a kind goes to in a List Set: the one it was sent to, else its own (nil when the set has neither)
function E.KindList(G, sid, kind)
	local k = G.settings and G.settings.kinds and G.settings.kinds[kind]
	return (type(k) == "table" and k.list and E.ListForName(G, sid, k.list)) or E.ListForName(G, sid, E.KIND_DEFAULT[kind])
end
-- A List by its name now; a deleted one isn't found (decision 217)
function E.ListByName(G, sid, name)
	local set = G.listSets[sid]
	if not (set and name) then return nil end
	for _, lid in ipairs(set.lists) do
		local l = G.lists[lid]
		if l and not l.deleted and l.name:lower() == name:lower() then return lid end
	end
	return nil
end
-- The List a name stands for in the settings, in a call or as a kind's own ("Weapon"): the one with that name, else the
-- one that had it before it was renamed (decision 217), so weapons still go to a Weapon List by any other name
function E.ListForName(G, sid, name)
	local lid = E.ListByName(G, sid, name)
	local set = G.listSets[sid]
	if lid or not (set and name) then return lid end
	for _, x in ipairs(set.lists) do
		local l = G.lists[x]
		if l and not l.deleted and l.was and l.was[name:lower()] then return x end
	end
	return nil
end

-- A List's name in the settings as the guild's Lists have it now (decision 217): its new name once it's renamed, nil
-- while it's deleted, and the name as it is when no List ever had it
function E.NameNow(G, name)
	if type(name) ~= "string" then return nil end
	local key, was, del = name:lower(), nil, false
	for _, sid in ipairs(sortedKeys(G.listSets)) do
		if not G.listSets[sid].gone then
			for _, lid in ipairs(G.listSets[sid].lists) do
				local l = G.lists[lid]
				if l and l.name:lower() == key then
					if not l.deleted then return name end
					del = true
				elseif l and not l.deleted and l.was and l.was[key] then
					was = was or l.name
				end
			end
		end
	end
	if was then return was end
	if del then return nil end
	return name
end

-- A Player's place on a List among those whose class can use an item with a Classes line, like a tier token (decision
-- 211), by each Player's main, or by the class classOf(pid) says: an alt who's here in its place (decision 222). nil
-- for any other item, and for someone who isn't on the List.
function E.PlaceAmongClasses(G, lid, pid, item, classOf)
	if type(item) ~= "table" or type(item.classes) ~= "table" or not next(item.classes) then return nil end
	local l = G.lists[lid]
	local pos = l and pid and E.IndexOf(l.order, pid)
	if not pos then return nil end
	local n = 1
	for i = 1, pos - 1 do
		if E.CanUse(classOf and classOf(l.order[i]) or E.PlayerClass(G, l.order[i]), item) ~= "cant" then n = n + 1 end
	end
	return n
end

-- Equipped slots an item would replace, for Need (decision 52): both for rings, trinkets and one-handed weapons.
E.SLOTS = {
	INVTYPE_HEAD = { 1 }, INVTYPE_NECK = { 2 }, INVTYPE_SHOULDER = { 3 }, INVTYPE_BODY = { 4 }, INVTYPE_CHEST = { 5 },
	INVTYPE_ROBE = { 5 }, INVTYPE_WAIST = { 6 }, INVTYPE_LEGS = { 7 }, INVTYPE_FEET = { 8 }, INVTYPE_WRIST = { 9 },
	INVTYPE_HAND = { 10 }, INVTYPE_FINGER = { 11, 12 }, INVTYPE_TRINKET = { 13, 14 }, INVTYPE_CLOAK = { 15 },
	INVTYPE_WEAPON = { 16, 17 }, INVTYPE_2HWEAPON = { 16 }, INVTYPE_WEAPONMAINHAND = { 16 },
	INVTYPE_WEAPONOFFHAND = { 17 }, INVTYPE_SHIELD = { 17 }, INVTYPE_HOLDABLE = { 17 }, INVTYPE_RANGED = { 18 },
	INVTYPE_RANGEDRIGHT = { 18 }, INVTYPE_THROWN = { 18 }, INVTYPE_RELIC = { 18 }, INVTYPE_TABARD = { 19 },
}

-- ---------------------------------------------------------------- weeks (decision 42)

-- anchor: any weekly reset (C_DateAndTime.GetWeeklyResetStartTime on the game side)
function E.Week(t, anchor)
	anchor = anchor or 0
	return anchor + floor((t - anchor) / WEEK) * WEEK
end

-- Each copy reads the weekly reset from the game, and two copies can read it a moment apart, so weeks are compared
-- by being within half a week of each other, never to the second (self-audit A5)
local HALF = WEEK / 2
function E.SameWeek(a, b) return math.abs(a - b) < HALF end
local function weekBefore(a, b) return a < b - HALF end

-- ---------------------------------------------------------------- the suicide

-- order: the List, top first; present: set of Present and Waitlist Players; returns the moved Players before and after.
-- Take the slots Present Players hold, below and including the winner; the winner goes to the end; written back into
-- the same slots by the change. Absent Players never move.
function E.Suicide(order, present, winner)
	local seq, found = {}, false
	for _, pid in ipairs(order) do
		if pid == winner then found = true end
		if found and present[pid] then seq[#seq + 1] = pid end
	end
	if not found or seq[1] ~= winner then return nil end
	local after = {}
	for i = 2, #seq do after[#after + 1] = seq[i] end
	after[#after + 1] = winner
	return seq, after
end

-- Apply one List's change: b = the moved Players in their order before, a = after; a Player only in a is added at
-- at[pid], the spot number they rolled counted from the top, or at the bottom when the List is shorter by then
-- (decision 99); one only in b is taken out. Roll-ins from before decision 99 also carry after[pid], the Player who
-- stood above; it is used only by an entry with no spot number.
local function applyChange(order, c)
	local inA, inB = setOf(c.a), setOf(c.b)
	for i = #order, 1, -1 do
		local pid = order[i]
		if inB[pid] and not inA[pid] then remove(order, i) end
	end
	local here = setOf(order)
	local slots, seq = {}, {}
	for i, pid in ipairs(order) do if inB[pid] and inA[pid] then slots[#slots + 1] = i end end
	for _, pid in ipairs(c.a or {}) do if inB[pid] and here[pid] then seq[#seq + 1] = pid end end
	for i, s in ipairs(slots) do order[s] = seq[i] end
	for _, pid in ipairs(c.a or {}) do
		if not inB[pid] and not here[pid] then
			local at = type(c.at) == "table" and tonumber(c.at[pid]) or nil
			if at then
				at = floor(at)
			else
				local anchor = type(c.after) == "table" and c.after[pid]
				if anchor == false then at = 1
				elseif anchor then
					local i = indexOf(order, anchor)
					if i then at = i + 1 end
				end
			end
			at = at or (#order + 1)
			if at < 1 then at = 1 end
			if at > #order + 1 then at = #order + 1 end
			insert(order, at, pid)
			here[pid] = true
		end
	end
end
E.ApplyChange = applyChange

local function changeMoved(c)
	local s = {}
	for _, pid in ipairs(c.b or {}) do s[pid] = true end
	for _, pid in ipairs(c.a or {}) do s[pid] = true end
	return s
end
E.ChangeMoved = changeMoved

-- ---------------------------------------------------------------- the Log

local function before(x, y)
	if x.t ~= y.t then return x.t < y.t end
	if x.rec ~= y.rec then return tostring(x.rec) < tostring(y.rec) end
	return (x.s or 0) < (y.s or 0)
end
E.Before = before

function E.NewGuild()
	return { log = {}, counter = 0, held = {}, unverified = {}, heard = {}, waiting = {}, from = {} }
end

-- What E.Rebuild works out from the Log: not saved (trim in Init.lua), since loading works it all out again; at a few
-- years' data the Players, Lists and Raids came to about 20 MB of the saved file (the scale profiling)
E.DERIVED = { "players", "listSets", "lists", "raids", "lcItems", "lootRules", "open", "cache", "settings", "settingBy",
	"byId", "index", "undone", "lastOn", "settled", "conflicts", "pending", "heldApplied", "prevSeen", "charIndex",
	"autoEnded", "settingClash", "notApplied", "listSetOf", "asks", "era", "byClock", "broken", "lastT", "mine", "vouchBy",
	"marks", "needs", "eraVouch", "teams" }

local function reset(G)
	G.players, G.listSets, G.lists, G.raids, G.lcItems, G.lootRules = {}, {}, {}, {}, {}, {}
	-- the raid teams (decision 220)
	G.teams = {}
	-- the Raids not ended yet, so a replay doesn't walk every Raid ever for each entry (the scale profiling)
	G.open, G.cache = {}, nil
	G.settings = copy(E.DEFAULTS)
	G.settings.usual, G.settings.kinds = {}, {}
	G.settingBy, G.byId, G.index, G.undone, G.lastOn = {}, {}, {}, {}, {}
	G.settled, G.conflicts, G.pending, G.heldApplied, G.prevSeen, G.charIndex = {}, {}, {}, {}, {}, {}
	G.autoEnded, G.settingClash, G.notApplied, G.listSetOf = {}, {}, {}, {}
	-- the Worth a look marks (decision 168), and who said Need on each Award with their Positions then (decision 182)
	G.marks, G.needs = {}, {}
	G.asks, G.era = {}, nil
	G.byClock = nil
	-- the first entry in the Log with this CrownFall's mark (decision 120)
	G.v2 = nil
	-- each recorder's newest entry in the Log, by its short fingerprint (decision 123)
	G.mine = {}
end

local function addChar(G, pl, name, class)
	local key = E.Key(name)
	if not key then return end
	local c = pl.chars[key]
	if not c then c = { name = E.Display(name) }; pl.chars[key] = c end
	if class then c.class = class end
	G.charIndex[key] = pl.id
end

local function addPlayer(G, p, t)
	if type(p) ~= "table" or not p.id then return nil end
	local pl = G.players[p.id]
	if not pl then
		pl = { id = p.id, main = E.Key(p.name), chars = {}, note = "", since = t }
		G.players[p.id] = pl
	end
	if p.guest then pl.guest = true end
	if p.imported then pl.imported = true end
	addChar(G, pl, p.name, p.class)
	return pl
end

-- Decision 219: an alt who was their own Player joins their main (pl). On each List Set the alt was on, their spots go;
-- where the main isn't on it, the main takes them. The Raids they came to on that alt count for the main. The old Player
-- stays, with their names and "into", so the Log still names them on what they won before. Worked out from where they
-- stand when it applies, like a sign-off's removal, so an entry its officer hadn't seen leaves nobody behind.
local CAME = { A = 1, W = 2, P = 3 }
local function joinMain(G, own, pl)
	for _, set in pairs(G.listSets) do
		local m = set.members[own.id]
		if m then
			local takes = not set.members[pl.id]
			for _, lid in ipairs(set.lists) do
				local l = G.lists[lid]
				local i = l and indexOf(l.order, own.id)
				if i then
					if takes and not indexOf(l.order, pl.id) then l.order[i] = pl.id else remove(l.order, i) end
				end
			end
			if takes then set.members[pl.id] = m end
			set.members[own.id] = nil
		end
	end
	for _, raid in pairs(G.raids) do
		for _, f in ipairs({ "status", "ever" }) do
			local st, had = raid[f][own.id], raid[f][pl.id]
			if st then
				if (CAME[st] or 0) > (CAME[had] or 0) then raid[f][pl.id] = st end
				raid[f][own.id] = nil
			end
		end
		raid.guests[own.id] = nil
	end
	for key, c in pairs(own.chars) do
		if G.charIndex[key] == own.id then addChar(G, pl, c.name, c.class) end
	end
	own.into, pl.into = pl.id, nil
end
-- ... and is their own Player again when a later entry puts that old Player on a List Set, from an officer who hadn't
-- heard of the link: they'd stand on the Lists as nobody's character otherwise. They can be linked again.
local function ownAgain(G, pid)
	local pl = G.players[pid]
	if not pl or not pl.into then return end
	pl.into = nil
	for key in pairs(pl.chars) do
		local o = G.charIndex[key] and G.players[G.charIndex[key]]
		if not o or o == pl or o.main ~= key then
			if o and o ~= pl then o.chars[key] = nil end
			G.charIndex[key] = pid
		end
	end
end

local function setMember(G, sid, pid, t)
	local set = G.listSets[sid]
	if set and not set.members[pid] then set.members[pid] = { t = t }; ownAgain(G, pid) end
end

-- A Raid's week is the one its start entry names, the same on every copy; it runs until that week's reset passes,
-- worked out from the entry and never from this copy's own reading of the reset (self-audit A5)
local function weekEnd(r) return r.week + WEEK end

local function raidRunningAt(G, r, t)
	-- (a minute's grace: an entry's time can be a second ahead of the clock, to keep the Log's order)
	return r and not r.ended and t + 60 >= r.start and t - r.last < AUTO_END and math.max(t, r.start) < weekEnd(r)
end

local function anyRunning(G, t)
	for _, r in pairs(G.open) do if raidRunningAt(G, r, t) then return true end end
	return false
end

local applySetting
local function flushPending(G, t)
	if #G.pending == 0 or anyRunning(G, t) then return end
	local list = G.pending
	G.pending = {}
	for _, e in ipairs(list) do
		applySetting(G, e, true)
		G.heldApplied[e.id] = t
	end
end

local function endRaid(G, r, at, how)
	r.ended, r.how = at, how
	G.open[r.id] = nil
end

-- Raids still running 6 hours after their last entry, or when their week's reset passes, end at their last entry.
local function endsBy(r, t) return t - r.last >= AUTO_END or t >= weekEnd(r) end

local function autoEnd(G, t)
	for id, r in pairs(G.open) do
		if not r.ended and endsBy(r, t) then
			endRaid(G, r, r.last, "auto")
			G.autoEnded[id] = true
		end
	end
	flushPending(G, t)
end

-- The same by the clock (now) once the Log is applied. A copy catching up adds entries one at a time with the clock far
-- ahead of them, and the next one can fall inside a Raid's six hours: what the clock ended (Raids, and the settings
-- that waited for them) is kept apart, and taken back before the next entry applies, so adding entries one by one
-- gives what applying the whole Log gives (self-audit A9).
local function clockEnd(G, now)
	local ended = {}
	for id, r in pairs(G.open) do
		if not r.ended and endsBy(r, now) then
			endRaid(G, r, r.last, "auto")
			G.autoEnded[id] = true
			ended[#ended + 1] = id
		end
	end
	local saved
	if #G.pending > 0 and not anyRunning(G, now) then
		saved = { settings = copy(G.settings), settingBy = copy(G.settingBy), settingClash = copy(G.settingClash),
			notApplied = copy(G.notApplied), pending = G.pending }
		flushPending(G, now)
	end
	if #ended > 0 or saved then G.byClock = { raids = ended, saved = saved } end
end

local function takeBack(G)
	local b = G.byClock
	if not b then return end
	G.byClock = nil
	for _, id in ipairs(b.raids) do
		local r = G.raids[id]
		if r then r.ended, r.how = nil, nil; G.open[id] = r end
		G.autoEnded[id] = nil
	end
	local s = b.saved
	if s then
		for _, e in ipairs(s.pending) do G.heldApplied[e.id] = nil end
		G.settings, G.settingBy, G.settingClash, G.notApplied, G.pending = s.settings, s.settingBy, s.settingClash, s.notApplied, s.pending
	end
end

applySetting = function(G, e, force)
	local vals = e.reset and e.vals or { [e.key] = e.val }
	if not force then
		for key in pairs(vals) do
			if E.LOCKED[key] and key ~= "usual" and anyRunning(G, e.t) then
				G.pending[#G.pending + 1] = e
				return
			end
		end
	end
	for key, val in pairs(vals) do
		local skip = false
		if key == "officerRanks" then
			-- decision 79: a Reset never touches who counts as an officer, and once they're picked only the guild master
			-- changes them. Checked here, as each copy applies the entry in the Log's order, so an officer's change made
			-- on a copy that hadn't heard of the first pick is set aside on every copy alike (self-audit A7). Entries
			-- from before beta4 don't say the rank: they apply as they always did, but only among entries that old. One
			-- that doesn't say it after that is set aside (decision 196).
			if e.reset then
				skip = true
			elseif G.settingBy.officerRanks and e.rank ~= 0 and (e.rank ~= nil or G.v2 or (tonumber(e.v) or 0) >= 2) then
				skip = true
				G.notApplied[e.id] = { why = "gm-only" }
			end
		elseif key == "signoffs" then
			-- decision 119: only the guild master sets it, always; a Reset leaves it
			if e.reset then
				skip = true
			elseif e.rank ~= 0 then
				skip = true
				G.notApplied[e.id] = { why = "gm-signoffs" }
			end
		end
		if skip then
			-- left as it is
		elseif key == "usual" then
			-- val = { item = id, list = its List's name, or "" to go by its kind again; name = the item's, for the Log }
			if type(val) == "table" and val.item then
				G.settings.usual[tostring(val.item)] = type(val.list) == "string" and E.CleanName(val.list) or nil
			end
		elseif key == "kind" then
			-- val = { list = name, or "" for each kind's own List; kinds = { "ring", ... }; from = { ring = name } }
			-- (decision 108); a kind this copy doesn't know is kept, for a later CrownFall that does
			if type(val) == "table" and type(val.kinds) == "table" then
				local list = type(val.list) == "string" and E.CleanName(val.list) or nil
				for _, kind in ipairs(val.kinds) do
					if type(kind) == "string" then G.settings.kinds[kind] = list and { list = list, rec = e.rec, t = e.t } or nil end
				end
			end
		elseif E.DEFAULTS[key] ~= nil then
			-- two officers out of touch changed it within a few minutes of each other: the later (this one, since
			-- entries apply in time order) is in force, and every copy shows the same notice (decision 57)
			local prev = G.settingBy[key]
			if not e.reset and prev and prev.rec ~= e.rec and math.abs(e.t - (prev.t or 0)) < E.CLASH_WINDOW then
				G.settingClash[key] = { a = prev.rec, b = e.rec, t = e.t }
			else
				G.settingClash[key] = nil
			end
			G.settings[key] = copy(val)
			G.settingBy[key] = { rec = e.rec, t = e.t, id = e.id }
		end
	end
end

local function lists(e)
	local r = {}
	if e.ch then for lid in pairs(e.ch) do r[#r + 1] = lid end end
	sort(r)
	return r
end

local function noteFork(G, e)
	if type(e.prev) ~= "table" or not e.ch then return end
	for lid, pid in pairs(e.prev) do
		local seen = G.prevSeen[lid]
		if not seen then seen = {}; G.prevSeen[lid] = seen end
		local others = seen[pid]
		if not others then others = {}; seen[pid] = others end
		local mine = e.ch[lid] and changeMoved(e.ch[lid]) or {}
		for _, oid in ipairs(others) do
			local o = G.byId[oid]
			local oc = o and o.ch and o.ch[lid]
			if oc and not G.undone[oid] and not G.undone[e.id] then
				for p in pairs(changeMoved(oc)) do
					if mine[p] then
						G.conflicts[#G.conflicts + 1] = { kind = "fork", a = oid, b = e.id, list = lid, player = p }
						break
					end
				end
			end
		end
		others[#others + 1] = e.id
	end
end

local K = {}

-- Records of Players an entry carries to stand in for its own: used only when the Player's record isn't there (the
-- entry that made it was undone), so the List Set keeps them as they were when it was made (self-audit A3)
local function standInOne(G, p, t)
	local pl = addPlayer(G, p, t)
	for _, c in ipairs(pl and type(p.alts) == "table" and p.alts or {}) do
		local key = type(c) == "table" and E.Key(c.name)
		if key and not G.charIndex[key] then addChar(G, pl, c.name, c.class) end
	end
	return pl
end
local function standIn(G, list, t)
	for _, p in ipairs(type(list) == "table" and list or {}) do
		if type(p) == "table" and p.id and not G.players[p.id] then standInOne(G, p, t) end
	end
end

K["create-set"] = function(G, e)
	local s = e.set
	G.listSets[s.id] = { id = s.id, name = cleanName(s.name), inst = s.inst, lists = {}, members = {}, created = e.t, by = e.rec }
	for _, p in ipairs(e.players or {}) do addPlayer(G, p, e.t) end
	standIn(G, e.known, e.t)
	for _, l in ipairs(e.lists or {}) do
		G.lists[l.id] = { id = l.id, name = cleanName(l.name), set = s.id, order = {} }
		insert(G.listSets[s.id].lists, l.id)
		for _, pid in ipairs(l.order or {}) do
			if G.players[pid] and not indexOf(G.lists[l.id].order, pid) then
				insert(G.lists[l.id].order, pid)
				setMember(G, s.id, pid, e.t)
			end
		end
	end
	-- every List holds every Player of the set
	for _, lid in ipairs(G.listSets[s.id].lists) do
		local order = G.lists[lid].order
		for pid in pairs(G.listSets[s.id].members) do if not indexOf(order, pid) then insert(order, pid) end end
	end
end

-- The names a List had before, as an entry carries them: { "Weapon", ... } into { weapon = true }
local function formerNames(v)
	local r
	for _, n in ipairs(type(v) == "table" and v or {}) do
		if type(n) == "string" then r = r or {}; r[n:lower()] = true end
	end
	return r
end

K["copy-set"] = function(G, e)
	local src = G.listSets[e.from]
	local s = e.set
	local set = { id = s.id, name = cleanName(s.name), inst = s.inst, lists = {}, members = {}, created = e.t, by = e.rec }
	G.listSets[s.id] = set
	if type(e.members) == "table" then
		-- beta4 and later: the copy carries its Players and orders as they were, so nothing done to the List Set it
		-- came from, before or after, changes it (self-audit A3)
		standIn(G, e.players, e.t)
		for _, pid in ipairs(e.members) do if G.players[pid] then setMember(G, s.id, pid, e.t) end end
		for _, l in ipairs(e.lists or {}) do
			local order, seen = {}, {}
			for _, pid in ipairs(l.order or {}) do
				if set.members[pid] and not seen[pid] then seen[pid] = true; order[#order + 1] = pid end
			end
			local rest = {}
			for pid in pairs(set.members) do if not seen[pid] then rest[#rest + 1] = pid end end
			sort(rest)
			for _, pid in ipairs(rest) do order[#order + 1] = pid end
			G.lists[l.id] = { id = l.id, name = cleanName(l.name), set = s.id, order = order, was = formerNames(l.was) }
			insert(set.lists, l.id)
		end
		return
	end
	-- an entry from before beta4: the Lists it came from, as they stand when it applies
	if not src then return end
	for pid, m in pairs(src.members) do set.members[pid] = { t = e.t } end
	for _, l in ipairs(e.lists or {}) do
		local from = G.lists[l.from]
		G.lists[l.id] = { id = l.id, name = cleanName(l.name), set = s.id, order = from and copy(from.order) or {} }
		insert(set.lists, l.id)
	end
end

K["create-list"] = function(G, e)
	local set = G.listSets[e.set]
	if not set then return end
	local l = e.list
	G.lists[l.id] = { id = l.id, name = cleanName(l.name), set = e.set, order = {} }
	insert(set.lists, l.id)
	local order = G.lists[l.id].order
	for _, pid in ipairs(l.order or {}) do
		if set.members[pid] and not indexOf(order, pid) then insert(order, pid) end
	end
	for pid in pairs(set.members) do if not indexOf(order, pid) then insert(order, pid) end end
end

-- Is a Raid running on this List Set at t, as the Log stands there?
local function raidOn(G, sid, t)
	for _, r in pairs(G.open) do if r.set == sid and raidRunningAt(G, r, t) then return true end end
	return false
end

-- A List's new name (decision 217). Every copy since 0.1.0 reads it; one before 0.6.0 leaves the items and kinds sent
-- to the old name on their usual List. The entry names no List Set: an older copy would rename that instead.
local function renameList(G, e, name)
	local l = G.lists[e.list]
	if not l then return end
	local taken = E.ListByName(G, l.set, name)
	if taken and taken ~= l.id then G.notApplied[e.id] = { why = "name-taken" }; return end
	local old = l.name:lower()
	l.name = name
	l.was = l.was or {}
	l.was[old], l.was[name:lower()] = true, nil
	-- what was sent to it by name follows, unless another List still has the old name (one in another List Set): then
	-- the setting stays as it is, and this List is found by the name it had
	for _, o in pairs(G.lists) do
		local set = G.listSets[o.set]
		if o ~= l and not o.deleted and set and not set.gone and o.name:lower() == old then return end
	end
	for id, v in pairs(G.settings.usual) do
		if type(v) == "string" and v:lower() == old then G.settings.usual[id] = name end
	end
	for _, k in pairs(G.settings.kinds) do
		if type(k) == "table" and type(k.list) == "string" and k.list:lower() == old then k.list = name end
	end
end

K["rename"] = function(G, e)
	local name = cleanName(e.name)
	if e.set and G.listSets[e.set] then G.listSets[e.set].name = name end
	if e.list then renameList(G, e, name) end
end

-- A deleted List (decision 217) leaves every page and menu but keeps its place in the List Set and its order: a new
-- Player still gets a spot on it, as an older copy that shows it still does, so restoring it brings it back whole. What
-- was sent to it goes to its usual List meanwhile, and to it again once it's back.
K["delete-list"] = function(G, e)
	local l = G.lists[e.list]
	if not l or l.deleted then return end
	if raidOn(G, l.set, e.t) then G.notApplied[e.id] = { why = "set-in-use" }; return end
	if #E.SetLists(G, l.set) <= 1 then G.notApplied[e.id] = { why = "last-list" }; return end
	l.deleted = { rec = e.rec, t = e.t }
end
-- name: when another List took its name meanwhile
K["restore-list"] = function(G, e)
	local l = G.lists[e.list]
	if not l or not l.deleted then return end
	l.deleted = nil
	if word(e.name) then l.name = cleanName(e.name) end
end

-- Another raid for a List Set, or all of them (decision 213)
K["change-raid"] = function(G, e)
	local set = G.listSets[e.set]
	if not set or type(e.inst) ~= "table" or type(e.inst.name) ~= "string" then return end
	set.inst, set.learned = { id = e.inst.id, name = e.inst.name }, nil
end

K["delete-set"] = function(G, e)
	local set = G.listSets[e.set]
	if set then set.deleted = { rec = e.rec, t = e.t } end
end
K["restore-set"] = function(G, e)
	local set = G.listSets[e.set]
	if not set or set.gone then return end
	set.deleted = nil
	-- an ask to delete it for good has nothing left to do (decision 114)
	for _, a in pairs(G.asks) do
		if a.what == "delete-set" and a.set == e.set and not a.closed then a.closed = { how = "restored", rec = e.rec, t = e.t } end
	end
end

-- ---------------------------------------------------------------- raid teams (decision 220)

-- A raid team is a name and the characters on it, and a List Set can have one: then its Lists show that team. Nobody's
-- spot changes by it. It holds characters, not Players: someone can be on two teams with their main on one and an alt
-- on the other, a link carries over by itself, and a name can be on a team before it's on any List. G.teams[id] =
-- { id = , name = , who = { [character key] = { name = , class = , at = when they were put on it } } }

-- The Players on a team, each with the key of the character they're on it with: the one put on last, and their main
-- when that says nothing. Second result: the names on it who aren't Players yet.
local function teamWho(G, team)
	local who, new = {}, {}
	for _, key in ipairs(sortedKeys(team and team.who)) do
		local m, pid = team.who[key], G.charIndex[key]
		if not pid then new[#new + 1] = m
		else
			local had = who[pid] and team.who[who[pid]]
			if not had or m.at > had.at or (m.at == had.at and G.players[pid].main == key) then who[pid] = key end
		end
	end
	return who, new
end

-- Since when each member's missed weeks count on a List Set: since they joined it, or were put on its team. Those not
-- on its team aren't in it: they don't miss its Raids.
local function countsSince(G, set)
	local who = set.team and G.teams[set.team] and teamWho(G, G.teams[set.team])
	local r = {}
	for pid, m in pairs(set.members) do
		if not who or who[pid] then r[pid] = math.max(m.t or 0, set.from and set.from[pid] or 0) end
	end
	return r
end

-- An entry that can change who's on a team, or which team a List Set has: whoever starts to count by it counts from
-- then, not for the weeks before. own: the Player who joined another by it (decision 219), whose weeks go on.
local function keepCounts(G, e, own, apply)
	if next(G.teams) == nil then return apply() end
	local before = {}
	for sid, set in pairs(G.listSets) do before[sid] = countsSince(G, set) end
	apply()
	for sid, set in pairs(G.listSets) do
		local was = before[sid]
		for pid in pairs(countsSince(G, set)) do
			if not was[pid] then
				set.from = set.from or {}
				set.from[pid] = own and pid == e.pid and was[own] or e.t
			end
		end
	end
end

-- Made, or changed: only what changed is in it, so two officers at one team at once don't undo each other
K["raid-team"] = function(G, e)
	if not word(e.team) then return end
	local team = G.teams[e.team]
	if not team and not e.new then G.notApplied[e.id] = { why = "team-deleted" }; return end
	keepCounts(G, e, nil, function()
		if not team then team = { id = e.team, name = "?", who = {}, t = e.t, by = e.rec }; G.teams[e.team] = team end
		if word(e.name) then team.name = cleanName(e.name) end
		for _, m in ipairs(e.add or {}) do
			local key = type(m) == "table" and word(m.name) and E.Key(m.name)
			if key then team.who[key] = { name = E.Display(m.name), class = type(m.class) == "string" and m.class or nil, at = e.t } end
		end
		for _, n in ipairs(e.del or {}) do
			local key = word(n) and E.Key(n)
			if key then team.who[key] = nil end
		end
	end)
end
K["raid-team-deleted"] = function(G, e)
	if not word(e.team) or not G.teams[e.team] then return end
	keepCounts(G, e, nil, function()
		G.teams[e.team] = nil
		for _, set in pairs(G.listSets) do if set.team == e.team then set.team = nil end end
	end)
end
-- The team a List Set has; none when the entry names none
K["raid-team-assigned"] = function(G, e)
	local set = G.listSets[e.set]
	if not set then return end
	if e.team and not G.teams[e.team] then G.notApplied[e.id] = { why = "team-deleted" }; return end
	keepCounts(G, e, nil, function() set.team = e.team end)
end

local function applyAll(G, e)
	if not e.ch then return end
	for lid, c in pairs(e.ch) do
		local l = G.lists[lid]
		if l then applyChange(l.order, c) end
	end
end

K["award"] = function(G, e)
	applyAll(G, e)
	if e.key then G.settled[e.key] = e.id end
end
K["award-no-suicide"] = function(G, e)
	if e.key then G.settled[e.key] = e.id end
end
K["move"] = applyAll
-- A Shuffle made with a reason (decision 107) counts only until its List Set's first Raid: one recorded after that Raid
-- started, on a copy that hadn't heard of it yet, is set aside on every copy. Older Shuffles carry no reason and stand.
K["shuffle"] = function(G, e)
	if e.note and type(e.list) == "string" then
		local l = G.lists[e.list]
		local sid = l and l.set or G.listSetOf[e.list]
		for _, r in pairs(G.raids) do
			if r.set == sid and r.start <= e.t then G.notApplied[e.id] = { why = "after-raid", by = r.started }; return end
		end
	end
	applyAll(G, e)
end

K["roll-in"] = function(G, e)
	local p = e.p
	local pl = type(p) == "table" and p.known and p.id and G.players[p.id]
	-- a Player already known keeps their record as it is; the entry carries it to stand in if the entry that made it is
	-- undone (self-audit A3)
	if not pl then pl = (type(p) == "table" and p.known and standInOne or addPlayer)(G, p, e.t) end
	if not pl then return end
	setMember(G, e.set, pl.id, e.t)
	applyAll(G, e)
	local r = e.raid and G.raids[e.raid]
	if r and e.st then
		r.status[pl.id] = e.st
		if e.st ~= "A" then r.ever[pl.id] = e.st end
		if pl.guest then r.guests[pl.id] = true end
	end
end

local function takeOffChange(G, set, pid)
	local ch, any = {}, false
	for _, lid in ipairs(set.lists) do
		local i = indexOf(G.lists[lid].order, pid)
		if i then ch[lid] = { b = { pid }, a = {}, from = { [pid] = i } }; any = true end
	end
	return any and ch or nil
end

E.TakeOffChange = takeOffChange

local function takeOff(G, e)
	applyAll(G, e)
	local set = G.listSets[e.set]
	if set and e.pid then set.members[e.pid] = nil end
end
-- a Take off recorded alone: made by 0.1.0-beta6 or older, before decision 118's sign-offs (see setAside)
K["remove"] = takeOff
-- an away Guest, past the weeks the guild keeps their spot (decision 51): no sign-offs
K["guest-removed"] = takeOff

K["link"] = function(G, e)
	local pl = G.players[e.pid]
	local key = E.Key(type(e.char) == "table" and e.char.name or nil)
	if not pl or not key then return end
	-- an alt who was their own Player, with whatever spots they had (decision 219)
	local own = type(e.own) == "table" and type(e.own.id) == "string" and G.players[e.own.id]
	keepCounts(G, e, own and own.id, function()
		if own and own ~= pl and own.chars[key] then joinMain(G, own, pl) end
		-- a character is one Player's: two officers who linked the same one apart leave it with the later
		local was = G.charIndex[key] and G.players[G.charIndex[key]]
		if was and was ~= pl and was.main ~= key then was.chars[key] = nil end
		addChar(G, pl, e.char.name, e.char.class)
	end)
end
K["unlink"] = function(G, e)
	local pl = G.players[e.pid]
	local key = E.Key(e.char and e.char.name or e.char)
	if pl and key and pl.main ~= key then
		keepCounts(G, e, nil, function()
			pl.chars[key] = nil
			if G.charIndex[key] == pl.id then G.charIndex[key] = nil end
		end)
	end
end
K["main-swap"] = function(G, e)
	local pl = G.players[e.pid]
	local key = E.Key(e.main)
	if pl and key and pl.chars[key] then pl.main = key end
end
K["note"] = function(G, e)
	local pl = G.players[e.pid]
	if pl then pl.note = e.note or "" end
end
K["guest-joined-guild"] = function(G, e)
	local pl = G.players[e.pid]
	if pl then pl.guest = nil end
end

K["lc-mark"] = function(G, e)
	local id = e.item and tostring(e.item.id or e.item)
	if not id then return end
	if e.on then
		G.lcItems[id] = { rec = e.rec, t = e.t, link = e.item.link, name = e.item.name, note = e.note }
	else
		G.lcItems[id] = nil
	end
end

-- An item's loot exception (decision 103): "always" joins the loot queue whatever its quality, "never" never does,
-- "off" takes the exception away
K["loot-rule"] = function(G, e)
	local id = type(e.item) == "table" and e.item.id or e.item
	id = id and tostring(id)
	if not id then return end
	if e.mode == "always" or e.mode == "never" then
		local item = type(e.item) == "table" and e.item or {}
		G.lootRules[id] = { mode = e.mode, rec = e.rec, t = e.t, link = item.link, name = item.name }
	else
		G.lootRules[id] = nil
	end
end

K["setting"] = function(G, e) applySetting(G, e, false) end

-- A List Set made with no instance takes the one its first Raid is in (decision 125). by: the entry that gave it.
-- One for a raid CrownFall knows only by name (decision 136) takes the game's number from the first Raid in a raid of
-- that name, or in another one its Loot Master said to start it in anyway (link): from then on it's that raid's.
local function learnInstance(G, set, inst, by)
	if not set or type(inst) ~= "table" or inst.id == nil then return end
	if set.inst == nil then
		set.inst = { id = inst.id, name = inst.name }
	elseif type(set.inst) == "table" and set.inst.id == nil and not set.inst.test then
		if inst.link == true then set.inst = { id = inst.id, name = inst.gf or inst.name }
		elseif E.SetIsFor(set.inst, inst) then set.inst = { id = inst.id, name = set.inst.name }
		else return end
	else
		return
	end
	set.learned = by
end

K["raid-start"] = function(G, e)
	-- the week its entry names, the same on every copy (self-audit A5); a start the entry's time puts outside that week
	-- (its officer's reading of the reset a moment off, right at the reset) is in the week that holds it
	local week = tonumber(e.week)
	if not week or week ~= week or math.abs(week) == math.huge then week = E.Week(e.t, G.anchor) end
	if e.t < week or e.t >= week + WEEK then week = week + floor((e.t - week) / WEEK) * WEEK end
	G.raids[e.raid] = {
		id = e.raid, set = e.set, inst = e.inst, lm = e.rec, start = e.t, week = week,
		fixed = e.fixed or {}, status = {}, ever = {}, guests = {}, last = e.t, queue = {}, takeovers = {},
		started = e.id, noLoot = {},
	}
	G.open[e.raid] = G.raids[e.raid]
	learnInstance(G, G.listSets[e.set], e.inst, e.id)
end
-- The Loot Master's game was outside when the Raid started, and is in an instance now (decision 125): the Raid is in
-- it, and so is its List Set if it had none
K["raid-inst"] = function(G, e)
	local r = G.raids[e.raid]
	if not r or r.inst ~= nil or type(e.inst) ~= "table" or e.inst.id == nil then return end
	r.inst = { id = e.inst.id, name = e.inst.name }
	learnInstance(G, G.listSets[r.set], e.inst, e.id)
end
K["raid-end"] = function(G, e)
	local r = G.raids[e.raid]
	if r and not r.ended then endRaid(G, r, e.t, e.how or "end") end
	if r and r.how == "auto" and e.how ~= "auto" then r.how = e.how end
	flushPending(G, e.t)
end
K["raid-take-over"] = function(G, e)
	local r = G.raids[e.raid]
	if r then
		r.takeovers[#r.takeovers + 1] = { from = r.lm, to = e.rec, t = e.t }
		r.lm = e.rec
	end
end
K["attendance"] = function(G, e)
	local r = G.raids[e.raid]
	if not r then return end
	for pid, st in pairs(e.st or {}) do
		r.status[pid] = st
		if st ~= "A" then
			r.ever[pid] = r.ever[pid] == "P" and "P" or st
			-- a Player is in one group at a time: marked in two running Raids is a conflict
			for oid, o in pairs(G.open) do
				if oid ~= r.id and o.set == r.set and raidRunningAt(G, o, e.t) and o.status[pid] and o.status[pid] ~= "A" then
					G.conflicts[#G.conflicts + 1] = { kind = "both", player = pid, a = oid, b = r.id, entry = e.id }
				end
			end
			local pl = G.players[pid]
			if pl and pl.guest then r.guests[pid] = true end
		end
	end
end
K["loot"] = function(G, e)
	local r = G.raids[e.raid]
	if not r then return end
	for i, it in ipairs(e.items or {}) do
		r.queue[#r.queue + 1] = { key = e.id .. "#" .. i, item = it, boss = e.boss, t = e.t, entry = e.id }
	end
end
K["nothing-to-bid"] = function(G, e)
	local r = G.raids[e.raid]
	if r and e.boss then r.noLoot[e.boss.name or "?"] = true end
end
K["bids-reset"] = function() end
K["undo"] = function() end
K["import"] = function() end
K["take-copy"] = function() end

-- Decision 120: from the first entry in the Log with this CrownFall's mark, a Take off or a Reset of the guild's
-- settings recorded alone (as 0.1.0-beta6 and older did) is set aside, on every copy alike, as each works the Log out
-- in the same order; so is taking off as an away Guest someone who isn't a Guest then. Before the mark they apply as
-- they always did, so a Log from before keeps its history.
local function setAside(G, e)
	if not (G.v2 or (tonumber(e.v) or 0) >= 2) then return nil end
	if e.k == "remove" or (e.k == "setting" and e.reset) then return "needs-signoffs" end
	if e.k == "guest-removed" then
		local pl = G.players[e.pid]
		if not (pl and pl.guest) then return "not-guest" end
	end
	return nil
end

-- ---------------------------------------------------------------- Worth a look (decision 168)

-- The Log marks entries that left the usual path. Each copy works them out as it applies the Log, from the state each
-- entry found, so nothing is saved or sent. A mark keeps facts only (who, which List); the Log puts them in words, and
-- E.Marks decides at reading time whether a move or an Undo touched the recorder's own Player.

-- Who said Need in an entry's answers: { pid = , name = } for each, nil when the entry kept no answers. Older entries
-- may keep only their bidders (pids in Position order), which say the same.
local function saidNeed(G, answers, bidders)
	local out, seen = {}, {}
	local function add(pid, name)
		local k = pid or name
		if not k or seen[k] then return end
		seen[k] = true
		out[#out + 1] = { pid = pid, name = name }
	end
	if type(answers) == "table" then
		for key, a in pairs(answers) do
			local p = type(a) == "table" and (a.p or (type(key) == "string" and key)) or nil
			if type(p) == "string" and a.a == "N" then
				if G.players[p] then add(p) else add(E.PlayerOfChar(G, p), p) end
			end
		end
		return out
	end
	if type(bidders) == "table" then
		for _, pid in ipairs(bidders) do if type(pid) == "string" then add(pid) end end
		return out
	end
	return nil
end

local function canWin(r, pid)
	local s = r and pid and r.status[pid]
	return s == "P" or s == "W"
end

local function addMark(G, e, m)
	local list = G.marks[e.id]
	if not list then list = {}; G.marks[e.id] = list end
	list[#list + 1] = m
end

local MARK = {}
-- A1 (passed over a higher bidder who could win) and A2 (given to someone who didn't say Need). An LC item is the loot
-- council's pick, so A1 leaves it alone (decision 38).
MARK["award"] = function(G, e)
	local said = saidNeed(G, e.answers, e.bidders)
	if not said then return end
	local r, l = G.raids[e.raid], G.lists[e.list]
	local winner = false
	for _, n in ipairs(said) do if n.pid == e.to then winner = true end end
	if not winner then addMark(G, e, { k = "not-bidder", who = { { pid = e.to } } }) end
	if not l or E.IsLC(G, e.item) then return end
	local pos = {}
	for i, pid in ipairs(l.order) do pos[pid] = i end
	local at = pos[e.to]
	if not at then return end
	local higher = {}
	for _, n in ipairs(said) do
		if n.pid and n.pid ~= e.to and pos[n.pid] and pos[n.pid] < at and canWin(r, n.pid) then higher[#higher + 1] = n end
	end
	if #higher == 0 then return end
	table.sort(higher, function(x, y) return pos[x.pid] < pos[y.pid] end)
	addMark(G, e, { k = "higher", list = e.list, who = higher, note = e.note })
end
-- A3: given without the List while someone who could win said Need
MARK["award-no-suicide"] = function(G, e)
	local said = saidNeed(G, e.answers)
	if not said then return end
	local r, who = G.raids[e.raid], {}
	for _, n in ipairs(said) do if canWin(r, n.pid) then who[#who + 1] = n end end
	if #who > 0 then addMark(G, e, { k = "no-list", who = who }) end
end
-- A4 and A5: a move up by hand (a move down is how missed weeks are handled, so it's left alone)
MARK["move"] = function(G, e)
	local from, to = tonumber(e.from), tonumber(e.to)
	if from and to and to < from then addMark(G, e, { k = "up", pid = e.pid, rec = e.rec, note = e.note }) end
end
-- A4 and A6: an Award taken back, when it was the recorder's own, or late (after its Raid ended, or after a later
-- Award on the same List, even one taken back since). One taken back straight away is a misclick fixed (decision 78).
MARK["undo"] = function(G, e)
	if G.notApplied[e.id] then return end
	local target = e.undoes and G.byId[e.undoes]
	if not target or target.k ~= "award" then return end
	addMark(G, e, { k = "took-back", pid = target.to, rec = e.rec })
	local r = target.raid and G.raids[target.raid]
	if r and r.ended then addMark(G, e, { k = "late-ended" }); return end
	local from, upto = G.index[target.id], G.index[e.id]
	for i = (from or 0) + 1, (upto or 0) - 1 do
		local l = G.log[i]
		if l.k == "award" and l.list == target.list then addMark(G, e, { k = "late-award", list = target.list }); return end
	end
end
-- An alt's own spots gone from the Lists by one officer's link (decision 219): it takes no sign-offs, so it's easy to find
MARK["link"] = function(G, e)
	local took, removed = E.TookSpots(e)
	if took then addMark(G, e, { k = "spots", moved = not removed or nil, who = { { pid = e.own.id, name = e.own.name } } }) end
end
-- A7: bids reset when the answers it cleared had a Need
MARK["bids-reset"] = function(G, e)
	local said = saidNeed(G, e.cleared)
	if said and #said > 0 then addMark(G, e, { k = "reset", who = said }) end
end

-- Decision 182 (Shweep, 9 Dec: "log should have a record of all needs and what position they were when they needed so
-- people can look back at an award and see what happened there"): who said Need on an Award, each with their Position
-- on its List just before it and whether they were Present, on the Waitlist or Absent then. Worked out like the marks,
-- as each copy applies the Log, so nothing new is saved or sent. An Award Without Suicide and a Reset bids keep the
-- Needs without Positions: neither moves anyone on a List.
local NEED = {}
local function needRows(G, e, answers, bidders, lid)
	local said = saidNeed(G, answers, bidders)
	if not said then return end
	local r, l = G.raids[e.raid], lid and G.lists[lid]
	local pos = {}
	if l then for i, pid in ipairs(l.order) do pos[pid] = i end end
	-- what each Need said with it: the item it would replace, or Need said in raid chat
	local said2 = {}
	if type(answers) == "table" then
		for _, a in pairs(answers) do
			if type(a) == "table" and a.a == "N" and type(a.p) == "string" then said2[a.p] = a end
		end
	end
	local rows = {}
	for _, n in ipairs(said) do
		local a = (n.pid and said2[n.pid]) or (n.name and said2[n.name]) or nil
		rows[#rows + 1] = { pid = n.pid, name = n.name, pos = n.pid and pos[n.pid] or nil, st = n.pid and r and r.status[n.pid] or nil,
			rep = a and a.r or nil, rname = a and type(a.rname) == "string" and a.rname or nil, chat = a and a.chat or nil }
	end
	sort(rows, function(x, y)
		if x.pos and y.pos then return x.pos < y.pos end
		if x.pos or y.pos then return x.pos ~= nil end
		return tostring(x.pid or x.name) < tostring(y.pid or y.name)
	end)
	G.needs[e.id] = { list = l and lid or nil, rows = rows }
end
NEED["award"] = function(G, e) needRows(G, e, e.answers, e.bidders, e.list) end
NEED["award-no-suicide"] = function(G, e) needRows(G, e, e.answers) end
NEED["bids-reset"] = function(G, e) needRows(G, e, e.cleared) end

-- Who said Need on an entry (decision 182): { list = , rows = { { pid, name, pos, st, rep, rname, chat } } } in Position
-- order, or nil when it kept no answers
function E.Needs(G, id) return G.needs and G.needs[id] end

-- The marks on an entry, in words' order, or nil: a move up or an Award taken back by its own winner's officer counts
-- as their own place (any of their characters, as the Log stands now)
function E.Marks(G, id)
	local raw = G.marks and G.marks[id]
	if not raw then return nil end
	local out = {}
	for _, m in ipairs(raw) do
		local own = m.pid and E.PlayerOfChar(G, m.rec) == m.pid
		if m.k == "up" then
			out[#out + 1] = own and { k = "own-up", rec = m.rec } or { k = "up", note = m.note }
		elseif m.k == "took-back" then
			if own then out[#out + 1] = { k = "own-took-back", rec = m.rec } end
		else
			out[#out + 1] = m
		end
	end
	return #out > 0 and out or nil
end

local function applyEntry(G, e)
	G.cache = nil
	autoEnd(G, e.t)
	local mark = MARK[e.k]
	if mark then pcall(mark, G, e) end
	local need = NEED[e.k]
	if need then pcall(need, G, e) end
	if not G.undone[e.id] then
		local f = K[e.k]
		local why = f and setAside(G, e)
		if why then G.notApplied[e.id] = { why = why }; f = nil end
		if f then
			local ok, err = pcall(f, G, e)
			if not ok then G.broken = G.broken or {}; G.broken[e.id] = tostring(err) end
		end
	end
	local r = e.raid and G.raids[e.raid]
	if r and e.t > r.last and not r.ended then r.last = e.t end
	noteFork(G, e)
	for _, lid in ipairs(lists(e)) do G.lastOn[lid] = e.id end
	G.lastT = e.t
	if not G.v2 and (tonumber(e.v) or 0) >= 2 then G.v2 = e.id end
	if e.h then G.mine[e.rec] = e.h:sub(1, 12) end
end

-- ---------------------------------------------------------------- undo (decision 42)

-- Which List Set each List is in, from the entries that make Lists, so it's known before the Lists are built
local function noteLists(G, e)
	local function note(l, sid)
		if type(l) == "table" and l.id and sid then G.listSetOf[l.id] = sid end
	end
	if (e.k == "create-set" or e.k == "copy-set") and type(e.set) == "table" and type(e.lists) == "table" then
		for _, l in ipairs(e.lists) do note(l, e.set.id) end
	elseif e.k == "create-list" then
		note(e.list, e.set)
	end
end

local function setOfList(G, lid)
	local l = G.lists[lid]
	return l and l.set or G.listSetOf[lid]
end

-- Was this Player's record made by an entry before the one at idx (so undoing that one leaves the record)?
local function madeBefore(G, pid, idx)
	local function has(list)
		for _, p in ipairs(type(list) == "table" and list or {}) do if type(p) == "table" and p.id == pid then return true end end
		return false
	end
	for i = 1, idx - 1 do
		local x = G.log[i]
		if not G.undone[x.id] then
			if (x.k == "create-set" or x.k == "copy-set") and (has(x.players) or has(x.known)) then return true end
			if x.k == "roll-in" and type(x.p) == "table" and x.p.id == pid then return true end
		end
	end
	return false
end

-- Does a later entry make a Player of one of these characters, or link one again? With the link undone, two Players
-- would have it (decision 219).
local function usesChar(l, keys)
	local function has(p)
		if type(p) ~= "table" then return false end
		if keys[E.Key(p.name) or ""] then return true end
		for _, c in ipairs(type(p.alts) == "table" and p.alts or {}) do
			if type(c) == "table" and keys[E.Key(c.name) or ""] then return true end
		end
		return false
	end
	if l.k == "link" then return has(l.char) or has(l.own) end
	if l.k == "roll-in" then return type(l.p) == "table" and not l.p.known and has(l.p) end
	if l.k == "create-set" then
		for _, p in ipairs(type(l.players) == "table" and l.players or {}) do if has(p) then return true end end
	end
	return false
end

-- Why the entry at idx can't be undone by an Undo standing at upto in the Log (#log + 1 for a new one), or nil:
-- "later": a later entry moved the same Players on a List it changed, or settled the same item again;
-- with deps (Undo entries from beta4 on), entries from before beta4 that were made from what it did:
-- "copied": a List Set copied from Lists it changed (that copy reads them as they stand when it applies);
-- "used-later": a New List Set or roll-in that uses the Player it rolled in without carrying their record.
-- Returns the reason and the entry in the way (self-audit A3, A8).
local function undoBlock(G, e, idx, upto, deps)
	local moved, sets = {}, {}
	if type(e.ch) == "table" then
		for lid, c in pairs(e.ch) do
			moved[lid] = changeMoved(c)
			local sid = setOfList(G, lid)
			if sid then sets[sid] = true end
		end
	end
	if e.k == "roll-in" and e.set then sets[e.set] = true end
	local made = deps and e.k == "roll-in" and type(e.p) == "table" and e.p.id
	if made and madeBefore(G, made, idx) then made = nil end
	local chars
	if E.TookSpots(e) then
		chars = {}
		for _, c in ipairs(type(e.own.alts) == "table" and e.own.alts or {}) do if type(c) == "table" and E.Key(c.name) then chars[E.Key(c.name)] = true end end
		for _, n in ipairs({ e.own.name or false, type(e.char) == "table" and e.char.name or false }) do if n and E.Key(n) then chars[E.Key(n)] = true end end
	end
	for i = idx + 1, upto - 1 do
		local l = G.log[i]
		local skip = G.undone[l.id] or (l.k == "undo" and G.index[l.undoes] and G.index[l.undoes] >= idx)
		if not skip then
			if type(l.ch) == "table" then
				for lid, c in pairs(l.ch) do
					local m = moved[lid]
					if m then
						for pid in pairs(changeMoved(c)) do
							if m[pid] then return "later", l.id end
						end
					end
				end
			end
			-- a later Award on the same item key means it was settled again
			if e.key and l.key == e.key and (l.k == "award" or l.k == "award-no-suicide") then return "later", l.id end
			if chars and usesChar(l, chars) then return "linked-later", l.id end
			if deps then
				if l.k == "copy-set" and type(l.members) ~= "table" and sets[l.from] then return "copied", l.id end
				if made and l.k == "create-set" and type(l.known) ~= "table" then
					for _, ls in ipairs(type(l.lists) == "table" and l.lists or {}) do
						if type(ls.order) == "table" and indexOf(ls.order, made) then return "used-later", l.id end
					end
				elseif made and l.k == "roll-in" and type(l.p) == "table" and l.p.id == made and not l.p.known then
					return "used-later", l.id
				end
			end
		end
	end
	return nil
end

-- An Undo is judged against the Log up to its own time, as every copy holds it: one merged with an entry its officer
-- hadn't seen, that the Undo would undercut, is set aside, in the Log for everyone to see (self-audit A8)
local function judgeUndo(G, e, i)
	local target = e.undoes and G.byId[e.undoes]
	local ti = target and G.index[target.id]
	local why, by
	if not target or ti >= i then why = "unknown"
	elseif not E.CanBeUndone(target) then why = "kind"
	elseif G.undone[target.id] then why, by = "undone", G.undone[target.id]
	else why, by = undoBlock(G, target, ti, i, e.deps) end
	if why then G.notApplied[e.id] = { why = why, by = by } else G.undone[target.id] = e.id end
end

-- Work out everything from the Log. now: the server's clock, for Raids that have ended by themselves since.
-- A Start over (decision 114): every entry before the newest one that counts is dropped from this copy, and from what
-- waits to join it
local function dropBeforeStart(G)
	local start
	for i = #G.log, 1, -1 do
		if G.log[i].k == "start-over" and E.ValidStartOver(G.log[i]) then start = i; break end
	end
	if not start then return end
	local first = G.log[start]
	if start > 1 then
		local n = #G.log
		for i = start, n do G.log[i - start + 1] = G.log[i] end
		for i = n - start + 2, n do G.log[i] = nil end
	end
	for _, b in ipairs({ "held", "unverified", "waiting" }) do
		for id, x in pairs(G[b] or {}) do
			if type(x) ~= "table" or not finite(x.t) or before(x, first) then G[b][id] = nil; if G.from then G.from[id] = nil end end
		end
	end
end
E.StartOf = function(G) return G.era and G.byId and G.byId[G.era.id] end

-- watch(G, e, applied): called before (false) and after (true) each entry applies, for a reader that wants the state
-- as each entry found it (the readable copy's Positions), in one pass
function E.Rebuild(G, now, watch)
	reset(G)
	sort(G.log, before)
	dropBeforeStart(G)
	for i, e in ipairs(G.log) do
		G.byId[e.id], G.index[e.id] = e, i
		noteLists(G, e)
	end
	for i, e in ipairs(G.log) do
		if e.k == "undo" then judgeUndo(G, e, i) end
	end
	if watch then
		for _, e in ipairs(G.log) do
			watch(G, e, false)
			applyEntry(G, e)
			watch(G, e, true)
		end
	else
		for _, e in ipairs(G.log) do applyEntry(G, e) end
	end
	if now then clockEnd(G, now) end
	return G
end

-- Add an entry (recorded here or received). Returns true when it was new.
function E.Add(G, e, now)
	local valid, why = E.ValidEntry(e, now)
	if not valid then return false, "bad", why end
	if G.byId and G.byId[e.id] then return false, "duplicate" end
	if not G.byId then E.Rebuild(G, now) end
	-- from before the guild started over: not part of this Log any more (decision 114)
	local start = E.StartOf(G)
	if start and before(e, start) then return false, "before-start" end
	local last = G.log[#G.log]
	G.log[#G.log + 1] = e
	local inOrder = e.k ~= "undo" and e.k ~= "start-over" and (not last or before(last, e))
	-- in a batch, once one entry needs the Log worked out again, the rest wait for that one rebuild (E.EndBatch)
	if G.batch and (G.batch.rebuild or not inOrder) then
		G.batch.rebuild = true
		G.byId[e.id], G.index[e.id] = e, #G.log
		noteLists(G, e)
		return true
	end
	if inOrder then
		-- what the clock ended is taken back first: this entry may fall before it (self-audit A9)
		takeBack(G)
		G.byId[e.id], G.index[e.id] = e, #G.log
		noteLists(G, e)
		applyEntry(G, e)
		if now then clockEnd(G, now) end
	else
		E.Rebuild(G, now)
	end
	return true
end

-- A batch of arrivals (a catch-up's message, an import): an Undo or an entry older than the newest one works the whole
-- Log out again, so in a batch that happens once, at the end, not for each (the scale profiling: minutes at a few
-- years' data). fn runs with the batch open; the Log is worked out once after it, even if fn fails.
function E.Batch(G, now, fn)
	if G.batch then return fn() end
	if not G.byId then E.Rebuild(G, now) end
	G.batch = { rebuild = false }
	local ok, a, b = pcall(fn)
	local redo = G.batch.rebuild
	G.batch = nil
	if redo then E.Rebuild(G, now) end
	if not ok then error(a, 0) end
	return a, b
end

-- This CrownFall's mark on the entries it records (decision 120): 2 from 0.1.0-beta8
E.ENTRY_V = 2
-- the entries that drop what came before them carry the mark whatever the Log holds
local MARKED = { ["start-over"] = true }

-- Build and add an entry recorded by me. ctx = { me = full name, now = server time, v = the mark an older copy would
-- write, for tests that stand in for one }
function E.Record(G, ctx, k, fields)
	local now = ctx.now
	local last = G.log[#G.log]
	local t = now
	if last and last.t >= t then
		t = last.t
		if tostring(ctx.me) < tostring(last.rec) then t = t + 1 end
	end
	G.counter = (G.counter or 0) + 1
	local e = fields or {}
	e.k, e.t, e.rec, e.s = k, t, ctx.me, G.counter
	e.id = ctx.me .. "@" .. t .. "." .. G.counter
	-- the mark, on what this copy records until its Log holds one: one is all decision 120 needs, and the saved file
	-- stays smaller
	local v = tonumber(ctx.v) or E.ENTRY_V
	if v >= 2 and (not G.v2 or MARKED[k]) then e.v = v end
	-- my previous entry (decision 123): when my copy vouches for my newest, the ones before it follow
	if v >= 2 and G.mine and G.mine[ctx.me] then e.mp = G.mine[ctx.me] end
	if e.ch then
		e.prev, e.pf = {}, {}
		for lid in pairs(e.ch) do
			local pid = G.lastOn[lid]
			e.prev[lid] = pid or false
			local pe = pid and G.byId[pid]
			e.pf[lid] = pe and pe.h and pe.h:sub(1, 12) or false
		end
	end
	if ns.Codec and ns.Codec.Fingerprint then e.h = ns.Codec.Fingerprint(e) end
	-- an entry this copy can't take (a damaged field) isn't kept or sent
	local added, why, detail = E.Add(G, e, now)
	if not added then return nil, detail or why end
	return e
end

-- An id for a new Player, List, List Set or Raid, from the entry that makes it
function E.NewId(prefix, ctx, n)
	return prefix .. E.Hex8(ctx.me .. "|" .. ctx.now .. "|" .. (n or 0) .. "|" .. tostring(ctx.salt or ""))
end

-- ---------------------------------------------------------------- reading the state

function E.SetLists(G, sid)
	local set = G.listSets[sid]
	local r = {}
	for _, lid in ipairs(set and set.lists or {}) do
		local l = G.lists[lid]
		if l and not l.deleted then r[#r + 1] = l end
	end
	return r
end
-- A List Set's deleted Lists, the newest first (decision 217)
function E.DeletedLists(G, sid)
	local set = G.listSets[sid]
	local r = {}
	for _, lid in ipairs(set and set.lists or {}) do
		local l = G.lists[lid]
		if l and l.deleted then r[#r + 1] = l end
	end
	sort(r, function(a, b)
		if a.deleted.t ~= b.deleted.t then return a.deleted.t > b.deleted.t end
		return a.id < b.id
	end)
	return r
end

function E.SetsInOrder(G, includeDeleted)
	local r = {}
	for _, s in pairs(G.listSets) do if not s.gone and (includeDeleted or not s.deleted) then r[#r + 1] = s end end
	sort(r, function(a, b)
		local la, lb = E.LastRaidOf(G, a.id) or 0, E.LastRaidOf(G, b.id) or 0
		if la ~= lb then return la > lb end
		return a.name:lower() < b.name:lower()
	end)
	return r
end

function E.LastRaidOf(G, sid)
	local t
	for _, r in pairs(G.raids) do if r.set == sid and (not t or r.start > t) then t = r.start end end
	return t
end

-- The raids and dungeons a List Set can be for, from the game's Group Finder (decision 125). acts: { { id, name, raid,
-- size } } as the game lists them. Out: raids, then dungeons, each by name; an instance the Group Finder lists more
-- than once (Scarlet Monastery's wings, Lower and Upper Blackrock Spire) once, under the name its entries share.
-- Zones and continents (an ID of 0 or 1) aren't instances.
local function sharedName(names)
	if #names == 1 then return names[1] end
	local words = {}
	for i, n in ipairs(names) do
		words[i] = {}
		for w in n:gmatch("%S+") do words[i][#words[i] + 1] = w end
	end
	local function common(from)
		local out = {}
		for j = 1, #words[1] do
			local w = from == "start" and words[1][j] or words[1][#words[1] - j + 1]
			for i = 2, #words do
				local other = from == "start" and words[i][j] or words[i][#words[i] - j + 1]
				if other ~= w then return out end
			end
			out[#out + 1] = w
		end
		return out
	end
	local front = common("start")
	-- "Scarlet Monastery -" and "Stratholme (": the words before the part that differs
	while #front > 0 and not front[#front]:find("%w") do front[#front] = nil end
	if #front > 0 then return table.concat(front, " ") end
	local back = common("end")
	local r = {}
	for j = #back, 1, -1 do r[#r + 1] = back[j] end
	while #r > 0 and not r[1]:find("%w") do table.remove(r, 1) end
	if #r > 0 then return table.concat(r, " ") end
	local sorted = copy(names)
	sort(sorted)
	return sorted[1]
end
E.SharedName = sharedName
-- Forever's raids by name (decision 136), from the guides: the Raid menu lists them before the game's Group Finder
-- does, and a List Set picked for one takes the game's number at its first Raid there. Shweep, 8 Dec: "no need for
-- Another Raid, i'll be updating this": a raid announced later is added here.
E.KNOWN_RAIDS = {
	{ name = "Barrow Deeps", size = 10 },
	{ name = "Hyjal Summit", size = 20 },
	{ name = "Onyxia's Lair", size = 40 },
}
-- A raid's name as CrownFall compares it: case, spaces, marks, a leading "The" and a closing "s" don't count (the game
-- calls the Stockade "Stormwind Stockade" inside and "Stormwind Stockades" in the Group Finder)
function E.RaidKey(name)
	if type(name) ~= "string" then return nil end
	local k = name:lower()
	k = k:gsub("^%s*the%s+", "")
	k = k:gsub("[^%w]", "")
	k = k:gsub("s$", "")
	if k == "" then return nil end
	return k
end
function E.SameRaid(a, b)
	local ka = E.RaidKey(a)
	return ka ~= nil and ka == E.RaidKey(b)
end
-- A List Set for every raid (decision 213; asked for on CurseForge: one List Set for all of a guild's raids). Its
-- instance has the number 0, which no raid has, and a name an older copy shows as it is; that copy asks before a Raid
-- starts on it and otherwise treats it like any other.
E.ALL_RAIDS = 0
function E.AllRaids() return { id = E.ALL_RAIDS, name = "All raids" } end
function E.IsAllRaids(inst) return type(inst) == "table" and tonumber(inst.id) == E.ALL_RAIDS end
-- Is a List Set's instance (si) the one a Raid is in (inst, with gf: the Group Finder's name for its number)? By number;
-- for a raid known only by name, by name
function E.SetIsFor(si, inst, gf)
	if type(si) ~= "table" or type(inst) ~= "table" then return false end
	if E.IsAllRaids(si) then return inst.type ~= "party" end
	if si.id ~= nil then return inst.id ~= nil and tostring(si.id) == tostring(inst.id) end
	if si.test then return false end
	return E.SameRaid(si.name, inst.name) or E.SameRaid(si.name, gf or inst.gf)
end

-- known: E.KNOWN_RAIDS. Each raid is listed once: one the Group Finder lists keeps the game's name and number, and a
-- known one it doesn't list yet comes with no number.
function E.InstanceChoices(acts, known)
	local byId, list = {}, {}
	for _, a in ipairs(type(acts) == "table" and acts or {}) do
		local id, name = tonumber(a.id), a.name
		if id and id > 1 and id == floor(id) and type(name) == "string" and name ~= "" then
			local c = byId[id]
			if not c then
				c = { id = id, names = {}, seen = {}, raid = false, size = 0 }
				byId[id] = c
				list[#list + 1] = c
			end
			if not c.seen[name] then c.seen[name] = true; c.names[#c.names + 1] = name end
			if a.raid then c.raid = true end
			c.size = math.max(c.size, tonumber(a.size) or 0)
		end
	end
	for _, c in ipairs(list) do
		sort(c.names)
		c.name = sharedName(c.names)
		c.seen = nil
	end
	for _, k in ipairs(type(known) == "table" and known or {}) do
		local found
		for _, c in ipairs(list) do
			if c.raid then
				if E.SameRaid(c.name, k.name) then found = c end
				for _, n in ipairs(c.names) do if E.SameRaid(n, k.name) then found = c end end
			end
		end
		if found then found.known = true
		elseif type(k.name) == "string" and k.name ~= "" then
			list[#list + 1] = { name = k.name, names = { k.name }, raid = true, size = tonumber(k.size) or 0, known = true }
		end
	end
	sort(list, function(a, b)
		if a.raid ~= b.raid then return a.raid end
		if a.name:lower() ~= b.name:lower() then return a.name:lower() < b.name:lower() end
		return (a.id or 0) < (b.id or 0)
	end)
	return list
end

-- The List Set for an instance: by its number; else one for a raid known only by name (decision 136), by the name the
-- game gives inside or the Group Finder's name for that number (gf). The newest by last Raid wins. raid: the instance
-- is a raid, so a List Set for all raids does when it has none of its own (decision 213).
function E.SetByInstance(G, instID, name, gf, raid)
	if not instID and not name then return nil end
	local best, byName, forAll
	local function newer(a, b) return (E.LastRaidOf(G, a.id) or a.created or 0) > (E.LastRaidOf(G, b.id) or b.created or 0) end
	for _, s in pairs(G.listSets) do
		if not s.deleted and type(s.inst) == "table" then
			if E.IsAllRaids(s.inst) then
				if raid and (not forAll or newer(s, forAll)) then forAll = s end
			elseif s.inst.id ~= nil then
				if instID and tostring(s.inst.id) == tostring(instID) and (not best or newer(s, best)) then best = s end
			elseif (name or gf) and E.SetIsFor(s.inst, { name = name }, gf) and (not byName or newer(s, byName)) then
				byName = s
			end
		end
	end
	best = best or byName or forAll
	return best and best.id
end

function E.SetByName(G, name, includeDeleted)
	local key = name and name:lower():match("^%s*(.-)%s*$")
	for _, s in pairs(G.listSets) do
		if s.name:lower() == key and not s.gone and (includeDeleted or not s.deleted) then return s.id, s end
	end
	return nil
end

function E.PlayerName(G, pid)
	local pl = G.players[pid]
	if not pl then return "?" end
	local c = pl.chars[pl.main]
	return c and c.name or pl.main or "?"
end
function E.PlayerClass(G, pid)
	local pl = G.players[pid]
	local c = pl and pl.chars[pl.main]
	return c and c.class
end
function E.Alts(G, pid)
	local pl, r = G.players[pid], {}
	if not pl then return r end
	for key, c in pairs(pl.chars) do if key ~= pl.main then r[#r + 1] = c end end
	sort(r, function(a, b) return a.name < b.name end)
	return r
end

function E.PlayerOfChar(G, name)
	local key = E.Key(name)
	return key and G.charIndex[key] or nil
end

-- Find a Player by "First Last", "First-Last", an alt's name, or a first name only one Player has (the raid group's
-- names, prefer, are checked first). Returns pid, or nil and "none" / "ambiguous".
function E.FindPlayer(G, query, sid, prefer)
	local key = E.Key(query)
	if not key then return nil, "none" end
	local pid = G.charIndex[key]
	if pid and (not sid or (G.listSets[sid] and G.listSets[sid].members[pid])) then return pid end
	if pid and sid then return pid, "not-in-set" end
	if key:find(" ") then return nil, "none" end
	local function firstMatches(names)
		local found = {}
		for _, n in ipairs(names) do
			local k = E.Key(n)
			if k and k:match("^(%S+)") == key then
				local p = G.charIndex[k]
				if p then found[p] = true end
			end
		end
		return found
	end
	if prefer then
		local f, one, n = firstMatches(prefer), nil, 0
		for p in pairs(f) do one, n = p, n + 1 end
		if n == 1 then return one end
	end
	local found, one, n = {}, nil, 0
	for k, p in pairs(G.charIndex) do
		if k:match("^(%S+)") == key and not found[p] and (not sid or (G.listSets[sid] and G.listSets[sid].members[p])) then
			found[p] = true; one = p; n = n + 1
		end
	end
	if n == 1 then return one end
	return nil, n == 0 and "none" or "ambiguous"
end

function E.IsOfficerRank(G, rank, ranks)
	if rank == 0 then return true end
	ranks = ranks or (G.settings and G.settings.officerRanks) or E.DEFAULTS.officerRanks
	for _, r in ipairs(ranks) do if r == rank then return true end end
	return false
end

-- ---------------------------------------------------------------- Raids

function E.Running(G, now)
	local r = {}
	for _, raid in pairs(G.raids) do if raidRunningAt(G, raid, now) then r[#r + 1] = raid end end
	sort(r, function(a, b) return a.start < b.start end)
	return r
end
function E.IsRunning(G, rid, now) return raidRunningAt(G, G.raids[rid], now) end

function E.RaidOfLM(G, me, now)
	for _, r in ipairs(E.Running(G, now)) do if r.lm == me then return r end end
	return nil
end

-- The running Raid a Player is Present or Waitlisted in (one group at a time)
function E.RaidOfPlayer(G, pid, now, sid)
	for _, r in ipairs(E.Running(G, now)) do
		if (not sid or r.set == sid) and r.status[pid] and r.status[pid] ~= "A" then return r end
	end
	return nil
end

function E.Status(r, pid)
	return r and r.status[pid] or "A"
end

function E.PresentSet(r)
	local s = {}
	if r then for pid, st in pairs(r.status) do if st == "P" or st == "W" then s[pid] = true end end end
	return s
end

-- The settings a Raid runs on: its start entry's, else the guild's now
function E.Fixed(G, r, key)
	if r and r.fixed and r.fixed[key] ~= nil then return r.fixed[key] end
	return G.settings[key]
end

function E.LockedBy(G, now)
	return E.Running(G, now)
end

-- ---------------------------------------------------------------- the loot order (decision 54)

function E.Queue(G, rid)
	local r = G.raids[rid]
	local out = {}
	if not r then return out end
	for _, q in ipairs(r.queue) do
		local settledBy = G.settled[q.key]
		out[#out + 1] = { key = q.key, item = q.item, boss = q.boss, t = q.t, settled = settledBy }
	end
	return out
end

function E.UpNow(G, rid)
	for _, q in ipairs(E.Queue(G, rid)) do if not q.settled then return q end end
	return nil
end

-- ---------------------------------------------------------------- missed weeks (R8, decision 42)

-- Weeks settled (before the current one) with at least one Raid of the set, newest first. A Raid's week is the one its
-- start entry names; two copies' readings of the same reset are one week (self-audit A5).
-- Worked out once for the state as it stands, kept until the next entry applies (applyEntry clears G.cache): the Lists
-- tab asks for missed weeks on every row, and sorting every Raid ever each time took seconds at a few years' data
local function cached(G, key, make)
	G.cache = G.cache or {}
	local v = G.cache[key]
	if v == nil then v = make(); G.cache[key] = v end
	return v
end
local function setRaids(G, sid)
	return cached(G, "raids:" .. tostring(sid), function()
		local list = {}
		for _, raid in pairs(G.raids) do if raid.set == sid then list[#list + 1] = raid end end
		return list
	end)
end

-- (the list it returns is shared: read it, don't change it)
function E.RaidWeeks(G, sid, curWeek)
	return cached(G, "weeks:" .. tostring(sid) .. ":" .. tostring(curWeek), function()
		local all, r = {}, {}
		for _, raid in ipairs(setRaids(G, sid)) do
			if weekBefore(raid.week, curWeek) then all[#all + 1] = raid.week end
		end
		sort(all, function(a, b) return a > b end)
		for _, w in ipairs(all) do
			if not (r[#r] and E.SameWeek(r[#r], w)) then r[#r + 1] = w end
		end
		return r
	end)
end

function E.Attended(G, sid, pid, week)
	for _, raid in ipairs(setRaids(G, sid)) do
		if E.SameWeek(raid.week, week) and raid.ever[pid] then return true end
	end
	return false
end

-- { [pid] = since when their missed weeks count here }, for everyone whose do (the table is shared: read it only)
function E.CountsSince(G, sid)
	return cached(G, "since:" .. tostring(sid), function() return G.listSets[sid] and countsSince(G, G.listSets[sid]) or {} end)
end

-- Missed weeks in a row, as of the last weekly reset; 0 for Guests or with missed weeks off
function E.Missed(G, sid, pid, curWeek)
	if not G.settings.missedOn then return 0, false end
	local pl, set = G.players[pid], G.listSets[sid]
	if not pl or pl.guest or not set or not set.members[pid] then return 0, false end
	-- a List Set with a raid team counts only that team, each from when they were put on it (decision 220)
	local since = E.CountsSince(G, sid)[pid]
	if not since then return 0, false end
	local joined = E.Week(since, G.anchor)
	local n = 0
	for _, w in ipairs(E.RaidWeeks(G, sid, curWeek)) do
		if weekBefore(w, joined) then break end
		if E.Attended(G, sid, pid, w) then break end
		n = n + 1
	end
	return n, n >= (G.settings.flagAt or 3)
end

-- Who missed a given settled week (for the weekly line in the Log)
function E.MissedThatWeek(G, sid, week)
	local out = {}
	local set = G.listSets[sid]
	if not set then return out end
	local any = false
	for _, raid in pairs(G.raids) do if raid.set == sid and E.SameWeek(raid.week, week) then any = true end end
	if not any then return out end
	for pid, since in pairs(E.CountsSince(G, sid)) do
		local pl = G.players[pid]
		if pl and not pl.guest and not weekBefore(week, E.Week(since, G.anchor)) and not E.Attended(G, sid, pid, week) then
			out[#out + 1] = pid
		end
	end
	sort(out, function(a, b) return E.PlayerName(G, a) < E.PlayerName(G, b) end)
	return out
end

-- Has this Player ever been Present or on the Waitlist (first raid warning, R9)? Imported Players count.
function E.HasRaided(G, pid, beforeRaid)
	local pl = G.players[pid]
	if pl and pl.imported then return true end
	for rid, raid in pairs(G.raids) do
		if rid ~= beforeRaid and raid.ever[pid] then return true end
	end
	return false
end

-- Guests away for the guest weeks (raid weeks of the set without them): taken off by an entry (decision 51)
function E.GuestsToRemove(G, sid, curWeek)
	local out = {}
	local set = G.listSets[sid]
	if not set then return out end
	-- weeks the weekly reset has settled, as for missed weeks: tonight's Raid doesn't count yet (self-audit A10)
	local weeks = E.RaidWeeks(G, sid, curWeek)
	for pid, m in pairs(set.members) do
		local pl = G.players[pid]
		if pl and pl.guest then
			local away = 0
			for _, w in ipairs(weeks) do
				if weekBefore(w, E.Week(m.t or 0, G.anchor)) then break end
				if E.Attended(G, sid, pid, w) then break end
				away = away + 1
			end
			if away >= (G.settings.guestWeeks or 4) then out[#out + 1] = pid end
		end
	end
	return out
end

-- ---------------------------------------------------------------- List Sets that look finished (decision 121)

-- How many raid weeks another List Set for the same instance has had Raids in, since this one's last, before this one
-- looks finished
E.MOVED_ON_WEEKS = 3
local finishedSets

-- The List Sets that look finished, from what the Log shows and never from time alone. Each { sid, by, n }: by, another
-- List Set for the same instance, has had Raids in n raid weeks (E.MOVED_ON_WEEKS or more) since this one's last Raid,
-- or since it was made if it never had one. Two raid teams' List Sets never say it of each other (decision 220). Until
-- 0.7.0 one made later with the same Players said it after a single Raid, which a second team's copy always did.
-- Archived List Sets, those in use and those with no instance aren't. By name.
-- Worked out once for the state as it stands and the Raids running (the tasks list asks on every render).
function E.FinishedSets(G, now)
	local inUse, ids = {}, {}
	for _, r in ipairs(E.Running(G, now)) do inUse[r.set] = true; ids[#ids + 1] = tostring(r.set) end
	sort(ids)
	return cached(G, "finished:" .. concat(ids, ","), function() return finishedSets(G, inUse) end)
end
finishedSets = function(G, inUse)
	local out = {}
	local raids, last = {}, {}
	for _, r in pairs(G.raids) do
		local l = raids[r.set] or {}
		raids[r.set] = l
		l[#l + 1] = r
		if not last[r.set] or r.start > last[r.set] then last[r.set] = r.start end
	end
	local function inst(s) return not s.deleted and not s.gone and type(s.inst) == "table" and s.inst.id ~= nil and tostring(s.inst.id) or nil end
	-- the List Set that has moved on furthest: the most weeks, then the one made last, then by id
	local function better(f, best)
		if not best then return true end
		if f.n ~= best.n then return f.n > best.n end
		local a, b = G.listSets[f.by].created or 0, G.listSets[best.by].created or 0
		if a ~= b then return a > b end
		return f.by < best.by
	end
	for sid, s in pairs(G.listSets) do
		local key = inst(s)
		if key and not inUse[sid] then
			local since = last[sid] or s.created or 0
			local best
			for oid, o in pairs(G.listSets) do
				if oid ~= sid and inst(o) == key and not (s.team and o.team and s.team ~= o.team) then
					local weeks, nw = {}, 0
					-- Raids that have ended: one still running doesn't count yet
					for _, r in ipairs(raids[oid] or {}) do
						if r.ended and r.start > since and not weeks[r.week] then weeks[r.week] = true; nw = nw + 1 end
					end
					local f = nw >= E.MOVED_ON_WEEKS and { sid = sid, by = oid, n = nw }
					if f and better(f, best) then best = f end
				end
			end
			if best then out[#out + 1] = best end
		end
	end
	sort(out, function(a, b)
		local x, y = G.listSets[a.sid].name:lower(), G.listSets[b.sid].name:lower()
		if x ~= y then return x < y end
		return a.sid < b.sid
	end)
	return out
end

-- ---------------------------------------------------------------- raid teams, read (decision 220)

-- The team a List Set has, or nil
function E.TeamOf(G, sid)
	local set = G.listSets[sid]
	return set and set.team and G.teams[set.team] or nil
end
-- { [pid] = the key of the character they're on the team with }, and the names on it who aren't Players yet, each
-- { name = , class = } (both are shared: read them only)
function E.TeamPlayers(G, tid)
	local r = cached(G, "team:" .. tostring(tid), function() return { teamWho(G, G.teams[tid]) } end)
	return r[1], r[2]
end
-- Is this Player outside the team a List Set has? Never on one with no team
function E.OffTeam(G, sid, pid)
	local team = E.TeamOf(G, sid)
	return team ~= nil and not E.TeamPlayers(G, team.id)[pid]
end
-- How many are on it: Players, and names who aren't Players yet
function E.TeamSize(G, tid)
	local who, new = E.TeamPlayers(G, tid)
	local n = #new
	for _ in pairs(who) do n = n + 1 end
	return n
end
-- Every team, by name
function E.TeamsInOrder(G)
	local r = {}
	for _, t in pairs(G.teams) do r[#r + 1] = t end
	sort(r, function(a, b)
		local x, y = a.name:lower(), b.name:lower()
		if x ~= y then return x < y end
		return a.id < b.id
	end)
	return r
end
-- The List Sets that have a team, archived ones left out, in the order List Sets show
function E.TeamSets(G, tid)
	local r = {}
	for _, s in ipairs(E.SetsInOrder(G, false)) do if s.team == tid then r[#r + 1] = s end end
	return r
end
-- Who's on a team, by name: { name = , class = , pid = or nil } for each, with the character they're on it with
function E.TeamList(G, tid)
	local r = {}
	local who, new = E.TeamPlayers(G, tid)
	for pid, key in pairs(who) do
		local c = G.players[pid].chars[key]
		r[#r + 1] = { name = c.name, class = c.class or G.teams[tid].who[key].class, pid = pid }
	end
	for _, m in ipairs(new) do r[#r + 1] = { name = m.name, class = m.class } end
	sort(r, function(a, b) return a.name < b.name end)
	return r
end
-- Those of a team, or of a list like E.TeamList's, with no spot on a List Set
function E.NotOnSet(G, sid, list)
	local set, r = G.listSets[sid], {}
	for _, m in ipairs(set and list or {}) do
		local pid = m.pid or G.charIndex[E.Key(m.name) or ""]
		if not (pid and set.members[pid]) then r[#r + 1] = m end
	end
	return r
end

-- ---------------------------------------------------------------- roll-in (decision 51)

-- A spot below the top N: the same for the same name, night and List
function E.RollSpot(seed, n, topN)
	topN = topN or 5
	if n <= topN then return n + 1 end
	return topN + 1 + (E.Hash(seed) % (n - topN + 1))
end

-- ---------------------------------------------------------------- actions (each records one entry)
-- ctx = { me = my full name, now = server time, rank = my guild rank number, anchor = a weekly reset }
-- Each returns the entry, or nil and a reason code the window puts in words.

local function needSet(G, sid)
	local set = G.listSets[sid]
	if not set then return nil, "no-set" end
	if set.deleted then return nil, "set-deleted" end
	return set
end

local function nameTaken(G, name, except)
	local sid, s = E.SetByName(G, name, true)
	if sid and sid ~= except then return s.deleted and "name-deleted" or "name-taken" end
	return nil
end

-- A name no List Set has, deleted ones included, from a raid's name (decision 155): the raid's name, else that name
-- with 2, 3 and so on after it
function E.FreeSetName(G, base)
	base = E.CleanName(base)
	if not base then return nil end
	if not nameTaken(G, base) then return base end
	local n = 2
	while nameTaken(G, base .. " " .. n) do n = n + 1 end
	return base .. " " .. n
end

-- A Player's record as an entry carries it (main name and class, alts, Guest and imported marks)
local function record(G, pid)
	local pl = G.players[pid]
	local alts
	for _, c in ipairs(E.Alts(G, pid)) do
		alts = alts or {}
		alts[#alts + 1] = { name = c.name, class = c.class }
	end
	return { id = pid, name = E.PlayerName(G, pid), class = E.PlayerClass(G, pid), alts = alts,
		guest = pl and pl.guest or nil, imported = pl and pl.imported or nil }
end

-- names: { { name = "First Last", class = "WARRIOR" } ... } top first; how: "paste" (Weapon keeps the order),
-- "shuffle" or "guild" (Weapon shuffled). Either way Armor is Weapon reversed and Tier is shuffled on its own (decision 107)
function E.CreateSet(G, ctx, name, inst, listNames, names, how, imported)
	name = E.CleanName(name)
	if not name then return nil, "no-name" end
	local taken = nameTaken(G, name)
	if taken then return nil, taken end
	local lnames = {}
	for i, ln in ipairs(listNames or { "Weapon", "Armor", "Tier" }) do lnames[i] = cleanName(ln) end
	listNames = lnames
	local sid = E.NewId("s", ctx, 0)
	-- players: the new Players it makes; known: the records of Players it reuses (self-audit A3)
	local players, known, order, seen, made = {}, {}, {}, {}, {}
	for i, n in ipairs(names or {}) do
		local key = E.Key(n.name)
		if key then
			local pid = G.charIndex[key] or made[key]
			if not pid then
				pid = E.NewId("p", ctx, i)
				made[key] = pid
				players[#players + 1] = { id = pid, name = E.Display(n.name), class = n.class, imported = imported or nil }
			elseif not made[key] and not seen[pid] then
				known[#known + 1] = record(G, pid)
			end
			if not seen[pid] then seen[pid] = true; order[#order + 1] = pid end
		end
	end
	local ls = {}
	for i, ln in ipairs(listNames) do
		local o
		if i == 1 and how == "paste" then o = copy(order)
		elseif i == 2 then o = {}; local first = ls[1].order; for j = #first, 1, -1 do o[#o + 1] = first[j] end
		else o = E.Shuffled(order, name .. "|" .. ln .. "|" .. (how == "guild" and "guild" or ctx.now)) end
		ls[#ls + 1] = { id = E.NewId("l", ctx, i), name = ln, order = o }
	end
	return E.Record(G, ctx, "create-set", { set = { id = sid, name = name, inst = inst }, lists = ls, players = players, known = known })
end

-- The instance a new List Set is for: the one picked, none when "Not listed" was picked (false), else the copied one's
local function instFor(picked, src)
	if picked == false then return nil end
	if type(picked) == "table" and picked.id ~= nil then return { id = picked.id, name = picked.name, test = picked.test == true or nil } end
	-- a raid CrownFall knows only by name (decision 136)
	if type(picked) == "table" and type(picked.name) == "string" and picked.name ~= "" then return { name = picked.name } end
	return src
end

function E.CopySet(G, ctx, fromSid, name, inst)
	local src = G.listSets[fromSid]
	if not src then return nil, "no-set" end
	name = E.CleanName(name)
	if not name then return nil, "no-name" end
	local taken = nameTaken(G, name)
	if taken then return nil, taken end
	-- the copy carries its Players and each List's order as they are now (self-audit A3)
	local members, players = {}, {}
	for pid in pairs(src.members) do if G.players[pid] then members[#members + 1] = pid end end
	sort(members)
	for i, pid in ipairs(members) do players[i] = record(G, pid) end
	local ls = {}
	for i, lid in ipairs(src.lists) do
		local l = G.lists[lid]
		if l and not l.deleted then
			local was
			for n in pairs(l.was or {}) do was = was or {}; was[#was + 1] = n end
			if was then sort(was) end
			ls[#ls + 1] = { id = E.NewId("l", ctx, i), name = cleanName(l.name), from = lid, order = copy(l.order), was = was }
		end
	end
	return E.Record(G, ctx, "copy-set", { from = fromSid, set = { id = E.NewId("s", ctx, 0), name = name, inst = instFor(inst, src.inst) },
		lists = ls, members = members, players = players })
end

function E.CreateList(G, ctx, sid, name, reverseOf)
	local set, why = needSet(G, sid)
	if not set then return nil, why end
	name = E.CleanName(name)
	if not name then return nil, "no-name" end
	if E.ListByName(G, sid, name) then return nil, "name-taken" end
	local order
	if reverseOf and G.lists[reverseOf] then
		order = {}
		local src = G.lists[reverseOf].order
		for j = #src, 1, -1 do order[#order + 1] = src[j] end
	else
		local members = {}
		for pid in pairs(set.members) do members[#members + 1] = pid end
		sort(members)
		order = E.Shuffled(members, name .. "|" .. ctx.now)
	end
	return E.Record(G, ctx, "create-list", { set = sid, list = { id = E.NewId("l", ctx, 0), name = name, order = order } })
end

function E.RenameSet(G, ctx, sid, name)
	local set = G.listSets[sid]
	if not set then return nil, "no-set" end
	name = E.CleanName(name)
	if not name then return nil, "no-name" end
	local taken = nameTaken(G, name, sid)
	if taken then return nil, taken end
	for _, r in ipairs(E.Running(G, ctx.now)) do if r.set == sid then return nil, "set-in-use" end end
	return E.Record(G, ctx, "rename", { set = sid, name = name, was = set.name })
end

-- Another raid for a List Set, all raids, or one known only by name (decision 213). Not a dungeon: one officer can
-- delete a List Set for testing, so a guild's own never turns into one.
function E.ChangeRaid(G, ctx, sid, inst)
	local set, why = needSet(G, sid)
	if not set then return nil, why end
	inst = instFor(inst)
	if not inst or inst.test or type(inst.name) ~= "string" then return nil, "no-instance" end
	if type(set.inst) == "table" and not set.inst.test then
		if set.inst.id == inst.id and (inst.id ~= nil or E.SameRaid(set.inst.name, inst.name)) then return nil, "no-change" end
	end
	for _, r in ipairs(E.Running(G, ctx.now)) do if r.set == sid then return nil, "set-in-use" end end
	return E.Record(G, ctx, "change-raid", { set = sid, name = set.name, inst = { id = inst.id, name = inst.name },
		was = type(set.inst) == "table" and set.inst.name or nil })
end

-- A List to rename, delete or restore (decision 217): not while a Raid runs on its List Set
local function listFree(G, ctx, lid)
	local l = G.lists[lid]
	if not l then return nil, "no-list" end
	local set, why = needSet(G, l.set)
	if not set then return nil, why end
	for _, r in ipairs(E.Running(G, ctx.now)) do if r.set == l.set then return nil, "set-in-use" end end
	return l
end

function E.RenameList(G, ctx, lid, name)
	local l, why = listFree(G, ctx, lid)
	if not l or l.deleted then return nil, why or "no-list" end
	name = E.CleanName(name)
	if not name then return nil, "no-name" end
	if name == l.name then return nil, "no-change" end
	local taken = E.ListByName(G, l.set, name)
	if taken and taken ~= lid then return nil, "name-taken" end
	return E.Record(G, ctx, "rename", { list = lid, name = name, was = l.name })
end

function E.DeleteList(G, ctx, lid)
	local l, why = listFree(G, ctx, lid)
	if not l or l.deleted then return nil, why or "no-list" end
	if #E.SetLists(G, l.set) <= 1 then return nil, "last-list" end
	return E.Record(G, ctx, "delete-list", { list = lid, was = l.name })
end

-- Back under its own name, or with 2, 3 and so on after it when another List has that name now
function E.RestoreList(G, ctx, lid)
	local l, why = listFree(G, ctx, lid)
	if not l or not l.deleted then return nil, why or "no-list" end
	local name, n = l.name, 2
	while E.ListByName(G, l.set, name) do name = l.name .. " " .. n; n = n + 1 end
	return E.Record(G, ctx, "restore-list", { list = lid, was = l.name, name = name ~= l.name and name or nil })
end

function E.DeleteSet(G, ctx, sid)
	local set = G.listSets[sid]
	if not set or set.deleted then return nil, "no-set" end
	for _, r in ipairs(E.Running(G, ctx.now)) do if r.set == sid then return nil, "set-in-use" end end
	return E.Record(G, ctx, "delete-set", { set = sid, name = set.name })
end

function E.RestoreSet(G, ctx, sid)
	local set = G.listSets[sid]
	if not set or not set.deleted or set.gone then return nil, "no-set" end
	return E.Record(G, ctx, "restore-set", { set = sid, name = set.name })
end

-- ---------------------------------------------------------------- sign-offs (decisions 114 and 118)

-- Deleting an archived List Set for good, Starting over, importing a string, resetting the guild's settings and taking
-- a Player off a List Set take this many officers' sign-offs, the one who asks among them, each a different person.
-- An ask stays open a week.
E.SIGNOFFS = 3
E.ASK_DAYS = 7
local ASK_TIME = E.ASK_DAYS * 86400

-- How many sign-offs, 1 to 3: the guild master's setting (decision 119). An ask keeps the number in force when it was
-- asked, as each copy applies it in the Log's order; a Start over's, from the guild master's own ask.
local function clampNeed(n)
	n = tonumber(n)
	if not n or n ~= n then return E.SIGNOFFS end
	return math.max(1, math.min(3, floor(n)))
end
function E.Need(G) return clampNeed(G and G.settings and G.settings.signoffs) end
function E.AskNeed(a) return clampNeed(a and a.need) end

-- Two names are one person: the same character, or two characters of one Player
local function samePerson(G, a, b)
	local ka, kb = E.Key(a), E.Key(b)
	if not ka or not kb then return false end
	if ka == kb then return true end
	local pa = G.charIndex[ka]
	return pa ~= nil and pa == G.charIndex[kb]
end
E.SamePerson = samePerson

function E.AskOpen(a, now)
	return a ~= nil and not a.closed and not a.done and not (now and now - a.t > ASK_TIME)
end
-- The open ask for a thing, if there is one: what, and which (the List Set to delete, the import's fingerprint)
local function askWhich(a)
	if a.what == "delete-set" then return a.set end
	if a.what == "import" then return a.hash end
	if a.what == "remove-player" then return tostring(a.set) .. "|" .. tostring(a.pid) end
	return nil
end
E.AskWhich = askWhich
-- An open ask to start over or make a fresh start, either one
function E.OpenStart(G, now)
	return E.OpenAsk(G, "start-over", nil, now) or E.OpenAsk(G, "fresh-start", nil, now)
end
function E.OpenAsk(G, what, which, now)
	for _, a in pairs(G.asks or {}) do
		if a.what == what and askWhich(a) == which and E.AskOpen(a, now) then return a end
	end
	return nil
end
-- Every open ask, oldest first
function E.OpenAsks(G, now)
	local r = {}
	for _, a in pairs(G.asks or {}) do if E.AskOpen(a, now) then r[#r + 1] = a end end
	sort(r, function(x, y) if x.t ~= y.t then return x.t < y.t end return x.id < y.id end)
	return r
end
function E.HasSigned(G, a, name)
	for _, s in ipairs(a.signs) do if samePerson(G, s.rec, name) then return true end end
	return false
end

-- A List Set for testing (decision 127): made for a dungeon picked to test in, which its instance says from the entry
-- that made it (a List Set that learns a dungeon from its first Raid is no test). One officer deletes it for good,
-- archived or not.
local function isTestSet(set) return type(set) == "table" and type(set.inst) == "table" and set.inst.test == true end
E.IsTestSet = isTestSet
-- How many sign-offs deleting it for good takes now
function E.DeleteNeed(G, sid) return isTestSet(G.listSets[sid]) and 1 or E.Need(G) end

-- Why an ask or a sign-off can't count, as each copy works it out in the Log's order
local function deleteMoot(G, sid)
	local set = G.listSets[sid]
	return not (set and not set.gone and (set.deleted or isTestSet(set)))
end
-- a Player to take off a List Set is on it still (decision 118)
local function removeMoot(G, sid, pid)
	local set = type(sid) == "string" and G.listSets[sid]
	return not (set and not set.gone and type(pid) == "string" and set.members[pid])
end
local function signWhy(G, a, e)
	if not a then return "no-ask" end
	if a.closed then return "closed" end
	if a.done then return "done" end
	if e.t - a.t > ASK_TIME then return "expired" end
	if E.HasSigned(G, a, e.rec) then return "signed" end
	if a.what == "delete-set" and deleteMoot(G, a.set) then return "moot" end
	if a.what == "remove-player" and removeMoot(G, a.set, a.pid) then return "moot" end
	-- an import's sign-off says its officer pasted the very same string (decision 114)
	if a.what == "import" and e.hash ~= a.hash then return "different" end
	return nil
end

-- The asks that end in a Start over entry, the guild master's alone to make: Start over (decision 114) and the fresh
-- start that keeps the Lists (decision 122)
local STARTS = { ["start-over"] = true, ["fresh-start"] = true }
E.STARTS = STARTS

local complete
K["ask"] = function(G, e)
	local why
	if e.what == "delete-set" then
		if type(e.set) ~= "string" or deleteMoot(G, e.set) then why = "moot" end
	elseif STARTS[e.what] then
		if e.rank ~= 0 then why = "gm-ask" end
	elseif e.what == "import" then
		if not word(e.hash, 80) or type(e.fps) ~= "table" then why = "moot" end
	elseif e.what == "reset-settings" then
		if type(e.vals) ~= "table" then why = "moot" end
	elseif e.what == "remove-player" then
		if removeMoot(G, e.set, e.pid) then why = "moot" end
	else return end
	-- one way of starting again open at a time
	local open = not why and (E.OpenAsk(G, e.what, askWhich(e), e.t) or STARTS[e.what] and E.OpenStart(G, e.t))
	if open then why = "asked" end
	if why then G.notApplied[e.id] = { why = why, by = open and open.id or nil }; return end
	local a = { id = e.id, what = e.what, set = e.set, name = e.name, rec = e.rec, t = e.t, hash = e.hash,
		n = tonumber(e.n), fps = e.fps, from = e.from, pid = e.pid, sname = e.sname, note = e.note, vals = e.vals, was = e.was,
		need = STARTS[e.what] and clampNeed(e.need) or e.what == "delete-set" and E.DeleteNeed(G, e.set) or E.Need(G),
		test = e.what == "delete-set" and isTestSet(G.listSets[e.set]) or nil,
		signs = { { rec = e.rec, t = e.t, id = e.id } } }
	G.asks[e.id] = a
	-- with one sign-off needed, the ask is all it takes (a Start over still comes as its own entry)
	if not STARTS[e.what] and #a.signs >= a.need then complete(G, a, e) end
end
K["sign"] = function(G, e)
	local a = G.asks[e.ask]
	local why = signWhy(G, a, e)
	if why then G.notApplied[e.id] = { why = why, by = a and a.id or nil }; return end
	a.signs[#a.signs + 1] = { rec = e.rec, t = e.t, id = e.id }
	if not STARTS[a.what] and #a.signs >= E.AskNeed(a) then complete(G, a, e) end
end
-- What the last sign-off needed does; e: that sign-off (or the ask itself, when one is all it takes)
complete = function(G, a, e)
	if a.what == "delete-set" then
		local set = G.listSets[a.set]
		set.gone = { t = e.t, id = e.id }
		-- a List Set for testing can go without being archived first: it leaves every list as an archived one does
		set.deleted = set.deleted or { rec = e.rec, t = e.t }
	elseif a.what == "import" then
		-- signed off: the copies that hold the string add its entries (ns.FlushImports), and they spread as usual
	elseif a.what == "reset-settings" then
		-- every setting but the officer ranks and the sign-offs goes back to the defaults the ask named; a locked one
		-- waits for the Raid running then to end, as any setting does (decision 118)
		applySetting(G, { id = e.id, rec = e.rec, t = e.t, reset = true, vals = a.vals }, false)
	elseif a.what == "remove-player" then
		-- off every List of the set, from wherever they stand when the last sign-off applies (decision 118)
		local ch = takeOffChange(G, G.listSets[a.set], a.pid)
		takeOff(G, { set = a.set, pid = a.pid, ch = ch })
		a.off = ch
	end
	a.done = e.id
end
K["ask-close"] = function(G, e)
	local a = G.asks[e.ask]
	if not E.AskOpen(a) then G.notApplied[e.id] = { why = "closed", by = a and a.id or nil }; return end
	if not samePerson(G, a.rec, e.rec) then G.notApplied[e.id] = { why = "not-asker", by = a.id }; return end
	a.closed = { how = e.how or "withdraw", rec = e.rec, t = e.t }
end

-- A Start over carries its ask and the sign-offs before it, as the Log before it is dropped on every copy: it counts
-- when the guild master asked, it has as many different officers as the ask carries (decision 119), the last its own
-- recorder, within a week
function E.ValidStartOver(e)
	if type(e) ~= "table" or e.k ~= "start-over" or type(e.asks) ~= "table" or not finite(e.t) then return false end
	local a = e.asks[1]
	-- the ask says which kind, and the entry carries the same (decision 122)
	local what = e.mode == "keep" and "fresh-start" or "start-over"
	if e.mode ~= nil and e.mode ~= "keep" then return false end
	if type(a) ~= "table" or a.k ~= "ask" or a.what ~= what or a.rank ~= 0 or not finite(a.t) or not word(a.id) then return false end
	if a.t > e.t or e.t - a.t > ASK_TIME then return false end
	local who, n = {}, 0
	local function add(rec)
		local k = E.Key(rec)
		if k and not who[k] then who[k] = true; n = n + 1 end
	end
	add(a.rec)
	for i = 2, #e.asks do
		local x = e.asks[i]
		if type(x) == "table" and x.k == "sign" and x.ask == a.id and finite(x.t) and x.t >= a.t and x.t <= e.t then add(x.rec) end
	end
	add(e.rec)
	return n >= clampNeed(a.need)
end

local keepLists
-- What a Start over keeps: the guild's settings (the officer ranks, usual Lists and kinds of items too), the LC items
-- and the Loot exceptions (decision 114)
local function keepNow(G)
	return { settings = copy(G.settings), settingBy = copy(G.settingBy), lcItems = copy(G.lcItems), lootRules = copy(G.lootRules) }
end
-- What a fresh start keeps as well (decision 122): every List Set not deleted for good, with its Lists, Positions and
-- members (and when each joined); every Player with their alts, note and Guest mark; and, as who came to each, the
-- Raids of the last E.KEEP_WEEKS weeks and each List Set's last Raid, so missed weeks, away Guests, Shuffle and the
-- tidying tasks read as before. Loot, calls and the rest of the Log are in the backup string.
E.KEEP_WEEKS = 52
keepLists = function(G, now)
	local k = keepNow(G)
	local sets, lists, players, raids, lastOf = {}, {}, {}, {}, {}
	for sid, s in pairs(G.listSets) do
		if not s.gone then
			sets[sid] = { name = s.name, inst = copy(s.inst), lists = copy(s.lists), members = copy(s.members), created = s.created, by = s.by, deleted = copy(s.deleted),
				team = s.team, from = copy(s.from) }
			for _, lid in ipairs(s.lists) do
				local l = G.lists[lid]
				if l then lists[lid] = { name = l.name, set = sid, order = copy(l.order), deleted = copy(l.deleted), was = copy(l.was) } end
			end
		end
	end
	for pid, pl in pairs(G.players) do
		-- (one who joined their main is only a name in the Log that goes, decision 219)
		if not pl.into then players[pid] = { main = pl.main, chars = copy(pl.chars), note = pl.note ~= "" and pl.note or nil, since = pl.since, guest = pl.guest, imported = pl.imported } end
	end
	for rid, r in pairs(G.raids) do
		if sets[r.set] and (not lastOf[r.set] or r.start > G.raids[lastOf[r.set]].start) then lastOf[r.set] = rid end
	end
	local from = (now or 0) - E.KEEP_WEEKS * WEEK
	for rid, r in pairs(G.raids) do
		if sets[r.set] and (r.start >= from or lastOf[r.set] == rid) then
			raids[rid] = { set = r.set, inst = copy(r.inst), lm = r.lm, start = r.start, week = r.week, ended = r.ended or r.last,
				how = r.how or "auto", ever = copy(r.ever), guests = next(r.guests or {}) and copy(r.guests) or nil }
		end
	end
	k.sets, k.lists, k.players, k.raids = sets, lists, players, raids
	k.teams = next(G.teams) and copy(G.teams) or nil
	return k
end
-- ... and puts it back, the same on every copy: in id order, each List holding only its List Set's members
local function restoreLists(G, e, keep)
	local function tbl(v) return type(v) == "table" and v or {} end
	local players = tbl(keep.players)
	for _, pid in ipairs(sortedKeys(players)) do
		local p = players[pid]
		if type(p) == "table" then
			local pl = { id = pid, main = type(p.main) == "string" and p.main or nil, chars = {}, note = type(p.note) == "string" and p.note or "",
				since = finite(p.since) and p.since or e.t, guest = p.guest == true or nil, imported = p.imported == true or nil }
			G.players[pid] = pl
			local chars = tbl(p.chars)
			for _, key in ipairs(sortedKeys(chars)) do
				local c = chars[key]
				if type(c) == "table" and word(c.name) then addChar(G, pl, c.name, type(c.class) == "string" and c.class or nil) end
			end
		end
	end
	local teams = tbl(keep.teams)
	for _, tid in ipairs(sortedKeys(teams)) do
		local t = teams[tid]
		if type(t) == "table" and word(t.name) then
			local team = { id = tid, name = cleanName(t.name), who = {}, t = finite(t.t) and t.t or e.t, by = type(t.by) == "string" and t.by or nil }
			for key, m in pairs(tbl(t.who)) do
				if type(m) == "table" and word(m.name) and E.Key(m.name) == key then
					team.who[key] = { name = m.name, class = type(m.class) == "string" and m.class or nil, at = finite(m.at) and m.at or e.t }
				end
			end
			G.teams[tid] = team
		end
	end
	local sets, lists = tbl(keep.sets), tbl(keep.lists)
	for _, sid in ipairs(sortedKeys(sets)) do
		local s = sets[sid]
		if type(s) == "table" and word(s.name) then
			local set = { id = sid, name = cleanName(s.name), inst = type(s.inst) == "table" and s.inst or nil, lists = {}, members = {},
				created = finite(s.created) and s.created or e.t, by = type(s.by) == "string" and s.by or nil,
				deleted = type(s.deleted) == "table" and s.deleted or nil }
			for pid, m in pairs(tbl(s.members)) do
				if G.players[pid] then set.members[pid] = { t = type(m) == "table" and finite(m.t) and m.t or e.t } end
			end
			if type(s.team) == "string" and G.teams[s.team] then set.team = s.team end
			for pid, t in pairs(tbl(s.from)) do
				if set.members[pid] and finite(t) then set.from = set.from or {}; set.from[pid] = t end
			end
			G.listSets[sid] = set
			for _, lid in ipairs(tbl(s.lists)) do
				local l = lists[lid]
				if type(lid) == "string" and type(l) == "table" and not G.lists[lid] then
					local order, seen = {}, {}
					for _, pid in ipairs(tbl(l.order)) do
						if set.members[pid] and not seen[pid] then seen[pid] = true; order[#order + 1] = pid end
					end
					local rest = {}
					for pid in pairs(set.members) do if not seen[pid] then rest[#rest + 1] = pid end end
					sort(rest)
					for _, pid in ipairs(rest) do order[#order + 1] = pid end
					local del = type(l.deleted) == "table" and finite(l.deleted.t) and { rec = word(l.deleted.rec) and l.deleted.rec or nil, t = l.deleted.t } or nil
					G.lists[lid] = { id = lid, name = cleanName(l.name), set = sid, order = order, deleted = del,
						was = type(l.was) == "table" and copy(l.was) or nil }
					insert(set.lists, lid)
					G.listSetOf[lid] = sid
					-- the entry after it on each List names it as the one before
					G.lastOn[lid] = e.id
				end
			end
		end
	end
	local raids = tbl(keep.raids)
	for _, rid in ipairs(sortedKeys(raids)) do
		local r = raids[rid]
		if type(r) == "table" and G.listSets[r.set] and finite(r.start) and finite(r.week) then
			local ended = finite(r.ended) and r.ended or r.start
			G.raids[rid] = { id = rid, set = r.set, inst = r.inst, lm = type(r.lm) == "string" and r.lm or nil, start = r.start, week = r.week,
				fixed = {}, status = {}, ever = copy(tbl(r.ever)), guests = copy(tbl(r.guests)), last = ended, queue = {}, takeovers = {},
				noLoot = {}, ended = ended, how = type(r.how) == "string" and r.how or "end", kept = true }
		end
	end
end
K["start-over"] = function(G, e)
	if not E.ValidStartOver(e) then G.notApplied[e.id] = { why = "start-over-bad" }; return end
	-- the Log before it is gone already (E.Rebuild); what it keeps comes back
	local keep = type(e.keep) == "table" and e.keep or {}
	if type(keep.settings) == "table" then
		for k, v in pairs(keep.settings) do G.settings[k] = copy(v) end
		G.settings.usual = type(G.settings.usual) == "table" and G.settings.usual or {}
		G.settings.kinds = type(G.settings.kinds) == "table" and G.settings.kinds or {}
	end
	if type(keep.settingBy) == "table" then G.settingBy = copy(keep.settingBy) end
	if type(keep.lcItems) == "table" then G.lcItems = copy(keep.lcItems) end
	if type(keep.lootRules) == "table" then G.lootRules = copy(keep.lootRules) end
	if e.mode == "keep" then restoreLists(G, e, keep) end
	G.era = { id = e.id, t = e.t, rec = e.rec, mode = e.mode }
end

-- Ask to delete an archived List Set for good; one for testing needn't be archived (decision 127)
function E.AskDelete(G, ctx, sid)
	local set = G.listSets[sid]
	if not set or set.gone then return nil, "no-set" end
	if not set.deleted and not isTestSet(set) then return nil, "not-archived" end
	for _, r in ipairs(E.Running(G, ctx.now)) do if r.set == sid then return nil, "set-in-use" end end
	if E.OpenAsk(G, "delete-set", sid, ctx.now) then return nil, "already-asked" end
	return E.Record(G, ctx, "ask", { what = "delete-set", set = sid, name = set.name })
end

-- The guild master asks to Start over: everything in CrownFall but what keepNow keeps goes, on every copy
function E.AskStartOver(G, ctx, guildName)
	if ctx.rank ~= 0 then return nil, "gm-only" end
	if #E.Running(G, ctx.now) > 0 then return nil, "locked" end
	if E.OpenStart(G, ctx.now) then return nil, "already-asked" end
	local ask, why = E.Record(G, ctx, "ask", { what = "start-over", name = guildName, rank = 0, need = E.Need(G) })
	-- with one sign-off needed, the guild master's ask is followed at once by the Start over itself
	if ask and E.AskNeed(G.asks[ask.id]) <= 1 then return E.SignAsk(G, ctx, ask.id) end
	return ask, why
end

-- The guild master asks for a fresh start that keeps the Lists (decision 122): the Log before it goes, on every copy
function E.AskFreshStart(G, ctx)
	if ctx.rank ~= 0 then return nil, "gm-only" end
	if #E.Running(G, ctx.now) > 0 then return nil, "locked" end
	if E.OpenStart(G, ctx.now) then return nil, "already-asked" end
	local ask, why = E.Record(G, ctx, "ask", { what = "fresh-start", rank = 0, n = #G.log, need = E.Need(G) })
	if ask and E.AskNeed(G.asks[ask.id]) <= 1 then return E.SignAsk(G, ctx, ask.id) end
	return ask, why
end
-- How big the Log is before a fresh start is offered in the tasks list
E.BIG_LOG = 20000

-- An import's fingerprint: each entry's fingerprint, sorted, then one fingerprint of them all (decision 114)
function E.ImportPrint(log)
	local fps = {}
	for _, e in ipairs(type(log) == "table" and log or {}) do
		local f = type(e) == "table" and ns.Codec and ns.Codec.Fingerprint(e)
		if f then fps[#fps + 1] = f:sub(1, 12) end
	end
	sort(fps)
	return fps, ns.Codec and ns.Codec.SHA256(concat(fps, ",")) or concat(fps, ",")
end

-- Ask to import a CrownFall string: nothing joins the Log until E.SIGNOFFS officers, each pasting the same string,
-- have signed off. from: whose string it says it is.
function E.AskImport(G, ctx, log, from)
	if type(log) ~= "table" or #log == 0 then return nil, "empty" end
	local fps, hash = E.ImportPrint(log)
	local open = E.OpenAsk(G, "import", hash, ctx.now)
	if open then return nil, "already-asked", open end
	local new = 0
	for _, e in ipairs(log) do if type(e) == "table" and not (G.byId and G.byId[e.id]) then new = new + 1 end end
	if new == 0 then return nil, "no-change" end
	return E.Record(G, ctx, "ask", { what = "import", hash = hash, fps = fps, n = new, from = type(from) == "string" and from or nil })
end

-- Sign off on an ask. The sign-off that makes a Start over's count is the Start over itself. hash: for an import,
-- the fingerprint of the string this officer pasted.
function E.SignAsk(G, ctx, id, hash)
	local a = G.asks[id]
	if not E.AskOpen(a, ctx.now) then return nil, "no-ask" end
	if a.what == "import" and hash ~= a.hash then return nil, "different" end
	local signed = E.HasSigned(G, a, ctx.me)
	if STARTS[a.what] then
		if #E.Running(G, ctx.now) > 0 then return nil, "locked" end
		if #a.signs + (signed and 0 or 1) >= E.AskNeed(a) then
			local asks = { copy(G.byId[a.id]) }
			for i = 2, #a.signs do asks[#asks + 1] = copy(G.byId[a.signs[i].id]) end
			local fresh = a.what == "fresh-start"
			return E.Record(G, ctx, "start-over", { ask = a.id, asks = asks, name = a.name, mode = fresh and "keep" or nil,
				keep = fresh and keepLists(G, ctx.now) or keepNow(G) })
		end
	end
	if signed then return nil, "signed" end
	if a.what == "delete-set" and deleteMoot(G, a.set) then return nil, "no-set" end
	if a.what == "remove-player" and removeMoot(G, a.set, a.pid) then return nil, "not-on" end
	if a.what == "reset-settings" and #a.signs + 1 >= E.AskNeed(a) and #E.Running(G, ctx.now) > 0 then return nil, "locked" end
	return E.Record(G, ctx, "sign", { ask = id, what = a.what, set = a.set, name = a.name, pid = a.pid,
		hash = a.what == "import" and hash or nil })
end

-- The officer who asked takes it back
function E.WithdrawAsk(G, ctx, id)
	local a = G.asks[id]
	if not E.AskOpen(a, ctx.now) then return nil, "no-ask" end
	if not samePerson(G, a.rec, ctx.me) then return nil, "not-asker" end
	return E.Record(G, ctx, "ask-close", { ask = id, how = "withdraw", what = a.what, set = a.set, name = a.name, pid = a.pid })
end

-- Ask to put every guild setting but who counts as an officer back to its default (decision 118). vals: the defaults
-- on this copy, so every copy puts back the same; was: those that differ here, for the Log line.
function E.AskResetSettings(G, ctx)
	if #E.Running(G, ctx.now) > 0 then return nil, "locked" end
	if E.OpenAsk(G, "reset-settings", nil, ctx.now) then return nil, "already-asked" end
	local vals, was, any = {}, {}, false
	for _, key in ipairs(E.SETTING_ORDER) do
		if not E.NOT_RESET[key] then
			local d, cur = E.DEFAULTS[key], G.settings[key]
			vals[key] = d
			if tostring(d) ~= tostring(cur) then was[key] = cur; any = true end
		end
	end
	if not any then return nil, "no-change" end
	return E.Record(G, ctx, "ask", { what = "reset-settings", vals = vals, was = was })
end

-- Ask to take a Player off every List of a List Set (decision 118). reason: the officer's words, for the Log.
function E.AskRemove(G, ctx, sid, pid, reason)
	local set = G.listSets[sid]
	if not set or set.gone or not set.members[pid] then return nil, "not-on" end
	if E.OpenAsk(G, "remove-player", tostring(sid) .. "|" .. tostring(pid), ctx.now) then return nil, "already-asked" end
	return E.Record(G, ctx, "ask", { what = "remove-player", set = sid, pid = pid, name = E.PlayerName(G, pid), sname = set.name,
		note = type(reason) == "string" and reason ~= "" and reason or nil })
end

-- The List a Shuffle of this one turns into its reverse: Weapon and Armor (a List Set's first two Lists) go as a pair;
-- any other List shuffles alone (decision 107)
function E.ShufflePartner(G, lid)
	local sid = setOfList(G, lid)
	local set = sid and G.listSets[sid]
	if not set or not set.lists then return nil end
	local a, b = set.lists[1], set.lists[2]
	local other = lid == a and b or lid == b and a or nil
	return other and G.lists[other] and not G.lists[other].deleted and other or nil
end

-- A Shuffle counts only until its List Set's first Raid (decision 107)
function E.CanShuffle(G, lid)
	if not G.lists[lid] or G.lists[lid].deleted then return false, "no-list" end
	if E.LastRaidOf(G, setOfList(G, lid)) then return false, "after-raid" end
	return true
end

-- src's order reversed, holding only own's Players; any of own's Players src doesn't hold stay below, as they were
local function reversedFor(src, own)
	local has, o, seen = {}, {}, {}
	for _, pid in ipairs(own) do has[pid] = true end
	for j = #src, 1, -1 do
		local pid = src[j]
		if has[pid] and not seen[pid] then seen[pid] = true; o[#o + 1] = pid end
	end
	for _, pid in ipairs(own) do if not seen[pid] then seen[pid] = true; o[#o + 1] = pid end end
	return o
end

-- Shuffle a List, with a reason for the Log; Weapon or Armor takes the other along as its reverse (decision 107)
function E.Shuffle(G, ctx, lid, reason)
	local ok, why = E.CanShuffle(G, lid)
	if not ok then return nil, why end
	reason = type(reason) == "string" and reason:match("^%s*(.-)%s*$") or ""
	if reason == "" then return nil, "no-reason" end
	local l = G.lists[lid]
	local new = E.Shuffled(l.order, l.id .. "|" .. ctx.now)
	local ch = { [lid] = { b = copy(l.order), a = new } }
	local pair = E.ShufflePartner(G, lid)
	if pair then ch[pair] = { b = copy(G.lists[pair].order), a = reversedFor(new, G.lists[pair].order) } end
	return E.Record(G, ctx, "shuffle", { list = lid, pair = pair, note = reason, ch = ch })
end

-- The Loot Master's Raid with no instance, now that their game is in one (decision 125)
function E.RaidInstance(G, ctx, rid, inst)
	local r = G.raids[rid]
	if not r or r.ended then return nil, "no-raid" end
	if E.Key(r.lm) ~= E.Key(ctx.me) then return nil, "not-lm" end
	if r.inst ~= nil then return nil, "has-instance" end
	if type(inst) ~= "table" or type(inst.id) ~= "number" then return nil, "no-instance" end
	return E.Record(G, ctx, "raid-inst", { raid = rid, inst = { id = inst.id, name = inst.name, gf = type(inst.gf) == "string" and inst.gf or nil } })
end

function E.StartRaid(G, ctx, sid, inst)
	local set, why = needSet(G, sid)
	if not set then return nil, why end
	if E.RaidOfLM(G, ctx.me, ctx.now) then return nil, "already-running" end
	local fixed = {}
	for key in pairs(E.LOCKED) do fixed[key] = copy(G.settings[key]) end
	local rid = E.NewId("r", ctx, 0)
	-- a Raid is in an instance by its number, or in none yet (a raid known only by name isn't one: decision 136)
	if type(inst) ~= "table" or inst.id == nil then inst = nil end
	return E.Record(G, ctx, "raid-start", { raid = rid, set = sid, inst = inst, week = E.Week(ctx.now, ctx.anchor or G.anchor), fixed = fixed })
end

function E.EndRaid(G, ctx, rid, how)
	local r = G.raids[rid]
	if not r or r.ended then return nil, "not-running" end
	return E.Record(G, ctx, "raid-end", { raid = rid, how = how or "end" })
end

function E.TakeOver(G, ctx, rid)
	local r = G.raids[rid]
	if not r or not E.IsRunning(G, rid, ctx.now) then return nil, "not-running" end
	if r.lm == ctx.me then return nil, "already-lm" end
	return E.Record(G, ctx, "raid-take-over", { raid = rid, from = r.lm })
end

-- st: { [pid] = "P" | "W" | "A" }
function E.SetStatus(G, ctx, rid, st)
	local r = G.raids[rid]
	if not r or not E.IsRunning(G, rid, ctx.now) then return nil, "not-running" end
	local changes, any = {}, false
	for pid, s in pairs(st) do
		if r.status[pid] ~= s and not (s == "A" and not r.status[pid]) then changes[pid] = s; any = true end
	end
	if not any then return nil, "no-change" end
	return E.Record(G, ctx, "attendance", { raid = rid, st = changes })
end

-- items: { { id = itemID, link = link, q = quality, name = name, class = , sub = , loc = , classes = } }
function E.AddLoot(G, ctx, rid, boss, items)
	local r = G.raids[rid]
	if not r or not E.IsRunning(G, rid, ctx.now) then return nil, "not-running" end
	if #items == 0 then return nil, "no-items" end
	return E.Record(G, ctx, "loot", { raid = rid, boss = boss, items = items })
end

function E.NothingToBid(G, ctx, rid, boss)
	local r = G.raids[rid]
	if not r or not E.IsRunning(G, rid, ctx.now) then return nil, "not-running" end
	return E.Record(G, ctx, "nothing-to-bid", { raid = rid, boss = boss })
end

local function queueItem(G, rid, key)
	for _, q in ipairs(E.Queue(G, rid)) do if q.key == key then return q end end
	return nil
end

-- Award: the winner drops to the bottom among the Raid's Present and Waitlist Players on that List.
-- bidders: pids in Position order; answers: the call's answers (kept with the entry)
-- why: the reason, when the Award passes over the top bidder (decision 187; Shweep, 9 Dec: "when a situation happens
-- where Loot Master is awarding someone other than who was highest and is supposed to, ask here for a reason to be
-- written for the override - it is required to be entered"). The top bidder is the first in bidders (Position order)
-- who can win; an LC item is the loot council's pick, so it needs none. Kept as the entry's note, a field every copy
-- already takes, so older copies keep it as it came.
function E.Award(G, ctx, rid, key, lid, winner, bidders, answers, why)
	local r = G.raids[rid]
	if not r or not E.IsRunning(G, rid, ctx.now) then return nil, "not-running" end
	local up = E.UpNow(G, rid)
	if not up then return nil, "no-item" end
	if up.key ~= key then return nil, "not-up" end
	local l = G.lists[lid]
	if not l or l.deleted or l.set ~= r.set then return nil, "no-list" end
	local st = r.status[winner]
	if st ~= "P" and st ~= "W" then return nil, "absent" end
	why = type(why) == "string" and why:match("^%s*(.-)%s*$") or ""
	if why == "" then why = nil end
	if not E.IsLC(G, up.item) and not why then
		for _, pid in ipairs(type(bidders) == "table" and bidders or {}) do
			if r.status[pid] == "P" or r.status[pid] == "W" then
				if pid ~= winner then return nil, "needs-why" end
				break
			end
		end
	end
	local b, a = E.Suicide(l.order, E.PresentSet(r), winner)
	if not b then return nil, "not-on-list" end
	local from = indexOf(l.order, winner)
	return E.Record(G, ctx, "award", {
		raid = rid, key = key, item = up.item, list = lid, to = winner, from = from, note = why,
		bidders = bidders, answers = answers, ch = { [lid] = { b = b, a = a } },
	})
end

function E.AwardNoSuicide(G, ctx, rid, key, note, to, answers)
	local r = G.raids[rid]
	if not r or not E.IsRunning(G, rid, ctx.now) then return nil, "not-running" end
	local up = E.UpNow(G, rid)
	if not up then return nil, "no-item" end
	if up.key ~= key then return nil, "not-up" end
	note = note and note:match("^%s*(.-)%s*$") or ""
	if note == "" then return nil, "no-note" end
	if note:lower():match("^other:%s*$") then return nil, "other-empty" end
	-- decision 186 (Shweep, 9 Dec: "notes for time when no suicied need to be required to be filled"): a pick alone
	-- isn't a note; checked here only, never on an entry that comes in, so older copies' notes still apply
	local bare = note:lower():gsub("[:%.%s]*$", "")
	if bare == "passed" or bare == "sharded" then return nil, "note-words" end
	return E.Record(G, ctx, "award-no-suicide", { raid = rid, key = key, item = up.item, note = note, to = to, answers = answers })
end

-- on, was: called again on another List, with nobody's Need (decision 215): that List, and the name of the one before
function E.ResetBids(G, ctx, rid, key, answers, on, was)
	local r = G.raids[rid]
	if not r or not E.IsRunning(G, rid, ctx.now) then return nil, "not-running" end
	local q = queueItem(G, rid, key)
	return E.Record(G, ctx, "bids-reset", { raid = rid, key = key, item = q and q.item, cleared = answers,
		list = on, was = on and was or nil })
end

-- Has this Raid's item been called, awarded or reset before (decision 215)? Then a List picked for it is for this once.
function E.WasCalled(G, rid, key)
	local r = G.raids[rid]
	local from = r and r.start and (r.start - 3600) or 0
	for i = #G.log, 1, -1 do
		local x = G.log[i]
		if (x.t or 0) < from then break end
		if x.raid == rid and x.key == key and (x.k == "award" or x.k == "award-no-suicide" or x.k == "bids-reset") then return true end
	end
	return false
end

-- Can this entry be undone? Returns true, or false and a reason (and the entry to undo first)
function E.CanUndo(G, id, ctx)
	local e = G.byId[id]
	if not e then return false, "unknown" end
	if G.undone[id] then return false, "undone" end
	if not E.CanBeUndone(e) then return false, "kind" end
	if ctx and e.raid then
		local r = G.raids[e.raid]
		if r and E.IsRunning(G, e.raid, ctx.now) and r.lm ~= ctx.me then return false, "other-group" end
	end
	local why, by = undoBlock(G, e, G.index[id], #G.log + 1, true)
	if why then return false, why, by end
	return true
end

-- deps: this Undo is judged, on every copy, with the rules for what was made from the entry (see undoBlock); Undo
-- entries from before beta4 don't say so and replay as they always did
function E.Undo(G, ctx, id)
	local ok, why, blocker = E.CanUndo(G, id, ctx)
	if not ok then return nil, why, blocker end
	local e = G.byId[id]
	return E.Record(G, ctx, "undo", { undoes = id, raid = e.raid, of = e.k, deps = true })
end

-- Why a raid team can't have this name (tid nil for a new one), or nil when it can
function E.TeamNameNo(G, tid, name)
	if tid and not G.teams[tid] then return "team-deleted" end
	name = E.CleanName(name)
	if not name then return "no-name" end
	for id, t in pairs(G.teams) do if id ~= tid and t.name:lower() == name:lower() then return "name-taken" end end
	return nil
end

-- Make a raid team (tid nil) or change one (decision 220). add: { { name = , class = } }, del: { name }; the entry
-- keeps only what changes.
function E.SaveTeam(G, ctx, tid, name, add, del)
	local team = tid and G.teams[tid]
	local no = E.TeamNameNo(G, tid, name)
	if no then return nil, no end
	name = E.CleanName(name)
	local a, d, seen = {}, {}, {}
	for _, m in ipairs(add or {}) do
		local key = E.Key(m.name)
		if key and not seen[key] and not (team and team.who[key]) then
			seen[key] = true
			a[#a + 1] = { name = E.Display(m.name), class = m.class }
		end
	end
	for _, n in ipairs(del or {}) do
		local key = E.Key(n)
		if key and not seen[key] and team and team.who[key] then seen[key] = true; d[#d + 1] = team.who[key].name end
	end
	if team and #a == 0 and #d == 0 and name == team.name then return nil, "no-change" end
	return E.Record(G, ctx, "raid-team", { team = tid or E.NewId("t", ctx, 0), new = not tid or nil, name = name,
		was = team and team.name ~= name and team.name or nil, add = #a > 0 and a or nil, del = #d > 0 and d or nil })
end

function E.DeleteTeam(G, ctx, tid)
	local team = G.teams[tid]
	if not team then return nil, "team-deleted" end
	return E.Record(G, ctx, "raid-team-deleted", { team = tid, name = team.name })
end

-- The team a List Set shows; tid nil for everyone. Nobody's spot changes, so it can change during a Raid too.
function E.AssignTeam(G, ctx, sid, tid)
	local set, why = needSet(G, sid)
	if not set then return nil, why end
	local team = tid and G.teams[tid]
	if tid and not team then return nil, "team-deleted" end
	local was = E.TeamOf(G, sid)
	if (was and was.id) == tid then return nil, "no-change" end
	return E.Record(G, ctx, "raid-team-assigned", { set = sid, team = tid or nil, name = team and team.name or nil, was = was and was.name or nil })
end

-- Move a Player up (delta < 0) or down (delta > 0) by N places, with a reason
function E.Move(G, ctx, lid, pid, delta, reason)
	local l = G.lists[lid]
	if not l or l.deleted then return nil, "no-list" end
	reason = reason and reason:match("^%s*(.-)%s*$") or ""
	if reason == "" then return nil, "no-reason" end
	local i = indexOf(l.order, pid)
	if not i then return nil, "not-on-list" end
	local j = i + delta
	if j < 1 then j = 1 end
	if j > #l.order then j = #l.order end
	if j == i then return nil, "no-change" end
	local b, a = {}, {}
	if j < i then
		for x = j, i do b[#b + 1] = l.order[x] end
		a[1] = pid
		for x = j, i - 1 do a[#a + 1] = l.order[x] end
	else
		for x = i, j do b[#b + 1] = l.order[x] end
		for x = i + 1, j do a[#a + 1] = l.order[x] end
		a[#a + 1] = pid
	end
	return E.Record(G, ctx, "move", { list = lid, pid = pid, from = i, to = j, note = reason, ch = { [lid] = { b = b, a = a } } })
end

-- Roll a Player in below the top N on each List of the set (decision 51). p: { id = existing pid or nil, name, class,
-- guest }. night: the night's date, for the seed. rid and st: the Raid and their status, when one runs.
function E.RollIn(G, ctx, sid, p, night, rid, st)
	local set, why = needSet(G, sid)
	if not set then return nil, why end
	local pid = (p.id and G.players[p.id] and p.id) or G.charIndex[E.Key(p.name) or ""]
	if pid and set.members[pid] then return nil, "already-on" end
	local player
	if pid then
		-- a Player already known carries their record, to stand in if the entry that made it is undone (self-audit A3)
		player = record(G, pid)
		player.known = true
	else
		local name = E.Display(p.name)
		if not name then return nil, "no-name" end
		-- several people get their spots in one go when a raid team is saved, so never an id someone has
		local n = 1
		repeat pid = E.NewId("p", ctx, n); n = n + 1 until not G.players[pid]
		player = { id = pid, name = name, class = p.class, guest = p.guest or nil }
	end
	local r = rid and G.raids[rid]
	local topN = E.Fixed(G, r, "topN") or 5
	local ch = {}
	-- with a raid team on it, below the team's top N: the rest of the List doesn't count (decision 220)
	local who = set.team and G.teams[set.team] and teamWho(G, G.teams[set.team])
	for _, lid in ipairs(set.lists) do
		local order = G.lists[lid].order
		local seed = (E.Key(player.name) or pid) .. "|" .. tostring(night) .. "|" .. G.lists[lid].name
		local at
		if who then
			local spots = {}
			for i, id in ipairs(order) do if who[id] then spots[#spots + 1] = i end end
			at = spots[E.RollSpot(seed, #spots, topN)] or #order + 1
		else at = E.RollSpot(seed, #order, topN) end
		-- the spot number only: replay puts them there, counted from the top (decision 99)
		ch[lid] = { b = {}, a = { pid }, at = { [pid] = at } }
	end
	return E.Record(G, ctx, "roll-in", { set = sid, p = player, ch = ch, raid = rid, st = st })
end

function E.RemoveGuest(G, ctx, sid, pid)
	local set = G.listSets[sid]
	if not set or not set.members[pid] then return nil, "not-on" end
	return E.Record(G, ctx, "guest-removed", { set = sid, pid = pid, name = E.PlayerName(G, pid), ch = takeOffChange(G, set, pid) })
end

-- The Player a character is by itself, other than pid: one it's the main of. Also one still on the Lists whose character
-- was linked or unlinked on a copy that hadn't heard of them.
local function ownPlayer(G, pid, key)
	local o = G.charIndex[key]
	if o and o ~= pid then return G.players[o].main == key and G.players[o] or nil end
	if G.players[pid].main == key then return nil end
	for _, id in ipairs(sortedKeys(G.players)) do
		local p = G.players[id]
		if id ~= pid and p.main == key and not p.into then
			for _, set in pairs(G.listSets) do if set.members[id] and not set.gone then return p end end
		end
	end
	return nil
end

-- What linking a character to a Player takes with it when they're their own Player (decision 219), or nil: { id = , name = ,
-- alts = { name }, sets = { { id = , name = , archived = , takes = the main isn't on it, so they take the spots,
-- spots = { { list = , name = , at = } } } }, ch = the change to each List }
function E.LinkPlan(G, pid, name)
	local key = E.Key(name)
	if not key or not G.players[pid] then return nil end
	local own = ownPlayer(G, pid, key)
	if not own then return nil end
	local plan = { id = own.id, name = E.PlayerName(G, own.id), alts = {}, sets = {}, ch = {} }
	for _, c in ipairs(E.Alts(G, own.id)) do if E.PlayerOfChar(G, c.name) == own.id then plan.alts[#plan.alts + 1] = c.name end end
	for _, sid in ipairs(sortedKeys(G.listSets)) do
		local set = G.listSets[sid]
		if set.members[own.id] and not set.gone then
			local takes = not set.members[pid]
			local s = { id = sid, name = set.name, archived = set.deleted and true or nil, takes = takes or nil, spots = {} }
			for _, lid in ipairs(set.lists) do
				local l = G.lists[lid]
				local at = l and indexOf(l.order, own.id)
				if at then
					plan.ch[lid] = { b = { own.id }, a = takes and { pid } or {}, at = takes and { [pid] = at } or nil, from = { [own.id] = at } }
					if not l.deleted then s.spots[#s.spots + 1] = { list = lid, name = l.name, at = at } end
				end
			end
			plan.sets[#plan.sets + 1] = s
		end
	end
	sort(plan.sets, function(a, b) if a.name ~= b.name then return a.name < b.name end return a.id < b.id end)
	return plan
end

-- Link a character to a Player as their alt. One who's their own Player with spots on the Lists loses those (decision
-- 219), so that needs spots = true, once an officer has seen which: "own-spots" and E.LinkPlan's table until then. Not
-- while a Raid runs on one of those List Sets.
function E.Link(G, ctx, pid, name, class, spots)
	local pl = G.players[pid]
	if not pl then return nil, "no-player" end
	local key = E.Key(name)
	if not key then return nil, "no-name" end
	local other = G.charIndex[key]
	local plan = E.LinkPlan(G, pid, name)
	local f = { pid = pid, char = { name = E.Display(name), class = class }, main = E.PlayerName(G, pid) }
	if plan then
		for _, r in ipairs(E.Running(G, ctx.now)) do
			for _, s in ipairs(plan.sets) do if s.id == r.set then return nil, "spots-in-use" end end
		end
		if #plan.sets > 0 and not spots then return nil, "own-spots", plan end
		f.own = record(G, plan.id)
		-- spelled as they're known here, however an officer typed it
		f.char.name, f.char.class = plan.name, class or f.own.class
		if next(plan.ch) then f.ch = plan.ch end
	elseif other then
		return nil, other == pid and "already-linked" or "linked-elsewhere"
	end
	return E.Record(G, ctx, "link", f)
end

function E.Unlink(G, ctx, pid, name)
	local pl = G.players[pid]
	local key = E.Key(name)
	if not pl or not key or not pl.chars[key] then return nil, "no-char" end
	if pl.main == key then return nil, "is-main" end
	return E.Record(G, ctx, "unlink", { pid = pid, char = { name = pl.chars[key].name }, main = E.PlayerName(G, pid) })
end

function E.MakeMain(G, ctx, pid, name)
	local pl = G.players[pid]
	local key = E.Key(name)
	if not pl or not key or not pl.chars[key] then return nil, "no-char" end
	if pl.main == key then return nil, "is-main" end
	return E.Record(G, ctx, "main-swap", { pid = pid, main = pl.chars[key].name, was = E.PlayerName(G, pid) })
end

function E.SetNote(G, ctx, pid, note)
	local pl = G.players[pid]
	if not pl then return nil, "no-player" end
	note = note or ""
	if note == (pl.note or "") then return nil, "no-change" end
	return E.Record(G, ctx, "note", { pid = pid, note = note, was = pl.note })
end

function E.GuestJoined(G, ctx, pid)
	local pl = G.players[pid]
	if not pl or not pl.guest then return nil, "not-guest" end
	return E.Record(G, ctx, "guest-joined-guild", { pid = pid, name = E.PlayerName(G, pid) })
end

-- Were the bids on this Raid's item reset, with no Award or Award Without Suicide of it since? An undone Award still
-- ends the hold: the item is up again, but no call has opened since. The same rule as the window's (Frames/Main.lua,
-- M.ResetPending), looking back no further than an hour before the Raid started.
function E.ResetHeld(G, rid, key)
	local r = G.raids[rid]
	local from = r and r.start and (r.start - 3600) or 0
	for i = #G.log, 1, -1 do
		local x = G.log[i]
		if (x.t or 0) < from then break end
		if x.raid == rid and x.key == key then
			if x.k == "award" or x.k == "award-no-suicide" then return false end
			if x.k == "bids-reset" then return true end
		end
	end
	return false
end

-- Is this item's LC held as it is by its reset bids, in a running Raid (decision 77)? Every item of the queue not yet
-- settled counts, the one up now included: one an undone Award put behind another keeps its hold until its Award.
local function resetHolds(G, id, now)
	for _, r in ipairs(E.Running(G, now)) do
		for _, q in ipairs(r.queue) do
			if not G.settled[q.key] and type(q.item) == "table" and tostring(q.item.id) == id and E.ResetHeld(G, r.id, q.key) then
				return true
			end
		end
	end
	return false
end

-- item: { id, link, name }. callOpen: true when that item's call has opened and it isn't awarded yet (decision 57).
-- Its reset bids hold it as well, as the Log says (decision 77): "bids-reset".
function E.MarkLC(G, ctx, item, on, callOpen)
	if callOpen then return nil, "call-open" end
	local id = item and item.id and tostring(item.id)
	if not id then return nil, "no-item" end
	if resetHolds(G, id, ctx.now) then return nil, "bids-reset" end
	if (G.lcItems[id] ~= nil) == (on and true or false) then return nil, "no-change" end
	return E.Record(G, ctx, "lc-mark", { item = { id = item.id, link = item.link, name = item.name }, on = on and true or false })
end

-- Always or Never for an item (decision 103); mode nil or "off" takes its exception away
function E.SetLootRule(G, ctx, item, mode)
	if type(item) ~= "table" or not item.id then return nil, "no-item" end
	if mode ~= "always" and mode ~= "never" then mode = nil end
	local cur = G.lootRules[tostring(item.id)]
	if (cur and cur.mode) == mode then return nil, "no-change" end
	return E.Record(G, ctx, "loot-rule", { item = { id = item.id, link = item.link, name = item.name }, mode = mode or "off" })
end

-- An item's own List, by the List's name (decisions 34 and 210), whatever kind of item it is; list nil or "" takes it
-- away. It's a setting entry, as every copy has read since 0.1.0; one before 0.5.1 keeps "" and goes by the kind too.
function E.SetItemList(G, ctx, item, list)
	if type(item) ~= "table" or not item.id then return nil, "no-item" end
	list = E.CleanName(list)
	local cur = G.settings.usual[tostring(item.id)]
	if (cur ~= "" and cur or nil) == list then return nil, "no-change" end
	return E.Record(G, ctx, "setting", { key = "usual", val = { item = item.id, list = list or "", name = item.name } })
end

-- Does an item join the loot queue (decisions 102 to 104)? Its exception first, Always or Never; else its quality
-- against the guild's lowest quality, as the Raid started with it. q: its quality as the loot window or roll frame
-- gave it, else the item's own; an item whose quality can't be told joins, so nothing sought after is lost unseen.
function E.LootWanted(G, r, item, q)
	if type(item) ~= "table" or not item.id then return false end
	local rule = G.lootRules[tostring(item.id)]
	if rule then return rule.mode == "always", rule.mode end
	q = tonumber(q) or tonumber(item.q)
	if not q then return true, "unknown" end
	local min = tonumber(E.Fixed(G, r, "minQuality")) or E.DEFAULTS.minQuality
	return q >= min, "quality"
end

function E.IsLC(G, item)
	if type(item) ~= "table" then return false end
	if item.id and G.lcItems[tostring(item.id)] then return true, "list" end
	if item.q == 5 and G.settings.legendaryLC then return true, "legendary" end
	return false
end

-- Allowed values (decision 52: time to answer from 15 to 180 in steps of 15)
E.SETTING_RANGE = { answerTime = { 15, 180, 15 }, topN = { 0, 40, 1 }, flagAt = { 1, 52, 1 }, guestWeeks = { 1, 52, 1 },
	minQuality = { 2, 4, 1 }, signoffs = { 1, 3, 1 } }
-- Settings a Reset never touches: who counts as an officer (decision 79) and how many sign-offs (decision 119)
E.NOT_RESET = { officerRanks = true, signoffs = true }

-- Send kinds of items to a List, by its name, or back to their own List with list nil or "" (decision 108); from: the
-- List each went to before, as the officer saw it, for the Log
function E.SetKinds(G, ctx, list, kinds, from)
	list = list and E.CleanName(list) or nil
	if type(kinds) ~= "table" then return nil, "no-change" end
	local ks, was = {}, {}
	for _, kind in ipairs(kinds) do
		if E.KIND_DEFAULT[kind] then
			local cur = G.settings.kinds[kind]
			if (cur and cur.list or nil) ~= list then
				ks[#ks + 1] = kind
				was[kind] = type(from) == "table" and type(from[kind]) == "string" and from[kind] or (cur and cur.list) or E.KIND_DEFAULT[kind]
			end
		end
	end
	if #ks == 0 then return nil, "no-change" end
	return E.Record(G, ctx, "setting", { key = "kind", val = { list = list or "", kinds = ks, from = was } })
end

-- the same value, tables by what they hold
local function sameValue(a, b)
	if type(a) ~= "table" or type(b) ~= "table" then return a == b end
	for k, v in pairs(a) do if not sameValue(v, b[k]) then return false end end
	for k in pairs(b) do if a[k] == nil then return false end end
	return true
end
E.SameValue = sameValue

function E.ChangeSetting(G, ctx, key, val)
	if key ~= "usual" and E.DEFAULTS[key] == nil then return nil, "unknown" end
	-- decision 134: a change to the value it already has isn't a change, and nothing goes in the Log. The first pick of
	-- who counts as an officer is the one exception: it settles them even when it keeps the default (decision 79)
	local firstPick = key == "officerRanks" and not G.settingBy.officerRanks
	if key ~= "usual" and not firstPick and sameValue(val, G.settings[key]) then return nil, "no-change" end
	if E.LOCKED[key] and #E.Running(G, ctx.now) > 0 then return nil, "locked" end
	-- decision 79: only the guild master changes who counts as an officer, once the first officer has picked them
	if key == "officerRanks" and ctx.rank ~= 0 and G.settingBy.officerRanks then return nil, "gm-only" end
	if key == "signoffs" and ctx.rank ~= 0 then return nil, "gm-only" end
	local range = E.SETTING_RANGE[key]
	if range then
		if type(val) ~= "number" or val < range[1] or val > range[2] or (val - range[1]) % range[3] ~= 0 then return nil, "range" end
	end
	local was = key == "usual" and nil or copy(G.settings[key])
	-- the officer ranks entry says the rank of who changed them, so every copy can check it as it applies (self-audit A7)
	local rank = (key == "officerRanks" or key == "signoffs") and (tonumber(ctx.rank) or -1) or nil
	return E.Record(G, ctx, "setting", { key = key, val = copy(val), was = was, rank = rank })
end

-- ---------------------------------------------------------------- calls for bids (decision 52)
-- A call lives only while it runs; its answers go into the Award entry.

function E.NewCall(cid, rid, key, lid, item, secs)
	return { id = cid, raid = rid, key = key, list = lid, item = item, secs = secs or 60, open = true,
		answers = {}, pressed = {}, unknown = {}, changed = {} }
end

-- An answer counts only for the character that sent it (an alt maps to its Player), only while the call is open, and
-- only from a Present Player of the Raid (the Waitlist isn't asked, decision 83). ans: "N" or "P".
function E.Answer(G, call, sender, ans, rep, auto)
	if not call or not call.open then return false, "closed" end
	if ans ~= "N" and ans ~= "P" then return false, "bad" end
	local key = E.Key(sender)
	if not key then return false, "bad" end
	local pid = G.charIndex[key]
	if not pid then
		local u = call.unknown[key]
		if u and u.a == ans then return false, "duplicate" end
		call.unknown[key] = { a = ans, rep = rep, name = E.Display(sender) }
		return true, "unknown"
	end
	local r = G.raids[call.raid]
	if not r or r.status[pid] ~= "P" then return false, "not-asked" end
	local prev = call.answers[pid]
	if prev and prev.a == ans and (prev.auto or false) == (auto or false) then return false, "duplicate" end
	if prev and prev.a == "N" and ans == "P" then call.changed[pid] = true end
	call.answers[pid] = { a = ans, rep = rep, auto = auto, by = E.Display(sender) }
	-- their own answer wins over a Need the Loot Master pressed for them (decision 221)
	call.pressed[pid] = nil
	return true
end

-- The Loot Master's Need for someone who said it in raid chat: without CrownFall (decision 73), or whose answer never
-- came (decision 221); pressing again takes it back
function E.PressNeed(call, pid)
	if not call then return false end
	call.pressed[pid] = (not call.pressed[pid]) or nil
	return true
end

function E.Close(call) if call then call.open = false end end

-- Bidders: every Need (answers, names linked or rolled in since, and Needs the Loot Master pressed), in Position order
function E.Bidders(G, call)
	local l = G.lists[call.list]
	local set = {}
	for pid, a in pairs(call.answers) do if a.a == "N" then set[pid] = true end end
	for key, u in pairs(call.unknown) do
		local pid = G.charIndex[key]
		if pid and u.a == "N" and not call.answers[pid] then set[pid] = true end
	end
	for pid in pairs(call.pressed) do set[pid] = true end
	local out = {}
	if l then for _, pid in ipairs(l.order) do if set[pid] then out[#out + 1] = pid end end end
	return out
end

-- The top Present bidder (the winner the panel highlights)
function E.TopBidder(G, call)
	local r = G.raids[call.raid]
	for _, pid in ipairs(E.Bidders(G, call)) do
		if r and (r.status[pid] == "P" or r.status[pid] == "W") then return pid end
	end
	return nil
end

-- The answers as kept in the Award entry: { { p = pid or name, a = "N"|"P"|"auto"|"none"|"nocf", r = replaced,
-- why = reason, chat = pressed, changed = true } }. asked: pids asked; nocf: pids with no CrownFall
function E.AnswerSummary(G, call, asked, nocf)
	local out, done = {}, {}
	for pid, a in pairs(call.answers) do
		done[pid] = true
		out[#out + 1] = { p = pid, a = a.auto and "auto" or a.a, r = a.rep, why = a.auto, changed = call.changed[pid] or nil }
	end
	for pid in pairs(call.pressed) do
		if not done[pid] then done[pid] = true; out[#out + 1] = { p = pid, a = "N", chat = true } end
	end
	for key, u in pairs(call.unknown) do
		local pid = G.charIndex[key]
		if pid and not done[pid] then done[pid] = true; out[#out + 1] = { p = pid, a = u.a, r = u.rep }
		elseif not pid then out[#out + 1] = { p = u.name, a = u.a, r = u.rep, unknown = true } end
	end
	for _, pid in ipairs(asked or {}) do
		if not done[pid] then
			done[pid] = true
			out[#out + 1] = { p = pid, a = (nocf and nocf[pid]) and "nocf" or "none" }
		end
	end
	sort(out, function(a, b) return tostring(a.p) < tostring(b.p) end)
	return out
end

-- ---------------------------------------------------------------- sync helpers (decision 48)

-- Is this a well-formed entry? Every entry is checked before it joins the Log: from the saved data, an Import, or the
-- guild channel, so one damaged entry can't stop the guild's data loading (the self-audit's A6 and B11). Fields a
-- newer CrownFall adds are let through; the fields this one reads must have the types it reads them as.
-- now: the server's clock; an entry more than two days ahead of it is refused. Returns true, or false and why.
E.FUTURE = 2 * 86400
local function pids(v)
	if v == nil then return true end
	if type(v) ~= "table" then return false end
	local n = 0
	for i, x in pairs(v) do
		n = n + 1
		if type(i) ~= "number" or not word(x) then return false end
	end
	return n <= 5000
end
local function byPid(v, ok)
	if v == nil then return true end
	if type(v) ~= "table" then return false end
	for k, x in pairs(v) do if not word(k) or not ok(x) then return false end end
	return true
end
local function idOrFalse(x) return x == false or word(x) end
local function anyOk(x) return type(x) ~= "number" or finite(x) end
-- top-level fields this CrownFall reads, and the types each may have (s string, n number, t table, b boolean)
local FIELD = {
	raid = "s", pid = "s", key = "s", undoes = "s", main = "s", how = "s", of = "s", note = "s", name = "s", mode = "s", pair = "s",
	ask = "s", what = "s", asks = "t", keep = "t", fps = "t", hash = "s", mp = "s",
	from = "sn", to = "sn", inst = "snt", week = "n", on = "b", reset = "b", v = "n",
	set = "st", list = "st", st = "st", char = "st", item = "stn",
	p = "t", items = "t", boss = "t", players = "t", lists = "t", answers = "t", cleared = "t", fixed = "t", vals = "t",
	team = "s", add = "t", del = "t",
}
local LETTER = { string = "s", number = "n", table = "t", boolean = "b" }
function E.ValidEntry(e, now)
	if type(e) ~= "table" then return false, "not-a-table" end
	if not word(e.id) then return false, "id" end
	if not word(e.k, 40) then return false, "kind" end
	if not word(e.rec, 100) then return false, "recorder" end
	if not finite(e.t) or e.t < 0 then return false, "time" end
	if now and finite(now) and now > 0 and e.t > now + E.FUTURE then return false, "future" end
	if e.s ~= nil and not finite(e.s) then return false, "counter" end
	if e.h ~= nil and not word(e.h, 64) then return false, "fingerprint" end
	for f, kinds in pairs(FIELD) do
		local v = e[f]
		if v ~= nil then
			local l = LETTER[type(v)]
			if not l or not kinds:find(l, 1, true) then return false, f end
			if l == "n" and not finite(v) then return false, f end
		end
	end
	if e.ch ~= nil then
		if type(e.ch) ~= "table" then return false, "ch" end
		for lid, c in pairs(e.ch) do
			if not word(lid) or type(c) ~= "table" then return false, "ch" end
			if not pids(c.b) or not pids(c.a) then return false, "ch" end
			if not byPid(c.at, finite) or not byPid(c.after, idOrFalse) then return false, "ch" end
		end
	end
	if not byPid(e.prev, idOrFalse) then return false, "prev" end
	if not byPid(e.pf, idOrFalse) then return false, "pf" end
	if (e.prev ~= nil or e.pf ~= nil) and e.ch == nil then return false, "prev" end
	if type(e.st) == "table" and not byPid(e.st, word) then return false, "st" end
	if not byPid(e.fixed, anyOk) then return false, "fixed" end
	return true
end

-- An entry id names its recorder, time and number (E.Record): is it from before this start?
local function beforeStart(id, start)
	local rec, t, n = tostring(id):match("^(.*)@(%-?%d+)%.(%d+)$")
	if not rec then return false end
	return before({ rec = rec, t = tonumber(t), s = tonumber(n) }, start)
end
-- Is a copy whose hello names this Start over (or "", none) from before the one this copy began with (decision 193)?
function E.BeforeStart(G, id)
	local start = E.StartOf(G)
	if not start or id == start.id then return false end
	return id == nil or id == "" or beforeStart(id, start)
end
-- Entries this one needs first (its previous entry on each List it touches)
function E.MissingPrev(G, e)
	local miss = {}
	local start = E.StartOf(G)
	if type(e.prev) == "table" then
		for _, id in pairs(e.prev) do
			-- one from before the guild's fresh start (decision 122) is gone on every copy: the start stands for it
			if id and not (G.byId and G.byId[id]) and not (start and beforeStart(id, start)) then miss[#miss + 1] = id end
		end
	end
	return miss
end

-- What to do with an entry that arrived (decision 48): "apply"; "hold" (its previous entry on a List hasn't arrived);
-- "check" (carried by someone who isn't an officer, and no officer's fingerprint vouches for it yet, or the guild
-- roster can't say yet whether its recorder is an officer); "wait" (its recorder isn't an officer today: it waits for
-- a vouch, decision 98); "refuse" (damaged or made up); "duplicate". The rank check is on the recorder, not the sender.
-- An entry an officer's copy sends, or whose fingerprint an officer vouches for, is taken whoever recorded it: it was
-- recorded while its recorder was an officer, and the officer's copy took it then (decision 98).
-- isOfficer(name): true, false, or nil while the guild roster hasn't said. recOfficer(name), for the recorder (default
-- isOfficer): nil also when the roster has no row for them or their rank can't be read ("can't tell yet").
-- rankOf(name): their guild rank number today, or nil when it can't be told.
-- Sign-offs (decision 114): each comes from its own officer's copy, or from another officer's that holds it (decision
-- 195), never on a raider's word alone. A fingerprint shows an entry wasn't changed, but anyone's copy can make one; the
-- name the game puts on every message can't be faked, so that is the proof here.
E.SIGN_KINDS = { ask = true, sign = true, ["ask-close"] = true, ["start-over"] = true }

-- The officers a Start over names, each with the entry that is theirs in it
local function startSigners(e)
	local r = {}
	for _, x in ipairs(type(e.asks) == "table" and e.asks or {}) do
		if type(x) == "table" and word(x.rec) then r[#r + 1] = { rec = x.rec, x = x } end
	end
	r[#r + 1] = { rec = e.rec, x = e, own = true }
	return r
end
E.StartSigners = startSigners

-- Does this copy know them as an officer, now or in the past? They're one today, they recorded something in this Log,
-- or they signed the Start over it began with.
function E.KnownOfficer(G, name, isOfficer)
	if isOfficer(name) == true then return true end
	local k = E.Key(name)
	if not k then return false end
	for rec in pairs(G.mine or {}) do if E.Key(rec) == k then return true end end
	local start = E.StartOf(G)
	for _, s in ipairs(start and startSigners(start) or {}) do if E.Key(s.rec) == k then return true end end
	return false
end

-- The people a Start over names whom this copy doesn't know as officers (decision 197): a list of names, or empty
function E.UnknownSigners(G, e, isOfficer)
	local r, seen = {}, {}
	for _, s in ipairs(startSigners(e)) do
		local k = E.Key(s.rec) or ""
		if not seen[k] then
			seen[k] = true
			if not E.KnownOfficer(G, s.rec, isOfficer) then r[#r + 1] = s.rec end
		end
	end
	return r
end

-- Have enough other copies said they started over with this one (decision 193)? One officer's is enough, whether or not
-- they signed off, or those of E.RAIDERS_WORD raiders of the guild, for when the only officer on is the one who missed
-- it: a copy that did mustn't wait on people who are away or have left the guild, with a raid night run on the old Lists
-- meanwhile. A raider's alts count once. It goes for every copy, the guild master's on a second computer included.
-- Their word is for this very entry, by its fingerprint, never for its id alone (decision 196). And when it names
-- people this copy never knew as officers, one officer's copy isn't enough (decision 197): then it takes two
-- officers' copies, or five Players' with an officer among them, or the guild master's own on 0.5.0 or later.
E.RAIDERS_WORD = 5
local function othersStarted(G, e, sender, isOfficer, rankOf, noteMain)
	if not rankOf then return false end
	local f = e.h and e.h:sub(1, 12)
	if not f then return false end
	-- who said it: [key] = "o" for an officer's copy, "g" for the guild master's own naming it in full, "r" for a raider's
	local by = {}
	for k in pairs(G.vouchBy and G.vouchBy[f] or {}) do if isOfficer(k) == true then by[k] = "o" end end
	local from = sender ~= nil and E.Key(sender)
	if from and from ~= E.Key(e.rec) and isOfficer(sender) == true then by[from] = "o" end
	for k, said in pairs(G.eraVouch and G.eraVouch[e.id] or {}) do
		if said == f then
			if isOfficer(k) == true then by[k] = rankOf(k) == 0 and "g" or "o"
			elseif rankOf(k) ~= nil then by[k] = by[k] or "r" end
		end
	end
	local seen, all, officers, master = {}, 0, 0, false
	-- officers first, so a Player with an officer and a raider in the guild counts as the officer
	for _, want in ipairs({ "g", "o", "r" }) do
		for k, kind in pairs(by) do
			if kind == want then
				local main = noteMain and noteMain(k) or k
				local who = G.charIndex and (G.charIndex[k] or G.charIndex[main]) or main
				if not seen[who] then
					seen[who] = true
					all = all + 1
					if kind ~= "r" then officers = officers + 1 end
					if kind == "g" then master = true end
				end
			end
		end
	end
	if #E.UnknownSigners(G, e, isOfficer) == 0 then return officers >= 1 or all >= E.RAIDERS_WORD end
	return master or officers >= 2 or (officers >= 1 and all >= E.RAIDERS_WORD)
end

-- Does another officer's copy say it holds this entry: by passing it on, in its hello, or when asked? One officer's
-- word is enough, whoever recorded it (decision 195, Shweep: "Any officer with a copy confirming what happened is
-- enough"), so someone who was away doesn't wait on an officer who is away too, or who isn't one any more. So is this
-- copy's own officer's, from Entries to check.
local function officersWord(G, e, sender, isOfficer)
	local f, rec = e.h and e.h:sub(1, 12), E.Key(e.rec)
	if f and G.heard and G.heard[f] then return true end
	if sender ~= nil and E.Key(sender) ~= rec and isOfficer(sender) == true then return true end
	for k in pairs(f and G.vouchBy and G.vouchBy[f] or {}) do if k ~= rec then return true end end
	return false
end

local function judgeSignOff(G, e, sender, isOfficer, rankOf, me, noteMain)
	if e.k == "start-over" then
		if not E.ValidStartOver(e) then return "refuse", "start-over-bad" end
		-- the entries it carries are as their officers made them: each one's fingerprint is worked out again, so a
		-- changed field (how many sign-offs the ask needs, decision 119) can't pass as the real entry
		for _, x in ipairs(e.asks) do
			local f = type(x) == "table" and ns.Codec and ns.Codec.Fingerprint(x)
			if f and x.h ~= f then return "refuse", "fingerprint" end
		end
		local f = e.h and e.h:sub(1, 12)
		-- this copy's own officer took it from Entries to check
		if f and G.heard and G.heard[f] then return "apply" end
		if othersStarted(G, e, sender, isOfficer, rankOf, noteMain) then return "apply" end
		-- else every officer it names: their own entry is in this Log (it came from them), or they're an officer today and
		-- their copy said it started over with this very one; my own name, with the ask here and no sign-off of mine, is a
		-- forgery
		local vouch = f and G.vouchBy and G.vouchBy[f] or {}
		local wait = false
		-- the ask: one this Log holds was judged when it came; any other is the guild master's today (decision 119), on a
		-- copy with nothing in its Log too (decision 196)
		local ask = e.asks[1]
		local held = G.byId[ask.id]
		if not (held and held.h == ask.h) and rankOf then
			local r = rankOf(ask.rec)
			if r == nil then return "check", "rank-unknown" end
			if r ~= 0 then return "wait", "gm" end
		end
		for _, s in ipairs(startSigners(e)) do
			local k = E.Key(s.rec)
			local have = not s.own and G.byId[s.x.id]
			local real = have and have.h == s.x.h
			if me and k == E.Key(me) then
				-- what it says I did, I'd have in my own Log; a copy with nothing in it yet has nothing to lose
				if not real and #G.log > 0 then return "refuse", "not-signed" end
			elseif not (real or (isOfficer(s.rec) == true and ((sender ~= nil and E.Key(sender) == k and E.Key(e.rec) == k) or vouch[k]))) then
				-- (the officer whose own copy sends it vouches for each of their entries it carries: at one sign-off,
				-- the guild master's ask, which never reaches another copy on its own)
				wait = true
			end
		end
		if wait then return "hold", "sign-offs" end
		return "apply"
	end
	-- (another officer's word first: its own officer may have sent it from a rank that isn't an officer's any more)
	local word = officersWord(G, e, sender, isOfficer)
	if word or sender == nil or E.Key(sender) ~= E.Key(e.rec) then
		if not word then return "check", "signoff-carried" end
		if #E.MissingPrev(G, e) > 0 then return "hold" end
		return "apply"
	end
	local off = isOfficer(sender)
	if off == false then return "wait", "rank" end
	if off == nil then return "check", "rank-unknown" end
	if e.k == "ask" and STARTS[e.what] and rankOf then
		local r = rankOf(e.rec)
		if r == nil then return "check", "rank-unknown" end
		if r ~= 0 then return "wait", "gm" end
	end
	if #E.MissingPrev(G, e) > 0 then return "hold" end
	return "apply"
end

-- Fingerprints worked out for entries as they arrived, by the entry's table; forgotten with the table
local fpMemo = setmetatable({}, { __mode = "k" })
function E.PrintOf(e)
	local fp = fpMemo[e]
	if not fp then
		fp = ns.Codec and ns.Codec.Fingerprint(e)
		if fp then fpMemo[e] = fp end
	end
	return fp
end

-- noteMain(key): whose alt the guild notes say a character is, for counting one Player once (decision 196)
function E.Judge(G, e, sender, isOfficer, now, recOfficer, rankOf, me, noteMain)
	local valid, why = E.ValidEntry(e, now)
	if not valid then return "refuse", why end
	if G.byId and G.byId[e.id] then return "duplicate" end
	local start = E.StartOf(G)
	if start and before(e, start) then return "refuse", "before-start" end
	-- an entry waiting here is judged again after each message: its fingerprint is worked out once (the scale profiling)
	local fp = E.PrintOf(e)
	-- (a catch-up packed tight brings only its first characters, decision 203)
	if e.h and fp and e.h ~= fp and e.h ~= fp:sub(1, ns.Codec.SHORT_PRINT) then return "refuse", "fingerprint" end
	e.h = fp or e.h
	if E.SIGN_KINDS[e.k] then return judgeSignOff(G, e, sender, isOfficer, rankOf, me, noteMain) end
	-- an entry counts once its own officer's game has said it's theirs (it sent it here, or vouched for it; decision
	-- 123), or once one other officer's has said it holds it (decision 195). A fingerprint shows only that nothing
	-- changed it since it was made; anyone's copy can make one.
	local f = e.h and e.h:sub(1, 12)
	local recKey, sendKey = E.Key(e.rec), sender ~= nil and E.Key(sender) or nil
	local fromOfficer = sender ~= nil and isOfficer(sender) == true
	local by = f and G.vouchBy and G.vouchBy[f]
	local confirmed = officersWord(G, e, sender, isOfficer)
	local own = sendKey == recKey or (by and by[recKey]) or false
	if not confirmed then
		local off = (own and fromOfficer and sendKey == recKey) or (recOfficer or isOfficer)(e.rec)
		if off == false then return "wait", "rank" end
		if off == nil then return "check", "rank-unknown" end
		if not own then return "check", "carried" end
	end
	-- decision 79: a change to the officer ranks that says it's the guild master's comes from the guild master today, or
	-- another officer holds it (an old one, from a guild master since replaced). Its recorder's own word is no vouch here.
	if rankOf and e.k == "setting" and (e.key == "officerRanks" or e.key == "signoffs") and e.rank == 0 then
		if not confirmed then
			local r = rankOf(e.rec)
			if r == nil then return "check", "rank-unknown" end
			if r ~= 0 then return "wait", "gm" end
		end
	end
	if #E.MissingPrev(G, e) > 0 then return "hold" end
	return "apply"
end

-- Who has vouched for an entry, by its short fingerprint (decision 123): [f] = { [officer] = true }. Each vouch is an
-- officer's own game saying it holds the entry: its hello, its answer when asked, its passing the entry on, or an
-- entry of theirs that names it as the one before. Kept for the session, not saved. Returns true when it's new.
function E.VouchFor(G, f, key)
	if type(f) ~= "string" or f == "" or not key then return false end
	f = f:sub(1, 12)
	G.vouchBy = G.vouchBy or {}
	local by = G.vouchBy[f]
	if not by then by = {}; G.vouchBy[f] = by end
	if by[key] then return false end
	by[key] = true
	return true
end

-- A trusted entry is its officer's word for itself, for the entries before it on its Lists (their fingerprints are
-- part of its own), and for their own entry before it (decision 123). Called when it's applied, and when it's held
-- waiting for an earlier entry, so a chain that arrived newest first settles (the self-audit's B1). Returns true when
-- it vouched for something not vouched for before.
function E.Vouch(G, e)
	local key = E.Key(e.rec)
	if not key then return false end
	local new = false
	if e.h then new = E.VouchFor(G, e.h, key) or new end
	if type(e.pf) == "table" then for _, f in pairs(e.pf) do if type(f) == "string" then new = E.VouchFor(G, f, key) or new end end end
	if type(e.mp) == "string" then new = E.VouchFor(G, e.mp, key) or new end
	return new
end

-- The newest entries, for an officer's short fingerprint announcement
function E.Heads(G, n)
	local r = {}
	for i = #G.log, math.max(1, #G.log - (n or 8) + 1), -1 do
		local e = G.log[i]
		r[#r + 1] = e.h and e.h:sub(1, 12) or e.id
	end
	return r
end

ns.loaded = ns.loaded or {}
ns.loaded.Engine = true
return E
