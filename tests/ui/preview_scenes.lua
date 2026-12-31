-- Scenes for the look preview (tools/preview.py): a Raid night in the mock client, close to the window mockup's sample,
-- stopped at a screen to picture. Not a test set; nothing here checks anything.
local client = require("cf_client")
local M = require("cf_mock")
require("cf_preview").Live()
local S = {}

-- Pictures for the CurseForge page show a night in Dec 2026 and the version in the TOC. The tests keep the mock's own
-- clock and version; only the previews move the clock a year on, and the weekly reset with it.
local YEAR = 365 * 86400
M.now = M.now + YEAR
local reset = C_DateAndTime.GetWeeklyResetStartTime
C_DateAndTime.GetWeeklyResetStartTime = function() return reset() + YEAR end
local toc = io.open("CrownFall/CrownFall.toc")
local version = toc and toc:read("*a"):match("## Version:%s*(%S+)")
if toc then toc:close() end
if version then C_AddOns.GetAddOnMetadata = function(_, key) return key == "Version" and version or nil end end

-- the game's class and quality colours, so names and items show as they will in the game
local CLASS = { WARRIOR = "c69b6d", PALADIN = "f48cba", HUNTER = "aad372", ROGUE = "fff468", PRIEST = "ffffff",
	SHAMAN = "0070dd", MAGE = "3fc7eb", WARLOCK = "8788ee", DRUID = "ff7c0a" }
for token, hex in pairs(CLASS) do
	RAID_CLASS_COLORS[token] = { r = tonumber(hex:sub(1, 2), 16) / 255, g = tonumber(hex:sub(3, 4), 16) / 255,
		b = tonumber(hex:sub(5, 6), 16) / 255, colorStr = "ff" .. hex }
end
local QUALITY = { [0] = "9d9d9d", "ffffff", "1eff00", "0070dd", "a335ee", "ff8000", "e6cc80", "00ccff" }
for q, hex in pairs(QUALITY) do
	ITEM_QUALITY_COLORS[q] = { r = tonumber(hex:sub(1, 2), 16) / 255, g = tonumber(hex:sub(3, 4), 16) / 255,
		b = tonumber(hex:sub(5, 6), 16) / 255, hex = "|cff" .. hex, color = { GenerateHexColorMarkup = function() return "|cff" .. hex end } }
end

local A = { { "Thalos", "Brightward", "PALADIN", 0 }, { "Mirelle", "Dawnmere", "PRIEST", 1 }, { "Kaelith", "Ashveil", "ROGUE" },
	{ "Varra", "Quillfeather", "MAGE" }, { "Fenwick", "Hale", "ROGUE" } }
local B = { { "Corvin", "Ashveil", "WARRIOR", 1 }, { "Hargan", "Tidecaller", "SHAMAN" }, { "Orrin", "Mossbrook", "DRUID" },
	{ "Dace", "Holloway", "SHAMAN" }, { "Lunavel", "Nightbloom", "WARLOCK" } }
