-- Decision 140 (Shweep, 8 Dec, on Ask about items that aren't their armor type: "maybe we at least word it a bit
-- better?", then "choice A for first one"): the setting says what it lets raiders do, with an example, and the Log
-- uses the same words. Mock results, not the game.
local client = require("cf_client")
local M = require("cf_mock")
M.SetRoster({ { "Ada", "Brightwater", "PALADIN", 0 }, { "Bram", "Oakhart", "WARRIOR", 1 }, { "Cora", "Vell", "MAGE" } })
M.SetGroup({})
M.instance = nil
local _, ns = client.Start()
local C, Main = ns.Codec, ns.Main
local G = ns.Guild()
M.Advance(2)

local function plain(s) return (tostring(s or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end

Main.Open("settings", "guild")
M.Advance(0.2)
local t = plain(M.Texts(CrownFallMain))
check(t:find("Let raiders Need armor that isn't their type", 1, true), "Settings names the setting by what it lets raiders do")
check(t:find("Like mail for a paladin. When it's off, CrownFall passes for them, the same as items they can't use. When it's on, they're asked, and their window says \"Not your armor type.\" in red.", 1, true),
	"the line under it gives an example and says what off and on do")
check(not t:find("Ask about items that aren't their armor type", 1, true), "the old name is gone")
check(not t:find("with a red line saying so", 1, true), "and so is the old line")

-- the Log and the Reset confirm name it the same way
local name = C.SettingWords("askArmor", false)
check(name == "Let raiders Need armor that isn't their type", "a changed setting in the Log uses the new name")
check(C.SettingLine(G, "askArmor", false, true) == "Let raiders Need armor that isn't their type: off (was on).", "and so does the Reset confirm")

-- Raid started: what's fixed for the Raid says it in a sentence, not on or off
local function started(ask)
	return plain(C.Describe(G, { k = "raid-start", id = "x1", set = "none", fixed = { topN = 5, answerTime = 60, legendaryLC = true, askArmor = ask } }))
end
-- decision 164 (batch 5, E9 A): each part the way Settings says it
check(started(true):find("Fixed for this Raid: new members and Guests start below the top 5, 60 seconds to answer, legendary items are LC and raiders can Need other armor types.", 1, true),
	"on: raiders can Need other armor types")
check(started(false):find("Fixed for this Raid: new members and Guests start below the top 5, 60 seconds to answer, legendary items are LC and raiders can't Need other armor types.", 1, true),
	"off: raiders can't Need other armor types")
check(not started(true):find("ask about other armor types", 1, true), "no more ask about other armor types on or off")

for _, e in ipairs(M.errors) do print("error: " .. e) end
check(#M.errors == 0, "no errors caught")
