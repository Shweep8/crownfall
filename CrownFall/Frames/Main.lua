-- CrownFall Main: the window. Tabs Lists (with the bid panel beside the List), Attendance, Log and Settings (For the
-- Guild, Loot, Player, Export; decisions 49, 56, 92 and 110), the List Sets page (decision 69), the Raid bar, the
-- Filter menus (decisions 58, 90, 91), the resize outline (decision 50) and the combat fade or lock.
local ADDON, ns = ...
local L, E, C = ns.L, ns.Engine, ns.Codec
ns.loaded.Main = true
local M = {}
ns.Main = M
local UI, D = ns.UI, ns.Dialogs
local CO = UI.COLORS
local Raid, Sync = ns.Raid, ns.Sync

M.tab = "lists"
M.pick = {}            -- the List picked for an item key (decision 34)
-- everyone: { [List Set id] = true } where people not on its raid team are shown too (decision 220)
M.filter = { can = false, guests = false, everyone = {} }
M.log = { find = "", just = false, mine = false, kind = "all", list = nil, hideUndone = false, every = false, marked = false, limit = 100 }
M.MIN_W, M.MIN_H = 780, 480
M.W, M.H = 940, 660

-- ---------------------------------------------------------------- words for the reasons an action can't happen

local WHY = {
	combat = L["Not while in combat. Try again once combat ends."],
	["no-guild"] = L["You're not in a guild."],
	["not-running"] = L["No Raid is running."],
	["already-running"] = L["Your Raid is already running."],
	["no-item"] = L["No item is up now."],
	["not-up"] = L["That item isn't up yet."],
	["no-list"] = L["Pick a List first."],
	["last-list"] = L["This is the List Set's only List."],
	["no-instance"] = L["Pick a raid first."],
	absent = L["They aren't Present or on the Waitlist."],
	["not-on-list"] = L["They aren't on this List."],
	["no-note"] = L["Add a note first."],
	["other-empty"] = L["Add a few words after Other, so everyone knows what happened."],
	["note-words"] = L["Say what happened first, so everyone knows."],
	["needs-why"] = L["Say why first. They aren't the top bidder."],
	["no-reason"] = L["Add a reason first."],
	["after-raid"] = L["You can only shuffle Lists before the List Set's first Raid, and this one has already had a Raid."],
	["no-change"] = L["Nothing changed."],
	["set-in-use"] = L["A Raid is running on this List Set."],
	["name-taken"] = L["That name is taken."],
	["team-deleted"] = L["That raid team was deleted."],
	["name-deleted"] = L["An archived List Set has that name. Restore it, or pick another name."],
	["no-name"] = L["Add a name first."],
	locked = L["Locked while a Raid is running."],
	["call-open"] = L["This item is up for bids, so you can't change it until it's awarded."],
	["already-on"] = L["They're already on this List Set."],
	["linked-elsewhere"] = L["That character is another Player's alt. Unlink them there first."],
	["spots-in-use"] = L["They have their own spots on a List Set with a Raid running. Link them once the Raid ends."],
	["linked-later"] = L["You can't undo this anymore. That character was added or linked again after it."],
	["already-linked"] = L["That character is already linked."],
	["is-main"] = L["That's already their main."],
	["other-group"] = L["That's from the other group. Their Loot Master can undo it."],
	later = L["Something later moved the same Players. Undo that first."],
	undone = L["That's already undone."],
	kind = L["That can't be undone."],
	["set-deleted"] = L["That List Set is archived."],
	["not-archived"] = L["Archive it first. An archived List Set can be restored, or deleted for good once officers sign off."],
	["already-asked"] = L["Another officer already asked for this. Sign off on their request instead."],
	signed = L["You've already signed off on this."],
	["not-asker"] = L["Only the officer who asked can cancel it."],
	["no-ask"] = L["That request is closed. It was finished, canceled or more than 7 days old."],
	different = L["That's a different string. Every officer has to paste the same one."],
	empty = L["That string has no entries."],
	["no-set"] = L["Pick a List Set first."],
	["not-officer"] = L["Only officers can do that."],
	["no-call"] = L["No call is open."],
	["has-need"] = L["Someone has said Need for it by now."],
	["already-lm"] = L["You're already the Loot Master."],
	["no-player"] = L["No Player by that name."],
	["no-char"] = L["No character by that name."],
	["not-on"] = L["They aren't on this List Set."],
	["not-guest"] = L["They aren't a Guest."],
	["no-items"] = L["No items."],
	["unknown-item"] = L["There's no item with that ID or link. Check the number and try again."],
	["gm-only"] = L["Only the guild master can change this."],
	["bids-reset"] = L["This item's bids were reset, so you can't change it until it's awarded."],
	copied = L["You can't undo this anymore. A List Set was copied from these Lists after it."],
	["used-later"] = L["You can't undo this anymore. That Player was added to another List Set after it."],
	range = L["That number doesn't fit this setting."],
	unknown = L["Something went wrong."],
}
function M.Why(code) return WHY[code] or tostring(code) end

-- Do an action; say why when it can't happen. Returns the entry.
local function act(action, ...)
	local e, why, extra = ns.Record(action, ...)
	if not e and why then
		ns.Print(M.Why(why))
		if why == "later" and extra then M.ShowEntry(extra) end
	end
	M.Dirty()
	return e, why
end
M.Act = act

-- What an ask about to be made takes, in words: the guild master's Sign-offs needed (decision 119)
-- once: what happens when one sign-off is enough, said exactly (decision 132: never a bare "it")
local function needWords(n, once)
	if n <= 1 then return once end
	return string.format(L["%d officers need to sign off, including you, within %d days."], n, E.ASK_DAYS)
end

local function officer() return ns.AmOfficer() end
-- Decision 70: while someone else runs the Raid you're in, an officer's window is read-only, as a raider's is
function M.ReadOnlyFor()
	local cur = ns.Raid.Current()
	if cur and not ns.Raid.Mine() then return cur.lm end
	return nil
end
local function canAct() return officer() and not M.ReadOnlyFor() end
-- Decision 69: during a Raid, another List Set is looked at read-only; Loot and Awards use tonight's set
function M.LookingAt(sid)
	local cur = ns.Raid.Current()
	return cur and sid and sid ~= cur.set and cur or nil
end
local function canList(sid) return canAct() and not M.LookingAt(sid) end
local function G() return ns.Guild() end
local function fight() return ns.InFight() end

-- alts: Raid.Alts' answer, for someone who's here on an alt or on the raid team with one: then it's that character's
-- name and class (decision 222). The Log keeps the main's name.
local function pname(g, pid, alts)
	local c = alts and alts[pid]
	return c and c.name or E.PlayerName(g, pid)
end
local function pclass(g, pid, alts)
	local c = alts and alts[pid]
	if c then return c.class end
	return E.PlayerClass(g, pid)
end
local function cname(g, pid, alts)
	return UI.ClassName(pname(g, pid, alts), pclass(g, pid, alts))
end
M.NameNow = pname

-- ---------------------------------------------------------------- the window

local win
-- the place is kept in the screen's units, so a new size (decision 153) keeps the window's top left corner where it is
local function savePos()
	if not win then return end
	local l, t = win:GetLeft(), win:GetTop()
	if l and t then
		local s = win:GetScale() or 1
		ns.you.win = ns.you.win or {}
		ns.you.win.x, ns.you.win.y = l * s, t * s
	end
end

local T = UI.T
local function hex2(h) return { tonumber(h:sub(1, 2), 16) / 255, tonumber(h:sub(3, 4), 16) / 255, tonumber(h:sub(5, 6), 16) / 255 } end
local TITLE_H, TABS_H, FOOT_H = 44, 40, 30

local function tabButton(parent, key, label)
	local b = UI.Button(parent, label, 100, 32, function() M.Open(key) end, "tab")
	b.key, b.label = key, label
	-- what waits there (decision 55): an amber disc with the count
	b.badge = UI.Tag(b)
	b.badge:SetPoint("LEFT", b:GetFontString(), "RIGHT", 6, 0)
	b.badge:Hide()
	-- Settings: changes not saved yet (decision 134)
	b.dot = UI.Dot(b)
	b.dot:SetPoint("CENTER", b, "TOPRIGHT", -6, -6)
	return b
end

local function line(parent, c, point)
	local t = parent:CreateTexture(nil, "BORDER")
	t:SetColorTexture(c[1], c[2], c[3], 1)
	t:SetHeight(1)
	t:SetPoint(point .. "LEFT", 0, 0)
	t:SetPoint(point .. "RIGHT", 0, 0)
	return t
end

local function makeWindow()
	local f = CreateFrame("Frame", "CrownFallMain", UIParent)
	f:SetFrameStrata("HIGH")
	f:SetToplevel(true)
	f:SetClampedToScreen(true)
	f:EnableMouse(true)
	f:SetMovable(true)
	f:SetResizable(true)
	f.shape = UI.Shape(f, f, { r = 6, fill = T.win, edge = T.edge, sub = -8 })
	local w = ns.you.win or {}
	local s = UI.Size("winScale")
	f:SetScale(s)
	f:SetSize(math.max(M.MIN_W, w.w or M.W), math.max(M.MIN_H, w.h or M.H))
	if w.x and w.y then f:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", w.x / s, w.y / s) else f:SetPoint("CENTER") end
	tinsert(UISpecialFrames, "CrownFallMain")

	-- the title bar: the crown, the name and the guild; drag to move
	local bar = CreateFrame("Frame", nil, f)
	bar:SetPoint("TOPLEFT", 1, -1)
	bar:SetPoint("TOPRIGHT", -1, -1)
	bar:SetHeight(TITLE_H)
	bar.shape = UI.Shape(bar, bar, { r = 5, top = true, fill = T.title, edge = T.title })
	line(bar, T.line, "BOTTOM")
	bar:EnableMouse(true)
	bar:RegisterForDrag("LeftButton")
	bar:SetScript("OnDragStart", function() if not fight() then f:StartMoving() end end)
	bar:SetScript("OnDragStop", function() f:StopMovingOrSizing(); savePos() end)
	f.titleBar = bar
	f.crownEdge = bar:CreateTexture(nil, "ARTWORK")
	f.crownEdge:SetSize(30, 30)
	f.crownEdge:SetPoint("LEFT", 9, 0)
	f.crownEdge:SetColorTexture(T.noEdge[1], T.noEdge[2], T.noEdge[3], 1)
	f.crown = bar:CreateTexture(nil, "ARTWORK", nil, 1)
	f.crown:SetPoint("TOPLEFT", f.crownEdge, "TOPLEFT", 1, -1)
	f.crown:SetPoint("BOTTOMRIGHT", f.crownEdge, "BOTTOMRIGHT", -1, 1)
	f.crown:SetTexture(UI.ICON.crown)
	f.title = UI.Text(bar, "title")
	f.title:SetPoint("LEFT", f.crownEdge, "RIGHT", 10, 0)
	f.title:SetText(L["CrownFall"])
	f.guild = UI.Text(bar, "body")
	f.guild:SetPoint("LEFT", f.title, "RIGHT", 10, -1)
	-- in green (decision 146; Shweep, 9 Dec: "can guild name be colored: #3CE13F - but feel free to slightly tweak to
	-- better marry it to the other colors of CrownFall")
	f.guild:SetTextColor(T.guild[1], T.guild[2], T.guild[3])
	f.close = UI.Button(bar, "", 30, 30, function() f:Hide() end, "icon")
	UI.SetIcon(f.close, UI.ICON.close, 14)
	f.close:SetPoint("RIGHT", -7, 0)
	UI.Tip(f.close, L["Close"])
	f.mini = UI.Button(bar, "", 30, 30, function() M.Minimize() end, "icon")
	UI.SetIcon(f.mini, UI.ICON.minus, 14)
	f.mini:SetPoint("RIGHT", f.close, "LEFT", -4, 0)
	UI.Tip(f.mini, L["Minimize"], L["Closes the window and opens the mini panel by the crown."])
	-- the tasks (decision 117): what waits for you. A small amber dot on its corner says something does, and the
	-- tooltip says how many (decision 130: "just needs to pull ur attention to it")
	f.tasks = UI.Button(bar, "", 30, 30, function(self) M.TasksMenu(self) end, "icon")
	UI.SetIcon(f.tasks, UI.ICON.tasks, 14)
	f.tasks:SetPoint("RIGHT", f.mini, "LEFT", -4, 0)
	f.tasks.dot = UI.Dot(f.tasks)
	f.tasks.dot:SetPoint("CENTER", f.tasks, "TOPRIGHT", -6, -6)
	UI.Tip(f.tasks, L["Officer Tasks"], L["Things that need your attention, like sign-offs, backups and updates."])

	-- the tabs, and the List Set at the right (decision 69)
	f.tabRow = CreateFrame("Frame", nil, f)
	f.tabRow:SetPoint("TOPLEFT", bar, "BOTTOMLEFT", 0, 0)
	f.tabRow:SetPoint("TOPRIGHT", bar, "BOTTOMRIGHT", 0, 0)
	f.tabRow:SetHeight(TABS_H)
	line(f.tabRow, T.line, "BOTTOM")
	f.tabs = {}
	local prev
	for _, t in ipairs({ { "lists", L["Lists"] }, { "attendance", L["Attendance"] }, { "log", L["Log"] }, { "settings", L["Settings"] } }) do
		local b = tabButton(f.tabRow, t[1], t[2])
		if prev then b:SetPoint("BOTTOMLEFT", prev, "BOTTOMRIGHT", 4, 0) else b:SetPoint("BOTTOMLEFT", 11, 1) end
		f.tabs[#f.tabs + 1] = b
		prev = b
	end
	f.setButton = UI.Button(f.tabRow, L["List Set"], 160, 24, function(self) M.SetMenu(self) end, "bare")
	f.setButton:SetPoint("BOTTOMRIGHT", -12, 7)
	f.setButton:GetFontString():SetFontObject(UI.F.small)
	f.setLine = f.setButton:CreateTexture(nil, "ARTWORK")
	f.setLine:SetColorTexture(T.edge[1], T.edge[2], T.edge[3], 1)
	f.setLine:SetHeight(1)
	f.setLine:SetPoint("TOPLEFT", f.setButton:GetFontString(), "BOTTOMLEFT", 0, -3)
	f.setLine:SetPoint("TOPRIGHT", f.setButton:GetFontString(), "BOTTOMRIGHT", 0, -3)

	-- the Raid bar: a dot, what's running and its counts; End Raid or Start Raid at the right
	f.raidBar = CreateFrame("Frame", nil, f)
	f.raidBar:SetPoint("TOPLEFT", f.tabRow, "BOTTOMLEFT", 0, 0)
	f.raidBar:SetPoint("TOPRIGHT", f.tabRow, "BOTTOMRIGHT", 0, 0)
	f.raidBar:SetHeight(40)
	f.raidBar.bg = f.raidBar:CreateTexture(nil, "BACKGROUND")
	f.raidBar.bg:SetAllPoints()
	f.raidBar.bg:SetColorTexture(T.bar[1], T.bar[2], T.bar[3], 1)
	line(f.raidBar, T.line, "BOTTOM")
	f.dot = f.raidBar:CreateTexture(nil, "ARTWORK")
	f.dot:SetSize(10, 10)
	f.dot:SetTexture(UI.ICON.disc)
	f.dot:SetPoint("TOPLEFT", 13, -15)
	f.dotGlow = f.raidBar:CreateTexture(nil, "BORDER")
	f.dotGlow:SetSize(20, 20)
	f.dotGlow:SetTexture(UI.ICON.disc)
	f.dotGlow:SetPoint("CENTER", f.dot, "CENTER", 0, 0)
	f.raidText = UI.Text(f.raidBar, "bold")
	f.raidText:SetPoint("TOPLEFT", f.dot, "TOPRIGHT", 9, 3)
	f.raidText:SetWordWrap(false)
	f.raidCounts = UI.Text(f.raidBar, "body")
	f.raidCounts:SetPoint("LEFT", f.raidText, "RIGHT", 14, 0)
	f.raidCounts:SetTextColor(T.dim[1], T.dim[2], T.dim[3])
	f.raidCounts:SetWordWrap(false)
	f.raidLine2 = UI.Text(f.raidBar, "body")
	f.raidLine2:SetPoint("TOPLEFT", f.raidText, "BOTTOMLEFT", -19, -8)
	f.raidLine2:SetTextColor(T.dim[1], T.dim[2], T.dim[3])
	f.raidLine2:SetWordWrap(false)
	f.raidButtons = {}
	for i = 1, 3 do f.raidButtons[i] = UI.Button(f.raidBar, "", 100, 28) end

	-- the two bodies: the List (or a page) and the bid panel, with a line between
	f.left = UI.Body(f)
	f.right = UI.Body(f)
	-- a strip above the page that doesn't scroll: Settings' sub tabs stay put (Shweep, 8 Dec: "those tabs at top of
	-- settins should be frozen if you scroll")
	f.pin = UI.Body(f)
	f.pin.scroll:Hide()
	-- it's drawn before it's placed, so it takes its width from the window, as it will be once placed (Shweep, 8 Dec: "for
	-- a few seconds export button was on top of guild, loot, and player and then it moved to far right")
	f.pin.widthFrom = function() return (f:GetWidth() or 0) - 10 end
	-- a soft shadow under what stays put (Settings' sub tabs) while the page has scrolled under it: thin strips of
	-- fading black, plain textures that every client draws
	f.pinShade = CreateFrame("Frame", nil, f)
	f.pinShade:SetHeight(6)
	f.pinShade:SetFrameLevel(f.left.scroll:GetFrameLevel() + 30)
	for i, a in ipairs({ 0.42, 0.28, 0.18, 0.1, 0.05, 0.02 }) do
		local t = f.pinShade:CreateTexture(nil, "OVERLAY")
		t:SetColorTexture(0, 0, 0, a)
		t:SetHeight(1)
		t:SetPoint("TOPLEFT", 0, -(i - 1))
		t:SetPoint("TOPRIGHT", 0, -(i - 1))
	end
	f.pinShade:Hide()
	-- a line where the strip ends and the page begins, like the one under the raid bar (Shweep, 8 Dec: "would an hr
	-- under guild,loot,player and export maybe help a bit?"). Under the unsaved changes bar when it shows, so the bar
	-- stays with the tabs
	f.pinLine = CreateFrame("Frame", nil, f)
	f.pinLine:SetHeight(1)
	f.pinLine:SetFrameLevel(f.left.scroll:GetFrameLevel() + 31)
	local pl = f.pinLine:CreateTexture(nil, "OVERLAY")
	pl:SetColorTexture(T.line[1], T.line[2], T.line[3], 1)
	pl:SetAllPoints(f.pinLine)
	f.pinLine:Hide()
	-- a strip under the page that doesn't scroll: the Lists' Copy for Discord, Shuffle and + New List stay put
	-- (decision 176; Shweep, 9 Dec: "copy for discord, shuffle and + new list should be frozen at bottom for Lists when
	-- scrolling"). Under the left side only, with a line above it
	f.pinBottom = UI.Body(f)
	f.pinBottom.scroll:Hide()
	f.pinBottom.widthFrom = function()
		local W = f:GetWidth() or 0
		return M.HasPanel() and (W - M.PanelWidth(W) - 11) or (W - 10)
	end
	f.pinBottomLine = CreateFrame("Frame", nil, f)
	f.pinBottomLine:SetHeight(1)
	f.pinBottomLine:SetFrameLevel(f.left.scroll:GetFrameLevel() + 31)
	local pbl = f.pinBottomLine:CreateTexture(nil, "OVERLAY")
	pbl:SetColorTexture(T.line[1], T.line[2], T.line[3], 1)
	pbl:SetAllPoints(f.pinBottomLine)
	f.pinBottomLine:Hide()
	f.left.scroll.onScroll = function() M.PinShade() end
	f.split = f:CreateTexture(nil, "BORDER")
	f.split:SetColorTexture(T.line[1], T.line[2], T.line[3], 1)
	f.split:SetWidth(1)

	-- the footer: who runs the Raid, the version, the grip (decision 50)
	f.foot = CreateFrame("Frame", nil, f)
	f.foot:SetPoint("BOTTOMLEFT", 1, 1)
	f.foot:SetPoint("BOTTOMRIGHT", -1, 1)
	f.foot:SetHeight(FOOT_H)
	line(f.foot, T.line, "TOP")
	f.footText = UI.Text(f.foot, "small")
	f.footText:SetPoint("LEFT", 12, 0)
	f.footText:SetWordWrap(false)
	f.version = UI.Text(f.foot, "tiny")
	f.version:SetPoint("RIGHT", -28, 0)
	f.version:SetText(ns.VERSION)
	f.versionHit = CreateFrame("Frame", nil, f.foot)
	f.versionHit:SetAllPoints(f.version)
	f.versionHit:EnableMouse(true)
	-- how this copy stands with the officers', and the round arrow that asks now (decision 156)
	f.syncBtn = UI.Button(f.foot, "", 20, 20, function() M.AskNow() end, "icon")
	UI.SetIcon(f.syncBtn, UI.ICON.refresh, 11)
	f.syncBtn:SetPoint("RIGHT", f.version, "LEFT", -10, 0)
	f.syncText = UI.Text(f.foot, "tiny")
	f.syncText:SetPoint("RIGHT", f.syncBtn, "LEFT", -4, 0)
	f.syncText:SetWordWrap(false)
	f.syncHit = CreateFrame("Frame", nil, f.foot)
	f.syncHit:SetAllPoints(f.syncText)
	f.syncHit:EnableMouse(true)
	f.footText:SetPoint("RIGHT", f.syncText, "LEFT", -16, 0)
	-- the countdown and a catch-up going quiet change it with no message: a look every second while it shows
	local since = 0
	f.foot:SetScript("OnUpdate", function(_, el)
		since = since + el
		if since >= 1 then since = 0; M.SyncFoot() end
	end)
	f.grip = CreateFrame("Button", nil, f)
	f.grip:SetSize(16, 16)
	f.grip:SetPoint("BOTTOMRIGHT", -3, 3)
	f.grip:SetNormalTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up")
	f.grip:SetHighlightTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Highlight")
	f.grip:SetPushedTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Down")
	f.grip:SetScript("OnMouseDown", function() M.StartResize() end)
	f.grip:SetScript("OnMouseUp", function() M.StopResize() end)

	f:SetScript("OnShow", function() M.Dirty() end)
	f:SetScript("OnHide", function() UI.HideMenu() end)
	f:Hide()
	return f
end

-- The shadow under Settings' sub tabs shows once the page has scrolled under them (Shweep, 8 Dec)
function M.PinShade()
	if not win or not win.pinShade then return end
	local scrolled = (win.left.scroll:GetVerticalScroll() or 0) > 0.5
	win.pinShade:SetShown(win.pin.scroll:IsShown() and scrolled)
end

-- the bid panel's width: the mockup's 280 to 330, a little more on a wide window
local function panelWidth(W) return math.max(300, math.min(380, math.floor(W * 0.38))) end
M.PanelWidth = panelWidth

function M.Layout()
	if not win then return end
	local W = win:GetWidth()
	local top = -(1 + TITLE_H + TABS_H + win.raidBar:GetHeight())
	local bottom = 1 + FOOT_H
	local l, r = win.left.scroll, win.right.scroll
	local pin = win.pin.scroll
	if (M.pinH or 0) > 0 then
		pin:ClearAllPoints()
		pin:SetPoint("TOPLEFT", win, "TOPLEFT", 1, top)
		pin:SetPoint("TOPRIGHT", win, "TOPRIGHT", -9, top)
		pin:SetHeight(M.pinH)
		pin:Show()
		top = top - M.pinH
		win.pinLine:ClearAllPoints()
		win.pinLine:SetPoint("TOPLEFT", win, "TOPLEFT", 1, top + 1)
		win.pinLine:SetPoint("TOPRIGHT", win, "TOPRIGHT", -1, top + 1)
		win.pinLine:Show()
	else
		pin:Hide()
		win.pinLine:Hide()
	end
	if pin.bar then pin.bar:Hide() end
	win.pinShade:ClearAllPoints()
	win.pinShade:SetPoint("TOPLEFT", win, "TOPLEFT", 1, top)
	win.pinShade:SetPoint("TOPRIGHT", win, "TOPRIGHT", -1, top)
	M.PinShade()
	-- the strip under the left side (decision 176): the page ends above it
	local leftRight = M.HasPanel() and -(panelWidth(W) + 10) or -9
	local pb = win.pinBottom.scroll
	local pageBottom = bottom
	if (M.pinBotH or 0) > 0 then
		pb:ClearAllPoints()
		pb:SetPoint("BOTTOMLEFT", win, "BOTTOMLEFT", 1, bottom)
		pb:SetPoint("BOTTOMRIGHT", win, "BOTTOMRIGHT", leftRight, bottom)
		pb:SetHeight(M.pinBotH)
		pb:Show()
		pageBottom = bottom + M.pinBotH
		win.pinBottomLine:ClearAllPoints()
		win.pinBottomLine:SetPoint("BOTTOMLEFT", win, "BOTTOMLEFT", 1, pageBottom - 1)
		win.pinBottomLine:SetPoint("BOTTOMRIGHT", win, "BOTTOMRIGHT", M.HasPanel() and leftRight or -1, pageBottom - 1)
		win.pinBottomLine:Show()
	else
		pb:Hide()
		win.pinBottomLine:Hide()
	end
	if pb.bar then pb.bar:Hide() end
	l:ClearAllPoints()
	l:SetPoint("TOPLEFT", win, "TOPLEFT", 1, top)
	if M.HasPanel() then
		local pw = panelWidth(W)
		l:SetPoint("BOTTOMRIGHT", win, "BOTTOMRIGHT", -(pw + 10), pageBottom)
		r:ClearAllPoints()
		r:SetPoint("TOPLEFT", win, "TOPRIGHT", -pw, top)
		r:SetPoint("BOTTOMRIGHT", win, "BOTTOMRIGHT", -9, bottom)
		win.split:ClearAllPoints()
		win.split:SetPoint("TOPLEFT", win, "TOPRIGHT", -(pw + 1), top)
		win.split:SetPoint("BOTTOMLEFT", win, "BOTTOMRIGHT", -(pw + 1), bottom)
		r:Show(); win.split:Show()
	else
		l:SetPoint("BOTTOMRIGHT", win, "BOTTOMRIGHT", -9, pageBottom)
		r:Hide(); win.split:Hide()
		if r.bar then r.bar:Hide() end
	end
end

-- The bid panel shows beside the List while a Raid matters to me
function M.HasPanel()
	return M.tab == "lists" and G() ~= nil and Raid.Current() ~= nil and not M.PoppedOut()
end

-- ---------------------------------------------------------------- resizing by an outline (decision 50)

local outline
local function makeOutline()
	local o = CreateFrame("Frame", nil, UIParent, "BackdropTemplate")
	o:SetFrameStrata("TOOLTIP")
	o:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 3 })
	o:SetBackdropColor(1, 0.98, 0.93, 0.06)
	o:SetBackdropBorderColor(1, 0.98, 0.93, 1)
	o.inner = CreateFrame("Frame", nil, o, "BackdropTemplate")
	o.inner:SetPoint("TOPLEFT", 3, -3)
	o.inner:SetPoint("BOTTOMRIGHT", -3, 3)
	o.inner:SetBackdrop({ edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1 })
	o.inner:SetBackdropBorderColor(0, 0, 0, 0.8)
	o:Hide()
	return o
end

local function limits()
	local sw, sh = UIParent:GetWidth(), UIParent:GetHeight()
	local s = win:GetEffectiveScale() / UIParent:GetEffectiveScale()
	return M.MIN_W, M.MIN_H, math.min(1300, sw / s), math.min(1000, sh / s)
end

function M.StartResize()
	if fight() or not win then return end
	outline = outline or makeOutline()
	local scale = win:GetEffectiveScale()
	local cx, cy = GetCursorPosition()
	M.resizing = { x = cx / scale, y = cy / scale, w = win:GetWidth(), h = win:GetHeight() }
	outline:SetScale(win:GetEffectiveScale() / UIParent:GetEffectiveScale())
	outline:ClearAllPoints()
	outline:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", win:GetLeft(), win:GetTop())
	outline:SetSize(win:GetWidth(), win:GetHeight())
	outline:Show()
	outline:SetScript("OnUpdate", function()
		local rs = M.resizing
		if not rs then return end
		local x, y = GetCursorPosition()
		local minW, minH, maxW, maxH = limits()
		local nw = math.max(minW, math.min(maxW, rs.w + x / scale - rs.x))
		local nh = math.max(minH, math.min(maxH, rs.h + rs.y - y / scale))
		outline:SetSize(nw, nh)
	end)
end

function M.StopResize()
	if not M.resizing or not outline then return end
	local w, h = outline:GetWidth(), outline:GetHeight()
	outline:SetScript("OnUpdate", nil)
	outline:Hide()
	M.resizing = nil
	if fight() then return end
	local l, t = win:GetLeft(), win:GetTop()
	win:ClearAllPoints()
	win:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", l, t)
	win:SetSize(w, h)
	ns.you.win = ns.you.win or {}
	ns.you.win.w, ns.you.win.h = w, h
	savePos()
	M.Render()
	ns.After(0, M.Render)
end

-- The main window's size (decision 153): its top left corner stays put, and it never grows past the screen
function M.SetWinSize(v)
	ns.you.winScale = v
	if not win then return end
	local old, s = win:GetScale() or 1, UI.Size("winScale")
	local l, t = win:GetLeft(), win:GetTop()
	win:SetScale(s)
	if ns.you.win and ns.you.win.x and l and t then
		win:ClearAllPoints()
		win:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", l * old / s, t * old / s)
	end
	local _, _, maxW, maxH = limits()
	local w, h = win:GetWidth(), win:GetHeight()
	if w > maxW or h > maxH then
		win:SetSize(math.min(w, maxW), math.min(h, maxH))
		ns.you.win = ns.you.win or {}
		ns.you.win.w, ns.you.win.h = win:GetWidth(), win:GetHeight()
	end
	if ns.you.win and ns.you.win.x then savePos() end
	M.Dirty()
end

-- Reset size and position (Reset my settings, decision 64), and the size it's drawn at (decision 153)
function M.ResetPlace()
	ns.you.win = nil
	if win then
		win:SetScale(UI.Size("winScale"))
		win:ClearAllPoints()
		win:SetPoint("CENTER")
		win:SetSize(M.W, M.H)
		M.Dirty()
	end
end

-- ---------------------------------------------------------------- open, close, redraw

function M.Toggle()
	if win and win:IsShown() then win:Hide() else M.Open() end
end

-- tab: lists, attendance, log, settings, sets, newset, teams, team; sub: a Settings sub tab
function M.Open(tab, sub)
	-- decision 212 (asked for on CurseForge: "Allow opening the addon in combat, just to look at things"): opened by
	-- hand it's there at once, boss fights included, with everything that changes something greyed until the fight's
	-- over. In combat (Player) is about a window that was open when the fight started.
	if fight() then M.byHand, M.fadedInFight = true, false end
	win = win or makeWindow()
	if tab then M.tab = tab end
	if sub then M.sub = sub; ns.you.settingsTab = sub end
	if M.tab == "attendance" then Raid.SeenAttendance() end
	if M.tab == "log" then M.logSeen = #(G() and G().log or {}); M.othersNew = 0; ns.Signal("Bell") end
	if M.tab == "settings" and M.settingsNew > 0 then
		M.settingsShown, M.settingsKeys, M.settingsNew = M.settingsKeys, {}, 0
		ns.Signal("Bell")
	end
	win:Show()
	win:Raise()
	if ns.Minimap and ns.Minimap.PanelShown and (ns.Minimap.PanelShown() or ns.Minimap.fadedPanel) then ns.Minimap.ShowPanel(false) end
	M.Render()
	if fight() then M.RenderPop() end
end

function M.Close() if win then win:Hide() end end
function M.IsShown() return win and win:IsShown() end
function M.Minimize()
	if win then win:Hide() end
	if ns.Minimap then ns.Minimap.ShowPanel(true) end
end

local dirty
function M.Dirty()
	if dirty then return end
	dirty = true
	ns.After(0.05, function() dirty = false; M.Render(); M.RenderPop() end)
end

-- The List Set being looked at
function M.Set()
	local g = G()
	if not g then return nil end
	if M.sid and g.listSets[M.sid] and not g.listSets[M.sid].deleted then return M.sid end
	M.sid = Raid.DefaultSet()
	return M.sid
end

-- The pages behind the Lists tab
M.LIST_PAGES = { sets = true, newset = true, teams = true, team = true }

function M.Render()
	if not win or not win:IsShown() then return end
	M.RaidBar()
	-- what stays put above the page (Settings' sub tabs), drawn first so the page starts below it
	local pinBefore = M.pinH or 0
	M.pinH = 0
	if M.tab == "settings" and G() then
		local pin = win.pin
		pin:Begin()
		M.SettingsTabs(pin)
		pin:End()
		M.pinH = math.floor(pin.content:GetHeight() + 0.5)
	elseif M.tab == "log" and G() then
		-- the Log draws its own strip as it goes (decision 175): until then it keeps the height it had, so the strip
		-- isn't hidden for a moment, which would take the keyboard from Find while it's being typed in
		M.pinH = pinBefore
	end
	-- the Lists draw the strip under the page as they go (decision 176), keeping its height until then
	-- (a raid team's page keeps Save team there the same way)
	if not ((M.tab == "lists" or M.tab == "team") and G()) then M.pinBotH = 0 end
	local placed, placedBot = M.pinH, M.pinBotH or 0
	M.Layout()
	if win.pin.scroll.bar then win.pin.scroll.bar:Hide() end
	local g = G()
	local sid = M.Set()
	local set = g and sid and g.listSets[sid]
	win.guild:SetText(ns.guildName and ("<" .. ns.guildName .. ">") or "")
	-- in gold, to stand out (Shweep, 8 Dec)
	win.setButton:SetText(UI.Color(L["List Set:"] .. " " .. (set and set.name or L["No List Set"]), T.gold))
	UI.FitButton(win.setButton, 40)
	local counts = M.Counts()
	local nTasks = #M.Tasks(counts)
	win.tasks.dot:SetShown(nTasks > 0)
	-- decision 145 (Shweep, 8 Dec: "also can we update tasks to be called Officer Tasks"); a raider sees the icon only
	-- for a newer CrownFall, and it stays Tasks for them
	UI.Tip(win.tasks, M.TasksTitle(), nTasks == 0 and L["Things that need your attention, like sign-offs, backups and updates."]
		or nTasks == 1 and L["One thing is waiting for you. Click to see it."]
		or string.format(L["%d things are waiting for you. Click to see them."], nTasks))
	-- a raider's only task is a newer CrownFall: the icon is for officers, and for a raider only while it holds that
	-- (decision 128)
	win.tasks:SetShown(officer() or nTasks > 0)
	for _, b in ipairs(win.tabs) do
		local n = counts[b.key] or 0
		b:SetText(b.label)
		local fs = b:GetFontString()
		fs:ClearAllPoints()
		if n > 0 then
			b.badge:Set(tostring(n), "badge")
			b.badge:Show()
			fs:SetPoint("LEFT", 14, 0)
			b:SetWidth(math.floor(fs:GetStringWidth() + b.badge:GetWidth() + 6 + 28 + 0.5))
		else
			b.badge:Hide()
			fs:SetPoint("CENTER", 0, 0)
			UI.FitButton(b, 64)
		end
		UI.Select(b, b.key == M.tab or (b.key == "lists" and M.LIST_PAGES[M.tab]))
		b.dot:SetShown(b.key == "settings" and M.DraftCount(g) > 0)
	end
	M.Footer(g)
	local ok, err = pcall(function()
		local left = win.left
		left:Begin()
		if not g then
			left:Text(L["Join a guild to use CrownFall. Its Lists and Log are kept for each guild."])
		elseif M.tab == "lists" then M.Lists(left, g, sid)
		elseif M.tab == "attendance" then M.Attendance(left, g, sid)
		elseif M.tab == "log" then M.Log(left, g)
		elseif M.tab == "settings" then M.Settings(left, g)
		elseif M.tab == "sets" then M.SetsPage(left, g)
		elseif M.tab == "newset" then M.NewSetPage(left, g)
		elseif M.tab == "teams" then M.TeamsPage(left, g)
		elseif M.tab == "team" then M.TeamPage(left, g)
		end
		left:End()
		if M.HasPanel() then
			local right = win.right
			right:Begin()
			M.Panel(right, g)
			right:End()
		end
	end)
	if not ok then ns.Error(err) end
	-- a page that drew its own strip as it went (the Log, decision 175; the Lists, decision 176) is placed by it now
	if M.pinH ~= placed or (M.pinBotH or 0) ~= placedBot then
		M.Layout()
		if win.pin.scroll.bar then win.pin.scroll.bar:Hide() end
	end
end

for _, msg in ipairs({ "Entry", "Call", "Group", "Roster", "Items", "Loot", "Sync", "Bell", "GuildChanged", "Login" }) do
	ns.Listen(msg, function() M.Dirty() end)
end

-- What waits in the window (decision 55): joins until marked, leaves until Attendance opens, other groups' Awards
function M.Counts()
	local c = { attendance = 0, log = 0 }
	local g, r = G(), Raid.Mine()
	if g and r then
		for key in pairs(Raid.joined) do
			local pid = g.charIndex[key]
			if not (pid and r.status[pid] and r.status[pid] ~= "A") then c.attendance = c.attendance + 1 end
		end
		for _ in pairs(Raid.left) do c.attendance = c.attendance + 1 end
	end
	c.log = M.othersNew or 0
	c.settings = officer() and M.settingsNew or 0
	return c
end
-- ---------------------------------------------------------------- the tasks (decision 117)

-- The newest time a Raid ended, while none runs: an officer is reminded to save a backup string after it
local function lastRaidEnd(g)
	local t
	for _, r in pairs(g.raids) do
		if not r.ended then return nil end
		if not t or r.ended > t then t = r.ended end
	end
	return t
end
local function backupSeen()
	local key = ns.GuildKey()
	return key and ns.db and ns.db.backupSeen and ns.db.backupSeen[key] or 0
end
function M.BackupDone(t)
	local key = ns.GuildKey()
	if not key or not ns.db then return end
	ns.db.backupSeen = ns.db.backupSeen or {}
	ns.db.backupSeen[key] = t or ns.Now()
	M.Dirty()
end
-- When you last copied a backup string for this guild (decision 121), and the tidying tasks you said to keep quiet
function M.BackupAt()
	local key = ns.GuildKey()
	return key and ns.db and ns.db.backupAt and ns.db.backupAt[key] or 0
end
local function kept()
	local key = ns.GuildKey()
	if not key or not ns.db then return nil end
	ns.db.kept = ns.db.kept or {}
	ns.db.kept[key] = ns.db.kept[key] or {}
	return ns.db.kept[key]
end
function M.Kept(id) local k = kept(); return k and k[id] or false end
function M.Keep(id)
	local k = kept()
	if k then k[id] = true end
	M.Dirty()
end

-- What waits for you, most pressing first: each { text, fn }
function M.TasksTitle() return officer() and L["Officer Tasks"] or L["Tasks"] end

function M.Tasks(counts)
	local g = G()
	local out = {}
	if not g then return out end
	local now = ns.Now()
	if officer() then
		for _, a in ipairs(E.OpenAsks(g, now)) do
			-- decision 132: the action first, by its name ("Trimming the Log: 1 of 3 sign-offs")
			local doing = C.AskDoing(g, a)
			if E.HasSigned(g, a, ns.Me()) then
				out[#out + 1] = { text = string.format(L["%s: %d of %d sign-offs"], C.Cap(doing), #a.signs, E.AskNeed(a)), fn = function() M.OpenAsk(a) end, later = true }
			else
				out[#out + 1] = { text = string.format(L["Sign off on %s? (%d of %d)"], doing, #a.signs, E.AskNeed(a)), fn = function() M.OpenAsk(a) end }
			end
		end
		local ended = lastRaidEnd(g)
		if ended and ended > backupSeen() then
			out[#out + 1] = { text = L["Save a backup string"], fn = function() M.BackupTask(ended) end }
		end
		-- decision 121: List Sets the Log shows are finished; then archived ones you've saved a backup since
		for _, f in ipairs(E.FinishedSets(g, now)) do
			local s = g.listSets[f.sid]
			if not M.Kept(f.sid) then out[#out + 1] = { text = string.format(L["%s looks finished. Archive it?"], s.name), fn = function() M.FinishedTask(f) end } end
		end
		-- decision 122: a big Log, to the guild master, who alone can ask to trim it
		if ns.myRank == 0 and #g.log >= E.BIG_LOG and not E.OpenStart(g, now) and not M.Kept("fresh:" .. math.floor(#g.log / E.BIG_LOG)) then
			out[#out + 1] = { text = string.format(L["The Log has %s. Trim it?"], C.Entries(#g.log)), fn = function() M.FreshTask() end }
		end
		local saved = M.BackupAt()
		for _, s in ipairs(E.SetsInOrder(g, true)) do
			if s.deleted and saved >= (s.deleted.t or 0) and not E.OpenAsk(g, "delete-set", s.id, now) and not M.Kept("gone:" .. s.id) then
				out[#out + 1] = { text = string.format(L["Delete %s for good?"], s.name), fn = function() M.DeleteTask(s.id) end }
			end
		end
		local c = counts or M.Counts()
		if (c.attendance or 0) > 0 then out[#out + 1] = { text = string.format(L["Attendance updates (%d)"], c.attendance), fn = function() M.Open("attendance") end } end
		if (c.log or 0) > 0 then out[#out + 1] = { text = string.format(L["The other group's Awards (%d)"], c.log), fn = function() M.Open("log") end } end
		if (c.settings or 0) > 0 then out[#out + 1] = { text = string.format(L["Settings another officer changed (%d)"], c.settings), fn = function() M.Open("settings", "guild") end } end
		local wait = #Sync.Unverified() + #Sync.StartsToCheck()
		if wait > 0 then out[#out + 1] = { text = string.format(L["Entries to check (%d)"], wait), fn = function() M.Open("log") end } end
		local forks = #Sync.Forks()
		if forks > 0 then out[#out + 1] = { text = string.format(L["Changes made at the same time (%d)"], forks), fn = function() M.Open("log") end } end
	end
	if Sync.newer then
		out[#out + 1] = { text = string.format(L["Update to CrownFall %s"], Sync.newer), fn = function()
			ns.Print(string.format(L["CrownFall %s is out. You have %s."], Sync.newer, ns.VERSION))
		end }
	end
	-- what needs you before what only waits on others
	local first, later = {}, {}
	for _, t in ipairs(out) do if t.later then later[#later + 1] = t else first[#first + 1] = t end end
	for _, t in ipairs(later) do first[#first + 1] = t end
	return first
end

function M.TasksMenu(anchor)
	local items = { { title = true, text = M.TasksTitle() } }
	for _, t in ipairs(M.Tasks()) do items[#items + 1] = { text = t.text, fn = t.fn } end
	if #items == 1 then items[#items + 1] = { text = L["Nothing waiting for you."], fn = function() end, disabled = true } end
	UI.Menu(anchor, items, 320, nil, { fight = true })
end

-- An ask, where it's answered
function M.OpenAsk(a)
	if a.what == "delete-set" then M.Open("sets")
	elseif a.what == "start-over" then
		M.Open("settings", "guild")
		local g = G()
		if g and not E.HasSigned(g, a, ns.Me()) then ns.After(0, function() M.StartOverSign(a) end) end
	elseif a.what == "fresh-start" then
		M.Open("settings", "guild")
		local g = G()
		if g and not E.HasSigned(g, a, ns.Me()) then ns.After(0, function() M.FreshSign(a) end) end
	elseif a.what == "import" then
		local g = G()
		if g and not E.HasSigned(g, a, ns.Me()) then M.Import() else M.Open("log") end
	elseif a.what == "reset-settings" then
		M.Open("settings", "guild")
		local g = G()
		if g and not E.HasSigned(g, a, ns.Me()) then ns.After(0, function() M.ResetSign(a) end) end
	elseif a.what == "remove-player" then
		local g = G()
		if g and g.listSets[a.set] then M.sid = a.set; M.lid = nil end
		M.Open("lists")
		if g and not E.HasSigned(g, a, ns.Me()) then ns.After(0, function() M.RemoveSign(a) end) end
	end
end

-- After a Raid ends, each officer is asked to save a backup string somewhere safe (Shweep, 8 Dec)
function M.BackupTask(ended)
	D.Show({ title = L["Save a backup string"], width = 460,
		text = L["A Raid ended, so now's a good time to save a backup. It has everything, including the Log, so officers can restore it all if something goes wrong. Keep it somewhere safe outside the game, like a pinned message in your officers' Discord."],
		buttons = {
			{ L["Copy a backup"], function() M.BackupDone(ended); ns.After(0, M.CopyBackup) end },
			{ L["Dismiss"], function() M.BackupDone(ended) end },
			{ L["Later"], nil, focus = true },
		} })
end

-- A List Set the Log shows is finished (decision 121): why, from the facts, and Archive, Keep it or Later
function M.FinishedTask(f)
	local g = G()
	local s, by = g and g.listSets[f.sid], g and g.listSets[f.by]
	if not (s and by) then return end
	local why = E.LastRaidOf(g, s.id) and string.format(L["%s has had Raids in %d raid weeks since the last Raid on %s."], by.name, f.n, s.name)
		or string.format(L["%s has had Raids in %d raid weeks since %s was made, and %s has had none."], by.name, f.n, s.name, s.name)
	D.Show({ title = string.format(L["Tidy %s?"], s.name), width = 460,
		text = why .. " " .. L["Archiving it tidies the List Sets page for everyone. Its Lists, Positions and Log are kept, and an officer can restore it. Once it's archived and you've saved a backup string since, CrownFall offers to delete it for good."],
		buttons = {
			{ L["Archive"], function() act("DeleteSet", s.id) end },
			{ L["Keep it"], function() M.Keep(f.sid) end },
			{ L["Later"], nil, focus = true },
		} })
end

-- Deleting a List Set for good, in words: one for testing goes on one officer's word (decision 127), the rest take
-- Sign-offs needed
function M.DeleteWords(g, s)
	local n = E.DeleteNeed(g, s.id)
	local ask = n <= 1 and string.format(L["Delete %s for good?"], s.name) or string.format(L["Ask to delete %s for good?"], s.name)
	local takes = E.IsTestSet(s) and L["It's a List Set for testing, so one officer is enough. It's deleted as soon as you confirm."]
		or needWords(n, L["Sign-offs needed is 1, so the List Set is deleted as soon as you confirm."])
	return ask .. " " .. takes .. " " .. L["Its Lists and Positions are then deleted for everyone and can't be restored. Its Log entries stay."]
end
function M.ConfirmDelete(g, s)
	local n = E.DeleteNeed(g, s.id)
	D.Confirm(L["Delete for good"], M.DeleteWords(g, s), n <= 1 and L["Delete for good"] or L["Ask"], function() act("AskDelete", s.id) end, L["Not now"])
end

-- An archived List Set, with a backup string saved since: Delete for good (or Ask), Keep it or Later
function M.DeleteTask(sid)
	local g = G()
	local s = g and g.listSets[sid]
	if not (s and s.deleted and not s.gone) then return end
	local n = E.DeleteNeed(g, sid)
	D.Show({ title = L["Delete for good"], width = 460,
		text = string.format(L["%s was archived on %s, and you've saved a backup string since."], s.name, ns.Day(s.deleted.t)) .. " "
			.. M.DeleteWords(g, s),
		buttons = {
			{ n <= 1 and L["Delete for good"] or L["Ask"], function() act("AskDelete", sid) end },
			{ L["Keep it"], function() M.Keep("gone:" .. sid) end },
			{ L["Later"], nil, focus = true },
		} })
end

-- Another officer changed a guild setting or the LC items: a badge on Settings until you open it, and a New tag on
-- each line that changed, for that visit
M.settingsNew, M.settingsKeys, M.settingsShown = 0, {}, {}
local function settingKeys(e)
	if e.k == "lc-mark" then return { lc = true } end
	if e.k == "loot-rule" then return { lootRules = true } end
	if e.k == "sign" and e.what == "reset-settings" then
		local g = G()
		local a = g and g.asks[e.ask]
		if a and a.done == e.id then local r = {}; for key in pairs(a.vals or {}) do r[key] = true end; return r end
		return nil
	end
	if e.k ~= "setting" then return nil end
	if e.reset then local r = {}; for key in pairs(e.vals or {}) do r[key] = true end; return r end
	return e.key and e.key ~= "usual" and { [e.key] = true } or nil
end
ns.Listen("Entry", function(e, mine)
	if mine or not M.settingsSeen then return end
	local g = G()
	if not g or #g.log <= M.settingsSeen then return end
	local onIt = win and win:IsShown() and M.tab == "settings"
	for i = M.settingsSeen + 1, #g.log do
		local x = g.log[i]
		local keys = x and x.rec ~= ns.Me() and settingKeys(x)
		if keys then
			for key in pairs(keys) do
				if onIt then M.settingsShown[key] = true else M.settingsKeys[key] = true end
			end
			if not onIt then M.settingsNew = M.settingsNew + 1 end
		end
	end
	M.settingsSeen = #g.log
	ns.Signal("Bell")
end)
ns.Listen("Entry", function(e, mine)
	if mine or not M.logSeen then return end
	local g = G()
	if g and #g.log > M.logSeen and not (win and win:IsShown() and M.tab == "log") then
		local n = 0
		for i = M.logSeen + 1, #g.log do
			local x = g.log[i]
			if (x.k == "award" or x.k == "award-no-suicide") and x.rec ~= ns.Me() then n = n + 1 end
		end
		M.othersNew = n
		ns.Signal("Bell")
	end
end)
ns.Listen("Login", function() local g = G(); M.logSeen = g and #g.log or 0; M.settingsSeen = M.logSeen end)

-- ---------------------------------------------------------------- combat: fade out or lock (Settings, Player)

local function fightStarts()
	-- no box of the window keeps the keyboard in a fight
	if win then
		for _, body in ipairs({ win.left, win.right, win.pin, win.pinBottom }) do
			for _, e in ipairs(body.pools.edit or {}) do if e:HasFocus() then e:ClearFocus() end end
		end
	end
	-- (one opened by hand during this fight stays: a boss fight can start after combat did, decision 212)
	if win and win:IsShown() and ns.you.combat == "fade" and not M.byHand then
		M.fadedInFight = true
		win:Hide()
	elseif win and win:IsShown() then
		M.Render()
	end
	-- the bid panel's own window fades or locks with the main window (decision 172)
	M.RenderPop()
	if M.resizing then M.StopResize() end
end
-- Combat can end while the boss fight goes on (an intermission): the window comes back once both are over, when the
-- boss fight or the game's restriction ends, or a look a second later finds it over (self-audit C6)
local lookAgain
local function fightEnds()
	if fight() then
		if (M.fadedInFight or M.byHand) and not lookAgain and not (InCombatLockdown and InCombatLockdown()) then
			lookAgain = true
			ns.After(1, function() lookAgain = false; fightEnds() end)
		end
		return
	end
	M.byHand = nil
	if M.fadedInFight then M.fadedInFight = false; if win then win:Show() end end
	M.Dirty()
end
ns.On("PLAYER_REGEN_DISABLED", fightStarts)
ns.On("PLAYER_REGEN_ENABLED", fightEnds)
ns.On("ENCOUNTER_END", function() ns.After(0.5, fightEnds) end)
-- a boss fight can start or end without combat changing
ns.On("ADDON_RESTRICTION_STATE_CHANGED", function() if fight() then fightStarts() else fightEnds() end end)

-- ---------------------------------------------------------------- the List Set menu and the Raid bar

function M.SetMenu(anchor)
	local g = G()
	if not g then return end
	local items = { { title = true, text = L["Look at a List Set"] } }
	for _, s in ipairs(E.SetsInOrder(g, false)) do
		items[#items + 1] = { text = s.name, checked = s.id == M.sid, radio = true, fn = function() M.sid = s.id; M.lid = nil; if M.tab == "sets" or M.tab == "newset" then M.tab = "lists" end; M.Dirty() end }
	end
	items[#items + 1] = { text = L["List Sets..."], fn = function() M.Open("sets") end }
	UI.Menu(anchor, items, 220, nil, { fight = true })
end

local function raidButton(i, label, fn, opts)
	local b = win.raidButtons[i]
	opts = opts or {}
	b:SetText(label)
	UI.FitButton(b, 80)
	b:SetScript("OnClick", fn)
	if opts.disabled then b:Disable() else b:Enable() end
	UI.Tip(b, opts.tip and label or nil, opts.disabled and opts.why or opts.tip)
	b:ClearAllPoints()
	if i == 1 then b:SetPoint("RIGHT", win.raidBar, "RIGHT", -10, 0) else b:SetPoint("RIGHT", win.raidButtons[i - 1], "LEFT", -6, 0) end
	b:Show()
end

local function since(t) return ns.Clock(t) end

-- Present, Waitlist and Absent over the List Set's Players; with a raid team on it, only the team is Absent
function M.StatusCounts(g, r)
	local n = { P = 0, W = 0, A = 0 }
	local set = g.listSets[r.set]
	for pid in pairs(set and set.members or {}) do
		local st = r.status[pid] or "A"
		if st ~= "A" or not E.OffTeam(g, r.set, pid) then n[st] = (n[st] or 0) + 1 end
	end
	return n
end

local function dot(on)
	local c = on and T.green or T.edge
	win.dot:SetVertexColor(c[1], c[2], c[3], 1)
	win.dotGlow:SetVertexColor(c[1], c[2], c[3], 0.28)
	win.dotGlow:SetShown(on)
end

function M.RaidBar()
	for _, b in ipairs(win.raidButtons) do b:Hide() end
	win.raidCounts:SetText("")
	win.raidLine2:SetText("")
	local g = G()
	if not g then win.raidText:SetText(""); dot(false); return end
	local mine, cur = Raid.Mine(), Raid.Current()
	local running = E.Running(g, ns.Now())
	local locked = fight()
	local lockWhy = L["Not while in combat."]
	local r = mine or cur
	local second = {}
	if r then
		local set = g.listSets[r.set]
		dot(true)
		win.raidText:SetText(string.format(L["Raid running in %s"], set and set.name or "?") .. UI.Color(" " .. string.format(L["since %s"], since(r.start)), T.ink))
		local n = M.StatusCounts(g, r)
		win.raidCounts:SetText(string.format(L["%d Present, %d on the Waitlist, %d Absent"], n.P, n.W, n.A))
		if not mine and officer() then second[#second + 1] = UI.Color(string.format(L["Read-only while %s runs the Raid."], cur.lm), T.gold) end
		for _, o in ipairs(running) do
			if o.id ~= r.id then
				local on = 0
				for _, st in pairs(o.status) do if st ~= "A" then on = on + 1 end end
				local oset = g.listSets[o.set]
				second[#second + 1] = string.format(L["Also in %s tonight:"], oset and oset.name or "?") .. " "
					.. UI.Color(string.format(L["%s's group"], o.lm), T.O) .. ", " .. (on == 1 and L["1 Player"] or string.format(L["%d Players"], on))
			end
		end
	else
		local sid = M.Set()
		local set = sid and g.listSets[sid]
		if #running > 0 then
			-- each Loot Master's Raid, by name (decision 151): "Cass Wren's and Bram Oakhart's Raids"
			local names = {}
			for _, o in ipairs(running) do names[#names + 1] = string.format(L["%s's"], o.lm) end
			dot(true)
			if #names == 1 then win.raidText:SetText(string.format(L["Running now: %s Raid."], names[1]))
			else
				local last = table.remove(names)
				win.raidText:SetText(string.format(L["Running now: %s and %s Raids."], table.concat(names, ", "), last))
			end
		else
			dot(false)
			win.raidText:SetText(L["No Raid running."])
		end
		if officer() and set then
			raidButton(1, string.format(L["Start Raid on %s"], set.name), function() M.StartRaid(sid) end, { disabled = locked, why = lockWhy })
		end
	end
	if mine then
		raidButton(1, L["End Raid"], function()
			D.Confirm(L["End Raid"], L["End tonight's Raid? Awards stop until a Raid starts again. Attendance is kept."], L["End Raid"], function() act("EndRaid", mine.id, "end") end, L["Keep raiding"])
		end, { disabled = locked, why = lockWhy })
		-- the bid panel in a window of its own, or back in here (decision 172)
		local words, tip = M.PopButtonWords()
		raidButton(2, words, function() M.PopOut(not ns.you.popOut) end, { tip = tip })
	elseif cur and officer() then
		raidButton(1, M.TookFromMe(g, cur) and L["Take it back"] or L["Take over"], function() M.TakeOver(cur) end,
			{ disabled = locked, why = lockWhy, tip = L["Any officer in the raid group can take over a running Raid. Handy if the Loot Master disconnects."] })
		local sid = M.Set()
		if sid then
			raidButton(2, L["Start Raid"], function() M.StartRaid(sid) end, { disabled = locked, why = lockWhy, tip = L["Start your own Raid, for a second group on the same List Set."] })
		end
	end
	if locked then second = { UI.Color(L["In combat. You can look around, but changes wait until combat ends."], T.amber) } end
	win.raidLine2:SetText(table.concat(second, "   "))
	-- the counts give way to the buttons on a narrow window
	local room = win:GetWidth() - 60 - (win.raidText:GetStringWidth() or 0)
	for _, b in ipairs(win.raidButtons) do if b:IsShown() then room = room - b:GetWidth() - 6 end end
	win.raidCounts:SetShown(room > (win.raidCounts:GetStringWidth() or 0) + 14)
	win.raidBar:SetHeight(#second > 0 and 64 or 40)
end

-- The footer: who runs the Raid you're in, or who you are
function M.Footer(g)
	local r = g and Raid.Current()
	if r then win.footText:SetText(string.format(L["Loot Master: %s"], r.lm))
	elseif g then win.footText:SetText(officer() and string.format(L["Officer view: %s"], ns.Me()) or string.format(L["Raider view: %s"], ns.Me()))
	else win.footText:SetText("") end
	M.SyncFoot()
end

-- The footer's sync line and round arrow (decision 156): how this copy stands with the officers' copies, and asking
-- the other copies now, once in 30 seconds (the same as /cf sync and Check again)
local STANDING = {
	inStep = { L["Up to date as of %s"], "dim", L["The last time CrownFall checked with an officer and you had everything. It syncs automatically."] },
	catching = { L["Syncing: %d of %d changes"], "blue", L["You're getting the changes you missed."] },
	asking = { L["Checking for changes"], "dim", L["Checking with your guild for anything you're missing."] },
	behind = { L["Missing some changes"], "amber", L["An officer has changes you don't have yet. You'll get them automatically, or press the round arrow to sync now."] },
	unheard = { L["Not synced with an officer yet"], "dim", L["CrownFall hasn't heard from another officer since you logged in. That's normal if you're the only one online."],
		-- a raider's own tooltip (decision 169)
		raider = L["CrownFall hasn't heard from an officer since you logged in. You'll sync once an officer with CrownFall is online."] },
}
function M.SyncFoot()
	if not win or not win.syncText then return end
	-- a newer CrownFall an officer's copy has (decision 201)
	local new = Sync.newer
	win.version:SetText(new and string.format(L["%s, %s is out"], ns.VERSION, new) or ns.VERSION)
	local vc = new and UI.COLORS.amber or T.dim
	win.version:SetTextColor(vc[1], vc[2], vc[3])
	UI.Tip(win.versionHit, new and string.format(L["CrownFall %s is out"], new) or nil,
		new and string.format(L["You have %s. Get the new one where you got CrownFall, then restart the game or type /reload."], ns.VERSION) or nil)
	local kind, a, b = Sync.Standing()
	local st = STANDING[kind or ""]
	win.syncText:SetShown(st ~= nil)
	win.syncBtn:SetShown(st ~= nil)
	if not st then return end
	local text
	if kind == "inStep" then text = string.format(st[1], ns.When(a))
	elseif kind == "catching" then text = b and string.format(st[1], a, b) or L["Syncing"]
	else text = st[1] end
	win.syncText:SetText(text)
	local c = UI.COLORS[st[2]] or T.dim
	win.syncText:SetTextColor(c[1], c[2], c[3])
	UI.Tip(win.syncHit, text, st.raider and not officer() and st.raider or st[3])
	local wait = Sync.AskWait()
	win.syncBtn:SetEnabled(not fight() and wait == 0)
	UI.Tip(win.syncBtn, L["Sync now"], fight() and L["Not while in combat."]
		or wait > 0 and Sync.AgainIn(wait)
		or L["Checks with your guild for anything you're missing. You can do this once every 30 seconds."])
end

function M.AskNow()
	Sync.AskNow()
	M.SyncFoot()
end

-- Take over asks first (decision 70); Take it back is the same, for the officer it was taken from
function M.TakeOver(r)
	D.Confirm(L["Take over"], string.format(L["Take over %s's Raid? You'll be its Loot Master from now on. %s can take it back."], r.lm, r.lm),
		L["Take over"], function()
			if act("TakeOver", r.id) then ns.Print(L["You're the Loot Master now."]) end
		end, L["Not now"])
end

-- The Take over that made someone else the Loot Master of a Raid I ran, if it's the latest
function M.TookFromMe(g, r)
	if not r or E.Key(r.lm) == E.Key(ns.Me()) then return nil end
	for i = #g.log, 1, -1 do
		local e = g.log[i]
		if e.k == "raid-take-over" and e.raid == r.id and not g.undone[e.id] then
			return E.Key(e.from) == E.Key(ns.Me()) and e or nil
		end
	end
	return nil
end

function M.StartRaid(sid)
	local g = G()
	local set = g and g.listSets[sid]
	if not set then return end
	local inst = Raid.Instance()
	local function go(link)
		local e, why = Raid.Start(sid, link)
		if not e then ns.Print(M.Why(why)) else M.Open("attendance") end
		M.Dirty()
	end
	-- decision 136: a List Set for a raid known only by name is that raid's by name until it has the game's number
	local gf = inst and Raid.GFName(inst.id)
	local here = inst and E.SetByInstance(g, inst.id, inst.name, gf)
	local dungeon = Raid.Dungeon()
	-- (a List Set for all raids is for this one too, unless the raid has its own: decision 213)
	if inst and here and here ~= sid then
		D.Confirm(L["Start Raid"], string.format(L["You're in %s, and %s is that raid's List Set. Start on %s anyway?"], inst.name or "?", g.listSets[here].name, set.name),
			string.format(L["Start on %s"], set.name), function() go() end, L["Not now"])
	elseif dungeon and type(set.inst) == "table" and not E.SetIsFor(set.inst, dungeon, gf) then
		if set.inst.id == nil and dungeon.type == "raid" then
			-- decision 136: for a raid known by name, in a raid of another name: yes makes it this raid's
			D.Confirm(L["Start Raid"], string.format(L["You're in %s, and %s is for %s. Start on %s anyway? It becomes %s's List Set."],
				dungeon.name or "?", set.name, set.inst.name or "?", set.name, gf or dungeon.name or "?"),
				string.format(L["Start on %s"], set.name), function() go(true) end, L["Not now"])
		else
			-- decision 125: a List Set for another raid or dungeon (a test one tied to the Deadmines, say)
			D.Confirm(L["Start Raid"], string.format(L["You're in %s, and %s is for %s. Start on %s anyway?"], dungeon.name or "?", set.name, C.InstName(set.inst), set.name),
				string.format(L["Start on %s"], set.name), function() go() end, L["Not now"])
		end
	else
		go()
	end
end

-- ---------------------------------------------------------------- Lists

-- The List for an item up now: the one picked, else its usual List, else the set's first (decision 34)
function M.ListFor(up)
	local g, r = G(), Raid.Current()
	if not (g and up) then return nil end
	local sid = r and r.set or M.Set()
	local picked = M.pick[up.key]
	if picked and g.lists[picked] and g.lists[picked].set == sid and not g.lists[picked].deleted then return picked end
	local lid = E.UsualList(g, sid, up.item)
	if lid then return lid end
	local first = E.SetLists(g, sid)[1]
	return first and first.id
end

-- The item the Filter's Only who can use it looks at: the item up now in my Raid, or the call's
local function filterItem()
	local g, r = G(), Raid.Mine()
	local up = g and r and E.UpNow(g, r.id)
	if up then return up.item end
	local call = Sync.call
	return call and call.itemRec or nil
end

-- Away Guests: Guests who aren't Present or on the Waitlist in a running Raid of the set. One put on its raid team is
-- one of the team (decision 220)
local function awayGuests(g, sid)
	local r = Raid.Current()
	local away = {}
	local set = g.listSets[sid]
	local team = E.TeamOf(g, sid)
	for pid in pairs(set and set.members or {}) do
		local pl = g.players[pid]
		if pl and pl.guest and not (team and E.TeamPlayers(g, team.id)[pid]) then
			local here = false
			for _, run in ipairs(E.Running(g, ns.Now())) do
				if run.set == sid and run.status[pid] and run.status[pid] ~= "A" then here = true end
			end
			if not here then away[pid] = true end
		end
	end
	local _ = r
	return away
end

-- Those a List Set with a raid team leaves out: everyone not on it, unless they're Present or on the Waitlist in a Raid
-- running on it (decision 220). every: whatever the Filter says. Their spots stay as they are. Guests have their own
-- rule (awayGuests).
function M.NotOnTeam(g, sid, every)
	local out, n = {}, 0
	if not E.TeamOf(g, sid) or (M.filter.everyone[sid] and not every) then return out, 0 end
	local here = {}
	for _, r in ipairs(E.Running(g, ns.Now())) do
		if r.set == sid then for pid, st in pairs(r.status) do if st == "P" or st == "W" then here[pid] = true end end end
	end
	for pid in pairs(g.listSets[sid].members) do
		local pl = g.players[pid]
		if not here[pid] and not (pl and pl.guest) and E.OffTeam(g, sid, pid) then out[pid] = true; n = n + 1 end
	end
	return out, n
end

-- Who the List as text leaves out: the Guests who aren't here, and those not on its raid team, as the window does
function M.LeftOut(g, sid)
	local out = M.NotOnTeam(g, sid)
	for pid in pairs(awayGuests(g, sid)) do out[pid] = true end
	return out
end

-- Who a List hides now: { [pid] = true } and how many
function M.Hidden(g, sid)
	local hidden, n = M.NotOnTeam(g, sid), 0
	local r = Raid.Current()
	local me = E.PlayerOfChar(g, ns.Me())
	if ns.you.ourRaid and r and r.set == sid then
		for pid in pairs(g.listSets[sid].members) do
			local st = r.status[pid]
			if st ~= "P" and st ~= "W" and pid ~= me then hidden[pid] = true end
		end
	end
	local item = M.filter.can and filterItem()
	if item then
		local alts = Raid.Alts(g, sid)
		for pid in pairs(g.listSets[sid].members) do
			if E.CanUse(pclass(g, pid, alts), item) == "cant" then hidden[pid] = true end
		end
	end
	if not M.filter.guests then
		for pid in pairs(awayGuests(g, sid)) do hidden[pid] = true end
	end
	for _ in pairs(hidden) do n = n + 1 end
	return hidden, n
end

function M.FilterMenu(anchor)
	UI.LiveMenu(anchor, function()
		local g, sid = G(), M.Set()
		local r = Raid.Current()
		local item = filterItem()
		local away = 0
		if g and sid then for _ in pairs(awayGuests(g, sid)) do away = away + 1 end end
		local team = g and sid and E.TeamOf(g, sid)
		local off = team and select(2, M.NotOnTeam(g, sid, true)) or 0
		-- decision 131: a choice that can't apply now says why in a few words, and a count of none isn't shown
		local items = {
			{ text = L["Only our raid"], checked = ns.you.ourRaid and true or false, keep = true, disabled = not r, why = L["Only during a Raid"],
				tip = L["Shows Present and Waitlist Players. Hides Absent Players and the other group."],
				fn = function(on) ns.you.ourRaid = on; M.Dirty() end },
			{ text = L["Only who can use it"], checked = M.filter.can, keep = true, disabled = not item, why = L["No item is up now"],
				fn = function(on) M.filter.can = on; M.Dirty() end },
			{ text = away > 0 and string.format(L["Show Guests who aren't here (%d)"], away) or L["Show Guests who aren't here"],
				checked = M.filter.guests, keep = true, disabled = away == 0, why = L["No Guests are away"],
				fn = function(on) M.filter.guests = on; M.Dirty() end },
		}
		-- only on a List Set with a raid team, so guilds without one never see it (decision 220)
		if team then
			table.insert(items, 1, { text = off > 0 and string.format(L["Show Players not on %s (%d)"], team.name, off) or string.format(L["Show Players not on %s"], team.name),
				checked = M.filter.everyone[sid] or false, keep = true, disabled = off == 0, why = L["Everyone is on the team"],
				fn = function(on) M.filter.everyone[sid] = on or nil; M.Dirty() end })
		end
		return items
	end, 260, { fight = true })
end

-- A row on a List: Position, the name and its tags, the status pill, Missed. One pooled button each.
local ROW_H = 32
local STATUS_X, MISSED_W = 150, 52
local NAME_X = 42   -- where a row's name starts: its Position, 6 in and 26 wide, then 10
local function makeRow(parent)
	local b = CreateFrame("Button", nil, parent)
	b:SetHeight(ROW_H)
	b.bg = b:CreateTexture(nil, "BACKGROUND")
	b.bg:SetAllPoints()
	b.bg:SetColorTexture(1, 1, 1, 1)
	b.sep = b:CreateTexture(nil, "BORDER")
	b.sep:SetColorTexture(T.sep[1], T.sep[2], T.sep[3], 1)
	b.sep:SetHeight(1)
	b.sep:SetPoint("TOPLEFT", 0, 0)
	b.sep:SetPoint("TOPRIGHT", 0, 0)
	b.bar = b:CreateTexture(nil, "ARTWORK")
	b.bar:SetColorTexture(1, 1, 1, 1)
	b.bar:SetWidth(3)
	b.bar:SetPoint("TOPLEFT", 0, 0)
	b.bar:SetPoint("BOTTOMLEFT", 0, 0)
	b.hl = b:CreateTexture(nil, "HIGHLIGHT")
	b.hl:SetAllPoints()
	b.hl:SetColorTexture(1, 1, 1, 0.04)
	b.pos = UI.Text(b, "body")
	b.pos:SetPoint("LEFT", 6, 0)
	b.pos:SetWidth(26)
	b.pos:SetJustifyH("RIGHT")
	b.pos:SetTextColor(T.dim[1], T.dim[2], T.dim[3])
	b.name = UI.Text(b, "bold")
	b.name:SetPoint("LEFT", b.pos, "RIGHT", 10, 0)
	b.name:SetWordWrap(false)
	b.tags = {}
	for i = 1, 3 do b.tags[i] = UI.Tag(b); b.tags[i]:EnableMouse(false) end
	b.status = UI.Tag(b)
	b.status:EnableMouse(false)
	b.missed = UI.Text(b, "body")
	b.missed:SetPoint("RIGHT", -10, 0)
	b.missed:SetWidth(MISSED_W)
	b.missed:SetJustifyH("RIGHT")
	b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	b:SetScript("OnEnter", function(self)
		if not self.tip then return end
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:SetText(self.tip[1], 1, 0.82, 0.25)
		for i = 2, #self.tip do GameTooltip:AddLine(self.tip[i], 1, 1, 1, true) end
		GameTooltip:Show()
	end)
	b:SetScript("OnLeave", function() GameTooltip:Hide() end)
	-- tags: { { text, kind } }; status: P, W, A, O or nil; look: bid, win, me
	function b:Fill(pos, name, tags, status, missed, flagged, look, faded)
		self.pos:SetText(pos)
		self.name:SetText(name)
		self.name:SetAlpha(faded or 1)
		-- the name and its tags share the room before the Status column: the tags keep theirs and a long name ends in
		-- "..."; past a short name, the last tags give way (self-audit C13)
		local room = self:GetWidth() - STATUS_X - 8 - NAME_X
		local n = 0
		for i, t in ipairs(self.tags) do
			if tags[i] then t:Set(tags[i][1], tags[i][2]); n = i end
		end
		local function tagsW(k)
			local w = 0
			for i = 1, k do w = w + 7 + self.tags[i]:GetWidth() end
			return w
		end
		while n > 0 and room - tagsW(n) < 60 do n = n - 1 end
		local nameW = math.min((self.name:GetStringWidth() or 0) + 2, math.max(20, room - tagsW(n)))
		self.name:SetWidth(math.max(20, nameW))
		local x = self.name
		for i, t in ipairs(self.tags) do
			if i <= n then
				t:ClearAllPoints()
				t:SetPoint("LEFT", x, "RIGHT", 7, 0)
				t:Show()
				x = t
			else
				t:Hide()
			end
		end
		if status then
			self.status:Set(status == "O" and L["Other group"] or C.STATUS[status] or status, status)
			self.status:ClearAllPoints()
			self.status:SetPoint("LEFT", self, "RIGHT", -STATUS_X, 0)
			self.status:Show()
		else
			self.status:Hide()
		end
		self.missed:SetText(missed or "")
		local mc = flagged and T.red or T.ink
		self.missed:SetFontObject(flagged and UI.F.bold or UI.F.body)
		self.missed:SetTextColor(mc[1], mc[2], mc[3])
		local bg = look == "win" and T.winRow or look == "bid" and T.bid or T.row
		self.bg:SetVertexColor(bg[1], bg[2], bg[3], 1)
		local bar = look == "win" and T.gem2 or look == "me" and T.gold or nil
		if bar then self.bar:SetVertexColor(bar[1], bar[2], bar[3], 1); self.bar:Show() else self.bar:Hide() end
	end
	return b
end

local function playerTip(g, sid, pid, ask, shown)
	local t = { pname(g, pid, shown) }
	if shown[pid] then t[2] = string.format(L["An alt of %s. It uses their spot."], cname(g, pid)) end
	local alts = E.Alts(g, pid)
	if #alts > 0 then
		local n = {}
		for _, c in ipairs(alts) do n[#n + 1] = UI.ClassName(c.name, c.class) end
		t[#t + 1] = L["Alts"] .. ": " .. table.concat(n, ", ")
	end
	local pl = g.players[pid]
	if pl and pl.guest then
		t[#t + 1] = L["Guest: not in the guild, like a pug or a friend from another guild."]
		-- decision 163: what happens, with the plural right
		local weeks = g.settings.guestWeeks or 4
		if awayGuests(g, sid)[pid] then
			t[#t + 1] = weeks == 1 and L["If they miss a raid week, CrownFall removes them from this List Set."]
				or string.format(L["If they miss %d raid weeks in a row, CrownFall removes them from this List Set."], weeks)
		end
	end
	if pl and pl.note and pl.note ~= "" then t[#t + 1] = L["Note"] .. ": " .. pl.note end
	local missed, flagged = E.Missed(g, sid, pid, ns.CurWeek())
	-- decision 163: one week as Attendance says it, and Flagged in the words of Settings (batch 2, G12)
	if missed > 0 then
		local text = missed == 1 and L["Missed last week."] or string.format(L["Missed %d weeks in a row."], missed)
		if flagged then text = text .. " " .. L["CrownFall marks them Flagged. Any move is up to an officer."] end
		t[#t + 1] = text
	end
	local team = E.TeamOf(g, sid)
	if team and E.OffTeam(g, sid, pid) then t[#t + 1] = string.format(L["Not on %s. Their spot on these Lists is kept."], team.name) end
	-- decision 163: what the row's "Taking off?" tag means, for raiders too
	if ask then
		t[#t + 1] = string.format(L["%s asked to remove them from this List Set. %d of %d officers have signed off."], ask.rec, #ask.signs, E.AskNeed(ask))
	end
	if canList(sid) then t[#t + 1] = "|cff999999" .. L["Click for moves, notes and characters."] .. "|r" end
	return t
end

local STATUS_COLOR = { P = CO.green, W = T.W, A = T.A }

function M.Lists(b, g, sid)
	M.pinBotH = 0
	local set = sid and g.listSets[sid]
	if not set then
		b:Heading(L["No List Sets yet"])
		b:Text(L["A List Set holds the Lists for one raid, like Weapon, Armor and Tier. An officer makes one from pasted names or the guild's ranks."])
		b:Row(28)
		if canAct() then b:Button(L["New List Set"], function() M.Open("newset") end, { style = "primary", h = 28, icon = UI.ICON.plus, iconSize = 12 }) end
		b:Button(L["List Sets..."], function() M.Open("sets") end, { h = 28 })
		b:EndRow()
		return
	end
	-- a List Set just made says how its Lists started (decision 107)
	if M.made and M.made.sid == sid then
		b:BoxStart("join", { gap = 8 })
		b:Text(M.made.text)
		b:Row(24)
		b:Button(L["Got it"], function() M.made = nil; M.Dirty() end, { h = 22 })
		b:EndRow()
		b:BoxEnd()
	end
	local looking = M.LookingAt(sid)
	if looking then
		local last = E.LastRaidOf(g, sid)
		local tonightSet = g.listSets[looking.set]
		b:BoxStart("notice", { gap = 10 })
		b:Text(string.format(L["Looking at %s"], set.name), { font = "bold" })
		b:Dim(last and string.format(L["Read-only. Positions after its last Raid, %s."], ns.Day(last)) or string.format(L["Read-only. %s hasn't had a Raid yet."], set.name))
		b:Text(string.format(L["Loot and Awards still use %s, tonight's List Set."], tonightSet and tonightSet.name or "?"), { font = "small", color = T.amber })
		b:Row(28)
		b:Button(string.format(L["Back to %s"], tonightSet and tonightSet.name or "?"), function() M.sid = looking.set; M.lid = nil; M.Dirty() end, { style = "primary", h = 26 })
		b:EndRow()
		b:BoxEnd()
	end
	-- someone on the raid team with no spot here yet, such as one put on it before they were on any List (decision 220)
	local team = E.TeamOf(g, sid)
	local without = team and canList(sid) and E.NotOnSet(g, sid, E.TeamList(g, team.id)) or {}
	if #without > 0 then
		b:BoxStart("notice", { gap = 8 })
		b:Text(M.NoSpotWords(without, set.name) .. " " .. string.format(L["They're on %s."], team.name))
		b:Row(28)
		b:Button(#without == 1 and L["Give them a spot"] or L["Give them spots"], function() M.AskSpots(g, { sid }, without, nil, L["Give spots"]) end,
			{ h = 26, disabled = fight(), why = WHY.combat })
		b:EndRow()
		b:BoxEnd()
	end
	local hint
	if looking then hint = nil
	elseif not officer() then hint = L["Read-only. Only officers can change these Lists."]
	elseif canAct() and Raid.Current() then hint = L["Bidders come from the call for bids. Change anyone's status in Attendance."] end
	local lists = E.SetLists(g, sid)
	if not (M.lid and g.lists[M.lid] and g.lists[M.lid].set == sid and not g.lists[M.lid].deleted) then
		local up = Raid.Mine() and E.UpNow(g, Raid.Mine().id)
		M.lid = (up and Raid.Mine().set == sid and M.ListFor(up)) or (lists[1] and lists[1].id)
	end
	-- the List names as pills, and the Filter at the right end (decision 58)
	b:Row(30)
	for _, l in ipairs(lists) do
		b:Button(l.name, function() M.lid = l.id; M.Dirty() end, { style = "pill", h = 30, selected = l.id == M.lid, minW = 60 })
	end
	-- decision 139: help that's always the same goes in an (i), so the page keeps its room for the List
	if hint and officer() then b:InfoTip(L["Lists"], hint, { gap = 8 }); hint = nil end
	-- chips
	local chips = {}
	if team then
		if M.filter.everyone[sid] then chips[1] = { L["Everyone shown"], function() M.filter.everyone[sid] = nil end }
		else chips[1] = { team.name, function() M.filter.everyone[sid] = true end } end
	end
	if ns.you.ourRaid and Raid.Current() then chips[#chips + 1] = { L["Our raid"], function() ns.you.ourRaid = false end } end
	if M.filter.can and filterItem() then chips[#chips + 1] = { L["Can use it"], function() M.filter.can = false end } end
	if M.filter.guests then chips[#chips + 1] = { L["Guests shown"], function() M.filter.guests = false end } end
	local on = #chips
	b:Button(on > 0 and string.format(L["Filter (%d)"], on) or L["Filter"], function(self) M.FilterMenu(self) end,
		{ h = 30, right = true, icon = UI.ICON.filter, iconSize = 13, style = "ghost" })
	b:EndRow()
	if hint then b:Dim(hint) end
	local hidden, nHidden = M.Hidden(g, sid)
	if #chips > 0 or nHidden > 0 then
		b:Row()
		for _, c in ipairs(chips) do b:Button(c[1] .. "  " .. UI.Color("x", T.dim), function() c[2](); M.Dirty() end, { h = 24, style = "chip" }) end
		if nHidden > 0 then
			b:Text(string.format(L["%d hidden"], nHidden), { color = T.dim, font = "small" })
			b:InfoTip(L["Hidden"], L["The numbers stay real Positions, so gaps show where hidden Players sit."])
		end
		b:EndRow()
	end
	local l = g.lists[M.lid]
	if not l then return end
	local r = Raid.Current()
	local onSet = r and r.set == sid
	local me = E.PlayerOfChar(g, ns.Me())
	local cur = ns.CurWeek()
	-- the other group on this set tonight
	local other = {}
	if onSet then
		for _, o in ipairs(E.Running(g, ns.Now())) do
			if o.id ~= r.id and o.set == sid then for pid, st in pairs(o.status) do if st ~= "A" then other[pid] = true end end end
		end
	end
	-- tonight's bidders on the item up now, when this is its List (decision 73)
	local bidders, top = {}, nil
	local mine = Raid.Mine()
	local up = mine and mine.set == sid and E.UpNow(g, mine.id)
	local call = Sync.call
	if up and call and call.e and call.key == up.key and M.ListFor(up) == l.id then
		for _, pid in ipairs(E.Bidders(g, call.e)) do bidders[pid] = true end
		top = E.TopBidder(g, call.e)
	end
	local item = filterItem()
	local alts = Raid.Alts(g, sid)
	local missOn = g.settings.missedOn
	-- Players an officer has asked to take off this List Set (decision 118)
	local offAsked = {}
	for _, a in ipairs(E.OpenAsks(g, ns.Now())) do
		if a.what == "remove-player" and a.set == sid then offAsked[a.pid] = a end
	end
	b:BoxStart("card", { padX = 1, padY = 1, gap = 8, fill = T.row })
	local cols = { { "#", 6, 26, "RIGHT" }, { L["Player"], 42 }, { L["Status"], -STATUS_X, 90 } }
	if missOn then cols[#cols + 1] = { L["Missed"], -(MISSED_W + 10), MISSED_W, "RIGHT" } end
	b:Header(cols, { h = 28 })
	-- decision 191 (Shweep, 9 Dec, with a screenshot of the Lists during a Raid: "Waitlist needs to be swimlaned or
	-- something so that they are kept outside of the present list but still visible - also would be under the present
	-- list"): during a Raid on this List Set, the Waitlist goes in a section of its own under everyone else. Display only:
	-- each row keeps its real Position.
	local main, waiting = {}, {}
	for pos, pid in ipairs(l.order) do
		if not hidden[pid] then
			local st = onSet and not other[pid] and r.status[pid]
			if st == "W" then waiting[#waiting + 1] = pos else main[#main + 1] = pos end
		end
	end
	local rows = main
	if #waiting > 0 then
		rows = {}
		for _, pos in ipairs(main) do rows[#rows + 1] = pos end
		rows[#rows + 1] = "waitlist"
		for _, pos in ipairs(waiting) do rows[#rows + 1] = pos end
	end
	local first = true
	for _, pos in ipairs(rows) do
		local pid = pos ~= "waitlist" and l.order[pos]
		if pos == "waitlist" then
			b:Custom("wlhead", function(p)
				local h = CreateFrame("Frame", nil, p)
				h.bg = h:CreateTexture(nil, "BACKGROUND")
				h.bg:SetAllPoints()
				h.bg:SetColorTexture(T.W[1], T.W[2], T.W[3], 0.10)
				h.text = UI.Text(h, "tinyBold")
				h.text:SetPoint("LEFT", 12, 0)
				return h
			end, 22).text:SetText(UI.Color(L["Waitlist"], T.W) .. "  " .. UI.Color(#waiting == 1 and L["1 Player"] or string.format(L["%d Players"], #waiting), T.dim))
			first = true
		elseif pid then
			local row = b:Custom("prow", makeRow, ROW_H)
			local pl = g.players[pid]
			local tags = {}
			if pid == top then tags[#tags + 1] = { L["Wins"], "wins" } elseif bidders[pid] then tags[#tags + 1] = { L["Bid"], "tag" } end
			if pid == me and not Raid.Mine() then tags[#tags + 1] = { L["You"], "you" } end
			-- who they are when it's not their main on the row, and who's here without being on its raid team (decisions 220, 222)
			if alts[pid] then tags[#tags + 1] = { string.format(L["%s's alt"], E.First(E.PlayerName(g, pid)) or "?"), "tag" } end
			local off = team and E.OffTeam(g, sid, pid)
			if pl and pl.guest then tags[#tags + 1] = { L["Guest"], "guest" }
			elseif off then tags[#tags + 1] = { L["Not on team"], "guest" } end
			if offAsked[pid] then tags[#tags + 1] = { L["Removing?"], "amber" } end
			local cant = item and E.CanUse(pclass(g, pid, alts), item) == "cant"
			if cant then tags[#tags + 1] = { L["Can't use"], "no" } end
			local st = onSet and (other[pid] and "O" or r.status[pid] or "A") or nil
			local missed, flagged = E.Missed(g, sid, pid, cur)
			local faded = cant and 0.42 or ((st == "A" or st == "O") and 0.5) or 1
			local look = pid == top and "win" or bidders[pid] and "bid" or (pid == me and "me") or nil
			row:Fill(pos, cname(g, pid, alts), tags, st, missOn and not (pl and pl.guest) and not off and missed or nil, flagged, look, faded)
			row.sep:SetShown(not first)
			first = false
			row.tip = playerTip(g, sid, pid, offAsked[pid], alts)
			row:SetScript("OnClick", function(self) if canList(sid) then M.PlayerMenu(self, g, sid, l.id, pid) end end)
		end
	end
	b:BoxEnd()
	-- Copy for Discord, Shuffle and + New List stay put under the page while the List scrolls (decision 176)
	local foot = win.pinBottom
	foot:Begin()
	foot:Row()
	foot:Button(L["Copy for Discord"], function() D.ShowText(L["Copy for Discord"], C.ListText(g, l.id, M.LeftOut(g, sid), function(pid) return pname(g, pid, alts) end)) end,
		{ icon = UI.ICON.copy, iconSize = 13, tip = L["The List as numbered lines, ready to paste into Discord. Guests who aren't here are left out."]
			.. (team and not M.filter.everyone[sid] and " " .. string.format(L["So is anyone not on %s."], team.name) or "") })
	if canList(sid) then
		-- decision 107: Lists shuffle only until the List Set's first Raid, with a reason
		local canShuffle = E.CanShuffle(g, l.id)
		foot:Button(L["Shuffle"], function() M.ShuffleList(g, l.id) end, { disabled = fight() or not canShuffle,
			why = fight() and WHY.combat or not canShuffle and WHY["after-raid"] or nil })
		foot:Button(L["New List"], function() M.NewList(g, sid) end, { disabled = fight(), icon = UI.ICON.plus, iconSize = 12 })
		-- decision 217: rename, delete and restore, in one menu, so Delete isn't a click away (Shweep okayed the mockup)
		local busy = false
		for _, o in ipairs(E.Running(g, ns.Now())) do if o.set == sid then busy = true end end
		foot:Button(L["Edit List"], function(self) M.ListMenu(self, g, sid, l.id) end, { disabled = fight() or busy, icon = UI.ICON.down, iconSize = 10,
			tip = L["Rename or delete this List, or restore one that was deleted."],
			why = fight() and WHY.combat or L["Not while a Raid is running on this List Set."] })
	end
	foot:EndRow()
	foot:End()
	M.pinBotH = math.floor(foot.content:GetHeight() + 0.5)
end

-- Shuffle with a reason for the Log; Weapon or Armor takes the other along as its reverse (decision 107)
function M.ShuffleList(g, lid)
	local l = g.lists[lid]
	if not l then return end
	local pair = E.ShufflePartner(g, lid)
	local text = pair and string.format(L["Shuffle the %s List? Everyone on it gets a new random Position, and %s becomes %s reversed, as the two Lists started. Undo can't reverse a Shuffle. Add a reason for the Log."], l.name, g.lists[pair].name, l.name)
		or string.format(L["Shuffle the %s List? Everyone on it gets a new random Position. The other Lists stay as they are. Undo can't reverse a Shuffle. Add a reason for the Log."], l.name)
	D.Show({ title = L["Shuffle"], text = text, fields = { { L["Reason"], "" } }, buttons = {
		{ L["Shuffle"], function(t) local e = act("Shuffle", lid, t); return not e end },
		{ L["Keep it"], nil, focus = true },
	} })
end

-- Rename or delete the List on screen, or bring back a deleted one (decision 217; asked for on CurseForge)
function M.ListMenu(anchor, g, sid, lid)
	local l = g.lists[lid]
	if not l then return end
	local items = { { title = true, text = string.format(L["%s List"], l.name) } }
	items[#items + 1] = { text = L["Rename..."], fn = function()
		D.Ask(L["Rename"], string.format(L["A new name for the %s List. Everyone keeps their Position, and items that start on it still will."], l.name),
			l.name, L["Rename"], function(t) return not act("RenameList", lid, t) end)
	end }
	items[#items + 1] = { text = L["Delete..."], disabled = #E.SetLists(g, sid) <= 1, why = WHY["last-list"], fn = function()
		D.Confirm(L["Delete"], string.format(L["Delete the %s List? Items set to start on it go back to their usual List. Everyone's Positions on it are kept, and an officer can restore it from Edit List."], l.name),
			L["Delete"], function() act("DeleteList", lid) end, L["Keep it"])
	end }
	local deleted = E.DeletedLists(g, sid)
	if #deleted > 0 then
		items[#items + 1] = { rule = true }
		items[#items + 1] = { title = true, text = L["Deleted Lists"] }
		for _, x in ipairs(deleted) do
			items[#items + 1] = { text = string.format(L["Restore %s"], x.name), tip = string.format(L["Deleted by %s, %s."], x.deleted.rec or "?", ns.Day(x.deleted.t)),
				fn = function() if act("RestoreList", x.id) then M.lid = x.id; M.Dirty() end end }
		end
	end
	UI.Menu(anchor, items, 220, nil, { maxH = 320 })
end

-- The List each kind of item goes to in a List Set now, by name (decision 108)
function M.KindNow(g, sid, kind)
	local lid = E.KindList(g, sid, kind)
	return lid and g.lists[lid] and g.lists[lid].name or nil
end

-- What the kinds checked for a new List leave behind, in one line under the boxes (decision 139): "Rings and Trinkets
-- move here from Armor." Before any is checked, how the boxes work.
function M.KindsMoving(g, sid, from, picked)
	local byFrom, order = {}, {}
	for _, k in ipairs(E.ITEM_KINDS) do
		local was = picked[k[1]] and from[k[1]]
		if was then
			if not byFrom[was] then byFrom[was] = {}; order[#order + 1] = was end
			byFrom[was][#byFrom[was] + 1] = C.ItemKindName(k[1])
		end
	end
	if #order == 0 then return UI.Color(L["Leave these unchecked for a List like Off-spec. You can still call any item on it."], T.dim) end
	local parts = {}
	for _, was in ipairs(order) do
		local n = byFrom[was]
		if #n == 1 then
			parts[#parts + 1] = string.format(L["%s moves here from %s."], n[1], was)
		else
			parts[#parts + 1] = string.format(L["%s and %s move here from %s."], table.concat(n, ", ", 1, #n - 1), n[#n], was)
		end
	end
	return table.concat(parts, " ")
end

-- A new List: its name, how it starts, and the kinds of items that go to it (decisions 34, 108 and 139)
function M.NewList(g, sid)
	local choices = { { L["Shuffled"], false, on = true } }
	for _, l in ipairs(E.SetLists(g, sid)) do choices[#choices + 1] = { string.format(L["%s reversed"], l.name), l.id } end
	local checks, from = {}, {}
	for _, k in ipairs(E.ITEM_KINDS) do
		local now = M.KindNow(g, sid, k[1])
		from[k[1]] = now
		checks[#checks + 1] = { C.ItemKindName(k[1]), k[1] }
	end
	D.Show({ title = L["New List"], text = string.format(L["Every Player in %s goes on it. For a second raid team, make a new List Set instead."], g.listSets[sid].name),
		fields = { { L["Name"], "" } }, fieldsFirst = true, choices = choices, choicesLabel = L["How it starts:"], width = 560,
		checksLabel = L["Kinds of items that start on this List:"], checks = checks, checkCols = 3, checksSummary = function(picked) return M.KindsMoving(g, sid, from, picked) end, buttons = {
			{ L["Make the List"], function(name, choice, _, picked)
				name = name and name:match("^%s*(.-)%s*$")
				local e = act("CreateList", sid, name, choice or nil)
				if not e then return true end
				local kinds = {}
				for _, k in ipairs(E.ITEM_KINDS) do if picked and picked[k[1]] then kinds[#kinds + 1] = k[1] end end
				if #kinds > 0 then
					local ke, why = ns.Record("SetKinds", e.list.name, kinds, from)
					if ke then ns.Print(C.KindLine(ke.val)) elseif why ~= "no-change" then ns.Print(M.Why(why)) end
					M.Dirty()
				end
				return false
			end },
			{ L["Cancel"], nil, focus = true },
		} })
end

-- An officer's menu for a Player on a List
function M.PlayerMenu(anchor, g, sid, lid, pid)
	local name = pname(g, pid, Raid.Alts(g, sid))
	local items = { { title = true, text = name } }
	-- n places past the Players on screen: those a filter hides don't count, or "up 1" could look like nothing happened
	-- (decision 222). As far as the last one on screen when there are fewer.
	local function places(n, dir)
		local hidden, order = M.Hidden(g, sid), g.lists[lid].order
		local from = E.IndexOf(order, pid)
		local at, i = from, from and from + dir
		while i and order[i] and n > 0 do
			if not hidden[order[i]] then at = i; n = n - 1 end
			i = i + dir
		end
		return at and at - from or 0
	end
	local function move(dir)
		D.Show({ title = dir < 0 and L["Move up"] or L["Move down"], text = string.format(L["Move %s on the %s List. Add a reason for the Log."], name, g.lists[lid].name)
				.. (select(2, M.Hidden(g, sid)) > 0 and " " .. L["Only the Players on screen count as places."] or ""),
			fields = { { L["How many places"], "1" }, { L["Reason"], "" } }, buttons = {
				{ dir < 0 and L["Move up"] or L["Move down"], function(_, _, v)
					local n = tonumber(v[1])
					if not n or n < 1 then ns.Print(L["Type how many places, as a number."]); return true end
					local e = act("Move", lid, pid, places(math.floor(n), dir), v[2])
					return not e
				end },
				{ L["Cancel"], nil, focus = true },
			} })
	end
	items[#items + 1] = { text = L["Move up..."], fn = function() move(-1) end, disabled = fight() }
	items[#items + 1] = { text = L["Move down..."], fn = function() move(1) end, disabled = fight() }
	items[#items + 1] = { text = L["Note..."], fn = function()
		D.Ask(L["Note"], string.format(L["A note on %s. Raiders can read this."], name), g.players[pid].note or "", L["Save"], function(t)
			local e, why = ns.Record("SetNote", pid, t or "")
			if not e and why ~= "no-change" then ns.Print(M.Why(why)) end
			M.Dirty()
		end)
	end }
	items[#items + 1] = { text = L["Characters..."], fn = function() M.Characters(g, pid) end }
	local pl = g.players[pid]
	-- on or off the raid team these Lists show (decision 220)
	local team = E.TeamOf(g, sid)
	if team then
		local on = E.TeamPlayers(g, team.id)[pid]
		items[#items + 1] = { text = string.format(on and L["Take off %s"] or L["Add to %s"], team.name), disabled = fight(), fn = function()
			local add, del
			if on then
				del = {}
				for key in pairs(team.who) do if g.charIndex[key] == pid then del[#del + 1] = key end end
			else
				local c = Raid.Alts(g, sid)[pid] or pl.chars[pl.main]
				add = { { name = c.name, class = c.class } }
			end
			local e = act("SaveTeam", team.id, team.name, add, del)
			if e then ns.Print(C.Describe(G(), e)) end
		end }
	end
	if pl and pl.guest and ns.roster[pl.main] then
		items[#items + 1] = { text = L["Mark as a guild member"], fn = function() act("GuestJoined", pid) end }
	end
	-- decision 118: it takes the guild's Sign-offs needed, the one who asks included (decision 119)
	local a = E.OpenAsk(g, "remove-player", sid .. "|" .. pid, ns.Now())
	if not a then
		items[#items + 1] = { text = L["Remove from this List Set..."], fn = function() M.RemoveAsk(g, sid, pid) end, disabled = fight() }
	elseif not E.HasSigned(g, a, ns.Me()) then
		items[#items + 1] = { text = string.format(L["Sign off on removing them (%d of %d)..."], #a.signs, E.AskNeed(a)), fn = function() M.RemoveSign(a) end, disabled = fight() }
	elseif E.SamePerson(g, a.rec, ns.Me()) then
		items[#items + 1] = { text = L["Cancel the request to remove them"], fn = function() act("WithdrawAsk", a.id) end, disabled = fight() }
	else
		items[#items + 1] = { text = string.format(L["Waiting for sign-offs (%d of %d)"], #a.signs, E.AskNeed(a)), fn = function() end, disabled = true }
	end
	UI.Menu(anchor, items, 220)
end

-- Taking a Player off a List Set: one officer asks, with a reason, and Sign-offs needed in all sign off (decision 118)
function M.RemoveAsk(g, sid, pid)
	local name, set, n = E.PlayerName(g, pid), g.listSets[sid], E.Need(g)
	local q = n <= 1 and string.format(L["Remove %s from every List in %s?"], name, set.name) or string.format(L["Ask to remove %s from every List in %s?"], name, set.name)
	-- which ones, by name: someone on CurseForge took it for one List's Remove
	local names = {}
	for _, l in ipairs(E.SetLists(g, sid)) do names[#names + 1] = l.name end
	if #names > 0 then q = q .. " " .. string.format(L["That's %s."], C.AndList(names)) end
	D.Show({ title = L["Remove"], width = 460,
		text = q .. " " .. needWords(n, L["Sign-offs needed is 1, so they're removed as soon as you confirm."]) .. " " .. L["The Player then loses their Positions. Any reason you add goes in the Log."],
		fields = { { L["Reason"], "" } }, buttons = {
			{ n <= 1 and L["Remove"] or L["Ask"], function(t) local e = act("AskRemove", sid, pid, t); return not e end },
			{ L["Keep them"], nil, focus = true },
		} })
end
function M.RemoveSign(a)
	local text = string.format(L["%s asked to remove %s from every List in %s. Once %d officers have signed off, the Player loses their Positions for everyone."], a.rec, tostring(a.name), tostring(a.sname), E.AskNeed(a))
	if a.note then text = text .. "\n\n" .. string.format(L["Reason: %s"], a.note) end
	D.Confirm(L["Sign off"], text, L["Sign off"], function() act("SignAsk", a.id) end, L["Not now"])
end

-- Characters: a Player's main and alts (decision 87: alts bold in their class colour)
local function callOpen() return Sync.call and Sync.call.e and Sync.call.open end

-- Decision 219 (Shweep, 30 Dec: "one officer able to link them and make it very obvious in the log"): linking an alt who's
-- on the Lists as their own Player takes their own spots off, so it says which ones first
M.LINK_SETS = 5
function M.LinkText(g, pid, plan)
	local main = E.PlayerName(g, pid)
	local off, takes, keeps = {}, {}, false
	for _, s in ipairs(plan.sets) do
		local name = s.archived and string.format(L["%s (archived)"], s.name) or s.name
		local t = s.takes and takes or off
		t[#t + 1] = #s.spots > 0 and string.format("%s: %s", UI.Color(name, T.white), C.SpotWords(s.spots)) or UI.Color(name, T.white)
		if not s.takes then keeps = true end
	end
	local function some(t)
		if #t <= M.LINK_SETS then return table.concat(t, "\n") end
		return table.concat(t, "\n", 1, M.LINK_SETS) .. "\n" .. string.format(L["and %d more List Sets"], #t - M.LINK_SETS)
	end
	local out = { string.format(L["%s is on your Lists as their own Player. Link them to %s?"], plan.name, main) }
	if #off > 0 then
		out[#out + 1] = UI.Color(string.format(L["This removes %s's own spots:"], plan.name), T.amber) .. "\n" .. some(off)
	end
	if #takes > 0 then
		out[#out + 1] = string.format(L["%s isn't on these Lists, so they take %s's spots:"], main, plan.name) .. "\n" .. some(takes)
	end
	if keeps then out[#out + 1] = string.format(L["%s keeps their own spots."], main) end
	if #plan.alts > 0 then out[#out + 1] = string.format(L["%s's alts are linked too: %s."], plan.name, C.AndList(plan.alts)) end
	out[#out + 1] = L["Everyone can see this in the Log, and an officer can undo it there."]
	return table.concat(out, "\n\n"), #off > 0
end

-- Link a character to a Player; done runs once it happened. Returns true when it did, or when it asks first.
local function linkChar(g, pid, name, class, done)
	local e, why, plan = ns.Record("Link", pid, name, class)
	M.Dirty()
	if e then
		if done then done() end
		return true
	end
	if why == "own-spots" then
		-- after this click, so the form it came from has closed
		ns.After(0, function()
			local text, removes = M.LinkText(g, pid, plan)
			D.Confirm(L["Link as an alt"], text, removes and L["Link and remove spots"] or L["Link"], function()
				if act("Link", pid, name, class, true) and done then done() end
			end, L["Cancel"])
		end)
		return true
	end
	local other = why == "linked-elsewhere" and E.PlayerOfChar(g, name)
	local c = other and g.players[other].chars[E.Key(name)]
	ns.Print(other and string.format(L["%s is linked to %s. Unlink them there first."], c and c.name or E.Display(name), E.PlayerName(g, other)) or M.Why(why))
	return false
end
M.LinkChar = linkChar

-- The link that took an alt's own spots, while it can still be undone: Unlink doesn't bring them back
local function spotsLink(g, name)
	local key = E.Key(name)
	for i = #g.log, 1, -1 do
		local e = g.log[i]
		if E.TookSpots(e) and E.Key(type(e.char) == "table" and e.char.name) == key and not g.undone[e.id] then
			return E.CanUndo(g, e.id, ns.Ctx()) and e or nil
		end
	end
	return nil
end

function M.Characters(g, pid)
	local pl = g.players[pid]
	if not pl then return end
	local lines = {}
	for key, c in pairs(pl.chars) do
		lines[#lines + 1] = (key == pl.main and (c.name .. " (" .. L["main"] .. ")") or UI.ClassName(c.name, c.class))
	end
	table.sort(lines)
	local choices = {}
	for key, c in pairs(pl.chars) do if key ~= pl.main then choices[#choices + 1] = { c.name, c.name } end end
	table.sort(choices, function(a, b) return a[1] < b[1] end)
	D.Show({ title = string.format(L["%s's characters"], E.PlayerName(g, pid)), text = table.concat(lines, "\n") .. "\n\n" .. L["Link an alt by its full name, or pick an alt below to make it the main or unlink it."],
		fields = { { L["Alt's full name"], "" } }, choices = #choices > 0 and choices or nil, buttons = {
			{ L["Link"], function(t)
				if not t or t:match("^%s*$") then ns.Print(M.Why("no-name")); return true end
				local m = ns.roster[E.Key(t) or ""]
				if not linkChar(g, pid, m and m.name or t, m and m.class) then return true end
			end },
			{ L["Make main"], function(_, choice)
				if not choice then ns.Print(L["Pick an alt first."]); return true end
				if callOpen() then ns.Print(L["Close the call for bids first, then change characters."]); return true end
				act("MakeMain", pid, choice)
			end, disabled = #choices == 0 },
			{ L["Unlink"], function(_, choice)
				if not choice then ns.Print(L["Pick an alt first."]); return true end
				if callOpen() then ns.Print(L["Close the call for bids first, then change characters."]); return true end
				local mainName = E.PlayerName(g, pid)
				ns.After(0, function()
					D.Confirm(L["Unlink"], string.format(L["Unlink %s from %s? %s's Need won't count for %s anymore."], choice, mainName, choice, mainName)
						.. (spotsLink(g, choice) and "\n\n" .. string.format(L["This doesn't bring back %s's own spots. To do that, undo the link in the Log instead."], choice) or ""),
						L["Unlink"], function() act("Unlink", pid, choice) end, L["Keep it"])
				end)
			end, disabled = #choices == 0 },
		} })
end

-- ---------------------------------------------------------------- the winner line (decisions 36 and 89)

local function itemText(it)
	if type(it) ~= "table" then return "?" end
	return it.link or ("[" .. (C.ItemName(it) or "?") .. "]")
end

local function nextUp(g, r, lid)
	local l = g.lists[lid]
	if not (l and r) then return nil end
	for _, pid in ipairs(l.order) do if r.status[pid] == "P" then return pid end end
	return nil
end

-- noNext: leave out who's next up (an older Award's, where that has moved on since)
function M.WinnerLine(g, e, noNext)
	local r = g.raids[e.raid]
	if e.k == "award" then
		local nx = not noNext and nextUp(g, r, e.list)
		local alts = r and Raid.Alts(g, r.set)
		local line = string.format(L["%s wins %s on the %s List."], pname(g, e.to, alts), itemText(e.item), g.lists[e.list] and g.lists[e.list].name or "?")
		if nx then line = line .. " " .. string.format(L["Next up: %s."], pname(g, nx, alts)) end
		return line
	end
	local to = e.to and e.to ~= "" and string.format(L[" Given to %s."], e.to) or ""
	return string.format(L["%s: %s."], itemText(e.item), e.note or "") .. to
end

function M.PostWinner(g, e)
	local line = M.WinnerLine(g, e)
	local ch = Raid.ChatChannel()
	local w = { text = line, id = e.id, channel = ch }
	if not ns.you.post then
		w.tag, w.why = "off", L["Post the winner in raid chat for me is turned off in Settings. You can copy the line and post it yourself."]
	elseif not ch then
		w.tag, w.why = "off", L["You're not in a group, so there's no chat to post in. You can still copy the line."]
	elseif not ns.CanSend() then
		w.tag, w.why = "held", L["The game is holding group chat back right now. Copy the line into chat yourself."]
		ns.Check("winner line posted", false, "held")
	else
		local send = (C_ChatInfo and C_ChatInfo.SendChatMessage) or SendChatMessage
		local ok, err = pcall(send, line, ch)
		if ok then w.tag = "posted"; ns.Check("winner line posted", true, ch)
		else w.tag, w.why = "held", L["The game didn't let CrownFall post it. Copy the line into chat yourself."]; ns.Check("winner line posted", false, tostring(err)) end
	end
	M.winner = w
	M.Dirty()
end

-- ---------------------------------------------------------------- the loot line (decision 218)

-- What dropped, for raid chat (asked for on CurseForge: "Announce the loot in raid chat when the boss dies"), from
-- groups = { { boss = name, trash = true, items = { ... } } } in drop order: "CrownFall: Barrow Warden dropped [..] [..]",
-- on as many lines as it takes, each short enough for the game
M.CHAT_MAX = 255
function M.LootLines(groups)
	local out = {}
	for _, gr in ipairs(groups) do
		local words, n, order = {}, {}, {}
		for _, it in ipairs(gr.items) do
			local t = itemText(it)
			if not n[t] then n[t] = 0; order[#order + 1] = t end
			n[t] = n[t] + 1
		end
		for _, t in ipairs(order) do words[#words + 1] = n[t] > 1 and (t .. " x" .. n[t]) or t end
		local line = gr.boss and string.format(L["CrownFall: %s dropped"], gr.boss) or gr.trash and L["CrownFall: trash dropped"] or L["CrownFall: also up for bids"]
		local first = true
		for _, w in ipairs(words) do
			if not first and #line + 1 + #w > M.CHAT_MAX then
				out[#out + 1] = line
				line = L["CrownFall: and"]
			end
			line = line .. " " .. w
			first = false
		end
		if not first then out[#out + 1] = line end
	end
	return out
end

-- Everything still waiting in the loot queue, by what dropped it
function M.LootWaiting(g, rid)
	local out = {}
	for _, q in ipairs(E.Queue(g, rid)) do
		if not q.settled then
			local boss = type(q.boss) == "table" and q.boss or q.boss and { name = q.boss } or {}
			local last = out[#out]
			if not last or last.boss ~= boss.name or (last.trash or false) ~= (boss.trash or false) then
				last = { boss = not boss.trash and boss.name or nil, trash = boss.trash or nil, items = {} }
				out[#out + 1] = last
			end
			last.items[#last.items + 1] = q.item
		end
	end
	return out
end

-- Posts it, or keeps the line to copy and says why, as with the winner line
function M.PostLoot(groups)
	local lines = M.LootLines(groups)
	if #lines == 0 then return nil end
	local r, ch = Raid.Mine(), Raid.ChatChannel()
	local w = { lines = lines, raid = r and r.id }
	if not ch then w.why = L["You're not in a group, so there's no chat to post in. You can still copy the line."]
	elseif not ns.CanSend() then w.why = L["The game is holding group chat back right now. Copy the line into chat yourself."]
	else
		local send = (C_ChatInfo and C_ChatInfo.SendChatMessage) or SendChatMessage
		for i, line in ipairs(lines) do
			local ok, err = pcall(send, line, ch)
			if not ok then
				w.why = L["The game didn't let CrownFall post it. Copy the line into chat yourself."]
				w.err = tostring(err)
				-- what did go out isn't kept to copy again
				w.lines = {}
				for j = i, #lines do w.lines[#w.lines + 1] = lines[j] end
				break
			end
		end
		w.posted = not w.why
	end
	ns.Check("loot line posted", w.posted or false, w.posted and ch or w.err or "held")
	M.lootPost = w
	M.Dirty()
	return w
end

-- ---------------------------------------------------------------- Undo asks first (decision 78)

function M.UndoText(g, e)
	local l = e.list and g.lists[e.list]
	if e.k == "award" then
		local now = l and E.IndexOf(l.order, e.to)
		return string.format(L["Please confirm you want to undo %s. This will move %s from %s back to %s on the %s List, and everyone else it moved goes back too."],
			itemText(e.item), E.PlayerName(g, e.to), C.Ordinal(now or 0), C.Ordinal(e.from or 0), l and l.name or "?")
	elseif e.k == "award-no-suicide" then
		return string.format(L["Please confirm you want to undo %s. Nobody moved, and the item goes back up for bids."], itemText(e.item))
	elseif e.k == "roll-in" then
		return string.format(L["Please confirm you want to undo #%d. This will take %s off the Lists again, and nobody else moves."], g.index[e.id] or 0, e.p and e.p.name or "?")
	elseif e.k == "move" then
		return string.format(L["Please confirm you want to undo this move. This will put %s back at %s on the %s List."], E.PlayerName(g, e.pid), C.Ordinal(e.from or 0), l and l.name or "?")
	end
	if E.TookSpots(e) then
		local own = e.own.name or "?"
		return string.format(L["Please confirm you want to undo this link. This will unlink %s from %s and give %s their own spots on the Lists back."],
			own, E.PlayerName(g, e.pid), own)
	end
	return L["Please confirm you want to undo this."]
end

function M.Undo(id)
	local g = G()
	if not g then return end
	if fight() then ns.Print(M.Why("combat")); return end
	if Sync.call and Sync.call.open and Sync.call.e then ns.Print(L["Not while a call for bids is open. Award or reset bids first."]); return end
	local ok, why, blocker = E.CanUndo(g, id, ns.Ctx())
	if not ok then
		ns.Print(M.Why(why))
		if blocker then M.ShowEntry(blocker) end
		return
	end
	local e = g.byId[id]
	D.Confirm(L["Undo"], M.UndoText(g, e), L["Undo"], function()
		local u = act("Undo", id)
		if u and M.winner and M.winner.id == id then M.winner = nil end
	end, L["Keep it"])
end

-- Bids reset on an item, and no Award or Award Without Suicide of it since: its LC stays as it is (decision 77). An
-- Award that was then undone ends it too: the item is back up as if never called.
function M.ResetPending(g, rid, key) return E.ResetHeld(g, rid, key) end

-- Items whose LC can't change now, by item ID: "call" while a call for bids on one is in view, "reset" when the bids
-- of one not settled yet were reset (the one up now, or one an undone Award put behind another); either until its
-- Award. The Engine holds them the same way (E.MarkLC).
function M.FixedLC(g)
	local out = {}
	for _, r in ipairs(E.Running(g, ns.Now())) do
		for _, q in ipairs(E.Queue(g, r.id)) do
			if not g.settled[q.key] and type(q.item) == "table" and q.item.id and E.ResetHeld(g, r.id, q.key) then out[tostring(q.item.id)] = "reset" end
		end
	end
	local call = Sync.call
	if call and call.item then out[tostring(call.item)] = "call" end
	return out
end
local RESET_LC = L["This item's bids were reset, so you can't change it until it's awarded."]

-- A Raid's n newest Awards and Awards Without Suicide, not undone, newest first
function M.LastAwards(g, rid, n)
	local out = {}
	for i = #g.log, 1, -1 do
		local e = g.log[i]
		if e.raid == rid and (e.k == "award" or e.k == "award-no-suicide") and not g.undone[e.id] then
			out[#out + 1] = e
			if #out >= n then break end
		end
	end
	return out
end

-- The line under an Award in the Last 3 Suicides box: who got it on which List (and, for the newest, who's next up),
-- or an Award Without Suicide's note and who it was given to
function M.SuicideLine(g, e, newest)
	if e.k == "award" then
		local l, r = g.lists[e.list], g.raids[e.raid]
		local alts = r and Raid.Alts(g, r.set)
		local line = string.format(L["%s on the %s List."], pname(g, e.to, alts), l and l.name or "?")
		local nx = newest and nextUp(g, r, e.list)
		if nx then line = line .. " " .. string.format(L["Next up: %s."], pname(g, nx, alts)) end
		return line
	end
	local note = e.note or ""
	if not note:match("[%.!?]$") then note = note .. "." end
	if e.to and e.to ~= "" then note = note .. string.format(L[" Given to %s."], e.to) end
	return note
end

-- The newest Award or Award Without Suicide of a Raid, not undone
function M.LastAward(g, rid)
	for i = #g.log, 1, -1 do
		local e = g.log[i]
		if e.raid == rid and (e.k == "award" or e.k == "award-no-suicide") and not g.undone[e.id] then return e end
	end
	return nil
end

-- ---------------------------------------------------------------- the bid panel

local REASONS = { cant = L["can't use it"], armor = L["not their armor type"] }
function M.Reason(code) return code and (REASONS[code] or code) end

local function answerLists(g, r, call, alts)
	local out = { waiting = {}, passed = {}, auto = {}, none = {}, nocf = {}, unknown = {}, cant = {} }
	-- for the first few seconds of a call, nobody counts as without CrownFall yet (decision 189)
	local nocf = Sync.AckWaiting(call) and {} or Sync.NoCF(g, call)
	local me = E.PlayerOfChar(g, ns.Me())
	for _, pid in ipairs(call.asked or {}) do
		local a = call.e.answers[pid]
		if a then
			if a.auto then out.auto[#out.auto + 1] = { pid = pid, why = REASONS[a.auto] or a.auto }
			elseif a.a == "P" then out.passed[#out.passed + 1] = { pid = pid, changed = call.e.changed[pid] } end
		elseif nocf[pid] then out.nocf[#out.nocf + 1] = pid
		elseif call.unreachable and pid ~= me then out.cant[#out.cant + 1] = pid
		elseif call.open then out.waiting[#out.waiting + 1] = pid
		else out.none[#out.none + 1] = pid end
	end
	for key, u in pairs(call.e.unknown) do
		if not g.charIndex[key] then out.unknown[#out.unknown + 1] = u end
	end
	local function byName(a, b) return pname(g, a.pid or a, alts) < pname(g, b.pid or b, alts) end
	table.sort(out.waiting, byName); table.sort(out.none, byName); table.sort(out.nocf, byName)
	table.sort(out.passed, byName); table.sort(out.auto, byName); table.sort(out.cant, byName)
	local _ = r
	return out
end

function M.Panel(b, g)
	local r, mine = Raid.Current(), Raid.Mine()
	if not r then return end
	if mine then M.LMPanel(b, g, mine) else M.RaiderPanel(b, g, r) end
end

-- ---------------------------------------------------------------- the bid panel in a window of its own (decision 172)

-- Shweep, 9 Dec: "need a way for loot master to pop-out the bid panel as it's own window for them to use", then "LM
-- icon in mini panel to open and close it + the option from main window"; then "bid panel would just be rezsizing
-- it's height I think". The Loot Master's own: out while they choose it and their Raid runs, so it comes back out at
-- their next Start Raid. Its X puts it back in the main window, where the Lists take the whole width while it's out.
-- It keeps its own place and height, with the character's other choices, and follows Size and In combat.
M.POP_W, M.POP_H, M.POP_MIN_H = 340, 520, 240
local pop
local function popSave()
	if not pop then return end
	local l, t = pop:GetLeft(), pop:GetTop()
	local s = pop:GetScale() or 1
	ns.you.pop = ns.you.pop or {}
	if l and t then ns.you.pop.x, ns.you.pop.y = l * s, t * s end
	ns.you.pop.h = math.floor((pop:GetHeight() or M.POP_H) + 0.5)
end
local function popPlace()
	local p, s = ns.you.pop or {}, UI.Size("winScale")
	pop:SetScale(s)
	pop.scale = s
	pop:SetSize(M.POP_W, math.max(M.POP_MIN_H, p.h or M.POP_H))
	pop:ClearAllPoints()
	if p.x and p.y then pop:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", p.x / s, p.y / s)
	else pop:SetPoint("RIGHT", UIParent, "RIGHT", -60, 40) end
end
local function makePop()
	local f = CreateFrame("Frame", "CrownFallBids", UIParent)
	f:SetFrameStrata("HIGH")
	f:SetToplevel(true)
	f:SetClampedToScreen(true)
	f:EnableMouse(true)
	f:SetMovable(true)
	f.shape = UI.Shape(f, f, { r = 6, fill = T.win, edge = T.edge, sub = -8 })
	local bar = CreateFrame("Frame", nil, f)
	bar:SetPoint("TOPLEFT", 1, -1)
	bar:SetPoint("TOPRIGHT", -1, -1)
	bar:SetHeight(34)
	bar.shape = UI.Shape(bar, bar, { r = 5, top = true, fill = T.title, edge = T.title })
	line(bar, T.line, "BOTTOM")
	bar:EnableMouse(true)
	bar:RegisterForDrag("LeftButton")
	bar:SetScript("OnDragStart", function() if not fight() then f:StartMoving() end end)
	bar:SetScript("OnDragStop", function() f:StopMovingOrSizing(); popSave() end)
	UI.Tip(bar, nil, L["Drag to move the bid panel"])
	f.crown = bar:CreateTexture(nil, "ARTWORK")
	f.crown:SetSize(18, 18)
	f.crown:SetPoint("LEFT", 10, 0)
	f.crown:SetTexture(UI.ICON.crown)
	f.title = UI.Text(bar, "panelTitle")
	f.title:SetPoint("LEFT", f.crown, "RIGHT", 7, 0)
	f.title:SetText(L["Bids"])
	f.close = UI.Button(bar, "", 26, 26, function() M.PopOut(false) end, "icon")
	UI.SetIcon(f.close, UI.ICON.close, 11)
	f.close:SetPoint("RIGHT", -5, 0)
	UI.Tip(f.close, L["Put it back"], L["Puts the bid panel back in the main window."])
	f.body = UI.Body(f)
	f.body.widthFrom = function() return M.POP_W - 10 end
	f.body.scroll:SetPoint("TOPLEFT", 1, -36)
	f.body.scroll:SetPoint("BOTTOMRIGHT", -9, 20)
	-- its height, from the grip at the bottom right: the width stays
	f.grip = CreateFrame("Button", nil, f)
	f.grip:SetSize(16, 16)
	f.grip:SetPoint("BOTTOMRIGHT", -3, 3)
	f.grip:SetNormalTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up")
	f.grip:SetHighlightTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Highlight")
	f.grip:SetPushedTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Down")
	UI.Tip(f.grip, nil, L["Drag to make the bid panel taller or shorter"])
	f.grip:SetScript("OnMouseDown", function()
		if fight() then return end
		local _, y0 = GetCursorPosition()
		local h0, es = f:GetHeight(), f:GetEffectiveScale() or 1
		local most = math.max(M.POP_MIN_H, (UIParent:GetHeight() or 800) / (f:GetScale() or 1) - 20)
		f.grip:SetScript("OnUpdate", function()
			local _, y = GetCursorPosition()
			f:SetHeight(math.floor(math.max(M.POP_MIN_H, math.min(most, h0 + (y0 - y) / es)) + 0.5))
		end)
	end)
	f.grip:SetScript("OnMouseUp", function()
		f.grip:SetScript("OnUpdate", nil)
		popSave()
		UI.ScrollUpdate(f.body.scroll)
	end)
	f:SetScript("OnHide", function() f.grip:SetScript("OnUpdate", nil) end)
	f:Hide()
	return f
end

-- Is the bid panel out in its own window? The Loot Master's choice, while their Raid runs
function M.PoppedOut() return ns.you ~= nil and ns.you.popOut == true and Raid.Mine() ~= nil end
function M.PopShown() return pop ~= nil and pop:IsShown() end
function M.PopOut(on)
	ns.you.popOut = on and true or nil
	if fight() then M.byHand = true end
	M.RenderPop()
	M.Dirty()
	if ns.Minimap then ns.Minimap.Render() end
end
function M.RenderPop()
	local g = G()
	if not (g and M.PoppedOut()) or (fight() and ns.you.combat == "fade" and not M.byHand) then
		if pop then pop:Hide() end
		return
	end
	pop = pop or makePop()
	local opening = not pop:IsShown()
	if opening or pop.scale ~= UI.Size("winScale") then popPlace() end
	pop:Show()
	local b = pop.body
	b:Begin()
	local ok, err = pcall(M.LMPanel, b, g, Raid.Mine())
	b:End()
	if not ok then ns.Error(err) end
	-- decision 183: once more after the game has laid the window out, so its height is the one it opened at
	if opening then ns.After(0, function() if pop:IsShown() then UI.ScrollUpdate(pop.body.scroll) end end) end
end
-- the main window's way in and out of it: a button in the Raid bar, for the Loot Master
function M.PopButtonWords()
	if ns.you.popOut then return L["Put bids back"], L["Puts the bid panel back in the main window."] end
	return L["Pop out bids"], L["Opens the bid panel in its own window that you can move anywhere. The Lists then fill the main window."]
end

local function namesOf(g, list, alts)
	local n = {}
	for _, x in ipairs(list) do n[#n + 1] = cname(g, x.pid or x, alts) end
	return n
end

-- A loot card: the icon with its quality edge, the name in its quality colour, the kind, and Up now or Waits
function M.MakeCard(parent)
	local c = CreateFrame("Button", nil, parent)
	c:SetHeight(48)
	c.shape = UI.Shape(c, c, { r = 5, fill = T.row, edge = T.line, sub = -4 })
	c.icon = UI.ItemIcon(c, 32)
	c.icon:SetPoint("LEFT", 8, 0)
	c.name = UI.Text(c, "bold")
	c.name:SetPoint("TOPLEFT", c.icon, "TOPRIGHT", 10, 1)
	c.name:SetWordWrap(false)
	c.kind = UI.Text(c, "small")
	c.kind:SetPoint("TOPLEFT", c.name, "BOTTOMLEFT", 0, -4)
	c.kind:SetWordWrap(false)
	c.lc = UI.Tag(c)
	c.lc:SetPoint("LEFT", c.kind, "RIGHT", 6, 0)
	c.state = UI.Tag(c)
	c.state:SetPoint("RIGHT", -10, 0)
	c.waits = UI.Text(c, "tiny")
	c.waits:SetPoint("RIGHT", -10, 0)
	c:SetScript("OnEnter", function(self) if not self.up then self.shape:SetColors(T.row, T.edge) end end)
	c:SetScript("OnLeave", function(self) if not self.up then self.shape:SetColors(T.row, T.line) end end)
	function c:Fill(item, up, lc)
		self.up = up
		self.icon:SetItem(item)
		local qr, qg, qb = Raid.QualityColor(item and item.q)
		self.name:SetText(C.ItemName(item) or "?")
		self.name:SetTextColor(qr, qg, qb)
		local kind = Raid.ItemKind(item) or ""
		self.kind:SetText(kind)
		self.lc:SetShown(lc and true or false)
		if lc then self.lc:Set(L["LC"], "lc") end
		local room = self:GetWidth() - 60 - 70
		self.name:SetWidth(math.max(40, math.min(room, (self.name:GetStringWidth() or 0) + 2)))
		self.kind:SetWidth(math.max(20, math.min(room - (lc and 36 or 0), (self.kind:GetStringWidth() or 0) + 2)))
		if up then
			self.shape:SetColors(T.cardOn, T.gem2)
			self.state:Set(L["Up now"], "up")
			self.state:Show(); self.waits:Hide()
		else
			self.shape:SetColors(T.row, T.line)
			self.waits:SetText(L["Waits"])
			self.state:Hide(); self.waits:Show()
		end
	end
	return c
end

function M.LMPanel(b, g, r)
	local locked = fight()
	-- decision 185 (Shweep, 9 Dec, with a screenshot of the Winner line: "instead of this the most recent 3 items and
	-- undo buttons beside them (numbered and titled last 3 Suicides)", then "sorry forget hiding the loot title just able
	-- to dismiss that message"): the Raid's 3 newest Awards, newest first, each with its winner line to copy and its
	-- Undo. Its X hides it until the next Award; Undo the last Award stands in for it then.
	local w = M.winner
	local recent = M.LastAwards(g, r.id, 3)
	local newest = recent[1]
	local boxShown = newest and M.lastHidden ~= newest.id
	if boxShown then
		b:BoxStart("win", { gap = 12 })
		b:Row(18)
		b:Label(L["Last 3 Suicides"], T.gem2)
		local others = {}
		for _, o in ipairs(E.Running(g, ns.Now())) do if o.id ~= r.id and o.set == r.set then others[#others + 1] = o.lm end end
		b:InfoTip(L["Last 3 Suicides"], #others > 0 and string.format(L["Absent Players, hidden Guests and %s's group stayed put."], table.concat(others, ", "))
			or L["Absent Players and hidden Guests stayed put."])
		b:Button("", function() M.lastHidden = newest.id; M.Dirty() end, { h = 18, w = 18, style = "bare", icon = UI.ICON.close, iconSize = 9,
			right = true, tipTitle = L["Hide"], tip = L["It shows again after the next Award."] })
		b:EndRow()
		local open = Sync.call and Sync.call.open and Sync.call.e
		local ctx = ns.Ctx()
		for i, e in ipairs(recent) do
			b:Row(24)
			b:Text(i .. ".", { color = T.dim, width = 14, gap = 6 })
			local ok, why = E.CanUndo(g, e.id, ctx)
			local whyText = open and L["Not while a call for bids is open. Award or reset bids first."] or (not ok and M.Why(why)) or nil
			b:Button(L["Undo"], function() M.Undo(e.id) end, { h = 22, icon = UI.ICON.undo, iconSize = 11, right = true,
				disabled = locked or open or not ok, why = whyText })
			b:Button("", function() D.ShowText(L["Winner line"], M.WinnerLine(g, e, i > 1)) end,
				{ h = 22, w = 22, style = "bare", icon = UI.ICON.copy, iconSize = 12, right = true, tipTitle = L["Copy the winner line"] })
			b:Text(itemText(e.item))
			b:EndRow()
			b:Indent(20)
			b:Text(M.SuicideLine(g, e, i == 1), { font = "small", color = T.no, after = 4 })
			-- the newest one's winner line, when it wasn't posted, and why
			if i == 1 and w and w.id == e.id and w.tag ~= "posted" then
				b:Text(L["Not posted"], { font = "smallBold", color = w.tag == "held" and T.amber or T.dim, after = 2 })
				if w.why then b:Dim(w.why, { after = 4 }) end
			end
			b:Indent(0)
		end
		b:BoxEnd()
	end
	-- the loot queue in drop order (decision 54): a card for each item, under its boss
	-- decision 218: what's waiting, in raid chat, by the button or by itself (Player); a line the game held back can be
	-- copied, as the winner line can
	local queue = E.Queue(g, r.id)
	local waiting = false
	for _, q in ipairs(queue) do if not q.settled then waiting = true; break end end
	b:Heading(L["Loot"], { tip = L["Items are awarded one at a time, in the order they dropped."],
		button = { L["Post loot"], function() M.PostLoot(M.LootWaiting(g, r.id)) end, { h = 24, disabled = locked or not waiting,
			why = locked and WHY.combat or L["No loot is waiting."], tip = L["Posts the loot below in raid chat, so everyone sees what dropped."] } } })
	local lp = M.lootPost
	if lp and lp.raid == r.id and not lp.posted and waiting then
		b:BoxStart("notice", { gap = 6 })
		b:Row(18)
		b:Text(L["Not posted"], { font = "smallBold", color = T.amber })
		b:Button("", function() M.lootPost = nil; M.Dirty() end, { h = 18, w = 18, style = "bare", icon = UI.ICON.close, iconSize = 9, right = true, tipTitle = L["Hide"] })
		b:EndRow()
		b:Dim(lp.why, { after = 2 })
		b:Button(L["Copy the loot line"], function() D.ShowText(L["Boss loot"], table.concat(lp.lines, "\n")) end, { style = "link", h = 18 })
		b:BoxEnd()
	end
	-- the group's threshold above the guild's lowest quality (decision 102): say what slips past
	-- decision 184 (Shweep, 9 Dec: "this should be able to be dismissed until the raid ends - then it shows up next
	-- time"): its X hides it for this Raid, remembered on the character so a reload keeps it hidden
	local thr, min = Raid.ThresholdAbove()
	if thr and r.lm == ns.Me() and ns.you.thrHidden ~= r.id then
		b:BoxStart("warn", { gap = 8 })
		b:Row(18)
		b:Label(L["Loot threshold"], T.no)
		b:Button("", function() ns.you.thrHidden = r.id; M.Dirty() end, { h = 18, w = 18, style = "bare", icon = UI.ICON.close, iconSize = 9,
			right = true, tipTitle = L["Hide for this Raid"], tip = L["It shows again at your next Raid."] })
		b:EndRow()
		b:Text(string.format(L["The group's loot threshold is %s, but the guild wants %s and up. An item under %s that someone else loots never reaches your screen. Set the threshold to %s, or open the corpses yourself."],
			C.QualityName(thr), C.QualityName(min), C.QualityName(thr), C.QualityName(min)), { font = "small", color = T.no })
		b:BoxEnd()
	end
	local up = E.UpNow(g, r.id)
	local settled = 0
	local lastBoss
	for _, q in ipairs(queue) do
		if q.settled then settled = settled + 1 else
			local boss = type(q.boss) == "table" and (q.boss.trash and L["Trash"] or q.boss.name) or q.boss
			if boss and boss ~= lastBoss then
				lastBoss = boss
				b:Row()
				b:Label(boss, T.dim)
				if q.t then b:Text(ns.Clock(q.t), { font = "tinyBold", color = T.dim, right = true }) end
				b:EndRow()
			end
			local isUp = up and q.key == up.key
			local card = b:Custom("lootcard", M.MakeCard, 48, { after = 6 })
			card:Fill(q.item, isUp, E.IsLC(g, q.item))
			UI.Tip(card, (not isUp) and L["Waits"] or nil, (not isUp) and string.format(L["Waiting for %s, which dropped first. Items go out in the order they dropped."], up and C.ItemName(up.item) or "?") or nil)
		end
	end
	if #queue == 0 then
		b:Dim(string.format(L["Loot joins here in the order it dropped: %s or better, from bosses and trash, and any item set to Always include. Open the corpse or the roll frame, or add an item by hand."],
			C.QualityName(E.Fixed(g, r, "minQuality"))))
	elseif settled > 0 then
		b:Dim(string.format(L["%d settled tonight."], settled))
	end
	for _, k in ipairs(Raid.UnlootedKills()) do
		b:Row(26)
		b:Text(string.format(L["%s: no loot recorded yet."], k.name or "?"), { color = T.dim, font = "small" })
		b:Button(L["Nothing to bid"], function() local _, why = Raid.NothingToBid(k); if why then ns.Print(M.Why(why)) end; M.Dirty() end, { h = 24, disabled = locked })
		b:EndRow()
	end
	b:Row()
	M.addText = M.addText or ""
	local function takeCursor()
		local kind, id, link = GetCursorInfo()
		if kind == "item" then
			ClearCursor()
			local _, why = Raid.AddByHand(link or id)
			if why then ns.Print(M.Why(why)) end
		end
	end
	b:Edit(M.addText, function(t) M.addText = t end, { w = 170, keep = true, id = "add item", disabled = locked, hint = L["Item link or ID"], onDrag = takeCursor, onEnter = function(t) local _, why = Raid.AddByHand(t); if why then ns.Print(M.Why(why)) end; M.addText = "" end })
	b:Button(L["Add item"], function() local _, why = Raid.AddByHand(M.addText); if why then ns.Print(M.Why(why)) else M.addText = "" end end,
		{ h = 26, disabled = locked, tip = L["Drag an item here from your bags, or type its item ID or link."] })
	b:EndRow()
	if not up then
		local last = M.LastAward(g, r.id)
		if last and not boxShown then b:Button(L["Undo the last Award"], function() M.Undo(last.id) end, { disabled = locked }) end
		return
	end
	b:Rule()
	-- the item up now: its LC line and its List, then the call box, the bidders and the Award
	local lc, lcWhy = E.IsLC(g, up.item)
	-- from its call to its Award (decisions 57 and 77), Reset bids included
	local called = Sync.call and Sync.call.e and Sync.call.key == up.key
	local wasReset = not called and M.ResetPending(g, r.id, up.key)
	local fixedLC = called or wasReset
	local fixedWhy = called and L["This item is up for bids, so you can't change it until it's awarded."] or wasReset and RESET_LC or nil
	if lc then
		b:BoxStart("warn")
		b:Row()
		b:Text(lcWhy == "legendary" and L["LC: a legendary item, so officers decide who gets it. The winner still drops to the bottom."] or L["LC: officers decide who gets it. The winner still drops to the bottom."], { font = "small", color = T.ink, width = b:Avail() - 24 })
		b:InfoTip(L["LC"], L["Loot council: officers decide who gets it"])
		b:EndRow()
		if lcWhy ~= "legendary" then
			b:Button(L["Remove LC"], function() M.MarkLC({ id = up.item.id, link = up.item.link, name = up.item.name }, false) end,
				{ style = "link", h = 18, disabled = locked or fixedLC, why = fixedWhy })
		end
		b:BoxEnd()
	else
		b:Button(L["Make this item LC"], function() M.MarkLC({ id = up.item.id, link = up.item.link, name = up.item.name }, true) end,
			{ style = "link", h = 18, disabled = locked or fixedLC, why = fixedWhy,
			  tip = L["LC means loot council: officers decide who gets it. It's added to LC items on the Loot tab, so it's LC next time too."] })
	end
	local lid = M.ListFor(up)
	-- once called it stays on its List: with no Need, Call on another List moves it (decision 215)
	local before = E.WasCalled(g, r.id, up.key)
	b:Row(26)
	b:Text(L["List:"], { color = T.dim, font = "small" })
	for _, l in ipairs(E.SetLists(g, r.set)) do
		b:Button(l.name, function()
			M.pick[up.key] = l.id
			M.lid = l.id
			-- a re-roll's List is for this once, though: the item's next drop starts where it always does (decision 215)
			if not before and E.UsualList(g, r.set, up.item) ~= l.id and up.item.id then
				-- remembered for the item, for the whole guild; the List its kind goes to anyway needs no remembering. Chat
				-- says so, since a guild asked for it without knowing it was there (decision 210)
				local e = ns.Record("SetItemList", up.item, E.UsualList(g, r.set, up.item, true) ~= l.id and l.name or nil)
				if e then ns.Print(C.Describe(g, e)) end
			end
			M.Dirty()
		end, { h = 24, style = "pill", selected = l.id == lid, minW = 50, gap = 6, wrap = true, disabled = locked or called,
			why = locked and WHY.combat or L["It's been called on a List already. If nobody says Need, you can call it on another List."],
			tipTitle = l.name, tip = before and L["Only for this item tonight. Next time, it starts on its usual List."]
				or L["CrownFall remembers the List you pick for this item, for the whole guild. You can change it on the Loot tab in Settings."] })
	end
	b:EndRow()
	local call = Sync.call
	if call and (call.key ~= up.key or not call.e) then call = nil end
	if not call then
		b:BoxStart("panel")
		local reset = Sync.lastReset
		if reset and reset.key == up.key and M.ResetPending(g, r.id, up.key) then
			b:Text(string.format(L["Bids reset on %s. Everyone's answers are cleared. Press Call for bids when the raid is ready."], C.ItemName(up.item) or "?"), { color = T.guest, font = "small" })
		end
		b:Button(L["Call for bids"], function()
			local c, why = Sync.StartCall()
			if not c then ns.Print(M.Why(why)) end
		end, { style = "primary", h = 28, disabled = locked, why = L["Not while in combat."], tip = L["Raiders with CrownFall get a window to answer Need or Pass."] })
		b:Dim(L["No bidders yet. Call for bids to ask the raid."])
		b:BoxEnd()
	else
		M.CallBox(b, g, r, up, call, locked)
	end
	local top, alts = call and E.TopBidder(g, call.e), Raid.Alts(g, r.set)
	local waits = call and call.open
	local waitWhy = L["You can award once the call closes. Close now ends it early."]
	b:Gap(2)
	b:Row(30)
	b:Button(top and string.format(L["Award to %s"], E.First(pname(g, top, alts)) or "?") or L["Award"], function() if top then M.DoAward(g, r, up, call, top) end end,
		{ style = "primary", h = 30, disabled = locked or waits or not top, why = waits and waitWhy or nil,
		  tip = top and string.format(L["%s drops to the bottom among tonight's Present Players on the %s List."], pname(g, top, alts), call.list or "?") or nil })
	if call then
		b:Button("", function()
			-- decision 77: it asks first, in place; the focus starts on Keep them
			D.Confirm(L["Reset bids"], string.format(L["Reset the bids on %s? Everyone's answers are cleared, so anyone who pressed the wrong one can answer again. Then press Call for bids. The Log keeps what they said."], C.ItemName(up.item) or "?"),
				L["Reset bids"], function()
					local e, why = Sync.ResetBids()
					if not e then ns.Print(M.Why(why)) end
				end, L["Keep them"])
		end, { h = 30, w = 34, icon = UI.ICON.refresh, iconSize = 14, disabled = locked, tipTitle = L["Reset bids"], tip = L["Reset bids: clear everyone's answers, so you can call for bids again"] })
	end
	b:Button(L["Award Without Suicide"], function() M.NoSuicide(g, r, up) end,
		{ h = 30, wrap = true, disabled = locked or waits, why = waits and waitWhy or nil,
		  tip = L["Award Without Suicide is for passed or sharded items. Other covers anything else."] })
	b:EndRow()
	if waits then b:Dim(L["You can award once the call closes."]) end
	local last = M.LastAward(g, r.id)
	if last and not boxShown then
		b:Button(L["Undo the last Award"], function() M.Undo(last.id) end, { disabled = locked, icon = UI.ICON.undo, iconSize = 13 })
	end
end

-- My Need or Pass window can come back: the call is open, I'm asked and can still answer, and it isn't up now
function M.CanShowNP()
	local call = Sync.call
	if not (call and call.open and not call.timeUp) or D.NeedOrPassShown() then return false end
	local tag = D.MyTag()
	return tag == "waiting" or tag == "need" or tag == "pass"
end

-- how tall the call box's raiders get before they scroll by themselves (decision 167)
M.CALL_LIST_H = 320

-- The Lists an item nobody said Need for can be called on next (decision 215)
function M.CallOnMenu(anchor, g, r, up, call)
	local items = { { title = true, text = string.format(L["Call %s on"], C.ItemName(up.item) or "?") } }
	for _, l in ipairs(E.SetLists(g, r.set)) do
		if l.id ~= call.e.list then
			items[#items + 1] = { text = l.name, fn = function()
				local c, why = Sync.CallOn(l.id)
				if c then M.lid = l.id; M.Dirty() else ns.Print(M.Why(why)) end
			end }
		end
	end
	UI.Menu(anchor, items, 220)
end

-- The call box, then the bidders and their warnings (decisions 52, 66, 73)
function M.CallBox(b, g, r, up, call, locked)
	local alts = Raid.Alts(g, r.set)
	b:BoxStart("panel", { padX = 11, padY = 9 })
	-- the status line, set off by a thin rule
	b:Row(22)
	if call.open then
		b:Text(L["Call for bids open"], { font = "bold" })
		-- the countdown keeps these words as it ticks, with the rest of the row to sit in, so it stays on one line
		M.secsFmt = L["%d seconds left"]
		M.secsText = b:Text(string.format(M.secsFmt, math.ceil(Sync.Left())), { font = "bold", color = T.gold, gap = 10, width = math.max(20, b:RowRoom()) })
	else
		M.secsText = nil
		b:Text(L["Call for bids closed"], { font = "bold" })
		b:Text(call.closedHow == "everyone" and L["Everyone answered."] or "", { font = "small", color = T.dim })
	end
	b:EndRow()
	b:Rule({ color = T.sep })
	-- held for raiders still in a fight (decision 158)
	if Sync.HoldLine(true) then
		b:BoxStart("notice", { gap = 8 })
		b:Text(Sync.HoldLine(true), { font = "small", color = T.no })
		b:BoxEnd()
	-- a fight paused the call near its end (decision 157)
	elseif Sync.AfterFightLine() then
		b:BoxStart("notice", { gap = 8 })
		b:Text(string.format(L["Combat paused the call, so everyone got %d seconds to answer. It still closes once everyone answers."], call.afterFight.given),
			{ font = "small", color = T.no })
		b:BoxEnd()
	end
	local lists = answerLists(g, r, call, alts)
	local any = #lists.waiting + #lists.passed + #lists.auto + #lists.cant + #lists.nocf + #lists.none + #lists.unknown > 0
	local waitlist = false
	for _, st in pairs(r.status) do if st == "W" then waitlist = true; break end end
	-- decision 167: a long list shows its first 10 names and "+N more", which opens the rest for this call; Show fewer
	-- closes it. The raiders scroll by themselves, M.CALL_LIST_H tall at most, between the status line and the call's
	-- own buttons, which stay put; a raider's own buttons scroll with their row.
	M.moreOpen = M.moreOpen or {}
	local function drawLists(b)
		local function group(key, label, names, color, note)
			b:Label(label, color, { after = 2 })
			local open = M.moreOpen[call.id .. key]
			local text, more = UI.Shorten(names, open)
			b:Text(text, { color = T.no })
			if more > 0 then
				b:Button(string.format(L["+%d more"], more), function() M.moreOpen[call.id .. key] = true; M.Render() end,
					{ style = "link", h = 18 })
			elseif #names > UI.MORE_AT then
				b:Button(L["Show fewer"], function() M.moreOpen[call.id .. key] = nil; M.Render() end, { style = "link", h = 18 })
			end
			if note then b:Dim(note) end
			b:Gap(2)
		end
		-- key: a list that can be long, such as when the call closed on half the raid: cut as the others are
		local function needRows(label, pids, note, key)
			b:Label(label, T.dim, { after = 2 })
			local long = key and #pids > UI.MORE_AT
			local open = long and M.moreOpen[call.id .. key]
			for i, pid in ipairs(pids) do
				if long and not open and i > UI.MORE_SHOW then break end
				b:Row(26)
				b:Text(cname(g, pid, alts), { color = T.no })
				-- decision 166: "+ Need" is a button until it's pressed; then it's how things stand, a green Need pill,
				-- with Take back beside it, so what can be pressed looks pressable and the call's own buttons stand apart
				if call.e.pressed[pid] then
					b:Tag(L["Need"], "green")
					b:Button(L["Take back"], function() Sync.PressNeed(pid) end, { style = "link", h = 18, disabled = locked,
						tip = L["Takes back the Need pressed for them, so they're not a bidder anymore."] })
				else
					b:Button(L["Need"], function() Sync.PressNeed(pid) end, { h = 24, disabled = locked, icon = UI.ICON.plus,
						iconSize = 12, tipTitle = L["Need"], tip = L["Counts as their Need for this item, so they join the bidders."] })
				end
				b:EndRow()
			end
			if long then
				b:Button(open and L["Show fewer"] or string.format(L["+%d more"], #pids - UI.MORE_SHOW), function() M.moreOpen[call.id .. key] = not open or nil; M.Render() end,
					{ style = "link", h = 18 })
			end
			b:Dim(note)
			b:Gap(2)
		end
		if #lists.waiting > 0 then group("waiting", L["Waiting on"], namesOf(g, lists.waiting, alts), T.gold) end
		if #lists.passed > 0 then
			local n = {}
			for _, x in ipairs(lists.passed) do n[#n + 1] = cname(g, x.pid, alts) .. (x.changed and (" " .. UI.Color(L["(changed from Need)"], T.dim)) or "") end
			group("passed", L["Passed"], n, T.dim)
		end
		if #lists.auto > 0 then
			local n = {}
			for _, x in ipairs(lists.auto) do n[#n + 1] = cname(g, x.pid, alts) .. " " .. UI.Color("(" .. x.why .. ")", T.dim) end
			group("auto", L["Passed automatically"], n, T.gem2)
		end
		if #lists.cant > 0 then needRows(L["Couldn't reach"], lists.cant, L["The game didn't let CrownFall ask them. If they say Need in raid chat, press Need."]) end
		if #lists.nocf > 0 then needRows(L["No CrownFall"], lists.nocf, L["If they say Need in raid chat, press Need."]) end
		-- they have CrownFall and no answer came: a Need said in raid chat can count for them too (decision 221; asked for
		-- on CurseForge)
		if #lists.none > 0 then needRows(L["Didn't answer"], lists.none, L["If they say Need in raid chat, press Need."], "none") end
		if waitlist then b:Dim(L["The Waitlist isn't asked."]) end
		if #lists.unknown > 0 then
			local n = {}
			for _, u in ipairs(lists.unknown) do n[#n + 1] = u.name .. " (" .. (u.a == "N" and L["Need"] or L["Pass"]) .. ")" end
			b:BoxStart("warn")
			b:Label(L["Not on the Lists"], T.amber)
			b:Text(table.concat(n, ", "), { font = "small" })
			b:Dim(L["Roll them in or link them as an alt in Attendance. Their Need counts once they're on the Lists."])
			b:Button(L["Open Attendance"], function() M.Open("attendance") end, { style = "link", h = 18 })
			b:BoxEnd()
		end
	end
	if any or waitlist then b:Nested(M.CALL_LIST_H, drawLists) end
	-- nobody said Need: it can go up on another List (decision 215)
	local elsewhere = not call.open and not Sync.AnyNeed(call) and #E.SetLists(g, r.set) > 1
	-- a line between the raiders above and the call's own buttons (decision 166), when anything is above
	if any then
		b:Gap(2)
		b:Rule()
	end
	b:Row(26)
	if call.open then
		b:Button(L["Close now"], function() Sync.Close("now") end, { h = 26, disabled = locked, tip = L["Ends the call early. Anyone who hasn't answered shows as Didn't answer."] })
		-- the Loot Master is asked too (decision 52): their window comes back from here once they close it (self-audit C9)
		if M.CanShowNP() then
			b:Button(L["Show Need or Pass"], function() D.NeedOrPass(true) end, { h = 26, disabled = locked, tip = L["Opens your own Need or Pass window. You're asked too."] })
		end
	else
		b:Button(L["Call again"], function() local c, why = Sync.StartCall(true); if not c then ns.Print(M.Why(why)) end end,
			{ h = 26, disabled = locked, tip = L["Asks only those who didn't answer."] })
		if elsewhere then
			b:Button(L["Call on another List"], function(self) M.CallOnMenu(self, g, r, up, call) end, { h = 26, style = "primary", wrap = true,
				disabled = locked, why = WHY.combat, icon = UI.ICON.down, iconSize = 10,
				tip = L["Asks everyone Present again, on the List you pick. The Log keeps the answers so far."] })
		end
	end
	b:EndRow()
	b:BoxEnd()
	-- the bidders, in Position order; the top Present bidder wins
	local bidders = E.Bidders(g, call.e)
	local top = E.TopBidder(g, call.e)
	local l = g.lists[call.e.list]
	b:Text(string.format(L["Bidders on the %s List"], UI.Color(l and l.name or call.list or "?", T.white)), { font = "section", color = T.no })
	if #bidders == 0 then
		if call.open then b:Dim(L["No Needs yet."])
		elseif elsewhere then b:Text(L["Nobody said Need. If someone says it in raid chat, press Need beside their name. You can also call it on another List, or use Award Without Suicide."], { color = T.amber, font = "small" })
		else b:Text(L["Nobody said Need. If someone says it in raid chat, press Need beside their name. Or use Award Without Suicide."], { color = T.amber, font = "small" }) end
	end
	local inRaid = Raid.Group()
	local warnings = {}
	for _, pid in ipairs(bidders) do
		local tags = {}
		local st = r.status[pid]
		if st == "W" then tags[#tags + 1] = { L["Waitlist"], "W" }
		elseif st ~= "P" then warnings[#warnings + 1] = { text = string.format(L["%s is Absent, so they can't win"], pname(g, pid, alts)), attendance = true } end
		local use = E.CanUse(pclass(g, pid, alts), up.item)
		if use == "cant" then tags[#tags + 1] = { L["Can't use it"], "no" }
		elseif use == "armor" then tags[#tags + 1] = { L["Not their armor type"], "lc" } end
		if not E.HasRaided(g, pid, r.id) then tags[#tags + 1] = { L["First raid"], "lc" } end
		if st == "P" and pid == top then
			local inGroup = false
			for key in pairs(g.players[pid] and g.players[pid].chars or {}) do if inRaid[key] then inGroup = true end end
			if not inGroup then warnings[#warnings + 1] = { text = string.format(L["%s isn't in the raid group. They can still win, but need to rejoin to get the item."], pname(g, pid, alts)) } end
		end
		local a = call.e.answers[pid]
		local sub
		if call.e.pressed[pid] and not (a and a.a == "N") then sub = L["Said Need in raid chat"]
		elseif a and a.rep then sub = string.format(L["Would replace %s"], Raid.ReplacedNames(a.rep)) end
		local isTop = pid == top
		b:BoxStart(isTop and "winRow" or "row", { gap = 4 })
		b:Row(22)
		b:Text(C.Ordinal(l and E.IndexOf(l.order, pid) or 0), { color = T.dim, width = 30, justify = "RIGHT" })
		b:Text(cname(g, pid, alts), { font = "bold" })
		for _, t in ipairs(tags) do b:Tag(t[1], t[2], { gap = 6 }) end
		if isTop then b:Text(L["Wins"], { font = "bold", color = T.white, right = true })
		elseif st == "P" or st == "W" then
			-- decision 38: the Loot Master can always award to anyone; for an LC item, the loot council's pick
			b:Button(L["Award"], function() M.AwardOver(g, r, up, call, pid, top, l) end,
				{ h = 22, right = true, disabled = locked or call.open, why = call.open and L["You can award once the call closes. Close now ends it early."] or nil })
		end
		b:EndRow()
		if sub then
			b:Indent(38)
			b:Dim(sub, { color = isTop and hex2("d4d0ff") or T.dim, after = 2 })
			b:Indent(0)
		end
		b:BoxEnd()
	end
	for _, wn in ipairs(warnings) do
		b:BoxStart("warn")
		b:Text(wn.text, { font = "small" })
		if wn.attendance then b:Button(L["Open Attendance"], function() M.Open("attendance") end, { style = "link", h = 18 }) end
		b:BoxEnd()
	end
end

function M.DoAward(g, r, up, call, winner, why)
	if fight() then ns.Print(M.Why("combat")); return end
	local bidders = E.Bidders(g, call.e)
	local answers = Sync.Summary(g, call)
	local e = act("Award", r.id, up.key, call.e.list, winner, bidders, answers, why)
	if not e then return end
	if call.open then Sync.Close("award") end
	Sync.Done()
	M.PostWinner(g, e)
end

-- Award to a bidder who isn't the top bidder (decision 187): it asks why, and Award waits until there's a reason. An
-- LC item is the loot council's pick, so it only asks first, as before.
function M.AwardOver(g, r, up, call, pid, top, l)
	local alts = Raid.Alts(g, r.set)
	local name, topName = pname(g, pid, alts), top and pname(g, top, alts) or "?"
	local ask = string.format(L["Award %s to %s? %s is the top bidder. %s drops to the bottom among tonight's Present Players on the %s List."],
		C.ItemName(up.item) or "?", name, topName, name, l and l.name or "?")
	if E.IsLC(g, up.item) or not top or top == pid then
		D.Confirm(L["Award"], ask, L["Award"], function() M.DoAward(g, r, up, call, pid) end, L["Not now"])
		return
	end
	D.Show({ title = L["Award"], text = ask,
		fields = { { string.format(L["Why %s and not %s? Raiders can see it in the Log."], E.First(name) or "?", E.First(topName) or "?"), "" } },
		buttons = {
			{ L["Award"], function(why) M.DoAward(g, r, up, call, pid, why) end,
			  needs = function(v) if (v[1] or ""):match("%S") then return true end; return false, L["Say why first. They aren't the top bidder."] end },
			{ L["Not now"], nil, focus = true },
		} })
end

-- The names that start with what's typed, for Given to (decision 190): tonight's Present Players, then anyone else in
-- the group, the first in order that fits
function M.GroupNameFor(g, r, typed)
	typed = (typed or ""):lower()
	if typed == "" then return nil end
	local names, alts = {}, r and Raid.Alts(g, r.set)
	for pid, st in pairs(r and r.status or {}) do if st == "P" then names[#names + 1] = pname(g, pid, alts) end end
	table.sort(names)
	local more = {}
	for key in pairs(Raid.Group()) do more[#more + 1] = E.Display(key) end
	table.sort(more)
	for _, n in ipairs(more) do names[#names + 1] = n end
	for _, n in ipairs(names) do
		if type(n) == "string" and n:lower():sub(1, #typed) == typed then return n end
	end
	return nil
end

-- Award Without Suicide: a pick, and what happened, every time (decision 186; Shweep, 9 Dec: "notes for time when no
-- suicied need to be required to be filled"). Given to stays optional, and fills in names from the group (190).
local NOTE_HINT = { Passed = L["Like: nobody needed it"], Sharded = L["Like: nobody here could use it"], Other = L["Like: the bank keeps it for crafting"] }
function M.NoSuicide(g, r, up)
	local call = Sync.call
	if call and (call.key ~= up.key or not call.e) then call = nil end
	local function hint(f, key) if f.fields and f.fields[1] then UI.EditHint(f.fields[1], NOTE_HINT[key]); f.fields[1]:SetFocus() end end
	D.Show({ title = L["Award Without Suicide"], text = string.format(L["%s: nobody moves on any List, and the note goes in the Log."], C.ItemName(up.item) or "?") .. " " .. L["Award Without Suicide is for passed or sharded items. Other covers anything else."] .. "\n\n" .. L["Pick a note below and say what happened. Raiders can see it."],
		choices = { { L["Passed"], "Passed", onPick = function(f) hint(f, "Passed") end }, { L["Sharded"], "Sharded", onPick = function(f) hint(f, "Sharded") end },
			{ L["Other"], "Other", tip = L["For anything else. Say what happened, and pick who got it below."], onPick = function(f) hint(f, "Other") end } },
		fields = { { L["What happened"], "" }, { L["Given to (optional)"], "", hint = L["Start typing a name"], complete = function(t) return M.GroupNameFor(g, r, t) end } },
		buttons = {
			{ L["Award Without Suicide"], function(_, choice, v)
				-- the Log then reads "Note: Sharded. Nobody here could use it"; for Other, the words alone
				local words = (v[1] or ""):match("^%s*(.-)[%s%.]*$")
				words = words:sub(1, 1):upper() .. words:sub(2)
				local note = choice == "Other" and words or (L[choice] .. ". " .. words)
				local answers = call and Sync.Summary(g, call) or nil
				local to = v[2] and v[2]:match("^%s*(.-)%s*$") or ""
				local e = act("AwardNoSuicide", r.id, up.key, note, to ~= "" and to or nil, answers)
				if not e then return true end
				if call then if call.open then Sync.Close("award") end; Sync.Done() end
				M.PostWinner(g, e)
			end, needs = function(v, choice)
				if not choice then return false, L["Pick Passed, Sharded or Other first."] end
				if not (v[1] or ""):match("%S") then return false, L["Say what happened first, so everyone knows."] end
				return true
			end },
			{ L["Cancel"], nil, focus = true },
		} })
end

-- A raider's view (decision 84): Take over for officers, Where you stand, Up for bids, Latest winners
function M.RaiderPanel(b, g, r)
	if officer() then
		local took = M.TookFromMe(g, r)
		b:BoxStart("take")
		b:Row(22)
		b:Text(string.format(L["Loot Master: %s"], r.lm), { font = "section" })
		b:InfoTip(L["Loot Master"], L["Only the Loot Master awards, calls for bids and marks Attendance. If they leave or can't continue, any officer in the raid group can take over. The Log shows who did."])
		b:EndRow()
		if took then b:Dim(string.format(L["Took over from you at %s."], ns.Clock(took.t))) end
		b:Row(28)
		b:Button(took and L["Take it back"] or L["Take over the Raid"], function() M.TakeOver(r) end,
			{ style = "primary", h = 28, disabled = fight(), why = L["Not while in combat."] })
		b:EndRow()
		b:BoxEnd()
	else
		b:Row(20)
		b:Text(string.format(L["Loot Master: %s"], r.lm), { color = T.gold })
		b:InfoTip(L["Loot Master"], L["Only the Loot Master awards, calls for bids and marks Attendance. If they leave or can't continue, any officer in the raid group can take over. The Log shows who did."])
		b:EndRow()
	end
	-- Where you stand: your Position on each List, and among those here tonight
	local me = E.PlayerOfChar(g, ns.Me())
	local set, alts = g.listSets[r.set], Raid.Alts(g, r.set)
	b:Heading(L["Where you stand"])
	if not (me and set and set.members[me]) then
		b:Dim(L["You're not on these Lists yet. An officer adds you in Attendance."])
	else
		local st = r.status[me]
		b:Dim(string.format(L["%s, %s tonight"], pname(g, me, alts), C.STATUS[st or "A"] or "?"))
		for _, l in ipairs(E.SetLists(g, r.set)) do
			local pos = E.IndexOf(l.order, me)
			if pos then
				local here, k = 0, nil
				for _, pid in ipairs(l.order) do
					local s2 = r.status[pid]
					if s2 == "P" or s2 == "W" then here = here + 1; if pid == me then k = here end end
				end
				local where = string.format(L["%s of %d"], C.Ordinal(pos), #l.order)
				if k and k ~= pos then where = where .. ", " .. string.format(L["%s among Present"], C.Ordinal(k)) end
				b:BoxStart("row", { gap = 4 })
				b:Row(18)
				b:Text(l.name, { font = "bold" })
				b:Text(where, { color = T.dim, right = true })
				b:EndRow()
				b:BoxEnd()
			end
		end
		if g.settings.missedOn and not (g.players[me] and g.players[me].guest) and not E.OffTeam(g, r.set, me) then
			local missed = E.Missed(g, r.set, me, ns.CurWeek())
			b:Dim(string.format(L["Missed weeks in a row: %d. This week is counted at the weekly reset."], missed or 0))
		end
	end
	-- Up for bids
	b:Gap(4)
	b:Rule({ color = T.sep })
	b:Heading(L["Up for bids"])
	local call = Sync.call
	local tag, why = D.MyTag()
	if not call then
		if tag == "reset" then
			b:Tag(UI.TAGS.reset[1], "teal")
			b:Dim(string.format(L["%s reset the bids, so you'll answer again on the next call for bids."], Sync.lastReset.by or "?"))
		end
		b:Dim(string.format(L["When %s calls for bids, a window pops up so you can answer Need or Pass."], r.lm))
	else
		local item = ns.Sync.CallItem(call)
		local card = b:Custom("lootcard", M.MakeCard, 48, { after = 4 })
		card:Fill(item, true, item and E.IsLC(g, item))
		UI.Tip(card, nil, nil)
		local among = D.AmongClasses(g, call)
		b:Dim(among and string.format(L["%s List, %s among this item's classes"], call.list or "?", C.Ordinal(among)) or string.format(L["%s List"], call.list or "?"))
		if tag then
			local t = UI.TAGS[tag]
			b:Row(22)
			b:Tag(t[1], t[2] == "dim" and "grey" or t[2])
			if tag == "auto" and why then b:Text(REASONS[why] or why, { font = "small" }) end
			b:EndRow()
			if tag == "waitlist" then b:Dim(L["Waitlisted Players can't Need or Pass."]) end
		end
		if call.open and not call.timeUp then
			M.secsFmt = L["%d seconds left."]
			M.secsText = b:Text(string.format(M.secsFmt, math.ceil(Sync.Left())), { color = T.gold, font = "bold" })
			-- held for raiders still in a fight (decision 158), or a fight paused it near its end (decision 157)
			local afterFight = Sync.HoldLine() or Sync.AfterFightLine()
			if afterFight then
				b:BoxStart("notice", { gap = 8 })
				b:Text(afterFight, { font = "small", color = T.no })
				b:BoxEnd()
			end
			if tag ~= "waitlist" and tag ~= "notasked" and tag ~= "auto" then
				b:Row(28)
				b:Button(L["Show Need or Pass"], function() D.NeedOrPass(true) end, { style = "primary", h = 28, disabled = fight() })
				b:EndRow()
			end
		else
			M.secsText = nil
			b:Dim(L["The call is closed."])
		end
		-- the answers as they come in: each Need on its own line, with its Position and what it would replace (decision 66)
		local need, passed, auto = {}, {}, {}
		local l = call.lid and g.lists[call.lid]
		for key, a in pairs(call.raw) do
			local pid = g.charIndex[key]
			local name = pid and cname(g, pid, alts) or a.name
			if a.a == "N" then
				need[#need + 1] = { name = name, pos = (l and pid) and E.IndexOf(l.order, pid) or nil, rep = a.rep }
			elseif a.auto then auto[#auto + 1] = name .. " " .. UI.Color("(" .. (REASONS[a.auto] or a.auto) .. ")", T.dim)
			else passed[#passed + 1] = name .. (a.changed and (" " .. UI.Color(L["(changed from Need)"], T.dim)) or "") end
		end
		table.sort(need, function(x, y) return (x.pos or 999) < (y.pos or 999) end)
		table.sort(passed)
		table.sort(auto)
		if #need + #passed + #auto > 0 then b:Gap(2) end
		if #need > 0 then
			b:Label(L["Need"], T.P, { after = 2 })
			for _, x in ipairs(need) do
				b:Text(x.name .. (x.pos and (UI.Color(", " .. C.Ordinal(x.pos), T.dim)) or ""))
				if x.rep then b:Dim(string.format(L["Would replace %s"], Raid.ReplacedNames(x.rep))) end
			end
			b:Gap(2)
		end
		if #passed > 0 then
			b:Label(L["Passed"], T.dim, { after = 2 })
			b:Text(table.concat(passed, ", "))
			b:Gap(2)
		end
		if #auto > 0 then
			b:Label(L["Passed automatically"], T.gem2, { after = 2 })
			b:Text(table.concat(auto, ", "))
		end
	end
	-- Latest winners: tonight's Awards on this List Set, both groups (decision 84)
	b:Gap(4)
	b:Rule({ color = T.sep })
	b:Heading(L["Latest winners"])
	b:Dim(L["Updates between pulls as each group's Loot Master awards."])
	local tonight = C.NightKey(r.start or ns.Now(), ns.RealmOffset())
	local won = {}
	for i = #g.log, 1, -1 do
		local e = g.log[i]
		local raid = e.raid and g.raids[e.raid]
		if e.k == "award" and not g.undone[e.id] and raid and raid.set == r.set and C.NightKey(e.t, ns.RealmOffset()) == tonight then
			won[#won + 1] = e
			if #won >= 6 then break end
		end
	end
	-- the times' column fits the widest of them, so a 12-hour time stays on one line (self-audit C14)
	local timeW = 0
	if #won > 0 then
		M.measure = M.measure or UI.Text(win, "small")
		M.measure:SetFontObject(UI.Font("small"))
		M.measure:Hide()
		for _, e in ipairs(won) do
			M.measure:SetText(ns.Clock(e.t))
			timeW = math.max(timeW, math.ceil(M.measure:GetStringWidth() or 40) + 4)
		end
	end
	for _, e in ipairs(won) do
		local raid = g.raids[e.raid]
		local qr, qg, qb = Raid.QualityColor(e.item and e.item.q)
		local list = g.lists[e.list]
		local line = string.format(L["%s won %s"], cname(g, e.to, alts), UI.Color(C.ItemName(e.item) or "?", { qr, qg, qb }))
		local where = string.format(L["on %s"], list and list.name or "?")
		if raid.id ~= r.id then where = where .. ", " .. string.format(L["%s's group"], raid.lm or "?") end
		b:Rule({ color = T.sep })
		b:Row(20)
		b:Text(ns.Clock(e.t), { font = "small", color = T.dim, width = math.max(40, timeW) })
		b:Icon(e.item, 18)
		b:Text(line .. " " .. UI.Color(where, T.dim), { width = math.max(60, b:RowRoom()) })
		b:EndRow()
	end
	if #won == 0 then b:Dim(L["No winners yet tonight."]) end
	b:Button(L["Look back in the Log"], function() M.Open("log") end, { style = "link", h = 20 })
end

ns.Listen("CallTick", function()
	-- in the words the countdown was drawn with: the call box's or the raider's (until 0.4.1 the call box's changed to
	-- longer words a second after it opened and spilled onto three lines)
	if M.secsText and M.secsText:IsShown() and Sync.call and Sync.call.open then
		M.secsText:SetText(string.format(M.secsFmt or L["%d seconds left."], math.ceil(Sync.Left())))
	end
end)

-- ---------------------------------------------------------------- Attendance (decisions 46, 55, 62, 74, 87)

local function night() return C.NightKey(ns.Now(), ns.RealmOffset()) end

-- Where a Player is in the group: nil, "main", or the alt's character
local function inGroup(g, pid, group)
	local pl = g.players[pid]
	if not pl then return nil end
	if group[pl.main] then return "main" end
	for key, c in pairs(pl.chars) do if group[key] then return c end end
	return nil
end

-- Which CrownFall a Present Player has, for an officer's Attendance (decision 178): "none" when none of their
-- characters was heard from while in the group, "older" with the version when it's older than the newest heard, or
-- nil. Someone who came along in the last VERSION_WAIT seconds (or everyone, after this copy's login) gets that long to
-- answer first, and Attendance looks again then.
local function cfState(g, pid, where)
	local v = Sync.VersionOf(g, pid)
	if v == nil then
		if not where then return nil end
		local pl, now = g.players[pid], ns.Now()
		local wait = Sync.VersionWait()
		for key in pairs(pl and pl.chars or {}) do
			local j = Raid.joined[key]
			if j then wait = math.max(wait, Sync.VERSION_WAIT - (now - j.t)) end
		end
		if wait > 0 then
			if not M.cfWait then
				M.cfWait = true
				ns.After(wait + 1, function() M.cfWait = nil; M.Dirty() end)
			end
			return nil
		end
		return "none"
	end
	local newest = Sync.NewestVersion()
	if newest and Sync.CompareVersions(v, newest) == -1 then return "older", v, newest end
	return nil
end

-- Add someone: find them by name, or roll them in as a new Player
function M.AddSomeone(g, r)
	D.Show({ title = L["Add someone"], text = L["Type their name: First Last, or a first name only one Player has. Someone new gets a random spot below the top of each List."],
		fields = { { L["Name"], "" } }, choices = { { L["Present"], "P" }, { L["Waitlist"], "W" } }, buttons = {
			{ L["Add"], function(t, st)
				st = st or "P"
				t = t and t:match("^%s*(.-)%s*$") or ""
				if t == "" then ns.Print(M.Why("no-name")); return true end
				local set = g.listSets[r.set]
				local pid, why = E.FindPlayer(g, t, nil, Raid.GroupNames())
				if pid then
					if set.members[pid] then return not act("SetStatus", r.id, { [pid] = st }) end
					return not act("RollIn", r.set, { id = pid }, night(), r.id, st)
				end
				if why == "ambiguous" then ns.Print(L["More than one Player has that first name. Type the last name too."]); return true end
				if not t:find("[%s%-]") then ns.Print(L["Nobody by that first name. For someone new, type their full name."]); return true end
				local key = E.Key(t)
				local m = ns.roster[key] or Raid.Group()[key]
				return not act("RollIn", r.set, { name = t, class = m and m.class, guest = not (ns.roster[key] or (m and m.guild)) }, night(), r.id, st)
			end },
			{ L["Cancel"], nil, focus = true },
		} })
end

-- Link a character in the group to a Player as their alt; false if it didn't happen
local function linkAlt(g, r, m, pid)
	return linkChar(g, pid, m.name, m.class, function()
		-- decision 62: no status changes by itself; an Absent main gets the usual Mark Present prompt, on their alt
		local st = r.status[pid]
		if g.listSets[r.set].members[pid] and st ~= "P" and st ~= "W" then
			Raid.joined[E.Key(m.name)] = Raid.joined[E.Key(m.name)] or { name = m.name, t = ns.Now() }
		end
		M.Dirty()
	end)
end

function M.LinkAsAlt(g, r, m)
	-- decision 95: their guild note's main, filled in to check
	local sug = Raid.NoteMain(g, E.Key(m.name))
	D.Show({ title = L["Link as an alt"], text = string.format(L["Whose alt is %s? Type their main's name. %s then counts as that Player."], m.name, m.name)
		.. (sug and ("\n\n" .. string.format(L["Their guild note says %s. Check it before you link."], E.PlayerName(g, sug))) or ""),
		fields = { { L["Their main"], sug and E.PlayerName(g, sug) or "" } }, buttons = {
			{ L["Link"], function(t)
				local pid, why = E.FindPlayer(g, t or "", nil, Raid.GroupNames())
				if not pid then ns.Print(why == "ambiguous" and L["More than one Player has that first name. Type the last name too."] or M.Why("no-player")); return true end
				if not linkAlt(g, r, m, pid) then return true end
			end },
			{ L["Cancel"], nil, focus = true },
		} })
end

function M.Attendance(b, g, sid)
	local r = Raid.Current()
	-- a Raid you're not in (decision 151; Shweep, 9 Dec, on two Raids at once: "yes add ... the attendance fixes"): the
	-- one running on the List Set you're looking at, read-only, in place of "No Raid running"
	local outside = false
	if not r and sid then
		for _, o in ipairs(E.Running(g, ns.Now())) do if o.set == sid then r, outside = o, true; break end end
	end
	if not r then
		b:Heading(L["Attendance"])
		local here = sid and g.listSets[sid]
		b:Text(officer() and string.format(L["No Raid running in %s. Start one to mark who's here."], here and here.name or "?")
			or string.format(L["No Raid running in %s. Everyone's status shows here once your officers start one."], here and here.name or "?"))
		local last
		for _, raid in pairs(g.raids) do if raid.set == sid and (not last or raid.start > last.start) then last = raid end end
		if last then
			b:Gap(6)
			b:Heading(string.format(L["Last Raid: %s, %s's group"], ns.Day(last.start), last.lm))
			local names = {}
			for pid, st in pairs(last.ever) do names[#names + 1] = { E.PlayerName(g, pid), st } end
			table.sort(names, function(x, y) return x[1] < y[1] end)
			for _, n in ipairs(names) do b:Text(n[1] .. "  " .. UI.Color(C.STATUS[n[2]] or n[2], STATUS_COLOR[n[2]] or CO.dim)) end
		end
		return
	end
	local lm = r.lm == ns.Me()
	local locked = fight()
	local set = g.listSets[r.set]
	local group = Raid.Group()
	if outside then b:Text(string.format(L["Read-only. You're not in %s's group."], r.lm), { color = T.gold, font = "small" })
	elseif not lm then b:Text(L["Read-only. Only officers can change these."], { color = T.gold, font = "small" }) end
	b:Row(20)
	-- the List Set it's for, by name (decision 151): with two Raids, the List Set button can be on the other one
	b:Text(outside and string.format(L["Who's in %s's group tonight, in %s."], r.lm, set and set.name or "?")
		or string.format(L["Who's here tonight in %s."], set and set.name or "?"), { font = "small", color = T.dim })
	b:InfoTip(L["Status"], L["When someone wins, Present and Waitlist Players below them move up. Absent Players stay where they are. Nobody's status changes automatically, so someone who leaves to repair stays Present."])
	b:EndRow()
	-- who has no CrownFall or an older one, for officers (decision 178; Shweep, 9 Dec: "can attendance notify if
	-- someone does not have crownfall or does not have the latest version of it?"); each name below says which
	local cf = {}
	if officer() and not outside then
		local none, older = 0, 0
		for pid in pairs(set and set.members or {}) do
			if (r.status[pid] or "A") == "P" then
				local state, v, newest = cfState(g, pid, inGroup(g, pid, group))
				if state then cf[pid] = { state, v, newest } end
				if state == "none" then none = none + 1 elseif state == "older" then older = older + 1 end
			end
		end
		if none > 0 then
			b:Text(none == 1 and L["1 Present Player has no CrownFall."] or string.format(L["%d Present Players have no CrownFall."], none),
				{ font = "small", color = T.amber })
		end
		if older > 0 then
			b:Text(older == 1 and L["1 Present Player has an older CrownFall."] or string.format(L["%d Present Players have an older CrownFall."], older),
				{ font = "small", color = T.amber })
		end
	end
	-- the other group (decision 53: Hide the other group), and a Player on both List Sets who's in the other List Set's
	-- Raid tonight (decision 151): they say where, with no buttons, so nobody is in two Raids at once
	local other = {}
	for _, o in ipairs(E.Running(g, ns.Now())) do
		if o.id ~= r.id then for pid, st in pairs(o.status) do if st ~= "A" then other[pid] = o end end end
	end
	-- with a raid team on it, those not on the team show only when they're here (decision 220): in the group, or marked in
	-- this Raid. The other team's Raid at the same time doesn't put them here
	local team = E.TeamOf(g, r.set)
	local offTeam, nOff = {}, 0
	for pid in pairs(team and set and set.members or {}) do
		if E.OffTeam(g, r.set, pid) and (r.status[pid] or "A") == "A" and (outside or not inGroup(g, pid, group)) then
			offTeam[pid] = true
			nOff = nOff + 1
		end
	end
	if nOff > 0 then
		b:Check(string.format(L["Show Players not on %s (%d)"], team.name, nOff), M.filter.everyone[r.set] or false,
			function(on) M.filter.everyone[r.set] = on or nil; M.Dirty() end)
	end
	if next(other) then
		b:Check(L["Hide the other group"], ns.you.hideOther, function(on) ns.you.hideOther = on; M.Dirty() end)
	end
	if lm then
		-- who joined (until marked): a green callout with Mark Present
		local elsewhere = {}
		for _, o in ipairs(E.Running(g, ns.Now())) do
			if o.id ~= r.id then for pid, st in pairs(o.status) do if st == "P" or st == "W" then elsewhere[pid] = true end end end
		end
		for key, j in pairs(Raid.joined) do
			local pid = g.charIndex[key]
			if pid and set.members[pid] and r.status[pid] ~= "P" and r.status[pid] ~= "W" and not elsewhere[pid] then
				local pl = g.players[pid]
				local text = key == pl.main and string.format(L["%s joined the raid group at %s."], cname(g, pid), ns.Clock(j.t))
					or string.format(L["%s joined the raid group at %s on their alt %s."], cname(g, pid), ns.Clock(j.t), UI.ClassName(j.name, group[key] and group[key].class))
				b:BoxStart("join")
				b:Row(28)
				b:Text(text, { width = b:Avail() - 120 })
				b:Button(L["Mark Present"], function() act("SetStatus", r.id, { [pid] = "P" }) end, { style = "primary", h = 28, right = true, disabled = locked })
				b:EndRow()
				b:BoxEnd()
			end
		end
		-- guild characters in the group who aren't on the Lists (decision 62)
		for _, m in ipairs(Raid.NotOnLists()) do
			-- decision 95: their guild note names a main: Link to them is offered first; an officer still chooses
			local sug = Raid.NoteMain(g, E.Key(m.name))
			b:BoxStart("warn")
			b:Text(string.format(L["%s is in the raid group and isn't on your Lists."], UI.ClassName(m.name, m.class)))
			if sug then b:Dim(string.format(L["Their guild note says they're an alt of %s."], cname(g, sug))) end
			b:Row(28)
			if sug then
				b:Button(string.format(L["Link to %s"], E.PlayerName(g, sug)), function() linkAlt(g, r, m, sug) end,
					{ style = "primary", h = 28, disabled = locked, tip = L["Links them as this Player's alt, as their guild note says. They then count as that Player."] })
			end
			b:Button(L["Roll in as a new member"], function() act("RollIn", r.set, { name = m.name, class = m.class }, night(), r.id, "P") end,
				{ style = not sug and "primary" or nil, h = 28, disabled = locked, tip = L["A new member: a random spot below the top of each List."] })
			b:Button(sug and L["Someone else..."] or L["Link as an alt..."], function() M.LinkAsAlt(g, r, m) end, { h = 28, disabled = locked,
				tip = sug and L["Link them as someone else's alt."] or nil })
			b:EndRow()
			b:Dim(string.format(L["A new member gets a random spot below the top %d on each List. An alt uses its main's spots."], g.settings.topN or 5)
				.. (E.TeamOf(g, r.set) and " " .. string.format(L["To put them on %s too, click their name on the Lists."], E.TeamOf(g, r.set).name) or ""))
			b:BoxEnd()
		end
	end
	-- your own group's comings and goings: not for a Raid you're not in
	if not outside then
		for _, lft in pairs(Raid.left) do b:Dim(string.format(L["%s left the group at %s."], lft.name, ns.Clock(lft.t))) end
	end
	local rows = {}
	for pid in pairs(set and set.members or {}) do
		if not (ns.you.hideOther and other[pid]) and not (offTeam[pid] and not M.filter.everyone[r.set]) then rows[#rows + 1] = pid end
	end
	table.sort(rows, function(x, y) return E.PlayerName(g, x) < E.PlayerName(g, y) end)
	local me = E.PlayerOfChar(g, ns.Me())
	local cur = ns.CurWeek()
	b:BoxStart("card", { padX = 1, padY = 1, gap = 10, fill = T.row })
	b:Header({ { L["Player"], 10, 200 }, { L["Status"], -70, 60, "RIGHT" } }, { h = 28 })
	local first = true
	for _, pid in ipairs(rows) do
		local st = r.status[pid] or "A"
		-- where they are says where they are in your group: not for a Raid you're not in
		local where = not outside and inGroup(g, pid, group) or nil
		local o = other[pid]
		local lines = {}
		if o and o.set ~= r.set then
			local oset = g.listSets[o.set]
			lines[#lines + 1] = string.format(L["In %s's %s group tonight"], o.lm, oset and oset.name or "?")
		elseif o then lines[#lines + 1] = string.format(L["In %s's group tonight"], o.lm)
		elseif type(where) == "table" then lines[#lines + 1] = string.format(L["In the raid group on %s"], UI.ClassName(where.name, where.class))
		-- decision 139: Present in the group and Absent outside it go without saying; the other way round shows, in amber
		elseif where then if st ~= "P" then lines[#lines + 1] = UI.Color(L["In the raid group"], T.amber) end
		elseif st == "P" and not outside then lines[#lines + 1] = UI.Color(L["Not in the raid group"], T.amber) end
		local mark = cf[pid]
		if mark and mark[1] == "none" then lines[#lines + 1] = UI.Color(L["No CrownFall"], T.amber)
		elseif mark then lines[#lines + 1] = UI.Color(string.format(L["CrownFall %s, older than %s"], mark[2], mark[3]), T.amber) end
		-- under the name: alts, then missed weeks (decisions 74 and 88)
		local pl = g.players[pid]
		local alts = {}
		for key, c in pairs(pl and pl.chars or {}) do if key ~= pl.main then alts[#alts + 1] = UI.ClassName(c.name, c.class) end end
		table.sort(alts)
		if #alts > 0 then lines[#lines + 1] = (#alts == 1 and L["Alt:"] or L["Alts:"]) .. " " .. table.concat(alts, ", ") end
		if E.OffTeam(g, r.set, pid) and not (pl and pl.guest) then lines[#lines + 1] = string.format(L["Not on %s"], team.name) end
		local missed, flagged = E.Missed(g, r.set, pid, cur)
		if missed > 0 then
			local text = missed == 1 and L["Missed last week"] or string.format(L["Missed %d weeks in a row"], missed)
			lines[#lines + 1] = flagged and UI.Color(text, T.red) or text
		end
		local row = b:Custom("arow", M.MakeAttRow, #lines == 0 and 36 or (30 + 16 * #lines))
		row:Fill(g, r, pid, cname(g, pid) .. (pid == me and ("  " .. UI.Color(L["You"], T.gold)) or ""), lines, st, o, lm, locked, #alts > 0)
		row.sep:SetShown(not first)
		first = false
	end
	b:BoxEnd()
	if lm then
		b:Dim(L["Missed weeks are counted at the weekly reset. Anyone who misses every Raid in a week, in either group, gets a missed week. Guests never do."])
		b:Button(L["Add someone..."], function() M.AddSomeone(g, r) end, { disabled = locked, tip = L["Find or add someone who isn't in the raid group, like a Waitlist Player or someone on their way. Anyone in the raid group is already at the top."] })
	end
end

-- A row on Attendance: the name and where they are, then Present, Waitlist and Absent (or Other group)
local SEG_ON = {
	P = { fill = T.segP, edge = hex2("2f8a57"), text = T.segPText },
	W = { fill = T.segW, edge = hex2("8a6a1f"), text = T.segWText },
	A = { fill = T.segA, edge = T.btnEdge, text = T.white },
}
function M.MakeAttRow(parent)
	local f = CreateFrame("Frame", nil, parent)
	f.sep = f:CreateTexture(nil, "BORDER")
	f.sep:SetColorTexture(T.sep[1], T.sep[2], T.sep[3], 1)
	f.sep:SetHeight(1)
	f.sep:SetPoint("TOPLEFT", 0, 0)
	f.sep:SetPoint("TOPRIGHT", 0, 0)
	f.name = UI.Text(f, "bold")
	f.name:SetPoint("TOPLEFT", 10, -8)
	f.name:SetWordWrap(false)
	f.sub = UI.Text(f, "small")
	f.sub:SetPoint("TOPLEFT", f.name, "BOTTOMLEFT", 0, -3)
	f.sub:SetSpacing(3)
	f.chars = UI.Button(f, L["Characters"], 70, 16, nil, "link")
	f.chars:GetFontString():SetFontObject(UI.F.small)
	f.seg = {}
	for i, s in ipairs({ "P", "W", "A" }) do
		local x = UI.Button(f, C.STATUS[s], 64, 30, nil, "seg")
		x.key = s
		f.seg[i] = x
	end
	f.other = UI.Tag(f)
	f.other:SetPoint("RIGHT", -10, 0)
	f.solo = UI.Tag(f)
	f.solo:SetPoint("RIGHT", -10, 0)
	function f:Fill(g, r, pid, name, lines, st, o, lm, locked, hasAlts)
		self.name:SetText(name)
		self.name:ClearAllPoints()
		self.name:SetPoint("TOPLEFT", 10, #lines == 0 and -11 or -8)
		self.sub:SetText(table.concat(lines, "\n"))
		self.sub:SetWidth(math.max(60, self:GetWidth() - 260))
		self.other:Hide(); self.solo:Hide()
		for _, x in ipairs(self.seg) do x:Hide() end
		self.chars:Hide()
		if o then
			self.other:Set(L["Other group"], "O")
			self.other:Show()
		elseif lm then
			local right = -10
			for i = 3, 1, -1 do
				local x = self.seg[i]
				x:ClearAllPoints()
				x:SetPoint("RIGHT", self, "RIGHT", right, 0)
				right = right - 63
				local on = x.key == st
				UI.SetStyle(x, "seg", on and SEG_ON[x.key] or nil)
				x:SetFontString(x:GetFontString())
				x:GetFontString():SetFontObject(on and UI.F.smallBold or UI.F.small)
				UI.Paint(x)
				x:SetScript("OnClick", function() if x.key ~= st then act("SetStatus", r.id, { [pid] = x.key }) end end)
				x:SetEnabled(not locked)
				UI.Tip(x, nil, x.key == "A" and string.format(L["%s stays put on the Lists and can't win until they're marked again."], E.PlayerName(g, pid)) or nil)
				x:Show()
			end
			self.chars:SetScript("OnClick", function() M.Characters(g, pid) end)
			self.chars:SetEnabled(not locked)
			UI.Tip(self.chars, L["Characters"], L["The main and each alt, with Make main and Unlink."])
			UI.FitButton(self.chars, 20)
			self.chars:ClearAllPoints()
			self.chars:SetPoint("LEFT", self.name, "RIGHT", 10, 0)
			self.chars:SetShown(hasAlts and true or false)
		else
			self.solo:Set(C.STATUS[st], st)
			self.solo:Show()
		end
	end
	return f
end

-- ---------------------------------------------------------------- the Log (decisions 43, 44, 63, 90, 91)

local KINDS = {
	awards = { award = true, ["award-no-suicide"] = true, ["bids-reset"] = true, move = true },
	loot = { loot = true, ["nothing-to-bid"] = true },
	attendance = { attendance = true, ["roll-in"] = true, remove = true, ["guest-removed"] = true, link = true, unlink = true,
		["main-swap"] = true, note = true, ["guest-joined-guild"] = true },
	raids = { ["raid-start"] = true, ["raid-end"] = true, ["raid-take-over"] = true },
	settings = { setting = true, ["lc-mark"] = true, ["loot-rule"] = true, ["create-set"] = true, ["copy-set"] = true, ["create-list"] = true, rename = true,
		["change-raid"] = true, ["delete-list"] = true, ["restore-list"] = true, ["delete-set"] = true, ["restore-set"] = true, shuffle = true, import = true, ["take-copy"] = true,
		["raid-team"] = true, ["raid-team-deleted"] = true, ["raid-team-assigned"] = true },
}
local KIND_NAMES = { { "all", L["Everything"] }, { "awards", L["Awards"] }, { "loot", L["Loot"] }, { "attendance", L["Attendance and characters"] },
	{ "raids", L["Raid starts and ends"] }, { "settings", L["Settings and List Sets"] } }

-- The Players an entry involves
local function involves(g, e)
	local s = {}
	local function add(p) if type(p) == "string" and g.players[p] then s[p] = true end end
	add(e.to); add(e.pid)
	if e.p then add(e.p.id) end
	if type(e.st) == "table" then for pid in pairs(e.st) do add(pid) end end
	for _, pid in ipairs(e.bidders or {}) do add(pid) end
	for _, c in pairs(e.ch or {}) do
		for _, pid in ipairs(c.a or {}) do add(pid) end
		for _, pid in ipairs(c.b or {}) do add(pid) end
	end
	for _, a in ipairs(e.answers or e.cleared or {}) do add(a.p) end
	-- put on a raid team, or taken off one (decision 220)
	for _, m in ipairs(e.add or {}) do add(type(m) == "table" and g.charIndex[E.Key(m.name) or ""]) end
	for _, n in ipairs(e.del or {}) do add(g.charIndex[E.Key(n) or ""]) end
	return s
end

local function kindOf(g, e)
	if e.k == "undo" then
		local t = g.byId[e.undoes]
		return t and t.k or e.of
	end
	return e.k
end

function M.LogFilterOn()
	local f = M.log
	return (f.just and 1 or 0) + (f.mine and 1 or 0) + (f.kind ~= "all" and 1 or 0) + (f.list and 1 or 0) + (f.hideUndone and 1 or 0)
		+ (f.every and 1 or 0) + (f.marked and 1 or 0)
end

-- What the Log works out from every entry (its nights, each entry's night, each entry's words), kept until the Log
-- changes: at a few years' data, working it out on each redraw and each letter typed into Find took seconds (the
-- scale profiling)
local logCache = {}
local function logFacts(g, off)
	local last = g.log[#g.log]
	local c = logCache
	if c.g ~= g or c.n ~= #g.log or c.last ~= (last and last.id) or c.off ~= off or c.first ~= (g.log[1] and g.log[1].id) then
		c = { g = g, n = #g.log, last = last and last.id, first = g.log[1] and g.log[1].id, off = off, night = {}, words = {} }
		for i, e in ipairs(g.log) do c.night[i] = C.NightKey(e.t, off) end
		c.nights = C.Nights(g, off)
		logCache = c
	end
	return c
end
local function wordsOf(g, e)
	local c = logCache
	local w = c.g == g and c.words[e.id]
	if not w then
		w = (C.Describe(g, e) .. " " .. (e.rec or "")):lower()
		-- decision 182: a Need from someone not on the Lists is found by the name it kept
		for _, a in ipairs(type(e.answers or e.cleared) == "table" and (e.answers or e.cleared) or {}) do
			if type(a) == "table" and type(a.p) == "string" and not g.players[a.p] then w = w .. " " .. a.p:lower() end
		end
		if c.g == g then c.words[e.id] = w end
	end
	return w
end
M.LogFacts = logFacts

-- Every Log filter back off, Find's words too: the menu's Clear filters and the chips' (decision 131)
function M.ClearLogFilters()
	local f = M.log
	f.just, f.mine, f.kind, f.list, f.hideUndone, f.find, f.every, f.marked = false, false, "all", nil, false, "", false, false
	M.Dirty()
end
local function logFiltered(f)
	return f.just or f.mine or f.kind ~= "all" or f.list ~= nil or f.hideUndone or f.every or f.marked or (f.find or "") ~= ""
end
-- Decision 131 (Shweep, 8 Dec: "filter dropdown could use a cleanup"): the on-or-off choices under Show at the top, then
-- the pick-one groups with round dots, and Clear filters once anything is on
local LOG_MENU_TALL = 520
function M.LogMenu(anchor)
	UI.LiveMenu(anchor, function()
		local g = G()
		local f = M.log
		local items = {
			{ title = true, text = L["Show"] },
			{ text = L["Just me"], checked = f.just, keep = true, fn = function(on) f.just = on; M.Dirty() end },
			{ text = L["Only my groups"], checked = f.mine, keep = true, fn = function(on) f.mine = on; M.Dirty() end },
			{ text = L["Every night"], checked = f.every, keep = true, fn = function(on) f.every = on; M.Dirty() end,
				tip = L["Show what matches from every night, newest first, in place of one night at a time."] },
			{ text = L["Hide undone entries"], checked = f.hideUndone, keep = true, fn = function(on) f.hideUndone = on; M.Dirty() end },
			-- decision 168
			{ text = L["Worth a look"], checked = f.marked, keep = true, fn = function(on) f.marked = on; M.Dirty() end,
				tip = L["Show only entries that CrownFall marked as unusual."] },
			{ title = true, text = L["Kind of entry"] },
		}
		for _, k in ipairs(KIND_NAMES) do
			items[#items + 1] = { text = k[2], checked = f.kind == k[1], radio = true, keep = true, fn = function() f.kind = k[1]; M.Dirty() end }
		end
		items[#items + 1] = { title = true, text = L["List"] }
		items[#items + 1] = { text = L["Every List"], checked = f.list == nil, radio = true, keep = true, fn = function() f.list = nil; M.Dirty() end }
		local names, seen = {}, {}
		for _, l in pairs(g and g.lists or {}) do if not seen[l.name] then seen[l.name] = true; names[#names + 1] = l.name end end
		table.sort(names)
		for _, n in ipairs(names) do
			items[#items + 1] = { text = n, checked = f.list == n, radio = true, keep = true, fn = function() f.list = n; M.Dirty() end }
		end
		if logFiltered(f) then items[#items + 1] = { text = L["Clear filters"], fn = M.ClearLogFilters } end
		return items
	-- a tad taller than other menus, so it doesn't scroll with the usual Lists, Clear filters and one more List
	-- included (decision 148; Shweep, 9 Dec: "can filter drop down be just a tad taller so it doesn't need to scroll");
	-- 520 since Worth a look joined Show (decision 168)
	end, 240, { maxH = LOG_MENU_TALL, fight = true })
end

-- Decision 182 (Shweep, 9 Dec: "log should have a record of all needs and what position they were when they needed so
-- people can look back at an award and see what happened there"; then "link is fine"): under an Award, a link with how
-- many said Need opens who did, in Position order, each with where they stood just before it, whether they were
-- Present, and whether they won; then who passed and who didn't answer. An entry marked Worth a look starts open.
M.needsOpen = {}
local NEED_ST = { P = { "Present", "P" }, W = { "Waitlist", "W" } }
function M.LogNeeds(b, g, e, startOpen)
	if not (e.k == "award" or e.k == "award-no-suicide" or e.k == "bids-reset") then return end
	local nd = E.Needs(g, e.id)
	local answers = e.answers or e.cleared
	local others = type(answers) == "table" and #answers > 0
	if not (nd and #nd.rows > 0) and not others then return end
	local open = M.needsOpen[e.id]
	if open == nil then open = startOpen and true or false end
	local n = nd and #nd.rows or 0
	local label = open and L["Hide the answers"] or n == 0 and L["Nobody said Need"]
		or string.format(e.k == "bids-reset" and not e.list and L["%d said Need before the reset"] or L["%d said Need"], n)
	b:Button(label, function() M.needsOpen[e.id] = not open; M.Dirty() end, { style = "link", h = 18 })
	if not open then return end
	local lc = e.item and E.IsLC(g, e.item)
	for _, row in ipairs(nd and nd.rows or {}) do
		b:Row(20)
		if nd.list then b:Text(row.pos and C.Ordinal(row.pos) or "", { color = T.dim, width = 30, justify = "RIGHT", font = "small" }) end
		local name = row.pid and g.players[row.pid] and E.PlayerName(g, row.pid) or E.Display(row.name) or "?"
		b:Text(name, { font = "small" })
		local st = NEED_ST[row.st or ""]
		b:Tag(st and L[st[1]] or L["Absent"], st and st[2] or "A", { gap = 6 })
		if e.k == "award" and row.pid and row.pid == e.to then b:Tag(L["Won"], "green", { gap = 6 })
		elseif not st and e.k == "award" then b:Text(L["Absent, so they couldn't win"], { font = "small", color = T.dim, gap = 6 })
		elseif e.k == "award" and st and not lc and row.pos and e.from and row.pos < e.from then
			b:Text(L["Higher, passed over"], { font = "small", color = T.amber, gap = 6 })
		end
		b:EndRow()
		local extra = {}
		if row.rep then extra[#extra + 1] = string.format(L["Would replace %s"], row.rname or Raid.ReplacedNames(row.rep)) end
		if row.chat then extra[#extra + 1] = L["Said Need in raid chat"] end
		if #extra > 0 then
			local base = b.extra or 0
			b:Indent(base + (nd.list and 38 or 0))
			b:Dim(table.concat(extra, ". ") .. ".", { after = 2 })
			b:Indent(base)
		end
	end
	if not others then return end
	local passed, auto, nocf, none = {}, {}, {}, {}
	for _, a in ipairs(answers) do
		local nm = type(a.p) == "string" and g.players[a.p] and E.PlayerName(g, a.p) or E.Display(tostring(a.p or "?"))
		if a.a == "P" then passed[#passed + 1] = a.changed and (nm .. " " .. UI.Color(L["(changed from Need)"], T.dim)) or nm
		elseif a.a == "auto" then auto[#auto + 1] = nm .. " " .. UI.Color("(" .. (M.Reason(a.why) or "?") .. ")", T.dim)
		elseif a.a == "nocf" then nocf[#nocf + 1] = nm
		elseif a.a == "none" then none[#none + 1] = nm end
	end
	local function line(key, label, names)
		if #names == 0 then return end
		table.sort(names)
		local k = e.id .. key
		local text, more = UI.Shorten(names, M.moreOpen and M.moreOpen[k])
		b:Text(UI.Color(label .. ": ", T.dim) .. text, { font = "small", after = 2 })
		if more > 0 then
			b:Button(string.format(L["+%d more"], more), function() M.moreOpen = M.moreOpen or {}; M.moreOpen[k] = true; M.Dirty() end, { style = "link", h = 18 })
		end
	end
	line("p", L["Passed"], passed)
	line("a", L["Passed automatically"], auto)
	line("c", L["No CrownFall"], nocf)
	line("n", L["Didn't answer"], none)
end

-- Does an entry pass the Log's Find and Filter?
function M.LogMatch(g, e, ctx)
	local f = M.log
	if f.hideUndone and (g.undone[e.id] or e.k == "undo") then return false end
	if f.marked and not E.Marks(g, e.id) then return false end
	if f.kind ~= "all" and not KINDS[f.kind][kindOf(g, e)] then return false end
	if f.list then
		local k = kindOf(g, e)
		local listName = e.list and g.lists[e.list] and g.lists[e.list].name
		if k == "loot" then
			local any = false
			local r = e.raid and g.raids[e.raid]
			for _, it in ipairs(e.items or {}) do
				local lid = r and E.UsualList(g, r.set, it)
				if (lid and g.lists[lid].name or E.UsualListName(g, it)) == f.list then any = true end
			end
			if not any then return false end
		elseif k == "link" and e.k == "link" and E.TookSpots(e) then
			-- a link that took spots shows under each List it took them from (decision 219)
			local any = false
			for lid in pairs(e.ch) do if g.lists[lid] and g.lists[lid].name == f.list then any = true end end
			if not any then return false end
		elseif k ~= "roll-in" and listName ~= f.list then return false end
	end
	if f.just then
		if E.Key(e.rec) ~= E.Key(ns.Me()) and not (ctx.me and involves(g, e)[ctx.me]) then return false end
	end
	if f.mine and e.raid then
		if not ctx.myRaids[e.raid] then return false end
	end
	if ctx.find then
		local words = wordsOf(g, e)
		if not words:find(ctx.find, 1, true) then
			local hit = false
			for pid in pairs(involves(g, e)) do if ctx.findPids[pid] then hit = true end end
			if not hit then return false end
		end
	end
	return true
end

function M.ShowEntry(id)
	local g = G()
	local e = g and g.byId[id]
	if not e then return end
	M.log.night = C.NightKey(e.t, ns.RealmOffset())
	M.log.find = ""
	M.log.highlight = id
	M.Open("log")
end

-- Decision 48: entries waiting for an officer, and changes that crossed
M.CHECK_SHOWN = 8
function M.SyncNotices(b, g)
	if not officer() then return end
	-- an erase or a trim that reached this copy, and no officers' copies have settled: on its own, with who signed it and
	-- whom this copy doesn't know as an officer (decision 197)
	for _, x in ipairs(Sync.StartsToCheck()) do
		local e, trim, names = x.e, x.e.mode == "keep", {}
		for _, s in ipairs(E.StartSigners(e)) do names[#names + 1] = s.rec end
		b:Text(trim and L["A trim of the Log needs an officer's okay"] or L["An erase of all Lists and history needs an officer's okay"], { color = CO.amber })
		b:Text(string.format(L["It's from %s, signed off by %s. %s's CrownFall sent it to you."], ns.Day(e.t) .. " " .. ns.Clock(e.t), C.AndList(names), x.from or "?"))
		if #x.unknown > 0 then
			b:Text(string.format(L["You have no record of %s being an officer. If nobody else does either, it's fake, so skip it."], C.AndList(x.unknown)), { color = CO.amber })
		end
		b:Dim(trim and L["If your guild really trimmed the Log, this goes through automatically once officers who have it are online. Accepting it trims your Log now."]
			or L["If your guild really erased everything, this goes through automatically once officers who have it are online. Accepting it erases your Lists and Log now, so check with your guild master first if you're not sure."])
		b:Row()
		b:Button(trim and L["Accept the trim"] or L["Accept the erase"], function()
			D.Confirm(trim and L["Trim your Log?"] or L["Erase your Lists and Log?"],
				trim and string.format(L["Your Log will start from the trim on %s, with the Lists as they were then."], ns.Day(e.t))
					or string.format(L["This deletes every List, Position and Log entry you have from before %s, and you can't undo it. If you're not sure, copy a backup first in Settings, under Export."], ns.Day(e.t)),
				trim and L["Trim my Log"] or L["Erase my Lists and Log"], function() Sync.Confirm(true, { [e.id] = true }); M.Dirty() end, L["Not now"])
		end, { disabled = fight(), why = L["Not while in combat."] })
		b:Button(L["Skip it"], function() Sync.Confirm(false, { [e.id] = true }); M.Dirty() end, { disabled = fight(), why = L["Not while in combat."] })
		b:EndRow()
		b:Rule()
	end
	local wait = Sync.Unverified()
	if #wait > 0 then
		b:Text(#wait == 1 and L["1 entry needs an officer to confirm it"] or string.format(L["%d entries need an officer to confirm them"], #wait), { color = CO.amber })
		b:Dim(L["Someone else's CrownFall sent these. Each one is added to the Log once an officer who has it is online. You can also check who recorded what, then accept or skip them yourself."])
		-- the buttons are for the ones on screen, never for one nobody has read (decision 197)
		local shown = {}
		for i, x in ipairs(wait) do
			if i > M.CHECK_SHOWN then break end
			shown[x.e.id] = true
			b:Text(string.format(L["%s, recorded by %s: %s"], ns.Day(x.e.t) .. " " .. ns.Clock(x.e.t), x.e.rec or "?", C.Describe(g, x.e)))
		end
		if #wait > M.CHECK_SHOWN then
			b:Dim(string.format(L["%d more to check after these."], #wait - M.CHECK_SHOWN))
		end
		b:Row()
		b:Button(L["Accept them"], function() Sync.Confirm(true, shown); M.Dirty() end, { disabled = fight(), why = L["Not while in combat."] })
		b:Button(L["Skip them"], function() Sync.Confirm(false, shown); M.Dirty() end, { disabled = fight(), why = L["Not while in combat."],
			tip = L["They won't be added to your Log, unless another officer has them."] })
		b:EndRow()
		b:Rule()
	end
	local forks = Sync.Forks()
	if #forks > 0 then
		b:Text(L["Two changes moved the same Players at once"], { color = CO.amber })
		for _, c in ipairs(forks) do
			local a, e2 = g.byId[c.a], g.byId[c.b]
			b:Text(string.format(L["%s (by %s) and %s (by %s)"], C.Describe(g, a), a.rec or "?", C.Describe(g, e2), e2.rec or "?"))
		end
		b:Dim(L["Everyone's Lists still match. Check the result, and undo one if it's wrong."])
		b:Button(L["Got it"], function() Sync.SeenForks(); M.Dirty() end)
		b:Rule()
	end
end

-- Just me (decisions 44 and 63): where you stood before and after a night, replayed from the Log
-- The two copies for the night in view are kept, and dropped once the Log, the night or the guild changes (self-audit C17)
local posCache = {}
local function positionsAt(g, off, nightKey, through)
	if posCache.g ~= g or posCache.n ~= #g.log or posCache.night ~= nightKey or posCache.off ~= off then
		posCache = { g = g, n = #g.log, night = nightKey, off = off }
	end
	local ck = through and "after" or "before"
	if posCache[ck] then return posCache[ck] end
	local copy = E.NewGuild()
	copy.anchor = g.anchor
	for _, e in ipairs(g.log) do
		local k = C.NightKey(e.t, off)
		if k < nightKey or (through and k == nightKey) then copy.log[#copy.log + 1] = E.Copy(e) end
	end
	E.Rebuild(copy)
	posCache[ck] = copy
	return copy
end

function M.JustMeNight(b, g, off, nightKey, shownN, tonight)
	local me = E.PlayerOfChar(g, ns.Me())
	if not me then return end
	local raidsThatNight, mine = {}, nil
	for _, r in pairs(g.raids) do
		local set = g.listSets[r.set]
		if C.NightKey(r.start, off) == nightKey and set and set.members[me] then
			raidsThatNight[#raidsThatNight + 1] = r
			if r.ever[me] and (r.ever[me] == "P" or r.ever[me] == "W") then mine = r end
		end
	end
	local missed = #raidsThatNight > 0 and not mine
	if mine then
		b:Text(E.Key(mine.lm) == E.Key(ns.Me()) and L["You raided with your group."] or string.format(L["You raided with %s's group."], mine.lm), { color = CO.green })
	elseif missed then
		b:Text(L["You missed this night."], { color = CO.amber })
	end
	-- Positions before and after the night, on each List of the sets raided
	local before, after = positionsAt(g, off, nightKey, false), positionsAt(g, off, nightKey, true)
	for _, r in ipairs(raidsThatNight) do
		for _, l in ipairs(E.SetLists(g, r.set)) do
			local lb, la = before.lists[l.id], after.lists[l.id]
			local pb, pa = lb and E.IndexOf(lb.order, me), la and E.IndexOf(la.order, me)
			if pb or pa then
				b:Dim(string.format(L["%s List: %s before this night, %s after."], l.name, pb and C.Ordinal(pb) or "-", pa and C.Ordinal(pa) or "-"))
			end
		end
		break
	end
	if shownN == 0 then
		if not missed then b:Text(tonight and L["You haven't bid on anything tonight."] or L["You didn't bid on anything this night."]) end
		b:Button(L["Show the whole night"], function() M.log.just = false; M.Dirty() end, { h = 24 })
	end
	b:Gap(4)
end

-- A time in the Log: hovering shows the date and the other clock (decision 43)
local function logTime(b, e, width, withDay)
	local t = b:HoverText((withDay and (ns.Day(e.t) .. " ") or "") .. ns.Clock(e.t), ns.Day(e.t), ns.ClockOther(e.t), { color = CO.dim, width = width })
	return t
end

M.LOG_PAGE = 100
function M.Log(b, g)
	local off = ns.RealmOffset()
	local facts = logFacts(g, off)
	local nights = facts.nights
	local kind, hours = ns.ClockKind()
	local clock = string.format(L["Times follow your game clock, set to %s and %d-hour. Hover one for its date and %s."], kind == "local" and L["local time"] or L["realm time"], hours,
		kind == "local" and L["realm time"] or L["your local time"])
	-- decision 139: what the Log is, in the (i) beside Find
	local about = canAct() and (L["Every change from both groups, one night at a time. You can undo tonight's entries from your group, unless something later moved the same Players."] .. " " .. clock)
		or (L["Everything both groups did, one night at a time."] .. " " .. L["Read-only."] .. " " .. clock)
	M.SyncNotices(b, g)
	if #nights == 0 then M.pinH = 0; b:Text(L["Nothing in the Log yet. Every change is kept here, newest first."]); return end
	local f = M.log
	local idx = 1
	for i, n in ipairs(nights) do if n.key == f.night then idx = i end end
	f.night = nights[idx].key
	local find = f.find and f.find:match("^%s*(.-)%s*$"):lower() or ""
	-- Find, or Every night in the Filter, looks through every night (decision 115)
	local span = find ~= "" or f.every
	-- a page at a time, from the newest; a new Find, Filter or night starts at the first page again
	local sig = table.concat({ find, tostring(f.every), tostring(f.just), tostring(f.mine), f.kind, tostring(f.list), tostring(f.hideUndone), tostring(f.marked), span and "" or f.night }, "|")
	if f.sig ~= sig then f.sig, f.limit = sig, M.LOG_PAGE end
	-- the night: a band with the arrows to step back and forth
	b:BoxStart("head", { fill = T.night, edge = T.night, padY = 4, padX = 6 })
	b:Row(28)
	b:Button("<", function() if nights[idx + 1] then f.night = nights[idx + 1].key; M.Dirty() end end,
		{ w = 26, h = 24, style = "bare", disabled = not nights[idx + 1] or span, tipTitle = L["An earlier night"] })
	b:Text(span and L["Every night"] or C.NightName(nights[idx].t - 21600, off), { font = "heading", color = T.gold })
	b:Button(">", function() if nights[idx - 1] then f.night = nights[idx - 1].key; M.Dirty() end end,
		{ w = 26, h = 24, style = "bare", disabled = not nights[idx - 1] or span, tipTitle = L["A later night"] })
	b:EndRow()
	b:BoxEnd()
	-- chips
	local chips = {}
	if f.just then chips[#chips + 1] = { L["Just me"], function() f.just = false end } end
	if f.mine then chips[#chips + 1] = { L["My groups"], function() f.mine = false end } end
	if f.kind ~= "all" then for _, k in ipairs(KIND_NAMES) do if k[1] == f.kind then chips[#chips + 1] = { k[2], function() f.kind = "all" end } end end end
	if f.list then chips[#chips + 1] = { f.list, function() f.list = nil end } end
	if f.hideUndone then chips[#chips + 1] = { L["Undone hidden"], function() f.hideUndone = false end } end
	if f.marked then chips[#chips + 1] = { L["Worth a look"], function() f.marked = false end } end
	if f.every then chips[#chips + 1] = { L["Every night"], function() f.every = false end } end
	-- what the filter needs
	local me = E.PlayerOfChar(g, ns.Me())
	local ctx = { me = me, myRaids = {}, find = find ~= "" and find or nil, findPids = {} }
	for rid, r in pairs(g.raids) do if me and r.ever[me] then ctx.myRaids[rid] = true end end
	if ctx.find then
		for key, pid in pairs(g.charIndex) do if key:find(find, 1, true) then ctx.findPids[pid] = true end end
	end
	local shown, shownNight, hiddenN, nightEntries, perNight = {}, {}, 0, {}, {}
	for i = #g.log, 1, -1 do
		local e = g.log[i]
		local nk = facts.night[i]
		if span or nk == f.night then
			if not span then nightEntries[#nightEntries + 1] = e end
			if M.LogMatch(g, e, ctx) then
				shown[#shown + 1], shownNight[#shown + 1] = e, nk
				perNight[nk] = (perNight[nk] or 0) + 1
			else
				hiddenN = hiddenN + 1
			end
		end
	end
	-- Find, the Filter and its chips stay put at the top while the Log scrolls under them (decision 175; Shweep, 9 Dec:
	-- "search and filter should be frozen at top of log for scrolling"). Drawn once the filter has counted what it hides;
	-- the window places the page under them after
	local top = win.pin
	top:Begin()
	top:Row(30)
	top:Edit(f.find or "", function(t) f.find = t; M.Dirty() end, { w = math.min(330, top:Avail() - 130), keep = true, id = "log find", hint = L["Find a Player or item"] })
	top:InfoTip(L["Log"], about, { gap = 8 })
	local on = M.LogFilterOn()
	top:Button(on > 0 and string.format(L["Filter (%d)"], on) or L["Filter"], function(self) M.LogMenu(self) end,
		{ h = 30, right = true, icon = UI.ICON.filter, iconSize = 13, style = "ghost" })
	top:EndRow()
	if #chips > 0 then
		top:Row(24)
		for _, c in ipairs(chips) do top:Button(c[1] .. "  " .. UI.Color("x", T.dim), function() c[2](); M.Dirty() end, { h = 24, style = "chip" }) end
		if hiddenN > 0 then top:Text(string.format(L["%d hidden"], hiddenN), { color = T.dim, font = "small" }) end
		if #chips >= 2 then top:Button(L["Clear filters"], M.ClearLogFilters, { h = 18, style = "link" }) end
		top:EndRow()
	end
	top:End()
	M.pinH = math.floor(top.content:GetHeight() + 0.5)
	local tonight = C.NightKey(ns.Now(), off) == f.night
	if f.just and not span then M.JustMeNight(b, g, off, f.night, #shown, tonight) end
	-- while Find or a Filter choice other than Just me is on, how many of the night's entries show (decision 90)
	local narrowing = ctx.find or f.mine or f.kind ~= "all" or f.list or f.hideUndone or f.marked
	if span and #shown > 0 then
		b:Dim(#shown == 1 and L["1 entry matches, from every night."] or string.format(L["%d entries match, from every night."], #shown))
	elseif narrowing then
		b:Dim(#shown == 0 and L["Nothing matches"] or string.format(L["%d of %d shown"], #shown, #nightEntries))
	end
	if #shown == 0 and not f.just then b:Dim(L["Nothing in the Log matches."]) end
	-- every night: a heading for each, with how many of its entries show
	local nightCount = {}
	if span then for _, n in ipairs(nights) do nightCount[n.key] = n.n end end
	local lastNight
	local ctxU = ns.Ctx()
	local limit = f.limit or M.LOG_PAGE
	for n, e in ipairs(shown) do
		if n > limit then break end
		local undone = g.undone[e.id]
		local desc = C.Describe(g, e)
		if E.TookSpots(e) and not undone then
			-- decision 219: the spots one officer's link took are on their own line, in amber
			local s, spots = C.LinkWords(g, e)
			desc = spots and (s .. "\n" .. UI.Color(spots, T.amber)) or s
		end
		desc = desc .. M.HeldNote(g, e)
		if undone then desc = UI.Color(desc .. " (" .. L["undone"] .. ")", CO.dim) end
		if e.id == f.highlight then desc = UI.Color("> ", CO.gold) .. desc end
		if span then
			local nk = shownNight[n]
			if nk ~= lastNight then
				lastNight = nk
				local count = perNight[nk] or 0
				b:Gap(3)
				b:BoxStart("head", { fill = T.night, edge = T.night, padY = 4, padX = 8 })
				b:Text(C.NightName(e.t - 21600, off) .. "  " .. UI.Color(string.format(L["%d of %d shown"], count, nightCount[nk] or count), T.dim), { color = T.gold, font = "section" })
				b:BoxEnd()
			end
		end
		local r = e.raid and g.raids[e.raid]
		local mineRun = Raid.Mine()
		local theirs = r and mineRun and r.lm ~= mineRun.lm
		local title = UI.Color(C.KindOf(e), theirs and T.O or T.white)
		local meta = {}
		if r and theirs then meta[#meta + 1] = string.format(L["%s's group"], r.lm) end
		b:Row(24)
		logTime(b, e, span and 110 or 64, span)
		b:Text(title .. (#meta > 0 and UI.Color("  " .. table.concat(meta, ", "), T.dim) or ""), { font = "bold" })
		b:Text(string.format(L["by %s"], e.rec or "?"), { font = "small", color = T.dim, gap = 10 })
		-- Worth a look (decision 168): the reasons on hover; dimmed with the rest of an undone entry
		local marks = E.Marks(g, e.id)
		if marks then
			b:Tag(L["Worth a look"], undone and "grey" or "amber", { gap = 10, tipTitle = L["Worth a look"],
				tip = table.concat(C.MarkWords(g, marks), "\n") .. "\n\n" .. L["It may be fine. CrownFall marks anything unusual."] })
		end
		if canAct() and E.CanBeUndone(e) and not undone and E.CanUndo(g, e.id, ctxU) then
			b:Button(L["Undo"], function() M.Undo(e.id) end, { h = 26, right = true, disabled = fight(), icon = UI.ICON.undo, iconSize = 12 })
		end
		b:EndRow()
		b:Indent((span and 110 or 64) + 8)
		b:Text(desc, { after = 2 })
		M.LogNeeds(b, g, e, marks and not undone)
		b:Indent(0)
		b:Rule({ color = T.sep })
	end
	if #shown > limit then
		local more = math.min(M.LOG_PAGE, #shown - limit)
		b:Row(28)
		b:Button(string.format(L["Show %d more"], more), function() f.limit = limit + M.LOG_PAGE; M.Dirty() end, { h = 26 })
		b:Text(string.format(L["%d of %d shown"], limit, #shown), { color = T.dim, font = "small" })
		b:EndRow()
	end
	if not span and #nightEntries > 0 then
		b:Button(L["Copy for Discord"], function()
			local list = {}
			for i = #nightEntries, 1, -1 do list[#list + 1] = nightEntries[i] end
			D.ShowText(L["Copy for Discord"], C.NightSummary(g, list, C.NightName(nights[idx].t - 21600, off)))
		end, { icon = UI.ICON.copy, iconSize = 13, tip = L["The night's Awards with Discord's time tags, so each reader sees their own time."] })
	end
end

-- ---------------------------------------------------------------- Settings (decisions 49, 56, 57, 79, 92)

-- Decision 134 (Shweep, 8 Dec: "also just playhing around with settings rergisters the change as happening even if
-- noting is confirmed to change, that doesn't feel good"): a change on Guild settings is a draft until Save changes.
-- The draft holds across the sub tabs and with the window closed, and goes at a reload. A number box's draft is what's
-- typed, a number or not; Save changes says so if it isn't one.
M.draft = {}
local function drafted(g, key)
	local v = M.draft[key]
	if v == nil then return g.settings[key] end
	return v
end
local function setDraft(g, key, val)
	-- putting it back to what's in force drops it from the draft
	if E.SameValue(val, g.settings[key]) then M.draft[key] = nil else M.draft[key] = val end
	M.Dirty()
end
-- How many changes wait to be saved. One that's in force now (another officer made the same change, or a Reset did)
-- drops out.
function M.DraftCount(g)
	if not g then return 0 end
	local n = 0
	for key, v in pairs(M.draft) do
		if E.SameValue(v, g.settings[key]) then M.draft[key] = nil else n = n + 1 end
	end
	return n
end
function M.DiscardDraft()
	for key in pairs(M.draft) do M.draft[key] = nil end
	M.Dirty()
end
-- One Log entry for each setting that really changed, in the page's order. One that can't be saved stays in the draft,
-- and the chat says why, by its name.
function M.SaveDraft(g)
	if not g then return end
	if fight() then ns.Print(M.Why("combat")); return end
	for _, key in ipairs(E.SETTING_ORDER) do
		local v = M.draft[key]
		if v ~= nil then
			local name = C.SettingWords(key, g.settings[key])
			if type(v) == "string" then
				ns.Print(string.format(L["%s: not saved. %s"], name, L["Type a number."]))
			else
				local e, why, extra = ns.Record("ChangeSetting", key, v)
				if e or why == "no-change" then M.draft[key] = nil
				else
					ns.Print(string.format(L["%s: not saved. %s"], name, M.Why(why)))
					if why == "later" and extra then M.ShowEntry(extra) end
				end
			end
		end
	end
	M.Dirty()
end
-- Guild, Loot and Player, and Export apart at the far right of the strip (decisions 109 and 110)
local SUBS = { { "guild", L["Guild"] }, { "lc", L["Loot"] }, { "you", L["Player"] } }
local SUB_RIGHT = { { "export", L["Export"] } }

-- What the Log adds to a setting change that waited for a Raid to end, and to the end that let it through (decision 57)
function M.HeldNote(g, e)
	if e.k == "setting" then
		if g.heldApplied[e.id] then return " " .. string.format(L["It waited for the Raid to end and took effect at %s."], ns.Clock(g.heldApplied[e.id])) end
		for _, x in ipairs(g.pending or {}) do if x.id == e.id then return " " .. L["It waits until no Raid is running."] end end
	elseif e.k == "raid-end" then
		local names = {}
		for id, t in pairs(g.heldApplied) do
			local x = g.byId[id]
			if t == e.t and x then
				if x.reset then names[#names + 1] = L["the reset"] else names[#names + 1] = (C.SettingWords(x.key, x.val)) end
			end
		end
		table.sort(names)
		if #names > 0 then return " " .. string.format(L["Changes that waited for it took effect: %s."], table.concat(names, ", ")) end
	end
	return ""
end

-- A change in the draft says so right under its control, and what's in force until it's saved (decision 134)
local function draftMark(b, g, key)
	if M.draft[key] == nil then return end
	local _, words = C.SettingWords(key, g.settings[key])
	b:Row(18)
	b:Tag(L["Not saved yet"], "amber")
	b:Text(string.format(L["Current setting: %s."], words), { font = "tiny", color = T.dim, width = math.max(60, b:RowRoom()) })
	b:EndRow()
end

local function lastChanged(b, g, key)
	local by = g.settingBy[key]
	local line
	-- a setting nobody has changed says nothing: a line under every setting saying so took a lot of room (decision 133)
	if by then
		line = string.format(L["Last changed by %s, %s at %s."], by.rec or "?", ns.Day(by.t), ns.Clock(by.t))
		if by.rec == ns.Me() and ns.Now() - (by.t or 0) < 600 then line = line .. " " .. L["Every officer gets the change."] end
	end
	if not line then
	elseif M.settingsShown[key] then
		b:Row(18)
		b:Tag(L["New"], "gold", { tip = L["Another officer changed this since you last looked."] })
		b:Text(line, { font = "tiny", color = T.dim, width = math.max(60, b:RowRoom()) })
		b:EndRow()
	else b:Dim(line, { font = "tiny" }) end
	-- two officers changed it at about the same time (decision 57)
	local clash = g.settingClash and g.settingClash[key]
	if clash then
		b:Text(string.format(L["%s and %s changed this at about the same time. %s's change came later, so that's the one in use. Both are in the Log."], clash.a or "?", clash.b or "?", clash.b or "?"), { font = "small", color = T.amber })
	end
	-- a change recorded before its officer's copy heard of a running Raid waits for the Raid to end (decision 57)
	for _, e in ipairs(g.pending or {}) do
		local val
		-- a held Reset names only the settings it changes (those in its was)
		if e.reset and e.vals then
			if type(e.was) ~= "table" or e.was[key] ~= nil then val = e.vals[key] end
		elseif e.key == key then val = e.val end
		if val ~= nil then
			local _, words = C.SettingWords(key, val)
			b:Text(string.format(L["%s changed this to %s. It takes effect once no Raid is running."], e.rec or "?", words), { font = "small", color = T.amber })
		end
	end
end

local function lockLine(g)
	local running = E.Running(g, ns.Now())
	if #running == 0 then return nil, false end
	if #running == 1 then
		if running[1].lm == ns.Me() then return L["Locked while your Raid is running. Change these after End Raid."], true end
		return string.format(L["Locked while %s's Raid is running. These unlock when it ends."], running[1].lm), true
	end
	local names = {}
	for _, r in ipairs(running) do names[#names + 1] = r.lm == ns.Me() and L["yours"] or (r.lm .. "'s") end
	return string.format(L["Locked while %d Raids are running: %s. These unlock once they've all ended."], #running, table.concat(names, ", ")), true
end


-- A number with a stepper: - and + change it here, and so does typing. Save changes records it, one Log entry however
-- many steps (decision 134)
local function numberLine(b, g, key, label, help, canEdit)
	local cur = g.settings[key]
	local range = E.SETTING_RANGE[key] or { 0, 99, 1 }
	local d = M.draft[key]
	local shown = tonumber(d or "") or cur or range[1]
	local function step(s)
		local now = tonumber(M.draft[key] or "") or g.settings[key] or range[1]
		setDraft(g, key, math.max(range[1], math.min(range[2], now + s * range[3])))
	end
	b:Row(30)
	b:Text(label, { font = "bold", width = math.max(120, b:Avail() - 140) })
	b:Button("+", function() step(1) end, { w = 30, h = 30, right = true, disabled = not canEdit or shown >= range[2] })
	b:Edit(d ~= nil and tostring(d) or tostring(cur or ""), function(t)
		local n = tonumber(t)
		-- an empty box is no change: what's in force shows again once the box is left
		if t == "" then setDraft(g, key, g.settings[key]) else setDraft(g, key, n and math.floor(n) or t) end
	end, { w = 46, keep = true, right = true, id = "num " .. key, disabled = not canEdit })
	b:Button("-", function() step(-1) end, { w = 30, h = 30, right = true, disabled = not canEdit or shown <= range[1] })
	b:EndRow()
	draftMark(b, g, key)
	if help then b:Dim(help) end
	lastChanged(b, g, key)
end

-- The lowest quality for the loot queue (decision 102): Uncommon, Rare or Epic, side by side
local function qualityLine(b, g, canEdit, why)
	b:Text(L["Lowest quality for the loot queue"], { font = "bold" })
	b:Row(28)
	local items = {}
	for _, q in ipairs({ 2, 3, 4 }) do items[#items + 1] = { q, C.QualityName(q) } end
	b:Seg(items, drafted(g, "minQuality"), function(q) setDraft(g, "minQuality", q) end, { h = 28, disabled = not canEdit, why = why })
	b:EndRow()
	draftMark(b, g, "minQuality")
	b:Dim(L["Loot at this quality or better joins the loot queue, from bosses and trash. Loot exceptions on the Loot tab override this."])
	lastChanged(b, g, "minQuality")
end

local function checkLine(b, g, key, label, help, canEdit)
	b:Check(label, drafted(g, key) and true or false, function(on) setDraft(g, key, on) end, { disabled = not canEdit })
	draftMark(b, g, key)
	if help then b:Dim(help) end
	lastChanged(b, g, key)
end

-- Settings' sub tabs, in the strip above the page that doesn't scroll
function M.SettingsTabs(b)
	M.sub = M.sub or ns.you.settingsTab or "guild"
	b:Row(30)
	local function pick(k)
		if M.sub ~= k then win.left.scroll:SetVerticalScroll(0) end
		M.sub = k; ns.you.settingsTab = k; M.Dirty()
	end
	local items, right = {}, {}
	for _, s in ipairs(SUBS) do items[#items + 1] = { s[1], s[2] } end
	for _, s in ipairs(SUB_RIGHT) do right[#right + 1] = { s[1], s[2] } end
	b:Seg(items, M.sub, pick, { h = 30 })
	b:Seg(right, M.sub, pick, { h = 30, right = true })
	b:EndRow()
	-- decision 134: what's in the draft, on every sub tab, so it stays in sight while the page scrolls
	local n = M.DraftCount(G())
	if n > 0 then
		b:Row(28)
		b:Button(L["Save changes"], function() M.SaveDraft(G()) end, { style = "primary", h = 26, right = true, disabled = fight(), why = fight() and L["Not while in combat."] or nil })
		b:Button(L["Discard"], M.DiscardDraft, { h = 26, right = true, tip = L["Cancels these changes. Every setting stays as it is now."] })
		-- beside the buttons it's about, not across the strip from them (Shweep, 8 Dec: "I don't like that the drafts not
		-- saved is not near the save buttons")
		b:Text(n == 1 and L["1 change to Guild settings isn't saved yet."] or string.format(L["%d changes to Guild settings aren't saved yet."], n),
			{ font = "small", color = T.amber, right = true, justify = "RIGHT" })
		b:EndRow()
	end
end

function M.Settings(b, g)
	M.sub = M.sub or ns.you.settingsTab or "guild"
	if M.sub == "guild" then M.GuildSettings(b, g)
	elseif M.sub == "lc" then M.AddSpecial(b, g); M.LCSettings(b, g); M.LootRules(b, g); M.ItemLists(b, g); M.KindSettings(b, g)
	elseif M.sub == "you" then M.YouSettings(b, g)
	else M.ExportSettings(b, g) end
end

-- Officers' copies: how each officer's CrownFall, from its last hello, compares with yours
local COPY = {
	same = { L["In sync"], "green" },
	behind = { L["Missing changes"], "amber", L["This officer syncs automatically once they're online and out of combat."],
		L["These officers sync automatically once they're online and out of combat."] },
	-- decision 197: a copy before 0.5.0 that missed an erase or a trim doesn't always catch up, so the note doesn't say so
	missed = { L["Missed an erase or trim"], "amber", L["Older versions of CrownFall can't always recover from this. Ask that officer to update."],
		L["Older versions of CrownFall can't always recover from this. Ask those officers to update."] },
	ahead = { L["Ahead of you"], "blue", L["They have changes you don't. You'll get them automatically, or press the round arrow at the bottom to sync now."] },
	differs = { L["Out of sync"], "amber", L["You each have a change the other is missing. CrownFall swaps them automatically. If two changes conflict, the Log says so."] },
}
-- the ones to keep an eye on first
local COPY_ORDER = { "missed", "behind", "differs", "ahead", "same" }
function M.Copies(b)
	-- Check again sits on the heading's line, not on a line of its own under the box (decision 133)
	b:Gap(4)
	b:Row(26)
	b:Button(L["Check again"], function()
		-- one ask in 30 seconds, shared with the footer's refresh button and /cf sync (decision 156)
		local ok, why = Sync.AskNow()
		if ok then ns.Print(L["Checking with every officer online. This updates in a few seconds."])
		elseif type(why) == "number" then ns.Print(Sync.AgainIn(why)) end
	end, { h = 24, right = true, icon = UI.ICON.refresh, iconSize = 12, disabled = fight(), tip = L["Checks again with every officer online."] })
	b:Text(L["Officer sync"], { font = "section", width = math.max(40, b:RowRoom()) })
	b:EndRow()
	b:Gap(-4)
	b:Dim(L["Shows whether each officer's CrownFall matches yours. It goes by the last time CrownFall heard from them since you logged in."])
	b:BoxStart("group", { padX = 12, padY = 8, gap = 8 })
	-- decision 180 (Shweep, 9 Dec: "need this to handle scaling better as more officers check in"): the copies come
	-- in groups by how they compare, the ones to keep an eye on first, a row each with when it was heard and the group's
	-- note once. Same as yours is one line of names. A group of more than 12 shows 10 and "+N more" (decision 167).
	-- decision 181 (Shweep, 9 Dec: "what if some of them are alts, can we stack those into their own expandables?"):
	-- an officer is one line, by their main's name, however many of their characters said hello. Their newest hello
	-- says how their copy compares, since their characters share one saved file. The alts that said hello stack in an
	-- expandable under the officer's row, each with when it was heard. Same as yours has one for its alts.
	local G = ns.Guild()
	local byKey, units = {}, {}
	for key, c in pairs(Sync.copies) do
		local pid = G and E.PlayerOfChar(G, c.name)
		local u = byKey[pid or key]
		if not u then
			u = { id = pid or key, pid = pid, chars = {} }
			byKey[pid or key], units[#units + 1] = u, u
		end
		u.chars[#u.chars + 1] = { key = key, c = c }
	end
	local groups = {}
	for _, u in ipairs(units) do
		table.sort(u.chars, function(x, y) return x.c.at > y.c.at end)
		u.lead = u.chars[1].c
		u.name = u.pid and E.PlayerName(G, u.pid) or u.lead.name
		local main = u.pid and G.players[u.pid] and G.players[u.pid].main
		u.alts = {}
		if u.pid then
			for _, x in ipairs(u.chars) do if x.key ~= main then u.alts[#u.alts + 1] = x.c end end
			table.sort(u.alts, function(x, y) return x.name < y.name end)
		end
		local k = Sync.CopyState(u.lead) or "same"
		if k == "behind" and E.BeforeStart(G, u.lead.era) and Sync.CompareVersions(Sync.peers[u.chars[1].key] or "0.0.0", "0.5.0") == -1 then k = "missed" end
		groups[k] = groups[k] or {}
		table.insert(groups[k], u)
	end
	if #units == 0 then b:Text(L["No word from other officers yet."], { font = "small", color = T.dim }) end
	M.copiesOpen, M.altsOpen = M.copiesOpen or {}, M.altsOpen or {}
	local function altsWord(n) return n == 1 and L["1 alt"] or string.format(L["%d alts"], n) end
	local function altsButton(id, n)
		local open = M.altsOpen[id]
		b:Button(open and L["Hide alts"] or altsWord(n), function() M.altsOpen[id] = not open or nil; M.Render() end,
			{ style = "link", h = 18, tip = not open and L["Their alts that have been online with CrownFall since you logged in."] or nil })
	end
	local first = true
	for _, k in ipairs(COPY_ORDER) do
		local list = groups[k]
		if list then
			table.sort(list, function(x, y) return x.name < y.name end)
			local st = COPY[k]
			if not first then b:Rule({ color = T.sep }) end
			first = false
			b:Row(22)
			b:Tag(st[1], st[2])
			b:Text(#list == 1 and L["1 officer"] or string.format(L["%d officers"], #list), { font = "small", color = T.dim })
			b:EndRow()
			local open = M.copiesOpen[k]
			local shown = list
			if not open and #list > UI.MORE_AT then shown = { unpack(list, 1, UI.MORE_SHOW) } end
			if k == "same" then
				local names = {}
				for _, u in ipairs(shown) do names[#names + 1] = u.name end
				b:Text(table.concat(names, ", "), { font = "bold" })
			else
				for _, u in ipairs(shown) do
					b:Row(20)
					b:Text(u.name, { font = "bold" })
					if #u.alts > 0 then altsButton(u.id, #u.alts) end
					b:Text(string.format(L["as of %s"], ns.Clock(u.lead.at)), { font = "tiny", color = T.dim, right = true })
					b:EndRow()
					if M.altsOpen[u.id] and #u.alts > 0 then
						b:Indent(16)
						for _, a in ipairs(u.alts) do
							b:Row(18)
							b:Text(a.name, { font = "small" })
							b:Text(string.format(L["as of %s"], ns.Clock(a.at)), { font = "tiny", color = T.dim, right = true })
							b:EndRow()
						end
						b:Indent(0)
					end
				end
			end
			-- Same as yours: +N more and its alts share a line
			local nAlts, withAlts = 0, {}
			if k == "same" then
				for _, u in ipairs(shown) do
					if #u.alts > 0 then nAlts = nAlts + #u.alts; withAlts[#withAlts + 1] = u end
				end
			end
			local more = #shown < #list or #list > UI.MORE_AT
			if more or nAlts > 0 then
				b:Row(18)
				if #shown < #list then
					b:Button(string.format(L["+%d more"], #list - #shown), function() M.copiesOpen[k] = true; M.Render() end,
						{ style = "link", h = 18 })
				elseif #list > UI.MORE_AT then
					b:Button(L["Show fewer"], function() M.copiesOpen[k] = nil; M.Render() end, { style = "link", h = 18 })
				end
				if nAlts > 0 then altsButton("same", nAlts) end
				b:EndRow()
			end
			if nAlts > 0 and M.altsOpen.same then
				b:Indent(16)
				for _, u in ipairs(withAlts) do
					local names = {}
					for _, a in ipairs(u.alts) do names[#names + 1] = a.name end
					b:Text(string.format(L["%s: %s"], u.name, table.concat(names, ", ")), { font = "small" })
				end
				b:Indent(0)
			end
			local note = #list > 1 and st[4] or st[3]
			if note then b:Dim(note) end
		end
	end
	b:BoxEnd()
end

function M.GuildSettings(b, g)
	local off = canAct()
	local can = off and not fight()
	local lockText, locked = lockLine(g)
	-- decision 139: one line at the top, the lock while a Raid runs (amber, decision 57) or who changes these; the
	-- rest in its (i); a locked group's heading carries the lock
	b:Row(18)
	if locked then b:Glyph(UI.ICON.lock, 12, T.amber) end
	b:Text(locked and lockText or (off and L["Only officers can change these."] or L["Only officers can change these, but you can see them here."]),
		{ font = "small", color = locked and T.amber or T.dim })
	b:InfoTip(L["Guild settings"], L["Every change goes in the Log, and every officer gets it. Officers and Lists, and Loot and bids, lock while a Raid is running, so each Raid keeps the same rules start to finish."])
	b:EndRow()
	local lockGlyph = locked and UI.ICON.lock or nil
	if off then M.Copies(b) end
	b:Section(L["Officers and Lists"], { glyph = lockGlyph })
	local canLocked = can and not locked
	b:BoxStart("group", { padX = 12, padY = 10, gap = 12 })
	-- who counts as an officer (decision 79): guild ranks
	b:Text(L["Who counts as an officer"], { font = "bold" })
	b:Dim(L["The checked ranks run Raids, award loot and change these settings. The guild master always counts, and once this is set, only the guild master can change it."])
	local ranks = ns.Ranks()
	local cur = {}
	for _, n in ipairs(drafted(g, "officerRanks") or {}) do cur[n] = true end
	local gmOnly = ns.myRank == 0 or not g.settingBy.officerRanks
	if #ranks == 0 then b:Dim(L["The guild's ranks show once the guild roster has loaded."]) end
	b:Row(20)
	for _, rk in ipairs(ranks) do
		local label = string.format(L["%s (%d)"], rk.name, rk.count)
		if b:RowRoom() < 140 then b:EndRow(); b:Row(20) end
		b:Check(label, rk.n == 0 or cur[rk.n] or false, function(on)
			local list = {}
			for _, x in ipairs(ranks) do
				if x.n ~= 0 and ((x.n == rk.n and on) or (x.n ~= rk.n and cur[x.n])) then list[#list + 1] = x.n end
			end
			table.insert(list, 1, 0)
			table.sort(list)
			setDraft(g, "officerRanks", list)
		end, { disabled = not canLocked or rk.n == 0 or not gmOnly, tip = rk.n == 0 and L["The guild master always counts."] or nil, gap = 18 })
	end
	b:EndRow()
	draftMark(b, g, "officerRanks")
	lastChanged(b, g, "officerRanks")
	b:Rule({ color = T.sep })
	-- decision 119: how many sign-offs, the guild master's alone to change. Decision 143 (Shweep, 8 Dec: "this also
	-- still needs a little bit better wording and the reasons need to somehow not feel as crowded", then "option 2"):
	-- 1 2 3 on the heading's line, a plainer line, and the actions in three columns with a small gold mark each
	b:Row(28)
	b:Text(L["Sign-offs needed"], { font = "bold" })
	b:Seg({ { 1, "1" }, { 2, "2" }, { 3, "3" } }, M.draft.signoffs or E.Need(g), function(n) setDraft(g, "signoffs", n) end,
		{ h = 28, right = true, disabled = not (can and ns.myRank == 0), why = not (ns.myRank == 0) and L["Only the guild master can change this."] or nil })
	b:EndRow()
	draftMark(b, g, "signoffs")
	b:Dim(L["CrownFall waits for this many officers to agree before doing any of these. The officer who asks counts as one."])
	-- each action by its name (decision 132), across the page so the list doesn't run down it (decisions 133 and 143)
	local covers = { L["Deleting a List Set"], L["Removing a Player from a List Set"], L["Importing a CrownFall string"],
		L["Resetting the guild's settings"], L["Trimming the Log"], L["Erasing all Lists and history"] }
	b:Indent(4)
	local cols = b:Avail() >= 600 and 3 or 2
	local colW = math.floor(b:Avail() / cols)
	for i = 1, #covers, cols do
		b:Row(18)
		for k = i, math.min(i + cols - 1, #covers) do
			b:Glyph(UI.WHITE, 5, T.gold, { gap = 9 })
			b:Text(covers[k], { width = colW - 26, gap = 8 })
		end
		b:EndRow()
	end
	b:Indent(0)
	b:Gap(2)
	b:Dim(L["Changing this number doesn't affect requests already waiting."])
	lastChanged(b, g, "signoffs")
	b:Rule({ color = T.sep })
	numberLine(b, g, "topN", L["New members and Guests start below the top"], L["Each new member or Guest gets a random spot below this many Players on each List."], canLocked)
	b:BoxEnd()
	b:Section(L["Loot and bids"], { glyph = lockGlyph })
	b:BoxStart("group", { padX = 12, padY = 10, gap = 12 })
	qualityLine(b, g, canLocked, locked and L["Locked while a Raid is running."] or nil)
	b:Rule({ color = T.sep })
	checkLine(b, g, "legendaryLC", L["Make legendary items LC"], L["Legendary items go to loot council: officers decide who gets them. You can make other items LC on the Loot tab."], canLocked)
	b:Rule({ color = T.sep })
	numberLine(b, g, "answerTime", L["Time to answer Need or Pass (seconds)"], L["Everyone with CrownFall gets this long to answer. The call closes early once everyone answers. From 15 to 180 seconds, in steps of 15."], canLocked)
	b:Rule({ color = T.sep })
	-- decision 140 (Shweep, 8 Dec: "maybe we at least word it a bit better?", then "choice A for first one")
	checkLine(b, g, "askArmor", L["Let raiders Need armor that isn't their type"], L["Like mail for a paladin. When it's off, CrownFall passes for them, the same as items they can't use. When it's on, they're asked, and their window says \"Not your armor type.\" in red."], canLocked)
	b:BoxEnd()
	-- a heads-up for a fight during a call (decisions 80, 157 and 158)
	b:BoxStart("notice", { gap = 12 })
	b:Text(UI.Color(L["Combat during a call?"], T.white) .. " " .. string.format(L["The countdown pauses until combat ends, and up to %d seconds more for anyone still in combat. Then it continues with at least %d seconds, and still closes once everyone answers."], Sync.HOLD_MAX, Sync.AFTER_FIGHT),
		{ font = "small", color = T.no })
	b:BoxEnd()
	b:Section(L["Missed weeks and Guests"])
	b:Dim(string.format(L["Change these any time. They take effect at the weekly reset on %s, so nothing changes tonight."], ns.Day(ns.CurWeek() + 7 * 86400)))
	b:BoxStart("group", { padX = 12, padY = 10, gap = 12 })
	checkLine(b, g, "missedOn", L["Keep track of missed weeks"], L["Anyone who misses every Raid in a week, in either group, gets a missed week. Guests never do."], can)
	b:Rule({ color = T.sep })
	numberLine(b, g, "flagAt", L["Flag someone after this many missed weeks in a row"], L["CrownFall only marks them Flagged. Any move is up to an officer."], can)
	b:Rule({ color = T.sep })
	numberLine(b, g, "guestWeeks", L["Keep an away Guest's spot for this many raid weeks"], L["Guests are pugs and anyone else from outside the guild."], can)
	b:BoxEnd()
	b:BoxStart("warn", { gap = 12 })
	b:Text(UI.Color(L["Forgot to end a Raid?"], T.white) .. " " .. L["CrownFall ends it 6 hours after the Raid's last Log entry, or at the weekly reset, and says so in the Log. An officer who leaves the raid group while it's running gets a reminder."], { font = "small", color = T.no })
	b:BoxEnd()
	if off then
		-- the confirm names each change (decision 57)
		local changes = {}
		for _, key in ipairs(E.SETTING_ORDER) do
			if not E.NOT_RESET[key] and tostring(E.DEFAULTS[key]) ~= tostring(g.settings[key]) then
				changes[#changes + 1] = "- " .. C.SettingLine(g, key, E.DEFAULTS[key], g.settings[key])
			end
		end
		M.CleanUpSection(b, g, changes, canLocked, locked)
	end
end

-- ---------------------------------------------------------------- Reset and clean up (decisions 118, 122, 114)

-- Decision 133 (Shweep, 8 Dec: "use of space is not always great, Fresh Start is a good example"): the three things
-- that can't be undone sit in one section, a row each, with its name and buttons on one line and what it does under it.
-- An open ask shows on its row: how many have signed, who, and Sign off or Withdraw.
local function signedRow(b, a, line, color)
	local names = {}
	for _, x in ipairs(a.signs) do names[#names + 1] = x.rec end
	b:Row(22)
	b:Tag(string.format(L["%d of %d sign-offs"], #a.signs, E.AskNeed(a)), "amber")
	b:Text(string.format(line, a.rec, C.AndList(names)), { font = "small", color = color or T.dim, width = b:RowRoom() })
	b:EndRow()
end
-- the row's name, with its buttons at the right: { { label, fn, disabled, why } }, rightmost last
local function actionRow(b, name, buttons, color)
	b:Row(28)
	for i = #buttons, 1, -1 do
		local x = buttons[i]
		b:Button(x[1], x[2], { h = 26, right = true, disabled = x[3], why = x[4] })
	end
	b:Text(name, { font = "bold", color = color, width = math.max(40, b:RowRoom()) })
	b:EndRow()
	b:Gap(-6)
end
-- Sign off or Withdraw on an open ask: what this officer can do on it
local function askButtons(g, a, sign, locked, lockWhy)
	if E.HasSigned(g, a, ns.Me()) then
		if E.SamePerson(g, a.rec, ns.Me()) then return { { L["Cancel request"], function() act("WithdrawAsk", a.id) end, fight() } } end
		return {}
	end
	return { { L["Sign off..."], sign, fight() or locked, locked and lockWhy or nil } }
end

function M.CleanUpSection(b, g, changes, canLocked, locked)
	b:Section(L["Reset and clean up"])
	local n = E.Need(g)
	b:Dim(n <= 1 and L["Sign-offs needed is 1, so each one happens as soon as it's confirmed."]
		or string.format(L["Each one needs %d officers to sign off, including the one who asks."], n))
	local now = ns.Now()
	local gm = ns.myRank == 0
	local starting = E.OpenStart(g, now) ~= nil
	b:BoxStart("group", { padX = 12, padY = 10, gap = 10 })
	-- Trim the Log (decision 122): the guild master asks
	local a = E.OpenAsk(g, "fresh-start", nil, now)
	local trimLock = L["You can trim the Log once no Raid is running."]
	if not a then
		actionRow(b, L["Trim the Log"], { { L["Trim the Log..."], function() M.FreshAsk() end, not gm or fight() or locked or starting,
			(not gm and L["Only the guild master can ask."]) or (locked and trimLock) or nil } })
		b:Dim(string.format(L["The Log has %s. Trimming it keeps every List, Position and Player, and makes your save file smaller."], C.Entries(#g.log)))
	else
		actionRow(b, L["Trim the Log"], askButtons(g, a, function() M.FreshSign(a) end, locked, trimLock))
		signedRow(b, a, L["%s asked to trim the Log. Signed by %s."])
	end
	b:Rule({ color = T.sep })
	-- Reset the guild's settings (decision 118): any officer asks
	a = E.OpenAsk(g, "reset-settings", nil, now)
	local resetLock = L["You can only reset the guild's settings when no Raid is running."]
	if not a then
		actionRow(b, L["Reset the guild's settings"], { { L["Reset..."], function()
			local need = E.Need(g)
			D.Confirm(L["Reset the guild's settings"], (need <= 1 and L["Reset every guild setting to default?"] or L["Ask to reset every guild setting to default?"])
				.. " " .. L["Who counts as an officer and Sign-offs needed stay as they are."] .. " "
				.. needWords(need, L["Sign-offs needed is 1, so the settings reset as soon as you confirm."]) .. "\n\n" .. table.concat(changes, "\n"),
				need <= 1 and L["Reset"] or L["Ask"], function() act("AskResetSettings") end, L["Keep them"])
		end, not canLocked or #changes == 0, #changes == 0 and L["Every guild setting is at its default."] or (locked and resetLock) or nil } })
		b:Dim(#changes == 0 and L["Every guild setting is at its default."]
			or L["Every setting on this page goes back to its default. Who counts as an officer and Sign-offs needed stay."])
	else
		local last = #a.signs + 1 >= E.AskNeed(a)
		actionRow(b, L["Reset the guild's settings"], askButtons(g, a, function() M.ResetSign(a) end, last and locked, resetLock))
		signedRow(b, a, L["%s asked to reset the guild's settings. Signed by %s."])
	end
	b:BoxEnd()
	-- Erase all Lists and history (decision 114): the guild master asks, in red
	b:BoxStart("warn", { gap = 10 })
	a = E.OpenAsk(g, "start-over", nil, now)
	local eraseLock = L["You can only erase when no Raid is running."]
	local copy = { L["Copy a backup"], function() M.CopyBackup() end }
	if not a then
		actionRow(b, L["Erase all Lists and history"], { copy, { L["Erase..."], function() M.StartOverAsk() end, not gm or fight() or locked or starting,
			(not gm and L["Only the guild master can ask."]) or (locked and eraseLock) or nil } }, T.no)
		b:Dim(L["Deletes every List Set, List, Position, Player, Raid and Log entry for everyone. The guild's settings and Loot items stay."])
	else
		local buttons = askButtons(g, a, function() M.StartOverSign(a) end, locked, eraseLock)
		table.insert(buttons, 1, copy)
		actionRow(b, L["Erase all Lists and history"], buttons, T.no)
		signedRow(b, a, L["%s asked to erase all Lists and history. Signed by %s."], T.no)
	end
	b:BoxEnd()
end
function M.ResetSign(a)
	local g = G()
	local lines = {}
	for _, key in ipairs(E.SETTING_ORDER) do
		local v = a.vals and a.vals[key]
		if g and not E.NOT_RESET[key] and v ~= nil and tostring(v) ~= tostring(g.settings[key]) then
			lines[#lines + 1] = "- " .. C.SettingLine(g, key, v, g.settings[key])
		end
	end
	local text = string.format(L["%s asked to reset every guild setting to default. Who counts as an officer and Sign-offs needed stay as they are. Once %d officers have signed off, it changes for everyone."], a.rec, E.AskNeed(a))
	if #lines > 0 then text = text .. "\n\n" .. table.concat(lines, "\n") end
	D.Confirm(L["Sign off"], text, L["Sign off"], function() act("SignAsk", a.id) end, L["Not now"])
end

-- ---------------------------------------------------------------- Erase all Lists and history (decision 114)

-- The guild master asks; Sign-offs needed officers in all, the guild master included, sign off, each typing the guild's name.
-- Settings, Loot items and Loot exceptions stay; everything else goes, on every copy.
local function guildNameTyped(t)
	local name = ns.guildName or ""
	return name ~= "" and tostring(t or ""):match("^%s*(.-)%s*$"):lower() == name:lower()
end
function M.CopyBackup()
	local g = G()
	if not g then return end
	local s, why = C.Export(g, ns.GuildKey(), ns.Me(), ns.Now())
	if not s then ns.Print(why) return end
	-- copied: the Raid's reminder is done, and archived List Sets can be offered for deleting for good (decision 121)
	local key = ns.GuildKey()
	if key and ns.db then
		ns.db.backupAt = ns.db.backupAt or {}
		ns.db.backupAt[key] = ns.Now()
	end
	M.BackupDone(ns.Now())
	D.ShowText(L["A backup string"], s, L["Press Ctrl+C to copy, or Cmd+C on a Mac. Then keep it somewhere safe outside the game, like a pinned message in your officers' Discord. To restore it later, import it. Officers need to sign off on that too."])
end
-- ---------------------------------------------------------------- Trim the Log, keeping the Lists (decision 122)

local function freshWords(n)
	local takes = n <= 1 and L["Sign-offs needed is 1, so the Log is trimmed as soon as you confirm."]
		or string.format(L["%d officers need to sign off within %d days, including the guild master."], n, E.ASK_DAYS)
	return L["Trimming the Log makes your save file smaller. Every List Set, List, Position, Player and alt stays. So do the guild's settings, the Loot lists and the last year of attendance, so missed weeks and away Guests don't change."]
		.. "\n\n" .. L["The rest of the Log is deleted for everyone, like past Awards, calls and nights. Copy a backup first and keep it somewhere safe. It has the whole Log."]
		.. "\n\n" .. takes
		.. "\n\n" .. L["Every officer needs CrownFall 0.1.0-beta8 or later. If someone is offline, their Log is trimmed the next time they sync with an officer. Changes that haven't synced yet are lost, so trim when every officer is in sync."]
end
function M.FreshAsk()
	local g = G()
	local n = g and E.Need(g) or E.SIGNOFFS
	D.Show({ title = L["Trim the Log"], width = 520, text = freshWords(n),
		buttons = {
			{ n <= 1 and L["Trim"] or L["Ask to trim"], function() act("AskFreshStart") end },
			{ L["Copy a backup first"], function() ns.After(0, M.CopyBackup) end, style = "default" },
			{ L["Cancel"], nil, focus = true },
		} })
end
function M.FreshSign(a)
	D.Show({ title = L["Sign off on trimming the Log"], width = 520,
		text = string.format(L["%s asked to trim the Log."], a.rec) .. "\n\n" .. freshWords(E.AskNeed(a)),
		buttons = {
			{ L["Sign off"], function() act("SignAsk", a.id) end },
			{ L["Copy a backup first"], function() ns.After(0, M.CopyBackup) end, style = "default" },
			{ L["Cancel"], nil, focus = true },
		} })
end
-- The tasks list's nudge, once the Log is big: Trim the Log, Keep it (until it's as big again) or Later
function M.FreshTask()
	local g = G()
	if not g then return end
	D.Show({ title = L["Trim the Log"], width = 520,
		text = string.format(L["The Log has %s. The bigger it gets, the longer logging out and reloading take."], C.Entries(#g.log)) .. "\n\n" .. freshWords(E.Need(g)),
		buttons = {
			{ L["Trim the Log..."], function() ns.After(0, M.FreshAsk) end },
			{ L["Keep it"], function() M.Keep("fresh:" .. math.floor(#g.log / E.BIG_LOG)) end, style = "default" },
			{ L["Later"], nil, focus = true },
		} })
end

local function startOverWords(n)
	local takes = n <= 1 and L["Sign-offs needed is 1, so everything is erased once you type the guild's name and confirm. Copy a backup first, and keep it somewhere safe."]
		or string.format(L["%d officers need to sign off within %d days, including the guild master. Each one types the guild's name. Copy a backup first, and keep it somewhere safe."], n, E.ASK_DAYS)
	return L["This clears CrownFall for the whole guild. It deletes every List Set, List, Position, Player, Raid, Attendance and Log entry for everyone. The guild's settings, Loot items and Loot exceptions stay."]
		.. "\n\n" .. takes
		.. "\n\n" .. L["Everyone online is erased once the last officer signs off. Anyone offline is erased the next time they sync with an officer. Old entries can't come back after that."]
end
function M.StartOverAsk()
	local g = G()
	local n = g and E.Need(g) or E.SIGNOFFS
	D.Show({ title = L["Erase all Lists and history"], width = 520, text = startOverWords(n), fields = { { string.format(L["Type %s to confirm"], ns.guildName or ""), "" } },
		buttons = {
			{ n <= 1 and L["Erase"] or L["Ask to erase"], function(_, _, values)
				if not guildNameTyped(values[1]) then ns.Print(L["Type your guild's name exactly to confirm."]); return true end
				act("AskStartOver", ns.guildName)
			end },
			{ L["Copy a backup first"], function() ns.After(0, M.CopyBackup) end, style = "default" },
			{ L["Cancel"], nil, focus = true },
		} })
end
function M.StartOverSign(a)
	D.Show({ title = L["Sign off on erasing all Lists and history"], width = 520,
		text = string.format(L["%s asked to erase all Lists and history."], a.rec) .. "\n\n" .. startOverWords(E.AskNeed(a)),
		fields = { { string.format(L["Type %s to confirm"], ns.guildName or ""), "" } },
		buttons = {
			{ L["Sign off"], function(_, _, values)
				if not guildNameTyped(values[1]) then ns.Print(L["Type your guild's name exactly to confirm."]); return true end
				act("SignAsk", a.id)
			end },
			{ L["Copy a backup first"], function() ns.After(0, M.CopyBackup) end, style = "default" },
			{ L["Cancel"], nil, focus = true },
		} })
end

-- Mark or unmark an item LC, unless its call or its reset bids hold it as it is (decisions 57 and 77)
function M.MarkLC(item, on)
	local g = G()
	local why = g and M.FixedLC(g)[tostring(item.id)]
	if why == "reset" then ns.Print(RESET_LC); return nil end
	return act("MarkLC", item, on, why == "call")
end

-- Decision 139: one box for an item at the top of Loot, then what it's for: LC, Always include or Always skip. A
-- dragged item fills the box; the buttons say what happens to it.
function M.AddSpecial(b, g)
	if not canAct() then return end
	M.itemText = M.itemText or ""
	local function with(fn)
		local it = Raid.Item(M.itemText)
		if not it then ns.Print(M.Why("unknown-item")); return end
		if fn({ id = it.id, link = it.link, name = it.name }) then M.itemText = "" end
	end
	b:Section(L["Add an item"])
	b:Row(28)
	b:Edit(M.itemText, function(t) M.itemText = t end, { w = 250, keep = true, id = "special item", disabled = fight(),
		hint = L["Drag an item here, or type its ID or link"], onDrag = function()
			local kind, id, link = GetCursorInfo()
			if kind == "item" then ClearCursor(); M.itemText = link or tostring(id); M.Dirty() end
		end })
	b:Button(L["Make it LC"], function() with(function(it) return M.MarkLC(it, true) end) end, { h = 26, disabled = fight() })
	b:Button(L["Always include"], function() with(function(it) return M.SetLootRule(it, "always") end) end, { h = 26, disabled = fight() })
	b:Button(L["Always skip"], function() with(function(it) return M.SetLootRule(it, "never") end) end, { h = 26, disabled = fight() })
	-- decision 210: its own List, picked from the guild's
	b:Button(L["Send to a List"], function(self)
		if not Raid.Item(M.itemText) then ns.Print(M.Why("unknown-item")); return end
		M.ItemListMenu(self, g, Raid.Item(M.itemText), function(list) with(function(it) return M.SetItemList(it, list) end) end)
	end, { h = 26, disabled = fight(), icon = UI.ICON.down, iconSize = 10 })
	b:EndRow()
end

-- The names of the guild's Lists, each once, for a menu
local function listNames(g)
	local names, seen = {}, {}
	for _, set in ipairs(E.SetsInOrder(g, false)) do
		for _, l in ipairs(E.SetLists(g, set.id)) do
			if not seen[l.name:lower()] then seen[l.name:lower()] = true; names[#names + 1] = l.name end
		end
	end
	table.sort(names)
	return names
end

-- An item's own List (decision 210; asked for on GitHub, issue 8): list nil, and it goes by its kind again
function M.SetItemList(item, list)
	local e = act("SetItemList", item, list)
	if e then ns.Print(C.Describe(G(), e)) end
	return e
end
function M.ItemListMenu(anchor, g, item, pick)
	local now = E.NameNow(g, g.settings.usual[tostring(item.id)])
	local items = { { title = true, text = C.ItemName(item) } }
	for _, n in ipairs(listNames(g)) do
		local isNow = type(now) == "string" and now:lower() == n:lower()
		items[#items + 1] = { text = n, checked = isNow, radio = true, fn = function() if not isNow then pick(n) end end }
	end
	if #items == 1 then items[2] = { text = L["No Lists yet"], disabled = true } end
	UI.Menu(anchor, items, 180)
end

-- The items that have one, with where each goes. One whose List is the one its kind goes to anyway isn't shown.
function M.ItemLists(b, g)
	b:Section(L["Items with their own List"], { tip = L["These items go to the List picked here, whatever kind of item they are. Picking another List for an item during a Raid adds it here too. If a List Set doesn't have that List, the item goes where its kind goes."] })
	local rows = {}
	for id, list in pairs(g.settings.usual) do
		local item = Raid.Item(tonumber(id)) or { id = tonumber(id) or id }
		local kind = E.NameNow(g, E.UsualListName(g, item, true))
		-- (one whose List is deleted goes by its kind until it's restored: decision 217)
		list = list ~= "" and E.NameNow(g, list) or nil
		if type(list) == "string" and list ~= "" and not (kind and kind:lower() == list:lower()) then
			rows[#rows + 1] = { id = id, item = item, list = list, name = C.ItemName(item) or id }
		end
	end
	table.sort(rows, function(x, y) if x.name ~= y.name then return x.name < y.name end return x.id < y.id end)
	b:BoxStart("group", { padX = 10, padY = 8, gap = 12 })
	if #rows == 0 then b:Text(L["No items here yet."], { color = T.dim, font = "small" }) end
	for i, x in ipairs(rows) do
		if i > 1 then b:Rule({ color = T.sep }) end
		b:Row(28)
		b:Icon(x.item, 26)
		local qr, qg, qb = Raid.QualityColor(x.item.q)
		b:Text(x.name, { font = "bold", color = { qr, qg, qb } })
		if canAct() then
			b:Button(L["Remove"], function() M.SetItemList(x.item, nil) end,
				{ h = 26, right = true, disabled = fight(), tip = L["It goes to its usual List again."] })
			b:Button(x.list, function(self) M.ItemListMenu(self, g, x.item, function(list) M.SetItemList(x.item, list) end) end,
				{ w = 110, h = 26, right = true, icon = UI.ICON.down, iconSize = 10, disabled = fight() })
		else
			b:Text(x.list, { right = true })
		end
		b:EndRow()
	end
	b:BoxEnd()
end

function M.LCSettings(b, g)
	b:Section(L["LC items"], { tip = L["LC means loot council: officers decide who gets these items. The winner still drops to the bottom, like any Award. Change the list any time, except for an item that's up for bids."]
		.. " " .. L["Legendary items are LC too while Make legendary items LC is checked on the Guild tab."] })
	if M.settingsShown.lc then
		b:BoxStart("notice", { gap = 8 })
		b:Text(L["Another officer changed this list since you last looked."], { font = "small" })
		b:BoxEnd()
	end
	local ids = {}
	for id in pairs(g.lcItems) do ids[#ids + 1] = id end
	table.sort(ids, function(x, y) return (g.lcItems[x].name or x) < (g.lcItems[y].name or y) end)
	local fixed = M.FixedLC(g)
	b:BoxStart("group", { padX = 10, padY = 8, gap = 12 })
	if #ids == 0 then b:Text(L["No LC items yet."], { color = T.dim, font = "small" }) end
	for i, id in ipairs(ids) do
		local it = g.lcItems[id]
		local item = Raid.Item(it.link or tonumber(id)) or { id = tonumber(id) }
		if i > 1 then b:Rule({ color = T.sep }) end
		b:Row(28)
		b:Icon(item, 26)
		local qr, qg, qb = Raid.QualityColor(item.q)
		b:Text(it.name or C.ItemName(item) or id, { font = "bold", color = { qr, qg, qb } })
		b:Tag(L["LC"], "lc")
		b:Text(string.format(L["marked by %s"], it.rec or "?"), { color = T.dim, font = "small" })
		if canAct() then
			local name = it.name or C.ItemName(item) or id
			b:Button(L["Remove"], function() M.MarkLC({ id = tonumber(id), link = it.link, name = it.name }, false) end,
				{ h = 26, right = true, disabled = fight() or fixed[id], why = fixed[id] == "reset" and string.format(L["%s's bids were reset, so you can't change it until it's awarded."], name)
					or string.format(L["%s is up for bids, so you can't change it until it's awarded."], name) })
		end
		b:EndRow()
	end
	b:BoxEnd()
end

-- Which List each kind of item goes to (decision 108): by the List's name, in every List Set that has a List of that
-- name; the others use the kind's own List. Decision 138 (Shweep, 8 Dec: "I feel like Kinds of Items can be made to
-- look much better and easier to understand, and it uses up a ton of space how it's shown", then, of two sketches, "B
-- is so much better"): three columns, each kind with its List in a small dropdown; one moved off its usual List shows
-- the List in gold, and its tooltip says who moved it. The rules are in an info tip.
function M.KindSettings(b, g)
	b:Section(L["Kinds of items"])
	if M.settingsShown.kind then
		b:BoxStart("notice", { gap = 8 })
		b:Text(L["Another officer changed this list since you last looked."], { font = "small" })
		b:BoxEnd()
	end
	b:Row(16)
	b:Dim(L["Which List each kind of item goes to."])
	b:InfoTip(L["Kinds of items"], L["If a List Set doesn't have the List picked here, the item goes to its usual List: weapons to Weapon, armor to Armor, tokens to Tier. Items with their own List go there instead."])
	b:EndRow()
	local names = listNames(g)
	local can = canAct()
	b:BoxStart("group", { padX = 12, padY = 8, gap = 6 })
	-- three columns where they fit, else two; the dropdowns line up down each column
	local cols = b:Avail() >= 660 and 3 or 2
	local colGap = 16
	local colW = math.floor((b:Avail() - (cols - 1) * colGap) / cols)
	local ddW = 96
	local nameW = colW - ddW - 8
	local kinds = E.ITEM_KINDS
	local left, top = b:Left(), b.y
	for i = 1, #kinds, cols do
		if i > 1 then b:Rule({ color = T.sep }) end
		b:Row(24)
		for j = i, math.min(i + cols - 1, #kinds) do
			local kind, usual = kinds[j][1], E.NameNow(g, kinds[j][2]) or kinds[j][2]
			-- the List it was sent to, by its name now; while that one is deleted, the kind's own (decision 217)
			local cur = g.settings.kinds[kind]
			local to = cur and E.NameNow(g, cur.list)
			if not to then cur = nil end
			local now = to or usual
			local last = j == i + cols - 1
			b:Text(C.ItemKindName(kind), { width = nameW })
			local tip = cur and string.format(L["Its usual List is %s. %s moved it here, %s."], usual, cur.rec or "?", cur.t and ns.Day(cur.t) or "?") or nil
			if can then
				b:Button(now, function(self)
					local items = { { title = true, text = C.ItemKindName(kind) } }
					local function pick(list)
						local e = act("SetKinds", list, { kind }, { [kind] = now })
						if e then ns.Print(C.KindLine(e.val)) end
					end
					items[#items + 1] = { text = string.format(L["%s (usual)"], usual), checked = cur == nil, radio = true,
						fn = function() if cur then pick(nil) end end }
					for _, n in ipairs(names) do
						if n:lower() ~= usual:lower() then
							local isNow = cur ~= nil and to:lower() == n:lower()
							items[#items + 1] = { text = n, checked = isNow, radio = true, fn = function() if not isNow then pick(n) end end }
						end
					end
					UI.Menu(self, items, 180)
				end, { w = ddW, h = 22, icon = UI.ICON.down, iconSize = 10, disabled = fight(), gap = last and 8 or colGap,
					colors = cur and { text = T.gold } or nil, tipTitle = cur and C.ItemKindName(kind) or nil, tip = tip })
			else
				b:Text(now, { width = ddW, color = cur and T.gold or T.ink, font = cur and "bold" or nil, gap = last and 8 or colGap })
			end
		end
		b:EndRow()
	end
	-- a soft line down the middle of each gap between columns, fainter than the lines between rows (decision 144;
	-- Shweep, 8 Dec: "can we add some vertical break between columns, lighter color than the horizontal lines?")
	for c = 1, cols - 1 do b:VRule(left + c * (colW + colGap) - colGap / 2, top, b.y + 6, T.sepSoft) end
	b:BoxEnd()
end

-- Loot exceptions: Always include or Always skip, whatever the item's quality (decisions 103 and 110)
function M.SetLootRule(item, mode)
	return act("SetLootRule", item, mode)
end

local RULE_TAG = { always = { L["Always include"], "green" }, never = { L["Always skip"], "grey" } }
function M.LootRules(b, g)
	b:Section(L["Loot exceptions"], { tip = string.format(L["Loot at %s or better joins the loot queue, as set on the Guild tab. Always include: the item joins whatever its quality, like a sought-after blue. Always skip: it never joins, like a crafting material nobody bids on. Change these any time. They count for loot from then on."],
		C.QualityName(g.settings.minQuality)) })
	if M.settingsShown.lootRules then
		b:BoxStart("notice", { gap = 8 })
		b:Text(L["Another officer changed this list since you last looked."], { font = "small" })
		b:BoxEnd()
	end
	local ids = {}
	for id in pairs(g.lootRules) do ids[#ids + 1] = id end
	table.sort(ids, function(x, y)
		local a, c = g.lootRules[x], g.lootRules[y]
		if a.mode ~= c.mode then return a.mode == "always" end
		return (a.name or x) < (c.name or y)
	end)
	b:BoxStart("group", { padX = 10, padY = 8, gap = 12 })
	if #ids == 0 then b:Text(L["No loot exceptions yet."], { color = T.dim, font = "small" }) end
	for i, id in ipairs(ids) do
		local rule = g.lootRules[id]
		local item = Raid.Item(rule.link or tonumber(id)) or { id = tonumber(id) }
		local name = rule.name or C.ItemName(item) or id
		if i > 1 then b:Rule({ color = T.sep }) end
		b:Row(28)
		b:Icon(item, 26)
		local qr, qg, qb = Raid.QualityColor(item.q)
		b:Text(name, { font = "bold", color = { qr, qg, qb } })
		local tag = RULE_TAG[rule.mode] or RULE_TAG.always
		b:Tag(tag[1], tag[2])
		b:Text(string.format(L["set by %s"], rule.rec or "?"), { color = T.dim, font = "small" })
		if canAct() then
			b:Button(L["Remove"], function() M.SetLootRule({ id = tonumber(id), link = rule.link, name = rule.name }, nil) end,
				{ h = 26, right = true, disabled = fight(), tip = L["It goes by the lowest quality again."] })
		end
		b:EndRow()
	end
	b:BoxEnd()
end

-- one choice of a group: round, with a dot (decision 131). opts.w lines choices up in columns in a row
local function radio(b, label, on, fn, disabled, opts)
	b:Check(label, on, function() if not disabled then fn() end; M.Dirty() end, { disabled = disabled, radio = true, w = opts and opts.w, gap = 24 })
end

-- For you: a choice made here, but never in a fight (the window can stay on screen, locked; self-audit C11)
local function yours(fn)
	return function(...)
		if fight() then ns.Print(M.Why("combat")); M.Dirty(); return end
		fn(...)
	end
end

function M.YouSettings(b, g)
	local locked = fight()
	b:Dim(L["These only change CrownFall for you. You can change them any time you're not in combat."])
	-- decision 133: a group's choices side by side, round, where they fit on one line
	b:Section(L["In combat"])
	b:BoxStart("group", { gap = 12 })
	b:Row(20)
	radio(b, L["Fade the window out"], ns.you.combat == "fade", yours(function() ns.you.combat = "fade" end), locked)
	radio(b, L["Keep it on screen, locked"], ns.you.combat == "lock", yours(function() ns.you.combat = "lock" end), locked)
	b:EndRow()
	-- decision 212
	b:Dim(L["This is for a window that's already open when combat starts. You can always open it in combat to look around."])
	b:BoxEnd()
	b:Section(L["Show the crown button"])
	b:BoxStart("group", { gap = 12 })
	b:Row(20)
	-- a pick here also ends a crown kept by a click (decision 141), so Never puts it away
	local function crownHow(how)
		return yours(function() ns.you.crown, ns.you.keepCrown = how, false; if ns.Minimap then ns.Minimap.Refresh() end end)
	end
	radio(b, L["Always"], ns.you.crown == "always", crownHow("always"), locked)
	radio(b, L["Only in raids"], ns.you.crown == "raids", crownHow("raids"), locked)
	radio(b, L["Never"], ns.you.crown == "never", crownHow("never"), locked)
	b:EndRow()
	-- its right-click locks it too (decision 152)
	b:Dim(L["Click the crown to open or close the mini panel. Right-click it to open the window, lock it in place or hide it. Drag it to move it."])
	b:Dim(L["Never hides the crown, the same as Hide the crown on its right-click menu. The minimap button and /cf still open the window."])
	b:BoxEnd()
	-- decision 112: the way the mini panel opens from the crown; named for the crown (decision 149; Shweep, 9 Dec: "also
	-- call it "The Crown's mini panel opens"")
	b:Section(L["The Crown's mini panel opens"])
	b:BoxStart("group", { gap = 12 })
	-- the four ways as they sit around the crown: up above down, left beside right
	local function corner(key, label)
		radio(b, label, (ns.you.corner or "downright") == key, yours(function()
			ns.you.corner = key
			if ns.Minimap then ns.Minimap.PlacePanel() end
			M.Dirty()
		end), locked, { w = 200 })
	end
	b:Row(20)
	corner("upleft", L["Up and to the left"])
	corner("upright", L["Up and to the right"])
	b:EndRow()
	b:Row(20)
	corner("downleft", L["Down and to the left"])
	corner("downright", L["Down and to the right"])
	b:EndRow()
	b:Dim(L["Pick the way with room on your screen, from where the crown sits."])
	b:BoxEnd()
	-- decision 153 (Shweep, 9 Dec: "did you note a new setting to scale the main window? also scale the mini-panel/crown
	-- independently." and "don't let anyone scale anything too small or too big"): 80% to 125%, in steps, each apart
	b:Section(L["Size"])
	b:BoxStart("group", { gap = 12 })
	local steps = {}
	for _, v in ipairs(UI.SIZES) do steps[#steps + 1] = { v, string.format("%d%%", math.floor(v * 100 + 0.5)) } end
	b:Row(28)
	b:Text(L["Main window"], { width = 160 })
	b:Seg(steps, UI.Size("winScale"), yours(function(v) M.SetWinSize(v) end), { h = 26, disabled = locked })
	b:EndRow()
	b:Row(28)
	b:Text(L["Crown and mini panel"], { width = 160 })
	b:Seg(steps, UI.Size("crownScale"), yours(function(v) if ns.Minimap then ns.Minimap.SetSize(v) end; M.Dirty() end), { h = 26, disabled = locked })
	b:EndRow()
	b:Dim(L["The main window's size also sets its pop-ups and the Need or Pass window. Each window stays where you put it."])
	b:BoxEnd()
	b:Section(L["Times in the Log"])
	b:BoxStart("group", { gap = 12 })
	local kind, hours = ns.ClockKind()
	-- the heading says Times in the Log already: the line says which (decision 133)
	b:Text(string.format(kind == "local" and L["Local time, %d-hour"] or L["Realm time, %d-hour"], hours), { font = "bold" })
	-- the hover shows the other clock: your local time on realm time, realm time on local (decision 161)
	b:Dim(string.format(L["The Log, Attendance and the loot list follow your game clock. To change it, use the game's clock settings. Hover a time in the Log for its date and %s."],
		kind == "local" and L["realm time"] or L["your local time"]))
	b:BoxEnd()
	b:Section(L["Other"])
	b:BoxStart("group", { gap = 12 })
	b:Check(L["Post the winner in raid chat for me"], ns.you.post and true or false, yours(function(on) ns.you.post = on; M.Dirty() end), { disabled = locked })
	-- decision 218: off unless picked, so nobody's raid chat gets lines they didn't ask for
	b:Check(L["Post boss loot in raid chat for me"], ns.you.postLoot and true or false, yours(function(on) ns.you.postLoot = on; M.Dirty() end), { disabled = locked })
	b:Dim(L["When you're the Loot Master, it posts what a boss dropped when you open it."])
	-- decision 214
	b:Check(L["Show who's bidding during every call"], ns.you.watch and true or false, yours(function(on) ns.you.watch = on; M.Dirty() end), { disabled = locked })
	b:Dim(L["The bid window opens even for items you can't use, and stays open after you answer. It closes shortly after bidding ends."])
	-- decision 150: the sound when Need or Pass comes up by itself; the taskbar flash has no switch, it only shows when
	-- you're in another window
	b:Check(L["Play a sound when Need or Pass comes up"], ns.you.callSound ~= false, yours(function(on) ns.you.callSound = on; M.Dirty() end),
		{ disabled = locked, tip = L["Plays the ready check sound when a call for bids asks you. If the game isn't in front, its taskbar icon flashes too."] })
	b:Check(L["Show the minimap button"], not ns.you.minimap.hide, yours(function(on) ns.you.minimap.hide = not on; if ns.Minimap then ns.Minimap.Refresh() end; M.Dirty() end), { disabled = locked })
	b:BoxEnd()
	-- its button and what else it puts back, on one line (decision 133)
	b:Row(28)
	b:Button(L["Reset my settings"], function()
		D.Confirm(L["Reset my settings"], L["Reset your own settings to default?"], L["Reset"], yours(function()
			-- the minimap button's table stays the same table, so the minimap button keeps saving to it (self-audit C18)
			local mm = ns.you.minimap
			for k in pairs(ns.you) do ns.you[k] = nil end
			for k, v in pairs(ns.YOU_DEFAULTS) do ns.you[k] = E.Copy(v) end
			if type(mm) == "table" then
				for k in pairs(mm) do mm[k] = nil end
				for k, v in pairs(ns.you.minimap) do mm[k] = v end
				ns.you.minimap = mm
			end
			ns.you.settingsTab = "you"
			M.ResetPlace()
			M.RenderPop()
			if ns.Minimap then ns.Minimap.ResetCrown(); ns.Minimap.ResetButton(); ns.Minimap.Refresh() end
			ns.Print(L["Your settings are back to default. So are the window's size and position, and the crown is back where it started."])
		end), L["Keep them"])
	end, { disabled = locked, h = 28 })
	b:Text(L["This also resets the window's size and position, and puts the crown back where it started."], { font = "small", color = T.dim, width = math.max(40, b:RowRoom()) })
	b:EndRow()
	local _ = g
end

-- Export (decision 92): rows for a spreadsheet, the CrownFall string, the readable copy in the saved file
M.exp = { what = "log", night = nil }
M.EXPORT_WARN = 3000
function M.ExportSettings(b, g)
	local off = ns.RealmOffset()
	b:Section(L["For a spreadsheet"])
	b:Dim(L["Rows to paste into a spreadsheet, for looking things over if something goes wrong."])
	b:BoxStart("group", { gap = 12 })
	b:Label(L["What"], T.dim)
	radio(b, L["The Log (every entry)"], M.exp.what == "log", function() M.exp.what = "log" end)
	radio(b, L["Positions (every List, as it stands)"], M.exp.what == "positions", function() M.exp.what = "positions" end)
	radio(b, L["Attendance (every Raid)"], M.exp.what == "attendance", function() M.exp.what = "attendance" end)
	if M.exp.what == "log" then
		-- a month, then a night in it (decision 116): every night is there, however long the Log
		local nights = logFacts(g, off).nights
		local months, monthN, order = {}, {}, {}
		for _, n in ipairs(nights) do
			local m = n.key:sub(1, 7)
			if not months[m] then months[m] = n.t; order[#order + 1] = m end
			monthN[m] = (monthN[m] or 0) + n.n
		end
		if M.exp.month and not months[M.exp.month] then M.exp.month, M.exp.night = nil, nil end
		local function monthName(m) return C.MonthName(tonumber(m:sub(1, 4)), tonumber(m:sub(6, 7))) end
		b:Row(26)
		b:Text(L["Month"], { color = T.dim, font = "small" })
		b:Button(M.exp.month and monthName(M.exp.month) or L["Every month"], function(self)
			local items = { { text = L["Every month"], checked = M.exp.month == nil, radio = true, fn = function() M.exp.month, M.exp.night = nil, nil; M.Dirty() end } }
			for _, m in ipairs(order) do
				items[#items + 1] = { text = monthName(m) .. " (" .. monthN[m] .. ")", checked = M.exp.month == m, radio = true, fn = function() M.exp.month, M.exp.night = m, nil; M.Dirty() end }
			end
			UI.Menu(self, items, 200)
		end, { h = 26, icon = UI.ICON.down, iconSize = 10 })
		if M.exp.month then
			b:Text(L["Night"], { color = T.dim, font = "small" })
			local label = L["Every night that month"]
			for _, n in ipairs(nights) do if n.key == M.exp.night then label = C.NightName(n.t - 21600, off) end end
			b:Button(label, function(self)
				local items = { { text = L["Every night that month"], checked = M.exp.night == nil, radio = true, fn = function() M.exp.night = nil; M.Dirty() end } }
				for _, n in ipairs(nights) do
					if n.key:sub(1, 7) == M.exp.month then
						items[#items + 1] = { text = C.NightName(n.t - 21600, off) .. " (" .. n.n .. ")", checked = M.exp.night == n.key, radio = true, fn = function() M.exp.night = n.key; M.Dirty() end }
					end
				end
				UI.Menu(self, items, 200)
			end, { h = 26, icon = UI.ICON.down, iconSize = 10 })
		end
		b:EndRow()
	end
	b:Button(L["Make the export"], function()
		local rows = 0
		if M.exp.what == "log" then
			for _, n in ipairs(logFacts(g, off).nights) do
				if (not M.exp.month or n.key:sub(1, 7) == M.exp.month) and (not M.exp.night or n.key == M.exp.night) then rows = rows + n.n end
			end
		end
		local function make()
			local text = C.Readable(g, { what = M.exp.what, month = M.exp.what == "log" and M.exp.month or nil, night = M.exp.what == "log" and M.exp.night or nil, offset = off, curWeek = ns.CurWeek() })
			D.ShowText(L["Make the export"], text, L["Press Ctrl+C, or Cmd+C on a Mac, then paste into a spreadsheet. Each line is a row, with tabs between columns. Times are realm time."])
		end
		-- a big one can pause the game while it's made and copied: say so first (decision 116)
		if rows > M.EXPORT_WARN then
			D.Confirm(L["A large export"], string.format(L["This export has %d rows. Making it can pause the game for a few seconds, and copying that much text can be slow. Pick a month or a night for a smaller one. Make it anyway?"], rows),
				L["Make it"], function() ns.After(0, make) end, L["Not now"])
		else
			make()
		end
	end, { style = "primary", h = 28 })
	b:BoxEnd()
	b:Section(L["For CrownFall"])
	b:Dim(L["A CrownFall string has everything in it, including the Log. Keep one as a backup, or give one to a new officer."])
	b:Row(28)
	b:Button(L["Make the CrownFall string"], function()
		local s, why = C.Export(g, ns.GuildKey(), ns.Me(), ns.Now())
		if not s then ns.Print(why) return end
		D.ShowText(L["CrownFall string"], s, L["Press Ctrl+C to copy, or Cmd+C on a Mac. Keep it somewhere safe, or send it to the officer who needs it."])
	end)
	if canAct() then b:Button(L["Import a CrownFall string..."], function() M.Import() end, { disabled = fight() }) end
	b:EndRow()
	b:Section(L["In the saved file"])
	b:Dim(L["CrownFall also writes these rows to its saved file each time you log out or /reload. They're under readable in WTF > Account > your account > SavedVariables > CrownFall.lua. CrownFall never reads them back, and a game crash skips the write."])
	local rd = ns.db and ns.db.readable
	if rd and rd.written then b:Text(string.format(L["Last written: %s."], rd.written), { color = T.dim, font = "small" }) end
	b:Section(L["Game checks"])
	b:Dim(L["What the game has allowed or blocked so far. If something didn't work, add these to your bug report."])
	local names = {}
	for k in pairs(ns.db and ns.db.checks or {}) do names[#names + 1] = k end
	table.sort(names)
	local lines = {}
	for _, k in ipairs(names) do
		local c = ns.db.checks[k]
		lines[#lines + 1] = string.format("%s: %s (%d yes, %d no)%s", k, c.ok and L["yes"] or L["no"], c.yes or 0, c.no or 0, c.last and (", " .. c.last) or "")
	end
	if #lines == 0 then b:Text(L["Nothing checked yet."], { color = T.dim, font = "small" }) end
	for _, line in ipairs(lines) do b:Text(line, { font = "small" }) end
	if #lines > 0 then
		b:Button(L["Copy the checks"], function() D.ShowText(L["Game checks"], "CrownFall " .. ns.VERSION .. "\n" .. table.concat(lines, "\n")) end)
	end
	b:Section(L["Sync log"])
	b:Dim(string.format(L["The last %d sync messages you sent and received since you logged in. It shows what kind each one was, when, who it was from and how long it took, but never what's in it. If something didn't reach everyone, add this to your bug report too. Type /cf messages to watch it live in chat."], Sync.MESSAGES))
	b:Button(L["Copy the sync log"], function() M.CopyMessages() end)
end
function M.CopyMessages()
	D.ShowText(L["Sync log"], (Sync.MessagesText()))
end

-- Import a CrownFall string. Nothing joins the Log straight away (decision 114): the officer reads what the string
-- would add, then asks; Sign-offs needed officers in all, each pasting the same string and reading the summary, sign off.
-- Then each copy holding the string adds its entries (ns.FlushImports), and they spread as any entry does.
-- Never in a fight: the box doesn't open then, and Import there (a boss fight needn't close it) waits (self-audit C2)
local IMPORT_WORDS = {
	empty = L["Paste a string first."], ["not-crownfall"] = L["That isn't a CrownFall string."],
	newer = L["That string is from a newer CrownFall. Update CrownFall first."],
	damaged = L["That string is damaged. Copy it again, all of it."], ["no-deflate"] = L["CrownFall's files are incomplete. Please reinstall it."],
}
function M.Import(after)
	if fight() then ns.Print(M.Why("combat")); return end
	local g0 = G()
	local n0 = g0 and E.Need(g0) or E.SIGNOFFS
	D.Paste(L["Import a CrownFall string"], n0 <= 1 and L["Paste the string. It starts with CF1: and you'll see what it adds before anything changes."]
		or string.format(L["Paste the string. It starts with CF1: and you'll see what it adds first. Nothing changes until %d officers, including you, have pasted this same string and signed off."], n0), L["Next"], function(text)
		if fight() then ns.Print(M.Why("combat")); return true end
		local data, why = C.Import(text)
		if not data then
			ns.Print(IMPORT_WORDS[why] or tostring(why))
			return true
		end
		ns.After(0, function() M.ImportSummary(data, after) end)
	end)
end

-- What the pasted string would add, then Ask or Sign off
function M.ImportSummary(data, after)
	local G = ns.Guild()
	if not G or fight() then return end
	local words, new, careful = C.ImportSummary(G, data.log)
	local _, hash = E.ImportPrint(data.log)
	local open = E.OpenAsk(G, "import", hash, ns.Now())
	local head = {}
	if data.guild and data.guild ~= ns.GuildKey() then head[#head + 1] = string.format(L["This string is from %s, not your guild."], data.guild) end
	if data.by then head[#head + 1] = string.format(L["It says it's %s's string."], data.by) end
	local text = (#head > 0 and (table.concat(head, " ") .. "\n\n") or "") .. words
	if open then
		local n = #open.signs
		if E.HasSigned(G, open, ns.Me()) then
			D.Show({ title = L["Import a CrownFall string"], text = text .. "\n\n" .. string.format(L["You've signed off on this string already (%d of %d)."], n, E.AskNeed(open)),
				buttons = { { L["Done"], nil, focus = true } } })
			return
		end
		text = text .. "\n\n" .. string.format(L["%s asked to import this same string. %d of %d officers have signed off. Sign off if it looks right to you."], open.rec, n, E.AskNeed(open))
		D.Confirm(careful and L["Sign off on this import and replace your Lists?"] or L["Sign off on this import?"], text, L["Sign off"], function()
			local e, why = ns.Record("SignAsk", open.id, hash)
			if not e then ns.Print(M.Why(why)); return end
			ns.KeepImport(hash, data.log)
			ns.FlushImports()
			if after then after() end
			M.Dirty()
		end, L["Not now"])
		return
	end
	if new == 0 then
		D.Show({ title = L["Import a CrownFall string"], text = text .. "\n\n" .. L["You already have everything in it, so there's nothing to import."],
			buttons = { { L["Done"], nil, focus = true } } })
		return
	end
	local need = E.Need(G)
	if need <= 1 then
		text = text .. "\n\n" .. L["If it looks right, import it. Sign-offs needed is 1, so it's imported as soon as you confirm."]
	else
		-- decision 165: it said "1 more officers"
		local more = need - 1 == 1 and L["Then 1 more officer pastes this same string and signs off."]
			or string.format(L["Then %d more officers each paste this same string and sign off."], need - 1)
		text = text .. "\n\n" .. L["If it looks right, ask to import it."] .. " " .. more .. " "
			.. string.format(L["Nothing changes until then. The request stays open for %d days."], E.ASK_DAYS)
	end
	D.Confirm(careful and (need <= 1 and L["Import this string and replace your Lists?"] or L["Ask to import this string and replace your Lists?"])
		or need <= 1 and L["Import this string?"] or L["Ask to import this string?"], text, need <= 1 and L["Import"] or L["Ask to import"], function()
		local e, why = ns.Record("AskImport", data.log, data.by)
		if not e then ns.Print(M.Why(why)); return end
		ns.KeepImport(hash, data.log)
		if need <= 1 then ns.FlushImports()
		elseif need - 1 == 1 then ns.Print(string.format(L["Asked to import %s's string. 1 more officer needs to paste it and sign off."], tostring(data.by or "?")))
		else ns.Print(string.format(L["Asked to import %s's string. %d more officers need to paste it and sign off."], tostring(data.by or "?"), need - 1)) end
		if after then after() end
		M.Dirty()
	end, L["Not now"])
end

-- ---------------------------------------------------------------- the List Sets page (decision 69)

M.setsFind, M.showOld = "", false
function M.SetsPage(b, g)
	b:Row(28)
	b:Button(L["Back"], function() M.Open("lists") end, { h = 26, tip = L["Back to the Lists"] })
	b:Text(L["List Sets"], { font = "heading", color = T.gold })
	-- decision 163: the number in words, never "1 officers'"
	local need = E.Need(g)
	b:InfoTip(L["List Sets"], need <= 1 and L["Anyone can read the List Sets. Officers make new ones, and copy, rename and archive them. An officer can restore an archived List Set or delete one for good."]
		or string.format(L["Anyone can read the List Sets. Officers make new ones, and copy, rename and archive them. An officer can restore an archived List Set. Deleting one for good needs %d officers to sign off, but one officer can delete a List Set for testing."], need))
	if canAct() then b:Button(L["New List Set"], function() M.ns = nil; M.Open("newset") end, { style = "primary", h = 28, right = true, disabled = fight() }) end
	if canAct() or next(g.teams) then
		b:Button(L["Raid teams"], function() M.Open("teams") end, { h = 28, right = true, tip = L["Optional. For a guild with more than one raid team."] })
	end
	b:EndRow()
	if not canAct() then b:Dim(L["Read-only."]) end
	local all = E.SetsInOrder(g, false)
	local find = M.setsFind:match("^%s*(.-)%s*$"):lower()
	if #all > 8 then
		b:Row(28)
		b:Edit(M.setsFind, function(t) M.setsFind = t; M.Dirty() end, { w = 220, keep = true, id = "sets find", hint = L["Find a List Set"] })
		b:EndRow()
	end
	local inUse = {}
	for _, r in ipairs(E.Running(g, ns.Now())) do inUse[r.set] = true end
	local recent, old = {}, {}
	local cutoff = ns.Now() - 8 * 7 * 86400
	for _, s in ipairs(all) do
		if find == "" or s.name:lower():find(find, 1, true) then
			local last = E.LastRaidOf(g, s.id)
			if last and last < cutoff and not inUse[s.id] and find == "" then old[#old + 1] = s else recent[#recent + 1] = s end
		end
	end
	local function askLine(s)
		local a = E.OpenAsk(g, "delete-set", s.id, ns.Now())
		if not a then return end
		local names = {}
		for _, x in ipairs(a.signs) do names[#names + 1] = x.rec end
		b:Row(22)
		b:Tag(string.format(L["%d of %d sign-offs"], #a.signs, E.AskNeed(a)), "amber")
		b:Text(string.format(L["To delete for good. Signed by %s."], C.AndList(names)), { font = "small", color = T.dim })
		if canAct() then
			if E.HasSigned(g, a, ns.Me()) then
				if E.SamePerson(g, a.rec, ns.Me()) then
					b:Button(L["Cancel request"], function() act("WithdrawAsk", a.id) end, { style = "link", h = 20, right = true, disabled = fight() })
				end
			else
				b:Button(L["Sign off"], function()
					D.Confirm(L["Sign off"], string.format(L["Sign off on deleting %s for good? Once %d officers have signed off, its Lists and Positions are deleted for everyone and can't be restored. Its Log entries stay."], s.name, E.AskNeed(a)), L["Sign off"], function() act("SignAsk", a.id) end, L["Not now"])
				end, { style = "link", h = 20, right = true, disabled = fight() })
			end
		end
		b:EndRow()
	end
	-- decision 213: the raid it's for, or all raids, any time no Raid is using it
	local function changeRaid(s)
		b:Button(L["Change raid"], function(self)
			M.InstanceMenu(self, g, { inst = s.inst or false, change = function(inst)
				local e = act("ChangeRaid", s.id, inst)
				if e then ns.Print(C.Describe(G(), e)) end
			end })
		end, { style = "link", h = 20, right = true, disabled = fight() or inUse[s.id],
			tip = L["Pick another raid for this List Set, or All raids. Its Lists and Positions stay as they are."],
			why = inUse[s.id] and string.format(L["%s is in use tonight. You can change its raid once no Raid is using it."], s.name) or nil })
	end
	-- decision 220: the raid team its Lists show, none to begin with
	local function raidTeam(s)
		b:Button(L["Raid team"], function(self) M.TeamMenu(self, s.id) end, { style = "link", h = 20, right = true, disabled = fight(),
			tip = L["Pick the team these Lists show. Everyone else keeps their spot."] })
	end
	local function setRow(s, first, archived)
		if not first then b:Rule({ color = T.sep }) end
		b:Row(24)
		if archived then b:Text(s.name, { font = "bold", color = T.dim })
		else b:Button(s.name, function() M.sid = s.id; M.lid = nil; M.Open("lists") end, { style = "name", h = 22, tip = L["Open its Lists."] }) end
		if E.TeamOf(g, s.id) then b:Tag(E.TeamOf(g, s.id).name, "lavender") end
		if inUse[s.id] then b:Tag(L["In use tonight"], "up") end
		if archived then
			if canAct() then
				local asked = E.OpenAsk(g, "delete-set", s.id, ns.Now())
				if not asked then
					b:Button(L["Delete for good..."], function() M.ConfirmDelete(g, s) end, { style = "link", h = 20, right = true, disabled = fight() })
				end
				b:Button(L["Restore"], function() act("RestoreSet", s.id) end, { style = "link", h = 20, right = true, disabled = fight(), tip = asked and L["Restoring it also cancels the request to delete it."] or nil })
			end
		elseif canAct() and E.IsTestSet(s) then
			-- a List Set for testing goes straight away, archived or not (decision 127)
			b:Button(L["Delete for good..."], function() M.ConfirmDelete(g, s) end, { style = "link", h = 20, right = true,
				disabled = fight() or inUse[s.id], why = inUse[s.id] and string.format(L["%s is in use tonight. You can delete it once no Raid is using it."], s.name) or nil })
			b:Button(L["Copy"], function() M.ns = { how = "copy", from = s.id, name = "" }; M.Open("newset") end, { style = "link", h = 20, right = true, disabled = fight() })
			b:Button(L["Rename"], function()
				D.Ask(L["Rename"], string.format(L["A new name for %s."], s.name), s.name, L["Rename"], function(t) return not act("RenameSet", s.id, t) end)
			end, { style = "link", h = 20, right = true, disabled = fight() })
			changeRaid(s)
			raidTeam(s)
		elseif canAct() then
			b:Button(L["Archive"], function()
				D.Confirm(L["Archive"], string.format(L["Archive %s? It moves to Archived List Sets, which only officers see. Its Lists, Positions and Log are kept, and an officer can restore it."], s.name), L["Archive"], function() act("DeleteSet", s.id) end, L["Keep it"])
			end, { style = "link", h = 20, right = true, disabled = fight() or inUse[s.id], why = inUse[s.id] and string.format(L["%s is in use tonight. You can archive it once no Raid is using it."], s.name) or nil })
			b:Button(L["Copy"], function() M.ns = { how = "copy", from = s.id, name = "" }; M.Open("newset") end, { style = "link", h = 20, right = true, disabled = fight() })
			b:Button(L["Rename"], function()
				D.Ask(L["Rename"], string.format(L["A new name for %s."], s.name), s.name, L["Rename"], function(t) return not act("RenameSet", s.id, t) end)
			end, { style = "link", h = 20, right = true, disabled = fight() })
			changeRaid(s)
			raidTeam(s)
		end
		b:EndRow()
		local names, n = {}, 0
		for _, l in ipairs(E.SetLists(g, s.id)) do names[#names + 1] = l.name end
		for _ in pairs(s.members) do n = n + 1 end
		local last = E.LastRaidOf(g, s.id)
		local line = string.format(L["%s. %d Players. %s"], table.concat(names, ", "), n, last and string.format(L["Last Raid %s."], ns.Day(last)) or L["No Raids yet."])
		if s.inst and s.inst.name then line = (E.IsTestSet(s) and string.format(L["%s (test)"], s.inst.name) or C.InstName(s.inst)) .. ". " .. line end
		if archived then line = line .. " " .. string.format(L["Archived by %s, %s."], s.deleted.rec or "?", ns.Day(s.deleted.t)) end
		b:Dim(line)
		if archived then askLine(s) end
	end
	local function card(rows, deleted)
		b:BoxStart("card", { padX = 10, padY = 6, gap = 10 })
		for i, s in ipairs(rows) do setRow(s, i == 1, deleted) end
		b:BoxEnd()
	end
	if #recent > 0 then card(recent) elseif find ~= "" then b:Dim(L["No List Set has that in its name."]) end
	if #old > 0 then
		b:Row(24)
		b:Button(string.format(L["No Raid in 8 weeks (%d)"], #old), function() M.showOld = not M.showOld; M.Dirty() end,
			{ style = "bare", h = 22, icon = M.showOld and UI.ICON.down or UI.ICON.right, iconSize = 10 })
		b:EndRow()
		if M.showOld then card(old) end
	end
	local archived = {}
	for _, s in ipairs(E.SetsInOrder(g, true)) do if s.deleted then archived[#archived + 1] = s end end
	if #archived > 0 and officer() then
		b:Section(L["Archived List Sets"])
		b:Dim(need <= 1 and L["Only officers see these. Restore one to bring it back as it was, or delete one for good."]
			or string.format(L["Only officers see these. Restore one to bring it back as it was. Deleting one for good needs %d officers to sign off."], need))
		card(archived, true)
	end
end

-- New List Set: a name, the raid it's for, and a starting point, showing the names before anything is created
local function pastedPreview(g, text)
	local names, bad = C.ParseNames(text)
	local out = { known = {}, alts = {}, new = {}, twice = {}, firstOnly = {}, bad = bad, list = {} }
	local seen = {}
	for _, n in ipairs(names) do
		local key = E.Key(n)
		local pid = key and g.charIndex[key]
		if not n:find(" ") and not pid then
			local p2, why = E.FindPlayer(g, n)
			if p2 then pid = p2 elseif why == "ambiguous" then out.firstOnly[#out.firstOnly + 1] = n end
		end
		local id = pid or key
		if seen[id] then out.twice[#out.twice + 1] = n
		elseif pid then
			seen[id] = true
			local pl = g.players[pid]
			if key and pl.chars[key] and pl.main ~= key then out.alts[#out.alts + 1] = string.format(L["%s (alt of %s)"], n, E.PlayerName(g, pid)) else out.known[#out.known + 1] = n end
			local m = ns.roster[pl.main]
			out.list[#out.list + 1] = { name = E.PlayerName(g, pid), class = (m and m.class) or E.PlayerClass(g, pid) }
		elseif n:find(" ") then
			seen[id] = true
			out.new[#out.new + 1] = n
			local m = ns.roster[key]
			out.list[#out.list + 1] = { name = n, class = m and m.class }
		end
	end
	return out
end

local function guildPick(g, st)
	local out, byId = {}, {}
	for key, m in pairs(ns.roster) do
		if st.ranks[m.rank] then
			local pid = g.charIndex[key]
			local id = pid or key
			if not byId[id] then
				byId[id] = { key = key, name = pid and E.PlayerName(g, pid) or m.name, class = m.class, pid = pid, noteMain = m.noteMain }
				out[#out + 1] = byId[id]
			end
		end
	end
	-- decision 95: whose alt their guild note says they are, when that member is in the pick too
	for _, it in ipairs(out) do
		local main = it.noteMain and byId[g.charIndex[it.noteMain] or it.noteMain]
		if main and main ~= it then it.altOf = main end
	end
	table.sort(out, function(a, b) return a.name < b.name end)
	return out
end

-- ---------------------------------------------------------------- raid teams (decision 220)

-- Asked for on CurseForge by a guild with two raid teams, some people on both. All of it is optional: with no team on a
-- List Set, nothing anywhere is different. Any officer makes, edits and picks teams, with no sign-offs, since nobody's
-- spot changes by it. Shweep okayed the mockups, 30 Dec.

-- "Gale Marrow isn't on Barrow Deeps yet.", for people with no spot on a List Set
function M.NoSpotWords(list, sname)
	local names = {}
	for i, m in ipairs(list) do names[i] = m.name end
	if #names == 1 then return string.format(L["%s has no spot on %s yet."], names[1], sname) end
	if #names > UI.MORE_AT then
		return string.format(L["%s and %d more have no spot on %s yet."], (UI.Shorten(names)), select(2, UI.Shorten(names)), sname)
	end
	return string.format(L["%s have no spot on %s yet."], C.AndList(names), sname)
end

-- Those on the list with no spot on these List Sets get one, asked first. lead: what else the yes does; go: does it, and
-- stops here when it returns false. With nobody missing a spot there's nothing to ask.
function M.AskSpots(g, sids, list, lead, yes, go)
	local todo, words, n = {}, {}, 0
	for _, sid in ipairs(sids) do
		local out = E.NotOnSet(g, sid, list)
		if #out > 0 then
			todo[#todo + 1] = { sid = sid, list = out }
			words[#words + 1] = M.NoSpotWords(out, g.listSets[sid].name)
			n = n + #out
		end
	end
	if #todo == 0 then return go and go() end
	local text = (lead and lead .. "\n\n" or "") .. table.concat(words, "\n") .. "\n\n"
		.. string.format(n == 1 and L["They get a random spot below the team's top %d on each List."] or L["Each gets a random spot below the team's top %d on each List."], g.settings.topN or 5)
	D.Confirm(L["Raid team"], text, yes, function()
		if go and go() == false then return end
		local mine = Raid.Mine()
		for _, x in ipairs(todo) do
			for _, m in ipairs(x.list) do
				local e, why = ns.Record("RollIn", x.sid, { id = m.pid, name = m.name, class = m.class }, night(), mine and mine.set == x.sid and mine.id or nil)
				if not e and why ~= "already-on" then ns.Print(M.Why(why)); M.Dirty(); return end
			end
		end
		M.Dirty()
	end, L["Not now"])
end

-- The team a List Set shows; tid nil for everyone
function M.AssignTeam(sid, tid)
	local g = G()
	local set, cur = g and g.listSets[sid], g and E.TeamOf(g, sid)
	if not set or (cur and cur.id) == tid then return end
	local function go()
		local e = act("AssignTeam", sid, tid)
		if not e then return false end
		ns.Print(C.Describe(G(), e))
	end
	if not tid then return go() end
	M.AskSpots(g, { sid }, E.TeamList(g, tid), string.format(L["%s will only show %s. Everyone else keeps their spot."], set.name, g.teams[tid].name), L["Pick this team"], go)
end

function M.TeamMenu(anchor, sid)
	local g = G()
	local cur = g and E.TeamOf(g, sid)
	local items = { { title = true, text = L["Raid team"] },
		{ text = L["No team, show everyone"], checked = not cur, radio = true, fn = function() M.AssignTeam(sid, nil) end } }
	for _, t in ipairs(g and E.TeamsInOrder(g) or {}) do
		items[#items + 1] = { text = t.name, checked = cur ~= nil and cur.id == t.id, radio = true, fn = function() M.AssignTeam(sid, t.id) end }
	end
	items[#items + 1] = { rule = true }
	items[#items + 1] = { text = L["New team..."], fn = function() M.EditTeam(nil, sid) end }
	UI.Menu(anchor, items, 220, nil, { maxH = 320 })
end

local function countWords(n) return n == 1 and L["1 Player."] or string.format(L["%d Players."], n) end

function M.TeamsPage(b, g)
	b:Row(28)
	b:Button(L["Back"], function() M.Open("sets") end, { h = 26, tip = L["Back to the List Sets"] })
	b:Text(L["Raid teams"], { font = "heading", color = T.gold })
	b:InfoTip(L["Raid teams"], L["Make a team, then pick it for a List Set with Raid team on the List Sets page. Someone can be on more than one team, with their own spots for each. An alt can be on one team while the main is on the other."])
	if canAct() then b:Button(L["New team"], function() M.EditTeam(nil) end, { style = "primary", h = 28, right = true, disabled = fight() }) end
	b:EndRow()
	b:Dim(L["Optional. Give a List Set a team and its Lists only show that team. Everyone else keeps their spot."])
	local teams = E.TeamsInOrder(g)
	if #teams == 0 then b:Dim(L["No raid teams yet."]); return end
	b:BoxStart("card", { padX = 10, padY = 6, gap = 10 })
	for i, t in ipairs(teams) do
		local list, used, names = E.TeamList(g, t.id), {}, {}
		for _, s in ipairs(E.TeamSets(g, t.id)) do used[#used + 1] = s.name end
		for j, m in ipairs(list) do names[j] = UI.ClassName(m.name, m.class) end
		if i > 1 then b:Rule({ color = T.sep }) end
		b:Row(24)
		if canAct() then
			b:Button(t.name, function() M.EditTeam(t.id) end, { style = "name", h = 22, tipTitle = t.name, tip = #names > 0 and table.concat(names, ", ") or nil })
			b:Button(L["Delete"], function()
				local text = string.format(L["Delete %s? Nobody loses a spot."], t.name)
				if #used > 0 then text = text .. " " .. string.format(#used == 1 and L["%s then shows everyone again."] or L["%s then show everyone again."], C.AndList(used)) end
				D.Confirm(L["Delete"], text, L["Delete"], function() act("DeleteTeam", t.id) end, L["Keep it"])
			end, { style = "link", h = 20, right = true, disabled = fight() })
			b:Button(L["Edit"], function() M.EditTeam(t.id) end, { style = "link", h = 20, right = true, disabled = fight() })
		else b:Text(t.name, { font = "bold" }) end
		b:EndRow()
		b:Dim(countWords(#list) .. " " .. (#used > 0 and string.format(L["Used by %s."], C.AndList(used)) or L["Not used by a List Set yet."]))
		-- a raider can't open it, so it's all here for them
		if not canAct() and #names > 0 then b:Text(table.concat(names, ", "), { font = "small" }) end
	end
	b:BoxEnd()
end

-- One team's page works on a draft, so nothing changes until Save team, and only what changed is saved. on: { [character
-- key] = { name = , class = } }; was: who was on it when the page opened. forSet: a List Set that gets the new team.
function M.EditTeam(tid, forSet)
	local g = G()
	if not g then return end
	local t = tid and g.teams[tid]
	local d = { tid = t and tid or nil, name = t and t.name, on = {}, was = {}, find = "", forSet = forSet }
	for key, m in pairs(t and t.who or {}) do d.on[key] = { name = m.name, class = m.class }; d.was[key] = true end
	if not t then
		local n = 1
		while E.TeamNameNo(g, nil, string.format(L["Raid team %d"], n)) do n = n + 1 end
		d.name = string.format(L["Raid team %d"], n)
	end
	M.tm = d
	M.Open("team")
end

-- Who's on a draft: { pid = or nil, key = , name = , class = } each, a Player once, by the character they bring
local function draftList(g, d)
	local by, out = {}, {}
	local saved = d.tid and g.teams[d.tid] and E.TeamPlayers(g, d.tid) or {}
	for key, m in pairs(d.on) do
		local pid = g.charIndex[key]
		local x = by[pid or key]
		-- with two of their characters on it, the one the saved team shows
		if not x or saved[pid] == key then
			if not x then x = {}; by[pid or key] = x; out[#out + 1] = x end
			local c = pid and g.players[pid].chars[key]
			x.pid, x.key, x.name, x.class = pid, key, c and c.name or m.name, c and c.class or m.class
		end
	end
	for _, x in ipairs(out) do x.label = x.pid and E.PlayerName(g, x.pid) or x.name end
	table.sort(out, function(a, c) return a.label < c.label end)
	return out
end
local function draftOff(g, d, x)
	d.on[x.key] = nil
	if x.pid then for key in pairs(d.on) do if g.charIndex[key] == x.pid then d.on[key] = nil end end end
end

function M.SaveTeam(g, d)
	local no = E.TeamNameNo(g, d.tid, d.name)
	if no then ns.Print(M.Why(no)); return end
	local add, del = {}, {}
	for key, m in pairs(d.on) do if not d.was[key] then add[#add + 1] = m end end
	for key in pairs(d.was) do if not d.on[key] then del[#del + 1] = key end end
	table.sort(add, function(a, b) return a.name < b.name end)
	table.sort(del)
	local sids = d.forSet and { d.forSet } or {}
	for _, s in ipairs(d.tid and E.TeamSets(g, d.tid) or {}) do sids[#sids + 1] = s.id end
	M.AskSpots(g, sids, draftList(g, d), nil, L["Save team"], function()
		local e, why = ns.Record("SaveTeam", d.tid, d.name, add, del)
		if not e and why ~= "no-change" then ns.Print(M.Why(why)); M.Dirty(); return false end
		if e then ns.Print(string.format(L["%s saved."], e.name)) end
		if d.forSet and e then
			local a = act("AssignTeam", d.forSet, e.team)
			if a then ns.Print(C.Describe(G(), a)) end
		end
		M.tm = nil
		M.Open(d.forSet and "sets" or "teams")
	end)
end

-- How many people outside the List Sets a search on the page lists
M.FIND_MAX = 20
function M.TeamPage(b, g)
	local d = M.tm
	if not d or not canAct() then M.tab = "teams"; M.pinBotH = 0; return M.TeamsPage(b, g) end
	b:Row(28)
	b:Button(L["Back"], function() M.tm = nil; M.Open(d.forSet and "sets" or "teams") end, { h = 26, tip = L["Back, without saving"] })
	b:Text(d.tid and g.teams[d.tid] and g.teams[d.tid].name or L["New team"], { font = "heading", color = T.gold })
	b:EndRow()
	b:BoxStart("panel", { gap = 12 })
	b:Label(L["Team name"], T.dim, { after = 3 })
	b:Row(28)
	b:Edit(d.name or "", function(t) d.name = t end, { w = 260, keep = true, id = "team name" })
	b:EndRow()
	b:BoxEnd()
	local on = draftList(g, d)
	local here = {}
	for _, x in ipairs(on) do here[x.pid or x.key] = true end
	b:BoxStart("group", { gap = 12 })
	b:Row(28)
	b:Text(L["Who's on it"], { font = "section" })
	b:InfoTip(L["Who's on it"], L["Someone can be on more than one team, with their own spots for each. For someone with alts, pick which of their characters this team gets."])
	b:Text(#on == 1 and L["1 Player"] or string.format(L["%d Players"], #on), { color = T.dim, font = "small" })
	b:Edit(d.find, function(t) d.find = t; M.Dirty() end, { w = 180, right = true, keep = true, id = "team find", hint = L["Find or add a name"] })
	b:Button(L["Add by rank"], function(self)
		local items = { { title = true, text = L["Add everyone of a rank"] } }
		for _, rk in ipairs(ns.Ranks()) do
			items[#items + 1] = { text = string.format(L["%s (%d)"], rk.name, rk.count), disabled = rk.count == 0, fn = function()
				for _, m in ipairs(guildPick(g, { ranks = { [rk.n] = true } })) do
					-- not an alt whose main is in the same rank, as their guild note says
					if not m.altOf and not here[m.pid or m.key] then
						d.on[E.Key(m.name)] = { name = m.name, class = m.pid and E.PlayerClass(g, m.pid) or m.class }
					end
				end
				M.Dirty()
			end }
		end
		UI.Menu(self, items, 220, nil, { maxH = 320 })
	end, { h = 26, right = true })
	b:EndRow()
	local others = {}
	for _, t in ipairs(E.TeamsInOrder(g)) do if t.id ~= d.tid then others[#others + 1] = t end end
	local find = d.find:match("^%s*(.-)%s*$"):lower()
	local function fits(name) return find == "" or name:lower():find(find, 1, true) ~= nil end
	local function row(x, ticked)
		b:Row(26)
		b:Check(UI.ClassName(x.label, x.pid and E.PlayerClass(g, x.pid) or x.class), ticked, function(v)
			if v then d.on[x.key] = { name = x.name, class = x.class } else draftOff(g, d, x) end
			M.Dirty()
		end, { w = 210 })
		local also = {}
		for _, t in ipairs(others) do
			if x.pid and E.TeamPlayers(g, t.id)[x.pid] or t.who[x.key] then also[#also + 1] = t.name end
		end
		if #also > 0 then b:Dim(string.format(L["Also on %s"], C.AndList(also))) end
		if ticked and x.pid and #E.Alts(g, x.pid) > 0 then
			b:Button(string.format(L["Brings %s"], UI.ClassName(x.name, x.class)), function(self)
				local pl = g.players[x.pid]
				local items = { { title = true, text = L["Who they bring"] } }
				local chars = E.Alts(g, x.pid)
				table.insert(chars, 1, pl.chars[pl.main])
				for _, c in ipairs(chars) do
					items[#items + 1] = { text = UI.ClassName(c.name, c.class), radio = true, checked = E.Key(c.name) == x.key, fn = function()
						draftOff(g, d, x)
						d.on[E.Key(c.name)] = { name = c.name, class = c.class }
						M.Dirty()
					end }
				end
				UI.Menu(self, items, 220)
			end, { h = 24, right = true, icon = UI.ICON.down, iconSize = 10 })
		end
		b:EndRow()
	end
	-- someone matches by any of their characters' names
	local function known(pid)
		for _, c in pairs(g.players[pid].chars) do if fits(c.name) then return true end end
		return false
	end
	b:Label(L["On the team"], T.P, { after = 2 })
	local shown = 0
	for _, x in ipairs(on) do if x.pid and known(x.pid) or fits(x.name) then row(x, true); shown = shown + 1 end end
	if shown == 0 then b:Dim(#on == 0 and L["Nobody yet. Check a name below."] or L["Nobody on the team has that in their name."]) end
	b:Gap(4)
	-- everyone on a List Set who isn't on the team; with something in Find, the rest of the guild too
	local onList, off, more = {}, {}, {}
	for _, s in pairs(g.listSets) do if not s.deleted and not s.gone then for pid in pairs(s.members) do onList[pid] = true end end end
	for pid, pl in pairs(g.players) do
		if not here[pid] and not pl.into and (onList[pid] or find ~= "") and known(pid) then
			local c = pl.chars[pl.main]
			local t = onList[pid] and off or more
			if c then t[#t + 1] = { pid = pid, key = pl.main, name = c.name, class = c.class, label = c.name } end
		end
	end
	local exact = false
	if find ~= "" then
		for key, m in pairs(ns.roster) do
			if not g.charIndex[key] and not here[key] and fits(m.name) then more[#more + 1] = { key = key, name = m.name, class = m.class, label = m.name } end
		end
		local key = E.Key(d.find)
		exact = g.charIndex[key] ~= nil or here[key] ~= nil or ns.roster[key] ~= nil
	end
	local function byLabel(a, c) return a.label < c.label end
	table.sort(off, byLabel)
	table.sort(more, byLabel)
	b:Label(L["Not on the team"], T.dim, { after = 2 })
	for _, x in ipairs(off) do row(x, false) end
	for i, x in ipairs(more) do if i <= M.FIND_MAX then row(x, false) end end
	if #more > M.FIND_MAX then b:Dim(string.format(L["%d more in the guild. Type more of the name."], #more - M.FIND_MAX)) end
	if find ~= "" and not exact then
		if find:find("[%s%-]") then
			local name = E.Display(d.find)
			b:Button(string.format(L["Add %s"], name), function() d.on[E.Key(name)] = { name = name }; d.find = ""; M.Dirty() end, { h = 26, icon = UI.ICON.plus, iconSize = 12,
				tip = L["Someone CrownFall doesn't know yet. They get a spot on the team's Lists when you save."] })
		elseif #off + #more == 0 then b:Dim(L["Nobody by that name. For someone new, type their full name."]) end
	elseif #off + #more == 0 then b:Dim(L["Everyone on your Lists is on it."]) end
	b:BoxEnd()
	-- Save team stays put under the page while the names scroll, as the Lists' own buttons do (decision 176)
	local foot = win.pinBottom
	foot:Begin()
	foot:Row()
	foot:Button(L["Save team"], function() M.SaveTeam(g, d) end, { style = "primary", h = 28, disabled = fight(), why = WHY.combat })
	foot:Button(L["Cancel"], function() M.tm = nil; M.Open(d.forSet and "sets" or "teams") end, { h = 28 })
	foot:EndRow()
	foot:End()
	M.pinBotH = math.floor(foot.content:GetHeight() + 0.5)
end

-- ---------------------------------------------------------------- New List Set's page

-- How a new List Set's Lists start (decision 107)
function M.StartRule(how)
	if how == "paste" then return L["Weapon keeps the pasted order, Armor is Weapon reversed, and Tier is shuffled on its own."] end
	return L["Weapon is shuffled, Armor is Weapon reversed, and Tier is shuffled on its own."]
end

-- The raid or dungeon a new List Set is for (decision 125): the one picked; until one is, the dungeon or raid you're
-- in, else the copied List Set's; else none yet, and it waits for a pick (decision 136: "Not listed" is gone). Named as
-- the Group Finder names it. A raid CrownFall knows only by name has no number yet.
function M.SetInstance(g, st)
	if st.inst == false then return nil end
	if type(st.inst) == "table" then return st.inst end
	local here = Raid.Dungeon()
	if here then
		for _, c in ipairs(Raid.InstanceChoices()) do if c.id == here.id then return { id = c.id, name = c.name } end end
		return { id = here.id, name = here.name }
	end
	local src = st.how == "copy" and st.from and g.listSets[st.from]
	if src and src.inst then return { id = src.inst.id, name = src.inst.name, test = src.inst.test } end
	return nil
end
-- What a new List Set saves (decision 127): a dungeon picked to test in carries the test mark
function M.SaveInstance(g, st)
	local inst = M.SetInstance(g, st)
	if inst and M.IsDungeon(inst) then return { id = inst.id, name = inst.name, test = true } end
	return inst
end

-- Is a List Set's instance a dungeon (decision 126): the Group Finder lists it as one, or it's the dungeon you're in
function M.IsDungeon(inst)
	if not inst then return false end
	if inst.test then return true end
	if inst.id == nil then return false end
	for _, c in ipairs(Raid.InstanceChoices()) do if c.id == inst.id then return not c.raid end end
	local here = Raid.Dungeon()
	return here ~= nil and here.id == inst.id and here.type == "party"
end

-- Long lists (decision 126): past this many, a menu has a find box and stops growing at MENU_TALL, scrolling below
local FIND_PAST, MENU_TALL = 8, 320
local function matches(name, q)
	q = (q or ""):lower():match("^%s*(.-)%s*$")
	return q == "" or name:lower():find(q, 1, true) ~= nil
end

-- Pick it (decisions 125, 126, 136): one list of raids, each once: the ones CrownFall knows by name and the Group
-- Finder's, with where you're standing and the copied List Set's among them. Then, under a line, Test in a dungeon...,
-- which opens a second step with its dungeons (the one you're in first). Long lists get a find box (decision 126).
-- Shweep, 8 Dec: "as for raids that terminology is not easy to understand", then "no need for Another Raid".
function M.RaidChoices(g, st)
	local cur = M.SetInstance(g, st)
	local raids = {}
	for _, c in ipairs(Raid.InstanceChoices()) do if c.raid then raids[#raids + 1] = { id = c.id, name = c.name } end end
	-- one already there by number, or by name when either has no number yet, isn't listed twice
	local function merge(x)
		for _, c in ipairs(raids) do
			if x.id ~= nil and c.id ~= nil then
				if x.id == c.id then return end
			elseif E.SameRaid(c.name, x.name) then
				if c.id == nil then c.id = x.id end
				return
			end
		end
		raids[#raids + 1] = { id = x.id, name = x.name }
	end
	-- a raid known by name whose number a List Set has learned at its first Raid there: new picks get the number
	for _, s in pairs(g.listSets) do
		if not s.deleted and type(s.inst) == "table" and s.inst.id ~= nil and not s.inst.test then
			for _, c in ipairs(raids) do if c.id == nil and E.SameRaid(c.name, s.inst.name) then c.id = s.inst.id end end
		end
	end
	local here = Raid.Dungeon()
	if here and here.type == "raid" then merge({ id = here.id, name = Raid.GFName(here.id) or here.name }) end
	if cur and not E.IsAllRaids(cur) and not M.IsDungeon(cur) then merge(cur) end
	table.sort(raids, function(a, b) return a.name:lower() < b.name:lower() end)
	return raids, cur
end
function M.InstanceItems(anchor, g, st)
	local raids, cur = M.RaidChoices(g, st)
	local curTest = M.IsDungeon(cur)
	local function isCur(c)
		if not cur or curTest then return false end
		if cur.id ~= nil and c.id ~= nil then return cur.id == c.id end
		return E.SameRaid(cur.name, c.name)
	end
	-- one of a group, so round with a dot (decision 142; Shweep, 8 Dec: "shouldn't these be radio buttons, you can
	-- only pick one"), as every one-pick menu is
	local items = { { title = true, text = L["Raid"] } }
	-- st.change: another raid for a List Set there already (decision 213), not a pick for a new one
	local function pick(inst)
		if st.change then st.change(inst) else st.inst = inst end
		M.Dirty()
	end
	-- one List Set for every raid, first (decision 213; asked for on CurseForge)
	if matches(L["All raids"], st.findRaid) then
		items[#items + 1] = { text = L["All raids"], checked = E.IsAllRaids(cur), radio = true, fn = function() pick(E.AllRaids()) end,
			tip = L["For every raid that doesn't have a List Set of its own."] }
	end
	for _, c in ipairs(raids) do
		if matches(c.name, st.findRaid) then
			items[#items + 1] = { text = c.name, checked = isCur(c), radio = true, fn = function() pick({ id = c.id, name = c.name }) end }
		end
	end
	if #items == 1 then items[#items + 1] = { note = true, text = L["No raid matches."] } end
	-- one officer can delete a List Set for testing, so a guild's own never turns into one
	if st.change then return items, #raids end
	items[#items + 1] = { rule = true }
	if curTest then
		items[#items + 1] = { text = string.format(L["%s (test)"], cur.name), checked = true, radio = true, fn = function() st.inst = { id = cur.id, name = cur.name }; M.Dirty() end }
	end
	items[#items + 1] = { text = L["Test in a dungeon..."], fn = function() M.DungeonMenu(anchor, g, st) end }
	return items, #raids
end
function M.InstanceMenu(anchor, g, st)
	st.findRaid = ""
	local _, raids = M.InstanceItems(anchor, g, st)
	local opts = { maxH = MENU_TALL }
	if raids > FIND_PAST then opts.find = { text = "", hint = L["Find a raid"], fn = function(t) st.findRaid = t end } end
	UI.LiveMenu(anchor, function() return (M.InstanceItems(anchor, g, st)) end, 280, opts)
end

-- The second step (decision 126): a dungeon to test in, the one you're in first, then the Group Finder's; Back
function M.DungeonMenu(anchor, g, st)
	st.findDungeon = ""
	local function make()
		local cur = M.SetInstance(g, st)
		local items = { { title = true, text = L["Test in a dungeon"] } }
		local function add(c)
			if not matches(c.name, st.findDungeon) then return end
			items[#items + 1] = { text = c.name, checked = cur ~= nil and cur.id == c.id, radio = true,
				fn = function() st.inst = { id = c.id, name = c.name }; M.Dirty() end }
		end
		local here = Raid.Dungeon()
		local hereId = here and here.type == "party" and here.id
		if hereId then
			local named
			for _, c in ipairs(Raid.InstanceChoices()) do if c.id == hereId then named = c end end
			add(named or { id = here.id, name = here.name })
		end
		for _, c in ipairs(Raid.InstanceChoices()) do
			if not c.raid and c.id ~= hereId then add(c) end
		end
		if #items == 1 then items[#items + 1] = { note = true, text = L["No dungeon matches."] } end
		items[#items + 1] = { text = L["Back"], fn = function() M.InstanceMenu(anchor, g, st) end }
		return items
	end
	local n = 0
	for _, c in ipairs(Raid.InstanceChoices()) do if not c.raid then n = n + 1 end end
	local opts = { maxH = MENU_TALL }
	if n > FIND_PAST then opts.find = { text = "", hint = L["Find a dungeon"], fn = function(t) st.findDungeon = t end } end
	UI.LiveMenu(anchor, make, 280, opts)
end

function M.NewSetPage(b, g)
	if not canAct() then M.tab = "sets"; return M.SetsPage(b, g) end
	M.ns = M.ns or { how = "paste", name = "", text = "", ranks = {}, skip = {} }
	local st = M.ns
	st.ranks, st.skip = st.ranks or {}, st.skip or {}
	if st.how ~= "copy" and st.how ~= "guild" and not (st.how == "team" and next(g.teams)) then st.how = "paste" end
	b:Row(28)
	b:Button(L["Back"], function() M.ns = nil; M.Open("sets") end, { h = 26, tip = L["Back to the List Sets"] })
	b:Text(L["New List Set"], { font = "heading", color = T.gold })
	b:EndRow()
	b:BoxStart("panel", { gap = 12 })
	-- decision 125: the raid or dungeon it's for, from the game's Group Finder and the raids CrownFall knows by name
	-- (decision 136), wherever you make it. One has to be picked: no "Not listed"
	-- decision 155 (Shweep, 9 Dec: "should it maybe be after the button so it can somewhat autofill listset name with
	-- the name of the raid and let you modify that if you wish?"): the raid first, then the List Set's name, which
	-- follows the raid until you type your own. What the pick does is in the button's tooltip, not a line under it
	local inst = M.SetInstance(g, st)
	if inst and (st.name == nil or st.name == "" or st.name == st.autoName) then
		st.name = E.FreeSetName(g, C.InstName(inst)) or ""
		st.autoName = st.name
	end
	b:Label(L["Raid"], T.dim, { after = 3 })
	b:Row(28)
	local test = M.IsDungeon(inst)
	local iname = inst and C.InstName(inst)
	b:Button(inst and (test and string.format(L["%s (test)"], iname) or iname) or L["Pick a raid"], function(self) M.InstanceMenu(self, g, st) end,
		{ w = 260, h = 26, tip = inst and (test and string.format(L["This List Set is for testing. Starting a Raid in %s picks it."], inst.name)
			or E.IsAllRaids(inst) and L["Starting a Raid in any raid picks this List Set, unless that raid has its own."]
			or string.format(L["Starting a Raid in %s picks this List Set."], inst.name))
			or L["The raid it's for. Starting a Raid there picks this List Set."] })
	b:EndRow()
	b:Label(L["List Set name"], T.dim, { after = 3 })
	b:Row(28)
	b:Edit(st.name or "", function(t) st.name = t end, { w = 260, keep = true, id = "set name", hint = L["Fills in when you pick a raid"] })
	b:EndRow()
	-- a line above Start from (decision 155; Shweep, 9 Dec: "and maybe an hr above "start from"")
	b:Rule({ color = T.sep })
	b:Label(L["Start from"], T.dim, { after = 4 })
	radio(b, L["A copy of a List Set"], st.how == "copy", function() st.how = "copy" end)
	radio(b, L["Pasted names"], st.how == "paste", function() st.how = "paste" end)
	radio(b, L["The guild's ranks"], st.how == "guild", function() st.how = "guild" end)
	if next(g.teams) then radio(b, L["A raid team"], st.how == "team", function() st.how = "team" end) end
	-- no import here (decision 147; Shweep, 9 Dec: "remove import for list sets, agreed"): a CrownFall string brings
	-- back the whole Log, not one List Set, so it lives under Settings, Export
	b:BoxEnd()
	b:BoxStart("group", { gap = 12 })
	local create, rule, team
	if st.how == "copy" then
		b:Dim(L["The same Players, in the same order on every List."])
		for _, s in ipairs(E.SetsInOrder(g, false)) do
			radio(b, s.name, st.from == s.id, function() st.from = s.id end)
		end
		-- the copy shows the same raid team, if it has one (decision 220)
		team = st.from and E.TeamOf(g, st.from)
		create = function() return act("CopySet", st.from, st.name, M.SaveInstance(g, st) or false) end
	elseif st.how == "paste" then
		b:Row()
		b:Button(L["Paste names..."], function()
			D.Paste(L["Paste names"], L["One name per line, top first. Numbers in front are fine."], L["Check the names"], function(t) st.text = t or ""; M.Dirty() end)
		end)
		b:Check(L["Shuffle them"], st.shuffle and true or false, function(on) st.shuffle = on; M.Dirty() end)
		b:EndRow()
		local p = pastedPreview(g, st.text or "")
		local function names(label, color, list)
			if #list == 0 then return end
			b:Label(label, color, { after = 2 })
			b:Text(table.concat(list, ", "), { font = "small" })
		end
		names(L["Already in CrownFall"], T.P, p.known)
		names(L["Alts, counted as their Player"], T.O, p.alts)
		names(L["New Players"], T.gold, p.new)
		names(L["Listed twice, counted once"], T.dim, p.twice)
		names(L["First names two Players share. Paste them with last names."], T.red, p.firstOnly)
		names(L["Not names"], T.red, p.bad)
		b:Text(string.format(L["%d Players."], #p.list), { font = "bold" })
		rule = M.StartRule(st.shuffle and "shuffle" or "paste")
		create = function()
			if #p.list == 0 then ns.Print(L["Paste some names first."]); return end
			return act("CreateSet", st.name, M.SaveInstance(g, st), nil, p.list, st.shuffle and "shuffle" or "paste")
		end
	elseif st.how == "guild" then
		b:Dim(L["Check one or more ranks, then uncheck alts and anyone who no longer raids."])
		for _, rk in ipairs(ns.Ranks()) do
			b:Check(string.format(L["%s (%d)"], rk.name, rk.count), st.ranks[rk.n] and true or false, function(on) st.ranks[rk.n] = on or nil; M.Dirty() end)
		end
		local pick = guildPick(g, st)
		local list = {}
		-- ticked unless unticked; someone whose guild note says they're an alt of a ticked member starts unticked
		local function ticked(m)
			if st.skip[m.key] ~= nil then return not st.skip[m.key] end
			return not (m.altOf and st.skip[m.altOf.key] ~= true)
		end
		for _, m in ipairs(pick) do
			local on = ticked(m)
			b:Indent(20)
			b:Check(UI.ClassName(m.name, m.class), on, function(v) st.skip[m.key] = not v; M.Dirty() end)
			if m.altOf then
				b:Indent(46)
				b:Dim(string.format(L["Their guild note says they're an alt of %s."], m.altOf.name))
			end
			b:Indent(0)
			if on then list[#list + 1] = { name = m.name, class = m.class } end
		end
		b:Text(string.format(L["%d Players."], #list), { font = "bold" })
		rule = M.StartRule("guild")
		create = function()
			if #list == 0 then ns.Print(L["Check a rank first."]); return end
			return act("CreateSet", st.name, M.SaveInstance(g, st), nil, list, "guild")
		end
	elseif st.how == "team" then
		b:Dim(L["Everyone on the team goes on it, and its Lists only show that team."])
		local teams = E.TeamsInOrder(g)
		if not g.teams[st.team or ""] then st.team = #teams == 1 and teams[1].id or nil end
		for _, t in ipairs(teams) do
			radio(b, string.format(L["%s (%d)"], t.name, E.TeamSize(g, t.id)), st.team == t.id, function() st.team = t.id end)
		end
		team = g.teams[st.team or ""]
		local list = team and E.TeamList(g, team.id) or {}
		if team then
			local names = {}
			for i, m in ipairs(list) do
				local main = m.pid and E.PlayerName(g, m.pid)
				names[i] = main and main ~= m.name and string.format(L["%s (alt of %s)"], m.name, main) or m.name
			end
			if #names > 0 then b:Text(table.concat(names, ", "), { font = "small" }) end
			b:Text(string.format(L["%d Players."], #list), { font = "bold" })
			rule = M.StartRule("guild")
		end
		create = function()
			if not team then ns.Print(L["Pick a raid team first."]); return end
			if #list == 0 then ns.Print(L["Nobody is on that raid team yet."]); return end
			return act("CreateSet", st.name, M.SaveInstance(g, st), nil, list, "guild")
		end
	end
	b:BoxEnd()
	-- decision 107: how the Lists start, before Create, and again once it's made
	if rule then
		b:BoxStart("notice", { gap = 4 })
		b:Text(L["How the Lists start"], { font = "bold" })
		b:Text(rule, { font = "small" })
		b:BoxEnd()
	end
	b:Row(28)
	if create then
		b:Button(L["Create the List Set"], function()
			if not M.SetInstance(g, st) then ns.Print(L["Pick a raid first."]); return end
			local e = create()
			if e then
				local sid = e.set and e.set.id
				if team then act("AssignTeam", sid, team.id) end
				local text = rule and string.format(L["%s is ready. %s"], e.set.name, rule)
					or string.format(L["%s is ready, with the same Players in the same order on every List."], e.set.name)
				ns.Print(text)
				M.made = { sid = sid, text = text }
				M.ns = nil; M.sid = sid; M.lid = nil; M.Open("lists")
			end
		end, { style = "primary", h = 28, disabled = fight() })
	end
	b:Button(L["Cancel"], function() M.ns = nil; M.Open("sets") end, { h = 28 })
	b:EndRow()
end
