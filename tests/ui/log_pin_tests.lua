-- Decision 175 (Shweep, 9 Dec: "search and filter should be frozen at top of log for scrolling"): on the Log, Find,
-- the Filter button and the Filter's chips sit in the strip above the page that doesn't scroll, as Settings' sub tabs
-- do. The page starts under the strip, a shadow shows once it has scrolled, and typing in Find keeps the keyboard
-- through every redraw. Ada, the guild master. Mock results: CrownFall against the mock client, not the real game.
local client = require("cf_client")
local M = require("cf_mock")
M.SetRoster({ { "Ada", "Brightwater", "PALADIN", 0 }, { "Bram", "Oakhart", "WARRIOR", 1 }, { "Cora", "Vell", "MAGE" },
	{ "Dain", "Holt", "ROGUE" } })
local _, ns = client.Start()
local Main = ns.Main
local names = {}
for _, m in ipairs(M.roster) do names[#names + 1] = { name = m.name, class = m.class } end
local set = ns.Record("CreateSet", "Molten Core", { id = 409, name = "Molten Core" }, nil, names, "paste")
SlashCmdList.CROWNFALL("")
Main.sid = set.set.id
-- a Log long enough to scroll: Shuffle a few times
for _ = 1, 6 do ns.Record("Shuffle", set.set.id, nil) end
M.Advance(0.2)
Main.Open("log")
M.Advance(0.2)
local win = CrownFallMain
local strip, page = win.pin.scroll, win.left.scroll
check(strip:IsShown(), "the Log has a strip that stays put")
local find = M.Find(win.pin.content, "Filter", "Button")[1]
check(win.pin.pools.edit and win.pin.pools.edit[1] and win.pin.pools.edit[1]:IsShown(), "Find is in it")
check(find ~= nil, "so is the Filter button")
check(#M.Find(win.left.content, "^Filter", "Button") == 0, "and neither is in the page that scrolls")
local function topOf(f) return f.points[1][5] end
check(topOf(page) == topOf(strip) - strip:GetHeight(), "the page starts under the strip")
check(win.pinLine:IsShown(), "with the line under it")

-- scrolled: the strip stays, with its shadow
page:SetVerticalScroll(80)
if page.onScroll then page.onScroll() end
check(strip:IsShown() and win.pinShade:IsShown(), "scrolled, the strip stays and its shadow shows")
page:SetVerticalScroll(0)
if page.onScroll then page.onScroll() end

-- a Filter choice brings its chip into the strip, which grows, and the page moves down with it
local h = strip:GetHeight()
Main.log.just = true
Main.Render()
M.Advance(0.1)
check(#M.Find(win.pin.content, "^Just me", "Button") == 1, "the Filter's chip is in the strip")
check(strip:GetHeight() > h and topOf(page) == topOf(strip) - strip:GetHeight(), "the strip grows and the page starts under it")
Main.log.just = false

-- typing in Find keeps the keyboard through the redraws
local box = win.pin.pools.edit[1]
box:SetFocus()
box:Type("Bram")
M.Advance(0.2)
Main.Render()
M.Advance(0.2)
check(box:HasFocus() and box:GetText() == "Bram" and Main.log.find == "Bram", "typing in Find keeps the keyboard and the text")
box:ClearFocus()
Main.log.find = ""

-- another page: no strip; back on the Log, it's there
Main.Open("lists")
M.Advance(0.2)
check(not strip:IsShown() and not win.pinLine:IsShown(), "the Lists have no strip")
Main.Open("log")
M.Advance(0.2)
check(strip:IsShown(), "back on the Log, the strip is back")
