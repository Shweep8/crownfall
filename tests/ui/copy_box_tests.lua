-- Decision 177 (Shweep, 9 Dec: "copy a backup doesn't seem to place ur curser inside for the copy to be doable", then
-- "and done button on right"): a box of text to copy takes the keyboard with all of its text selected as it opens, so
-- Ctrl+C copies it straight away, and its Done button sits on the right under the box. A click inside selects it all
-- again. The dialog used to give the keyboard before it showed itself, which the game ignores for a box out of sight;
-- the mock now follows that rule. Boxes to type in (a note, a name) take the keyboard the same way. Ada, the guild
-- master. Mock results: CrownFall against the mock client, not the real game.
local client = require("cf_client")
local M = require("cf_mock")
M.SetRoster({ { "Ada", "Brightwater", "PALADIN", 0 }, { "Bram", "Oakhart", "WARRIOR", 1 }, { "Cora", "Vell", "MAGE" } })
local _, ns = client.Start()
local Main, D = ns.Main, ns.Dialogs
local names = {}
for _, m in ipairs(M.roster) do names[#names + 1] = { name = m.name, class = m.class } end
local set = ns.Record("CreateSet", "Molten Core", { id = 409, name = "Molten Core" }, nil, names, "paste")
SlashCmdList.CROWNFALL("")
Main.sid = set.set.id
M.Advance(0.2)

local dlg
local function box() return CrownFallDialog.box.edit end
local function ready(what)
	check(CrownFallDialog:IsShown(), what .. ": the box shows")
	check(M.focus == box(), what .. ": the cursor is in the box")
	check(box().highlighted == true, what .. ": all of its text is selected, ready for Ctrl+C")
end
-- SetPoint("TOPLEFT", x, y) or SetPoint("TOPLEFT", frame, "TOPLEFT", x, y)
local function leftEdge(b) local p = b.points[1]; return type(p[2]) == "number" and p[2] or p[4] end
local function rightEdge(b) return leftEdge(b) + b:GetWidth() end
local function button(word)
	for _, b in ipairs(CrownFallDialog.buttons) do if b:IsShown() and b:GetText() == word then return b end end
end

-- Copy a backup from Settings, with no dialog up
check(not CrownFallDialog or not CrownFallDialog:IsShown(), "no dialog up yet")
Main.CopyBackup()
dlg = CrownFallDialog
ready("Copy a backup")
check(box():GetText():find("^CF") ~= nil or #box():GetText() > 40, "the box holds the backup string")
M.Advance(0.1)
check(M.focus == box() and box().highlighted, "and a moment later it still is")
local done = button("Done")
check(done ~= nil, "Done is there")
check(math.abs(rightEdge(done) - (dlg:GetWidth() - 16)) < 1, "Done sits on the right, under the box (" .. rightEdge(done) .. ")")

-- a click inside after the selection was lost selects it all again
box():ClearFocus()
box().highlighted = false
box():Click()
check(M.focus == box() and box().highlighted, "a click inside selects all of it again")

-- Done puts it away and the keyboard goes back to the game
done:Click()
check(not dlg:IsShown() and M.focus == nil, "Done puts it away and lets go of the keyboard")

-- after a Raid ends: Save a backup string, then its Copy a backup
Main.BackupTask(ns.Now())
check(dlg:IsShown() and leftEdge(button("Copy a backup")) == 16, "Save a backup string keeps its buttons on the left")
button("Copy a backup"):Click()
M.Advance(0.1)
ready("Copy a backup after a Raid")
done = button("Done")
done:Click()

-- Copy for Discord on the Lists tab
Main.Open("lists")
M.Advance(0.2)
M.Click(CrownFallMain, "^Copy for Discord$")
M.Advance(0.1)
ready("Copy for Discord")
check(box():GetText():find("Molten Core", 1, true) ~= nil, "it holds the List Set's text")
button("Done"):Click()

-- a box to type in takes the keyboard too, from a closed dialog
D.Ask("A note", "Say why.", "loot", "Save", function() end)
check(M.focus == CrownFallDialog.edit, "a note's box takes the keyboard as it opens")
CrownFallDialog:Hide()
check(M.focus == nil, "a hidden dialog lets go of the keyboard")
D.Show({ title = "A name", fields = { { "Name", "" } }, buttons = { { "OK" }, { "Cancel", nil, focus = true } } })
check(M.focus == CrownFallDialog.fields[1], "the first field takes the keyboard as it opens")
CrownFallDialog:Hide()
