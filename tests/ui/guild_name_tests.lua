-- Decision 146 (Shweep, 9 Dec: "can guild name be colored: #3CE13F - but feel free to slightly tweak to better marry it
-- to the other colors of CrownFall"): the guild's name in the title bar is green, a touch softer than #3CE13F and
-- nearer CrownFall's mint green. Mock results, not the game.
local client = require("cf_client")
local M = require("cf_mock")
M.SetRoster({ { "Ada", "Brightwater", "PALADIN", 0 }, { "Bram", "Oakhart", "WARRIOR", 1 } })
M.SetGroup({})
M.instance = nil
local _, ns = client.Start()
local T, Main = ns.UI.T, ns.Main
M.Advance(2)

Main.Open("lists")
M.Advance(0.2)
local g = CrownFallMain.guild
check(g ~= nil, "the title bar has the guild's name")
check(g and g:GetText() == "<Barrow Deeps>", "it shows the guild's name in angle brackets")

local function hex(c) return string.format("%02x%02x%02x", math.floor(c[1] * 255 + 0.5), math.floor(c[2] * 255 + 0.5), math.floor(c[3] * 255 + 0.5)) end
local col = g and g.textColor
check(T.guild and hex(T.guild) == "4fd962", "the guild color is #4FD962")
check(col and hex(col) == "4fd962", "the guild's name is drawn in it")
check(col and hex(col) ~= hex(T.dim), "not in the dim grey it used to be")
-- green, and in the family of CrownFall's greens: green leads, red and blue stay well under it
check(col and col[2] > col[1] + 0.4 and col[2] > col[3] + 0.3, "it reads as green")
check(col and math.abs(col[2] - T.green[2]) < 0.1, "about as bright as CrownFall's own green")

for _, e in ipairs(M.errors) do print("error: " .. e) end
check(#M.errors == 0, "no errors caught")
