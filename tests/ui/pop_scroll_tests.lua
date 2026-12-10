-- Decisions 183 and 188 (Shweep, 9 Dec: "scroll of bids window doesn't let you scroll fully unless you make the bids
-- popout taller", and a screenshot where Award Without Suicide ran past the pop-out's right edge). The mock keeps the
-- game's own scroll limit here (scrollClamp): it's worked out from the page when the scroll frame's size changes or
-- it's told the page changed, and the scroll stops there. Mock results, not the game.
local M = require("cf_mock")
local R = require("raid_night")
M.scrollClamp = true
local ns, G, r = R.Start(20)
local UI = ns.UI

-- the shared scroll: the limit follows the page as it grows and as it shrinks
local host = CreateFrame("Frame", nil, UIParent)
local s = UI.Scroll(host)
local page = CreateFrame("Frame", nil, s)
page:SetSize(200, 50)
s:SetScrollChild(page)
s:SetSize(200, 100)
page:SetHeight(500)
UI.ScrollUpdate(s)
check(s.range == 400, "a page grown to 500 in a scroll 100 tall scrolls 400 (" .. tostring(s.range) .. ")")
UI.ScrollBy(s, 1000)
check(s:GetVerticalScroll() == 400, "and the wheel takes it all the way down, the game's own limit too (" .. s:GetVerticalScroll() .. ")")
page:SetHeight(60)
UI.ScrollUpdate(s)
check(s.range == 0, "once the page fits, there's nothing to scroll (" .. tostring(s.range) .. ")")
check(s:GetVerticalScroll() == 0, "and it's back at the top")

-- the pop-out: opened short, then a call for bids makes the page long
ns.Main.Open("lists")
M.Advance(0.2)
ns.Main.PopOut(true)
M.Advance(0.3)
local pop = CrownFallBids
local sc = pop.body.scroll
sc:SetHeight(pop:GetHeight() - 56)   -- as the game lays it out: below the title bar, above the grip
ns.Main.RenderPop()
local before = sc.range
ns.Raid.AddByHand(M.Item(2575, "Red Wool Cloak", 2, 2, 7, "INVTYPE_CLOAK"))
M.Advance(0.5)
M.Click(pop, "^Call for bids$")
M.Advance(0.3)
for i, name in ipairs(R.raiders) do R.Say(ns, name, i <= 2 and "N" or "P") end
M.Click(CrownFallNeedOrPass, "^Pass$")
M.Advance(0.5)
ns.Main.RenderPop()
local page2 = pop.body.content:GetHeight()
local want = page2 - sc:GetHeight()
check(want > 100 and sc.range == want, "the call made the page longer than the window, and the limit follows it (" .. tostring(sc.range) .. " of " .. want .. ", " .. tostring(before) .. " before)")
for _ = 1, 40 do sc.scripts.OnMouseWheel(sc, -1) end
check(sc:GetVerticalScroll() == want, "the wheel reaches the bottom of the page without making the window taller (" .. sc:GetVerticalScroll() .. " of " .. want .. ")")

-- the grip: let go, and the limit is worked out again for the new height
local cy = 400
_G.GetCursorPosition = function() return 600, cy end
pop.grip.scripts.OnMouseDown(pop.grip)
cy = 300
pop.grip.scripts.OnUpdate(pop.grip, 0.1)
sc:SetHeight(pop:GetHeight() - 56)
pop.grip.scripts.OnMouseUp(pop.grip)
check(sc.range == math.max(0, page2 - sc:GetHeight()), "after the grip, the limit fits the new height (" .. tostring(sc.range) .. ")")

-- every shown button in the pop-out stays inside its page (decision 188)
local b = pop.body
local edge = b.pad + b:Avail()
local function outside()
	local out = {}
	for _, f in ipairs(b.content.children) do
		if f.shown and f.kind == "Button" then
			for _, p in ipairs(f.points) do
				if p[1] == "TOPLEFT" and p[2] == b.content and p[4] + f:GetWidth() > edge + 0.5 then
					out[#out + 1] = string.format("%s ends at %d", f.fontString and f.fontString.text or "?", p[4] + f:GetWidth())
				end
			end
		end
	end
	return out
end
local o = outside()
check(#o == 0, "every button fits inside the pop-out's page, " .. edge .. " wide: " .. table.concat(o, ", "))
local awn = M.Find(pop, "^Award Without Suicide$", "Button")[1]
check(awn and awn:IsShown(), "Award Without Suicide is there")
