local Wow = require("spec.support.wow")

local function setup(pool, titan)
	local world = Wow.new()
	local env, ns = world.env, world.namespace
	env.ForeverMacroManagerDB = { recruitment = pool }
	world.channelID, world.channelName, world.objects = 1, "Not necessarily General", {}
	env.GetChannelName = function(requested)
		assert.equals(1, requested)
		return world.channelID, world.channelName
	end
	env.C_ChatInfo.SendChatMessage = function(message, kind, language, target)
		world.chat[#world.chat + 1] = { message, kind, language, target }
		if world.failSend then error("hardware action required") end
		-- Native API has no documented return values.
	end
	if titan then
		env.LibStub = function()
			return {
				GetDataObjectByName = function(_, name) return world.objects[name] end,
				NewDataObject = function(_, name, object) world.objects[name] = object; return object end,
			}
		end
	end
	ns.AnnouncementNotice = function(message) world.messages[#world.messages + 1] = message end
	world:load("Recruitment.lua")
	world:load("RecruitmentUI.lua")
	world:event("ADDON_LOADED", "ForeverMacroManager")
	world.settings.panel:Hide()
	return world, ns
end

local function seen(world, first, last)
	local result = {}
	for index = first, last do result[world.chat[index][1]] = (result[world.chat[index][1]] or 0) + 1 end
	return result
end

describe("bounded guild recruitment", function()
	it("initializes twelve valid defaults once and preserves saved empty pools", function()
		local world, ns = setup()
		local messages = assert(ns.RecruitmentMessages())
		assert.equals(12, #messages)
		assert.same({}, world.chat)
		local saved = world.env.ForeverMacroManagerDB
		ns.SaveRecruitmentText("")
		world:load("Recruitment.lua")
		world:event("ADDON_LOADED", "ForeverMacroManager")
		assert.equals(saved, world.env.ForeverMacroManagerDB)
		assert.same({}, ns.RecruitmentMessages())
		assert.is_false(ns.SendRecruitment())
		assert.matches("empty", world.messages[#world.messages])
		assert.same({}, world.chat)
	end)

	it("uses all entries once per cycle across Titan and the hardware slash entry", function()
		local world = setup({ "One", "Two", "Three" }, true)
		local broker = world.objects.ForeverMacroManagerRecruitment
		for _ = 1, 2 do
			broker.OnClick(nil, "LeftButton")
			world.env.SlashCmdList.FOREVERMACROMANAGERRECRUIT("")
			broker.OnClick(nil, "LeftButton")
		end
		assert.equals(6, #world.chat)
		assert.same({ One = 1, Two = 1, Three = 1 }, seen(world, 1, 3))
		assert.same({ One = 1, Two = 1, Three = 1 }, seen(world, 4, 6))
		for _, attempt in ipairs(world.chat) do
			assert.equals("CHANNEL", attempt[2])
			assert.is_nil(attempt[3])
			assert.equals(1, attempt[4])
		end
		assert.matches("delivery is not confirmed", world.messages[#world.messages])
	end)

	it("sends a full 255-byte multibyte message unchanged", function()
		local message = string.rep("é", 127) .. "!"
		local world, ns = setup({ message })
		assert.is_true(ns.SendRecruitment())
		assert.same({ { message, "CHANNEL", nil, 1 } }, world.chat)
	end)

	it("rejects a 256-byte UTF-8 message atomically rather than splitting or shortening it", function()
		local world, ns = setup({ "Good", string.rep("é", 128) })
		assert.is_false(ns.SendRecruitment())
		assert.matches("255 UTF%-8 bytes", world.messages[#world.messages])
		assert.same({}, world.chat)
		assert.is_false(ns.SaveRecruitmentText("Good\n" .. string.rep("é", 128)))
		assert.equals(256, #world.env.ForeverMacroManagerDB.recruitment[2])
	end)

	for _, invalid in ipairs({
		false, "not a list", { [2] = "Hole" }, { extra = "key" }, { true },
		{ "" }, { " \t" }, { "Line\nbreak" }, { "|Hlink" },
		{ "\192\128" }, { "\237\160\128" }, { "\244\144\128\128" }, { "\226\130" },
	}) do
		it("fails closed for malformed configuration " .. tostring(invalid), function()
			local world, ns = setup(invalid)
			assert.is_false(ns.SendRecruitment())
			assert.same({}, world.chat)
			assert.matches("Recruitment:", world.messages[#world.messages])
			assert.equals(invalid, world.env.ForeverMacroManagerDB.recruitment)
		end)
	end

	it("rejects unreadable secret configuration without sending", function()
		local world, ns = setup({ "Readable" })
		world.secrets.Readable = true
		assert.is_false(ns.SendRecruitment())
		assert.same({}, world.chat)
	end)

	it("invalidates old rotation after same-size direct edits and saved edits", function()
		local world, ns = setup({ "Old one", "Old two", "Old three" })
		ns.SendRecruitment()
		world.env.ForeverMacroManagerDB.recruitment = { "New one", "New two", "New three" }
		for _ = 1, 3 do ns.SendRecruitment() end
		assert.same({ ["New one"] = 1, ["New two"] = 1, ["New three"] = 1 }, seen(world, 2, 4))
		assert.is_true(ns.SaveRecruitmentText("Only saved"))
		ns.SendRecruitment()
		assert.equals("Only saved", world.chat[5][1])
		local snapshot = ns.RecruitmentMessages()
		snapshot[1] = "Not saved"
		assert.same({ "Only saved" }, ns.RecruitmentMessages())
	end)

	it("preserves byte-for-byte editor content and leaves a valid pool untouched on invalid saves", function()
		local world, ns = setup({ "Original" })
		assert.is_true(ns.SaveRecruitmentText("  First  \r\nSecond ’"))
		assert.same({ "  First  ", "Second ’" }, ns.RecruitmentMessages())
		assert.is_false(ns.SaveRecruitmentText("Bad\n\nLine"))
		assert.same({ "  First  ", "Second ’" }, ns.RecruitmentMessages())
		assert.same({}, world.chat)
	end)

	it("has no fallback when literal channel 1 is absent or unreadable", function()
		local world, ns = setup({ "Message" })
		world.channelID = 2
		assert.is_false(ns.SendRecruitment())
		world.channelID, world.channelName = 1, ""
		assert.is_false(ns.SendRecruitment())
		world.channelName = "Secret"
		world.secrets.Secret = true
		assert.is_false(ns.SendRecruitment())
		world.env.GetChannelName = function() error("lookup failed") end
		assert.is_false(ns.SendRecruitment())
		world.env.GetChannelName = nil
		assert.is_false(ns.SendRecruitment())
		assert.same({}, world.chat)
	end)

	it("does not consume rotation before an unavailable API recovers", function()
		local world, ns = setup({ "One", "Two" })
		ns.SendRecruitment()
		local send = world.env.C_ChatInfo.SendChatMessage
		world.env.C_ChatInfo.SendChatMessage = nil
		assert.is_false(ns.SendRecruitment())
		world.env.C_ChatInfo = nil
		assert.is_false(ns.SendRecruitment())
		world.env.C_ChatInfo = { SendChatMessage = send }
		ns.SendRecruitment()
		assert.same({ One = 1, Two = 1 }, seen(world, 1, 2))
	end)

	it("attempts once on synchronous native failure, consumes that entry and never retries on events", function()
		local world, ns = setup({ "One", "Two" })
		world.failSend = true
		assert.is_false(ns.SendRecruitment())
		assert.equals(1, #world.chat)
		assert.matches("send failed synchronously", world.messages[#world.messages])
		assert.matches("hardware action required", world.messages[#world.messages])
		world:event("PLAYER_ENTERING_WORLD")
		world:event("PLAYER_LOGIN")
		world:tick(60)
		assert.equals(1, #world.chat)
		world.failSend = false
		ns.SendRecruitment()
		assert.same({ One = 1, Two = 1 }, seen(world, 1, 2))
	end)

	it("offers editable configuration without Titan and never sends from configuration or refreshes", function()
		local world, ns = setup({ "Saved" })
		local slash = world.env.SlashCmdList.FOREVERMACROMANAGERRECRUIT
		slash("settings")
		assert.equals(42, world.openedCategory)
		local editor = world.named.ForeverMacroManagerRecruitmentEditor
		assert.equals("Saved", editor:GetText())
		editor:SetText("Changed\nAlso changed")
		world.named.ForeverMacroManagerRecruitmentSave:Click()
		assert.same({ "Changed", "Also changed" }, ns.RecruitmentMessages())
		editor:SetText("Unsaved")
		world.settings.panel:Hide()
		slash("settings")
		assert.equals("Changed\nAlso changed", editor:GetText())
		editor:SetText("Discard")
		world.named.ForeverMacroManagerRecruitmentReload:Click()
		assert.equals("Changed\nAlso changed", editor:GetText())
		world:event("PLAYER_LOGIN")
		world:event("PLAYER_ENTERING_WORLD")
		world:event("ADDON_LOADED", "Titan")
		world:tick(100)
		slash("unknown")
		assert.same({}, world.chat)
		slash("")
		assert.equals(1, #world.chat)
	end)

	it("allows an invalid saved pool to be repaired explicitly without restoring defaults", function()
		local world, ns = setup("corrupted")
		ns.OpenRecruitmentSettings()
		assert.equals("", world.named.ForeverMacroManagerRecruitmentEditor:GetText())
		world.named.ForeverMacroManagerRecruitmentEditor:SetText("Repaired")
		world.named.ForeverMacroManagerRecruitmentSave:Click()
		assert.same({ "Repaired" }, ns.RecruitmentMessages())
		assert.same({}, world.chat)
	end)

	it("links both existing settings surfaces to the recruitment editor", function()
		local world, ns = setup({ "Saved" })
		ns.ThemeText = function() end
		world:load("Settings.lua")
		local config = { enabled = false, sayFallback = false, template = "{spell}", output = "AUTO" }
		ns.CreateAnnouncementSettings(world.env.UIParent, config, "NativeRecruitment")
		ns.CreateAnnouncementSettings(world.env.UIParent, config, "CustomRecruitment")
		world.named.NativeRecruitmentRecruitment:Click()
		assert.equals(42, world.openedCategory)
		world.openedCategory = nil
		world.named.CustomRecruitmentRecruitment:Click()
		assert.equals(42, world.openedCategory)
		assert.same({}, world.chat)
	end)

	it("registers an independent broker idempotently and treats right/middle clicks as non-sends", function()
		local world, ns = setup({ "Message" }, true)
		local first = world.objects.ForeverMacroManagerRecruitment
		world:event("ADDON_LOADED", "Titan")
		world:event("PLAYER_LOGIN")
		assert.equals(first, world.objects.ForeverMacroManagerRecruitment)
		first.OnClick(nil, "MiddleButton")
		first.OnClick(nil, "RightButton")
		assert.equals(42, world.openedCategory)
		assert.same({}, world.chat)
		assert.same({ "Message" }, ns.RecruitmentMessages())
	end)
end)
