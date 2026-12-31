local Wow = require("spec.support.wow")

local function menuNode()
	local node = { entries = {} }
	local function add(self, caption, selected, action)
		local entry = menuNode()
		entry.caption, entry.selected, entry.action = caption, selected, action
		self.entries[#self.entries + 1] = entry
		return entry
	end
	function node:CreateTitle(caption) return add(self, caption) end
	function node:CreateDivider() return add(self, "---") end
	function node:CreateButton(caption, action) return add(self, caption, nil, action) end
	function node:CreateCheckbox(caption, selected, action) return add(self, caption, selected, action) end
	node.CreateRadio = node.CreateCheckbox
	return node
end

local function entry(node, caption)
	for _, value in ipairs(node.entries) do
		if value.caption == caption then return value end
	end
	error("Missing menu entry: " .. caption)
end

local function setup(libraryState, saved)
	local world = Wow.new()
	local env = world.env
	env.ForeverMacroManagerDB = saved
	world.bags, world.counts, world.objects, world.creations = { [0] = {} }, {}, {}, 0
	local broker = {}
	function broker:GetDataObjectByName(name) return world.objects[name] end
	function broker:NewDataObject(name, value)
		assert.is_nil(world.objects[name], "Each broker identity must be registered once")
		world.creations = world.creations + 1
		world.objects[name] = value
		return value
	end
	function world:library(state)
		env.LibStub = state ~= "missing" and function() if state == "ready" then return broker end end or nil
	end
	world:library(libraryState or "missing")
	env.ShowMacroFrame = function()
		assert.is_false(world.combat == true)
		world.macroOpens = (world.macroOpens or 0) + 1
	end
	env.GetNumMacros = function()
		world.macroScans = (world.macroScans or 0) + 1
		return 0, 0
	end
	env.MenuUtil = { CreateContextMenu = function(_, generator)
		world.menu = menuNode()
		generator(nil, world.menu)
	end }
	for _, name in ipairs({ "UseItemByName", "UseAction", "RunMacroText", "CastSpellByName",
		"PickupMacro", "CreateMacro", "EditMacro", "DeleteMacro" }) do
		env[name] = function() error("Broker must not execute or mutate macros: " .. name) end
	end
	for line in io.lines("ForeverMacroManager.toc") do
		if line:match("%.lua$") then world:load(line) end
	end
	world:event("ADDON_LOADED", "ForeverMacroManager")
	world:tick()
	function world:object() return self.objects.ForeverMacroManager end
	function world:context()
		self:object().OnClick(env.UIParent, "RightButton")
		return self.menu
	end
	return world, env.ForeverMacroManagerDB
end

describe("remaining Macro Manager broker", function()
	it("never maintains legacy helper bytes, indices or saved ownership when running alone", function()
		local world = Wow.new()
		local saved = { smartConsumables = { bandageEnabled = false, bandageTarget = "TARGET",
			lastBandage = 14530, records = { ["42"] = { kind = "bandage", fragment = "user-edited" } },
			entries = { bandage = "42" } }, foodBuffs = { selected = { 13932 } } }
		world.env.ForeverMacroManagerDB = saved
		local bodies = {
			"/fmm-best-bandage\r\n#fmm-sc:42\r\n/use [@player,nocombat] item:1251\r\n#fmm-end:42\r\n/say user",
			"/fmm-best-food\n#fmm-sc:17\n/use item:117\n#fmm-end:17\n/fmm-best-water",
			"/fmm-best-water\n/say no block",
		}
		world.env.GetNumMacros = function() return #bodies, 0 end
		world.env.GetMacroInfo = function(index) return "User " .. index, 777, bodies[index] end
		for _, name in ipairs({ "EditMacro", "CreateMacro", "DeleteMacro", "PickupMacro", "PlaceAction",
			"PickupAction", "SetBinding", "SetMacroItem", "SetMacroSpell" }) do
			world.env[name] = function() error("Migration must not mutate native state: " .. name) end
		end
		for line in io.lines("ForeverMacroManager.toc") do
			if line:match("%.lua$") then world:load(line) end
		end
		world:event("ADDON_LOADED", "ForeverMacroManager")
		world:event("PLAYER_LOGIN")
		world:event("BAG_UPDATE_DELAYED")
		world:event("UPDATE_MACROS")
		world:tick()
		assert.equals(saved.smartConsumables, world.env.ForeverMacroManagerDB.smartConsumables)
		assert.equals("user-edited", saved.smartConsumables.records["42"].fragment)
		assert.equals("42", saved.smartConsumables.entries.bandage)
		for index, body in ipairs(bodies) do
			local name, icon, actual = world.env.GetMacroInfo(index)
			assert.equals("User " .. index, name)
			assert.equals(777, icon)
			assert.equals(body, actual)
		end
		assert.is_nil(world.namespace.RefreshSmartConsumables)
		assert.is_nil(world.env.SlashCmdList.FOREVERMACROMANAGERBESTBANDAGE)
	end)

	it("retains legacy bandage data without registering an action or settings control", function()
		local saved = { smartConsumables = { bandageEnabled = false, bandageTarget = "TARGET",
			bandageIcon = "MACRO", lastBandage = 1251,
			records = { ["42"] = { kind = "bandage", fragment = "preserved" } }, entries = { bandage = "42" } } }
		local world, db = setup("ready", saved)
		assert.same(saved.smartConsumables, db.smartConsumables)
		assert.is_nil(world.namespace.InitializeSmartConsumables)
		assert.is_nil(world.namespace.ShowBandageMenu)
		assert.is_nil(world.env.SlashCmdList.FOREVERMACROMANAGERBESTBANDAGE)
		assert.is_nil(world.named.ForeverMacroManagerAnnounceSmartBandageEnabled)
	end)

	it("keeps settings and previews usable with no optional libraries", function()
		local world = setup()
		assert.is_nil(world:object())
		assert.equals(0, world.creations)
		world.env.SlashCmdList.FOREVERMACROMANAGER()
		assert.equals(42, world.openedCategory)
		world.namespace.PreviewAnnouncement()
		assert.matches("%[local preview%]", world.messages[#world.messages])
		assert.same({}, world.chat)
	end)

	it("registers only the FMM broker once when the library arrives late", function()
		local world = setup()
		world:library("ready")
		for _ = 1, 3 do
			world:event("ADDON_LOADED", "Titan")
			world:event("PLAYER_LOGIN")
			world:event("PLAYER_ENTERING_WORLD")
		end
		assert.equals(1, world.creations)
		assert.equals("FMM", world:object().label)
		assert.is_nil(world.objects.ForeverMacroManagerBandage)
		assert.is_nil(world.objects.ForeverMacroManagerRecruitment)
		for _, suffix in ipairs({ "Food", "Water", "FoodBuffs", "SpecGear" }) do
			assert.is_nil(world.objects["ForeverMacroManager" .. suffix])
		end
	end)

	it("synchronizes remaining toggles with native settings and the Custom form", function()
		local world, db = setup("ready")
		world.namespace.CreateAnnouncementSettings(world.env.UIParent, db, "BrokerCustom")
		assert.is_nil(world.named.BrokerCustomSmartBandageEnabled)
		entry(world:context(), "Enable cast announcements").action()
		assert.is_false(world.named.BrokerCustomEnabled:GetChecked())
		assert.is_false(world.named.ForeverMacroManagerAnnounceEnabled:GetChecked())
		local outputs = entry(world:context(), "Cast-announcement output")
		entry(outputs, "PREVIEW").action()
		assert.equals("Local preview (no chat)", world.named.BrokerCustomOutput.text)
		assert.is_nil(world.named.BrokerCustomSmartFoodEnabled)
		assert.is_nil(world.named.BrokerCustomSpecGear2)
	end)

	it("points tooltip recruitment guidance to the retained settings command", function()
		local world = setup("ready")
		local lines = {}
		world:object().OnTooltipShow({ AddLine = function(_, text) lines[#lines + 1] = text end })
		local text = table.concat(lines, "\n")
		assert.matches("Macro Manager's only Titan entry", text, 1, true)
		assert.is_nil(text:find("independent Titan entry", 1, true))
		local command = assert(text:match("/fmmrecruit (settings)"))
		local recruitment = world.named.ForeverMacroManagerRecruitmentSettings
		recruitment:Hide()
		world.env.SlashCmdList.FOREVERMACROMANAGERRECRUIT(command)
		assert.is_true(recruitment:IsShown())
		assert.same({}, world.chat)
	end)

	it("points Custom settings guidance to recruitment settings without promising a second entry", function()
		local world, db = setup("ready")
		local panel = world.namespace.CreateAnnouncementSettings(world.env.UIParent, db, "BrokerCustom")
		local lines = {}
		for _, child in ipairs(panel.children) do
			if child.kind == "FontString" then lines[#lines + 1] = child:GetText() end
		end
		local text = table.concat(lines, "\n")
		assert.matches("Macro Manager's only Titan entry", text, 1, true)
		assert.is_nil(text:find("Guild Recruitment has its own entry", 1, true))
		assert.is_nil(text:find("position each independently", 1, true))
		local command = assert(text:match("/fmmrecruit (settings)"))
		local recruitment = world.named.ForeverMacroManagerRecruitmentSettings
		recruitment:Hide()
		world.env.SlashCmdList.FOREVERMACROMANAGERRECRUIT(command)
		assert.is_true(recruitment:IsShown())
		assert.same({}, world.chat)
	end)

	it("preserves obsolete display and all moved settings without exposing them", function()
		local saved = { broker = { icon = "NONE", showFood = false },
			foodBuffs = { selected = { 13932 } },
			smartConsumables = { enabled = false, extraFoods = { 13932 }, lastFood = 13932,
				records = { ["42"] = { kind = "food", fragment = "preserved" } }, entries = { food = "42" } } }
		local world, db = setup("ready", saved)
		assert.same({ 13932 }, db.foodBuffs.selected)
		assert.same({ 13932 }, db.smartConsumables.extraFoods)
		assert.equals(13932, db.smartConsumables.lastFood)
		assert.equals("preserved", db.smartConsumables.records["42"].fragment)
		assert.equals("42", db.smartConsumables.entries.food)
		assert.is_false(db.smartConsumables.enabled)
		assert.equals("NONE", db.broker.icon)
		assert.equals("FMM", world:object().label)
		assert.is_nil(world.namespace.ToggleSpecGear)
		assert.is_nil(world.namespace.ShowFoodChoiceMenu)
	end)

	it("clears armed casts through menu changes, preserving announcement semantics", function()
		local world = setup("ready")
		world.spells[139] = { spellID = 139, name = "Renew" }
		world.party = true
		world.env.SlashCmdList.FOREVERMACROMANAGERANNOUNCE("139")
		world:event("UNIT_SPELLCAST_SENT", "player", "Friend", "Cast-1", 139)
		entry(world:context(), "Best-effort SAY fallback").action()
		world:event("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-1", 139)
		assert.same({}, world.chat)
	end)

	it("opens existing UI and previews locally, never group chat", function()
		local world = setup("ready")
		world.party = true
		world.namespace.SetAnnouncementSetting("sayFallback", true)
		world:object().OnClick(world.env.UIParent, "LeftButton")
		entry(world:context(), "Open macro window").action()
		assert.equals(2, world.macroOpens)
		entry(world:context(), "All settings").action()
		assert.equals(42, world.openedCategory)
		entry(world:context(), "Preview announcement locally (no chat)").action()
		assert.matches("%[local preview%]", world.messages[#world.messages])
		assert.same({}, world.chat)
	end)

	it("does not scan or mutate macros in combat", function()
		local world = setup("ready")
		world.combat = true
		local scans, macros = world.bagScans, world.macroScans
		world:event("PLAYER_REGEN_DISABLED")
		entry(world:context(), "Enable cast announcements").action()
		world:object().OnClick(world.env.UIParent, "LeftButton")
		entry(world:context(), "Open macro window").action()
		assert.is_nil(world.macroOpens)
		assert.equals(scans, world.bagScans)
		assert.equals(macros, world.macroScans)
		world.combat = false
		world:event("PLAYER_REGEN_ENABLED")
		world:tick()
		assert.is_nil(world.objects.ForeverMacroManagerBandage)
	end)
end)
