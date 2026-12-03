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
		assert.is_nil(world.objects[name], "Only one broker object may be created")
		world.creations = world.creations + 1
		world.objects[name] = value
		return value
	end
	function world:library(state)
		env.LibStub = state ~= "missing" and function(name, silent)
			assert.equals("LibDataBroker-1.1", name)
			assert.is_true(silent)
			if state == "ready" then return broker end
		end or nil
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
	env.C_Item.GetItemInfo = function(id)
		return "Item " .. id, nil, nil, nil, 1, nil, nil, nil, nil, nil, nil, 0, 5
	end
	env.C_Item.GetItemInfoInstant = function(id) return id, nil, nil, nil, nil, 0, 5 end
	env.C_Item.IsUsableItem = function() return true end
	env.C_Item.GetItemCount = function(id) return world.counts[id] or 0 end
	env.C_Item.GetItemIconByID = function(id) return id + 100000 end
	env.MenuUtil = { CreateContextMenu = function(_, generator)
		world.menu = menuNode()
		generator(nil, world.menu)
	end }
	for _, name in ipairs({ "UseItemByName", "UseAction", "RunMacroText", "CastSpellByName",
		"PickupMacro", "CreateMacro", "EditMacro", "DeleteMacro" }) do
		env[name] = function() error("Broker must not execute or create/pick up macros: " .. name) end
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
	function world:carry(ids, counts)
		self.bags[0], self.counts = ids, counts
		self:event("BAG_UPDATE_DELAYED")
		self:tick()
	end
	return world, env.ForeverMacroManagerDB
end

