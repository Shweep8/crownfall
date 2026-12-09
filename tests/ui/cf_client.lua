-- Loads CrownFall into the mock client the way the game does: every file in the TOC's order, each given the addon's
-- name and its private table. Returns the mock and the namespace.
local M = require("cf_mock")
local C = {}

function C.TocFiles()
	local files = {}
	for line in io.lines("CrownFall/CrownFall.toc") do
		if line ~= "" and not line:find("^##") then files[#files + 1] = (line:gsub("\\", "/")) end
	end
	return files
end

-- opts: settle (seconds to run the clock after the login events; 30 when not given)
function C.Start(opts)
	opts = opts or {}
	local ns = {}
	C.before = {}
	for k in pairs(_G) do C.before[k] = true end
	for _, f in ipairs(C.TocFiles()) do
		local chunk, err = loadfile("CrownFall/" .. f)
		if not chunk then error(err) end
		chunk("CrownFall", ns)
	end
	M.ns = ns
	M.Fire("ADDON_LOADED", "CrownFall")
	M.Fire("PLAYER_LOGIN")
	M.Fire("PLAYER_ENTERING_WORLD", true, false)
	M.Fire("GUILD_ROSTER_UPDATE")
	M.Advance(opts.settle or 30)
	return M, ns
end

-- Globals made since Start began, sorted
function C.NewGlobals()
	local out = {}
	for k in pairs(_G) do if not C.before[k] then out[#out + 1] = tostring(k) end end
	table.sort(out)
	return out
end

return C
