-- 0.4.1: the countdown in the Loot Master's call box (found while making the 0.4.0 screenshots, 10 Dec). It was drawn
-- as "60 seconds left" in a space sized to those words. A second later the tick rewrote it as "Answers coming in. 59
-- seconds left.", words left over from 0.1.0-beta1, which wrapped onto three lines and ran over the rule below, in the
-- main window and in the popped-out bid panel. Now it keeps its words as it ticks and has the rest of the row to sit
-- in. Ada Brightwater runs a Raid of 10, laid out from the anchors as the game does (tools/preview.py's layout). Mock
-- results, not the game.
local M = require("cf_mock")
require("cf_preview").Live()
local R = require("raid_night")
local ns = R.Start(10)
local Main = ns.Main

local function line(where)
	local fs = Main.secsText
	check(fs and fs:IsShown(), where .. ": the countdown shows")
	if not (fs and fs:IsShown()) then return end
	local text = fs:GetText() or ""
	check(text:match("^%d+ seconds left$") ~= nil, where .. ": it says how many seconds are left, nothing more: " .. text)
	check(fs:GetStringWidth() <= fs:GetWidth(), where .. ": and it fits on one line ("
		.. fs:GetStringWidth() .. " in " .. fs:GetWidth() .. ")")
end

local call = R.Call(ns)
check(call and call.open, "the call is open")
for i = 1, 3 do R.Say(ns, R.raiders[i]) end
line("as the call opens")
M.Advance(2.5)
check(call.open, "still open a couple of seconds on")
line("after it ticks")

-- the bid panel popped out: the same call box in a narrower window
Main.PopOut(true)
M.Advance(0.2)
check(Main.PopShown(), "the bid panel is popped out")
line("popped out")
M.Advance(2)
line("popped out, after it ticks")

-- down to single figures
M.Advance(call.deadline - GetTime() - 8.5)
check(call.open, "still open with 9 seconds left")
line("with 9 seconds left")
