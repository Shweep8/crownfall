-- Settings' sub tabs on the first draw (Shweep, 8 Dec: "I opened settings tab, and for a few seconds export button was on
-- top of guild, loot, and player and then it moved to far right"). The strip that stays put is drawn before the window
-- places it, so it takes its width from the window: Export is at the far right from the first draw. Mock results.
local client = require("cf_client")
local M = require("cf_mock")
M.SetRoster({ { "Ada", "Brightwater", "PALADIN", 0 }, { "Bram", "Oakhart", "WARRIOR", 1 } })
local _, ns = client.Start()
local Main = ns.Main
SlashCmdList.CROWNFALL("")
M.Advance(0.2)
-- the strip has never been placed: a frame that hasn't been placed has no width yet in the game
CrownFallMain.pin.scroll.w = 0
Main.Open("settings", "guild")

local function x(f) local p = f.points[1]; return p and p[4] or 0 end
local exp = M.Find(CrownFallMain.pin.content, "^Export$", "Button")[1]
local player = M.Find(CrownFallMain.pin.content, "^Player$", "Button")[1]
check(exp and player, "the strip has Player and Export")
local holdE, holdP = exp and exp.points[1][2], player and player.points[1][2]
local right = holdE and (x(holdE) + holdE:GetWidth()) or 0
local W = CrownFallMain:GetWidth() - 10
check(holdE and holdP and x(holdE) > x(holdP) + holdP:GetWidth(), "on the first draw, Export is clear of Guild, Loot and Player")
check(math.abs(right - (W - 12)) <= 1, "and at the far right (" .. right .. " of " .. W .. ")")

-- A line where the strip ends and the page begins (Shweep, 8 Dec: "would an hr under guild,loot,player and export
-- maybe help a bit?"): edge to edge at the strip's last pixel, under the unsaved changes bar when it shows
M.Advance(0.2)
local strip, pl = CrownFallMain.pin.scroll, CrownFallMain.pinLine
local function lineAtBottom()
	local sy, ly = strip.points[1][5], pl.points[1][5]
	return pl:IsShown() and ly == sy - strip:GetHeight() + 1 and pl:GetHeight() == 1
end
check(lineAtBottom(), "on Settings, a line at the bottom of the strip")
check(pl.points[1][4] == 1 and pl.points[2][4] == -1, "from edge to edge, like the line under the raid bar")
local h = strip:GetHeight()
Main.draft.topN = 3
Main.Render()
M.Advance(0.2)
check(strip:GetHeight() > h and lineAtBottom(), "with unsaved changes, it's under their bar")
Main.DiscardDraft()
M.Advance(0.2)
Main.Open("lists")
M.Advance(0.2)
check(not pl:IsShown(), "no line on a page without the strip")

