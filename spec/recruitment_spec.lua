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

local function editor(world, index)
	return world.named["ForeverMacroManagerRecruitmentCard" .. index .. "Editor"]
end

local function deleteCard(world, index)
	world.named["ForeverMacroManagerRecruitmentCard" .. index .. "Delete"]:Click()
end

local function open(world, ns)
	world.settings.panel:SetSize(700, 600)
	ns.OpenRecruitmentSettings()
end

local function feedback(edit)
	for _, region in ipairs(edit.parent.children) do
		if region.kind == "FontString" and region:GetText() and region:GetText():find("UTF%-8 bytes") then
			return region:GetText()
		end
	end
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

	it("uses all entries once per cycle through the hardware slash entry with Titan installed", function()
		local world = setup({ "One", "Two", "Three" }, true)
		for _ = 1, 2 do
			for _ = 1, 3 do world.env.SlashCmdList.FOREVERMACROMANAGERRECRUIT("") end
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
		open(world, ns)
		assert.equals(42, world.openedCategory)
		local edit = editor(world, 1)
		assert.equals("Saved", edit:GetText())
		edit:SetText("Changed")
		assert.same({ "Changed" }, ns.RecruitmentMessages())
		edit:SetText("Invalid\nDraft")
		world.settings.panel:Hide()
		slash("settings")
		assert.equals("Invalid\nDraft", edit:GetText())
		assert.same({ "Changed" }, ns.RecruitmentMessages())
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
		open(world, ns)
		assert.equals("corrupted", world.env.ForeverMacroManagerDB.recruitment)
		world.named.ForeverMacroManagerRecruitmentAdd:Click()
		editor(world, 1):SetText("Repaired")
		assert.same({ "Repaired" }, ns.RecruitmentMessages())
		assert.same({}, world.chat)
	end)

	it("autosaves cards independently while retaining invalid drafts and last valid messages", function()
		local world, ns = setup({ "First", "Second" })
		open(world, ns)
		editor(world, 1):SetText("Not\nTwo messages")
		editor(world, 2):SetText("Second edited")
		assert.same({ "First", "Second edited" }, world.env.ForeverMacroManagerDB.recruitment)
		assert.equals("Not\nTwo messages", editor(world, 1):GetText())
		assert.matches("Not saved", feedback(editor(world, 1)))
		assert.matches("Saved account%-wide", feedback(editor(world, 2)))
		editor(world, 1):SetText("First repaired")
		assert.same({ "First repaired", "Second edited" }, ns.RecruitmentMessages())
		assert.same({}, world.chat)
	end)

	it("counts UTF-8 bytes live without truncating overlength, control, markup or blank drafts", function()
		local world, ns = setup({ "Original" })
		open(world, ns)
		local edit = editor(world, 1)
		local valid = string.rep("é", 127) .. "!"
		edit:SetText(valid)
		assert.matches("^255/255 UTF%-8 bytes", feedback(edit))
		assert.same({ valid }, ns.RecruitmentMessages())
		for _, invalid in ipairs({ string.rep("é", 128), "", "   ", "One\r\nTwo", "|Hlink", "\226\130" }) do
			edit:SetText(invalid)
			assert.equals(invalid, edit:GetText())
			assert.matches("^" .. #invalid .. "/255 UTF%-8 bytes", feedback(edit))
			assert.matches("Not saved", feedback(edit))
			assert.same({ valid }, ns.RecruitmentMessages())
		end
		assert.same({}, world.chat)
	end)

	it("adds drafts without saving and deletes the corresponding saved slots through to an empty pool", function()
		local world, ns = setup({ "One", "Two" })
		open(world, ns)
		local saved = world.env.ForeverMacroManagerDB.recruitment
		world.named.ForeverMacroManagerRecruitmentAdd:Click()
		assert.equals("", editor(world, 3):GetText())
		assert.equals(saved, world.env.ForeverMacroManagerDB.recruitment)
		editor(world, 3):SetText("Bad\nDraft")
		world.named.ForeverMacroManagerRecruitmentAdd:Click()
		editor(world, 4):SetText("Four")
		assert.same({ "One", "Two", "Four" }, ns.RecruitmentMessages())
		editor(world, 2):SetText("")
		deleteCard(world, 1)
		assert.same({ "Two", "Four" }, ns.RecruitmentMessages())
		editor(world, 3):SetText("Three")
		assert.same({ "Two", "Three", "Four" }, ns.RecruitmentMessages())
		deleteCard(world, 2)
		deleteCard(world, 3)
		deleteCard(world, 4)
		assert.same({}, ns.RecruitmentMessages())
		assert.equals(0, world.named.ForeverMacroManagerRecruitmentScroll:GetVerticalScroll())
		world.named.ForeverMacroManagerRecruitmentAdd:Click()
		saved = world.env.ForeverMacroManagerDB.recruitment
		deleteCard(world, 5)
		assert.equals(saved, world.env.ForeverMacroManagerDB.recruitment)
		assert.same({}, world.chat)
	end)

	it("preserves focus, caret and draft widgets during edits, wrapping, add/delete and reopen", function()
		local world, ns = setup({ "One", "Two", "Three", "Four" })
		open(world, ns)
		local edit = editor(world, 4)
		local scroll = world.named.ForeverMacroManagerRecruitmentScroll
		edit:SetFocus()
		edit:SetText(string.rep("word ", 48))
		edit:SetCursorPosition(17)
		edit:Fire("OnCursorChanged", 0, -28, 1, 14)
		local before = scroll:GetVerticalScroll()
		assert.is_true(before > 0)
		scroll:Fire("OnSizeChanged")
		assert.equals(edit, editor(world, 4))
		assert.is_true(edit:HasFocus())
		assert.equals(17, edit:GetCursorPosition())
		assert.equals(before, scroll:GetVerticalScroll())
		local height = edit:GetHeight()
		world.settings.panel:SetWidth(500)
		scroll:Fire("OnSizeChanged")
		assert.is_true(edit:GetHeight() > height)
		deleteCard(world, 1)
		assert.is_true(edit:HasFocus())
		assert.equals(17, edit:GetCursorPosition())
		world.named.ForeverMacroManagerRecruitmentAdd:Click()
		assert.is_false(edit:HasFocus())
		assert.is_true(editor(world, 5):HasFocus())
		editor(world, 5):SetText("Unsaved\nnew draft")
		editor(world, 5):SetCursorPosition(3)
		local position = scroll:GetVerticalScroll()
		world.settings.panel:Hide()
		assert.is_false(editor(world, 5):HasFocus())
		ns.OpenRecruitmentSettings()
		assert.equals(position, scroll:GetVerticalScroll())
		assert.equals("Unsaved\nnew draft", editor(world, 5):GetText())
		assert.equals(3, editor(world, 5):GetCursorPosition())
		assert.same({}, world.chat)
	end)

	it("reserves wrapped height and caret scrolling for long tokens, including invalid drafts", function()
		local saved = string.rep("x", 255)
		local world, ns = setup({ saved, "Next card" })
		open(world, ns)
		local edit = editor(world, 1)
		local scroll = world.named.ForeverMacroManagerRecruitmentScroll
		assert.is_true(edit:GetHeight() >= 64)
		world.settings.panel:SetWidth(500)
		scroll:Fire("OnSizeChanged")
		edit:SetFocus()
		local draft = string.rep("x", 1800)
		edit:SetText(draft)
		assert.is_true(edit:GetHeight() >= 420)
		assert.is_true(editor(world, 2).parent:GetTop() < edit:GetBottom())
		assert.is_true(scroll:GetVerticalScrollRange() > 0)
		edit:Fire("OnCursorChanged", 0, -406, 1, 14)
		assert.is_true(scroll:GetVerticalScroll() + scroll:GetHeight() >= 456)
		assert.equals(draft, edit:GetText())
		assert.matches("Not saved", feedback(edit))
		assert.same({ saved, "Next card" }, ns.RecruitmentMessages())
		assert.same({}, world.chat)
	end)

	it("never persists on rendering, reopening, validating or adding/deleting blank drafts", function()
		local world, ns = setup({ "One", "Two" })
		local saved = world.env.ForeverMacroManagerDB.recruitment
		local saves, original = 0, ns.SaveRecruitmentMessages
		ns.SaveRecruitmentMessages = function(messages) saves = saves + 1; return original(messages) end
		open(world, ns)
		local scroll = world.named.ForeverMacroManagerRecruitmentScroll
		scroll:Fire("OnSizeChanged")
		editor(world, 1):SetText("One")
		ns.ValidateRecruitmentMessage("Valid")
		world.named.ForeverMacroManagerRecruitmentAdd:Click()
		deleteCard(world, 3)
		world.settings.panel:Hide()
		ns.OpenRecruitmentSettings()
		world:tick()
		assert.equals(0, saves)
		assert.equals(saved, world.env.ForeverMacroManagerDB.recruitment)
		assert.same({}, world.chat)
	end)

	it("keeps native wheel scrolling usable with wrapped stacked cards", function()
		local world, ns = setup({ string.rep("One ", 60), string.rep("Two ", 60), string.rep("Three ", 40) })
		open(world, ns)
		local scroll = world.named.ForeverMacroManagerRecruitmentScroll
		assert.equals(0, scroll:GetVerticalScroll())
		scroll:Fire("OnMouseWheel", -1)
		assert.is_true(scroll:GetVerticalScroll() > 0)
		assert.equals(1, scroll.nativeWheelCalls)
		scroll:Fire("OnMouseWheel", 1)
		assert.equals(0, scroll:GetVerticalScroll())
		assert.same({}, world.chat)
	end)

	it("keeps a failed save or deletion editable and reports the failure on its card", function()
		local world, ns = setup({ "One", "Two" })
		open(world, ns)
		world.env.ForeverMacroManagerDB = nil
		editor(world, 1):SetText("Edited")
		assert.equals("Edited", editor(world, 1):GetText())
		assert.matches("settings are not initialized", feedback(editor(world, 1)))
		deleteCard(world, 1)
		assert.is_true(editor(world, 1).parent:IsVisible())
		assert.matches("Not saved", feedback(editor(world, 1)))
		world.env.ForeverMacroManagerDB = { recruitment = { "One", "Two" } }
		editor(world, 2):SetText("Second edit")
		assert.same({ "One", "Second edit" }, ns.RecruitmentMessages())
		editor(world, 1):SetText("Recovered")
		assert.same({ "Recovered", "Second edit" }, ns.RecruitmentMessages())
		assert.same({}, world.chat)
	end)

	it("resets the shared shuffle after a valid UI edit without sending until activation", function()
		local world, ns = setup({ "One", "Two", "Three" }, true)
		ns.SendRecruitment()
		open(world, ns)
		editor(world, 1):SetText("New one")
		editor(world, 2):SetText("New two")
		editor(world, 3):SetText("New three")
		assert.equals(1, #world.chat)
		world.env.SlashCmdList.FOREVERMACROMANAGERRECRUIT("")
		world.env.SlashCmdList.FOREVERMACROMANAGERRECRUIT("")
		ns.SendRecruitment()
		assert.same({ ["New one"] = 1, ["New two"] = 1, ["New three"] = 1 }, seen(world, 2, 4))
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

	it("never registers a recruitment broker while retaining slash sends and settings with Titan", function()
		local world, ns = setup({ "Message" }, true)
		assert.is_nil(world.objects.ForeverMacroManagerRecruitment)
		world:event("ADDON_LOADED", "Titan")
		world:event("PLAYER_LOGIN")
		world:event("PLAYER_ENTERING_WORLD")
		world:tick(60)
		assert.is_nil(world.objects.ForeverMacroManagerRecruitment)
		world.env.SlashCmdList.FOREVERMACROMANAGERRECRUIT("settings")
		assert.equals(42, world.openedCategory)
		assert.same({}, world.chat)
		assert.same({ "Message" }, ns.RecruitmentMessages())
		world.env.SlashCmdList.FOREVERMACROMANAGERRECRUIT("")
		assert.same({ { "Message", "CHANNEL", nil, 1 } }, world.chat)
	end)

	it("does not register a recruitment broker when LibDataBroker loads after the addon", function()
		local world, ns = setup({ "Message" })
		world.env.LibStub = function() error("recruitment must not request LibDataBroker") end
		world:event("ADDON_LOADED", "LibDataBroker-1.1")
		world:event("ADDON_LOADED", "Titan")
		world:event("PLAYER_LOGIN")
		world:event("PLAYER_ENTERING_WORLD")
		assert.same({}, world.objects)
		open(world, ns)
		assert.equals(42, world.openedCategory)
		assert.same({}, world.chat)
	end)
end)
