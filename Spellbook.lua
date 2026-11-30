-- Casters of Azeroth by DinX: an own spellbook. A window you drag anywhere and
-- make bigger (more spells fit, the text stays the same size), with a tab per
-- spellbook line (General, your specs), a search box, and per spell its icon,
-- name and rank. Drag a spell to a bar; click it to cast it (your click, one
-- cast). Passive spells and spells you learn later are shown dimmed.
-- The buttons are secure, so the window opens, closes and scrolls out of combat.
local _, ns = ...
local CK = ns.CK
local L = CK.L
local S = CK.Style

local B = CK:NewModule("Spellbook")

local CELL_W, CELL_H, GAP, PAD, SIDE_W, TOP_H = 210, 38, 4, 8, 120, 58
local DEFAULT_W, DEFAULT_H = 700, 440

local function cfg()
	CK.char.spellbook = type(CK.char.spellbook) == "table" and CK.char.spellbook or {}
	return CK.char.spellbook
end

---------------------------------------------------------------------------
-- The spells: { name, sub, icon, id, index, bank, passive, future, flyout, line }
---------------------------------------------------------------------------
function B:Read()
	local lines, spells = {}, {}
	if C_SpellBook and C_SpellBook.GetNumSpellBookSkillLines then
		local bank = Enum.SpellBookSpellBank and Enum.SpellBookSpellBank.Player or 0
		for line = 1, C_SpellBook.GetNumSpellBookSkillLines() do
			local info = C_SpellBook.GetSpellBookSkillLineInfo(line)
			if info and not info.shouldHide then
				lines[#lines + 1] = info.name
				for i = info.itemIndexOffset + 1, info.itemIndexOffset + info.numSpellBookItems do
					local item = C_SpellBook.GetSpellBookItemInfo(i, bank)
					if item and item.name and not item.isOffSpec then
						local T = Enum.SpellBookItemType or {}
						local s = { name = item.name, sub = item.subName, icon = item.iconID, id = item.spellID or item.actionID,
							index = i, bank = bank, line = info.name, passive = item.isPassive,
							future = item.itemType == T.FutureSpell, flyout = item.itemType == T.Flyout }
						if s.future and C_SpellBook.GetSpellBookItemLevelLearned then
							local ok, lvl = pcall(C_SpellBook.GetSpellBookItemLevelLearned, i, bank)
							s.level = ok and CK.Safe(lvl, nil) or nil
						end
						spells[#spells + 1] = s
					end
				end
			end
		end
	elseif GetNumSpellTabs then
		for tab = 1, GetNumSpellTabs() do
			local name, _, offset, num = GetSpellTabInfo(tab)
			lines[#lines + 1] = name
			for i = offset + 1, offset + num do
				local kind, id = GetSpellBookItemInfo(i, BOOKTYPE_SPELL)
				local spellName, sub = GetSpellBookItemName(i, BOOKTYPE_SPELL)
				if spellName then
					spells[#spells + 1] = { name = spellName, sub = sub, icon = GetSpellBookItemTexture(i, BOOKTYPE_SPELL),
						id = id, index = i, bank = BOOKTYPE_SPELL, line = name,
						passive = IsPassiveSpell and IsPassiveSpell(i, BOOKTYPE_SPELL) or false,
						future = kind == "FUTURESPELL", flyout = kind == "FLYOUT" }
				end
			end
		end
	end
	self.lines, self.spells = lines, spells
	return spells
end

-- the spells to show: the tab you picked and the search text
function B:Shown()
	local c = cfg()
	local q = (self.query or ""):lower()
	local out = {}
	for _, s in ipairs(self.spells or {}) do
		if (not c.line or c.line == s.line) and (q == "" or s.name:lower():find(q, 1, true)) then
			if not (c.hideFuture and s.future) then out[#out + 1] = s end
		end
	end
	return out
end

---------------------------------------------------------------------------
-- Window
---------------------------------------------------------------------------
local function cellButton(parent, i)
	local b = CreateFrame("Button", "CasterKitSpellbookCell" .. i, parent, "SecureActionButtonTemplate,BackdropTemplate")
	b:SetSize(CELL_W, CELL_H)
	b:RegisterForClicks("AnyUp")
	b:RegisterForDrag("LeftButton")
	S:Backdrop(b, 0.6)
	b.icon = b:CreateTexture(nil, "ARTWORK")
	b.icon:SetSize(CELL_H - 6, CELL_H - 6)
	b.icon:SetPoint("LEFT", 3, 0)
	b.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	b.cd = CreateFrame("Cooldown", nil, b, "CooldownFrameTemplate")
	b.cd:SetAllPoints(b.icon)
	b.cd:SetDrawEdge(false)
	b.name = S:Font(b, 12)
	b.name:SetPoint("TOPLEFT", b.icon, "TOPRIGHT", 6, -2)
	b.name:SetPoint("RIGHT", -4, 0)
	b.name:SetJustifyH("LEFT")
	b.name:SetWordWrap(false)
	b.sub = S:Font(b, 10)
	b.sub:SetPoint("BOTTOMLEFT", b.icon, "BOTTOMRIGHT", 6, 2)
	b.sub:SetPoint("RIGHT", -4, 0)
	b.sub:SetJustifyH("LEFT")
	b.sub:SetWordWrap(false)
	b.sub:SetTextColor(unpack(S.colors.muted))
	b:SetScript("OnEnter", function(self) B:Tooltip(self) end)
	b:SetScript("OnLeave", GameTooltip_Hide)
	b:SetScript("OnDragStart", function(self) B:PickUp(self.spell) end)
	return b
end

function B:Build()
	local f = CreateFrame("Frame", "CasterKitSpellbook", UIParent, "BackdropTemplate")
	S:Backdrop(f)
	f:SetFrameStrata("HIGH")
	f:SetToplevel(true)
	f:EnableMouse(true)
	f:SetMovable(true)
	f:SetClampedToScreen(true)
	f:Hide()
	-- title bar: drag to move
	local title = CreateFrame("Frame", nil, f)
	title:SetPoint("TOPLEFT")
	title:SetPoint("TOPRIGHT")
	title:SetHeight(26)
	title:EnableMouse(true)
	title:RegisterForDrag("LeftButton")
	title:SetScript("OnDragStart", function() f:StartMoving() end)
	title:SetScript("OnDragStop", function()
		f:StopMovingOrSizing()
		local l, t = f:GetLeft(), f:GetTop()
		if l and t then CK.char.points.spellbook = { "TOPLEFT", "UIParent", "BOTTOMLEFT", math.floor(l + 0.5), math.floor(t + 0.5) } end
	end)
	f.title = S:Font(title, 14)
	f.title:SetPoint("LEFT", PAD, 0)
	f.title:SetText(L["Spellbook"])
	f.title:SetTextColor(unpack(S.colors.accent))
	local close = CreateFrame("Button", nil, title, "BackdropTemplate")
	S:Backdrop(close, 1)
	close:SetSize(20, 20)
	close:SetPoint("RIGHT", -4, 0)
	close.t = S:Font(close, 12)
	close.t:SetPoint("CENTER")
	close.t:SetText("x")
	close:SetScript("OnClick", function() B:Toggle(false) end)

	-- search
	local search = CreateFrame("EditBox", nil, f, "BackdropTemplate")
	S:Backdrop(search, 1)
	search:SetSize(220, 22)
	search:SetPoint("TOPLEFT", PAD + SIDE_W, -30)
	search:SetFont(S.font, 12, "")
	search:SetTextInsets(6, 6, 0, 0)
	search:SetAutoFocus(false)
	search:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
	search:SetScript("OnTextChanged", function(self)
		B.query = self:GetText()
		B.offset = 0
		B:Render()
	end)
	f.search = search
	f.hint = S:Font(f, 10)
	f.hint:SetPoint("LEFT", search, "RIGHT", 8, 0)
	f.hint:SetTextColor(unpack(S.colors.muted))
	f.hint:SetText(L["Search. Drag a spell to a bar; click to cast."])

	-- tabs on the left (made in Render)
	f.tabs = {}
	-- the grid
	f.grid = CreateFrame("Frame", nil, f)
	f.grid:SetPoint("TOPLEFT", PAD + SIDE_W, -TOP_H)
	f.grid:SetPoint("BOTTOMRIGHT", -PAD, PAD + 14)
	f.grid:EnableMouseWheel(true)
	f.grid:SetScript("OnMouseWheel", function(_, d) B:Scroll(-d) end)
	f.cells = {}
	f.page = S:Font(f, 10)
	f.page:SetPoint("BOTTOMRIGHT", -PAD - 16, PAD)
	f.page:SetTextColor(unpack(S.colors.muted))

	-- bigger window = more spells (the text keeps its size)
	local sizing = S:Sizing(f, "spellbook", { default = { DEFAULT_W, DEFAULT_H }, min = { 460, 260 }, max = { 1600, 1100 },
		apply = function(w, h)
			if InCombatLockdown() then return end
			f:SetSize(w or DEFAULT_W, h or DEFAULT_H)
			B:Render()
		end })
	if not S:SavedSize("spellbook") then f:SetSize(DEFAULT_W, DEFAULT_H) end
	sizing.parent = f
	sizing.save = function() end
	S:AddSizeGrip(f, sizing)
	tinsert(UISpecialFrames, "CasterKitSpellbook")
	S:Scaled(f, nil, function(fr) CK.char.points.spellbook = S:PointOf(fr) end)
	local pt = CK.char.points.spellbook
	if type(pt) == "table" and pt[1] then f:SetPoint(pt[1], UIParent, pt[3], pt[4], pt[5]) else f:SetPoint("CENTER", 0, 40) end
	self.frame = f
end

function B:Tab(i)
	local f = self.frame
	local t = f.tabs[i]
	if t then return t end
	t = CreateFrame("Button", nil, f, "BackdropTemplate")
	S:Backdrop(t, 0.8)
	t:SetSize(SIDE_W - 6, 22)
	t:SetPoint("TOPLEFT", PAD, -30 - (i - 1) * 26)
	t.text = S:Font(t, 11)
	t.text:SetPoint("LEFT", 6, 0)
	t.text:SetPoint("RIGHT", -4, 0)
	t.text:SetJustifyH("LEFT")
	t.text:SetWordWrap(false)
	t:SetScript("OnClick", function(self)
		cfg().line = self.line
		B.offset = 0
		B:Render()
	end)
	f.tabs[i] = t
	return t
end

-- how many cells fit (the window's size decides)
function B:Fit()
	local f = self.frame
	local w = (f:GetWidth() or DEFAULT_W) - PAD * 2 - SIDE_W
	local h = (f:GetHeight() or DEFAULT_H) - TOP_H - PAD - 14
	local cols = math.max(1, math.floor((w + GAP) / (CELL_W + GAP)))
	local rows = math.max(1, math.floor((h + GAP) / (CELL_H + GAP)))
	return cols, rows
end

function B:Scroll(d)
	if InCombatLockdown() then return end
	local cols, rows = self:Fit()
	local total = #self:Shown()
	local maxOff = math.max(0, math.ceil(total / cols) - rows)
	self.offset = math.max(0, math.min(maxOff, (self.offset or 0) + d))
	self:Render()
end

-- secure attributes: out of combat only
function B:Render()
	local f = self.frame
	if not (f and f:IsShown()) or InCombatLockdown() then return end
	local c = cfg()
	-- tabs: All, then each line
	local tabs = { { label = L["All"], line = nil } }
	for _, n in ipairs(self.lines or {}) do tabs[#tabs + 1] = { label = n, line = n } end
	for i, d in ipairs(tabs) do
		local t = self:Tab(i)
		t.line = d.line
		t.text:SetText(d.label)
		local on = c.line == d.line
		t.text:SetTextColor(unpack(on and S.colors.accent or S.colors.text))
		t:SetBackdropBorderColor(unpack(on and S.colors.accent or { 0, 0, 0, 1 }))
		t:Show()
	end
	for i = #tabs + 1, #f.tabs do f.tabs[i]:Hide() end
	if c.line and not tContains(self.lines or {}, c.line) then c.line = nil end

	local list = self:Shown()
	local cols, rows = self:Fit()
	local per = cols * rows
	local first = (self.offset or 0) * cols
	for i = 1, per do
		local b = f.cells[i] or cellButton(f.grid, i)
		f.cells[i] = b
		local col, row = (i - 1) % cols, math.floor((i - 1) / cols)
		b:ClearAllPoints()
		b:SetPoint("TOPLEFT", f.grid, "TOPLEFT", col * (CELL_W + GAP), -row * (CELL_H + GAP))
		local s = list[first + i]
		b.spell = s
		if s then
			b.icon:SetTexture(s.icon)
			b.name:SetText(s.name)
			local sub = s.sub
			if s.future then sub = s.level and L["Learn at level %d"]:format(s.level) or L["Not learned yet"]
			elseif s.passive then sub = (sub and sub ~= "" and (sub .. " · ") or "") .. L["Passive"] end
			b.sub:SetText(sub or "")
			local dim = s.passive or s.future or s.flyout
			b.icon:SetDesaturated(s.future and true or false)
			b:SetAlpha(dim and 0.6 or 1)
			if dim or not s.id then
				b:SetAttribute("type", nil)
			else
				b:SetAttribute("type", "spell")
				b:SetAttribute("spell", s.id)
			end
			b:Show()
		else
			b:SetAttribute("type", nil)
			b:Hide()
		end
	end
	for i = per + 1, #f.cells do
		f.cells[i]:SetAttribute("type", nil)
		f.cells[i]:Hide()
	end
	local pages = math.max(1, math.ceil(#list / per))
	local page = math.floor(first / per) + 1
	f.page:SetText(#list > per and L["%d spells, mouse wheel to scroll (%d/%d)"]:format(#list, page, pages) or L["%d spells"]:format(#list))
	self:UpdateCooldowns()
end

function B:UpdateCooldowns()
	local f = self.frame
	if not (f and f:IsShown()) then return end
	for _, b in ipairs(f.cells) do
		local s = b:IsShown() and b.spell
		if s and s.id and not s.passive and not s.future and C_Spell and C_Spell.GetSpellCooldown then
			local ok, info = pcall(C_Spell.GetSpellCooldown, s.id)
			if ok and type(info) == "table" then pcall(b.cd.SetCooldown, b.cd, info.startTime, info.duration) end
		elseif b.cd.Clear then
			b.cd:Clear()
		end
	end
end

function B:Tooltip(b)
	local s = b.spell
	if not s then return end
	GameTooltip:SetOwner(b, "ANCHOR_RIGHT")
	if s.id and GameTooltip.SetSpellByID then GameTooltip:SetSpellByID(s.id) else GameTooltip:AddLine(s.name, 1, 1, 1) end
	if not (s.passive or s.future or s.flyout) then
		GameTooltip:AddLine(L["Click: cast. Drag: put it on a bar."], 0.4, 0.8, 1, true)
	end
	GameTooltip:Show()
end

-- drag a spell to a bar
function B:PickUp(s)
	if not s or s.passive or s.future then return end
	if C_SpellBook and C_SpellBook.PickupSpellBookItem and s.index then
		pcall(C_SpellBook.PickupSpellBookItem, s.index, s.bank)
	elseif PickupSpellBookItem and s.index then
		pcall(PickupSpellBookItem, s.index, s.bank)
	elseif C_Spell and C_Spell.PickupSpell and s.id then
		pcall(C_Spell.PickupSpell, s.id)
	end
end

-- open or close (on = nil: toggle); out of combat only
function B:Toggle(on)
	if InCombatLockdown() then
		CK:Print(L["The spellbook opens and closes out of combat."])
		return
	end
	if not self.frame then self:Build() end
	local f = self.frame
	if on == nil then on = not f:IsShown() end
	if on then
		self:Read()
		f:Show()
		self:Render()
		f.search:ClearFocus()
	else
		f:Hide()
	end
end

---------------------------------------------------------------------------
-- Your spellbook key (P): optionally opens this one instead of Blizzard's
---------------------------------------------------------------------------
function B:ApplyKey()
	if InCombatLockdown() then return end
	if not self.keyOwner then
		self.keyOwner = CreateFrame("Frame", "CasterKitSpellbookKeys", UIParent)
		local t = CreateFrame("Button", "CasterKitSpellbookToggle", UIParent)
		t:SetScript("OnClick", function() B:Toggle() end)
	end
	ClearOverrideBindings(self.keyOwner)
	if not cfg().replaceKey then return end
	for _, action in ipairs({ "TOGGLESPELLBOOK", "TOGGLEPLAYERSPELLSFRAME" }) do
		for k = 1, select("#", GetBindingKey(action)) do
			local key = select(k, GetBindingKey(action))
			if key and key ~= "" then SetOverrideBindingClick(self.keyOwner, false, key, "CasterKitSpellbookToggle") end
		end
	end
end

function B:OnEnable()
	CK:On("SPELLS_CHANGED", function()
		if self.frame and self.frame:IsShown() then
			self:Read()
			CK:OutOfCombat("spellbook-render", function() self:Render() end)
		end
	end)
	CK:On("SPELL_UPDATE_COOLDOWN", function() self:UpdateCooldowns() end)
	CK:On("UPDATE_BINDINGS", function() CK:OutOfCombat("spellbook-key", function() self:ApplyKey() end) end)
	CK:On("PLAYER_REGEN_DISABLED", function()
		-- closes cleanly before the fight locks it (it cannot close during it)
		if self.frame and self.frame:IsShown() and cfg().closeInCombat ~= false then self.frame:Hide() end
	end)
	CK:Listen("SETTINGS", function(group)
		if group == "spellbook" then CK:OutOfCombat("spellbook-key", function() self:ApplyKey() B:Render() end) end
	end)
	CK:OutOfCombat("spellbook-key", function() self:ApplyKey() end)
end
