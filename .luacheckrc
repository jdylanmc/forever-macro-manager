std = "lua51"
max_line_length = false
codes = true
self = false
exclude_files = { "node_modules/", ".tools/", ".lua/", ".luarocks/", ".install/" }

read_globals = {
	"CreateFrame", "UIParent", "MacroFrame", "MacroPopupFrame", "MacroFrameText",
	"InCombatLockdown", "UIErrorsFrame", "GameTooltip", "C_Timer",
	"C_UIFileAsset", "C_SpellBook", "C_Flyout", "C_Spell", "C_Item", "C_Container", "C_UnitAuras",
	"Enum", "INVSLOT_FIRST_EQUIPPED", "INVSLOT_LAST_EQUIPPED", "NUM_TOTAL_EQUIPPED_BAG_SLOTS",
	"GetInventoryItemID", "IconDataProviderIconType", "hooksecurefunc",
	"issecretvalue", "GetTime", "DEFAULT_CHAT_FRAME", "IsInRaid", "IsInGroup",
	"C_ChatInfo", "Settings", "UnitClass",
	"GetChannelName",
	"LibForeverThemes",
	"Constants", "GetNumMacros", "GetMacroInfo", "CreateMacro", "DeleteMacro", "C_Macro",
	"GetCursorInfo", "ClearCursor", "PickupMacro", "PickupAction", "PlaceAction", "GetActionInfo",
	"C_GamepadUI", "C_ClickBindings", "InClickBindingMode",
	"C_ActionBar", "ActionBarButtonEventsFrame", "SecureCmdOptionParse",
	"EditMacro", "UnitLevel", "C_SkillInfo", "C_Map", "GetInstanceInfo",
	"LibStub", "MenuUtil", "ShowMacroFrame",
	"RegisterStateDriver", "Titan_G",
	"C_SpecializationInfo", "C_EquipmentSet", "GetNumSpecGroups", "UnitCastingInfo", "UnitChannelInfo",
	"DUAL_SPEC_PRIMARY", "DUAL_SPEC_SECONDARY",
}

globals = {
	"DoctorsTitanTooltip",
	"ForeverMacroManagerDB", "SlashCmdList", "SLASH_FOREVERMACROMANAGERANNOUNCE1",
	"SLASH_FOREVERMACROMANAGER1",
	"SLASH_FOREVERMACROMANAGERSMARTTOOLTIP1",
	"SLASH_FOREVERMACROMANAGERBESTFOOD1", "SLASH_FOREVERMACROMANAGERBESTWATER1",
	"SLASH_FOREVERMACROMANAGERBESTBANDAGE1",
	"ForeverMacroManagerCharacterDB", "SLASH_FOREVERMACROMANAGERSPECSWAP1",
	"SLASH_FOREVERMACROMANAGERRECRUIT1",
}

files["spec/"] = {
	std = "+busted",
	globals = { "CreateFrame", "UIParent", "MacroFrame", "MacroPopupFrame" },
}
