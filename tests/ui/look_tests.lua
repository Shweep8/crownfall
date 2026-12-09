-- The look: a button's text stays centred after a click that redraws the page (Shweep, 8 Dec, the Back button); the
-- gold List Set label, the Filter menu's reasons and the shadow under Settings' sub tabs (Shweep, 8 Dec).
-- The mock nudges a pressed button's text and takes the nudge back off at release, as the game does.
local client = require("cf_client")
local M = require("cf_mock")
M.SetRoster({ { "Ada", "Brightwater", "PALADIN", 0 }, { "Bram", "Oakhart", "WARRIOR", 1 }, { "Cora", "Vell", "MAGE" } })
M.SetGroup({ { "Bram", "Oakhart", "WARRIOR" }, { "Cora", "Vell", "MAGE" } })
local _, ns = client.Start()
SlashCmdList.CROWNFALL("")
M.Advance(0.2)

local function offCentre()
	local bad = {}
	for _, b in ipairs(M.Find(CrownFallMain, ".", "Button")) do
		local fs = b.fontString
		local p = fs and fs.points and fs.points[1]
		if p and p[1] == "CENTER" then
			local n = #p
			if (p[n - 1] or 0) ~= 0 or (p[n] or 0) ~= 0 then bad[#bad + 1] = tostring(b.text) .. " " .. p[n - 1] .. "," .. p[n] end
		end
	end
	return bad
end

local steps = { "^Settings$", "^Lists$", "^Log$", "^Attendance$", "^Lists$" }
for _, pat in ipairs(steps) do
	M.Click(CrownFallMain, pat)
	M.Advance(0.2)
end
ns.Main.Open("sets")
M.Advance(0.2)
for _ = 1, 3 do
	M.Click(CrownFallMain, "^New List Set$")
	M.Advance(0.2)
	M.Click(CrownFallMain, "^Back$")
	M.Advance(0.2)
end
local bad = offCentre()
check(#bad == 0, "every button's text is centred after clicks that redraw: " .. table.concat(bad, "; "))
for _, b in ipairs(M.Find(CrownFallMain, ".", "Button")) do
	local x, y = b:GetPushedTextOffset()
	if b.shape and (x ~= 0 or y ~= 0) then check(false, "a CrownFall button doesn't nudge its text when pressed: " .. tostring(b.text)); break end
end
-- The List Set label in the title bar is gold, to stand out (Shweep, 8 Dec)
local T, UI = ns.UI.T, ns.UI
local setText = CrownFallMain.setButton:GetText() or ""
check(setText:find("|c" .. UI.Hex(T.gold) .. "List Set:", 1, true) ~= nil, "the List Set label is gold: " .. setText)

-- The Filter menu: why a choice can't be ticked shows as a reason (an amber lock, amber words), not as more label
local names = {}
for _, m in ipairs(M.roster) do names[#names + 1] = { name = m.name, class = m.class } end
ns.Main.sid = ns.Record("CreateSet", "Molten Core", nil, nil, names, "paste").set.id
ns.Main.Open("lists")
M.Advance(0.2)
M.Click(CrownFallMain, "^Filter")
M.Advance(0.2)
check(CrownFallMenu and CrownFallMenu:IsShown(), "the Filter menu opens")
local function findText(f, text)
	if not f.shown then return nil end
	for _, r in ipairs(f.regions) do if r.shown and r.text == text then return r end end
	for _, c in ipairs(f.children) do local hit = findText(c, text); if hit then return hit end end
end
local why = findText(CrownFallMenu, "Only during a Raid")
local c = why and why.textColor or {}
local r, g, b = c[1] or 0, c[2] or 0, c[3] or 0
check(why ~= nil and math.abs(r - T.dim[1]) < 0.01 and math.abs(g - T.dim[2]) < 0.01 and math.abs(b - T.dim[3]) < 0.01,
	"the reason under a greyed choice is small grey words, as in the mockup")
-- nested: lined up with its choice's label, closer to its choice than to the next one
local function topY(f) local p = f.points[1]; return p and p[#p] or 0 end
local checks = M.Find(CrownFallMenu, "Only our raid", "CheckButton")
local first, second = M.Find(CrownFallMenu, "Only our raid")[1], M.Find(CrownFallMenu, "Only who can use it")[1]
if first and second and why then
	local gapAbove = topY(first) - topY(why)
	local gapBelow = topY(why) - topY(second)
	check(gapAbove < gapBelow, "the reason sits closer to its own choice than to the next (" .. gapAbove .. " < " .. gapBelow .. ")")
	local wx = why.points[1] and why.points[1][4] or 0
	check(wx >= 24, "the reason is indented under the choice's label (" .. wx .. ")")
else
	check(false, "the Filter menu's choices and reason are found")
end
local locks = 0
local function countLocks(f)
	if not f.shown then return end
	for _, rg in ipairs(f.regions) do if rg.shown and rg.texture == UI.ICON.lock then locks = locks + 1 end end
	for _, c in ipairs(f.children) do countLocks(c) end
end
countLocks(CrownFallMenu)
check(locks >= 2, "each reason has its lock (" .. locks .. ")")
ns.UI.HideMenu()

-- Settings' sub tabs: a shadow under them once the page has scrolled under, none at the top or elsewhere
ns.Main.Open("settings", "guild")
M.Advance(0.2)
local shade = CrownFallMain.pinShade
check(not shade:IsShown(), "no shadow at the top of the page")
local sc = CrownFallMain.left.scroll
sc:GetScript("OnMouseWheel")(sc, -2)
M.Advance(0.1)
check(sc:GetVerticalScroll() > 0 and shade:IsShown(), "the shadow shows once the page scrolls under the tabs")
sc:GetScript("OnMouseWheel")(sc, 5)
M.Advance(0.1)
check(not shade:IsShown(), "scrolled back to the top: no shadow")
sc:GetScript("OnMouseWheel")(sc, -2)
M.Advance(0.1)
M.Click(CrownFallMain, "^Player$")
M.Advance(0.2)
check(sc:GetVerticalScroll() == 0 and not shade:IsShown(), "another sub tab starts at its top, without the shadow")
sc:GetScript("OnMouseWheel")(sc, -2)
M.Advance(0.1)
ns.Main.Open("lists")
M.Advance(0.2)
check(not shade:IsShown(), "no shadow on a page without the sub tabs")
-- The mini panel's bell (decision 55) is a bell, not the word: its count is a small badge on its corner
ns.Main.Minimize()
M.Advance(0.2)
local bell = CrownFallMiniPanel and CrownFallMiniPanel.bell
check(bell and bell.icon and bell.icon.texture == UI.ICON.bell and (bell:GetText() or "") == "", "the bell is a bell icon, with no word")
-- its name is smaller than a window's heading (Shweep, 8 Dec: "the word CrownFall is too big in the title")
check(CrownFallMiniPanel.title.font == UI.F.panelTitle and UI.F.panelTitle ~= UI.F.heading, "the mini panel's name uses the smaller title font")
ns.Main.Open("lists")
M.Advance(0.2)

-- Dropdowns show a scroll bar only when there's something to scroll (Shweep, 8 Dec: the Filter and List Set menus
-- showed a stale bar). The game sizes the menu's scroll after its first look, so it's set short here as it was then.
local menuScroll = CrownFallMenu.body.scroll
menuScroll:SetHeight(32)
M.Click(CrownFallMain, "^Filter")
M.Advance(0.2)
check(CrownFallMenu:IsShown() and not menuScroll.bar:IsShown(), "the Filter menu fits: no scroll bar")
ns.UI.HideMenu()
menuScroll:SetHeight(32)
M.Click(CrownFallMain, "List Set:")
M.Advance(0.2)
check(CrownFallMenu:IsShown() and not menuScroll.bar:IsShown(), "the List Set menu fits: no scroll bar")
ns.UI.HideMenu()
local many = {}
for i = 1, 30 do many[i] = { text = "Night " .. i, fn = function() end } end
menuScroll:SetHeight(410)
ns.UI.Menu(CrownFallMain.setButton, many, 200)
M.Advance(0.1)
check(menuScroll.bar:IsShown(), "a menu longer than it can show keeps its scroll bar")
ns.UI.HideMenu()
-- A reused dialog: the text box's bar goes with the box (it floated beside the Characters dialog)
local D = ns.Dialogs
D.ShowText("Copy for Discord", string.rep("A line to copy\n", 80))
local boxBar = CrownFallDialog.box.bar
boxBar:Show()   -- as the game shows it for a long text
D.Show({ title = "Ada Brightwater's characters", text = "Link an alt by its full name.", edit = "", buttons = { { "Link", function() end } } })
check(CrownFallDialog:IsShown() and not CrownFallDialog.box:IsShown() and not boxBar:IsShown(),
	"the next dialog without a text box shows no leftover scroll bar")
CrownFallDialog:Hide()
check(#M.errors == 0, "no errors caught")

-- Export sits apart, at the far right of Settings' sub tabs (Shweep, 8 Dec)
do
	ns.Main.Open("settings", "guild")
	M.Advance(0.2)
	local ex = M.Find(CrownFallMain, "^Export$", "Button")[1]
	local you = M.Find(CrownFallMain, "^Player$", "Button")[1]
	-- each segmented control's buttons hang off a holder the row places
	local exHold, youHold = select(2, ex:GetPoint(1)), select(2, you:GetPoint(1))
	local _, _, _, exX = exHold:GetPoint(1)
	local _, _, _, youX = youHold:GetPoint(1)
	check(exHold ~= youHold, "Export isn't joined to Player")
	-- placed from the row's right end (the mock's strip is narrow, so only the order is checked; the preview shows it)
	check(exX > youX, "Export is to the right of the others (" .. tostring(exX) .. ")")
end
