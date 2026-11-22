-- Casters of Azeroth by DinX: rotation helper (visual only, never casts anything)
local _, ns = ...
local CK = ns.CK
local S = CK.Style
local LBG = LibStub("LibButtonGlow-1.0", true)

local R = CK:NewModule("Rotation")
R.current = {}

---------------------------------------------------------------------------
-- Racials, shared by every class. Passive ones need nothing.
---------------------------------------------------------------------------
R.racials = {
	burst = { "Berserking", "Blood Fury", "Eureka!" },
	mana = { "Read Leyline", "Cannibalize" },
	escape = { "Escape Artist", "Will of the Forsaken", "Will to Survive", "Every Man for Himself" },
	fall = { "Walk on Air" },
}

---------------------------------------------------------------------------
-- Context handed to class rotations
---------------------------------------------------------------------------
local ctx = {}
R.ctx = ctx

function ctx:Known(name) return CK:Known(name) end

-- Known, castable now (or by the time the current cast/GCD ends), enough mana.
function ctx:Ready(name)
	if not CK:IsActive(name) then return false end
	local usable, noMana = CK:IsUsable(name)
	if noMana or not usable then return false end
	return CK:CooldownRemaining(name) <= self.wait + 0.2
end

function ctx:CooldownRemaining(name) return CK:CooldownRemaining(name) end
function ctx:Buff(name) return CK:FindAura("player", name, "HELPFUL") ~= nil end
-- buffs that run out: while auras are hidden, your last cast tells whether it is still on
local BUFF_TIME = { ["Ice Barrier"] = 60, ["Mana Shield"] = 60, ["Power Word: Shield"] = 30, ["Renew"] = 15,
	["Rejuvenation"] = 12, ["Regrowth"] = 21, ["Ice Armor"] = 1800, ["Frost Armor"] = 1800, ["Mage Armor"] = 1800 }
R.BUFF_TIME = BUFF_TIME

-- true when the buff is absent; while auras are hidden: when your last cast of it
-- has run out (buffs in BUFF_TIME), else false (unknown)
function ctx:Missing(name)
	local a, hidden = CK:FindAura("player", name, "HELPFUL")
	if a then return false end
	if not hidden then return true end
	local d = BUFF_TIME[name]
	if not d then return false end
	local since = CK:SinceCast(name)
	return since == nil or since > d
end
function ctx:BuffRemaining(name) return CK:AuraRemaining("player", name, "HELPFUL") end
function ctx:Debuff(name, mine)
	return CK:FindAura("target", name, mine and "HARMFUL|PLAYER" or "HARMFUL") ~= nil
end
function ctx:DebuffRemaining(name, mine)
	return CK:AuraRemaining("target", name, mine and "HARMFUL|PLAYER" or "HARMFUL")
end

local function lossOfControl()
	if not C_LossOfControl or not C_LossOfControl.GetActiveLossOfControlDataCount then return end
	for i = 1, C_LossOfControl.GetActiveLossOfControlDataCount() do
		local d = C_LossOfControl.GetActiveLossOfControlData(i)
		if d and d.locType and d.locType ~= "SCHOOL_INTERRUPT" and d.locType ~= "DISARM" then
			return d.locType
		end
	end
end

local Safe = CK.Safe

---------------------------------------------------------------------------
-- Distance: official range checks only (no positions)
---------------------------------------------------------------------------
local AUTO_ATTACK = 6603 -- melee range spell, fallback when the 10 yd check is unavailable

-- true when the unit is within about 10 yards (Arcane Explosion / Frost Nova range)
local function isClose(unit)
	local ok, r = pcall(CheckInteractDistance, unit, 3)
	if ok and r ~= nil and not CK.IsSecret(r) then return r and true or false end
	if C_Spell and C_Spell.IsSpellInRange then
		local ok2, r2 = pcall(C_Spell.IsSpellInRange, AUTO_ATTACK, unit)
		if ok2 and r2 ~= nil and not CK.IsSecret(r2) then return r2 == true or r2 == 1 end
	end
	return false
