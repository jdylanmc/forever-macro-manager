local _, ns = ...
local events = CreateFrame("Frame")
local NAME, ICON = "ForeverMacroManager", 134400
local object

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

local function menu(frame, root)
	root:CreateTitle("Forever Macro Manager")
	root:CreateButton("Open macro window", openMacros)
	root:CreateButton("All settings", openSettings)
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
	root:CreateButton("Best Food — choose additional foods", function() ns.ShowFoodChoiceMenu(frame) end)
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
	tip:AddLine("Left-click: macro window. Right-click: settings and common toggles.", 1, 1, 1, true)
	tip:AddLine("FMM Food, FMM Water, Food Buffs, FMM Best Bandage and Spec / Gear are independent Titan entries.", 1, 1, 1, true)
	if InCombatLockdown() then tip:AddLine("Macro window unavailable in combat.", 1, 1, 1, true) end
end

local function register()
	if object or not ns.AnnouncementConfig then return end
	if not LibStub then return end
	local broker = LibStub("LibDataBroker-1.1", true)
	if not broker then return end
	object = broker:GetDataObjectByName(NAME) or broker:NewDataObject(NAME, {
		type = "launcher", label = "FMM", icon = ICON,
		OnTooltipShow = tooltip,
		OnClick = function(frame, button)
			if button == "LeftButton" then openMacros()
			elseif button == "RightButton" then ns.ShowBrokerMenu(frame) end
		end,
	})
end

for _, event in ipairs({
	"ADDON_LOADED", "PLAYER_LOGIN", "PLAYER_ENTERING_WORLD", "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED",
}) do events:RegisterEvent(event) end
events:SetScript("OnEvent", register)
