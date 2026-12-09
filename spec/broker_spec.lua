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
	it("persists the bandage target and independent enable switch across reload", function()
		local world, db = setup("ready")
		world.namespace.ShowBandageMenu(world.env.UIParent)
		assert.is_true(entry(world.menu, "Always self").selected())
		entry(world.menu, "Living friendly target, otherwise self").action()
		entry(world.menu, "Enable Best Bandage (independent of food/water)").action()
		assert.is_false(db.smartConsumables.bandageEnabled)
		local reload = setup("ready", db)
		reload.namespace.ShowBandageMenu(reload.env.UIParent)
		assert.is_true(entry(reload.menu, "Living friendly target, otherwise self").selected())
		assert.is_false(entry(reload.menu, "Enable Best Bandage (independent of food/water)").selected())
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

	it("registers remaining brokers once when the library arrives late", function()
		local world = setup()
		world:library("ready")
		for _ = 1, 3 do
			world:event("ADDON_LOADED", "Titan")
			world:event("PLAYER_LOGIN")
			world:event("PLAYER_ENTERING_WORLD")
		end
		assert.equals(3, world.creations)
		assert.equals("FMM", world:object().label)
		assert.is_truthy(world.objects.ForeverMacroManagerBandage)
		assert.is_truthy(world.objects.ForeverMacroManagerRecruitment)
		for _, suffix in ipairs({ "Food", "Water", "FoodBuffs", "SpecGear" }) do
			assert.is_nil(world.objects["ForeverMacroManager" .. suffix])
		end
	end)

	it("synchronizes remaining toggles with native settings and the Custom form", function()
		local world, db = setup("ready")
		world.namespace.CreateAnnouncementSettings(world.env.UIParent, db, "BrokerCustom")
		entry(world:context(), "Enable Best Bandage").action()
		assert.is_false(world.named.BrokerCustomSmartBandageEnabled:GetChecked())
		assert.is_false(world.named.ForeverMacroManagerAnnounceSmartBandageEnabled:GetChecked())
		world.named.BrokerCustomSmartBandageEnabled:Click()
		assert.is_true(entry(world:context(), "Enable Best Bandage").selected())
		entry(world:context(), "Enable cast announcements").action()
		assert.is_false(world.named.BrokerCustomEnabled:GetChecked())
		assert.is_false(world.named.ForeverMacroManagerAnnounceEnabled:GetChecked())
		local outputs = entry(world:context(), "Cast-announcement output")
		entry(outputs, "PREVIEW").action()
		assert.equals("Local preview (no chat)", world.named.BrokerCustomOutput.text)
		assert.is_nil(world.named.BrokerCustomSmartFoodEnabled)
		assert.is_nil(world.named.BrokerCustomSpecGear2)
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

	it("does not scan or mutate macros in combat; retained toggles defer maintenance", function()
		local world = setup("ready")
		world.combat = true
		local scans, macros = world.bagScans, world.macroScans
		world:event("PLAYER_REGEN_DISABLED")
		entry(world:context(), "Enable Best Bandage").action()
		world:object().OnClick(world.env.UIParent, "LeftButton")
		entry(world:context(), "Open macro window").action()
		assert.is_nil(world.macroOpens)
		assert.equals(scans, world.bagScans)
		assert.equals(macros, world.macroScans)
		world.combat = false
		world:event("PLAYER_REGEN_ENABLED")
		world:tick()
		assert.equals("off", world.objects.ForeverMacroManagerBandage.text)
	end)
end)
