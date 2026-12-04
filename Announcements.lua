local addonName, ns = ...
local events = CreateFrame("Frame")
local arm
local seen = {}
local recent = {}
local ARM_SECONDS, CAST_SECONDS = 2, 15
local DEFAULT_TEMPLATE = "{spell} on {target}!"
local outputs = { AUTO = true, RAID = true, PARTY = true, PREVIEW = true }

-- Check before comparing, indexing, formatting or converting event/API values.
local function public(value)
	return issecretvalue and not issecretvalue(value)
end

local function text(value)
	return public(value) and type(value) == "string" and value ~= ""
		and not value:find("[%c|]")
end

local function clear()
	arm = nil
	events:SetScript("OnUpdate", nil)
end
ns.ClearAnnouncement = clear

local function notice(message)
	DEFAULT_CHAT_FRAME:AddMessage("Forever Macro Manager: " .. message)
end
ns.AnnouncementNotice = notice

function ns.ValidAnnouncementTemplate(value)
	return text(value) and #value <= 200 and value:find("%S") ~= nil
end

function ns.SetAnnouncementSetting(key, value)
	local valid = (key == "enabled" or key == "sayFallback") and type(value) == "boolean"
		or key == "output" and outputs[value] == true
		or key == "template" and ns.ValidAnnouncementTemplate(value)
	if not valid or not ForeverMacroManagerDB then return false end
	ForeverMacroManagerDB[key] = value
	ns.AnnouncementSettingsChanged(key)
	return true
end

local function settings()
	return ForeverMacroManagerDB
end

local function channel()
	local config = settings()
	if config.output == "PREVIEW" then return "PREVIEW" end
	if IsInRaid() then
		if config.output ~= "PARTY" then return "RAID" end
	elseif IsInGroup() and config.output ~= "RAID" then
		return "PARTY"
	end
	if config.sayFallback then return "SAY" end
end

function ns.PreviewAnnouncement()
	local message = settings().template:gsub("{spell}", function() return "Spell" end)
		:gsub("{target}", function() return "Target" end)
	notice("[local preview] " .. message)
end

local function spellInfo(identifier)
	local ok, info = pcall(C_Spell.GetSpellInfo, identifier)
	if not ok or not public(info) or type(info) ~= "table" then return end
	if not public(info.spellID) or type(info.spellID) ~= "number" or not text(info.name) then return end
	return info
end

local function matches(spellID)
	if spellID == arm.spellID then return true end
	if arm.exactID then return false end
	local info = spellInfo(spellID)
	return info and info.name:lower() == arm.name:lower()
end

local function expire()
	if arm and GetTime() >= arm.expires then clear() end
end

