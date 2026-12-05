local addonName, ns = ...
local events = CreateFrame("Frame")
local defaults = {
	"WoW is more than just grinding, and <Time Well Wasted> knows that!  Join us for squirrel discussions, scavenger hunts, sleepovers, BASE jumping and more! PST for info.",
	"Squirrel worship.  Frank discussions about gnome psychology.  Suicide charges into The Undercity.  An alt-a-holic meeting on Thursday nights.  <Time Well Wasted> knows how to get you to 200 days /played without losing your sanity.  PST for info!",
	"Do you miss having fun in WoW?  Need a guild that’s your friends, support group, mommy AND crazy uncle Larry all in one?  Join <Time Well Wasted> and see what you’re missing!  PST for info.",
	"<Time Well Wasted> offers ALL the BEST features: *Cool green “guild chat” font colors, *Free demotions, *Penguin Ninjas, *Sandcastle HQ, *Guild bankruptcy, *All the [Goretusk Liver] you can eat, *And so much more!  Well, nothing more.",
	"!yadot nioj dna esur revelc ruo hguorht ees ot [doG lerriuqS eht fo rorriM] ruoy esU  !uoy dniheb pu gnikaens si <detsaW lleW emiT>",
	"Van Cleef annihilated us.  Gnomer gave us night terrors.  Our bones line the walls of Scarlet Monestary.  Our ghosts help serve Moroes in Kara.  And zoning into Zul’Aman killed us.  <Time Well Wasted> – We wipe with *style*.  PST to join today!",
	"So, I had this dream last night, right?  There was a circus clown, a demon-possessed bunny rabbit and Chester A. Arthur, all chanting “Join <Time Well Wasted>!”  Then I woke up, drenched in sweat and clutching a [Rabbit Foot].  I think it’s a sign.",
	"Boredomasaur dies, you gain 245 experience. (+122 exp Awesome bonus)  You don’t feel normal.  You receive loot: [Time Well Wasted guild application].  You receive loot: [PST for more info!]",
	"Are you bored with not dying all the time?  Then join <Time Well Wasted>, and find yourself so engrossed in guild chat that you’ll be running off cliffs and pulling 20 mobs at once in no time! <TWW> is recommended by 4 out of 5 Spirit Healers.",
	"Lost?  Confused?  Lonely?  Constipated?  Twitterpated?  Giggly?  Hurt?  Crazy?  Boggled?  Excitable?  Bumfuzzled?  Hungry?  Kidnapped?  Sweet-smelling?  <Time Well Wasted>: The guild for every state of mind.  PST for more info!",
	"Are you afraid of guild drama?  Guildies with contagious diseases the doctors have yet to identify?  Raid looting rules so complex that IRS agents run screaming for the hills?  Then <Time Well Wasted> and our relaxed, mature guild might be for you!",
	"Are you: * friendly * slightly crazy, but in a good way * an altaholic * looking for a WoW experience beyond the grind * prone to falling off cliffs * mature, and * dead sexy?  Join <Time Well Wasted> and find your perfect fit!",
}
local previous, bag = {}, {}

local function public(value)
	return not (issecretvalue and issecretvalue(value))
end

local function copy(messages)
	local result = {}
	for index, message in ipairs(messages) do result[index] = message end
	return result
end

local function validUTF8(message)
	local index = 1
	while index <= #message do
		local first = message:byte(index)
		local length, low, high = 1, 128, 191
		if first >= 194 and first <= 223 then length = 2
		elseif first >= 224 and first <= 239 then
			length = 3
			if first == 224 then low = 160 elseif first == 237 then high = 159 end
		elseif first >= 240 and first <= 244 then
			length = 4
			if first == 240 then low = 144 elseif first == 244 then high = 143 end
		elseif first >= 128 then return false end
		for offset = 1, length - 1 do
			local byte = message:byte(index + offset)
			if not byte or byte < (offset == 1 and low or 128)
				or byte > (offset == 1 and high or 191) then return false end
		end
		index = index + length
	end
	return true
end

