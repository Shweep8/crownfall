-- CrownFall Minimap: the minimap button (LibDBIcon) and the addon compartment, and the crown launcher with its mini
-- panel (decisions 45, 55 and 75). The crown and the panel float on the game screen and move together. The crown has
-- a silver frame, and stays when a click on it closes the panel, until Close or Hide the crown (decision 141).
local ADDON, ns = ...
local L, E, C = ns.L, ns.Engine, ns.Codec
ns.loaded.Minimap = true
local MM = {}
ns.Minimap = MM
local UI, D = ns.UI, ns.Dialogs
local CO = UI.COLORS
local T = UI.T
local Raid, Sync = ns.Raid, ns.Sync
local ICON = "Interface\\AddOns\\CrownFall\\Media\\icon.tga"

-- ---------------------------------------------------------------- the minimap button and the compartment

local function tooltip(tt)
	tt:AddLine(L["CrownFall"])
	tt:AddLine(L["Click to open or close the window."], 1, 1, 1)
	local r = Raid.Current()
	if r then tt:AddLine(string.format(L["%s's Raid is running."], r.lm), 0.6, 0.6, 0.65) end
end

function CrownFall_OnAddonCompartmentClick()
	if ns.Main then ns.Main.Toggle() end
end

local ldb, icon
ns.Listen("Login", function()
	local LDB = LibStub and LibStub("LibDataBroker-1.1", true)
	icon = LibStub and LibStub("LibDBIcon-1.0", true)
	if LDB then
		ldb = LDB:NewDataObject("CrownFall", {
			type = "launcher", text = "CrownFall", icon = ICON,
			OnClick = function() if ns.Main then ns.Main.Toggle() end end,
			OnTooltipShow = tooltip,
		})
	end
	if icon and ldb and not icon:IsRegistered("CrownFall") then icon:Register("CrownFall", ldb, ns.you.minimap) end
	MM.Refresh()
end)

-- ---------------------------------------------------------------- the crown launcher

local crown, panel
MM.SILVER = { 0.76, 0.78, 0.82, 1 }

-- Show the crown button: Always, Only in raids (a raid instance, a raid group, or recording a Raid; a dungeon counts
-- only while recording, decision 93) or Never
local function settingWants()
	local how = ns.you and ns.you.crown or "raids"
	if how == "always" then return true end
	if how == "never" then return false end
	if Raid.Mine() then return true end
	if IsInRaid and IsInRaid() then return true end
	return Raid.InRaidInstance() and true or false
