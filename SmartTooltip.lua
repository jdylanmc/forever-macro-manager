local _, ns = ...
local scope = "remaining"
local function displayIcon(index, automatic)
	return ns.SmartConsumableDisplayIcon and ns.SmartConsumableDisplayIcon(index, automatic) or automatic
end
if DoctorsTitanTooltip then
	DoctorsTitanTooltip.providers[scope] = displayIcon
	ns.RefreshSmartTooltip = DoctorsTitanTooltip.Refresh
	DoctorsTitanTooltip.Rebuild()
	return
end
local shared = { providers = { [scope] = displayIcon } }
DoctorsTitanTooltip = shared
local events = CreateFrame("Frame")
local macros, names, buttons = {}, {}, {}
local requestedItems, requestedSpells = {}, {}
local restoring = {}
local registry
local QUESTION_MARK = 134400

local function public(value)
	return not issecretvalue or not issecretvalue(value)
end

local function text(value)
	return public(value) and type(value) == "string"
end

local function trim(value)
	return value:match("^%s*(.-)%s*$")
end

local function readMacro(body)
	if not text(body) then return end
	local moved, bandage = false, false
	for line in body:gmatch("[^\r\n]+") do
		local kind = line:lower():match("^%s*/fmm%-best%-(%a+)%s*$")
		if kind == "bandage" then bandage = true end
		if kind == "food" or kind == "water" then moved = true end
	end
	if moved and bandage then return end
	local provider = shared.providers[moved and "foodWater" or "remaining"]
	if not provider then return end
	local opted, lines = false, {}
	lines.displayIcon = provider
	for line in body:gmatch("[^\r\n]+") do
		local command, args = line:match("^%s*(/%S+)%s*(.-)%s*$")
		command = command and command:lower()
		if command == "/fmm-smart-tooltip" then
			opted = true
		elseif command == "/use" or command == "/cast" then
			lines[#lines + 1] = { command = command, args = args }
		end
	end
	if opted then return lines end
end

local function rebuild()
	macros, names = {}, {}
	local account, character = GetNumMacros()
	local offset = Constants.MacroConsts.MAX_ACCOUNT_MACROS
	local function add(index)
		local name, _, body = GetMacroInfo(index)
		if not text(name) then return end
		-- Resolved legacy actions expose a spell/item ID, not their macro index.
		-- Ambiguous names must not let an opted-in macro decorate a normal one.
		if names[name] == nil then names[name] = index
		else names[name] = false end
		macros[index] = readMacro(body)
	end
	for index = 1, account do add(index) end
	for index = 1, character do add(offset + index) end
end

local function macroLines(action)
	local kind, id, subtype = GetActionInfo(action)
	if not public(kind) or kind ~= "macro" or not public(subtype) then return end
	if subtype == nil or subtype == "" or subtype == "macro" then
		if public(id) then return macros[id], id end
	else
		local name = C_ActionBar.GetActionText(action)
		if text(name) then return macros[names[name]], names[name] end
	end
end

local function spell(identifier)
	local info = C_Spell.GetSpellInfo(tonumber(identifier) or identifier)
	if not public(info) then return nil, true end
	local id = tonumber(identifier)
	if info then
		if not public(info.spellID) or not public(info.iconID) then return nil, true end
		id = info.spellID
	elseif id and not requestedSpells[id] then
		requestedSpells[id] = true
		C_Spell.RequestLoadSpellData(id)
	end
	local count = id and C_Spell.GetSpellDisplayCount(id) or ""
	if not text(count) then return nil, true end
	return { kind = "spell", id = id, label = identifier,
		icon = info and info.iconID or QUESTION_MARK, count = count }
end

local function item(identifier)
	local lookup = tonumber(identifier) or identifier
	local count = C_Item.GetItemCount(lookup, false, false, false, false)
	if not public(count) or type(count) ~= "number" then return nil, true end
	local name, link = C_Item.GetItemInfo(lookup)
	if not public(name) or not public(link) then return nil, true end
	local icon = C_Item.GetItemIconByID(lookup)
	if not public(icon) then return nil, true end
	local id = tonumber(identifier) or tonumber(identifier:match("^item:(%d+)$"))
	if not name and id and not requestedItems[id] then
		requestedItems[id] = true
		C_Item.RequestLoadItemDataByID(id)
	end
	return { kind = "item", label = name or identifier, count = count,
		known = name ~= nil, link = link or (id and "item:" .. id), icon = icon or QUESTION_MARK }
end

local function candidate(command, identifier)
	identifier = trim(identifier):gsub("^!", "")
	if identifier == "" then return end
	local explicitSpell = identifier:match("^spell:(%d+)$")
	if explicitSpell or command == "/cast" then return spell(explicitSpell or identifier) end
	local slot = tonumber(identifier)
	if slot and slot >= 1 and slot <= 19 then
		local id = GetInventoryItemID("player", slot)
		if not public(id) then return nil, true end
		if not id then return end
		identifier = tostring(id)
	end
	-- /use accepts spell names too. Prefer items when the name is shared.
	local result, blocked = item(identifier)
	if result and result.count == 0 and not result.known
		and not identifier:match("^item:") and not tonumber(identifier) then
		local info = C_Spell.GetSpellInfo(identifier)
		if not public(info) then return nil, true end
		if info then return spell(identifier) end
	end
	return result, blocked
end

local function resolve(action)
	local lines, index = macroLines(action)
	if not lines then return end
	local firstItem
	for _, line in ipairs(lines) do
		-- Parse the whole native expression once: do not reinterpret semicolons,
		-- OR groups, target units, or form/modifier conditions in addon code.
		local ok, identifier = pcall(SecureCmdOptionParse, line.args)
		if not ok or not public(identifier) then return end
		if text(identifier) and identifier ~= "" then
			local readable, result, blocked = pcall(candidate, line.command, identifier)
			if not readable or blocked then return end
			if result then
				if result.kind == "spell" or result.count > 0 then
					result.icon = lines.displayIcon(index, result.icon)
					return result
				end
				firstItem = firstItem or result
			end
		end
	end
	if firstItem then
		firstItem.icon = lines.displayIcon(index, firstItem.icon)
	end
	return firstItem
end

local function tooltip(result)
	if result.kind == "spell" and result.id then
		GameTooltip:SetSpellByID(result.id)
	elseif result.link then
		GameTooltip:SetHyperlink(result.link)
	else
		GameTooltip:SetText(result.label)
	end
	GameTooltip:Show()
end

local function restore(button)
	button.icon:SetTexture(C_ActionBar.GetActionTexture(button.action))
	button:UpdateCount()
	if button.UpdateFlyoutActionIcon then button:UpdateFlyoutActionIcon() end
	if GameTooltip:GetOwner() == button then button:SetTooltip() end
end

local function display(button)
	if restoring[button] or not public(button.action) or not button.action then return end
	local result = resolve(button.action)
	if not result and not buttons[button] then return end
	if result then
		button.icon:SetTexture(result.icon)
		local count = result.count
		if result.kind == "item" then
			count = count > (button.maxDisplayCount or 9999) and "*" or tostring(count)
		end
		button.Count:SetText(count)
		buttons[button] = true
	elseif buttons[button] then
		-- Use native visual methods so specialized flyouts retain their display.
		-- Their post-hooks reenter display; release the guard even on failure.
		restoring[button] = true
		local ok, failure = pcall(restore, button)
		restoring[button] = nil
		if not ok then error(failure, 0) end
		buttons[button] = false
	end
	if result and GameTooltip:GetOwner() == button then tooltip(result) end
end

local function attach(button)
	if buttons[button] ~= nil or not button.icon or not button.Count then return end
	buttons[button] = false
	hooksecurefunc(button, "Update", display)
	hooksecurefunc(button, "UpdateCount", display)
	hooksecurefunc(button, "OnEvent", display)
	hooksecurefunc(button, "SetTooltip", function(self)
		if restoring[self] or not public(self.action) or not self.action then return end
		local result = resolve(self.action)
		if result then tooltip(result) end
	end)
end

local function discover()
	if not ActionBarButtonEventsFrame then return end
	if registry ~= ActionBarButtonEventsFrame then
		registry = ActionBarButtonEventsFrame
		hooksecurefunc(registry, "RegisterFrame", function(_, button) attach(button) end)
	end
	for _, button in pairs(registry.frames) do attach(button) end
end

local function refresh()
	discover()
	for button in pairs(buttons) do display(button) end
end
ns.RefreshSmartTooltip = refresh
shared.Refresh = refresh
shared.Rebuild = function() rebuild(); refresh() end

SLASH_FOREVERMACROMANAGERSMARTTOOLTIP1 = "/fmm-smart-tooltip"
-- This marker executes no gameplay action and does not arm a future action.
SlashCmdList.FOREVERMACROMANAGERSMARTTOOLTIP = function() end

for _, event in ipairs({
	"PLAYER_ENTERING_WORLD", "ADDON_LOADED", "UPDATE_MACROS", "ACTIONBAR_SLOT_CHANGED",
	"BAG_UPDATE_DELAYED", "GET_ITEM_INFO_RECEIVED", "ITEM_DATA_LOAD_RESULT",
	"SPELL_DATA_LOAD_RESULT", "SPELLS_CHANGED", "SPELL_UPDATE_ICON", "SPELL_UPDATE_USES",
	"SPELL_UPDATE_CHARGES", "MODIFIER_STATE_CHANGED", "UPDATE_SHAPESHIFT_FORM",
	"UPDATE_SHAPESHIFT_FORMS", "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED",
	"PLAYER_TARGET_CHANGED", "PLAYER_FOCUS_CHANGED", "UPDATE_MOUSEOVER_UNIT",
	"UPDATE_STEALTH", "PLAYER_EQUIPMENT_CHANGED", "UNIT_AURA", "UNIT_FLAGS",
	"GROUP_ROSTER_UPDATE", "ACTIONBAR_PAGE_CHANGED", "UPDATE_BONUS_ACTIONBAR",
}) do events:RegisterEvent(event) end
events:SetScript("OnEvent", function(_, event, unit)
	if event == "UNIT_AURA" or event == "UNIT_FLAGS" then
		if not public(unit) or (unit ~= "player" and unit ~= "target"
			and unit ~= "focus" and unit ~= "mouseover") then return end
	end
	if event == "UPDATE_MACROS" or event == "PLAYER_ENTERING_WORLD" then rebuild() end
	refresh()
end)
