-- Decision 176 (Shweep, 9 Dec: "copy for discord, shuffle and + new list should be frozen at bottom for Lists when
-- scrolling"): on the Lists, Copy for Discord, Shuffle and + New List sit in a strip under the page that doesn't
-- scroll, under the left side only when the bid panel shows. Other pages have no such strip. Ada, the guild master,
-- with a List Set of 30. Mock results: CrownFall against the mock client, not the real game.
local client = require("cf_client")
local M = require("cf_mock")
local roster = { { "Ada", "Brightwater", "PALADIN", 0 }, { "Bram", "Oakhart", "WARRIOR", 1 } }
local first = { "Cora", "Dain", "Esme", "Fynn", "Gale", "Hale", "Ines", "Joss", "Kade", "Lark", "Mira", "Nell", "Odo",
	"Pell", "Quin", "Rhea", "Sage", "Tarn", "Uma", "Veda", "Wren", "Xan", "Yara", "Zed", "Abel", "Bree", "Cael", "Dova" }
for _, n in ipairs(first) do roster[#roster + 1] = { n, "Testa", "MAGE" } end
M.SetRoster(roster)
M.SetGroup({ { "Bram", "Oakhart", "WARRIOR" } })
M.instance = { name = "Molten Core", type = "raid", id = 409 }
local _, ns = client.Start()
local Main = ns.Main
local names = {}
for _, m in ipairs(M.roster) do names[#names + 1] = { name = m.name, class = m.class } end
local set = ns.Record("CreateSet", "Molten Core", { id = 409, name = "Molten Core" }, nil, names, "paste")
SlashCmdList.CROWNFALL("")
Main.sid = set.set.id
Main.Open("lists")
M.Advance(0.2)
local win = CrownFallMain
local strip, page = win.pinBottom.scroll, win.left.scroll
local function inStrip(word) return #M.Find(win.pinBottom.content, word, "Button") == 1 end
local function inPage(word) return #M.Find(win.left.content, word, "Button") > 0 end
check(strip:IsShown(), "the Lists have a strip under the page")
check(inStrip("^Copy for Discord$") and inStrip("^Shuffle$") and inStrip("New List$"), "Copy for Discord, Shuffle and + New List are in it")
check(not inPage("^Copy for Discord$") and not inPage("^Shuffle$") and not inPage("New List$"), "and not in the page that scrolls")
local function bottomOf(f) for _, p in ipairs(f.points) do if p[1] == "BOTTOMRIGHT" then return p[5], p[4] end end end
local pageBottom = bottomOf(page)
local stripBottom = strip.points[1][5]
check(pageBottom == stripBottom + strip:GetHeight(), "the page ends where the strip starts (" .. tostring(pageBottom) .. ")")
check(win.pinBottomLine:IsShown(), "with a line above the strip")
local _, stripRight = bottomOf(strip)
check(stripRight == -9 or stripRight == -1 or stripRight <= -1, "across the window with no bid panel")

-- scrolled to the end of a long List, the buttons are where they were
page:SetVerticalScroll(400)
Main.Render()
M.Advance(0.1)
check(strip:IsShown() and inStrip("^Copy for Discord$"), "scrolled, the buttons stay put")
page:SetVerticalScroll(0)

-- with a Raid running, the bid panel takes the right: the strip stays under the left side only
Main.StartRaid(set.set.id)
M.Advance(0.5)
Main.Open("lists")
M.Advance(0.2)
check(Main.HasPanel(), "the bid panel shows")
local _, right = bottomOf(strip)
local W = win:GetWidth()
check(right == -(Main.PanelWidth(W) + 10), "the strip ends where the bid panel starts (" .. tostring(right) .. ")")
check(bottomOf(page) == strip.points[1][5] + strip:GetHeight(), "and the page still ends where it starts")

-- the Copy for Discord in the strip works
M.Click(win.pinBottom.content, "^Copy for Discord$")
M.Advance(0.1)
check(CrownFallDialog and CrownFallDialog:IsShown(), "Copy for Discord opens its box")
CrownFallDialog:Hide()

-- other pages: no strip
Main.Open("attendance")
M.Advance(0.2)
check(not strip:IsShown() and not win.pinBottomLine:IsShown(), "Attendance has no strip under the page")
check(bottomOf(page) == stripBottom, "and its page goes down to the footer")
Main.Open("lists")
M.Advance(0.2)
check(strip:IsShown(), "back on the Lists, the strip is back")
