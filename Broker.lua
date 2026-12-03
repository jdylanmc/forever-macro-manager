local _, ns = ...
local events = CreateFrame("Frame")
local NAME, ICON = "ForeverMacroManager", 134400
local config, object
local listeners = {}
local defaults = { icon = "ADDON", label = "SHORT", showFood = true, showWater = true }
ns.BrokerDisplayChoices = {
	icon = { { "ADDON", "Macro icon" }, { "FOOD", "Selected food" }, { "WATER", "Selected water" }, { "NONE", "No icon" } },
	label = { { "SHORT", "FMM" }, { "FULL", "Forever Macro Manager" } },
}

local function validSetting(key, value)
	if defaults[key] == nil or type(value) ~= type(defaults[key]) then return false end
	if not ns.BrokerDisplayChoices[key] then return true end
	for _, option in ipairs(ns.BrokerDisplayChoices[key]) do
		if value == option[1] then return true end
	end
	return false
end

function ns.InitializeBrokerConfig()
	if config then return config end
	local db = ForeverMacroManagerDB
	if type(db.broker) ~= "table" then db.broker = {} end
	config = db.broker
	for key, value in pairs(defaults) do
		if not validSetting(key, config[key]) then config[key] = value end
	end
	return config
end

function ns.WatchBrokerSettings(listener)
	listeners[#listeners + 1] = listener
end

local function consumable(kind, compact, state)
	state = state or ns.SmartConsumableSnapshot(kind)
	if not state or not state.enabled then return "off" end
	if state.pending then return "pending (combat)" end
	if not state.id then return "none" end
	return (compact and "" or state.name .. " ") .. "x" .. state.count
end

local function itemIcon(state)
	local texture = state and state.enabled and not state.pending and state.id
		and C_Item.GetItemIconByID(state.id)
	if (issecretvalue and issecretvalue(texture)) or type(texture) ~= "number"
		or texture <= 0 or texture % 1 ~= 0 then return ICON end
	return texture
end

-- Each component projects authoritative state; the Titan adapter owns secure regions.
local components = {
	{ setting = "showFood", title = "Food", kind = "food", read = function() return consumable("food") end },
	{ setting = "showWater", title = "Water", kind = "water", read = function() return consumable("water") end },
}

local function icon()
	if config.icon == "NONE" then return "" end
	if config.icon == "FOOD" or config.icon == "WATER" then
		local state = ns.SmartConsumableSnapshot(config.icon:lower())
		return itemIcon(state)
	end
	return ICON
end

local function refresh()
	if not object then return end
	local parts, segments, offset = {}, {}, 0
	for _, component in ipairs(components) do
		if config[component.setting] then
			local state = ns.SmartConsumableSnapshot(component.kind)
			local part = "|T" .. itemIcon(state) .. ":14:14:0:0|t " .. component.title
				.. " " .. consumable(component.kind, true, state)
			segments[component.kind] = { first = offset + 1, last = offset + #part,
				text = part, id = state and state.id, count = state and state.count }
			parts[#parts + 1] = part
			offset = offset + #part + #" | "
		end
	end
	ns.BrokerConsumableSegments = segments
	object.label = config.label == "FULL" and "Forever Macro Manager" or "FMM"
	object.text = #parts > 0 and table.concat(parts, " | ") or "FMM"
	object.icon = icon()
end

function ns.SetBrokerSetting(key, value)
	if not config or not validSetting(key, value) then return false end
	config[key] = value
	refresh()
	for _, listener in ipairs(listeners) do listener() end
	return true
end

local function openMacros()
	if InCombatLockdown() then
		ns.AnnouncementNotice("Macro window unavailable in combat.")
		return
	end
	-- The native launcher loads Blizzard_MacroUI when needed.
	ShowMacroFrame()
end

local function openSettings()
	if ns.AnnouncementSettingsCategory then
		Settings.OpenToCategory(ns.AnnouncementSettingsCategory:GetID())
	end
end

local function menu(_, root)
	root:CreateTitle("Forever Macro Manager")
	root:CreateButton("Open macro window", openMacros)
	root:CreateButton("All settings / entry display", openSettings)
	root:CreateDivider()
	local smart = ns.InitializeSmartConsumables()
	for _, option in ipairs({
		{ "enabled", "Enable Smart Consumables" }, { "foodEnabled", "Enable Best Food" },
		{ "waterEnabled", "Enable Best Water" }, { "buffFood", "Include buff foods" },
	}) do
		local key, caption = option[1], option[2]
		root:CreateCheckbox(caption, function() return smart[key] end,
			function() ns.SetSmartConsumableSetting(key, not smart[key]) end)
	end
	root:CreateDivider()
	for _, option in ipairs({
		{ "enabled", "Enable cast announcements" }, { "sayFallback", "Best-effort SAY fallback" },
	}) do
		local key, caption = option[1], option[2]
		root:CreateCheckbox(caption, function() return ns.AnnouncementConfig[key] end,
			function() ns.SetAnnouncementSetting(key, not ns.AnnouncementConfig[key]) end)
	end
	local output = root:CreateButton("Cast-announcement output")
	for _, value in ipairs({ "AUTO", "RAID", "PARTY", "PREVIEW" }) do
		local choice = value
		output:CreateRadio(choice, function() return ns.AnnouncementConfig.output == choice end,
			function() ns.SetAnnouncementSetting("output", choice) end)
	end
	root:CreateButton("Preview announcement locally (no chat)", ns.PreviewAnnouncement)
end

function ns.ShowBrokerMenu(frame)
	MenuUtil.CreateContextMenu(frame, menu)
end

local function tooltip(tip)
	tip:AddLine("Forever Macro Manager")
	for _, component in ipairs(components) do
		tip:AddDoubleLine(component.title, component.read(), 1, 1, 1, 1, 1, 1)
	end
	tip:AddLine(InCombatLockdown() and "Inventory and maintenance updates resume after combat."
		or ns.SmartConsumableState(), 1, 1, 1, true)
	tip:AddLine("Left-click: macro window. Right-click: settings and common toggles.", 1, 1, 1, true)
	tip:AddLine(ns.TitanConsumableStatus or "Food/water clicks require a visible Titan text entry.", 1, 1, 1, true)
end

local function register()
	if object or not ns.AnnouncementConfig then return end
	ns.InitializeBrokerConfig()
	if not LibStub then return end
	local broker = LibStub("LibDataBroker-1.1", true)
	if not broker then return end
	object = broker:GetDataObjectByName(NAME) or broker:NewDataObject(NAME, {
		type = "data source", label = "FMM", text = "FMM", icon = ICON,
		OnTooltipShow = tooltip,
		OnClick = function(frame, button)
			if button == "LeftButton" then openMacros()
			elseif button == "RightButton" then ns.ShowBrokerMenu(frame) end
		end,
	})
	ns.BrokerObject = object
	refresh()
end

ns.WatchSmartConsumables(refresh)
for _, event in ipairs({
	"ADDON_LOADED", "PLAYER_LOGIN", "PLAYER_ENTERING_WORLD", "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED",
}) do events:RegisterEvent(event) end
events:SetScript("OnEvent", function()
	register()
	refresh()
end)
