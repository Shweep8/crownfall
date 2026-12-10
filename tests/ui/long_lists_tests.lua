-- Decision 167 (Shweep, 9 Dec: "can we have something like a +10 more and allow optional expanding?", "scrolling is
-- allowed, so window can stay a usable size", "buttons tho should be wrapped around the scrolling list, except any that
-- need to be inline"): in a raid of 40, the call box's long lists show 10 names and "+N more", which opens the rest, and
-- Show fewer closes it. The raiders scroll by themselves between the status line and the call's own buttons, which stay
-- put, and a raider's own buttons scroll with their row. Ada's Need or Pass window cuts its long list the same way.
-- Mock results: CrownFall against the mock client, not the real game.
local M = require("cf_mock")
local R = require("raid_night")
local ns, G = R.Start(40)
local E, Main, UI = ns.Engine, ns.Main, ns.UI
local call = R.Call(ns)

-- 36 raiders' copies hear the call; 13 Pass and 23 are still deciding; 3 have no CrownFall
local waiting, passed = { "Ada Brightwater" }, {}
for i, name in ipairs(R.raiders) do
	if i <= 13 then R.Say(ns, name, "P"); passed[#passed + 1] = name
	elseif i <= 36 then R.Say(ns, name); waiting[#waiting + 1] = name end
end
-- the call waits a few seconds for raiders' copies before counting the last 3 as without CrownFall (decision 189)
M.Advance(ns.Sync.ACK_WAIT)
Main.Render()
M.Advance(0.1)

local function texts() return M.Texts(CrownFallMain) end
-- names in the call box's raiders (the Lists table beside it has everyone)
local function shown(names)
	local part = CrownFallMain.right.pools.nested and CrownFallMain.right.pools.nested[1]
	local n, t = 0, part and M.Texts(part) or ""
	for _, name in ipairs(names) do if t:find(name, 1, true) then n = n + 1 end end
	return n
end
local function more(root)
	local out = {}
	for _, b in ipairs(M.Find(root or CrownFallMain, "^%+%d+ more$", "Button")) do out[#out + 1] = tonumber(b.text:match("%d+")) end
	table.sort(out)
	return out
end

check(shown(waiting) == 10, "Waiting on shows 10 of its 24 names (" .. shown(waiting) .. ")")
check(shown(passed) == 10, "Passed shows 10 of its 13 (" .. shown(passed) .. ")")
local m = more()
check(#m == 2 and m[1] == 3 and m[2] == 14, "each says how many more: +14 more and +3 more")

-- Ada's Need or Pass window: 13 Passed, 10 shown and +3 more
local npw = CrownFallNeedOrPass
check(npw and npw.shown, "Ada's Need or Pass window is up")
local function npShown() local n = 0; for _, name in ipairs(passed) do if (npw.answers.text or ""):find(name, 1, true) then n = n + 1 end end return n end
check(npShown() == 10, "it shows 10 of the 13 who passed (" .. npShown() .. ")")
check(npw.more.shown and npw.more.text == "+3 more", "and +3 more under them")
npw.more:Click()
check(npShown() == 13 and npw.more.text == "Show fewer", "+3 more opens all 13, then Show fewer")
npw.more:Click()
check(npShown() == 10 and npw.more.text == "+3 more", "Show fewer closes it")

-- the call's own buttons stay put around the raiders, who scroll by themselves
local right = CrownFallMain.right
local holder = right.pools.nested and right.pools.nested[1]
check(holder and holder.shown, "the raiders are in a part of their own")
check(holder and holder.h <= Main.CALL_LIST_H, "no taller than " .. Main.CALL_LIST_H)
local close = M.Find(CrownFallMain, "^Close now$", "Button")[1]
check(close and close.parent == right.content, "Close now isn't in the scrolling part")
local np = M.Find(CrownFallMain, "^Show Need or Pass$", "Button")[1]
check(not np or np.parent == right.content, "nor Show Need or Pass")
local need = M.Find(CrownFallMain, "^Need$", "Button")[1]
check(need and need.parent == holder.body.content, "a raider's + Need scrolls with their row")
local status
for _, fs in ipairs(right.pools.text or {}) do if fs.shown and fs.text == "Call for bids open" then status = fs end end
check(status and status.parent == right.content, "the status line stays put too")

-- open Waiting on: every name, then Show fewer
M.Click(CrownFallMain, "^%+14 more$")
M.Advance(0.1)
check(shown(waiting) == 24, "+14 more opens every name (" .. shown(waiting) .. ")")
check(shown(passed) == 10, "Passed stays as it was")
check(#M.Find(CrownFallMain, "^Show fewer$", "Button") == 1, "Show fewer closes it again")
holder = right.pools.nested[1]
local s = holder.body.scroll
check(holder.h == Main.CALL_LIST_H and (s.range or 0) > 0, "the open list scrolls inside the call box")
check(holder.body.scroll.bar.shown, "with a scroll bar")
check(M.Find(CrownFallMain, "^Close now$", "Button")[1].parent == right.content, "and Close now still stays put")

-- the wheel: once the raiders have scrolled to their end, the right side scrolls on
local outer = right.scroll
UI.ScrollUpdate(outer)
check((outer.range or 0) > 0, "the right side scrolls too, so the window keeps its size")
outer:SetVerticalScroll(0)
s:SetVerticalScroll(0)
s:GetScript("OnMouseWheel")(s, -1)
check((s:GetVerticalScroll() or 0) > 0 and (outer:GetVerticalScroll() or 0) == 0, "the wheel scrolls the raiders first")
s:SetVerticalScroll(s.range)
s:GetScript("OnMouseWheel")(s, -1)
check((outer:GetVerticalScroll() or 0) > 0, "at their end it scrolls the right side")
s:GetScript("OnMouseWheel")(s, 1)
check((s:GetVerticalScroll() or 0) < s.range, "back up, the raiders scroll first")
outer:SetVerticalScroll(0)

M.Click(CrownFallMain, "^Show fewer$")
M.Advance(0.1)
check(shown(waiting) == 10 and #more() == 2, "Show fewer: 10 names and +14 more again")

-- Close now: who hadn't answered is under Didn't answer, cut short on its own
M.Click(CrownFallMain, "^%+14 more$")
M.Advance(0.1)
M.Click(CrownFallMain, "^Close now$")
M.Advance(0.3)
Main.Render()
check(texts():find("Didn't answer", 1, true) ~= nil, "after Close now, Didn't answer")
check(shown(waiting) == 10, "it shows 10 of its 24, whatever Waiting on was (" .. shown(waiting) .. ")")
