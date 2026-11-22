-- Casters of Azeroth by DinX: Razer Naga support. A bar laid out like the side
-- plate you use (12, 6 or 2 buttons) with the plate's keys bound to it, Shift,
-- Ctrl and Alt as extra pages (Synapse's Hypershift), the Naga key of the spell
-- the rotation helper suggests, and a test screen (/coa naga) that shows which
-- key arrives and what it does. Your own key presses only: one press is one cast.
local _, ns = ...
local CK = ns.CK
local L = CK.L
local S = CK.Style

local N = CK:NewModule("Naga")
local LAB = LibStub("LibActionButton-1.0", true)
local LBG = LibStub("LibButtonGlow-1.0", true)

-- the plates as the thumb sees them: keys row by row, as Synapse sends them by default
local PLATES = {
	["12"] = { rows = 3, cols = 4, keys = { "1", "2", "3", "4", "5", "6", "7", "8", "9", "0", "-", "=" } },
	["6"] = { rows = 2, cols = 3, keys = { "1", "2", "3", "4", "5", "6" } },
	["2"] = { rows = 1, cols = 2, keys = { "BUTTON4", "BUTTON5" } },
}
N.PLATES = PLATES
N.PLATE_ORDER = { "none", "12", "6", "2" }

-- pages: no modifier, then Shift, Ctrl and Alt (Synapse's Hypershift sends these)
local LAYERS = {
	{ mod = "", short = "" },
	{ mod = "SHIFT-", short = "S" },
	{ mod = "CTRL-", short = "C" },
	{ mod = "ALT-", short = "A" },
}
N.LAYERS = LAYERS
N.DRIVER = "[mod:shift] 2; [mod:ctrl] 3; [mod:alt] 4; 1"
-- first action slot of each page: Right Bar 2 (37-48), then the slots of bars 5, 6 and 7
N.SLOTS = { 37, 145, 157, 169 }

local MAX = 12
local SIZE, GAP = 36, 4

N.bound = {}     -- full key ("SHIFT-7") -> { index, layer } while the Naga bar holds it
N.conflicts = {} -- full key -> Blizzard binding it overrides

local function cfg() return CK.char.naga end

function N:Plate() return PLATES[cfg().plate] end

-- row and column of button i on a plate
function N:Position(i, plate)
	plate = plate or self:Plate()
	return math.floor((i - 1) / plate.cols) + 1, (i - 1) % plate.cols + 1
end

---------------------------------------------------------------------------
-- Key names
---------------------------------------------------------------------------
local MODNAME = { ALT = "Alt", CTRL = "Ctrl", SHIFT = "Shift" }

-- "SHIFT--" -> "-", "SHIFT-"; "ALT-CTRL-1" -> "1", "ALT-CTRL-"
local function splitKey(full)
	local base = full
	while true do
		local m = base:match("^(%u+)%-.")
		if not MODNAME[m] then break end
		base = base:sub(#m + 2)
	end
	return base, full:sub(1, #full - #base)
end
N.SplitKey = splitKey

local function keyText(key)
	local n = key:match("^BUTTON(%d+)$")
	if n then return "M" .. n end
	return key
end

-- "SHIFT-7" -> "Shift 7", "BUTTON4" -> "M4"
local function prettyKey(full)
	local base, mods = splitKey(full)
	local out = {}
	for m in mods:gmatch("(%u+)%-") do out[#out + 1] = MODNAME[m] end
	out[#out + 1] = keyText(base)
	return table.concat(out, " ")
end
N.PrettyKey = prettyKey

local LAYER_OF = { [""] = 1, ["SHIFT-"] = 2, ["CTRL-"] = 3, ["ALT-"] = 4 }

local function bindingName(action)
	if not action or action == "" then return end
	local click = action:match("^CLICK ([^:]+)")
	if click then return L["click %s"]:format(click) end
	local n = _G["BINDING_NAME_" .. action]
	if not n and GetBindingName then n = GetBindingName(action) end
	return n or action
end

-- the spell, item or macro spell in an action slot
local function slotName(slot)
	local R = CK.Rotation
	if not (R and R.ActionName) then return end
	local ok, n = pcall(R.ActionName, slot)
	if ok and type(n) == "string" and not CK.IsSecret(n) then return n end
end

---------------------------------------------------------------------------
-- The bar
---------------------------------------------------------------------------
local function buttonConfig()
	return {
		outOfRangeColoring = "button",
		showGrid = true,
		hideElements = { macro = true, hotkey = true }, -- our own label shows the Naga key
		keyBoundClickButton = "Keybind",
		text = {
			count = {
				font = { font = S.font, size = 12, flags = "OUTLINE" },
				position = { anchor = "BOTTOMRIGHT", relAnchor = "BOTTOMRIGHT", offsetX = -1, offsetY = 2 },
			},
		},
	}
end

function N:Build()
	local bar = CreateFrame("Frame", "CasterKitNagaBar", UIParent)
	bar:SetSize(SIZE, SIZE)
	bar:SetFrameStrata("LOW")
	bar:Hide()
	local header = CreateFrame("Frame", "CasterKitNagaHeader", bar, "SecureHandlerStateTemplate")
	header:SetAllPoints()
	header:SetAttribute("_onstate-page", [[
		self:SetAttribute("state", newstate)
		control:ChildUpdate("state", newstate)
	]])
	bar.header = header
	bar.buttons = {}
	for i = 1, MAX do
		local btn = LAB:CreateButton(900 + i, "CasterKitNagaButton" .. i, header, buttonConfig())
		for layer, first in ipairs(self.SLOTS) do
			btn:SetState(layer, "action", first + i - 1)
		end
		S:SkinButton(btn)
		btn.nagaIndex = i
		btn.label = S:Font(btn, 12)
		S:ApplyFont(btn.label, 12, "OUTLINE")
		btn.label:SetPoint("TOPRIGHT", btn, "TOPRIGHT", -2, -3)
		bar.buttons[i] = btn
	end
	S:RegisterMover(bar, "naga", L["Naga bar"], function(fr)
		fr:SetPoint("BOTTOMRIGHT", UIParent, "BOTTOMRIGHT", -320, 260)
	end)
	self.bar = bar
end

-- plate, bar, pages and key bindings: secure, so out of combat only
function N:Apply()
	local bar = self.bar
	if not bar or InCombatLockdown() then return end
	local c = cfg()
	local plate = self:Plate()
	local on = plate ~= nil and c.bar and true or false
	local layers = on and c.layers and #LAYERS or 1

	ClearOverrideBindings(bar)
	wipe(self.bound)
	RegisterStateDriver(bar.header, "page", (on and c.layers) and self.DRIVER or "1")

	local n = on and #plate.keys or 0
	for i, btn in ipairs(bar.buttons) do
		btn:ClearAllPoints()
		if i <= n then
			local row, col = self:Position(i, plate)
			btn:SetSize(SIZE, SIZE)
			btn:SetPoint("TOPLEFT", bar, "TOPLEFT", (col - 1) * (SIZE + GAP), -(row - 1) * (SIZE + GAP))
			btn:SetAttribute("statehidden", nil)
			btn:Show()
			-- the plate's key (and Shift / Ctrl / Alt + key) clicks this button; it wins
			-- over a Blizzard binding of the same key only while the Naga bar is on
			local key = plate.keys[i]
			for layer = 1, layers do
				local full = LAYERS[layer].mod .. key
				SetOverrideBindingClick(bar, true, full, btn:GetName(), "Keybind")
				self.bound[full] = { index = i, layer = layer }
			end
		else
			btn:SetPoint("CENTER", bar, "CENTER")
			btn:SetAttribute("statehidden", true)
			btn:Hide()
		end
	end
	if plate then
		bar:SetSize(plate.cols * (SIZE + GAP) - GAP, plate.rows * (SIZE + GAP) - GAP)
	end
	bar:SetShown(on)

	local m = S.movers and S.movers.naga
	if m then
		m.hidden = not on
		S:ApplyPoint(m.frame, "naga")
	end
	if S.UpdateMovers then S:UpdateMovers() end

	self:RefreshConflicts(true)
	self:UpdateLabels()
	if self.testFrame and self.testFrame:IsShown() then self:PaintTest() end
end

-- keys the Naga bar takes over from a Blizzard binding (told once per change)
function N:RefreshConflicts(tell)
	wipe(self.conflicts)
	local list = {}
	for full in pairs(self.bound) do
		local a = GetBindingAction(full)
		if a and a ~= "" then
			self.conflicts[full] = a
			list[#list + 1] = full
		end
	end
	table.sort(list)
	local sig = table.concat(list, " ")
	if tell and #list > 0 and sig ~= self.told then
		CK:Print(L["Razer Naga: %d keys also have a Blizzard key binding; the Naga bar wins while it is on. /coa naga shows which."]:format(#list))
	end
	if tell then self.told = sig end
	return list
end

-- the page you see now, as the state driver picks it
function N:CurrentLayer()
	if not cfg().layers then return 1 end
	if IsShiftKeyDown() then return 2 end
	if IsControlKeyDown() then return 3 end
	if IsAltKeyDown() then return 4 end
	return 1
end

function N:UpdateLabels()
	local bar = self.bar
	if not bar then return end
	local plate = self:Plate()
	local layer = self:CurrentLayer()
	for i, btn in ipairs(bar.buttons) do
		local key = plate and plate.keys[i]
		btn.label:SetText(key and (LAYERS[layer].short .. keyText(key)) or "")
	end
end

---------------------------------------------------------------------------
-- Rotation helper: the Naga key of the suggested spell, and its button glows
---------------------------------------------------------------------------
-- "7" or "Shift 7" for a spell on the Naga bar (and its button and page); nil when it is not there
function N:KeyFor(name)
	local c = cfg()
	local plate = self:Plate()
	if not (name and plate and c.bar and self.bar and self.bar:IsShown()) then return end
	for layer = 1, c.layers and #LAYERS or 1 do
		for i, key in ipairs(plate.keys) do
			if slotName(self.SLOTS[layer] + i - 1) == name then
				return prettyKey(LAYERS[layer].mod .. key), self.bar.buttons[i], layer
			end
		end
	end
end

-- called by the rotation helper with its list; returns the key text to show
function N:Suggest(list)
	local text, btn
	if cfg().rotationKey and list and list[1] then
		text, btn = self:KeyFor(list[1].name)
	end
	if self.glowBtn and self.glowBtn ~= btn then
		if LBG then LBG.HideOverlayGlow(self.glowBtn) end
		self.glowBtn = nil
	end
	if btn and self.glowBtn ~= btn then
		if LBG then LBG.ShowOverlayGlow(btn) end
		self.glowBtn = btn
	end
	self.suggestKey = text
	return text
end

---------------------------------------------------------------------------
-- Test screen: which key arrives and what it does. Never casts anything.
---------------------------------------------------------------------------
local IGNORE = {
	LSHIFT = true, RSHIFT = true, LALT = true, RALT = true,
	LCTRL = true, RCTRL = true, LMETA = true, RMETA = true, UNKNOWN = true,
}
-- mouse buttons over the window (left and right drag the window)
local MOUSE = { MiddleButton = "BUTTON3", Button4 = "BUTTON4", Button5 = "BUTTON5" }

local function withModifiers(key)
	local p = ""
	if IsAltKeyDown() then p = p .. "ALT-" end
	if IsControlKeyDown() then p = p .. "CTRL-" end
	if IsShiftKeyDown() then p = p .. "SHIFT-" end
	return p .. key
end
N.WithModifiers = withModifiers

-- what a key does right now: { key, label, index (cell on the plate or nil), what, conflict }
function N:Describe(full)
	local base, mods = splitKey(full)
	local plate = self:Plate()
	local index
	if plate then
		for i, k in ipairs(plate.keys) do if k == base then index = i end end
	end
	local blizz = GetBindingAction(full)
	if blizz == "" then blizz = nil end
	local b = self.bound[full]
	local what, conflict
	if b then
		local n = slotName(self.SLOTS[b.layer] + b.index - 1)
		what = L["Naga bar"] .. ": " .. (n or L["empty slot"])
		if blizz then
			conflict = true
			what = what .. "  |  " .. L["also %s (the Naga bar wins while it is on)"]:format(bindingName(blizz))
		end
	else
		local a = blizz or GetBindingAction(full, true)
		what = bindingName(a) or L["nothing"]
	end
	return { key = full, label = prettyKey(full), base = base, layer = LAYER_OF[mods], index = index,
		what = what, conflict = conflict }
end

-- a cell turns red when one of its keys is bound twice
function N:CellConflict(i)
	local plate = self:Plate()
	local key = plate and plate.keys[i]
	if not key then return false end
	for _, l in ipairs(LAYERS) do
		if self.conflicts[l.mod .. key] then return true end
	end
	return false
end

local CELL_W, CELL_H, CELL_GAP = 96, 52, 6

function N:CreateTest()
	local f = CreateFrame("Frame", "CasterKitNagaTest", UIParent, "BackdropTemplate")
	f:SetSize(440, 300)
	f:SetPoint("CENTER", UIParent, "CENTER", 0, 80)
	f:SetFrameStrata("DIALOG")
	f:SetClampedToScreen(true)
	f:SetMovable(true)
	f:EnableMouse(true)
	f:RegisterForDrag("LeftButton")
	f:SetScript("OnDragStart", f.StartMoving)
	f:SetScript("OnDragStop", f.StopMovingOrSizing)
	S:Backdrop(f, 0.95)
	f:Hide()
	if UISpecialFrames then tinsert(UISpecialFrames, "CasterKitNagaTest") end

	local line = f:CreateTexture(nil, "ARTWORK")
	line:SetTexture(S.flat)
	line:SetVertexColor(unpack(S.colors.accent))
	line:SetPoint("TOPLEFT", 1, -1)
	line:SetPoint("TOPRIGHT", -1, -1)
	line:SetHeight(2)

	f.title = S:Font(f, 14)
	f.title:SetPoint("TOPLEFT", 12, -10)
	f.title:SetTextColor(unpack(S.colors.accent))

	f.body = S:Font(f, 11)
	f.body:SetPoint("TOPLEFT", f.title, "BOTTOMLEFT", 0, -6)
	f.body:SetPoint("RIGHT", f, "RIGHT", -12, 0)
	f.body:SetJustifyH("LEFT")
	f.body:SetTextColor(unpack(S.colors.muted))

	f.grid = CreateFrame("Frame", nil, f)
	f.cells = {}

	f.last = S:Font(f, 12)
	f.last:SetJustifyH("LEFT")
	f.off = S:Font(f, 11)
	f.off:SetJustifyH("LEFT")
	f.off:SetTextColor(unpack(S.colors.muted))

	local close = CreateFrame("Button", nil, f)
	close:SetSize(24, 24)
	close:SetPoint("TOPRIGHT", -2, -2)
	close.text = S:Font(close, 14)
	close.text:SetPoint("CENTER")
	close.text:SetText("X")
	close:SetScript("OnClick", function() N:CloseTest() end)
	f.close = close

	-- keys pass on to the game: the test screen only watches
	f:EnableKeyboard(true)
	f:SetPropagateKeyboardInput(true)
	f:SetScript("OnKeyDown", function(fr, key) N:OnTestKey(fr, key) end)
	f:SetScript("OnMouseDown", function(_, button)
		local k = MOUSE[button]
		if k then N:Arrive(withModifiers(k)) end
	end)
	self.testFrame = f
end

function N:Cell(i)
	local f = self.testFrame
	local cell = f.cells[i]
	if cell then return cell end
	cell = CreateFrame("Frame", nil, f.grid, "BackdropTemplate")
	cell:SetSize(CELL_W, CELL_H)
	S:Backdrop(cell, 1)
	cell.key = S:Font(cell, 16)
	cell.key:SetPoint("TOP", cell, "TOP", 0, -5)
	cell.what = S:Font(cell, 10)
	cell.what:SetPoint("TOPLEFT", cell, "TOPLEFT", 4, -26)
	cell.what:SetPoint("BOTTOMRIGHT", cell, "BOTTOMRIGHT", -4, 3)
	cell.what:SetJustifyH("CENTER")
	cell.what:SetJustifyV("TOP")
	cell.what:SetTextColor(unpack(S.colors.muted))
	f.cells[i] = cell
	return cell
end

local function plateName(key)
	if key == "12" then return L["12 buttons (3 x 4)"] end
	if key == "6" then return L["6 buttons (2 x 3)"] end
	if key == "2" then return L["2 buttons (mouse 4 and 5)"] end
	return L["None"]
end
N.PlateName = plateName

function N:LayoutTest()
	local f = self.testFrame
	local plate = self:Plate()
	f.title:SetText(L["Razer Naga test"] .. "  |cff999999" .. plateName(cfg().plate) .. "|r")
	f.body:SetText(L["Press your Naga buttons (with Shift, Ctrl or Alt for the other pages). Keys keep working while this is open; nothing is cast from here. Click mouse buttons 4 and 5 over this window. Red = bound twice. Esc closes."])
	local top = 20 + 14 + 6 + math.max(f.body:GetStringHeight() or 0, 28) + 12
	local cols, rows = plate and plate.cols or 0, plate and plate.rows or 0
	f.grid:ClearAllPoints()
	f.grid:SetPoint("TOP", f, "TOP", 0, -top)
	f.grid:SetSize(math.max(1, cols * (CELL_W + CELL_GAP) - CELL_GAP), math.max(1, rows * (CELL_H + CELL_GAP) - CELL_GAP))
	local n = plate and #plate.keys or 0
	for i = 1, math.max(n, #f.cells) do
		local cell = self:Cell(i)
		if i <= n then
			local row, col = self:Position(i, plate)
			cell:ClearAllPoints()
			cell:SetPoint("TOPLEFT", f.grid, "TOPLEFT", (col - 1) * (CELL_W + CELL_GAP), -(row - 1) * (CELL_H + CELL_GAP))
			cell:Show()
		else
			cell:Hide()
		end
	end
	local gridH = rows > 0 and (rows * (CELL_H + CELL_GAP)) or 0
	f.last:ClearAllPoints()
	f.last:SetPoint("TOPLEFT", f, "TOPLEFT", 12, -top - gridH - 8)
	f.last:SetPoint("RIGHT", f, "RIGHT", -12, 0)
	f.off:ClearAllPoints()
	f.off:SetPoint("TOPLEFT", f.last, "BOTTOMLEFT", 0, -6)
	f.off:SetPoint("RIGHT", f, "RIGHT", -12, 0)
	f:SetSize(math.max(440, cols * (CELL_W + CELL_GAP) + 24), top + gridH + 110)
end

function N:PaintTest()
	local f = self.testFrame
	if not f then return end
	local t = self.test
	local plate = self:Plate()
	local a, w = S.colors.accent, S.colors.warn
	for i, cell in ipairs(f.cells) do
		local key = plate and plate.keys[i]
		if key and cell:IsShown() then
			local seen = t.lit[i]
			local d = seen or self:Describe(key)
			cell.key:SetText(seen and d.label or keyText(key))
			cell.what:SetText(d.what)
			cell.red = self:CellConflict(i)
			cell.lit = t.last ~= nil and t.last.index == i
			if cell.lit then
				cell:SetBackdropColor(a[1], a[2], a[3], 0.45)
			elseif seen then
				cell:SetBackdropColor(a[1], a[2], a[3], 0.15)
			else
				local bg = S.colors.bg
				cell:SetBackdropColor(bg[1], bg[2], bg[3], 1)
			end
			if cell.red then
				cell:SetBackdropBorderColor(w[1], w[2], w[3], 1)
			elseif cell.lit then
				cell:SetBackdropBorderColor(a[1], a[2], a[3], 1)
			else
				cell:SetBackdropBorderColor(0, 0, 0, 1)
			end
		end
	end
	if t.last then
		local d = t.last
		local c = d.conflict and w or (d.index and a or S.colors.text)
		f.last:SetText(L["Arrived: %s"]:format(d.label) .. "  >  " .. d.what)
		f.last:SetTextColor(c[1], c[2], c[3])
	else
		f.last:SetText(plate and L["Press a Naga button."] or L["No side plate chosen: pick one under Razer Naga in the settings."])
		f.last:SetTextColor(unpack(S.colors.muted))
	end
	if #t.offPlate > 0 then
		local parts = {}
		for _, d in ipairs(t.offPlate) do parts[#parts + 1] = d.label .. " > " .. d.what end
		f.off:SetText(L["Not on the plate:"] .. "\n" .. table.concat(parts, "\n"))
	else
		f.off:SetText("")
	end
end

-- a key or mouse button arrived (with its modifiers)
function N:Arrive(full)
	local d = self:Describe(full)
	local t = self.test
	t.last = d
	if d.index then
		t.lit[d.index] = d
	else
		for k = #t.offPlate, 1, -1 do
			if t.offPlate[k].key == full then table.remove(t.offPlate, k) end
		end
		table.insert(t.offPlate, 1, d)
		while #t.offPlate > 5 do table.remove(t.offPlate) end
	end
	self:PaintTest()
	return d
end

function N:OnTestKey(frame, key)
	if key == "ESCAPE" then
		-- Escape closes the test screen and goes no further
		if not InCombatLockdown() then frame:SetPropagateKeyboardInput(false) end
		self:CloseTest()
		return
	end
	if IGNORE[key] then return end
	self:Arrive(withModifiers(key))
end

function N:OpenTest()
	if InCombatLockdown() then
		CK:Print(L["The Naga test screen opens out of combat."])
		return
	end
	if not self.testFrame then self:CreateTest() end
	self.test = { lit = {}, offPlate = {} }
	self:RefreshConflicts()
	self.testFrame:SetPropagateKeyboardInput(true)
	self:LayoutTest()
	self.testFrame:Show()
	self:PaintTest()
end

function N:CloseTest()
	if self.testFrame then self.testFrame:Hide() end
end

function N:ToggleTest()
	if self.testFrame and self.testFrame:IsShown() then self:CloseTest() else self:OpenTest() end
end

---------------------------------------------------------------------------
-- Lifecycle
---------------------------------------------------------------------------
function N:OnEnable()
	local c = cfg()
	if not PLATES[c.plate] then c.plate = "none" end
	self.test = { lit = {}, offPlate = {} }
	if not LAB then return end
	CK:OutOfCombat("naga-build", function()
		self:Build()
		self:Apply()
	end)
	CK:Listen("SETTINGS", function(group)
		if group == "naga" then CK:OutOfCombat("naga-apply", function() self:Apply() end) end
	end)
	CK:On("MODIFIER_STATE_CHANGED", function() self:UpdateLabels() end)
	-- your Blizzard bindings changed: which keys are bound twice (ours stay as they are)
	CK:On("UPDATE_BINDINGS", function()
		self:RefreshConflicts()
		if self.testFrame and self.testFrame:IsShown() then self:PaintTest() end
	end)
	CK:On("ACTIONBAR_SLOT_CHANGED", function()
		if self.testFrame and self.testFrame:IsShown() then self:PaintTest() end
	end)
end
