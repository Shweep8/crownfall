-- The loot rules (decisions 102 to 104): the guild's lowest quality for the loot queue, Always and Never for single
-- items, and how each copy reads them. Real files, no mock client.
local core = require("cf_core")
local ns = core.load()
local E, C = ns.Engine, ns.Codec

local function item(id, q) return { id = id, name = "Item " .. id, q = q, class = 4, sub = 1, loc = "INVTYPE_CHEST" } end

-- the default: Rare and better (decision 102)
do
	local G, ctx, sid = core.guild(ns, { "P1", "P2" })
	check(G.settings.minQuality == 3, "the guild's lowest quality starts at Rare")
	ctx.now = ctx.now + 10
	local rid = assert(E.StartRaid(G, ctx, sid, { id = 1, name = "Barrow Deeps" })).raid
	local r = G.raids[rid]
	check(r.fixed.minQuality == 3, "a Raid starts with the lowest quality fixed")
	check(E.LootWanted(G, r, item(1, 2)) == false, "an Uncommon item stays out")
	check(E.LootWanted(G, r, item(2, 3)) == true, "a Rare joins")
	check(E.LootWanted(G, r, item(3, 4)) == true, "an Epic joins")
	check(E.LootWanted(G, r, item(4, 5)) == true, "a Legendary joins")
	check(E.LootWanted(G, r, item(5, 2), 3) == true, "the quality the loot window gave counts over the item's own")
	local want, why = E.LootWanted(G, r, { id = 6 })
	check(want == true and why == "unknown", "an item whose quality can't be told joins, so nothing sought after is lost unseen")
	check(E.LootWanted(G, r, nil) == false and E.LootWanted(G, r, {}) == false, "no item, nothing joins")

	-- the rule is fixed while a Raid runs
	ctx.now = ctx.now + 5
	local e, why2 = E.ChangeSetting(G, ctx, "minQuality", 4)
	check(e == nil and why2 == "locked", "the lowest quality can't change while a Raid runs")
	-- Always and Never can (decision 103)
	ctx.now = ctx.now + 1
	check(E.SetLootRule(G, ctx, item(1, 2), "always") ~= nil, "Always can be set while a Raid runs")
	check(E.LootWanted(G, r, item(1, 2)) == true, "an Uncommon set to Always joins")
	ctx.now = ctx.now + 1
	check(E.SetLootRule(G, ctx, item(3, 4), "never") ~= nil, "Never too")
	check(E.LootWanted(G, r, item(3, 4)) == false, "an Epic set to Never stays out")
	check(E.LootWanted(G, r, item(3, 5), 5) == false, "Never wins over any quality")
	local again, why3 = E.SetLootRule(G, ctx, item(3, 4), "never")
	check(again == nil and why3 == "no-change", "setting it again changes nothing")
	ctx.now = ctx.now + 1
	check(E.SetLootRule(G, ctx, item(3, 4), "always") ~= nil, "Never can become Always")
	check(G.lootRules["3"].mode == "always", "one rule per item: the newest")
	ctx.now = ctx.now + 1
	check(E.SetLootRule(G, ctx, item(3, 4), nil) ~= nil, "a rule can be taken away")
	check(G.lootRules["3"] == nil and E.LootWanted(G, r, item(3, 4)) == true, "then the item goes by its quality again")
	local none, why4 = E.SetLootRule(G, ctx, nil, "always")
	check(none == nil and why4 == "no-item", "no item, no rule")

	-- the Log says it in words
	local lines = {}
	for _, x in ipairs(G.log) do if x.k == "loot-rule" then lines[#lines + 1] = C.Describe(G, x) end end
	check(lines[1] == "Item 1 always joins the loot queue now.", "Always in the Log: " .. tostring(lines[1]))
	check(lines[2] == "Item 3 never joins the loot queue now.", "Never in the Log: " .. tostring(lines[2]))
	check(lines[4] == "Item 3 goes by the lowest quality for the loot queue again.", "taken away in the Log: " .. tostring(lines[4]))
	check(C.KIND["loot-rule"] == "Loot exception", "its kind has a name")
	local start = G.byId[r.started]
	check(C.Describe(G, start):find("Loot from Rare up.", 1, true), "the Raid's start says the lowest quality it runs on")

	-- trash loot in the Log
	ctx.now = ctx.now + 1
	local t = assert(E.AddLoot(G, ctx, rid, { trash = true }, { item(7, 3) }))
	check(C.Describe(G, t) == "From trash: Item 7.", "trash loot in the Log: " .. C.Describe(G, t))
	check(E.Queue(G, rid)[1].boss.trash, "trash loot joins the queue in its turn")

	-- after the Raid, the lowest quality can change, and the next Raid runs on the new one
	ctx.now = ctx.now + 1
	assert(E.EndRaid(G, ctx, rid))
	ctx.now = ctx.now + 1
	check(E.ChangeSetting(G, ctx, "minQuality", 4) ~= nil, "Epic, once no Raid runs")
	check(E.ChangeSetting(G, ctx, "minQuality", 5) == nil and E.ChangeSetting(G, ctx, "minQuality", 1) == nil,
		"only Uncommon, Rare or Epic")
	local _, w = C.SettingWords("minQuality", 4)
	check(w == "Epic", "the setting in words")
	ctx.now = ctx.now + 10
	local rid2 = assert(E.StartRaid(G, ctx, sid, { id = 1, name = "Barrow Deeps" })).raid
	check(E.LootWanted(G, G.raids[rid2], item(2, 3)) == false, "the next Raid leaves a Rare out")
	check(E.LootWanted(G, G.raids[rid2], item(1, 2)) == true, "Always still wins")
	ctx.now = ctx.now + 1
	assert(E.EndRaid(G, ctx, rid2))

	-- every copy reads the same rules from the Log
	local O = E.NewGuild()
	O.anchor = G.anchor
	for _, x in ipairs(G.log) do E.Add(O, E.Copy(x), ctx.now) end
	E.Rebuild(O, ctx.now)
	check(O.settings.minQuality == 4 and O.lootRules["1"].mode == "always" and O.lootRules["3"] == nil,
		"another copy has the same lowest quality and exceptions")

	-- Reset puts the lowest quality back to Rare; the exceptions stay
	ctx.now = ctx.now + 1
	assert(core.reset(ns, G, ctx))
	check(G.settings.minQuality == 3 and G.lootRules["1"] ~= nil, "Reset: Rare again, the exceptions kept")
end

-- a Raid started before decision 102 runs on the guild's setting as it is
do
	local G, ctx, sid = core.guild(ns, { "P1" })
	ctx.now = ctx.now + 10
	local rid = assert(E.StartRaid(G, ctx, sid, { id = 1, name = "Barrow Deeps" })).raid
	G.raids[rid].fixed.minQuality = nil
	check(E.LootWanted(G, G.raids[rid], item(1, 3)) == true and E.LootWanted(G, G.raids[rid], item(2, 2)) == false,
		"an older Raid goes by the guild's lowest quality")
end

-- damaged entries: the mode is a word
do
	local now = 1800000000
	local bad = { id = "x1", k = "loot-rule", rec = "Ada Brightwater", t = now, item = { id = 5 }, mode = 3 }
	local ok, why = E.ValidEntry(bad, now)
	check(not ok and why == "mode", "a loot exception whose mode isn't a word is refused")
	local G = E.NewGuild()
	E.Rebuild(G, now)
	local odd = { id = "x2", k = "loot-rule", rec = "Ada Brightwater", t = now, item = { id = 5 }, mode = "sometimes" }
	check(E.Add(G, odd, now), "an unknown mode is a valid entry")
	E.Rebuild(G, now)
	check(G.lootRules["5"] == nil, "and reads as no exception")
end
