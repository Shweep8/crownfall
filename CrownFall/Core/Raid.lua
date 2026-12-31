-- CrownFall Raid: the group (a raid group or, for groups of five, a party: decision 93), the instance and its List Set,
-- who joined or left the group, Guests, guild characters not on the Lists, boss kills and each boss's loot in the order
-- it dropped (decision 54), item details with the Classes line, your own equipped items for Need, and the raid
-- reminder when an officer leaves the instance with a Raid running (decision 46).
local ADDON, ns = ...
local L, E, C = ns.L, ns.Engine, ns.Codec
ns.loaded.Raid = true
local Raid = {}
ns.Raid = Raid

local Plain = ns.Plain

-- ---------------------------------------------------------------- the group

function Raid.InGroup() return IsInGroup and IsInGroup() or false end

-- The addon channel for calls and answers: the raid's, or the party's for a group of five
function Raid.Channel()
	if IsInRaid and IsInRaid() then return "RAID" end
	if IsInGroup and IsInGroup() then return "PARTY" end
	return nil
end
-- The chat for the winner line
Raid.ChatChannel = Raid.Channel

function Raid.Units()
	local r = { "player" }
	if IsInRaid and IsInRaid() then
		r = {}
		for i = 1, (GetNumGroupMembers() or 0) do r[#r + 1] = "raid" .. i end
	elseif IsInGroup and IsInGroup() then
		for i = 1, (GetNumGroupMembers() or 1) - 1 do r[#r + 1] = "party" .. i end
	end
	return r
end

-- A unit's full name, "First Last", or nil when the game keeps it secret
function Raid.UnitFullName(unit)
	if C_Secrets and C_Secrets.ShouldUnitIdentityBeSecret then
		local ok, secret = pcall(C_Secrets.ShouldUnitIdentityBeSecret, unit)
		if ok and secret == true then ns.Check("unit names secret", false, unit); return nil end
	end
	local first, last = UnitName(unit)
	first, last = Plain(first), Plain(last)
	if not first or first == "" or first == UNKNOWNOBJECT then return nil end
	if last and last ~= "" then return E.Display(first .. " " .. last) end
	return E.Display(first)
end

-- Everyone in the group now: { [key] = { name, class, unit, online, guild } }. guild: true (on the guild roster, or
-- the game says so), false (the game says not, and the roster doesn't have them), nil (can't tell: never a Guest;
-- the self-audit's B8)
function Raid.Group()
	local g = {}
	for _, unit in ipairs(Raid.Units()) do
		if UnitExists(unit) then
			local name = Raid.UnitFullName(unit)
			if name then
				local key = E.Key(name)
				local _, class = UnitClass(unit)
				local guild
				if unit == "player" then guild = IsInGuild and IsInGuild() and true or false
				elseif ns.roster[key] then guild = true
				else
					local said = UnitIsInMyGuild and Plain(UnitIsInMyGuild(unit))
					if said == true then guild = true elseif said == false then guild = false end
				end
				g[key] = { name = name, class = Plain(class), unit = unit, online = Plain(UnitIsConnected(unit)) ~= false, guild = guild }
			end
		end
	end
	return g
end

function Raid.GroupNames()
	local r = {}
	for _, m in pairs(Raid.Group()) do r[#r + 1] = m.name end
	return r
end

-- ---------------------------------------------------------------- the instance

-- { id, name, type } for the instance you're in, or nil
function Raid.Instance()
	local inInstance, kind = IsInInstance()
	if not inInstance then return nil end
	local name, itype, _, _, _, _, _, id = GetInstanceInfo()
	return { id = Plain(id), name = Plain(name), type = Plain(itype) or kind }
end

-- ---------------------------------------------------------------- the raids and dungeons a List Set can be for
-- From the game's Group Finder (decision 125): its Raids (category 114) and Dungeons (2), each with the instance ID
-- that GetInstanceInfo gives inside (seen in game 8 Dec: the Stockade is 34 in both, under slightly different names).
-- Asked again after a minute, so raids that open later show.
local GF_RAIDS, GF_DUNGEONS = 114, 2
local choices, choicesAt
function Raid.InstanceChoices()
	local now = GetTime and GetTime() or 0
	if choices and choicesAt and now - choicesAt < 60 then return choices end
	local acts = {}
	local LFG = C_LFGList
	if LFG and LFG.GetAvailableActivities and LFG.GetActivityInfoTable then
		for _, cat in ipairs({ GF_RAIDS, GF_DUNGEONS }) do
			local ok, ids = pcall(LFG.GetAvailableActivities, cat)
			if ok and type(ids) == "table" then
				for _, a in ipairs(ids) do
					local ok2, info = pcall(LFG.GetActivityInfoTable, a)
					if ok2 and type(info) == "table" then
						acts[#acts + 1] = { id = Plain(info.mapID), name = Plain(info.fullName), size = Plain(info.maxNumPlayers), raid = cat == GF_RAIDS }
					end
				end
			end
		end
	end
	-- with the raids CrownFall knows by name, before the Group Finder lists them (decision 136)
	choices, choicesAt = E.InstanceChoices(acts, E.KNOWN_RAIDS), now
	return choices
end
function Raid.ForgetChoices() choices = nil end
-- The Group Finder's name for an instance number, or nil
function Raid.GFName(id)
	if id == nil then return nil end
	for _, c in ipairs(Raid.InstanceChoices()) do if c.id == id then return c.name end end
	return nil
end
-- Where I am as a Log entry records it: its number and name, and the Group Finder's name when that differs
function Raid.InstanceRecord(inst, link)
	if not inst or inst.id == nil then return nil end
	local gf = Raid.GFName(inst.id)
	return { id = inst.id, name = inst.name, gf = gf ~= inst.name and gf or nil, link = link or nil }
end

-- A dungeon or raid I'm in, the kind a List Set can be for
function Raid.Dungeon()
	local inst = Raid.Instance()
	if inst and (inst.type == "party" or inst.type == "raid") and type(inst.id) == "number" then return inst end
	return nil
end

function Raid.InRaidInstance()
	local inst = Raid.Instance()
	return inst and inst.type == "raid"
end

-- ---------------------------------------------------------------- the Raid that matters to me

function Raid.Mine()
	local G = ns.Guild()
	return G and E.RaidOfLM(G, ns.Me(), ns.Now()) or nil
end

-- The running Raid I'm Loot Master of, Present in, or whose Loot Master is in my group
function Raid.Current()
	local G = ns.Guild()
	if not G then return nil end
	local now = ns.Now()
	local mine = E.RaidOfLM(G, ns.Me(), now)
	if mine then return mine end
	local me = E.PlayerOfChar(G, ns.Me())
	if me then
		local r = E.RaidOfPlayer(G, me, now)
		if r then return r end
	end
	local group = Raid.Group()
	for _, r in ipairs(E.Running(G, now)) do
		if group[E.Key(r.lm)] then return r end
	end
	return nil
end

-- The List Set to show: the viewed one, the Raid's, the instance's, or the newest
function Raid.SetForInstance()
	local G = ns.Guild()
	if not G then return nil end
	local inst = Raid.Instance()
	if inst then
		local sid = E.SetByInstance(G, inst.id, inst.name, Raid.GFName(inst.id), inst.type == "raid")
		if sid then return sid end
	end
	return nil
end

function Raid.DefaultSet()
	local G = ns.Guild()
	if not G then return nil end
	local cur = Raid.Current()
	if cur then return cur.set end
	local sid = Raid.SetForInstance()
	local sets = E.SetsInOrder(G, false)
	sid = sid or sets[1] and sets[1].id
	-- a raider opens on their own raid team's Lists, not on the other team's because they raided last (decision 220). An
	-- officer picks for the Raid, so theirs is as it was.
	local me = E.PlayerOfChar(G, ns.Me())
	if sid and me and ns.IsOfficer(ns.Me()) ~= true and E.OffTeam(G, sid, me) then
		local inst = G.listSets[sid].inst
		local other
		for _, s in ipairs(sets) do
			if s.members[me] and not E.OffTeam(G, s.id, me) then
				-- one for the same raid first
				if E.SetIsFor(s.inst, inst) then return s.id end
				other = other or s.id
			end
		end
		return other or sid
	end
	return sid
end

-- Who to show for the Players on a List Set who aren't there with their main (decision 222): { [pid] = { name = , class =
-- } }. In a Raid running on it, the character of theirs who's in the group; else the one they're on its team with.
function Raid.Alts(G, sid)
	local out = {}
	local team = E.TeamOf(G, sid)
	local who = team and E.TeamPlayers(G, team.id) or {}
	for pid, key in pairs(who) do
		local pl = G.players[pid]
		if key ~= pl.main then out[pid] = pl.chars[key] end
	end
	local r = Raid.Current()
	if not (r and r.set == sid) then return out end
	-- only from inside that Raid's group: someone at home sees who's on it by their usual names, their own too
	local here, group = {}, Raid.Group()
	if not group[E.Key(r.lm)] then return out end
	for key in pairs(group) do
		local pid = G.charIndex[key]
		if pid then here[pid] = here[pid] or {}; here[pid][key] = true end
	end
	for pid, keys in pairs(here) do
		local pl = G.players[pid]
		if not (who[pid] and keys[who[pid]]) then
			if keys[pl.main] then out[pid] = nil
			else
				for _, c in ipairs(E.Alts(G, pid)) do if keys[E.Key(c.name)] then out[pid] = c; break end end
			end
		end
	end
	return out
end

-- ---------------------------------------------------------------- who joined or left the group (decision 46)

Raid.joined, Raid.left = {}, {}
local lastGroup = {}

local function rosterChanged()
	local now = ns.Now()
	local g = Raid.Group()
	local r = Raid.Mine()
	for key, m in pairs(g) do
		if not lastGroup[key] then
			Raid.joined[key] = { t = now, name = m.name }
			Raid.left[key] = nil
		end
	end
	for key, m in pairs(lastGroup) do
		if not g[key] then
			Raid.left[key] = { t = now, name = m.name }
			Raid.joined[key] = nil
		end
	end
	lastGroup = g
	Raid.CheckLMLeft(g)
	if r and not ns.InFight() then Raid.RollInGuests() end
	ns.Signal("Group")
end

ns.On("GROUP_ROSTER_UPDATE", function()
	if Raid.rosterPending then return end
	Raid.rosterPending = true
	ns.After(1, function() Raid.rosterPending = false; rosterChanged() end)
end)
ns.On("PLAYER_ENTERING_WORLD", function()
	lastGroup = Raid.Group()
	Raid.CheckLeftInstance()
end)
ns.On("ZONE_CHANGED_NEW_AREA", function() Raid.CheckLeftInstance() end)

-- Attendance's join line until they're marked; the leave line until Attendance is opened (decision 55)
function Raid.SeenAttendance() Raid.left = {}; ns.Signal("Bell") end

-- ---------------------------------------------------------------- Guests and characters not on the Lists (decisions 51, 62)

-- Anyone in the group outside the guild is rolled in as a Guest by the Loot Master's CrownFall, Present
function Raid.RollInGuests()
	local G, r = ns.Guild(), Raid.Mine()
	if not (G and r) or ns.InFight() then return end
	local set = G.listSets[r.set]
	if not set then return end
	for key, m in pairs(Raid.Group()) do
		if m.guild == false and m.unit ~= "player" then
			local pid = G.charIndex[key]
			if not pid or not set.members[pid] then
				ns.Record("RollIn", r.set, { id = pid, name = m.name, class = m.class, guest = true }, C.NightKey(ns.Now(), ns.RealmOffset()), r.id, "P")
			elseif r.status[pid] == nil then
				ns.Record("SetStatus", r.id, { [pid] = "P" })
			end
		end
	end
end

-- Guild characters in the group who aren't on the Lists: they wait at the top of Attendance (decision 62), with anyone
-- whose guild CrownFall can't tell (an officer decides)
function Raid.NotOnLists()
	local G, r = ns.Guild(), Raid.Current()
	local out = {}
	if not (G and r) then return out end
	local set = G.listSets[r.set]
	for key, m in pairs(Raid.Group()) do
		if m.guild ~= false then
			local pid = G.charIndex[key]
			if not pid or not (set and set.members[pid]) then out[#out + 1] = m end
		end
	end
	table.sort(out, function(a, b) return a.name < b.name end)
	return out
end

-- decision 95: the Player a guild member's notes say they're an alt of (officer note first), or nil. A suggestion only.
function Raid.NoteMain(G, key)
	local m = ns.roster[key]
	local mk = m and m.noteMain
	local pid = mk and G and G.charIndex[mk]
	if pid and pid ~= G.charIndex[key] then return pid end
	return nil
end

-- ---------------------------------------------------------------- Start and End

-- Start a Raid on a List Set: the group's Players on the set are marked Present, Guests rolled in. link: its Loot
-- Master said to start a List Set for a raid known only by name in this other raid, so it's this raid's from now on
-- (decision 136)
function Raid.Start(sid, link)
	local G = ns.Guild()
	if not G then return nil, "no-guild" end
	local inst = Raid.Instance()
	local set = G.listSets[sid]
	-- (a List Set for all raids doesn't say which one this is: the Raid takes it once its Loot Master is inside, 213)
	local instRec = inst and Raid.InstanceRecord(inst, link)
		or (set and type(set.inst) == "table" and set.inst.id ~= nil and not E.IsAllRaids(set.inst) and set.inst or nil)
	local e, why = ns.Record("StartRaid", sid, instRec)
	if not e then return nil, why end
	-- is where we are in the Group Finder's list, by the same ID (decision 125): /cf checks says, for the next beta
	local here = Raid.Dungeon()
	if here then
		local found = false
		for _, c in ipairs(Raid.InstanceChoices()) do if c.id == here.id then found = true end end
		ns.Check("instance in the Group Finder", found, tostring(here.name) .. " " .. tostring(here.id))
		-- decision 136: does the name a raid has inside match one CrownFall knows, so Shweep can fix the list
		if here.type == "raid" then
			local known = false
			for _, k in ipairs(E.KNOWN_RAIDS) do if E.SameRaid(k.name, here.name) or E.SameRaid(k.name, Raid.GFName(here.id)) then known = true end end
			ns.Check("raid's name known to CrownFall", known, tostring(here.name) .. " " .. tostring(here.id))
		end
	end
	local st = {}
	for key in pairs(Raid.Group()) do
		local pid = G.charIndex[key]
		if pid and G.listSets[sid] and G.listSets[sid].members[pid] and not E.RaidOfPlayer(G, pid, ns.Now(), sid) then st[pid] = "P" end
	end
	if next(st) then ns.Record("SetStatus", e.raid, st) end
	Raid.RollInGuests()
	Raid.kills, Raid.pendingLoot = {}, {}
	return e
end

function Raid.End(rid)
	return ns.Record("EndRaid", rid, "end")
end

-- ---------------------------------------------------------------- the raid reminder (decisions 46, 174)

-- Am I a ghost or dead? A wipe's run back starts outside the instance, and that isn't leaving (decision 174)
local function ghost()
	return UnitIsDeadOrGhost and ns.Plain(UnitIsDeadOrGhost("player")) == true or false
end

-- In my Raid's instance: remember it, so leaving asks whether the night is over. Noted whenever I'm seen there, not
-- only on arriving: a Raid started inside, one taken over inside, and a login or reload inside all count (decision
-- 174; until 0.4.0 only arriving counted, so a Raid started inside never asked)
function Raid.NoteInside()
	local r = Raid.Mine()
	local inst = Raid.Instance()
	if r and inst and r.inst and inst.id ~= nil and tostring(r.inst.id) == tostring(inst.id) then
		Raid.wasIn = r.id
		return true
	end
	return false
end

function Raid.CheckLeftInstance()
	local G = ns.Guild()
	if not G or not ns.AmOfficer() then return end
	local inst = Raid.Instance()
	local here = inst and inst.id
	local r = Raid.Mine()
	-- my Raid started outside: the dungeon or raid I'm in now is its instance, and its List Set's if it had none
	-- (decision 125)
	local dungeon = Raid.Dungeon()
	if r and r.inst == nil and dungeon and not ns.InFight() then
		ns.Record("RaidInstance", r.id, Raid.InstanceRecord(dungeon))
		r = Raid.Mine()
	end
	if not r then return end
	if Raid.NoteInside() then Raid.remind = nil; return end
	if Raid.wasIn ~= r.id then return end
	-- outside it (or in another instance): not while a ghost, and a fight waits until it's over (decision 174)
	if ghost() then return end
	Raid.wasIn = nil
	if ns.InFight() then Raid.remind = r.id; return end
	Raid.remind = nil
	if ns.Dialogs then ns.Dialogs.RaidReminder(r, true) end
end

-- A reminder held for a fight or a ghost's run: look again once it's over
local function lookAgain()
	local r = Raid.Mine()
	if Raid.remind and r and Raid.remind == r.id then Raid.wasIn, Raid.remind = r.id, nil end
	Raid.CheckLeftInstance()
end
ns.On("PLAYER_REGEN_ENABLED", function() if Raid.remind then ns.After(1, lookAgain) end end)
ns.On("PLAYER_UNGHOST", function() ns.After(2, lookAgain) end)
ns.On("PLAYER_ALIVE", function() ns.After(2, lookAgain) end)
ns.Listen("Entry", function() Raid.NoteInside() end)
ns.Listen("Login", function() ns.After(5, Raid.NoteInside) end)

function Raid.CheckLMLeft(group)
	local G = ns.Guild()
	if not G or not ns.AmOfficer() then return end
	for _, r in ipairs(E.Running(G, ns.Now())) do
		local key = E.Key(r.lm)
		if r.lm ~= ns.Me() then
			if group[key] then Raid.lmSeen = Raid.lmSeen or {}; Raid.lmSeen[r.id] = true
			elseif Raid.lmSeen and Raid.lmSeen[r.id] then
				Raid.lmSeen[r.id] = nil
				if ns.Dialogs then ns.Dialogs.RaidReminder(r, false) end
			end
		end
	end
end

-- ---------------------------------------------------------------- items

local itemCache = {}
local classByName

local function classTokens()
	if classByName then return classByName end
	classByName = {}
	for _, t in ipairs({ LOCALIZED_CLASS_NAMES_MALE or {}, LOCALIZED_CLASS_NAMES_FEMALE or {} }) do
		for token, name in pairs(t) do classByName[name] = token end
	end
	for _, token in ipairs(E.CLASSES) do
		local nice = token:sub(1, 1) .. token:sub(2):lower()
		classByName[nice] = classByName[nice] or token
	end
	return classByName
end

-- The Classes line on tokens and class items (decision 38): the classes as a set of tokens, and the line's own words
local function classesLine(id)
	if not (C_TooltipInfo and C_TooltipInfo.GetItemByID) then return nil end
	local ok, data = pcall(C_TooltipInfo.GetItemByID, id)
	if not ok or type(data) ~= "table" or type(data.lines) ~= "table" then return nil end
	local pat = ITEM_CLASSES_ALLOWED and ITEM_CLASSES_ALLOWED:gsub("%%s", "(.+)") or "Classes: (.+)"
	for _, line in ipairs(data.lines) do
		local text = Plain(line.leftText)
		local list = type(text) == "string" and text:match("^" .. pat .. "$")
		if list then
			local r = {}
			for name in list:gmatch("[^,]+") do
				local token = classTokens()[name:match("^%s*(.-)%s*$")]
				if token then r[token] = true end
			end
			if next(r) then return r, list:match("^%s*(.-)%s*$") end
		end
	end
	return nil
end

-- An item's details: { id, link, name, q, class, sub, loc, icon, classes }. idOrLink: an item ID or link.
function Raid.Item(idOrLink)
	local id = tonumber(idOrLink) or (type(idOrLink) == "string" and tonumber(idOrLink:match("item:(%d+)")))
	if not id then return nil end
	-- a link, or an item string on its own from a call (decision 173): either one keeps the item's affix
	local link = type(idOrLink) == "string" and (idOrLink:find("|H") or idOrLink:find("^item:")) and idOrLink or nil
	local bare = link and not link:find("|H")
	-- each link has its own place, so the plain item and one with an affix don't stand in for each other
	local cached = itemCache[link or id]
	if cached and cached.name then return cached end
	local it = { id = id, link = link }
	if C_Item and C_Item.GetItemInfoInstant then
		local known, _, _, loc, icon, classID, subID = C_Item.GetItemInfoInstant(id)
		-- an ID the game has no item for (a typing slip) is no item, not a bare number on a list
		if not known then return nil end
		it.loc, it.icon, it.class, it.sub = loc, icon, classID, subID
	end
	local getInfo = (C_Item and C_Item.GetItemInfo) or GetItemInfo
	if getInfo then
		local name, ilink, q = getInfo(link or id)
		-- an item string on its own takes the game's link for it, so the tooltip and chat show it whole
		if name then it.name, it.link, it.q = name, (bare and ilink) or link or ilink, q
		elseif C_Item and C_Item.RequestLoadItemDataByID then pcall(C_Item.RequestLoadItemDataByID, id) end
	end
	it.classes, it.classesText = classesLine(id)
	if it.name then itemCache[link or id] = it end
	return it
end

-- For a Log line that has only an item's ID (Codec uses no WoW API)
C.NameOfItem = function(id) local it = Raid.Item(id); return it and it.name end

-- What kind of item it is, in the game's words: "One-Handed Swords", "Cloth shoulder", "Trinket". A tier token says
-- which classes it's for, as its Classes line has them: "Tier token: Warrior, Shaman, Warlock" (0.4.2)
function Raid.ItemKind(it)
	if not (it and it.id and C_Item and C_Item.GetItemInfoInstant) then return nil end
	if E.ItemKind(it) == "token" then
		local text = it.classesText or select(2, classesLine(it.id))
		if not text then
			-- an item from the Log keeps only the set: name its classes in the usual order
			local names = {}
			for _, token in ipairs(E.CLASSES) do
				if it.classes[token] then
					names[#names + 1] = (LOCALIZED_CLASS_NAMES_MALE and LOCALIZED_CLASS_NAMES_MALE[token])
						or token:sub(1, 1) .. token:sub(2):lower()
				end
			end
			text = table.concat(names, ", ")
		end
		return string.format(L["Tier token: %s"], text)
	end
	local _, typ, sub, loc = C_Item.GetItemInfoInstant(it.id)
	local slot = type(loc) == "string" and loc ~= "" and _G[loc] or nil
	if type(slot) ~= "string" or slot == "" then slot = nil end
	if it.class == 2 then return sub or slot end
	if it.class == 4 then
		if sub and slot and it.sub and it.sub >= 1 and it.sub <= 4 then return sub .. " " .. slot:lower() end
		return slot or sub
	end
	return slot or sub or typ
end

-- What goes in an entry about an item (every copy can judge who can use it from this alone)
function Raid.ItemRecord(it, q)
	if not it then return nil end
	return { id = it.id, link = it.link, name = it.name, q = q or it.q, class = it.class, sub = it.sub, loc = it.loc, classes = it.classes }
end

ns.On("GET_ITEM_INFO_RECEIVED", function()
	if Raid.itemTimer then return end
	Raid.itemTimer = true
	ns.After(0.5, function() Raid.itemTimer = nil; ns.Signal("Items") end)
end)

-- The quality colour of an item, as r, g, b
function Raid.QualityColor(q)
	local c = ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[q or 1]
	if c then return c.r, c.g, c.b end
	return 1, 1, 1
end

-- My class and whether I can use an item: "yes", "cant" or "armor"
function Raid.MyUse(item)
	local _, class = UnitClass("player")
	return E.CanUse(Plain(class), item)
end

-- The item(s) Need would replace: your own equipped slot(s), item IDs joined by "+"
function Raid.Replaced(item)
	local slots = item and E.SLOTS[item.loc or ""]
	if not slots then return nil end
	local r = {}
	for _, slot in ipairs(slots) do
		local link = GetInventoryItemLink("player", slot)
		local id = link and tonumber(link:match("item:(%d+)"))
		if id then r[#r + 1] = tostring(id) end
	end
	return #r > 0 and table.concat(r, "+") or nil
end

-- The names of the items a Need would replace ("19019+19020"), for people to read
function Raid.ReplacedNames(rep)
	local names = {}
	for id in tostring(rep or ""):gmatch("%d+") do
		local it = Raid.Item(tonumber(id))
		names[#names + 1] = it and it.name or string.format(L["item %s"], id)
	end
	if #names == 0 then return "?" end
	if #names == 1 then return names[1] end
	return string.format(L["%s and %s"], names[1], names[2])
end

-- ---------------------------------------------------------------- boss kills and loot in drop order (decision 54)

Raid.kills, Raid.pendingLoot = {}, {}

ns.On("ENCOUNTER_END", function(_, encounterID, name, _, _, success, units)
	if success ~= 1 and success ~= true then return end
	local creatures = {}
	if type(units) == "table" then
		for _, u in ipairs(units) do if type(u) == "table" and u.creatureID then creatures[tonumber(u.creatureID) or u.creatureID] = true end end
	end
	Raid.kills[#Raid.kills + 1] = { id = Plain(encounterID), name = Plain(name), t = ns.Now(), creatures = creatures, items = {},
		window = {}, rolls = {}, count = {} }
	ns.Check("boss kills", true, Plain(name))
	ns.Signal("Loot")
end)

local function npcOf(guid)
	guid = Plain(guid)
	if type(guid) ~= "string" then return nil end
	local kind, _, _, _, _, npc = strsplit("-", guid)
	if kind == "Creature" or kind == "Vehicle" then return tonumber(npc) end
	return nil
end

-- Which kill this loot belongs to (the self-audit's B6), or nil for loot no boss dropped (trash, a chest: decision
-- 104). Loot window items carry their source: a creature a kill named is that kill's; else a corpse already tied to a
-- kill; else, within 10 minutes of a kill whose own corpse nobody opened yet, the first chest (some bosses drop one)
-- or, for a kill that named no creatures, the first corpse; when the game won't name the source at all, the newest
-- kill of the last 10 minutes. Roll frames carry no source: a roll counts for a kill in
-- the burst that starts with its first roll. A kill whose corpse the Loot Master looked at starts one only in the
-- seconds after that look, for an item the corpse showed (its own items, rolled for), and takes no more rolls for an
-- item than its corpse showed: the rest are from other corpses looted with it. Any other roll is trash.
Raid.ROLL_BURST = 10
local function killFor(npc, now, guid, roll, link)
	if npc then
		for i = #Raid.kills, 1, -1 do
			local k = Raid.kills[i]
			-- (its corpse is seen: a chest opened later isn't this boss's)
			if k.creatures[npc] then k.lookAt, k.guid = k.lookAt or now, k.guid or guid; return k end
		end
	end
	for i = #Raid.kills, 1, -1 do
		local k = Raid.kills[i]
		if roll and k.rollAt and now - k.rollAt <= Raid.ROLL_BURST then return k end
		if not roll and guid and guid ~= "?" and k.guid == guid then return k end
	end
	for i = #Raid.kills, 1, -1 do
		local k = Raid.kills[i]
		if now - k.t < 600 then
			if roll then
				if not k.rollAt then
					local shown = false
					for _, byLink in pairs(k.window) do if byLink[link] then shown = true end end
					if not k.lookAt or (shown and now - k.lookAt <= Raid.ROLL_BURST) then
						k.rollAt = now
						return k
					end
				end
			elseif guid == "?" or guid == nil then
				k.lookAt = k.lookAt or now
				return k
			elseif not k.guid and not (npc and next(k.creatures)) then
				-- (a kill already recorded from its rolls: this is its corpse, and what the rolls counted isn't added again)
				k.guid, k.lookAt = guid, now
				return k
			end
		end
	end
	return nil
end

-- The group's loot threshold, or nil when the game won't say
function Raid.GroupThreshold()
	local t = GetLootThreshold and Plain(GetLootThreshold())
	return type(t) == "number" and t or nil
end

-- The group's threshold is above the guild's lowest quality (decision 102): items between the two that someone else
-- loots never reach the Loot Master's screen. Returns the two qualities, or nil when all is well or can't be told.
function Raid.ThresholdAbove()
	local G, r = ns.Guild(), Raid.Mine()
	if not (G and r) or not Raid.InGroup() then return nil end
	local t = Raid.GroupThreshold()
	local min = tonumber(E.Fixed(G, r, "minQuality")) or E.DEFAULTS.minQuality
	if t and t > min then return t, min end
	return nil
end

-- Loot no boss dropped, in this session's Raid (decision 104): one heap per Raid, counted like a kill
function Raid.Trash(rid)
	Raid.trash = Raid.trash or {}
	local k = Raid.trash[rid]
	if not k then
		k = { trash = true, t = ns.Now(), creatures = {}, items = {}, window = {}, rolls = {}, count = {} }
		Raid.trash[rid] = k
	end
	return k
end

-- Each item is recorded once: the first look at a kill's loot makes its entry, and an item seen later (a corpse
-- opened again, a roll) joins with an entry of its own; what was counted before isn't added again
local function flushKill(k)
	k.timer = nil
	if #k.items == 0 then return end
	local r = Raid.Mine()
	if not r or ns.InFight() then
		-- wait until the fight ends
		k.timer = true
		ns.After(3, function() flushKill(k) end)
		return
	end
	-- warn when a later boss is looted before an earlier kill's corpse
	if not k.trash and not k.recorded then
		for _, other in ipairs(Raid.kills) do
			if other ~= k and other.t < k.t and not other.recorded and not other.nothing then
				ns.Print(string.format(L["%s was looted before %s, which died first. If %s can't be looted anymore, press Nothing to bid beside it in the loot queue."], k.name or "?", other.name or "?", other.name or "?"))
			end
		end
	end
	local e = ns.Record("AddLoot", r.id, k.trash and { trash = true } or { name = k.name, id = k.id }, k.items)
	if e then
		k.recorded = true
		-- decision 218: what a boss dropped, in raid chat, for a Loot Master who picked that; each item once
		if not k.trash and ns.you and ns.you.postLoot and ns.Main then ns.Main.PostLoot({ { boss = k.name, items = k.items } }) end
		k.items = {}
	end
end

-- How many of an item a kill dropped: the most seen by either way the game shows loot. The loot window shows each
-- copy in its own slot (counted per corpse, the most in one look); group loot gives each copy its own roll. Both ways
-- show the same items, so they're never added together (the self-audit's B6).
local function wanted(k, link)
	local win = 0
	for _, byLink in pairs(k.window) do win = win + (byLink[link] or 0) end
	local rolls = 0
	for _ in pairs(k.rolls[link] or {}) do rolls = rolls + 1 end
	return math.max(win, rolls)
end

-- An item joins when the guild wants it (decisions 102 to 104): its exception, else its quality
local function addItem(k, link, q)
	local G, r = ns.Guild(), Raid.Mine()
	if not (link and G and r) then return end
	local it = Raid.Item(link)
	if not it then return end
	local want, why = E.LootWanted(G, r, it, q)
	if why == "unknown" then ns.Check("loot quality", false, it.id) end
	if not want then return end
	k.count = k.count or {}
	while (k.count[link] or 0) < wanted(k, link) do
		k.count[link] = (k.count[link] or 0) + 1
		k.items[#k.items + 1] = Raid.ItemRecord(it, q)
	end
	if not k.timer then
		k.timer = true
		ns.After(2, function() flushKill(k) end)
	end
end

local function onLootOpened()
	if not Raid.Mine() then return end
	local now = ns.Now()
	local n = GetNumLootItems and GetNumLootItems() or 0
	local readable = 0
	-- this look: each kill's copies of each item, per corpse
	local look, found = {}, {}
	for slot = 1, n do
		local link = Plain(GetLootSlotLink(slot))
		local _, _, _, currency, q, _, isQuest = GetLootSlotInfo(slot)
		if link then readable = readable + 1 end
		if link and not Plain(currency) and not Plain(isQuest) then
			local npc, guid
			if GetLootSourceInfo then
				guid = Plain((GetLootSourceInfo(slot)))
				npc = npcOf(guid)
			end
			local k = killFor(npc, now, guid or "?") or Raid.TrashHere()
			if k then
				local corpse = guid or "?"
				look[k] = look[k] or {}
				look[k][corpse] = look[k][corpse] or {}
				look[k][corpse][link] = (look[k][corpse][link] or 0) + 1
				found[#found + 1] = { k = k, link = link, q = Plain(q) }
			end
		end
	end
	for k, corpses in pairs(look) do
		for corpse, byLink in pairs(corpses) do
			k.window[corpse] = k.window[corpse] or {}
			for link, c in pairs(byLink) do k.window[corpse][link] = math.max(k.window[corpse][link] or 0, c) end
		end
	end
	for _, f in ipairs(found) do addItem(f.k, f.link, f.q) end
	if n > 0 then ns.Check("loot window links", readable > 0, readable .. "/" .. n) end
end
ns.On("LOOT_OPENED", onLootOpened)
-- the group's loot threshold changed: the Loot panel's warning looks again (decision 102)
ns.On("PARTY_LOOT_METHOD_CHANGED", function() ns.Signal("Loot") end)

ns.On("START_LOOT_ROLL", function(_, rollID)
	if not Raid.Mine() then return end
	local link = GetLootRollItemLink and Plain(GetLootRollItemLink(rollID))
	local _, _, _, q = GetLootRollItemInfo(rollID)
	ns.Check("roll frame links", link ~= nil, rollID)
	local k = link and killFor(nil, ns.Now(), nil, true, link)
	if k and k.lookAt then
		-- the Loot Master looked at its corpse: no more rolls for an item than the corpse showed; another is from a
		-- corpse looted with it (trash)
		local win, rolls = 0, 0
		for _, byLink in pairs(k.window) do win = win + (byLink[link] or 0) end
		for _ in pairs(k.rolls[link] or {}) do rolls = rolls + 1 end
		if rolls >= win then k = nil end
	end
	k = link and (k or Raid.TrashHere())
	if k then
		k.rolls[link] = k.rolls[link] or {}
		k.rolls[link][tostring(rollID)] = true
		addItem(k, link, Plain(q))
	end
end)

-- Trash counts in a dungeon or raid only, while my Raid runs (decision 104): not my own farming outside
function Raid.TrashHere()
	local r = Raid.Mine()
	if not r or not Raid.Instance() then return nil end
	return Raid.Trash(r.id)
end

-- Kills with no loot recorded: the Loot Master can record Nothing to bid
function Raid.UnlootedKills()
	local r = {}
	for _, k in ipairs(Raid.kills) do if not k.recorded and not k.nothing then r[#r + 1] = k end end
	return r
end
function Raid.NothingToBid(k)
	local r = Raid.Mine()
	if not r then return nil, "not-running" end
	local e, why = ns.Record("NothingToBid", r.id, { name = k.name, id = k.id })
	if e then k.nothing = true end
	return e, why
end

-- An item added by hand: dragged from bags, or typed as an item ID or link
function Raid.AddByHand(idOrLink)
	local r = Raid.Mine()
	if not r then return nil, "not-running" end
	local it = Raid.Item(idOrLink)
	if not it then return nil, "unknown-item" end
	return ns.Record("AddLoot", r.id, nil, { Raid.ItemRecord(it) })
end

-- ---------------------------------------------------------------- weekly chores for officers

-- Away Guests past their weeks are taken off (decision 51); done once a session, by an officer, between pulls
function Raid.Chores()
	local G = ns.Guild()
	if not G or not ns.AmOfficer() or ns.InFight() or Raid.choresDone then return end
	Raid.choresDone = true
	local cur = ns.CurWeek()
	for _, set in ipairs(E.SetsInOrder(G, false)) do
		for _, pid in ipairs(E.GuestsToRemove(G, set.id, cur)) do ns.Record("RemoveGuest", set.id, pid) end
	end
end
ns.Listen("Login", function() ns.After(20, Raid.Chores) end)