end
R.IsClose = isClose

-- true / false, or nil when unknown (no target, spell without range, hidden value)
function ctx:InRange(name, unit)
	if not (C_Spell and C_Spell.IsSpellInRange) then return end
	local ok, r = pcall(C_Spell.IsSpellInRange, name, unit or "target")
	if not ok or r == nil or CK.IsSecret(r) then return end
	return r == true or r == 1
end

-- Enemies near you and enemies attacking you, from the visible nameplates.
local function countEnemies()
	local near, attackers, hidden = 0, 0, false
	if not (C_NamePlate and C_NamePlate.GetNamePlates) then return near, attackers end
	local ok, plates = pcall(C_NamePlate.GetNamePlates)
	if not ok or type(plates) ~= "table" then return near, attackers end
	for _, plate in ipairs(plates) do
		local u = Safe(plate.namePlateUnitToken or (plate.UnitFrame and plate.UnitFrame.unit))
		if type(u) == "string" and Safe(UnitCanAttack("player", u), false) and not Safe(UnitIsDead(u), false) then
			if isClose(u) then near = near + 1 end
			local onMe = UnitIsUnit(u .. "target", "player")
			if CK.IsSecret(onMe) then hidden = true elseif onMe then attackers = attackers + 1 end
		end
	end
	-- who they attack is hidden in combat: count the enemies close by instead
	if hidden and attackers == 0 then attackers = near end
	return near, attackers
end

-- a / b, or default when either side is secret or b is 0
local function ratio(a, b, default)
	a, b = Safe(a), Safe(b)
	if not a or not b or b <= 0 then return default end
	return a / b
end

local fallStart
function R:BuildContext()
	local now = GetTime()
	ctx.now = now
	ctx.level = UnitLevel("player")
	ctx.inCombat = Safe(UnitAffectingCombat("player"), true)
	ctx.hostile = UnitExists("target") and Safe(UnitCanAttack("player", "target"), false) and not Safe(UnitIsDead("target"), false)
	ctx.targetHealthPct = ctx.hostile and ratio(UnitHealth("target"), UnitHealthMax("target")) or nil
	ctx.targetIsBoss = ctx.hostile and Safe(UnitClassification("target")) == "worldboss"
	ctx.healthPct = ratio(UnitHealth("player"), UnitHealthMax("player"), 1)
	-- the client may hide your health: rules that spend health need to know it
	ctx.healthKnown = type(Safe(UnitHealth("player"), nil)) == "number"
	-- the client may hide your mana too: then the Mana module's estimate stands in
	if CK.Mana then
		ctx.manaPct, ctx.manaKnown = CK.Mana:Pct()
	else
		ctx.manaPct, ctx.manaKnown = ratio(UnitPower("player", 0), UnitPowerMax("player", 0), 1), true
	end
	ctx.moving = (Safe(GetUnitSpeed("player"), 0) or 0) > 0
	local okCount, near, attackers = pcall(countEnemies)
	ctx.nearby = okCount and near or 0
	ctx.attackers = okCount and attackers or 0
	-- AoE: your own toggle, or automatically with 3+ enemies close by
	ctx.autoAoe = CK.char.rotation.autoAoe ~= false and ctx.nearby >= 3
	ctx.aoe = CK.char.rotation.aoe or ctx.autoAoe
	-- nil when hidden in combat: rotations treat "unknown" as "maybe"
	ctx.targetingMe = ctx.hostile and Safe(UnitIsUnit("targettarget", "player"), nil)

	local name, _, _, _, endMS = UnitCastingInfo("player")
	ctx.channeling = false
	if not name then
		name, _, _, _, endMS = UnitChannelInfo("player")
		ctx.channeling = name ~= nil
	end
	name, endMS = Safe(name), Safe(endMS)
	ctx.casting = name
	ctx.castRemaining = (name and endMS) and math.max(0, endMS / 1000 - now) or 0
	ctx.wait = math.max(CK:GCDRemaining(), ctx.castRemaining)

	if IsFalling() then
		fallStart = fallStart or now
		ctx.fallTime = now - fallStart
	else
		fallStart = nil
		ctx.fallTime = 0
	end
	ctx.control = lossOfControl()

	-- what the target is casting (nil when unknown or hidden in combat)
	ctx.targetCasting, ctx.targetInterruptible = nil, false
	if ctx.hostile then
		local ok, tname, _, _, _, _, _, _, notInt = pcall(UnitCastingInfo, "target")
		if not (ok and Safe(tname)) then
			ok, tname, _, _, _, _, _, notInt = pcall(UnitChannelInfo, "target")
		end
		tname = ok and Safe(tname) or nil
		ctx.targetCasting = tname
		-- a hidden "not interruptible" flag counts as interruptible: worst case a wasted kick
		ctx.targetInterruptible = tname ~= nil and Safe(notInt, nil) ~= true
	end
	return ctx