describe("optional Titan / LibDataBroker entry", function()
	it("keeps all normal settings and previews usable with no optional libraries", function()
		local world, db = setup()
		assert.is_nil(world:object())
		assert.equals(0, world.creations)
		world.env.SlashCmdList.FOREVERMACROMANAGER()
		assert.equals(42, world.openedCategory)
		world.namespace.PreviewAnnouncement()
		assert.matches("%[local preview%]", world.messages[#world.messages])
		assert.same({}, world.chat)
		assert.is_true(db.smartConsumables.enabled)
	end)

	it("registers once when LibStub and its library arrive late, retaining identity across world/addon events", function()
		local world = setup()
		world:library("empty")
		world:event("ADDON_LOADED", "AnUnrelatedAddon")
		assert.is_nil(world:object())
		world:library("ready")
		world:event("ADDON_LOADED", "Titan")
		local object = world:object()
		assert.equals("data source", object.type)
		for _ = 1, 3 do
			world:event("PLAYER_LOGIN")
			world:event("PLAYER_ENTERING_WORLD")
			world:event("ADDON_LOADED", "Titan")
		end
		assert.equals(1, world.creations)
		assert.equals(object, world:object())
	end)

	it("projects actual selection/count changes and chosen icons without selecting items itself", function()
		local world = setup("ready")
		local object = world:object()
		world:carry({ 117, 159 }, { [117] = 4, [159] = 7 })
		assert.matches("Food x4", object.text, 1, true)
		assert.matches("Water x7", object.text, 1, true)
		world.namespace.SetBrokerSetting("icon", "FOOD")
		assert.equals(100117, object.icon)
		world:carry({ 1113, 117 }, { [1113] = 2, [117] = 4 })
		assert.matches("Food x2", object.text, 1, true)
		assert.matches("Water none", object.text, 1, true)
		assert.equals(101113, object.icon)
		world:carry({}, {})
		assert.matches("Food none", object.text, 1, true)
		assert.equals(134400, object.icon)
	end)

	it("synchronizes menu toggles with both native settings and the Custom form", function()
		local world, db = setup("ready")
		local ns = world.namespace
		local custom = ns.CreateAnnouncementSettings(world.env.UIParent, db, "BrokerCustom")
		custom:Show()
		entry(world:context(), "Enable Best Food").action()
		assert.is_false(db.smartConsumables.foodEnabled)
		assert.is_false(world.named.ForeverMacroManagerAnnounceSmartFoodEnabled:GetChecked())
		assert.is_false(world.named.BrokerCustomSmartFoodEnabled:GetChecked())
		assert.matches("Food off", world:object().text, 1, true)
		world.named.BrokerCustomSmartFoodEnabled:Click()
		assert.is_true(entry(world:context(), "Enable Best Food").selected())
		entry(world:context(), "Enable cast announcements").action()
		assert.is_false(world.named.BrokerCustomEnabled:GetChecked())
		assert.is_false(world.named.ForeverMacroManagerAnnounceEnabled:GetChecked())
		assert.is_nil(world:object().text:find("Casts", 1, true))
		world.named.ForeverMacroManagerAnnounceEnabled:Click()
		local outputs = entry(world:context(), "Cast-announcement output")
		entry(outputs, "PREVIEW").action()
		assert.equals("PREVIEW", db.output)
		assert.equals("Local preview (no chat)", world.named.BrokerCustomOutput.text)
		assert.is_nil(world:object().text:find("PREVIEW", 1, true))
	end)

	it("persists one customized entry across reload and validates malformed saved choices", function()
		local world, db = setup("ready", {
			broker = { icon = "invalid", label = 5, showFood = "yes", showAnnouncements = true },
		})
		local ns = world.namespace
		assert.equals("ADDON", db.broker.icon)
		assert.is_false(ns.SetBrokerSetting("icon", "invalid"))
		assert.is_false(ns.SetBrokerSetting("extra", true))
		assert.is_false(ns.SetSmartConsumableSetting("combined", "invalid"))
		assert.is_false(ns.SetAnnouncementSetting("output", "SAY"))
		world.named.ForeverMacroManagerAnnounceBrokershowFood:Click()
		assert.is_false(db.broker.showFood)
		ns.SetBrokerSetting("showWater", false)
		assert.is_false(ns.SetBrokerSetting("showAnnouncements", false))
		ns.SetBrokerSetting("label", "FULL")
		ns.SetBrokerSetting("icon", "NONE")
		assert.equals("Forever Macro Manager", world:object().label)
		assert.equals("", world:object().icon)
		assert.equals("FMM", world:object().text)
		local reload, restored = setup("ready", db)
		assert.equals(1, reload.creations)
		assert.equals("NONE", restored.broker.icon)
		assert.equals("Forever Macro Manager", reload:object().label)
		assert.equals("", reload:object().icon)
		assert.equals("FMM", reload:object().text)
	end)

	it("updates entry display dropdowns in both settings views without creating another object", function()
		local world, db = setup("ready")
		world.namespace.CreateAnnouncementSettings(world.env.UIParent, db, "BrokerCustom")
		assert.is_nil(world.named.BrokerCustomBrokershowAnnouncements)
		assert.is_nil(world.named.ForeverMacroManagerAnnounceBrokershowAnnouncements)
		local labels = world.named.BrokerCustomBrokerlabel.menu
		for _, option in ipairs(labels) do
			if option.label == "Forever Macro Manager" then option.action() end
		end
		assert.equals("Forever Macro Manager", world:object().label)
		assert.equals("Forever Macro Manager", world.named.ForeverMacroManagerAnnounceBrokerlabel.text)
		world:carry({ 159 }, { [159] = 8 })
		for _, option in ipairs(world.named.ForeverMacroManagerAnnounceBrokericon.menu) do
			if option.label == "Selected water" then option.action() end
		end
		assert.equals(100159, world:object().icon)
		assert.equals("Selected water", world.named.BrokerCustomBrokericon.text)
		local texture = {}
		world.secrets[texture] = true
		world.env.C_Item.GetItemIconByID = function() return texture end
		world:event("PLAYER_ENTERING_WORLD")
		assert.equals(134400, world:object().icon)
		assert.is_nil(world:object().text:find("Casts", 1, true))
		assert.equals(1, world.creations)
	end)

	it("clears an armed cast through menu setting changes, using the existing announcement semantics", function()
		local world = setup("ready")
		world.spells[139] = { spellID = 139, name = "Renew" }
		world.party = true
		world.env.SlashCmdList.FOREVERMACROMANAGERANNOUNCE("139")
		world:event("UNIT_SPELLCAST_SENT", "player", "Friend", "Cast-1", 139)
		entry(world:context(), "Best-effort SAY fallback").action()
		world:event("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-1", 139)
		assert.same({}, world.chat)
		assert.is_true(world.env.ForeverMacroManagerDB.sayFallback)
	end)

	it("opens existing UI only and previews locally without group chat, even with SAY fallback", function()
		local world = setup("ready")
		world.party = true
		world.namespace.SetAnnouncementSetting("sayFallback", true)
		world.namespace.SetAnnouncementSetting("output", "RAID")
		world:object().OnClick(world.env.UIParent, "LeftButton")
		assert.equals(1, world.macroOpens)
		entry(world:context(), "Open macro window").action()
		assert.equals(2, world.macroOpens)
		entry(world:context(), "All settings / entry display").action()
		assert.equals(42, world.openedCategory)
		entry(world:context(), "Preview announcement locally (no chat)").action()
		assert.matches("%[local preview%]", world.messages[#world.messages])
		assert.same({}, world.chat)
		local tip = { lines = {} }
		function tip:AddLine(line) self.lines[#self.lines + 1] = line end
		function tip:AddDoubleLine(left, right) self:AddLine(left .. ": " .. right) end
		world:object().OnTooltipShow(tip)
		assert.matches("Titan text entry", table.concat(tip.lines, "\n"), 1, true)
	end)

	it("does not scan or mutate macros in combat; toggles defer existing maintenance and status recovers", function()
		local world = setup("ready")
		world:carry({ 117 }, { [117] = 3 })
		world.combat = true
		local bags, macros = world.bagScans, world.macroScans
		world:event("PLAYER_REGEN_DISABLED")
		assert.matches("Food pending (combat)", world:object().text, 1, true)
		local tip = { lines = {} }
		function tip:AddLine(line) self.lines[#self.lines + 1] = line end
		function tip:AddDoubleLine(left, right) self:AddLine(left .. ": " .. right) end
		world:object().OnTooltipShow(tip)
		assert.is_nil(table.concat(tip.lines, "\n"):find("x3", 1, true))
		entry(world:context(), "Enable Best Food").action()
		world:object().OnClick(world.env.UIParent, "LeftButton")
		entry(world:context(), "Open macro window").action()
		assert.is_nil(world.macroOpens)
		assert.equals(bags, world.bagScans)
		assert.equals(macros, world.macroScans)
		assert.matches("Food off", world:object().text, 1, true)
		entry(world:context(), "Enable Best Food").action()
		world.counts[117] = 1
		world:event("BAG_UPDATE_DELAYED")
		world:tick()
		assert.equals(bags, world.bagScans)
		world.combat = false
		world:event("PLAYER_REGEN_ENABLED")
		world:tick()
		assert.matches("Food x1", world:object().text, 1, true)
		assert.equals(1, world.creations)
	end)
end)
