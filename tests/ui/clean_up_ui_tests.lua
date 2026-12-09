-- Decisions 132 and 133 (Shweep, 8 Dec): "Sign-offs needed - the description text is hard to understand as written",
-- "'start over' doesn't sound like a function it sounds like a phrase someone would say", and "use of space is not
-- always great, Fresh Start is a good example". Fresh start is Trim the Log, Start over is Erase all Lists and history,
-- and they sit with Reset the guild's settings in one section, Reset and clean up: a row each, the name and its buttons on
-- one line and what it does under it. A setting nobody has changed says nothing. Mock results, not the real game.
local client = require("cf_client")
local M = require("cf_mock")
local Fit = require("cf_fit")
M.SetRoster({ { "Ada", "Brightwater", "PALADIN", 0 }, { "Bram", "Oakhart", "WARRIOR", 1 }, { "Cora", "Vell", "MAGE" } })
local _, ns = client.Start()
local E, Main = ns.Engine, ns.Main
local G = ns.Guild()
local names = {}
for _, m in ipairs(M.roster) do names[#names + 1] = { name = m.name, class = m.class } end
Main.sid = ns.Record("CreateSet", "Molten Core", nil, nil, names, "paste").set.id
SlashCmdList.CROWNFALL("")
M.Advance(0.2)
-- the mock doesn't work a frame's width out from its anchors: give the page the width it has in the game
CrownFallMain.left.scroll.w = CrownFallMain:GetWidth() - 20
Main.Open("settings", "guild")
M.Advance(0.2)
Main.Render()

local words = M.Texts(CrownFallMain)
local function y(f) local p = f and f.points[1]; return p and p[#p] or nil end
local function top(f)
	-- a row's widgets sit centred on it: compare the middles
	local p = f and f.points[1]
	local h = f and (f.kind == "FontString" and math.max(12, f:GetStringHeight()) or f:GetHeight()) or 0
	return p and (p[#p] - h / 2) or nil
end
local function textAt(text)
	local function walk(f)
		if not f.shown then return nil end
		for _, r in ipairs(f.regions) do if r.shown and r.text == text then return r end end
		for _, c in ipairs(f.children) do local hit = walk(c); if hit then return hit end end
	end
	return walk(CrownFallMain)
end

-- ---------------------------------------------------------------- the names
check(not words:find("Fresh start", 1, true) and not words:find("fresh start", 1, true), "no Fresh start on the page")
check(not words:find("Start over", 1, true) and not words:find("start over", 1, true), "no Start over on the page")
check(words:find("Reset and clean up", 1, true), "a Reset and clean up section")

-- ---------------------------------------------------------------- a row each: the name and its buttons on one line
for _, row in ipairs({ { "Trim the Log", "^Trim the Log%.%.%.$" }, { "Reset the guild's settings", "^Reset%.%.%.$" },
	{ "Erase all Lists and history", "^Erase%.%.%.$" } }) do
	local name = textAt(row[1])
	local button = M.Find(CrownFallMain, row[2], "Button")[1]
	check(name and button, row[1] .. ": its name and its button")
	if name and button then
		check(math.abs(top(name) - top(button)) <= 1, row[1] .. ": the button is on the name's line")
		local bx = button.points[1][4]
		check(bx > 600, row[1] .. ": at the right (" .. bx .. ")")
	end
end
local copy = M.Find(CrownFallMain, "^Copy a backup$", "Button")[1]
local erase = M.Find(CrownFallMain, "^Erase%.%.%.$", "Button")[1]
check(copy and erase and math.abs(top(copy) - top(erase)) <= 1 and copy.points[1][4] < erase.points[1][4], "Copy a backup sits just left of Erase")
check(words:find("Each one takes 3 officers' sign-offs, the officer who asks included.", 1, true), "the section says what each takes, once")

-- ---------------------------------------------------------------- the Sign-offs needed help line
check(not words:find("something that can't be undone happens:", 1, true), "the old help line is gone")
-- decision 143 (Shweep, 8 Dec: "this also still needs a little bit better wording and the reasons need to somehow not
-- feel as crowded", then "option 2"): plainer lines, 1 2 3 on the heading's line, the actions three across with a mark
check(words:find("CrownFall waits for this many officers to agree before doing any of these. The officer who asks counts as one.", 1, true),
	"the line says what the number does")
check(not words:find("How many officers must agree", 1, true) and not words:find("keep the number they started with", 1, true),
	"beta12's two lines are gone")
local COVERS = { "Deleting a List Set", "Taking a Player off a List Set", "Importing a CrownFall string",
	"Resetting the guild's settings", "Trimming the Log", "Erasing all Lists and history" }
for _, w in ipairs(COVERS) do check(textAt(w) ~= nil, "it names " .. w) end
local function x(f) local p = f and f.points[1]; return p and p[4] or nil end
local dl, tk, im, rs = textAt(COVERS[1]), textAt(COVERS[2]), textAt(COVERS[3]), textAt(COVERS[4])
check(math.abs(y(dl) - y(tk)) <= 1 and math.abs(y(dl) - y(im)) <= 1 and x(dl) < x(tk) and x(tk) < x(im),
	"three across at the usual size")
check(y(rs) < y(dl) - 10 and math.abs(x(rs) - x(dl)) <= 1, "the next three under them, lined up")
check(words:find("Changing this number doesn't change asks already waiting.", 1, true), "and says what an open ask keeps")
local function marks()
	local n, seen = 0, {}
	local function walk(f)
		if not f.shown or seen[f] then return end
		seen[f] = true
		for _, r in ipairs(f.regions) do
			if r.shown ~= false and r.texture == ns.UI.WHITE and r.w == 5 and r.h == 5 then n = n + 1 end
		end
		for _, c in ipairs(f.children) do walk(c) end
		if f.child then walk(f.child) end
	end
	walk(CrownFallMain)
	return n
end
check(marks() == 6, "a small mark before each action")
local signHead = textAt("Sign-offs needed")
-- the 1 2 3 buttons hang on one holder, placed on the page like any widget
local three
for _, bt in ipairs(M.Find(CrownFallMain, "^3$", "Button")) do
	local holder = bt.points[1] and bt.points[1][2]
	if type(holder) == "table" and holder.points and holder.points[1] and math.abs(top(holder) - top(signHead)) <= 2 then three = holder end
end
check(three and x(three) > 600, "1 2 3 sit at the right of the heading's line")
local function fits()
	for _, w in ipairs(COVERS) do
		local f = textAt(w)
		if not f or f:GetStringWidth() > f:GetWidth() then return false end
	end
	return true
end
check(fits(), "each action fits its column")
-- the smallest window: still on one line each
CrownFallMain:SetSize(Main.MIN_W, Main.MIN_H)
CrownFallMain.left.scroll.w = CrownFallMain:GetWidth() - 20
Main.Render()
check(fits() and marks() == 6, "at the smallest window, each action still fits its column")
CrownFallMain:SetSize(980, 1040)
CrownFallMain.left.scroll.w = CrownFallMain:GetWidth() - 20
Main.Render()
words = M.Texts(CrownFallMain)

-- ---------------------------------------------------------------- Check again on its heading's line
local again = M.Find(CrownFallMain, "^Check again$", "Button")[1]
local heading = textAt("Officers' copies")
check(again and heading and math.abs(top(again) - top(heading)) <= 1 and again.points[1][4] > 600, "Check again sits at the right of Officers' copies, not on a line of its own")

-- ---------------------------------------------------------------- a setting nobody changed says nothing
check(not words:find("Not changed yet", 1, true), "no line under each setting saying it's the default")
ns.Record("ChangeSetting", "topN", 7)
Main.Render()
check(M.Texts(CrownFallMain):find("Last changed by Ada Brightwater", 1, true), "a changed one says who changed it")

-- ---------------------------------------------------------------- an officer sees the guild master's buttons greyed, and why
local rank = M.rank
M.rank = 1
Main.Render()
local trim = M.Find(CrownFallMain, "^Trim the Log%.%.%.$", "Button")[1]
erase = M.Find(CrownFallMain, "^Erase%.%.%.$", "Button")[1]
check(trim and not trim:IsEnabled() and trim.tipText == "Only the guild master can ask.", "Trim the Log: only the guild master asks")
check(erase and not erase:IsEnabled() and erase.tipText == "Only the guild master can ask.", "Erase: only the guild master asks")
local reset = M.Find(CrownFallMain, "^Reset%.%.%.$", "Button")[1]
check(reset and reset:IsEnabled(), "any officer can ask to reset the guild's settings")
M.rank = rank
Main.Render()
Fit.Check(CrownFallMain, "Settings, Guild")

-- ---------------------------------------------------------------- an open ask shows on its row
Main.FreshAsk()
M.Click(CrownFallDialog, "^Ask to trim$")
M.Advance(0.2)
Main.Render()
words = M.Texts(CrownFallMain)
check(words:find("1 of 3 sign-offs", 1, true) and words:find("Ada Brightwater asked to trim the Log. Signed by Ada Brightwater.", 1, true), "the Trim row shows the ask")
local wd = M.Find(CrownFallMain, "^Withdraw$", "Button")[1]
local name = textAt("Trim the Log")
check(wd and name and math.abs(top(wd) - top(name)) <= 1, "with Withdraw on its line")
Main.TasksMenu(CrownFallMain.tasks)
check(M.Texts(CrownFallMenu):find("Trimming the Log: 1 of 3 sign-offs", 1, true), "the tasks list leads with the action")
ns.UI.HideMenu()
Main.Open("log")
M.Advance(0.2)
check(M.Texts(CrownFallMain):find("asked to trim the Log", 1, true), "the Log says what was asked")

-- ---------------------------------------------------------------- Player: a group's choices side by side, round
Main.Open("settings", "you")
M.Advance(0.2)
Main.Render()
local fade = M.Find(CrownFallMain, "^Fade the window out$", "CheckButton")[1]
local keep = M.Find(CrownFallMain, "^Keep it on screen, locked$", "CheckButton")[1]
check(fade and keep and fade.shape.r == 8 and keep.shape.r == 8, "In combat's choices are round")
check(fade and keep and y(fade) == y(keep) and keep.points[1][4] > fade.points[1][4], "and side by side")
local ul = M.Find(CrownFallMain, "^Up and to the left$", "CheckButton")[1]
local ur = M.Find(CrownFallMain, "^Up and to the right$", "CheckButton")[1]
local dl = M.Find(CrownFallMain, "^Down and to the left$", "CheckButton")[1]
local dr = M.Find(CrownFallMain, "^Down and to the right$", "CheckButton")[1]
check(ul and ur and dl and dr and y(ul) == y(ur) and y(dl) == y(dr) and y(ul) > y(dl), "the mini panel's ways sit as they do around the crown, up above down")
check(ul and dl and ur and dr and ul.points[1][4] == dl.points[1][4] and ur.points[1][4] == dr.points[1][4], "left beside right, in columns")
words = M.Texts(CrownFallMain)
local _, times = words:gsub("Times in the Log", "")
check(times == 1 and words:find("Realm time, 24-hour", 1, true), "Times in the Log is said once, then which: " .. times)
local resetMine = M.Find(CrownFallMain, "^Reset my settings$", "Button")[1]
local also = textAt("This also puts the window back to its standard size and place, and the crown back where it started.")
check(resetMine and also and math.abs(top(resetMine) - top(also)) <= 1, "Reset my settings and what else it puts back share a line")

for _, x in ipairs(M.errors) do print("error: " .. x) end
check(#M.errors == 0, "no errors caught")
