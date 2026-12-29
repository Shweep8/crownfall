-- Decision 134 (Shweep, 8 Dec: "also just playhing around with settings rergisters the change as happening even if
-- noting is confirmed to change, that doesn't feel good"): a change on Guild settings is a draft. Nothing goes in the
-- Log until Save changes, and then one entry for each setting that really changed. Putting one back drops it from the
-- draft; Discard drops them all. The draft holds across the sub tabs and with the window closed. Mock results.
local client = require("cf_client")
local M = require("cf_mock")
M.SetRoster({ { "Ada", "Brightwater", "PALADIN", 0 }, { "Bram", "Oakhart", "WARRIOR", 1 } })
local _, ns = client.Start()
local Main, E = ns.Main, ns.Engine
local G = ns.Guild()
SlashCmdList.CROWNFALL("")
M.Advance(0.2)
Main.Open("settings", "guild")
M.Advance(0.2)

local function words() return M.Texts(CrownFallMain) end
local function shown(pattern)
	for _, b in ipairs(M.Find(CrownFallMain, pattern, "Button")) do if b:IsShown() then return b end end
end
local function settingsDot()
	for _, b in ipairs(CrownFallMain.tabs) do if b.key == "settings" then return b.dot:IsShown() end end
end
local function settingEntries()
	local n = 0
	for _, e in ipairs(G.log) do if e.k == "setting" then n = n + 1 end end
	return n
end
local box = CrownFallMain.left.pools.edit[1]
local start = settingEntries()

-- ---------------------------------------------------------------- nothing until Save changes
check(not shown("^Save changes$") and not settingsDot(), "no bar and no dot with nothing changed")
box:Type("3")
M.Advance(0.2)
M.Click(CrownFallMain, "^Make legendary items LC$")
M.Advance(0.2)
M.Click(CrownFallMain, "^Epic$")
M.Advance(0.2)
check(settingEntries() == start, "three changes on the page, nothing in the Log")
check(G.settings.topN == 5 and G.settings.legendaryLC == true and G.settings.minQuality == 3, "and nothing in force")
check(words():find("3 changes to Guild settings aren't saved yet.", 1, true), "the bar counts them")
check(shown("^Save changes$") and shown("^Discard$"), "with Save changes and Discard")
-- the line sits beside the buttons it's about (Shweep, 8 Dec: "I don't like that the drafts not saved is not near the
-- save buttons")
local function region(text)
	local function walk(f)
		if not f.shown then return nil end
		for _, r in ipairs(f.regions) do if r.shown and r.text == text then return r end end
		for _, c in ipairs(f.children) do local hit = walk(c); if hit then return hit end end
	end
	return walk(CrownFallMain.pin.content)
end
local line, discard = region("3 changes to Guild settings aren't saved yet."), shown("^Discard$")
-- where the words end, not the frame: words to the left of a wide frame are far from the buttons
local wordsRight = 0
if line then
	local x, w = line.points[1][4], line:GetWidth()
	wordsRight = line.justify == "RIGHT" and (x + w) or (x + math.min(w, line:GetStringWidth()))
end
local gap = discard and (discard.points[1][4] - wordsRight) or 999
check(line and gap >= 0 and gap <= 12, "the words end right beside Discard (" .. math.floor(gap) .. " apart)")
check(line and math.abs(line.points[1][5] - discard.points[1][5]) <= 10, "on the buttons' line")
check(settingsDot(), "the Settings tab has a dot")
check(words():find("Not saved yet", 1, true) and words():find("Current setting: 5.", 1, true), "a changed line says what's in force until it's saved")

-- ---------------------------------------------------------------- putting one back drops it
M.Click(CrownFallMain, "^Rare$")
M.Advance(0.2)
check(words():find("2 changes to Guild settings aren't saved yet.", 1, true), "back to Rare is no change")
M.Click(CrownFallMain, "^Make legendary items LC$")
M.Advance(0.2)
check(words():find("1 change to Guild settings isn't saved yet.", 1, true), "nor is checking the box again")

-- ---------------------------------------------------------------- the draft holds across sub tabs and a closed window
M.Click(CrownFallMain, "^Player$")
M.Advance(0.2)
check(words():find("1 change to Guild settings isn't saved yet.", 1, true), "the bar shows on Player too")
Main.Close()
M.Advance(0.2)
Main.Open("lists")
M.Advance(0.2)
check(settingsDot(), "on another tab, after closing the window, the dot is still there")
Main.Open("settings", "guild")
M.Advance(0.2)
check(CrownFallMain.left.pools.edit[1]:GetText() == "3", "the number box still shows the draft")

-- ---------------------------------------------------------------- Discard
M.Click(CrownFallMain, "^Discard$")
M.Advance(0.2)
check(next(Main.draft) == nil and not shown("^Save changes$") and not settingsDot(), "Discard drops them all")
check(CrownFallMain.left.pools.edit[1]:GetText() == "5", "and the box shows what's in force")
check(settingEntries() == start, "still nothing in the Log")

-- ---------------------------------------------------------------- Save changes: one entry each, in the page's order
M.Click(CrownFallMain, "^%+$")
M.Advance(0.2)
M.Click(CrownFallMain, "^%+$")
M.Advance(0.2)
M.Click(CrownFallMain, "^Keep track of missed weeks$")
M.Advance(0.2)
check(Main.draft.topN == 7 and Main.draft.missedOn == false, "two steps up and a box unchecked")
M.Click(CrownFallMain, "^Save changes$")
M.Advance(0.2)
check(settingEntries() == start + 2, "two entries, however many steps")
check(G.settings.topN == 7 and G.settings.missedOn == false, "both in force")
local a, b = G.log[#G.log - 1], G.log[#G.log]
check(a.key == "topN" and b.key == "missedOn", "in the page's order")
check(next(Main.draft) == nil and not settingsDot(), "the draft is empty")

-- ---------------------------------------------------------------- what can't be saved stays, and the chat says why
CrownFallMain.left.pools.edit[1]:Type("abc")
M.Advance(0.2)
M.Click(CrownFallMain, "^Save changes$")
M.Advance(0.2)
check(M.printed[#M.printed]:find("New members and Guests start below the top: not saved. Type a number.", 1, true), "a box with no number says so, by name")
check(Main.draft.topN == "abc" and G.settings.topN == 7, "and stays in the draft")
CrownFallMain.left.pools.edit[1]:Type("")
M.Advance(0.2)
check(next(Main.draft) == nil, "an empty box is no change")

-- ---------------------------------------------------------------- a change another officer made too drops out
Main.draft.flagAt = 5
Main.Render()
check(words():find("1 change to Guild settings isn't saved yet.", 1, true), "a draft for flag at 5")
assert(E.ChangeSetting(G, { me = "Bram Oakhart", now = M.now + 1, rank = 1 }, "flagAt", 5))
Main.Render()
check(next(Main.draft) == nil and not shown("^Save changes$"), "once it's in force, it's not a change")

-- ---------------------------------------------------------------- not in a fight
M.Click(CrownFallMain, "^Make legendary items LC$")
M.Advance(0.2)
ns.you.combat = "lock"   -- the window stays on screen in a fight
M.combat = true
Main.Render()
local save = shown("^Save changes$")
check(save and not save:IsEnabled(), "Save changes waits for the fight to end")
M.combat = false
Main.Render()
check(shown("^Save changes$"):IsEnabled(), "and is back after it")
Main.DiscardDraft()
ns.you.combat = "fade"