local function validate(messages)
	if not public(messages) or type(messages) ~= "table" then return nil, "message pool must be a list." end
	local count = 0
	for index, message in pairs(messages) do
		if not public(index) or type(index) ~= "number" or index < 1 or index % 1 ~= 0 then
			return nil, "message pool must be a dense numbered list."
		end
		count = count + 1
		if not public(message) or type(message) ~= "string" then return nil, "messages must be readable text." end
		if #message > 255 then return nil, "message " .. index .. " exceeds 255 UTF-8 bytes; nothing sent or shortened." end
		if not message:find("%S") or message:find("[%c|]") or not validUTF8(message) then
			return nil, "message " .. index .. " must be valid UTF-8 plain text, without blank lines, controls or | markup."
		end
	end
	for index = 1, count do
		if messages[index] == nil then return nil, "message pool must be a dense numbered list." end
	end
	return copy(messages)
end

local function saved()
	return type(ForeverMacroManagerDB) == "table" and ForeverMacroManagerDB.recruitment
end

local function notice(message)
	ns.AnnouncementNotice("Recruitment: " .. message)
end

function ns.RecruitmentMessages()
	return validate(saved())
end

function ns.ValidateRecruitmentMessage(value)
	if value == nil then return false, "message must be readable text." end
	local messages, problem = validate({ value })
	return messages ~= nil, problem
end

function ns.SaveRecruitmentMessages(messages)
	local valid, problem = validate(messages)
	if not valid then return false, problem end
	if type(ForeverMacroManagerDB) ~= "table" then return false, "settings are not initialized." end
	ForeverMacroManagerDB.recruitment = valid
	previous, bag = {}, {}
	return true
end

function ns.SaveRecruitmentText(value)
	if not public(value) or type(value) ~= "string" then return false, "editor text is unavailable." end
	local messages = {}
	if value ~= "" then
		value = value:gsub("\r\n", "\n")
		for line in (value .. "\n"):gmatch("(.-)\n") do messages[#messages + 1] = line end
	end
	return ns.SaveRecruitmentMessages(messages)
end

function ns.SendRecruitment()
	local messages, problem = ns.RecruitmentMessages()
	if not messages then notice(problem); return false end
	if #messages == 0 then notice("message pool is empty; open /fmmrecruit settings."); return false end
	local changed = #messages ~= #previous
	for index, message in ipairs(messages) do
		if message ~= previous[index] then changed = true end
	end
	if changed then previous, bag = messages, {} end
	if type(GetChannelName) ~= "function" then notice("channel lookup API unavailable; nothing sent."); return false end
	local ok, id, name = pcall(GetChannelName, 1)
	if not ok or not public(id) or id ~= 1 or not public(name) or type(name) ~= "string" or name == "" then
		notice("channel 1 is unavailable; no fallback."); return false
	end
	if not C_ChatInfo or type(C_ChatInfo.SendChatMessage) ~= "function" then
		notice("chat send API unavailable; nothing sent."); return false
	end
	if #bag == 0 then
		for index = 1, #messages do bag[index] = index end
		for index = #bag, 2, -1 do
			local other = math.random(index)
			bag[index], bag[other] = bag[other], bag[index]
		end
	end
	-- A dispatched attempt consumes the entry even if the native API raises an error.
	local message = messages[table.remove(bag)]
	local sent, failure = pcall(C_ChatInfo.SendChatMessage, message, "CHANNEL", nil, 1)
	if not sent then
		notice("send failed synchronously; no retry. " .. (public(failure) and type(failure) == "string" and failure or "Native error."))
		return false
	end
	-- The native API has no documented delivery result.
	notice("one message submitted to channel 1; delivery is not confirmed.")
	return true
end

SLASH_FOREVERMACROMANAGERRECRUIT1 = "/fmmrecruit"
SlashCmdList.FOREVERMACROMANAGERRECRUIT = function(command)
	if command and command:match("^%s*settings%s*$") then ns.OpenRecruitmentSettings()
	elseif not command or command:match("^%s*$") then ns.SendRecruitment()
	else notice("use /fmmrecruit to send once, or /fmmrecruit settings to edit.") end
end

events:RegisterEvent("ADDON_LOADED")
events:SetScript("OnEvent", function(_, _, loaded)
	if loaded ~= addonName then return end
	if type(ForeverMacroManagerDB) ~= "table" then ForeverMacroManagerDB = {} end
	if ForeverMacroManagerDB.recruitment == nil then ForeverMacroManagerDB.recruitment = copy(defaults) end
	ns.RegisterRecruitmentSettings()
	events:UnregisterEvent("ADDON_LOADED")
end)