local function remember(guid)
	if seen[guid] then return end
	seen[guid] = true
	recent[#recent + 1] = guid
	if #recent > 64 then seen[table.remove(recent, 1)] = nil end
end

local function begin(message)
	expire()
	if not settings() then return end
	if not settings().enabled then
		clear()
		notice("announcements disabled; open /fmm settings.")
		return
	end
	if not public(message) or type(message) ~= "string" then clear(); return end
	local identifier = message:match("^%s*(.-)%s*$")
	if identifier == "" then
		clear()
		notice("use /fmmannounce <localized spell name or spell ID> before /cast. Settings: /fmm settings.")
		return
	end
	local id = tonumber(identifier)
	local info = spellInfo(id or identifier)
	if not info then
		clear()
		notice("spell unavailable; use a known localized spell name or spell ID.")
		return
	end
	-- Repeated macro presses must not replace an in-flight cast or extend it.
	if arm and arm.guid and arm.spellID == info.spellID then return end
	clear()
	local now = GetTime()
	arm = {
		spellID = info.spellID, name = info.name, exactID = id ~= nil,
		expires = now + ARM_SECONDS, channel = channel(),
	}
	events:SetScript("OnUpdate", expire)
end

local function sent(unit, target, guid, spellID)
	if not public(unit) or unit ~= "player" then return end
	if not text(guid) or not public(spellID) or type(spellID) ~= "number" then clear(); return end
	if seen[guid] then return end
	remember(guid)
	if not arm or arm.guid or not matches(spellID) then return end
	-- No fallback to target/focus/mouseover: only SENT knows the actual recipient.
	if not text(target) then clear(); return end
	arm.guid, arm.castSpellID, arm.target = guid, spellID, target
	arm.expires = GetTime() + CAST_SECONDS
end

local function succeeded(unit, guid, spellID)
	if not public(unit) or unit ~= "player" then return end
	if not text(guid) or not public(spellID) or type(spellID) ~= "number" then clear(); return end
	if not arm then remember(guid); return end
	if not arm.guid then
		if seen[guid] then return end
		remember(guid)
		if matches(spellID) then clear() end
		return
	end
	remember(guid)
	if guid ~= arm.guid or spellID ~= arm.castSpellID then return end
	local cast = arm
	clear()
	local config = settings()
	if not config.enabled or cast.channel ~= channel() or not cast.channel then return end
	local message = config.template:gsub("{spell}", function() return cast.name end)
		:gsub("{target}", function() return cast.target end)
	if #message > 255 then
		notice("announcement too long; shorten the message template in /fmm settings.")
		return
	end
	if cast.channel == "PREVIEW" then
		notice("[local preview] " .. message)
	else
		-- One attempt, in the success event. Never queue/retry restricted chat.
		local ok = pcall(C_ChatInfo.SendChatMessage, message, cast.channel)
		if not ok then notice("chat unavailable; announcement discarded (no retry).") end
	end
end

local function failed(unit, guid, spellID)
	if not public(unit) or unit ~= "player" then return end
	if not text(guid) or not public(spellID) or type(spellID) ~= "number" then clear(); return end
	if not arm then remember(guid); return end
	if arm.guid then
		if guid == arm.guid then clear() end
	elseif not seen[guid] and matches(spellID) then
		clear()
	end
	remember(guid)
end

local function initialize()
	if type(ForeverMacroManagerDB) ~= "table" then ForeverMacroManagerDB = {} end
	local config = settings()
	if type(config.enabled) ~= "boolean" then config.enabled = true end
	if not outputs[config.output] then config.output = "AUTO" end
	if type(config.sayFallback) ~= "boolean" then config.sayFallback = false end
	if not ns.ValidAnnouncementTemplate(config.template) then config.template = DEFAULT_TEMPLATE end
	ns.RegisterAnnouncementSettings(config)
end

SLASH_FOREVERMACROMANAGERANNOUNCE1 = "/fmmannounce"
SlashCmdList.FOREVERMACROMANAGERANNOUNCE = begin
SLASH_FOREVERMACROMANAGER1 = "/fmm"
SlashCmdList.FOREVERMACROMANAGER = function()
	if ns.AnnouncementSettingsCategory then
		Settings.OpenToCategory(ns.AnnouncementSettingsCategory:GetID())
	end
end

for _, event in ipairs({
	"ADDON_LOADED", "UNIT_SPELLCAST_SENT", "UNIT_SPELLCAST_SUCCEEDED",
	"UNIT_SPELLCAST_FAILED", "UNIT_SPELLCAST_FAILED_QUIET", "UNIT_SPELLCAST_INTERRUPTED",
	"GROUP_ROSTER_UPDATE", "PLAYER_ENTERING_WORLD", "PLAYER_LEAVING_WORLD",
}) do events:RegisterEvent(event) end
events:SetScript("OnEvent", function(_, event, ...)
	if event == "ADDON_LOADED" then
		if ... == addonName then
			initialize()
			events:UnregisterEvent("ADDON_LOADED")
		end
		return
	end
	if event == "GROUP_ROSTER_UPDATE" or event == "PLAYER_ENTERING_WORLD" or event == "PLAYER_LEAVING_WORLD" then
		clear()
		return
	end
	expire()
	if event == "UNIT_SPELLCAST_SENT" then sent(...)
	elseif event == "UNIT_SPELLCAST_SUCCEEDED" then succeeded(...)
	else failed(...) end
end)
