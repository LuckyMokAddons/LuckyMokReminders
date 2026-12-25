local next = next
local print = print
local setmetatable = setmetatable
local type = type

local GetRealmName = GetRealmName
local RegionalUniqueNamesEnabled = RegionalUniqueNamesEnabled
local UnitClass = UnitClass
local UnitNameUnmodified = UnitNameUnmodified

local _, Private = ...

-- Locales
local translations = {}
Private.L = setmetatable({}, {
	__index = function(_, key) return translations[key] or key end,
	__newindex = function(_, key, value) if value ~= true then translations[key] = value end end,
})

Private.Name = '|cff4beb2cLuckyMokReminders|r'

local _, class = UnitClass('player')
Private.Class = class

-- Display order, data reminders with their group counters, and the custom pool (general ones first, then the class)
Private.Objects = {}
Private.BaseObjects = {}
Private.CustomObjects = {}

-- Display settings of a profile, reminders are stored in classes, one table per class and a GENERAL one
Private.Defaults = {
	enabled = true,
	point = 'CENTER',
	relativePoint = 'CENTER',
	x = 0,
	y = 200,
	growth = 'RIGHT',
	iconSize = 36,
	choiceSize = 22,
	spacing = 6,
	hideCombat = false,
	hideResting = false,
	hideTaxi = true,
	showText = true,
	textPosition = 'BOTTOM',
	textSize = 11,
	textOutline = 'OUTLINE',
	textWidth = 70,
	textColor = { r = 1, g = 0.82, b = 0 },
	countOutline = 'OUTLINE',
	minimap = { hide = false },
}

function Private:Print(msg)
	print(Private.Name .. ': ' .. msg)
end

local function FillDefaults(db, defaults)
	for key, value in next, defaults do
		if type(value) == 'table' then
			if type(db[key]) ~= 'table' then
				db[key] = {}
			end

			FillDefaults(db[key], value)
		elseif db[key] == nil then
			db[key] = value
		end
	end
end

-- The load names used in the Data files, older settings saved the same names
local loadPresets = {
	ALWAYS = { world = true, dungeon = true, raid = true, pvp = true, group = false, combat = false },
	GROUP = { world = true, dungeon = true, raid = true, pvp = true, group = true, combat = false },
	COMBAT = { world = true, dungeon = true, raid = true, pvp = true, group = false, combat = true },
	INSTANCE = { world = false, dungeon = true, raid = true, pvp = false, group = false, combat = false },
	INSTANCE_GROUP = { world = false, dungeon = true, raid = true, pvp = false, group = true, combat = false },
	RAID = { world = false, dungeon = false, raid = true, pvp = false, group = false, combat = false },
}

-- A saved load name is converted once and dropped
local function FillShow(settings, load)
	FillDefaults(settings, { show = loadPresets[settings.load] or loadPresets[load] })
	settings.load = nil
end

-- A section is GENERAL or a class, weapon reminders have class defaults and belong to every class
function Private:IsInSection(def, section)
	if section == 'GENERAL' then
		return not def.class and not def.enchant
	end

	return def.class == section or def.enchant ~= nil
end

-- Settings of one section with every default filled in, the config opens sections of other classes too
function Private:LoadSection(section)
	local classes = Private.db.classes
	if type(classes[section]) ~= 'table' then
		classes[section] = {}
	end

	local db = classes[section]
	FillDefaults(db, { reminders = {}, custom = {} })

	-- Per reminder defaults, class specific load and enable states come from the Data files
	for _, def in next, Private.Reminders do
		if Private:IsInSection(def, section) then
			local settings = db.reminders[def.key]
			if type(settings) ~= 'table' then
				settings = {}
				db.reminders[def.key] = settings
			end

			if settings.enabled == nil then
				settings.enabled = not (def.disabled or (def.classDisabled and def.classDisabled[section]))
			end

			FillShow(settings, (def.classLoad and def.classLoad[section]) or def.load or 'ALWAYS')

			if type(settings.text) ~= 'string' then
				settings.text = ''
			end

			if def.spells and type(settings.extra) ~= 'table' then
				settings.extra = {}
			end

			if def.enchant and type(settings.excluded) ~= 'table' then
				settings.excluded = {}
			end

			if def.group and settings.group == nil then
				settings.group = false
			end

			if def.target and settings.anyone == nil then
				settings.anyone = false
			end

			if def.target and settings.healer == nil then
				settings.healer = def.target == 'HEALER'
			end

			if def.choices and settings.choices == nil then
				settings.choices = true
			end
		end
	end

	for _, custom in next, db.custom do
		if custom.enabled == nil then custom.enabled = true end
		if type(custom.text) ~= 'string' then custom.text = '' end
		FillShow(custom, 'ALWAYS')
	end

	return db
end

-- Settings of a data reminder for the own class
function Private:GetSettings(def)
	local db = Private:IsInSection(def, class) and Private.classDB or Private.generalDB
	return db.reminders[def.key]
end

-- General reminders were saved per class before, the first class to log in hands its settings over
local function CreateGeneral(classes)
	local source = classes[class] or classes[next(classes)]
	local saved = type(source) == 'table' and type(source.reminders) == 'table' and source.reminders or {}
	local reminders = {}

	for _, def in next, Private.Reminders do
		local settings = saved[def.key]
		if type(settings) == 'table' and Private:IsInSection(def, 'GENERAL') then
			reminders[def.key] = settings
		end
	end

	classes.GENERAL = { reminders = reminders }
end

-- The copies of the other classes are unused since then
local function RemoveOldGeneral(classes)
	for section, saved in next, classes do
		if section ~= 'GENERAL' and type(saved) == 'table' and type(saved.reminders) == 'table' then
			for _, def in next, Private.Reminders do
				if Private:IsInSection(def, 'GENERAL') then
					saved.reminders[def.key] = nil
				end
			end
		end
	end
end

-- Creates the profile when there is none with that name
function Private:LoadProfile(name)
	local profiles = LuckyMokRemindersDB.profiles
	if type(profiles[name]) ~= 'table' then
		profiles[name] = {}
	end

	local db = profiles[name]
	FillDefaults(db, Private.Defaults)

	if type(db.classes) ~= 'table' then
		db.classes = {}
	end

	if not db.classes.GENERAL then
		CreateGeneral(db.classes)
	end

	RemoveOldGeneral(db.classes)

	Private.db = db
	Private.profile = name
	Private.generalDB = Private:LoadSection('GENERAL')
	Private.classDB = Private:LoadSection(class)

	-- Last, so a broken import that errors above is not loaded again on every login
	LuckyMokRemindersDB.profileKeys[Private.CharacterKey] = name
end

function Private:InitializeDB()
	local sv = type(LuckyMokRemindersDB) == 'table' and LuckyMokRemindersDB or {}

	-- Settings from before there were profiles become the Default one
	if type(sv.profiles) ~= 'table' then
		sv = { profileKeys = {}, profiles = { Default = sv } }
	end

	LuckyMokRemindersDB = sv

	-- Forever names are unique per region, the full name stands without a realm there
	local name, surname = UnitNameUnmodified('player')
	if RegionalUniqueNamesEnabled() then
		Private.CharacterKey = surname and name .. ' ' .. surname or name
	else
		Private.CharacterKey = name .. ' - ' .. GetRealmName()
	end

	Private:LoadProfile(sv.profileKeys[Private.CharacterKey] or 'Default')
end
