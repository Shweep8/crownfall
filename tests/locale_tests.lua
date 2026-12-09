-- The words: every L["..."] in CrownFall's files is in Locale/enUS.lua with its own text, enUS.lua holds nothing
-- the code no longer uses (day and month names are looked up by name), and no shipped file has an em dash.
local EM = "\226\128\148"
local files = {}
for line in io.lines("CrownFall/CrownFall.toc") do
	if line ~= "" and not line:find("^##") and not line:find("^Libs") then files[#files + 1] = "CrownFall/" .. line:gsub("\\", "/") end
end
local used, byName = {}, {}
for _, n in ipairs({ "Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec" }) do byName[n] = true end
for _, path in ipairs(files) do
	local f = assert(io.open(path, "rb"))
	local text = f:read("*a")
	f:close()
	check(not text:find(EM, 1, true), path .. " has no em dash")
	if not path:find("Locale/") then
		-- a key is read as Lua reads it: \" is a quote and \\ a backslash (decision 140's line quotes a red line)
		for k in text:gmatch('L%["(.-)"%]') do used[(k:gsub('\\(["\\])', "%1"))] = true end
	end
end
local ns = {}
assert(loadfile("CrownFall/Locale/enUS.lua"))("CrownFall", ns)
local L = ns.L
local missing, stale = {}, {}
for k in pairs(used) do if rawget(L, k) ~= k then missing[#missing + 1] = k end end
for k in pairs(L) do if not used[k] and not byName[k] then stale[#stale + 1] = k end end
table.sort(missing); table.sort(stale)
check(#missing == 0, "every word the code uses is in enUS.lua (missing: " .. table.concat(missing, " | ") .. "); run python3 tools/make_locale.py")
check(#stale == 0, "enUS.lua holds no unused words (" .. table.concat(stale, " | ") .. "); run python3 tools/make_locale.py")
check(L["something never written"] == "something never written", "a missing key shows as itself")
-- decision 160 (Shweep: "'in combat' is the correct terminology not still fighting"): no word players see says fight
local fights = {}
for k in pairs(used) do if k:lower():find("fight") then fights[#fights + 1] = k end end
table.sort(fights)
check(#fights == 0, "players read \"in combat\", never \"fight\" (" .. table.concat(fights, " | ") .. ")")
for _, path in ipairs({ "CrownFall/CHANGELOG.md", "CrownFall/CrownFall.toc", "CrownFall/Libs/README.txt" }) do
	local f = io.open(path, "rb")
	check(f ~= nil, path .. " exists")
	if f then check(not f:read("*a"):find(EM, 1, true), path .. " has no em dash"); f:close() end
end