end
local function crownWanted()
	-- the mini panel open (Minimize, or the crown's menu): the crown stays with it until you close it (decision 96)
	if ns.you and ns.you.mini then return true end
	-- a click on the crown closed the panel: the crown stays for the next click, until Close on the panel or Hide the
	-- crown (decision 141)
	if ns.you and ns.you.keepCrown then return true end
	return settingWants()
end

-- The crown's place is kept in the screen's units, so its size (decision 153) leaves it where you put it: its bottom
-- left corner stays, or its top middle in the first place it has
local function placeCrown()
	local s = UI.Size("crownScale")
	crown:SetScale(s)
	crown:ClearAllPoints()
	local p = ns.you.crownPos
	if p and p.x and p.y then crown:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", p.x / s, p.y / s)
	else crown:SetPoint("TOP", UIParent, "TOP", 260 / s, -90 / s) end
end

local function makeCrown()
	local f = CreateFrame("Button", "CrownFallCrown", UIParent, "BackdropTemplate")
	f:SetSize(36, 36)
	f:SetFrameStrata("MEDIUM")
	f:SetClampedToScreen(true)
	f:SetMovable(true)
	f:EnableMouse(true)
	f:RegisterForDrag("LeftButton")
	f:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	-- a silver frame (decision 141; Shweep, 8 Dec: "can the crown have a silver frame? not gold?")
	UI.Backdrop(f, { 0.07, 0.07, 0.08, 0.9 }, MM.SILVER)
	f.tex = f:CreateTexture(nil, "ARTWORK")
	f.tex:SetPoint("TOPLEFT", 3, -3)
	f.tex:SetPoint("BOTTOMRIGHT", -3, 3)
	f.tex:SetTexture(ICON)
	f.count = f:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
	f.count:SetPoint("TOPRIGHT", 4, 4)
	f:SetScript("OnDragStart", function(self) if not ns.InFight() and not MM.Locked() then self:StartMoving() end end)
	f:SetScript("OnDragStop", function(self)
		self:StopMovingOrSizing()
		local s = self:GetScale() or 1
		ns.you.crownPos = { x = self:GetLeft() * s, y = self:GetBottom() * s }
		placeCrown()
	end)
	f:SetScript("OnClick", function(self, button)
		if button == "RightButton" then MM.CrownMenu(self) else MM.CrownClick() end
	end)
	-- decision 137 (Shweep, 8 Dec: "The tooltip for crown is too much info"): one line
	UI.Tip(f, L["CrownFall"], L["Click for the mini panel. Right-click for more."])
	-- locked (decision 152): a small see-through lock in the bottom right corner, only while the mouse is over the crown
	f.lock = f:CreateTexture(nil, "OVERLAY")
	f.lock:SetTexture(UI.ICON.lock)
	f.lock:SetSize(12, 12)
	f.lock:SetPoint("BOTTOMRIGHT", -2, 2)
	f.lock:SetVertexColor(MM.SILVER[1], MM.SILVER[2], MM.SILVER[3], 0.7)
	f.lock:Hide()
	f:HookScript("OnEnter", function(self) self.lock:SetShown(MM.Locked()) end)
	f:HookScript("OnLeave", function(self) self.lock:Hide() end)
	f:Hide()
	return f
end

-- A click on the crown opens and closes the mini panel, and does nothing else (decision 137; Shweep, 8 Dec: "left
-- clicking it should just open and close the mini panel"): no Shift-click, and an open window stays as it is. The
-- panel's expand button or the right-click menu opens the window (decision 111). The crown stays on screen when a
-- click closes the panel, so the next click opens it again (decision 141; Shweep, 8 Dec: "clicking the crown hides
-- it, it should stay on screen and then clicking it again shows the mini panel again").
function MM.CrownClick()
	-- only where Show the crown button wouldn't show it now: Only in raids still puts it away after a raid
	if ns.you and MM.PanelShown() and not settingWants() then ns.you.keepCrown = true end
	MM.ShowPanel(not MM.PanelShown())
	MM.Refresh()
end

-- Right-click on the crown (decisions 96 and 111): open the window, or put the crown away
function MM.CrownMenu(anchor)
	local locked = ns.InFight()
	UI.Menu(anchor, {
		{ text = L["Open the window"], fn = function() MM.ShowPanel(false); if ns.Main then ns.Main.Open() end end },
		{ text = MM.Locked() and L["Unlock the crown"] or L["Lock the crown"], disabled = locked, fn = function() MM.SetLocked(not MM.Locked()) end },
		{ text = L["Hide the crown"], disabled = locked, fn = function() MM.HideCrown() end },
	}, 190, nil, { fight = true })
end

-- Lock the crown (decision 152; Shweep, 9 Dec: "we should allow them to lock the crown tho, can add lock/unlock to the
-- right click for it - if locked a semi-transparent lock icon shows only on mouseover in the bottom right corner of it
-- as a reminder"): neither the crown nor the mini panel's top bar drags it while it's locked
function MM.Locked() return ns.you and ns.you.crownLocked and true or false end
function MM.SetLocked(on)
	if not ns.you or ns.InFight() then return end
	ns.you.crownLocked = on and true or false
	if panel and panel.bar then
		UI.Tip(panel.bar, nil, on and L["The crown is locked. To move it, unlock it from its right-click menu."] or L["Drag to move the crown and this panel"])
	end
	ns.Print(on and L["The crown is locked in place."] or L["The crown can be dragged again."])
end

-- Hide the crown: Show the crown button becomes Never, and the chat line says how to bring it back
function MM.HideCrown()
	if not ns.you or ns.InFight() then return end
	ns.you.crown, ns.you.mini, ns.you.keepCrown = "never", false, false
	if panel then panel:Hide() end
	if crown then crown:Hide() end
	ns.Print(L["The crown is hidden. To bring it back, pick Always or Only in raids under Show the crown button on Settings' Player tab. The minimap button and /cf still open the window."])
	if ns.Main and ns.Main.IsShown() then ns.Main.Dirty() end
end

function MM.ResetCrown()
	if ns.you then ns.you.crownPos = nil end
	if crown then placeCrown() end
	MM.PlacePanel()
end

-- The crown and mini panel's size (decision 153), apart from the main window's
function MM.SetSize(v)
	if not ns.you or ns.InFight() then return end
	ns.you.crownScale = v
	if crown then placeCrown() end
	MM.PlacePanel()
end

-- After Reset my settings: the minimap button reads its table again and goes back to its first place (self-audit C18)
function MM.ResetButton()
	if icon and ns.you and icon:IsRegistered("CrownFall") then icon:Refresh("CrownFall", ns.you.minimap) end
end

function MM.Refresh()
	if not ns.you then return end
	if icon then
		if ns.you.minimap.hide then icon:Hide("CrownFall") else icon:Show("CrownFall") end
	end
	if ns.InFight() then MM.pending = true; return end
	crown = crown or makeCrown()
	if crownWanted() then
		placeCrown()
		crown:Show()
		-- the mini panel was open (before a reload, say): it comes back, unless the window is open
		if ns.you.mini and not MM.PanelShown() and not (ns.Main and ns.Main.IsShown()) then MM.ShowPanel(true) end
	else
		crown:Hide()
		if panel then panel:Hide() end
	end
	MM.Bell()
end

for _, ev in ipairs({ "PLAYER_ENTERING_WORLD", "GROUP_ROSTER_UPDATE", "ZONE_CHANGED_NEW_AREA" }) do
	ns.On(ev, function() ns.After(1, MM.Refresh) end)
end
ns.Listen("Entry", function() if not ns.InFight() then MM.Refresh() end end)

-- ---------------------------------------------------------------- the mini panel (decisions 55 and 75)

local function makePanel()
	local f = CreateFrame("Frame", "CrownFallMiniPanel", UIParent, "BackdropTemplate")
	f:SetSize(270, 240)
	f:SetFrameStrata("MEDIUM")
	f:SetClampedToScreen(true)
	f:EnableMouse(true)
	UI.Panel(f)
	f.bar = CreateFrame("Frame", nil, f)
	f.bar:SetPoint("TOPLEFT", 1, -1)
	f.bar:SetPoint("TOPRIGHT", -1, -1)
	f.bar:SetHeight(32)
	f.bar.bg = f.bar:CreateTexture(nil, "BACKGROUND")
	f.bar.bg:SetAllPoints()
	f.bar.bg:SetColorTexture(T.title[1], T.title[2], T.title[3], 1)
	f.bar.line = f.bar:CreateTexture(nil, "BORDER")
	f.bar.line:SetColorTexture(T.line[1], T.line[2], T.line[3], 1)
	f.bar.line:SetHeight(1)
	f.bar.line:SetPoint("BOTTOMLEFT")
	f.bar.line:SetPoint("BOTTOMRIGHT")
	f.bar:EnableMouse(true)
	f.bar:RegisterForDrag("LeftButton")
	f.bar:SetScript("OnDragStart", function() if crown and not ns.InFight() and not MM.Locked() then crown:StartMoving() end end)
	f.bar:SetScript("OnDragStop", function() if crown then crown:GetScript("OnDragStop")(crown) end end)
	UI.Tip(f.bar, nil, MM.Locked() and L["The crown is locked. To move it, unlock it from its right-click menu."] or L["Drag to move the crown and this panel"])
	f.crown = f.bar:CreateTexture(nil, "ARTWORK")
	f.crown:SetSize(16, 16)
	f.crown:SetPoint("LEFT", 8, 0)
	f.crown:SetTexture(ICON)
	f.title = UI.Text(f.bar, "panelTitle")
	f.title:SetPoint("LEFT", f.crown, "RIGHT", 6, 0)
	f.title:SetText(L["CrownFall"])
	-- Close: the panel goes, and the crown too unless Show the crown button wants it (decisions 96 and 141)
	f.close = UI.Button(f.bar, "", 24, 24, nil, "icon")
	UI.SetIcon(f.close, UI.ICON.close, 10)
	f.close:SetPoint("RIGHT", -5, 0)
	UI.Tip(f.close, L["Close"], L["Closes the mini panel. Click the crown to open it again."])
	f.close:SetScript("OnClick", function()
		if ns.you then ns.you.keepCrown = false end
		MM.ShowPanel(false)
		MM.Refresh()
	end)
	f.max = UI.Button(f.bar, "", 24, 24, nil, "icon")
	UI.SetIcon(f.max, UI.ICON.plus, 11)
	f.max:SetPoint("RIGHT", f.close, "LEFT", -3, 0)
	UI.Tip(f.max, L["Open the window"], nil)
	f.max:SetScript("OnClick", function() MM.ShowPanel(false); if ns.Main then ns.Main.Open() end end)
	-- the bell (decision 55): a bell, with a small amber dot on its corner when something waits (decision 130). The
	-- tooltip says how many, and where
	f.bell = UI.Button(f.bar, "", 24, 24, nil, "icon")
	UI.SetIcon(f.bell, UI.ICON.bell, 13)
	f.bell:SetPoint("RIGHT", f.max, "LEFT", -5, 0)
	f.bell.dot = UI.Dot(f.bell)
	f.bell.dot:SetPoint("CENTER", f.bell, "TOPRIGHT", -3, -3)
	f.bell:SetScript("OnClick", function(self) MM.BellMenu(self) end)
	UI.Tip(f.bell, L["What's waiting in the window"], L["Attendance updates and the other group's Awards. Click for each."])
	-- the bid panel in a window of its own, for the Loot Master (decision 172; Shweep, 9 Dec: "LM icon in mini panel to
	-- open and close it"): two windows, lit while it's out
	f.pop = UI.Button(f.bar, "", 24, 24, nil, "icon")
	UI.SetIcon(f.pop, UI.ICON.copy, 12)
	f.pop:SetPoint("RIGHT", f.bell, "LEFT", -3, 0)
	f.pop:SetScript("OnClick", function() if ns.Main and ns.you then ns.Main.PopOut(not ns.you.popOut) end end)
	f.pop:Hide()
	f.body = UI.Body(f)
	f.body.scroll:SetPoint("TOPLEFT", 1, -34)
	f.body.scroll:SetPoint("BOTTOMRIGHT", -9, 4)
	f:Hide()
	return f
end

function MM.PanelShown() return panel and panel:IsShown() end

-- The way the mini panel opens from the crown, as the player picked in Player (decision 112)
MM.CORNERS = {
	downright = { "TOPLEFT", "BOTTOMLEFT", 0, -2 }, downleft = { "TOPRIGHT", "BOTTOMRIGHT", 0, -2 },
	upright = { "BOTTOMLEFT", "TOPLEFT", 0, 2 }, upleft = { "BOTTOMRIGHT", "TOPRIGHT", 0, 2 },
}
function MM.PlacePanel()
	if not (panel and crown) then return end
	local c = MM.CORNERS[ns.you and ns.you.corner] or MM.CORNERS.downright
	panel:SetScale(UI.Size("crownScale"))
	panel:ClearAllPoints()
	panel:SetPoint(c[1], crown, c[2], c[3], c[4])
end

-- Opened by hand in a fight it's there at once, its buttons greyed, and closed by hand it stays closed (decision 212)
function MM.ShowPanel(show)
	if ns.InFight() then MM.byHand, MM.fadedPanel = show and true or nil, nil end
	if ns.you then ns.you.mini = show and true or false end
	if show then
		crown = crown or makeCrown()
		if not crown:IsShown() then placeCrown(); crown:Show() end
		panel = panel or makePanel()
		MM.PlacePanel()
		panel:Show()
		MM.Render()
	elseif panel then
		panel:Hide()
	end
end

function MM.Bell()
	local n, a, l = 0, 0, 0
	if ns.Main and ns.AmOfficer() then
		local c = ns.Main.Counts()
		a, l = c.attendance or 0, c.log or 0
		n = a + l
	end
	if panel then
		panel.bell.dot:SetShown(n > 0)
		UI.Tip(panel.bell, L["What's waiting in the window"], (a > 0 and l > 0 and string.format(L["%d new in Attendance and %d in the Log. Click for each."], a, l))
			or (a > 0 and string.format(L["%d new in Attendance. Click to look."], a))
			or (l > 0 and string.format(L["%d new in the Log. Click to look."], l))
			or L["Attendance updates and the other group's Awards. Click for each."])
		panel.bell:SetShown(ns.AmOfficer())
	end
	if crown then crown.count:SetText(n > 0 and n or "") end
end

function MM.BellMenu(anchor)
	local c = ns.Main and ns.Main.Counts() or {}
	UI.Menu(anchor, {
		{ text = string.format(L["Attendance (%d)"], c.attendance or 0), fn = function() ns.Main.Open("attendance") end },
		{ text = string.format(L["Log (%d)"], c.log or 0), fn = function() ns.Main.Open("log") end },
	}, 180, nil, { fight = true })
end

function MM.Render()
	if not panel or not panel:IsShown() then return end
	-- in a fight: faded out, or drawn again with every button locked (In combat, in Player; self-audit C5)
	local locked = ns.InFight()
	MM.Bell()
	-- the Loot Master's way to pop the bid panel out, or put it back (decision 172)
	local lm = Raid.Mine() ~= nil
	panel.pop:SetShown(lm)
	if lm then
		local out = ns.you.popOut == true
		UI.SetStyle(panel.pop, "icon", out and { fill = T.cardOn, edge = T.gem2 } or nil)
		local words, tip = ns.Main.PopButtonWords()
		UI.Tip(panel.pop, words, tip)
	end
	local b = panel.body
	b:Begin()
	local g, r, mine = ns.Guild(), Raid.Current(), Raid.Mine()
	if not g then
		b:Text(L["Join a guild to use CrownFall."], { font = "small" })
	elseif not r then
		b:Text(L["No Raid running."], { color = T.dim, font = "small" })
	else
		local call = Sync.call
		local up = mine and E.UpNow(g, mine.id)
		local item = (up and up.item) or (call and ns.Sync.CallItem(call))
		-- by the character who's here, as in the main window (decision 222)
		local alts = Raid.Alts(g, r.set)
		local function name(pid) return ns.Main.NameNow(g, pid, alts) end
		b:Label(L["Up for bids"], T.dim)
		if item then
			b:Row(24)
			b:Icon(item, 22)
			local qr, qg, qb = Raid.QualityColor(item.q)
			b:Text(C.ItemName(item) or "?", { color = { qr, qg, qb }, font = "bold", width = b:RowRoom() })
			b:EndRow()
		else
			b:Dim(L["No item up now."])
		end
		if mine and call and call.e then
			local bidders = E.Bidders(g, call.e)
			local top = E.TopBidder(g, call.e)
			local names = {}
			for _, pid in ipairs(bidders) do names[#names + 1] = pid == top and UI.Color(name(pid), T.gold) or name(pid) end
			b:Text(UI.Color(L["Bidders"] .. ": ", T.dim) .. (#names > 0 and table.concat(names, ", ") or L["none yet"]), { font = "small" })
			if call.open then b:Dim(string.format(L["%d seconds left."], math.ceil(Sync.Left()))) end
			-- held for raiders still in a fight (decision 158), or a fight paused it near its end (decision 157)
			local note = Sync.HoldLine() or Sync.AfterFightLine()
			if note then b:Text(note, { font = "small", color = T.gem2 }) end
			if top and up and call.key == up.key then
				b:Button(string.format(L["Award to %s"], E.First(name(top)) or "?"), function() ns.Main.DoAward(g, mine, up, call, top) end,
					{ style = "primary", h = 26, disabled = call.open or locked, why = call.open and L["You can award once the call closes. Close now ends it early."] or nil })
			end
			-- the Loot Master is asked too (decision 52): their own window comes back from here (self-audit C9)
			if ns.Main.CanShowNP() then b:Button(L["Show Need or Pass"], function() D.NeedOrPass(true) end, { h = 26, disabled = locked }) end
		elseif not mine then
			-- as Up for bids in the window has it: my tag, the time left or that it's closed, the reset (self-audit C15)
			local tag, why = D.MyTag()
			if tag then
				local t = UI.TAGS[tag]
				b:Row(20)
				b:Tag(t[1], t[2] == "dim" and "grey" or t[2])
				if why then b:Text("(" .. ns.Main.Reason(why) .. ")", { font = "tiny", color = T.dim }) end
				b:EndRow()
			end
			if call then
				if call.open and not call.timeUp then
					b:Text(string.format(L["%d seconds left."], math.ceil(Sync.Left())), { color = T.gold, font = "smallBold" })
					local note = Sync.HoldLine() or Sync.AfterFightLine()
					if note then b:Text(note, { font = "small", color = T.gem2 }) end
					if tag ~= "waitlist" and tag ~= "notasked" and tag ~= "auto" then
						b:Button(L["Show Need or Pass"], function() D.NeedOrPass(true) end, { style = tag == "waiting" and "primary" or nil, h = 26, disabled = locked })
					end
				else
					b:Dim(L["The call is closed."])
				end
			elseif tag == "reset" then
				b:Dim(string.format(L["%s reset the bids, so you'll answer again on the next call for bids."], Sync.lastReset.by or "?"))
			end
		end
		-- the top Present Players of the chosen List
		local lid = (call and call.lid) or (up and ns.Main.ListFor(up))
		local l = lid and g.lists[lid]
		if l then
			b:Rule({ color = T.sep })
			b:Label(string.format(L["Top of %s"], l.name), T.dim)
			local n = 0
			for pos, pid in ipairs(l.order) do
				if r.status[pid] == "P" then
					b:Row(18)
					b:Text(C.Ordinal(pos), { font = "small", color = T.dim, width = 34 })
					b:Text(alts[pid] and UI.ClassName(alts[pid].name, alts[pid].class) or UI.ClassName(E.PlayerName(g, pid), E.PlayerClass(g, pid)), { font = "bold" })
					b:EndRow()
					n = n + 1
					if n >= 5 then break end
				end
			end
		end
		if mine then
			local last = ns.Main.LastAward(g, mine.id)
			if last then b:Button(L["Undo the last Award"], function() ns.Main.Undo(last.id) end, { h = 26, icon = UI.ICON.undo, iconSize = 12, disabled = locked }) end
		end
		if not mine then b:Dim(L["Updates between pulls as each group's Loot Master awards."], { font = "tiny" }) end
	end
	b:End()
end

for _, msg in ipairs({ "Entry", "Call", "Group", "Bell", "Loot", "Items" }) do
	ns.Listen(msg, function() MM.Bell(); if MM.PanelShown() then ns.After(0.05, MM.Render) end end)
end
ns.Listen("CallTick", function() if MM.PanelShown() then MM.Render() end end)
-- A fight: the panel fades out, or is drawn again with its buttons locked
local function fightStarts()
	if panel and panel:IsShown() and ns.you.combat == "fade" and not MM.byHand then MM.fadedPanel = true; panel:Hide()
	elseif panel and panel:IsShown() then MM.Render() end
end
-- After it: combat can end while the boss fight goes on, so the panel waits until both are over (self-audit C6)
local lookAgain
local function fightEnds()
	if ns.InFight() then
		if (MM.fadedPanel or MM.pending or MM.byHand) and not lookAgain and not (InCombatLockdown and InCombatLockdown()) then
			lookAgain = true
			ns.After(1, function() lookAgain = false; fightEnds() end)
		end
		return
	end
	MM.byHand = nil
	if MM.pending then MM.pending = false; MM.Refresh() end
	if MM.fadedPanel then MM.fadedPanel = false; MM.ShowPanel(true)
	elseif MM.PanelShown() then MM.Render() end
end
ns.On("PLAYER_REGEN_DISABLED", fightStarts)
ns.On("PLAYER_REGEN_ENABLED", fightEnds)
ns.On("ENCOUNTER_END", function() ns.After(0.5, fightEnds) end)
ns.On("ADDON_RESTRICTION_STATE_CHANGED", function() if ns.InFight() then fightStarts() else fightEnds() end end)