-- 35 more invented raiders after A's five, so a scene can fill a raid of 10, 20 or 40 (E.KNOWN_RAIDS' sizes)
do
	local first = { "Sylwen", "Morwick", "Elowen", "Ilsabet", "Garreth", "Isolde", "Hollis", "Brynna", "Caspar",
		"Delphine", "Edric", "Fiora", "Gideon", "Halvard", "Ingrith", "Jorund", "Kestra", "Lorcan", "Maelis", "Nerys",
		"Osric", "Perrin", "Quenna", "Rowell", "Saoirse", "Talin", "Ulwen", "Vesna", "Wystan", "Yselle", "Zorah",
		"Anwen", "Bastian", "Corra", "Dariel" }
	local last = { "Ashgrove", "Penhallow", "Reedwater", "Wrenfield", "Coldbrook", "Larkspur", "Kettleby", "Thornbury",
		"Greymantle", "Stormridge", "Fallowmere", "Tamberlin", "Highcliff", "Duskmoor", "Embervale", "Frostmere",
		"Goldleaf", "Ironbark", "Moonwhisper", "Northgate", "Silverbrook", "Stonehill", "Westvale", "Willowby",
		"Amberly", "Brightwood", "Dunmore", "Everhart", "Foxworth", "Glenholm", "Harrowgate", "Ivywood", "Jessamy",
		"Kingsley", "Lowfield" }
	local classes = { "WARRIOR", "HUNTER", "WARLOCK", "DRUID", "MAGE", "PRIEST", "ROGUE", "PALADIN" }
	for i, f in ipairs(first) do A[#A + 1] = { f, last[i], classes[(i - 1) % #classes + 1] } end
end

-- The raid a scene shows (Shweep, 9 Dec: "raids are 10, 20 and 40 - we need to handle each of those + any
-- waitlists"): 40 in Onyxia's Lair, or 10 or 20 when the scene's name ends in 10 or 20 (S.Run sets S.size). The first
-- of A runs it and the group is A's first S.size. Two of B, who aren't in the raid group, are on the Waitlist, as an
-- officer marks them on Attendance. The 20's boss is Hyjal Summit's own, from Wowhead's tier token guide (10 Dec); the
-- 10's is a stand-in: Barrow Deeps' bosses aren't confirmed here.
local RAIDS = {
	[10] = { name = "Barrow Deeps", id = 9010, boss = "Barrow Warden" },
	[20] = { name = "Hyjal Summit", id = 9020, boss = "Kathris the Haunted" },
	[40] = { name = "Onyxia's Lair", id = 249, boss = "Onyxia" },
}
S.size = 40
local WAIT = { B[4], B[5] }
-- the raid group: A's first n (or S.size), the player among them as the game counts a raid, then any extra
local function raidGroup(n, extra)
	local g = {}
	for i = 1, n or S.size do g[#g + 1] = A[i] end
	for _, m in ipairs(extra or {}) do g[#g + 1] = m end
	return g
end
-- the guild: the raid's A, then B
local function guildRoster()
	local roster = {}
	for i = 1, S.size do roster[#roster + 1] = A[i] end
	for _, m in ipairs(B) do roster[#roster + 1] = m end
	return roster
end

function S.Night(opts)
	opts = opts or {}
	local roster = guildRoster()
	local raid = RAIDS[S.size]
	M.guild = "Example Guild"
	M.me = { "Thalos", "Brightward" }
	M.myClass = "PALADIN"
	M.SetRoster(roster)
	M.SetGroup(raidGroup(S.size - (opts.gap or 0)), true)
	M.instance = { name = raid.name, type = "raid", id = raid.id }
	local _, ns = client.Start()
	local E, Main = ns.Engine, ns.Main
	local G = ns.Guild()
	local names = {}
	for _, m in ipairs(roster) do names[#names + 1] = { name = m[1] .. " " .. m[2], class = m[3] } end
	local set = ns.Record("CreateSet", raid.name, { id = raid.id, name = raid.name }, nil, names, "paste")
	Main.sid = set.set.id
	ns.Raid.Start(set.set.id)
	M.Advance(1)
	local r = ns.Raid.Mine()
	S.ns, S.G, S.raid, S.sid = ns, G, r, set.set.id
	local wait = {}
	for _, m in ipairs(WAIT) do wait[E.PlayerOfChar(G, m[1] .. " " .. m[2])] = "W" end
	ns.Record("SetStatus", r.id, wait)
	M.Advance(0.5)
	if opts.loot ~= false then
		local barb = M.Item(17075, "Vis'kag the Bloodletter", 4, 2, 7, "INVTYPE_WEAPON")
		local cloak = M.Item(17078, "Sapphiron Drape", 4, 4, 1, "INVTYPE_CLOAK")
		local ring = M.Item(18813, "Ring of Binding", 4, 4, 0, "INVTYPE_FINGER")
		M.Fire("ENCOUNTER_END", 1084, raid.boss, 1, S.size, 1, { { creatureID = 10184 } })
		local guid = "Creature-0-1-" .. raid.id .. "-1-10184-0001"
		M.loot = {
			{ link = barb, name = "Vis'kag the Bloodletter", q = 4, guid = guid },
			{ link = cloak, name = "Sapphiron Drape", q = 4, guid = guid },
			{ link = ring, name = "Ring of Binding", q = 4, guid = guid },
		}
		M.Fire("LOOT_OPENED")
		M.Advance(3)
	end
	return ns, G, Main
end

-- Most of the raid has CrownFall: Kaelith says Need (so an Award goes to her), Mirelle and every third one after
-- Fenwick Pass, and the rest, Varra among them, are still deciding. Fenwick and the last raider have no CrownFall.
function S.Call(ns)
	local Main = ns.Main
	Main.Open("lists")
	M.Advance(0.2)
	M.Click(CrownFallMain, "^Call for bids$")
	M.Advance(0.3)
	local call = ns.Sync.call
	M.Item(12940, "Dal'Rend's Sacred Charge", 3, 2, 7, "INVTYPE_WEAPON")
	local function say(m, answer)
		local who = m[1] .. "-" .. m[2]
		ns.Sync:OnComm("CrownFall", "K|" .. call.id, "RAID", who)
		if answer then ns.Sync:OnComm("CrownFall", "A|" .. call.id .. "|" .. answer, "RAID", who) end
	end
	say(A[3], "N|12940|")
	say(A[2], "P||")
	say(A[4])
	for i = 6, S.size - 1 do say(A[i], i % 3 == 0 and "P||" or nil) end
	-- past the few seconds a call waits for copies, so those without CrownFall show as such (decision 189)
	M.Advance(ns.Sync.ACK_WAIT)
	Main.Render()
	return call
end

-- a taller window than the default, to see a whole List and the bid panel at once
local function tall(ns, w, h)
	if CrownFallMain then CrownFallMain:SetSize(w or 980, h or 1040); ns.Main.Render() end
end

local SCENES = {}
SCENES.lists = function()
	local ns = S.Night()
	ns.Main.Open("lists")
	M.Advance(0.2)
	return CrownFallMain
end
SCENES.call = function()
	local ns = S.Night()
	S.Call(ns)
	-- one without CrownFall said Need in raid chat: the Loot Master pressed it, a green Need pill with Take back (166)
	local need = M.Find(CrownFallMain, "^Need$", "Button")[1]
	if need then need:Click(); M.Advance(0.2) end
	if CrownFallNeedOrPass then CrownFallNeedOrPass:Hide() end
	tall(ns)
	return CrownFallMain
end
-- decision 172: the bid panel popped out into a window of its own, during the call; and the Lists, now the whole width
SCENES.popout = function()
	local ns = S.Night()
	S.Call(ns)
	if CrownFallNeedOrPass then CrownFallNeedOrPass:Hide() end
	ns.Main.PopOut(true)
	M.Advance(0.2)
	return CrownFallBids
end
SCENES.popoutlists = function()
	local ns = S.Night()
	ns.Main.PopOut(true)
	ns.Main.Open("lists")
	M.Advance(0.2)
	return CrownFallMain
end
SCENES.needorpass = function()
	local ns = S.Night()
	S.Call(ns)
	return CrownFallNeedOrPass
end
SCENES.attendance = function()
	local ns = S.Night()
	ns.Main.Open("attendance")
	M.Advance(0.2)
	return CrownFallMain
end
SCENES.log = function()
	local ns = S.Night()
	S.Call(ns)
	M.Click(CrownFallNeedOrPass, "^Pass$")
	M.Advance(70)
	ns.Main.Render()
	local b = M.Find(CrownFallMain, "^Award to ", "Button")[1]
	if b then b:Click(); M.Advance(0.5) end
	ns.Main.Open("log")
	M.Advance(0.2)
	tall(ns)
	return CrownFallMain
end
-- Worth a look (decision 168): the night's Award, then a Player moved up by hand
SCENES.logmarks = function()
	local ns = S.Night()
	S.Call(ns)
	M.Click(CrownFallNeedOrPass, "^Pass$")
	M.Advance(70)
	ns.Main.Render()
	local b = M.Find(CrownFallMain, "^Award to ", "Button")[1]
	if b then b:Click(); M.Advance(0.5) end
	local G, E = ns.Guild(), ns.Engine
	local r = ns.Raid.Mine()
	local l = E.SetLists(G, r.set)[1]
	ns.Record("Move", l.id, l.order[#l.order - 1], -6, "Swapped with a missed week")
	M.Advance(0.5)
	ns.Main.Open("log")
	M.Advance(0.2)
	tall(ns)
	return CrownFallMain
end
SCENES.award = function()
	local ns = S.Night()
	S.Call(ns)
	M.Click(CrownFallNeedOrPass, "^Pass$")
	M.Advance(70)
	ns.Main.Render()
	local b = M.Find(CrownFallMain, "^Award to ", "Button")[1]
	if b then b:Click(); M.Advance(0.5) end
	ns.Main.Render()
	M.Advance(0.2)
	tall(ns)
	return CrownFallMain
end
SCENES.looking = function()
	local ns = S.Night({ loot = false })
	ns.Record("CreateSet", "Barrow Deeps", nil, nil, { { name = "Thalos Brightward", class = "PALADIN" }, { name = "Kaelith Ashveil", class = "ROGUE" } }, "paste")
	local g = ns.Guild()
	ns.Main.sid = ns.Engine.SetByName(g, "Barrow Deeps")
	ns.Main.lid = nil
	ns.Main.Open("lists")
	M.Advance(0.2)
	return CrownFallMain
end
SCENES.settings = function()
	local ns = S.Night({ loot = false })
	ns.Main.Open("settings")
	M.Advance(0.2)
	return CrownFallMain
end
-- For the guild with two changes not saved yet: the bar under the sub tabs, the dot on the tab (decision 134)
SCENES.settingsdraft = function()
	local ns = S.Night({ loot = false })
	ns.Main.Open("settings")
	M.Advance(0.2)
	ns.Main.draft.topN = 3
	ns.Main.draft.signoffs = 2
	ns.Main.Render()
	M.Advance(0.2)
	return CrownFallMain
end
-- For the guild scrolled down: the shadow under the sub tabs that stay put
SCENES.settingsscrolled = function()
	local ns = S.Night({ loot = false })
	ns.Main.Open("settings")
	M.Advance(0.2)
	local s = CrownFallMain.left.scroll
	s:GetScript("OnMouseWheel")(s, -3)
	M.Advance(0.2)
	return CrownFallMain
end
-- For the guild in a tall window, down to Loot and bids: the lowest quality for the loot queue
SCENES.settingstall = function()
	local ns = S.Night({ loot = false })
	ns.Main.Open("settings")
	M.Advance(0.2)
	tall(ns, 980, 1500)
	return CrownFallMain
end
-- Settings, For you in a tall window: the call sound (decision 150) and Size (decision 153)
SCENES.settingsyou = function()
	local ns = S.Night({ loot = false })
	ns.Main.Open("settings", "you")
	M.Advance(0.2)
	tall(ns, 980, 1500)
	return CrownFallMain
end
-- Settings, Items: the LC items and the Always or Never list, one rule from another officer
SCENES.items = function()
	local ns, G = S.Night({ loot = false })
	local E = ns.Engine
	M.Item(17075, "Vis'kag the Bloodletter", 4, 2, 7, "INVTYPE_WEAPON")
	local cloak = M.Item(17078, "Sapphiron Drape", 4, 4, 1, "INVTYPE_CLOAK")
	local pearl = M.Item(5498, "Small Lustrous Pearl", 2, 7, 0, "")
	local claw = M.Item(5200, "Impaling Harpoon", 3, 2, 6, "INVTYPE_2HWEAPON")
	ns.Main.SetLootRule({ id = 5498, link = pearl, name = "Small Lustrous Pearl" }, "always")
	ns.Main.SetLootRule({ id = 17078, link = cloak, name = "Sapphiron Drape" }, "never")
	local mirelle = { me = "Mirelle Dawnmere", now = M.now, rank = 1, anchor = G.anchor }
	E.SetLootRule(G, mirelle, { id = 5200, link = claw, name = "Impaling Harpoon" }, "always")
	ns.Main.Open("settings", "lc")
	M.Advance(0.2)
	tall(ns)
	return CrownFallMain
end
-- The same page with Items with their own List (decision 210), and an item's ID typed in the box
SCENES.itemlists = function()
	local ns = S.Night({ loot = false })
	M.Item(18422, "Head of Onyxia", 4, 12, 0, "")
	M.Item(17075, "Vis'kag the Bloodletter", 4, 2, 7, "INVTYPE_WEAPON")
	M.Item(17078, "Sapphiron Drape", 4, 4, 1, "INVTYPE_CLOAK")
	ns.Main.SetItemList({ id = 18422, name = "Head of Onyxia" }, "Armor")
	ns.Main.SetItemList({ id = 17078, name = "Sapphiron Drape" }, "Tier")
	ns.Main.itemText = "17075"
	ns.Main.Open("settings", "lc")
	M.Advance(0.2)
	tall(ns)
	return CrownFallMain
end
-- Lists during a Raid with boss loot and trash loot, and the group's loot threshold above the guild's quality
SCENES.trash = function()
	M.threshold = 4
	local ns = S.Night()
	M.Advance(90)
	local pearl = M.Item(5498, "Small Lustrous Pearl", 2, 7, 0, "")
	ns.Main.SetLootRule({ id = 5498, link = pearl, name = "Small Lustrous Pearl" }, "always")
	local harpoon = M.Item(5200, "Impaling Harpoon", 3, 2, 6, "INVTYPE_2HWEAPON")
	M.loot = { { link = harpoon, name = "Impaling Harpoon", q = 3, guid = "Creature-0-1-36-1-1732-0007" },
		{ link = pearl, name = "Small Lustrous Pearl", q = 2, guid = "Creature-0-1-36-1-1732-0007" } }
	M.Fire("LOOT_OPENED")
	M.Advance(3)
	ns.Main.Open("lists")
	M.Advance(0.2)
	tall(ns)
	M.threshold = nil
	return CrownFallMain
end
-- The Filter menu with no Raid and no item picked: the reasons its boxes can't be ticked
SCENES.filtermenu = function()
	local ns = S.Night({ loot = false })
	ns.Raid.End(ns.Raid.Mine().id, "end")
	M.Advance(1)
	ns.Main.Open("lists")
	M.Advance(0.2)
	M.Click(CrownFallMain, "^Filter")
	M.Advance(0.2)
	return CrownFallMenu
end
-- Settings when another officer changed things: a New tag, a clash, a change waiting for the Raid, Officers' copies
SCENES.settingssync = function()
	local ns, G = S.Night({ loot = false })
	local E, C = ns.Engine, ns.Codec
	local BG = E.NewGuild()
	BG.anchor = G.anchor
	E.Rebuild(BG, M.now)
	local function mirelle() return { me = "Mirelle Dawnmere", now = M.now, rank = 1, anchor = G.anchor } end
	local function send(list) ns.Sync:OnComm("CrownFall", "E|-|" .. C.PackEntries(list), "GUILD", "Mirelle-Dawnmere"); M.Advance(0.5) end
	M.Advance(60)
	-- Mirelle's copy hasn't heard of the Raid yet: this change waits for it to end
	send({ E.ChangeSetting(BG, mirelle(), "answerTime", 120) })
	M.Advance(20)
	send({ E.ChangeSetting(BG, mirelle(), "guestWeeks", 4) })
	ns.Record("ChangeSetting", "topN", 6)
	M.Advance(20)
	send({ E.ChangeSetting(BG, mirelle(), "topN", 4) })
	M.Advance(20)
	for _, e in ipairs(G.log) do if not BG.byId[e.id] then E.Add(BG, e, M.now) end end
	local last = BG.log[#BG.log]
	ns.Sync:OnComm("CrownFall", C.Pack("H", ns.VERSION, #BG.log, last.t, table.concat(E.Heads(BG, 8), ","), ""), "GUILD", "Mirelle-Dawnmere")
	ns.Main.Open("settings", "guild")
	M.Advance(0.2)
	tall(ns)
	return CrownFallMain
end
-- Officers' copies with 24 officers (decision 180): two behind, one with a different newest change, one ahead, and 20
-- the same, folded into one line of names that shows 10 and "+10 more"
SCENES.officerscopies = function()
	local ns, G = S.Night({ loot = false })
	local E, Sync = ns.Engine, ns.Sync
	-- decision 181: three of them have alts, which say hello too; two expandables are open
	ns.Record("Link", E.PlayerOfChar(G, A[6][1] .. " " .. A[6][2]), "Sylwenna " .. A[6][2], "WARRIOR")
	ns.Record("Link", E.PlayerOfChar(G, A[10][1] .. " " .. A[10][2]), "Garrow " .. A[10][2], "WARRIOR")
	ns.Record("Link", E.PlayerOfChar(G, A[11][1] .. " " .. A[11][2]), "Isola " .. A[11][2], "WARRIOR")
	M.Advance(1)
	local last = G.log[#G.log]
	local top = E.Heads(G, 1)[1]
	for k in pairs(Sync.copies) do Sync.copies[k] = nil end
	for i = 6, 29 do
		local who = A[i]
		local name = who[1] .. " " .. who[2]
		local c = { name = name, n = #G.log, lastT = last.t, top = top, at = M.now - (30 - i) * 60 }
		if i == 6 or i == 7 then c.lastT, c.n = last.t - 300, #G.log - 2
		elseif i == 8 then c.top = "elsewhere"
		elseif i == 9 then c.lastT, c.n = last.t + 60, #G.log + 1 end
		Sync.copies[E.Key(name)] = c
	end
	local alts = { { "Sylwenna " .. A[6][2], 40 }, { "Garrow " .. A[10][2], 50 }, { "Isola " .. A[11][2], 55 } }
	for _, a in ipairs(alts) do
		Sync.copies[E.Key(a[1])] = { name = a[1], n = #G.log, lastT = last.t, top = top, at = M.now - a[2] * 60 }
	end
	ns.Main.altsOpen = { [E.PlayerOfChar(G, A[6][1] .. " " .. A[6][2])] = true, same = true }
	ns.Main.Open("settings", "guild")
	M.Advance(0.2)
	tall(ns, 980, 1500)
	return CrownFallMain
end
-- Alts from guild notes: Attendance offers Link to the note's main; New List Set from ranks starts the alt unticked
local function altNotes()
	local ns = S.Night({ loot = false })
	M.roster[#M.roster + 1] = { name = "Brisa Ashveil", class = "DRUID", rank = 2, note = "Alt of Kaelith" }
	M.SetGroup(raidGroup(S.size - 1, { { "Brisa", "Ashveil", "DRUID" } }), true)
	ns.ReadRoster()
	M.Fire("GROUP_ROSTER_UPDATE")
	M.Advance(1)
	return ns
end
SCENES.altnotes = function()
	local ns = altNotes()
	ns.Main.Open("attendance")
	M.Advance(0.2)
	return CrownFallMain
end
SCENES.altpick = function()
	local ns = altNotes()
	ns.Main.Open("newset")
	ns.Main.ns.name = "Shadowfang Keep"
	ns.Main.ns.how = "guild"
	ns.Main.ns.ranks[2] = true
	ns.Main.Render()
	M.Advance(0.2)
	tall(ns)
	return CrownFallMain
end
SCENES.sets = function()
	local ns = S.Night({ loot = false })
	ns.Record("CreateSet", "Barrow Deeps", nil, nil, { { name = "Thalos Brightward", class = "PALADIN" }, { name = "Kaelith Ashveil", class = "ROGUE" } }, "paste")
	ns.Main.Open("sets")
	M.Advance(0.2)
	return CrownFallMain
end
SCENES.newset = function()
	local ns = S.Night({ loot = false })
	ns.Main.Open("newset")
	ns.Main.ns.name = "Shadowfang Keep"
	ns.Main.ns.how = "paste"
	ns.Main.ns.text = "Thalos Brightward\nKaelith Ashveil\nMirelle Dawnmere\nNew Person\nKaelith"
	ns.Main.Render()
	M.Advance(0.2)
	return CrownFallMain
end
-- New List Set's Raid menu outside any instance (decision 136): Forever's raids by name, a line, Test in a dungeon...
SCENES.raidpick = function()
	local ns = S.Night({ loot = false })
	ns.Raid.End(ns.Raid.Mine().id, "end")
	M.instance = nil
	M.Advance(1)
	ns.Main.Open("newset")
	ns.Main.ns.name = "Hyjal group"
	ns.Main.ns.how = "paste"
	ns.Main.Render()
	M.Advance(0.2)
	M.Click(CrownFallMain, "^Pick a raid$")
	M.Advance(0.2)
	return CrownFallMenu
end
SCENES.raidpage = function()
	local ns = S.Night({ loot = false })
	ns.Raid.End(ns.Raid.Mine().id, "end")
	M.instance = nil
	M.Advance(1)
	ns.Main.Open("newset")
	ns.Main.ns.name = ""
	ns.Main.ns.how = "paste"
	ns.Main.ns.inst = { name = "Hyjal Summit" }
	ns.Main.Render()
	M.Advance(0.2)
	return CrownFallMain
end
SCENES.empty = function()
	M.guild = "Example Guild"
	M.SetRoster(guildRoster())
	local _, ns = client.Start()
	ns.Main.Open("lists")
	M.Advance(0.2)
	return CrownFallMain
end
SCENES.mini = function()
	local ns = S.Night()
	S.Call(ns)
	ns.Main.Minimize()
	M.Advance(0.2)
	return CrownFallMiniPanel
end

-- The mini panel's bell with something waiting: someone joined the raid group
-- New List: its name, how it starts, and the kinds of items it's for (decision 108), Rings and Trinkets ticked
SCENES.newlist = function()
	local ns = S.Night({ loot = false })
	ns.Raid.End(ns.Raid.Mine().id, "end")
	M.Advance(1)
	ns.Main.Open("lists")
	M.Advance(0.2)
	M.Click(CrownFallMain, "^New List$")
	CrownFallDialog.fields[1]:Type("Jewelry")
	for _, c in ipairs(CrownFallDialog.checks) do
		local t = c.label.text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
		if t:find("^Rings") or t:find("^Trinkets") then c:Click() end
	end
	return CrownFallDialog
end
-- Settings > Items, scrolled to Kinds of items, with Rings and Trinkets on Jewelry
SCENES.kinds = function()
	local ns, G = S.Night({ loot = false })
	ns.Raid.End(ns.Raid.Mine().id, "end")
	M.Advance(1)
	local sid = ns.Main.Set()
	ns.Record("CreateList", sid, "Jewelry")
	ns.Record("SetKinds", "Jewelry", { "ring", "trinket" }, { ring = "Armor", trinket = "Armor" })
	ns.Main.Open("settings", "lc")
	M.Advance(0.2)
	local s = CrownFallMain.left.scroll
	s:GetScript("OnMouseWheel")(s, -40)
	M.Advance(0.2)
	return CrownFallMain
end
SCENES.minibell = function()
	local ns = S.Night({ loot = false, gap = 2 })
	M.SetGroup(raidGroup(S.size - 2, { B[1], B[2] }), true)
	M.Fire("GROUP_ROSTER_UPDATE")
	M.Advance(1)
	ns.Main.Minimize()
	M.Advance(0.2)
	return CrownFallMiniPanel
end

-- A raider's view: the Loot Master's entries arrive over the guild channel, then a call for an item
local function raider(item, watch)
	item = item or { id = 17075, name = "Vis'kag the Bloodletter", q = 4, class = 2, sub = 7, loc = "INVTYPE_WEAPON", list = "Weapon" }
	M.guild = "Example Guild"
	M.me, M.myClass, M.rank = { "Varra", "Quillfeather" }, "MAGE", 2
	local roster = guildRoster()
	local raid = RAIDS[S.size]
	M.SetRoster(roster)
	M.SetGroup(raidGroup(), true)
	M.instance = { name = raid.name, type = "raid", id = raid.id }
	local _, ns = client.Start()
	if watch then ns.you.watch = true; S.ns = ns end
	local E, C = ns.Engine, ns.Codec
	local G = ns.Guild()
	local BG = E.NewGuild()
	BG.anchor = G.anchor
	E.Rebuild(BG, M.now)
	local function lm() return { me = "Thalos Brightward", now = M.now, rank = 0, anchor = G.anchor } end
	local names = {}
	for _, m in ipairs(roster) do names[#names + 1] = { name = m[1] .. " " .. m[2], class = m[3] } end
	local set = E.CreateSet(BG, lm(), raid.name, { id = raid.id, name = raid.name }, nil, names, "paste")
	local start = E.StartRaid(BG, lm(), set.set.id, { id = raid.id, name = raid.name })
	local st = {}
	for _, m in ipairs(raidGroup()) do st[E.PlayerOfChar(BG, m[1] .. " " .. m[2])] = "P" end
	for _, m in ipairs(WAIT) do st[E.PlayerOfChar(BG, m[1] .. " " .. m[2])] = "W" end
	E.SetStatus(BG, lm(), start.raid, st)
	M.Item(17075, "Vis'kag the Bloodletter", 4, 2, 7, "INVTYPE_WEAPON")
	E.AddLoot(BG, lm(), start.raid, { name = raid.boss }, { { id = item.id, name = item.name, q = item.q, class = item.class, sub = item.sub, loc = item.loc, classes = item.classes } })
	M.sent = {}
	ns.Sync:SendCommMessage("CrownFall", "E|-|" .. C.PackEntries(BG.log), "GUILD")
	M.Advance(10)
	local pieces = M.sent
	M.sent = {}
	for _, x in ipairs(pieces) do M.Fire("CHAT_MSG_ADDON", x.prefix, x.text, "GUILD", "Thalos-Brightward") end
	M.Advance(1)
	ns.Sync:OnComm("CrownFall", C.Call("c1", start.raid, item.id, item.list, 60) .. "|", "RAID", "Thalos-Brightward")
	M.Advance(0.3)
	return ns
end
-- a tier token: the raider's place among the classes that can use it (decision 211)
local function tokenRaider()
	M.Item(99103, "Warden Helm", 4, 15, 0, "", "Hunter, Mage, Druid")
	return raider({ id = 99103, name = "Warden Helm", q = 4, class = 15, sub = 0, loc = "", list = "Tier",
		classes = { HUNTER = true, MAGE = true, DRUID = true } })
end
SCENES.tokennp = function()
	tokenRaider()
	return CrownFallNeedOrPass
end
SCENES.token = function()
	local ns = tokenRaider()
	if CrownFallNeedOrPass then CrownFallNeedOrPass:Hide() end
	ns.Main.Open("lists")
	M.Advance(0.2)
	return CrownFallMain
end
SCENES.raider = function()
	local ns = raider()
	if CrownFallNeedOrPass then CrownFallNeedOrPass:Hide() end
	ns.Main.Open("lists")
	M.Advance(0.2)
	return CrownFallMain
end
SCENES.raidernp = function()
	raider()
	return CrownFallNeedOrPass
end
SCENES.raidermini = function()
	local ns = raider()
	CrownFallNeedOrPass.close:Click()
	ns.Main.Minimize()
	M.Advance(0.3)
	return CrownFallMiniPanel
end

-- A fight paused the call near its end (decision 157): the Loot Master's call box, and a raider's windows
local function fightNearEnd(ns)
	local call = ns.Sync.call
	call.deadline = GetTime() + 4
	M.combat = true
	M.Fire("PLAYER_REGEN_DISABLED")
	M.Advance(0.5)
	M.combat = false
	M.Fire("PLAYER_REGEN_ENABLED")
	M.Advance(0.3)
end
SCENES.afterfight = function()
	local ns = S.Night()
	S.Call(ns)
	fightNearEnd(ns)
	if CrownFallNeedOrPass then CrownFallNeedOrPass:Hide() end
	tall(ns)
	return CrownFallMain
end
SCENES.afterfightnp = function()
	local ns = raider()
	ns.Sync:OnComm("CrownFall", "U|c1|10|1", "RAID", "Thalos-Brightward")
	M.Advance(0.3)
	return CrownFallNeedOrPass
end
SCENES.afterfightmini = function()
	local ns = raider()
	ns.Sync:OnComm("CrownFall", "U|c1|10|1", "RAID", "Thalos-Brightward")
	M.Advance(0.3)
	CrownFallNeedOrPass.close:Click()
	ns.Main.Minimize()
	M.Advance(0.3)
	return CrownFallMiniPanel
end
-- Held for raiders still in a fight (decision 158): the Loot Master's call box, and a raider's Need or Pass
SCENES.holdcall = function()
	local ns = S.Night()
	local call = S.Call(ns)
	-- Varra has CrownFall and hasn't answered; she's still fighting
	for unit, m in pairs(M.group) do
		if m.first == "Varra" then
			ns.Sync:OnComm("CrownFall", "K|" .. call.id, "RAID", "Varra-Quillfeather")
			m.combat = true
		end
	end
	M.Advance(0.5)
	if CrownFallNeedOrPass then CrownFallNeedOrPass:Hide() end
	tall(ns)
	return CrownFallMain
end
SCENES.holdnp = function()
	local ns = raider()
	ns.Sync:OnComm("CrownFall", "W|c1|2|Kaelith Ashveil,Mirelle Dawnmere", "RAID", "Thalos-Brightward")
	M.Advance(0.3)
	return CrownFallNeedOrPass
end
SCENES.settingsfight = function()
	local ns = S.Night()
	ns.Main.Open("settings", "guild")
	M.Advance(0.2)
	tall(ns, 980, 1400)
	return CrownFallMain
end

-- Long words (self-audit C12 to C14): a long item name over the red armor line, a long name with tags in the List, and
-- a 12-hour clock in Latest winners
SCENES.longnp = function()
	M.myClass = "PALADIN"
	local ns = S.Night({ loot = false })
	local robe = M.Item(7001, "Robes of the Drowned King's Forgotten Archmage", 4, 4, 1, "INVTYPE_CHEST")
	M.Fire("ENCOUNTER_END", 1084, RAIDS[S.size].boss, 1, S.size, 1, { { creatureID = 10184 } })
	M.loot = { { link = robe, name = "Robes of the Drowned King's Forgotten Archmage", q = 4,
		guid = "Creature-0-1-" .. RAIDS[S.size].id .. "-1-10184-0001" } }
	M.Fire("LOOT_OPENED")
	M.Advance(3)
	S.Call(ns)
	return CrownFallNeedOrPass
end
SCENES.longnames = function()
	local keep = A[4]
	A[4] = { "Bartholomewyn", "Thistledownbrook", "PRIEST" }
	local ns = S.Night()
	A[4] = keep
	ns.Record("ChangeSetting", "missedOn", true)
	local g = ns.Guild()
	ns.Engine.PlayerOfChar(g, "Bartholomewyn Thistledownbrook")
	S.Call(ns)
	ns.Sync:OnComm("CrownFall", "K|" .. ns.Sync.call.id, "RAID", "Bartholomewyn-Thistledownbrook")
	ns.Sync:OnComm("CrownFall", "A|" .. ns.Sync.call.id .. "|N||", "RAID", "Bartholomewyn-Thistledownbrook")
	M.Advance(0.2)
	if CrownFallNeedOrPass then CrownFallNeedOrPass:Hide() end
	ns.Main.Open("lists")
	M.Advance(0.2)
	CrownFallMain:SetSize(780, 480)
	ns.Main.Render()
	return CrownFallMain
end
SCENES.winners12 = function()
	local ns = raider()
	C_CVar.GetCVarBool = function() return false end
	local E, C = ns.Engine, ns.Codec
	local g = ns.Guild()
	local r = ns.Raid.Current()
	local up = E.UpNow(g, r.id)
	local lm = { me = "Thalos Brightward", now = M.now, rank = 0, anchor = g.anchor }
	local BG = E.NewGuild()
	BG.anchor = g.anchor
	for _, e in ipairs(g.log) do E.Add(BG, e, M.now) end
	E.Rebuild(BG, M.now)
	local kae = E.PlayerOfChar(BG, "Kaelith Ashveil")
	local award = E.Award(BG, lm, r.id, up.key, E.ListByName(BG, r.set, "Weapon"), kae, { kae }, nil)
	ns.Sync:OnComm("CrownFall", "E|-|" .. C.PackEntries({ award }), "GUILD", "Thalos-Brightward")
	M.Advance(1)
	if CrownFallNeedOrPass then CrownFallNeedOrPass:Hide() end
	ns.Main.Open("lists")
	M.Advance(0.2)
	CrownFallMain:SetSize(940, 900)
	ns.Main.Render()
	return CrownFallMain
end

-- decision 182: an Award's answers opened in the Log, with each Need's Position just before it
SCENES.logneeds = function()
	local ns = S.Night()
	S.Call(ns)
	M.Click(CrownFallNeedOrPass, "^Pass$")
	M.Advance(70)
	ns.Main.Render()
	local b = M.Find(CrownFallMain, "^Award to ", "Button")[1]
	if b then b:Click(); M.Advance(0.5) end
	ns.Main.Open("log")
	M.Advance(0.2)
	local link = M.Find(CrownFallMain, "said Need$", "Button")[1]
	if link then link:Click(); M.Advance(0.2) end
	tall(ns)
	return CrownFallMain
end
-- decision 191: the Waitlist in a section of its own under everyone else, in a raid of 10
SCENES.waitlist = function()
	S.size = 10
	local ns = S.Night({ loot = false })
	ns.you.ourRaid = true
	ns.Main.Open("lists")
	M.Advance(0.2)
	return CrownFallMain
end
-- decision 189: nobody in the group can use the item; everyone passes by themselves and the Loot Master decides
SCENES.nobodycall = function()
	local ns = S.Night({ loot = false })
	ns.Raid.AddByHand(M.Item(99012, "Earthshaker Charm", 4, 4, 0, "INVTYPE_TRINKET", "Shaman"))
	M.Advance(0.5)
	ns.Main.Open("lists")
	M.Advance(0.2)
	M.Click(CrownFallMain, "^Call for bids$")
	M.Advance(0.3)
	local call = ns.Sync.call
	-- most copies pass by themselves; a few don't have CrownFall
	for i = 2, S.size - 4 do
		local who = A[i][1] .. "-" .. A[i][2]
		ns.Sync:OnComm("CrownFall", "K|" .. call.id, "RAID", who)
		ns.Sync:OnComm("CrownFall", "A|" .. call.id .. "|P||cant", "RAID", who)
	end
	M.Advance(ns.Sync.ACK_WAIT)
	ns.Main.Render()
	tall(ns)
	return CrownFallMain
end
-- decision 197: the Log page when something waits for an officer: entries, and a guild's erase on its own
local function toCheck(how)
	-- for the erase, Mirelle is the guild master and Thalos an officer: nobody's copy is asked about its own erase
	local mine, theirs = A[1][4], A[2][4]
	if how == "erase" then A[1][4], A[2][4], M.rank = 1, 0, 1 end
	local ns = S.Night({ loot = false })
	A[1][4], A[2][4] = mine, theirs
	local E, C, Sync, G = ns.Engine, ns.Codec, ns.Sync, S.G
	local officers = { A[2][1] .. " " .. A[2][2], B[1][1] .. " " .. B[1][2] }
	if how == "erase" then ns.Raid.End(S.raid.id); M.Advance(1) end
	local X = E.NewGuild()
	X.anchor = G.anchor
	for i, e in ipairs(G.log) do X.log[i] = C.UnpackEntries(C.PackEntries({ e }))[1] end
	E.Rebuild(X, M.now)
	local function ctx(who, rank) return { me = who, now = ns.Now(), rank = rank, anchor = G.anchor } end
	local list = {}
	if how == "erase" then
		assert(E.ChangeSetting(X, ctx(officers[1], 0), "signoffs", 2))
		local ask = assert(E.AskStartOver(X, ctx(officers[1], 0), ns.guildName))
		list[1] = assert(E.SignAsk(X, ctx(officers[2], 1), ask.id))
	else
		local lid = X.listSets[S.sid].lists[1]
		for i = 1, 11 do
			M.Advance(2)
			list[i] = assert(E.Move(X, ctx(officers[1 + i % 2], 1), lid, X.lists[lid].order[5 + i], -2, "a swap both agreed to"))
		end
	end
	-- a raider's copy brings them, with nobody else on
	Sync:OnComm("CrownFall", "E|-|" .. C.PackEntries(list), "GUILD", A[30][1] .. " " .. A[30][2])
	for _ = 1, 24 do M.Advance(5) end
	ns.Main.Open("log")
	M.Advance(0.2)
	return ns
end
SCENES.tocheck = function() toCheck(); return CrownFallMain end
SCENES.erasecheck = function() toCheck("erase"); return CrownFallMain end
SCENES.eraseconfirm = function()
	toCheck("erase")
	M.Click(CrownFallMain, "^Accept the erase$")
	M.Advance(0.3)
	return CrownFallMain
end

S.SCENES = SCENES
-- the scenes that also come as a raid of 10 and of 20: "call10", "attendance20"
local SIZED = { "lists", "call", "needorpass", "attendance", "log", "award", "mini", "minibell", "raider", "raidernp",
	"raidermini", "holdcall", "afterfight", "altnotes" }
function S.Names()
	local out = {}
	for k in pairs(SCENES) do out[#out + 1] = k end
	for _, k in ipairs(SIZED) do out[#out + 1] = k .. "10"; out[#out + 1] = k .. "20" end
	table.sort(out)
	return out
end
function S.Run(name)
	local base, n = tostring(name):match("^(%a+)(%d%d)$")
	if base and SCENES[base] and RAIDS[tonumber(n)] then S.size, name = tonumber(n), base end
	local fn = SCENES[name]
	if not fn then error("no scene " .. tostring(name)) end
	local root = fn()
	return root
end
-- ---------------------------------------------------------------- 0.6.0 (decisions 212 to 218)
-- The window with room under it for a menu that hangs past its edge
local function below(win, extra)
	local f = CreateFrame("Frame", nil, UIParent)
	f:SetPoint("TOPLEFT", win, "TOPLEFT", 0, 0)
	f:SetSize(win:GetWidth(), win:GetHeight() + extra)
	return f
end
local function tenWithOffspec(opts)
	S.size = 10
	local ns = S.Night(opts)
	ns.Record("CreateList", ns.Main.Set(), "Off-spec")
	return ns
end
local function afterTheRaid()
	local ns = tenWithOffspec({ loot = false })
	ns.Raid.End(ns.Raid.Mine().id, "end")
	M.instance = nil
	M.Advance(1)
	return ns
end
local function size(ns, w, h) CrownFallMain:SetSize(w, h); ns.Main.Render(); M.Advance(0.2); return CrownFallMain end
SCENES.combat = function()
	local ns = tenWithOffspec()
	ns.Main.Open("lists"); M.Advance(0.2)
	CrownFallMain:Hide()
	M.combat = true; M.Fire("PLAYER_REGEN_DISABLED"); M.Advance(0.2)
	ns.Main.Open("lists"); M.Advance(0.2)
	return CrownFallMain
end
SCENES.raidmenu = function()
	local ns = S.Night({ loot = false })
	ns.Raid.End(ns.Raid.Mine().id, "end"); M.instance = nil; M.Advance(1)
	ns.Main.Open("newset"); M.Advance(0.2)
	M.Click(CrownFallMain, "^Pick a raid$"); M.Click(CrownFallMenu, "^All raids$"); M.Advance(0.2)
	M.Click(CrownFallMain, "^All raids$"); M.Advance(0.2)
	return CrownFallMain
end
SCENES.changeraid = function()
	local ns = afterTheRaid()
	ns.Main.Open("sets"); M.Advance(0.2)
	size(ns, 940, 560)
	M.Click(CrownFallMain, "^Change raid$"); M.Advance(0.2)
	return CrownFallMain
end
local function nobodyNeeded(w, h)
	local ns = tenWithOffspec()
	ns.Main.Open("lists"); M.Advance(0.2)
	M.Click(CrownFallMain, "^Call for bids$"); M.Advance(0.3)
	local call = ns.Sync.call
	for i = 2, 9 do
		ns.Sync:OnComm("CrownFall", "K|" .. call.id, "RAID", A[i][1] .. "-" .. A[i][2])
		ns.Sync:OnComm("CrownFall", "A|" .. call.id .. "|P||", "RAID", A[i][1] .. "-" .. A[i][2])
	end
	M.Advance(ns.Sync.ACK_WAIT)
	ns.Sync.Answer("P"); M.Advance(0.5)
	if ns.Sync.call.open then ns.Sync.Close("now"); M.Advance(0.5) end
	if CrownFallNeedOrPass then CrownFallNeedOrPass:Hide() end
	size(ns, w, h)
	return ns
end
SCENES.callon = function()
	nobodyNeeded(980, 900)
	M.Click(CrownFallMain, "^Call on another List$"); M.Advance(0.2)
	return CrownFallMain
end
SCENES.callonpop = function()
	local ns = nobodyNeeded(980, 900)
	ns.Main.PopOut(true); M.Advance(0.2)
	CrownFallBids:SetHeight(760); ns.Main.RenderPop(); M.Advance(0.2)
	return CrownFallBids
end
SCENES.held = function()
	local ns = tenWithOffspec()
	M.restricted.Chat = true
	ns.Main.Open("lists"); size(ns, 980, 720)
	M.Click(CrownFallMain, "^Post loot$"); M.Advance(0.2)
	return CrownFallMain
end
SCENES.smallest = function()
	local ns = tenWithOffspec()
	ns.Main.Open("lists")
	return size(ns, 780, 480)
end
SCENES.editlist = function()
	local ns = afterTheRaid()
	local g, sid = ns.Guild(), ns.Main.Set()
	ns.Record("DeleteList", ns.Engine.ListByName(g, sid, "Tier"))
	ns.Main.lid = ns.Engine.ListByName(g, sid, "Off-spec")
	ns.Main.Open("lists"); M.Advance(0.2)
	M.Click(CrownFallMain, "^Edit List$"); M.Advance(0.2)
	return below(CrownFallMain, 190)
end
SCENES.renamelist = function() SCENES.editlist(); M.Click(CrownFallMenu, "^Rename"); M.Advance(0.2); return CrownFallDialog end
SCENES.deletelist = function() SCENES.editlist(); M.Click(CrownFallMenu, "^Delete%.%.%.$"); M.Advance(0.2); return CrownFallDialog end
SCENES.newlist = function()
	afterTheRaid().Main.Open("lists"); M.Advance(0.2)
	M.Click(CrownFallMain, "^New List$")
	CrownFallDialog.fields[1]:Type("Off-spec")
	return CrownFallDialog
end
local function watching(item)
	S.size = 10
	return raider(item, true)
end
SCENES.watch = function()
	M.Item(17193, "Sulfuron Hammer", 4, 2, 5, "INVTYPE_2HWEAPON")
	local ns = watching({ id = 17193, name = "Sulfuron Hammer", q = 4, class = 2, sub = 5, loc = "INVTYPE_2HWEAPON", list = "Weapon" })
	for _, i in ipairs({ 3, 5, 6, 8 }) do ns.Sync:OnComm("CrownFall", "A|c1|" .. ((i == 3 or i == 6) and "N" or "P") .. "||", "RAID", A[i][1] .. "-" .. A[i][2]) end
	M.Advance(14)
	return CrownFallNeedOrPass
end
SCENES.watchanswered = function()
	local ns = watching()
	ns.Sync.Answer("N"); M.Advance(0.3)
	return CrownFallNeedOrPass
end
SCENES.watchended = function()
	SCENES.watch()
	S.ns.Sync:OnComm("CrownFall", "X|c1|time", "RAID", "Thalos-Brightward"); M.Advance(0.3)
	return CrownFallNeedOrPass
end
SCENES.player = function()
	local ns = tenWithOffspec({ loot = false })
	ns.Main.Open("settings", "you"); M.Advance(0.2)
	return size(ns, 980, 1060)
end

-- ---------------------------------------------------------------- 0.6.1 (decision 219)
-- An alt who's on the Lists as their own Player, linked to their main through the main's Characters window
local function linking(second)
	local ns = afterTheRaid()
	local g, E = ns.Guild(), ns.Engine
	-- Corvin Ashveil is Kaelith Ashveil's alt; on the second List Set only the alt has spots
	if second then
		local names = {}
		for _, m in ipairs({ A[2], B[1], A[4], A[5] }) do names[#names + 1] = { name = m[1] .. " " .. m[2], class = m[3] } end
		ns.Record("CreateSet", "Hyjal Summit", { id = 9020, name = "Hyjal Summit" }, nil, names, "paste")
	end
	ns.Main.Open("lists"); M.Advance(0.2)
	ns.Main.Characters(g, E.PlayerOfChar(g, "Kaelith Ashveil")); M.Advance(0.2)
	CrownFallDialog.fields[1]:Type("Corvin Ashveil")
	M.Click(CrownFallDialog, "^Link$"); M.Advance(0.2)
	return ns
end
SCENES.linkask = function() linking(); return CrownFallDialog end
SCENES.linkasktwo = function() linking(true); return CrownFallDialog end
SCENES.linklog = function()
	local ns = linking()
	M.Click(CrownFallDialog, "^Link and remove spots$"); M.Advance(0.2)
	ns.Main.Open("log"); M.Advance(0.2)
	return size(ns, 980, 620)
end
SCENES.linklogtwo = function()
	local ns = linking(true)
	M.Click(CrownFallDialog, "^Link and remove spots$"); M.Advance(0.2)
	ns.Main.Open("log"); M.Advance(0.2)
	return size(ns, 780, 480)
end
SCENES.linkundo = function() SCENES.linklog(); M.Click(CrownFallMain, "^Undo$"); M.Advance(0.2); return CrownFallDialog end

-- ---------------------------------------------------------------- raid teams (decision 220)
-- Two teams of a guild on Barrow Deeps, ten on the first and ten on the second: Thalos is on both, and Kaelith Ashveil
-- brings their alt, Corvin Ashveil, to the second. Team 2's List Set was made with everyone on it before there were
-- teams. night: team 2's Raid is on, with Fenwick Hale from team 1 helping out.
local function teams(night)
	S.size = 20
	local ns = S.Night({ loot = false })
	local g, E, Main = ns.Guild(), ns.Engine, ns.Main
	ns.Raid.End(ns.Raid.Mine().id, "end")
	ns.Record("DeleteSet", S.sid)
	local function who(list)
		local t = {}
		for _, m in ipairs(list) do t[#t + 1] = { name = m[1] .. " " .. m[2], class = m[3] } end
		return t
	end
	local first, order, second = {}, {}, { A[1], B[1] }
	for i = 1, 10 do first[i] = A[i] end
	for _, i in ipairs({ 14, 3, 6, 18, 1, 11, 9, 15, 5, 12, 2, 17, 13, 8, 19, 10, 16, 4, 7, 20 }) do order[#order + 1] = A[i] end
	for i = 11, 18 do second[#second + 1] = A[i] end
	assert(ns.Record("Link", E.PlayerOfChar(g, "Kaelith Ashveil"), "Corvin Ashveil", "WARRIOR", true))
	local inst = { id = 9010, name = "Barrow Deeps" }
	local function set(name, list, team, members)
		M.Advance(2)
		local s = assert(ns.Record("CreateSet", name, inst, nil, who(list), "paste")).set.id
		local t = assert(ns.Record("SaveTeam", nil, team, who(members), {})).team
		assert(ns.Record("AssignTeam", s, t))
		return s, t
	end
	local s1, t1 = set("Barrow Deeps, team 1", first, "Raid team 1", first)
	local s2, t2 = set("Barrow Deeps, team 2", order, "Raid team 2", second)
	M.instance = nil
	if night then
		M.instance = { name = "Barrow Deeps", type = "raid", id = 9010 }
		local grp = { A[1], B[1], A[5] }
		for _, i in ipairs({ 11, 12, 13, 14, 15, 17, 18 }) do grp[#grp + 1] = A[i] end
		M.SetGroup(grp, true)
		M.Fire("GROUP_ROSTER_UPDATE")
		M.Advance(1)
		Main.sid = s2
		ns.Raid.Start(s2)
		M.Advance(1)
		for _, t in ipairs({ ns.Raid.joined, ns.Raid.left }) do for k in pairs(t) do t[k] = nil end end
	end
	Main.sid = s2
	return ns, s1, s2, t1, t2
end
SCENES.teamsets = function()
	local ns = teams()
	ns.Main.Open("sets"); M.Advance(0.2); size(ns, 940, 470)
	M.Click(CrownFallMain, "^Raid team$"); M.Advance(0.2)
	return CrownFallMain
end
SCENES.teamsetssmall = function() local ns = teams(); ns.Main.Open("sets"); M.Advance(0.2); return size(ns, 780, 480) end
SCENES.teams = function() local ns = teams(); ns.Main.Open("teams"); M.Advance(0.2); return size(ns, 940, 400) end
SCENES.teamedit = function() local ns, _, _, _, t = teams(); ns.Main.EditTeam(t); M.Advance(0.2); return size(ns, 940, 720) end
SCENES.teameditsmall = function() local ns, _, _, _, t = teams(); ns.Main.EditTeam(t); M.Advance(0.2); return size(ns, 780, 480) end
SCENES.teamfind = function()
	local ns, _, _, _, t = teams()
	ns.Main.EditTeam(t); ns.Main.tm.find = "Hargan Tide"; M.Advance(0.2)
	return size(ns, 940, 520)
end
-- saving someone who has no spot on the team's List Set asks first
SCENES.teamask = function()
	local ns, _, _, _, t = teams()
	ns.Main.EditTeam(t); ns.Main.tm.find = "Hargan"; M.Advance(0.2); size(ns, 940, 520)
	for _, c in ipairs(M.Find(CrownFallMain, "Hargan", "CheckButton")) do c:Click() end
	M.Advance(0.2)
	M.Click(CrownFallMain, "^Save team$"); M.Advance(0.2)
	return CrownFallDialog
end
SCENES.teamnewset = function()
	local ns, _, _, _, t = teams()
	ns.Main.Open("newset")
	local st = ns.Main.ns
	st.how, st.team, st.name, st.inst = "team", t, "Onyxia's Lair, team 2", { id = 249, name = "Onyxia's Lair" }
	return size(ns, 940, 720)
end
SCENES.teamlists = function() local ns = teams(true); ns.Main.Open("lists"); M.Advance(0.2); return size(ns, 980, 700) end
SCENES.teamlistssmall = function() local ns = teams(true); ns.Main.Open("lists"); M.Advance(0.2); return size(ns, 780, 480) end
SCENES.teamfilter = function()
	local ns = teams()
	ns.Main.Open("lists"); M.Advance(0.2); size(ns, 980, 700)
	M.Click(CrownFallMain, "^Filter"); M.Advance(0.2)
	return CrownFallMain
end
-- a call on team 2's night: Corvin, Kaelith's alt, says Need, and so does Fenwick, who's helping out
local function teamCall(w, h)
	local ns = teams(true)
	ns.Raid.AddByHand(M.Item(17075, "Vis'kag the Bloodletter", 4, 2, 7, "INVTYPE_WEAPON")); M.Advance(0.5)
	ns.Main.Open("lists"); M.Advance(0.2)
	M.Click(CrownFallMain, "^Call for bids$"); M.Advance(0.3)
	local id = ns.Sync.call.id
	for _, m in ipairs({ B[1], A[5], A[11], A[12] }) do
		ns.Sync:OnComm("CrownFall", "K|" .. id, "RAID", m[1] .. "-" .. m[2])
		if m ~= A[12] then ns.Sync:OnComm("CrownFall", "A|" .. id .. (m == A[11] and "|P||" or "|N||"), "RAID", m[1] .. "-" .. m[2]) end
	end
	M.Advance(ns.Sync.ACK_WAIT)
	ns.Sync.Answer("P")
	ns.Sync.Close("now"); M.Advance(0.5)
	if CrownFallNeedOrPass then CrownFallNeedOrPass:Hide() end
	return size(ns, w, h)
end
SCENES.teamcall = function() return teamCall(980, 900) end
SCENES.teamcallsmall = function() return teamCall(780, 700) end
SCENES.teamattendance = function() local ns = teams(true); ns.Main.Open("attendance"); M.Advance(0.2); return size(ns, 980, 760) end
SCENES.teamlog = function() local ns = teams(); ns.Main.Open("log"); M.Advance(0.2); return size(ns, 980, 620) end
-- the call closed and someone with CrownFall never answered: Need for them too (decision 221)
SCENES.didntanswer = function()
	S.size = 10
	local ns = S.Night()
	S.Call(ns)
	ns.Sync.Answer("P")
	M.Advance(70)
	if CrownFallNeedOrPass then CrownFallNeedOrPass:Hide() end
	ns.Main.PopOut(true); M.Advance(0.2)
	CrownFallBids:SetHeight(820); ns.Main.RenderPop(); M.Advance(0.2)
	return CrownFallBids
end
SCENES.removeask = function()
	local ns = afterTheRaid()
	local g, sid = ns.Guild(), ns.Main.Set()
	ns.Main.Open("lists"); M.Advance(0.2)
	ns.Main.RemoveAsk(g, sid, ns.Engine.PlayerOfChar(g, "Varra Quillfeather")); M.Advance(0.2)
	return CrownFallDialog
end
SCENES.newlist = function()
	S.size = 10
	local ns = S.Night({ loot = false })
	ns.Raid.End(ns.Raid.Mine().id, "end"); M.instance = nil; M.Advance(1)
	ns.Main.Open("lists"); M.Advance(0.2)
	M.Click(CrownFallMain, "^New List$"); M.Advance(0.2)
	return CrownFallDialog
end

return S
