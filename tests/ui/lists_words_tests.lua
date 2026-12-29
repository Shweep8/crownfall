-- Decision 163 (Shweep, 9 Dec: "approve batch 4"): plain words batch 4, Lists and List Sets (docs/plain-words/batch-4.md
-- in the private repository, T1 to N5). Ada reads each changed line where it shows: the Lists tab and its Filter, a
-- Player's tooltip and menu, Shuffle, the List Sets page and New List Set. N1 is in ui/instance_pick_ui. Mock results.
local client = require("cf_client")
local M = require("cf_mock")
M.SetRoster({ { "Ada", "Brightwater", "PALADIN", 0 }, { "Bram", "Oakhart", "WARRIOR", 1 }, { "Cora", "Vell", "MAGE" },
	{ "Dain", "Holt", "ROGUE" }, { "Esme", "Quill", "PRIEST" } })
M.SetGroup({})
M.instance = nil
local _, ns = client.Start()
local E, C, Main = ns.Engine, ns.Codec, ns.Main
local G = ns.Guild()
M.Advance(2)
SlashCmdList.CROWNFALL("")
M.Advance(0.2)

local function plain(s) return (tostring(s or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end
local function has(hay, words) return hay:find(words, 1, true) ~= nil end
local function texts() Main.Render(); return plain(M.Texts(CrownFallMain)) end
local function tips() Main.Render(); return plain(M.Tips(CrownFallMain)) end
local function dialog() return CrownFallDialog and plain(M.Texts(CrownFallDialog)) or "" end
local function menu() return plain(M.Texts(CrownFallMenu)) end
-- a Player's tooltip on the Lists: each row keeps its lines, shown as one tooltip on hover
local function rowTips()
	Main.Render()
	local out = {}
	local function walk(f)
		if not f.shown then return end
		if type(f.tip) == "table" then out[#out + 1] = table.concat(f.tip, "\n") end
		for _, c in ipairs(f.children) do walk(c) end
		if f.child then walk(f.child) end
	end
	walk(CrownFallMain)
	return plain(table.concat(out, "\n"))
end
local function pid(name) return E.PlayerOfChar(G, name) end
-- a click that doesn't stop the set when the button isn't there, so each check below runs on its own
local function tap(root, pattern)
	local f = M.Find(root, pattern, "Button")[1] or M.Find(root, pattern, "CheckButton")[1]
	if f then f:Click() end
	return f
end
-- another officer's copy, and their entries arriving here
local function theirCopy()
	local X = E.NewGuild()
	X.anchor = G.anchor
	E.Rebuild(X, M.now)
	for _, e in ipairs(G.log) do E.Add(X, E.Copy(e), M.now) end
	return X
end
local function send(from, e)
	ns.Sync:OnComm("CrownFall", "E|-|" .. C.PackEntries({ E.Copy(e) }), "GUILD", from)
	M.Advance(0.5)
end
local function bram() return { me = "Bram Oakhart", now = M.now, rank = 1, anchor = G.anchor } end

-- ---------------------------------------------------------------- no List Sets yet
Main.Open("lists")
M.Advance(0.2)
check(has(texts(), "A List Set holds the Lists for one raid, like Weapon, Armor and Tier. An officer makes one from pasted names or the guild's ranks."), "T1: no List Sets yet")

-- ---------------------------------------------------------------- the Lists tab
local names = {}
for _, m in ipairs(M.roster) do names[#names + 1] = { name = m.name, class = m.class } end
local sid = ns.Record("CreateSet", "Onyxia Weekly", { id = 249, name = "Onyxia's Lair" }, nil, names, "paste").set.id
-- two Guests: Gale Wren, and a second Cora
assert(ns.Record("RollIn", sid, { name = "Gale Wren", class = "HUNTER", guest = true }, "night1", nil, "P"))
assert(ns.Record("RollIn", sid, { name = "Cora Dunn", class = "DRUID", guest = true }, "night1", nil, "P"))
assert(ns.Record("ChangeSetting", "signoffs", 2))
Main.sid, Main.lid, Main.made = sid, nil, nil
Main.Open("lists")
M.Advance(0.2)
local weapon, tier = E.ListByName(G, sid, "Weapon"), E.ListByName(G, sid, "Tier")
check(has(tips(), "The List as numbered lines, ready to paste into Discord. Guests who aren't here are left out."), "T7: Copy for Discord's tooltip")
Main.FilterMenu(CrownFallMain)
check(has(menu(), "No item is up now"), "T2: why Only who can use it is greyed")
ns.UI.HideMenu()

-- missed weeks: Cora missed one, Dain three and is Flagged
local realMissed = E.Missed
E.Missed = function(g, s, p, w)
	if p == pid("Cora Vell") then return 1, false end
	if p == pid("Dain Holt") then return 3, true end
	return realMissed(g, s, p, w)
end
local rt = rowTips()
check(has(rt, "Missed last week."), "T3: one missed week")
check(not has(rt, "Missed 1 weeks"), "and never \"Missed 1 weeks\"")
check(has(rt, "Missed 3 weeks in a row. CrownFall marks them Flagged. Any move is up to an officer."), "T4: Flagged, as Settings says it")
E.Missed = realMissed

-- away Guests, shown
Main.filter.guests = true
check(has(rowTips(), "If they miss 4 raid weeks in a row, CrownFall removes them from this List Set."), "T5: an away Guest's tooltip")
assert(ns.Record("ChangeSetting", "guestWeeks", 1))
rt = rowTips()
check(has(rt, "If they miss a raid week, CrownFall removes them from this List Set.") and not has(rt, "1 raid weeks"), "T5: and for one week")

-- Bram asks to take Cora off: her tooltip says so, and her menu offers Ada's sign-off
local cora = pid("Cora Vell")
local BG = theirCopy()
send("Bram-Oakhart", assert(E.AskRemove(BG, bram(), sid, cora, "Moved to the other team")))
check(has(rowTips(), "Bram Oakhart asked to remove them from this List Set. 1 of 2 officers have signed off."), "T6: what Removing? means")
Main.PlayerMenu(CrownFallMain, G, sid, weapon, cora)
check(has(menu(), "Sign off on removing them (1 of 2)..."), "P2: the menu's sign-off")
tap(CrownFallMenu, "^Sign off on removing them")
M.Advance(0.2)
check(has(dialog(), "Bram Oakhart asked to remove Cora Vell from every List in Onyxia Weekly. Once 2 officers have signed off, the Player loses their Positions for everyone."), "P4: signing off")
ns.Dialogs.Hide()

-- Take off, Move up, Mark as a guild member
Main.PlayerMenu(CrownFallMain, G, sid, weapon, pid("Esme Quill"))
tap(CrownFallMenu, "^Remove from this List Set%.%.%.$")
check(has(dialog(), "The Player then loses their Positions. Any reason you add goes in the Log."), "P3: Remove")
ns.Dialogs.Hide()
Main.PlayerMenu(CrownFallMain, G, sid, weapon, pid("Dain Holt"))
tap(CrownFallMenu, "^Move up%.%.%.$")
check(has(dialog(), "Move Dain Holt on the Weapon List. Add a reason for the Log."), "P1: Move up")
ns.Dialogs.Hide()
M.SetRoster({ { "Ada", "Brightwater", "PALADIN", 0 }, { "Bram", "Oakhart", "WARRIOR", 1 }, { "Cora", "Vell", "MAGE" },
	{ "Dain", "Holt", "ROGUE" }, { "Esme", "Quill", "PRIEST" }, { "Gale", "Wren", "HUNTER" } })
M.Fire("GUILD_ROSTER_UPDATE")
M.Advance(0.2)
Main.PlayerMenu(CrownFallMain, G, sid, weapon, pid("Gale Wren"))
check(has(menu(), "Mark as a guild member") and not has(menu(), "Joined the guild"), "P7: a Guest now in the guild")
ns.UI.HideMenu()

-- Characters: Ada's alt
local ada = pid("Ada Brightwater")
assert(ns.Record("Link", ada, "Adalyn Brightwater", "PALADIN"))
Main.Characters(G, ada)
check(has(dialog(), "Alt's full name"), "P5: Characters' field")
if CrownFallDialog then tap(CrownFallDialog, "^Adalyn Brightwater$") end
if CrownFallDialog then tap(CrownFallDialog, "^Unlink$") end
M.Advance(0.1)
check(has(dialog(), "Unlink Adalyn Brightwater from Ada Brightwater? Adalyn Brightwater's Need won't count for Ada Brightwater anymore."), "P6: Unlink")
ns.Dialogs.Hide()

-- Shuffle, before the List Set's first Raid
Main.lid = weapon
Main.Render()
tap(CrownFallMain, "^Shuffle$")
check(has(dialog(), "Shuffle the Weapon List? Everyone on it gets a new random Position, and Armor becomes Weapon reversed, as the two Lists started. Undo can't reverse a Shuffle. Add a reason for the Log."), "T8: Shuffle Weapon")
ns.Dialogs.Hide()
Main.lid = tier
Main.Render()
tap(CrownFallMain, "^Shuffle$")
check(has(dialog(), "Shuffle the Tier List? Everyone on it gets a new random Position. The other Lists stay as they are. Undo can't reverse a Shuffle. Add a reason for the Log."), "T9: Shuffle Tier")
ns.Dialogs.Hide()

-- ---------------------------------------------------------------- the List Sets page
local old = ns.Record("CreateSet", "Old Raid", { id = 409, name = "Molten Core" }, nil, names, "paste").set.id
assert(ns.Record("DeleteSet", old))
Main.Open("sets")
M.Advance(0.2)
check(has(tips(), "An officer can restore an archived List Set. Deleting one for good needs 2 officers to sign off, but one officer can delete a List Set for testing."), "S1: List Sets' (i)")
check(has(texts(), "Only officers see these. Restore one to bring it back as it was. Deleting one for good needs 2 officers to sign off."), "S6: Archived List Sets")
tap(CrownFallMain, "^Archive$")
check(has(dialog(), "Archive Onyxia Weekly? It moves to Archived List Sets, which only officers see."), "S3: Archive")
ns.Dialogs.Hide()
tap(CrownFallMain, "^Delete for good%.%.%.$")
check(has(dialog(), "Its Lists and Positions are then deleted for everyone and can't be restored. Its Log entries stay."), "S4: Delete for good")
ns.Dialogs.Hide()
BG = theirCopy()
send("Bram-Oakhart", assert(E.AskDelete(BG, bram(), old)))
Main.Render()
tap(CrownFallMain, "^Sign off$")
check(has(dialog(), "Sign off on deleting Old Raid for good? Once 2 officers have signed off, its Lists and Positions are deleted for everyone and can't be restored. Its Log entries stay."), "S5: signing off")
ns.Dialogs.Hide()
assert(ns.Record("ChangeSetting", "signoffs", 1))
local t, tp = texts(), tips()
check(has(tp, "An officer can restore an archived List Set or delete one for good."), "S2: List Sets' (i), one sign-off")
check(has(t, "Only officers see these. Restore one to bring it back as it was, or delete one for good."), "S6: and Archived List Sets")
check(not has(t .. tp, "1 officers'"), "never \"1 officers'\"")

-- ---------------------------------------------------------------- New List Set, pasted names
Main.ns = { how = "paste", name = "", text = "Adalyn Brightwater\nBram Oakhart\nBram Oakhart\nNova Pike\nCora", ranks = {}, skip = {} }
Main.Open("newset")
M.Advance(0.2)
t = texts()
check(has(t, "Alts, counted as their Player"), "N2: alts")
check(has(t, "New Players"), "N3: new names")
check(has(t, "Listed twice, counted once"), "N4: listed twice")
check(has(t, "First names two Players share. Paste them with last names."), "N5: a shared first name")
check(not has(t, "(counted") and not has(t, "(they") and not has(t, "(type"), "and no explaining in parentheses")
Main.ns = nil
