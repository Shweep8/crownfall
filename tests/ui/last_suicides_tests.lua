-- Decision 185 (Shweep, 9 Dec, with a screenshot of the Winner line: "instead of this the most recent 3 items and undo
-- buttons beside them (numbered and titled last 3 Suicides)", then "sorry forget hiding the loot title just able to
-- dismiss that message"). Ada Brightwater, the guild master, runs a Raid of 10. Mock results.
local M = require("cf_mock")
local R = require("raid_night")
local ns, G, r = R.Start(10)
local E, Main = ns.Engine, ns.Main
local UNDO_FIRST = "Something later moved the same Players. Undo that first."
local CALL_OPEN = "Not while a call for bids is open. Award or reset bids first."

-- an item up, a call, one raider says Need, and Ada awards it to them
local function round(id, name, needer)
	ns.Raid.AddByHand(M.Item(id, name, 4, 2, 7, "INVTYPE_WEAPON"))
	M.Advance(0.5)
	Main.Open("lists")
	M.Advance(0.2)
	M.Click(CrownFallMain, "^Call for bids$")
	M.Advance(0.3)
	local call = ns.Sync.call
	for _, n in ipairs(R.raiders) do R.Say(ns, n, n == needer and "N" or "P") end
	M.Advance(0.2)
	M.Click(CrownFallNeedOrPass, "^Pass$")
	M.Advance(0.5)
	assert(not call.open, "the call closed")
	Main.Render()
	M.Advance(0.1)
	M.Click(CrownFallMain, "^Award to " .. needer:match("^(%S+)") .. "$")
	M.Advance(0.5)
	Main.Render()
	M.Advance(0.1)
end

-- the rows in the box: { n, item } from the shown texts
local function rows()
	local out, texts = {}, {}
	for line in (M.Texts(CrownFallMain) .. "\n"):gmatch("(.-)\n") do texts[#texts + 1] = line end
	for i, t in ipairs(texts) do
		local n = t:match("^(%d)%.$")
		if n then out[#out + 1] = { n = tonumber(n), item = texts[i + 1] or "", sub = texts[i + 2] or "" } end
	end
	return out
end
local function undoButtons()
	local out = {}
	for _, b in ipairs(M.Find(CrownFallMain, "^Undo$", "Button")) do out[#out + 1] = b end
	table.sort(out, function(a, b) return select(5, a:GetPoint(1)) > select(5, b:GetPoint(1)) end)
	return out
end

check(not M.Texts(CrownFallMain):find("Last 3 Suicides", 1, true), "no box before the first Award")

-- one Award: the box, its title, a numbered row with the item and who got it, and who's next
round(90001, "Blade of the First", R.raiders[2])
local t = M.Texts(CrownFallMain)
check(t:find("Last 3 Suicides", 1, true), "the box is titled Last 3 Suicides")
check(not t:find("Winner line", 1, true), "the Winner line box is gone")
local rs = rows()
check(#rs == 1 and rs[1].n == 1 and rs[1].item:find("Blade of the First", 1, true), "one numbered row with the item: " .. #rs)
check(rs[1] and rs[1].sub:find(R.raiders[2] .. " on the Weapon List.", 1, true) and rs[1].sub:find("Next up:", 1, true),
	"under it, who got it on which List and who's next: " .. tostring(rs[1] and rs[1].sub))
check(M.Tips(CrownFallMain):find("Absent Players and hidden Guests stayed put.", 1, true), "who stayed put is in the (i)")
check(t:find("Loot", 1, true), "the Loot heading stays")
check(#M.Find(CrownFallMain, "^Undo the last Award$", "Button") == 0, "no second Undo while the box shows it")

-- four more: three Awards and an Award Without Suicide, newest first, three at most
round(90002, "Blade of the Second", R.raiders[5])
round(90003, "Blade of the Third", R.raiders[3])
ns.Raid.AddByHand(M.Item(90004, "Blade of the Fourth", 4, 2, 7, "INVTYPE_WEAPON"))
M.Advance(0.5)
local up = E.UpNow(G, r.id)
assert(ns.Record("AwardNoSuicide", r.id, up.key, "Passed. Nobody needed it", R.raiders[6], {}))
M.Advance(0.3)
Main.Render()
M.Advance(0.1)
rs = rows()
check(#rs == 3, "three rows at most: " .. #rs)
check(rs[1] and rs[1].item:find("Fourth", 1, true) and rs[2].item:find("Third", 1, true) and rs[3].item:find("Second", 1, true),
	"newest first, the oldest left out")
check(rs[1] and rs[1].sub == "Passed. Nobody needed it. Given to " .. R.raiders[6] .. ".", "an Award Without Suicide shows its note: "
	.. tostring(rs[1] and rs[1].sub))
check(rs[2] and not rs[2].sub:find("Next up", 1, true), "only the newest says who's next")

-- Undo beside each: the newest can be undone; an older one that a later Award moved past waits, and says why
local ub = undoButtons()
check(#ub == 3, "an Undo beside each row: " .. #ub)
check(ub[1] and ub[1]:IsEnabled(), "the newest can be undone")
check(ub[3] and not ub[3]:IsEnabled() and (ub[3].tipText == UNDO_FIRST), "an older one is greyed, and says to undo the later one first: "
	.. tostring(ub[3] and ub[3].tipText))

-- the copy icon gives each row's own winner line, without who's next on an older one
local copies = M.Find(CrownFallMain, "^Copy the winner line$", "Button")
check(#copies == 3, "a copy icon on each row")
table.sort(copies, function(a, b) return select(5, a:GetPoint(1)) > select(5, b:GetPoint(1)) end)
copies[2]:Click()
M.Advance(0.1)
local shown = CrownFallDialog:IsShown() and CrownFallDialog.box.edit:GetText() or ""
check(shown:find(R.raiders[3] .. " wins", 1, true) and not shown:find("Next up", 1, true), "the third Award's own line, no Next up: " .. shown)
CrownFallDialog:Hide()

-- Undo from the box asks first, then the row is gone
ub[1]:Click()
M.Advance(0.1)
check(CrownFallDialog:IsShown(), "Undo asks first")
M.Click(CrownFallDialog, "^Undo$")
M.Advance(0.3)
Main.Render()
M.Advance(0.1)
rs = rows()
check(rs[1] and rs[1].item:find("Third", 1, true) and #rs == 3 and rs[3].item:find("First", 1, true),
	"the undone one leaves the box, and the one before comes back in")

-- the X hides it until the next Award; Undo the last Award stands in for it
M.Click(CrownFallMain, "^Hide$")
M.Advance(0.1)
Main.Render()
M.Advance(0.1)
check(not M.Texts(CrownFallMain):find("Last 3 Suicides", 1, true), "the X hides the box")
check(M.Texts(CrownFallMain):find("Loot", 1, true), "the Loot heading stays")
check(#M.Find(CrownFallMain, "^Undo the last Award$", "Button") == 1, "Undo the last Award stands in for it")

-- an open call greys every Undo (the undone Award Without Suicide put the Fourth back up for bids)
check(E.UpNow(G, r.id).item.id == 90004, "the undone one's item is up again")
-- (shown again by hand here, to see its Undo buttons during the call)
Main.lastHidden = nil
Main.Open("lists")
M.Advance(0.2)
M.Click(CrownFallMain, "^Call for bids$")
M.Advance(0.3)
Main.Render()
M.Advance(0.1)
ub = undoButtons()
local allGrey = #ub == 3
for _, b in ipairs(ub) do if b:IsEnabled() or b.tipText ~= CALL_OPEN then allGrey = false end end
check(allGrey, "during a call, every Undo is greyed and says why")

-- the next Award brings the box back; when the line wasn't posted, it says so under the newest
local call = ns.Sync.call
ns.you.post = false
for _, n in ipairs(R.raiders) do R.Say(ns, n, n == R.raiders[7] and "N" or "P") end
M.Advance(0.2)
M.Click(CrownFallNeedOrPass, "^Pass$")
M.Advance(0.5)
check(not call.open, "the call closed")
Main.Render()
M.Advance(0.1)
M.Click(CrownFallMain, "^Award to " .. R.raiders[7]:match("^(%S+)") .. "$")
M.Advance(0.5)
Main.Render()
M.Advance(0.1)
t = M.Texts(CrownFallMain)
check(t:find("Last 3 Suicides", 1, true), "the next Award brings the box back")
check(t:find("Not posted", 1, true) and t:find("Post the winner in raid chat for me is turned off in Settings", 1, true), "it says the line wasn't posted, and why")
rs = rows()
check(rs[1] and rs[1].item:find("Fourth", 1, true) and rs[1].sub:find(R.raiders[7], 1, true), "the newest is first: "
	.. tostring(rs[1] and rs[1].item))
ns.you.post = true