end

---------------------------------------------------------------------------
-- Evaluation: class rotation + racial layer
---------------------------------------------------------------------------
-- Suggestion list entries: { name = "Frostbolt", kind = "hint" | "proc" | "defensive" }
local function push(list, name, kind, front)
	if not name then return end
	for _, e in ipairs(list) do
		if e.name == name then return end
	end
	local e = { name = name, kind = kind or "hint" }
	if front then table.insert(list, 1, e) else list[#list + 1] = e end
end
R.Push = push
R.layers = {} -- fn(ctx, list, push), after the class layer

local function firstReady(names)
	for _, n in ipairs(names) do
		if ctx:Ready(n) then return n end
	end
end

-- Blizzard's own rotation assistant (official, works in combat).
function R:HasBlizzard()
	return C_AssistedCombat and C_AssistedCombat.GetNextCastSpell ~= nil
end

function R:BlizzardNext()
	if not self:HasBlizzard() then return end
	local ok, id = pcall(C_AssistedCombat.GetNextCastSpell, false)
	if ok and id and not CK.IsSecret(id) and id ~= 0 then return CK.GetSpellName(id) end
end

local function layer(fn, ...)
	-- extra layers must never break the main suggestion
	pcall(fn, ...)
end

function R:Evaluate()
	local cfg = CK.char.rotation
	local spec = CK:GetSpec()
	local c = self:BuildContext()
	local list = {}
	-- healer specs (spec.healer) also suggest heals in a group without an enemy target
	local wantTarget = c.hostile or not cfg.onlyHostile or (spec and spec.healer and IsInGroup())
	local useCustom = cfg.source == "custom" or not self:HasBlizzard()

	if wantTarget then
		if useCustom and spec and spec.rotation then
			-- secret values can break a rule in combat: keep what came before it
			local ok, err = pcall(spec.rotation, c, list, push)
			if not ok then
				self.lastError = tostring(err)
				if CK.debug then CK:Print("rotation:", err) end
			end
		end
		local blizz = self:BlizzardNext()
		if blizz and (not useCustom or #list == 0) then push(list, blizz, "hint", true) end
	end

	-- racial layer
	layer(function()
		if c.control then push(list, firstReady(self.racials.escape), "defensive", true) end
		if c.fallTime > 0.8 then push(list, firstReady(self.racials.fall), "defensive", true) end
		if c.manaPct < (c.inCombat and 0.35 or 0.5) then
			local m = firstReady(self.racials.mana)
			if m then push(list, m, "hint", c.inCombat and #list > 0) end
		end
		if c.inCombat and c.hostile and #list > 0 then
			local b = firstReady(self.racials.burst)
			if b then table.insert(list, math.min(2, #list + 1), { name = b, kind = "hint" }) end
		end
	end)

	-- class extras that also apply without a target (e.g. Slow Fall, Blink)
	local def = CK:GetClass()
	if def and def.Always then layer(def.Always, c, list, push) end
	-- other modules (Pets: your minion's health and its return)
	for _, fn in ipairs(self.layers) do layer(fn, c, list, push) end

	return list
end

---------------------------------------------------------------------------
-- Finding the buttons that hold a spell, on any bar addon
---------------------------------------------------------------------------
local BLIZZARD = { "ActionButton", "MultiBarBottomLeftButton", "MultiBarBottomRightButton",
	"MultiBarRightButton", "MultiBarLeftButton", "MultiBar5Button", "MultiBar6Button", "MultiBar7Button" }

local function actionName(slot)
	if not slot or not HasAction(slot) then return end
	local kind, id, sub = GetActionInfo(slot)
	if kind == "spell" then
		return CK.GetSpellName(id)
	elseif kind == "macro" then
		if sub == "spell" then return CK.GetSpellName(id) end
		local sid = GetMacroSpell(id)
		if sid then return CK.GetSpellName(sid) end
		local item = GetMacroItem and GetMacroItem(id)
		return item
	elseif kind == "item" then
		return CK:ItemName(id)
	end
end

R.ActionName = actionName

local function buttonName(btn)
	if btn._state_type then -- LibActionButton
		if btn._state_type == "action" then return actionName(btn._state_action) end
		if btn._state_type == "spell" then return CK.GetSpellName(btn._state_action) end
		return
	end
	if btn.action then return actionName(btn.action) end
end

local map, mapDirty, mapTime = {}, true, 0
function R:RebuildMap()
	wipe(map)
	local seen = {}
	local function add(btn)
		if seen[btn] or not btn:IsVisible() then return end
		seen[btn] = true
		local n = buttonName(btn)
		if n then
			map[n] = map[n] or {}
			table.insert(map[n], btn)
		end
	end
	for _, btn in ipairs(CK.Bars.buttons) do add(btn) end
	for _, libName in ipairs({ "LibActionButton-1.0", "LibActionButton-1.0-ElvUI" }) do
		local lib = LibStub(libName, true)
		if lib and lib.GetAllButtons then
			for btn in pairs(lib:GetAllButtons()) do add(btn) end
		end
	end
	for _, prefix in ipairs(BLIZZARD) do
		for i = 1, 12 do
			local btn = _G[prefix .. i]
			if btn then add(btn) end
		end
	end
	mapDirty = false
	mapTime = GetTime()
end

function R:ButtonsFor(name)
	return map[name]
end

---------------------------------------------------------------------------
-- Glow overlays
---------------------------------------------------------------------------
local function overlay(btn)
	if btn.ckGlow then return btn.ckGlow end
	local f = CreateFrame("Frame", nil, btn)
	f:SetAllPoints()
	f:SetFrameLevel(btn:GetFrameLevel() + 6)
	f.edges = {}
	local t = 2
	local function edge(p1, p2, w, h)
		local tex = f:CreateTexture(nil, "OVERLAY")
		tex:SetTexture(S.flat)
		tex:SetPoint(p1)
		tex:SetPoint(p2)
		if w then tex:SetWidth(w) end
		if h then tex:SetHeight(h) end
		table.insert(f.edges, tex)
	end
	edge("TOPLEFT", "TOPRIGHT", nil, t)
	edge("BOTTOMLEFT", "BOTTOMRIGHT", nil, t)
	edge("TOPLEFT", "BOTTOMLEFT", t, nil)
	edge("TOPRIGHT", "BOTTOMRIGHT", t, nil)
	f:Hide() -- a steady coloured border: nothing blinks
	btn.ckGlow = f
	return f
end

local function setColor(f, c, alpha)
	for _, e in ipairs(f.edges) do e:SetVertexColor(c[1], c[2], c[3], alpha or 1) end
end

local glowing = {} -- btn -> level
local function applyGlow(btn, level)
	local cfg = CK.char.rotation
	local f = overlay(btn)
	if level == "secondary" then
		setColor(f, S.colors.hint, 0.45)
		f:Show()
		if btn.ckLBG and LBG then LBG.HideOverlayGlow(btn); btn.ckLBG = nil end
		return
	end
	local color = level == "proc" and S.colors.proc or (level == "defensive" and S.colors.accent or S.colors.hint)
	if cfg.glowStyle == "blizzard" and LBG then
		LBG.ShowOverlayGlow(btn)
		btn.ckLBG = true
		if level == "hint" then
			f:Hide()
		else
			setColor(f, color, 1)
			f:Show()
		end
	else
		setColor(f, color, 1)
		f:Show()
	end
end

local function clearGlow(btn)
	if btn.ckGlow then
		btn.ckGlow:Hide()
	end
	if btn.ckLBG and LBG then
		LBG.HideOverlayGlow(btn)
		btn.ckLBG = nil
	end
end

function R:UpdateGlows(list)
	local cfg = CK.char.rotation
	local want = {}
	if cfg.glow and list[1] then
		for _, btn in ipairs(self:ButtonsFor(list[1].name) or {}) do want[btn] = list[1].kind end
		if cfg.secondary and list[2] then
			for _, btn in ipairs(self:ButtonsFor(list[2].name) or {}) do
				if not want[btn] then want[btn] = "secondary" end
			end
		end
	end
	for btn, level in pairs(glowing) do
		if want[btn] ~= level then
			clearGlow(btn)
			glowing[btn] = nil
		end
	end
	for btn, level in pairs(want) do
		if glowing[btn] ~= level then
			applyGlow(btn, level)
			glowing[btn] = level
		end
	end
end

function R:ClearAll()
	for btn in pairs(glowing) do clearGlow(btn) end
	wipe(glowing)
end

---------------------------------------------------------------------------
-- Hint frame: next spell + the one after
---------------------------------------------------------------------------
function R:CreateHint()
	local f = CreateFrame("Frame", "CasterKitHint", UIParent)
	f:SetSize(80, 42)

	f.main = S:Icon(f, 40)
	f.main:SetPoint("LEFT")
	f.next = S:Icon(f, 26)
	f.next:SetPoint("BOTTOMLEFT", f.main, "BOTTOMRIGHT", 4, 0)
	f.aoe = S:Font(f, 11)
	f.aoe:SetPoint("BOTTOM", f.main, "TOP", 0, 2)
	f.aoe:SetText("AoE")
	f.aoe:SetTextColor(unpack(S.colors.hint))
	-- the Razer Naga key of the suggested spell, big under the icon ("7", "Shift 7")
	f.key = S:Font(f, 20)
	S:ApplyFont(f.key, 20, "OUTLINE")
	f.key:SetPoint("TOP", f.main, "BOTTOM", 0, -2)
	f.key:SetTextColor(unpack(S.colors.hint))

	self.hint = f
	-- moved like every other frame (the old spot of its own drag carries over)
	local old = CK.char.rotation.point
	if old and not CK.char.points.rotation then CK.char.points.rotation = old end
	CK.char.rotation.point = nil
	S:RegisterMover(f, "rotation", CK.L["Rotation hint"], function(fr)
		fr:SetPoint("BOTTOM", CK.panel, "TOP", 20, 10)
	end)
end

function R:PlaceHint()
	S:ApplyPoint(self.hint, "rotation")
end

local function setIcon(icon, entry)
	if not entry then icon:Hide() return end
	local tex = CK:SpellTexture(entry.name)
	if not tex and CK.ItemByName then tex = CK:ItemByName(entry.name) end
	icon.icon:SetTexture(tex or 134400)
	local c = entry.kind == "proc" and S.colors.proc or (entry.kind == "defensive" and S.colors.accent or nil)
	if c then icon:SetBackdropBorderColor(c[1], c[2], c[3], 1) else icon:SetBackdropBorderColor(0, 0, 0, 1) end
	icon:Show()
end

function R:UpdateHint(list, nagaKey)
	local f = self.hint
	local cfg = CK.char.rotation
	local show = cfg.enabled and cfg.hint and (list[1] ~= nil or not CK.char.bars.locked)
	f:SetShown(show)
	if not show then return end
	f.key:SetText(list[1] and nagaKey or "")
	if list[1] then
		setIcon(f.main, list[1])
	else -- unlocked, nothing to suggest: a plain placeholder to drag
		f.main.icon:SetTexture(134400)
		f.main:SetBackdropBorderColor(0, 0, 0, 1)
		f.main:Show()
	end
	setIcon(f.next, cfg.secondary and list[2] or nil)
	f.aoe:SetShown(cfg.aoe)
end

---------------------------------------------------------------------------
-- Lifecycle
---------------------------------------------------------------------------
-- the Razer Naga key of the first suggestion, from the optional Nagas of Azeroth
-- add-on (it makes that Naga button glow), or nil
local function nagaKey(list)
	local N = _G.NagasOfAzeroth
	if type(N) ~= "table" or type(N.Glow) ~= "function" then return end
	local ok, key = pcall(N.Glow, N, list[1] and list[1].name or nil)
	if ok and type(key) == "string" then return key end
end

function R:Tick()
	local cfg = CK.char.rotation
	if not cfg.enabled then
		if next(glowing) then self:ClearAll() end
		nagaKey({})
		self.hint:Hide()
		return
	end
	if mapDirty or GetTime() - mapTime > 1 then pcall(self.RebuildMap, self) end
	local ok, list = pcall(self.Evaluate, self)
	if not ok then
		self.lastError = tostring(list)
		if CK.debug then CK:Print("rotation:", list) end
		list = {}
	end
	self.current = list
	self:UpdateGlows(list)
	self:UpdateHint(list, nagaKey(list))
end

-- /ck rot: print what the helper sees right now (for troubleshooting)
function R:Diagnose()
	local cfg = CK.char.rotation
	local spec, key = CK:GetSpec()
	local c = self.ctx
	CK:Print(("rotation: enabled=%s glow=%s source=%s spec=%s blizzard=%s"):format(
		tostring(cfg.enabled), tostring(cfg.glow), tostring(cfg.source), tostring(key), tostring(self:HasBlizzard())))
	CK:Print(("target: hostile=%s inCombat=%s mana=%s nearby=%s aoe=%s"):format(
		tostring(c.hostile), tostring(c.inCombat), tostring(c.manaPct), tostring(c.nearby), tostring(c.aoe)))
	local names = {}
	for i, e in ipairs(self.current or {}) do
		local n = #(self:ButtonsFor(e.name) or {})
		names[#names + 1] = ("%d. %s (%s, %d button%s)"):format(i, e.name, e.kind, n, n == 1 and "" or "s")
	end
	CK:Print("suggestions: " .. (#names > 0 and table.concat(names, "  ") or "none"))
	local known = {}
	for _, n in ipairs({ "Frostbolt", "Fireball", "Fire Blast", "Frost Nova", "Shoot" }) do
		known[#known + 1] = n .. "=" .. (CK:Known(n) and "yes" or "no")
	end
	CK:Print("spellbook: " .. table.concat(known, " "))
	local mapped = 0
	for _ in pairs(map) do mapped = mapped + 1 end
	CK:Print(("buttons found for %d spells; last error: %s"):format(mapped, tostring(self.lastError or "none")))
end

function R:OnEnable()
	self:CreateHint()
	local function dirty() mapDirty = true end
	for _, e in ipairs({ "ACTIONBAR_SLOT_CHANGED", "ACTIONBAR_PAGE_CHANGED", "UPDATE_BONUS_ACTIONBAR",
		"UPDATE_SHAPESHIFT_FORM", "SPELLS_CHANGED" }) do
		CK:On(e, dirty)
	end
	CK:Listen("SETTINGS", function(group)
		if group == "rotation" or group == "bars" then
			self:ClearAll()
			self:PlaceHint()
			dirty()
		end
	end)
	CK:Listen("PANEL_LAYOUT", function() self:PlaceHint(); dirty() end)
	C_Timer.NewTicker(0.1, function() self:Tick() end)
end
