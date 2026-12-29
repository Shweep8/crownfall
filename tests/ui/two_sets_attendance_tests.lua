-- Decision 151 (Shweep, 9 Dec, asked "does attendance page work right if two raids are running and two diff list sets
-- at same time?", then "yes add ... the attendance fixes"): Cass runs Deadmines, Bram runs Shadowfang, and Pia is on
-- both List Sets, Present in Bram's. Attendance shows a Raid you're not in, read-only, in place of "No Raid running";
-- the page names its List Set; Pia's row on Deadmines says where she is, with no buttons; and the bar names each Raid.
-- Mock results, not the real game.
local client = require("cf_client")
local M = require("cf_mock")
local roster = { { "Ada", "Brightwater", "PALADIN", 0 }, { "Bram", "Oakhart", "WARRIOR", 1 }, { "Cass", "Wren", "PRIEST", 1 },
	{ "Cora", "Vell", "MAGE" }, { "Dain", "Holt", "ROGUE" }, { "Gwen", "Ash", "DRUID" }, { "Hale", "Stone", "SHAMAN" }, { "Pia", "Lark", "HUNTER" } }
M.SetRoster(roster)
M.SetGroup({})
M.instance = nil
local _, ns = client.Start()
local E, C, Main = ns.Engine, ns.Codec, ns.Main
local G = ns.Guild()
M.Advance(2)
local function people(list)
	local out = {}
	for _, n in ipairs(list) do for _, m in ipairs(roster) do if m[1] == n then out[#out + 1] = { name = m[1] .. " " .. m[2], class = m[3] } end end end
	return out
end
local sa = ns.Record("CreateSet", "Deadmines", { id = 36, name = "The Deadmines" }, nil, people({ "Ada", "Cass", "Cora", "Dain", "Pia" }), "paste").set.id
M.Advance(1)
local sb = ns.Record("CreateSet", "Shadowfang", { id = 33, name = "Shadowfang Keep" }, nil, people({ "Bram", "Gwen", "Hale", "Pia" }), "paste").set.id
M.Advance(1)
local function plain(s) return (tostring(s or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end
local function page() Main.Render(); M.Advance(0.2); return plain(M.Texts(CrownFallMain)) end

-- before any Raid: it names the List Set it's about
SlashCmdList.CROWNFALL("")
Main.sid = sa
Main.Open("attendance")
local t = page()
check(t:find("No Raid running in Deadmines. Start one to mark who's here.", 1, true), "no Raid yet: No Raid running in Deadmines")

-- the two Raids, from Cass's and Bram's copies
local BG = E.NewGuild(); BG.anchor = G.anchor
for _, e in ipairs(G.log) do BG.log[#BG.log + 1] = E.Copy(e) end
E.Rebuild(BG, M.now)
local function ctx(me) return { me = me, now = M.now, rank = 1, anchor = G.anchor } end
local rb = E.StartRaid(BG, ctx("Bram Oakhart"), sb, { id = 33, name = "Shadowfang Keep" }).raid
local st = {}
for _, n in ipairs({ "Bram Oakhart", "Gwen Ash", "Hale Stone", "Pia Lark" }) do st[E.PlayerOfChar(BG, n)] = "P" end
E.SetStatus(BG, ctx("Bram Oakhart"), rb, st)
local ra = E.StartRaid(BG, ctx("Cass Wren"), sa, { id = 36, name = "The Deadmines" }).raid
st = {}
for _, n in ipairs({ "Cass Wren", "Cora Vell", "Dain Holt" }) do st[E.PlayerOfChar(BG, n)] = "P" end
E.SetStatus(BG, ctx("Cass Wren"), ra, st)
local by = {}
for _, e in ipairs(BG.log) do if not G.byId[e.id] then by[e.rec] = by[e.rec] or {}; table.insert(by[e.rec], e) end end
for rec, list in pairs(by) do ns.Sync:OnComm("CrownFall", "E|-|" .. C.PackEntries(list), "GUILD", (rec:gsub(" ", "-"))) end
M.Advance(1)
check(#E.Running(G, ns.Now()) == 2, "two Raids run, on two List Sets")

-- 1. Ada is in neither group: the Raid on the List Set she's looking at, read-only
t = page()
check(not t:find("No Raid running", 1, true), "outside both groups: not No Raid running")
check(not t:find("Last Raid", 1, true), "and tonight's Raid isn't shown as the last one")
check(t:find("Read-only. You're not in Cass Wren's group.", 1, true), "read-only, and why")
check(t:find("Who's in Cass Wren's group tonight, in Deadmines.", 1, true), "whose group and which List Set")
check(t:find("Cora Vell", 1, true) and t:find("Dain Holt", 1, true), "Cass's Players are listed")
check(not t:find("Not in the raid group", 1, true) and not t:find("In the raid group", 1, true), "no lines about Ada's own group, which isn't theirs")
check(t:find("Running now: Bram Oakhart's and Cass Wren's Raids.", 1, true), "the bar names each Raid, in the order they started")
check(#M.Find(CrownFallMain, "^Present$", "Button") == 0, "no status buttons for someone outside the group")
-- the other List Set: Bram's Raid
Main.sid = sb
t = page()
check(t:find("Who's in Bram Oakhart's group tonight, in Shadowfang.", 1, true), "on Shadowfang: Bram's group")
check(t:find("Gwen Ash", 1, true) and t:find("Pia Lark", 1, true), "with Bram's Players")

-- 2. Ada in Cass's group, looking at Shadowfang: the page shows her own Raid and says which List Set
M.SetGroup({ roster[3], roster[4], roster[5] }, true)
M.Advance(1)
t = page()
check(t:find("Who's here tonight in Deadmines.", 1, true), "in Cass's group with Shadowfang picked: the page says Deadmines")
check(t:find("Read-only. Only officers can change these.", 1, true), "read-only, as before")

-- 3. Ada runs her own Raid on Deadmines: Pia, in Bram's Shadowfang Raid, says so and has no buttons
Main.sid = sa
check(ns.Raid.Start(sa), "Ada starts a second group's Raid on Deadmines")
M.Advance(0.5)
t = page()
check(t:find("Who's here tonight in Deadmines.", 1, true), "Ada's own Raid, on Deadmines")
check(t:find("In Bram Oakhart's Shadowfang group tonight", 1, true), "Pia's row says she's in Bram's Shadowfang group")
check(t:find("In Cass Wren's group tonight", 1, true), "Cass's group on the same List Set still says so")
local function rowOf(name)
	local hit
	local function walk(f)
		if hit or not f.shown then return end
		if f.name and f.seg and f.name.text and plain(f.name.text):find(name, 1, true) then hit = f; return end
		for _, c in ipairs(f.children) do walk(c) end
		if f.child then walk(f.child) end
	end
	walk(CrownFallMain)
	return hit
end
local pia = rowOf("Pia Lark")
check(pia and pia.other.shown and not pia.seg[1].shown and not pia.seg[2].shown and not pia.seg[3].shown,
	"Pia has the Other group tag and no Present, Waitlist or Absent")
local ada = rowOf("Ada Brightwater")
check(ada and ada.seg[1].shown, "Ada's own Players still have their buttons")

for _, e in ipairs(M.errors) do print("error: " .. e) end
check(#M.errors == 0, "no errors caught")
