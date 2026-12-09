-- The repository's documents: no em dash anywhere (players and the public may read any of them).
local EM = "\226\128\148"
local FILES = {
	"README.md", "CONTRIBUTING.md", "LICENSE", "CrownFall/CHANGELOG.md", "tools/run_tests.py", "tools/make_locale.py",
	"tools/preview.py",
}
for _, path in ipairs(FILES) do
	local f = io.open(path, "rb")
	check(f ~= nil, path .. " exists")
	if f then
		local text = f:read("*a")
		f:close()
		local at = string.find(text, EM, 1, true)
		check(not at, path .. " has no em dash" .. (at and (" (first at byte " .. at .. ")") or ""))
	end
end
