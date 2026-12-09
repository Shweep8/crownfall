-- Words that don't fit (decision 129): every shown button whose words are wider than the room it gives them. A button
-- that wraps its words is measured as it wraps. Not a test set; text_fit_tests.lua and others use it.
local F = {}

-- each overflow as "words: N wide in M", under root
function F.Overflows(root)
	local out, seen = {}, {}
	local function walk(f)
		if not f.shown or seen[f] then return end
		seen[f] = true
		local fs = f.kind == "Button" and f.fontString
		if fs and fs.shown ~= false and type(fs.text) == "string" and fs.text ~= "" then
			local bare = f.style == "link" or f.style == "bare" or f.style == "name"
			local room = f:GetWidth() - (bare and 0 or 12) - ((f.iconW and fs.text ~= "") and (f.iconW + 10) or 0)
			local w = fs:GetStringWidth()
			-- words that wrap fit if their lines do: the width they're given, inside the button
			if fs.wordWrap ~= false and (fs.w or 0) > 0 then
				w = math.min(w, fs.w)
				local h = fs:GetStringHeight()
				if h > f:GetHeight() then out[#out + 1] = string.format("%s: %d tall in %d", fs.text, h, f:GetHeight()) end
			end
			if w > room + 0.5 then out[#out + 1] = string.format("%s: %d wide in %d", fs.text, w, room) end
		end
		for _, c in ipairs(f.children) do walk(c) end
		if f.child then walk(f.child) end
	end
	walk(root)
	return out
end

-- one check per frame: passes when nothing overflows, else names each overflow
function F.Check(root, where)
	if not root then return end
	local over = F.Overflows(root)
	check(#over == 0, where .. ": every button's words fit" .. (#over > 0 and (" (" .. table.concat(over, "; ") .. ")") or ""))
end

return F
