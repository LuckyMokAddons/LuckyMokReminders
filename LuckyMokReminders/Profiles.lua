local _, Private = ...
local L = Private.L

local ipairs = ipairs
local next = next
local pcall = pcall
local strmatch = string.match
local strtrim = strtrim
local type = type

local CompressString = C_EncodingUtil.CompressString
local CopyTable = CopyTable
local DecodeBase64 = C_EncodingUtil.DecodeBase64
local DecompressString = C_EncodingUtil.DecompressString
local DeserializeCBOR = C_EncodingUtil.DeserializeCBOR
local EncodeBase64 = C_EncodingUtil.EncodeBase64
local SerializeCBOR = C_EncodingUtil.SerializeCBOR
local StaticPopup_OnClick = StaticPopup_OnClick
local StaticPopup_Show = StaticPopup_Show

local ACCEPT = ACCEPT
local CANCEL = CANCEL
local StaticPopupDialogs = StaticPopupDialogs

-- Applies without a reload, every object swaps the settings table it holds
function Private:SetProfile(name)
	Private:LoadProfile(name)

	for _, object in ipairs(Private.BaseObjects) do
		object.settings = Private:GetSettings(object.def)

		if object.kind == 'aura' then
			Private:SetFilters(object, object.def.spells, object.settings.extra)
		elseif object.kind == 'enchant' then
			Private:UpdateLists(object)
		end
	end

	Private:UpdateEquipment()
	Private:UpdatePosition()
	Private:SyncCustom()
	Private:ResetOptions()
end

function Private:CopyProfile(name)
	local profiles = LuckyMokRemindersDB.profiles
	profiles[Private.profile] = CopyTable(profiles[name])
	Private:SetProfile(Private.profile)
end

function Private:ResetProfile()
	LuckyMokRemindersDB.profiles[Private.profile] = nil
	Private:SetProfile(Private.profile)
end

function Private:DeleteProfile(name)
	local sv = LuckyMokRemindersDB
	sv.profiles[name] = nil

	for character, profile in next, sv.profileKeys do
		if profile == name then
			sv.profileKeys[character] = nil
		end
	end
end

function Private:ExportProfile()
	local compressed = CompressString(SerializeCBOR({ name = Private.profile, profile = Private.db }))
	return compressed and '!LMR!' .. EncodeBase64(compressed) or ''
end

local function DecodeProfile(text)
	local encoded = type(text) == 'string' and strmatch(strtrim(text), '^!LMR!(.+)$')
	local compressed = encoded and DecodeBase64(encoded)
	local serialized = compressed and DecompressString(compressed)
	local success, data = pcall(DeserializeCBOR, serialized)
	if success and type(data) == 'table' and type(data.name) == 'string' and type(data.profile) == 'table' then
		return data.name, data.profile
	end
end

-- The minimap icon stays where it is, an import never moves or hides it
local function SaveProfile(name, profile)
	profile.minimap = CopyTable(Private.db.minimap)
	LuckyMokRemindersDB.profiles[name] = profile
	Private:SetProfile(name)
end

function Private:ImportProfile(text)
	local name, profile = DecodeProfile(text)
	if not profile then
		Private:Print(L["Import failed, the profile string is not valid."])
	elseif LuckyMokRemindersDB.profiles[name] then
		StaticPopup_Show('LUCKYMOKREMINDERS_IMPORT', name, nil, { name = name, profile = profile })
	else
		SaveProfile(name, profile)
	end
end

-- LuckyMokReminders.ImportProfile(text[, name]) returns the profile name, or nil for an invalid string
-- Import overwrites an existing profile and switches to it, no popup and no reload, both work once logged in
_G.LuckyMokReminders = {
	ExportProfile = Private.ExportProfile,
	ImportProfile = function(text, name)
		local imported, profile = DecodeProfile(text)
		if profile then
			name = name or imported
			SaveProfile(name, profile)
			return name
		end
	end,
}

StaticPopupDialogs.LUCKYMOKREMINDERS_IMPORT = {
	text = L["Profile %s already exists.\n\nOverwrite it or enter a new name."],
	button1 = ACCEPT,
	button2 = CANCEL,
	hasEditBox = 1,
	maxLetters = 50,
	OnShow = function(self, data)
		self.EditBox:SetText(data.name)
		self.EditBox:HighlightText()
	end,
	OnAccept = function(self, data)
		SaveProfile(strtrim(self.EditBox:GetText()), data.profile)
	end,
	EditBoxOnEnterPressed = function(self)
		local dialog = self:GetParent()
		if dialog:GetButton1():IsEnabled() then
			StaticPopup_OnClick(dialog, 1)
		end
	end,
	EditBoxOnEscapePressed = StaticPopup_StandardEditBoxOnEscapePressed,
	EditBoxOnTextChanged = StaticPopup_StandardNonEmptyTextHandler,
	whileDead = 1,
	hideOnEscape = 1,
}
