local Name, Private = ...
local L = Private.L
local Widgets = Private.Widgets

local LibStub = LibStub
local LDB = LibStub('LibDataBroker-1.1')
local LDBI = LibStub('LibDBIcon-1.0')

local ceil = math.ceil
local concat = table.concat
local floor = math.floor
local format = string.format
local gmatch = string.gmatch
local ipairs = ipairs
local min = math.min
local next = next
local sort = table.sort
local strlower = string.lower
local strtrim = strtrim
local tinsert = table.insert
local tonumber = tonumber
local unpack = unpack
local wipe = table.wipe

local CreateAtlasMarkup = CreateAtlasMarkup
local CreateFrame = CreateFrame
local DoesSpellExist = C_Spell.DoesSpellExist
local GetClassAtlas = GetClassAtlas
local GetItemIconByID = C_Item.GetItemIconByID
local GetItemNameByID = C_Item.GetItemNameByID
local GetItemReagentQualityInfo = C_TradeSkillUI.GetItemReagentQualityInfo
local GetPixelToUIUnitFactor = PixelUtil.GetPixelToUIUnitFactor
local GetSpellName = C_Spell.GetSpellName
local GetSpellTexture = C_Spell.GetSpellTexture
local IsShiftKeyDown = IsShiftKeyDown
local RequestLoadItemDataByID = C_Item.RequestLoadItemDataByID
local Settings = Settings
local StaticPopup_Show = StaticPopup_Show

local ACCEPT = ACCEPT
local CANCEL = CANCEL
local CLASS_SORT_ORDER = CLASS_SORT_ORDER
local GameTooltip = GameTooltip
local LOCALIZED_CLASS_NAMES_MALE = LOCALIZED_CLASS_NAMES_MALE
local RAID_CLASS_COLORS = RAID_CLASS_COLORS
local StaticPopupDialogs = StaticPopupDialogs
local UIParent = UIParent
local UISpecialFrames = UISpecialFrames

-- Built on first open
local window, settingsPage, profilesPage, sectionPage, reminderPage
local navButtons = {}

-- What the window shows: a reminder, else the page of its section (PROFILES has its own), else the settings
local section, entry
local SelectEntry

local GrowthOptions = {
	{ value = 'RIGHT', text = L["Right"] },
	{ value = 'LEFT', text = L["Left"] },
	{ value = 'DOWN', text = L["Down"] },
	{ value = 'UP', text = L["Up"] },
	{ value = 'CENTER', text = L["Centered Horizontal"] },
	{ value = 'CENTER_VERTICAL', text = L["Centered Vertical"] },
}

local TextPositionOptions = {
	{ value = 'BOTTOM', text = L["Below"] },
	{ value = 'TOP', text = L["Above"] },
	{ value = 'LEFT', text = L["Left"] },
	{ value = 'RIGHT', text = L["Right"] },
	{ value = 'CENTER', text = L["Center"] },
}

local OutlineOptions = {
	{ value = 'NONE', text = L["None"] },
	{ value = 'OUTLINE', text = L["Outline"] },
	{ value = 'THICKOUTLINE', text = L["Thick Outline"] },
	{ value = 'SLUG', text = L["Slug"] },
	{ value = 'OUTLINESLUG', text = L["Outline Slug"] },
}

local ShowOptions = {
	{ key = 'world', text = L["World"] },
	{ key = 'dungeon', text = L["Dungeon"], tooltip = Private.DungeonTooltip },
	{ key = 'raid', text = L["Raid"] },
	{ key = 'pvp', text = L["PvP"], tooltip = L["Arenas and battlegrounds."] },
	{ key = 'group', text = L["Only in a Group"] },
	-- A buff for one group member never shows in combat
	{ key = 'combat', text = L["Only in Combat"], applies = function() return not entry.def.target end },
}

-- Spell IDs from a comma separated list, unknown ones are reported and dropped
local function ParseSpells(text)
	local spells = {}
	for token in gmatch(text, '%d+') do
		local spellID = tonumber(token)
		if #token <= 9 and DoesSpellExist(spellID) then
			tinsert(spells, spellID)
		else
			Private:Print(L["Unknown spell ID:"] .. ' ' .. token)
		end
	end

	return spells
end

local function GetPresets(name)
	local db = Private:LoadSection(name)
	local entries = {}

	for _, def in ipairs(Private.Reminders) do
		if Private:IsInSection(def, name) then
			tinsert(entries, { def = def, settings = db.reminders[def.key] })
		end
	end

	return entries
end

-- Index is the position in the custom list
local function GetCustom(name)
	local entries = {}
	for index, custom in ipairs(Private:LoadSection(name).custom) do
		tinsert(entries, { def = { spells = custom.spells }, settings = custom, index = index })
	end

	return entries
end

-- Everything a weapon reminder can cast or use for a class, in the order of the Data files
-- Ranks of a spell share its name and one checkbox, a cast by name takes the highest anyway
local function GetUsable(def, class)
	local usable, spellByName = {}, {}

	for _, lists in ipairs({ def.classCast or {}, def.classKnown or {}, def.classShield or {} }) do
		for _, spellID in ipairs(lists[class] or {}) do
			local name = GetSpellName(spellID) or spellID
			local spell = spellByName[name]
			if not spell then
				spell = { name = name, ids = {} }
				spellByName[name] = spell
				tinsert(usable, spell)
			end

			spell.id = spellID
			tinsert(spell.ids, spellID)
		end
	end

	local itemClasses = Private.ItemClasses or {}
	for _, items in ipairs({ def.classReagents and def.classReagents[class] or {}, def.use }) do
		for _, itemID in ipairs(items) do
			if (itemClasses[itemID] or class) == class then
				tinsert(usable, { id = itemID, ids = { itemID } })
			end
		end
	end

	return usable
end

-- Every section that is not a class
local SectionNames = {
	SETTINGS = { icon = [[Interface\Icons\Trade_Engineering]], text = L["Global Settings"] },
	PROFILES = { icon = [[Interface\Icons\INV_Misc_Book_09]], text = L["Profiles"] },
	GENERAL = { icon = [[Interface\Icons\Spell_Misc_Food]], text = L["Shared Reminders"] },
}

local function ShowSectionName(icon, text, name)
	local info = SectionNames[name or 'SETTINGS']
	if info then
		icon:SetTexture(info.icon)
		icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
		text:SetText(info.text)
		text:SetTextColor(1, 0.82, 0)
	else
		icon:SetAtlas(GetClassAtlas(name))
		text:SetText(LOCALIZED_CLASS_NAMES_MALE[name])
		text:SetTextColor(RAID_CLASS_COLORS[name]:GetRGB())
	end
end

local function ShowEntryName(icon, text, item)
	icon:SetTexture(Private:GetIcon(item.def))
	icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	text:SetText(Private:GetName(item.def) or '?')

	if item.settings.enabled then
		text:SetTextColor(1, 1, 1)
	else
		text:SetTextColor(0.5, 0.5, 0.5)
	end
end

local function CreateListRow(parent, width, height)
	local row = CreateFrame('Button', nil, parent)
	row:SetSize(width, height)

	local highlight = row:CreateTexture(nil, 'HIGHLIGHT')
	highlight:SetAllPoints()
	highlight:SetColorTexture(1, 1, 1, 0.08)

	row.icon = row:CreateTexture(nil, 'ARTWORK')
	row.icon:SetSize(height - 6, height - 6)

	row.text = Widgets:Title(row, '', 'GameFontHighlight')
	row.text:SetPoint('LEFT', row.icon, 'RIGHT', 6, 0)
	row.text:SetPoint('RIGHT', -4, 0)
	row.text:SetWordWrap(false)

	return row
end

local function RefreshConfig()
	for _, button in ipairs(navButtons) do
		button.selected:SetShown(button.section == section)
	end

	local page = (entry and reminderPage) or (section == 'PROFILES' and profilesPage) or (section and sectionPage) or settingsPage
	settingsPage:SetShown(page == settingsPage)
	profilesPage:SetShown(page == profilesPage)
	sectionPage:SetShown(page == sectionPage)
	reminderPage:SetShown(page == reminderPage)
	page:Refresh()
end

-- Edit boxes commit when they lose focus, a refresh would drop typed text and a new selection would misplace it
local function CommitBoxes()
	for _, widget in ipairs(reminderPage.widgets) do
		if widget.box then
			widget.box:ClearFocus()
		end
	end

	sectionPage.input:ClearFocus()
end

function SelectEntry(newSection, newEntry)
	CommitBoxes()
	sectionPage.input:SetText('')
	section, entry = newSection, newEntry
	reminderPage.usableScroll:SetVerticalScroll(0)
	RefreshConfig()
end

-- Text buttons for everything that is not a class, below them an icon per class
-- A click on the open section leads back from one of its reminders
local function CreateNavigation()
	local padding = Widgets.Skins and 8 or 0
	local r, g, b = 0.29, 0.92, 0.17

	local header = CreateFrame('Frame', nil, window)
	header:SetPoint('TOPLEFT', 12, -32)
	header:SetPoint('TOPRIGHT', -12, -32)
	header:SetHeight(68 + padding * 2)

	if Widgets.Skins then
		r, g, b = unpack(Widgets.Media.rgbvaluecolor)
		Widgets:Panel(header)
	end

	local function AddButton(button, name)
		local selected = CreateFrame('Frame', nil, button, 'BackdropTemplate')
		selected:SetAllPoints()
		selected:SetBackdrop({
			edgeFile = [[Interface\Buttons\WHITE8X8]],
			edgeSize = GetPixelToUIUnitFactor() / button:GetEffectiveScale(),
		})
		selected:SetBackdropBorderColor(r, g, b)

		button.section, button.selected = name, selected
		button:SetScript('OnClick', function() SelectEntry(name) end)
		tinsert(navButtons, button)
	end

	local width = (740 - padding * 2) / 3
	for index, name in ipairs({ 'SETTINGS', 'GENERAL', 'PROFILES' }) do
		local button = Widgets:Button(header, SectionNames[name].text, width)
		button:SetPoint('TOPLEFT', padding + (index - 1) * (width + 8), -padding)
		AddButton(button, name ~= 'SETTINGS' and name or nil)
	end

	for index, class in ipairs(CLASS_SORT_ORDER) do
		local button = CreateFrame('Button', nil, header)
		button:SetSize(36, 36)
		button:SetPoint('BOTTOM', (index - (#CLASS_SORT_ORDER + 1) / 2) * 44, padding)
		button:SetNormalAtlas(GetClassAtlas(class))
		button:SetHighlightAtlas(GetClassAtlas(class), 'ADD')
		button:GetHighlightTexture():SetAlpha(0.3)
		AddButton(button, class)

		button:SetScript('OnEnter', function()
			GameTooltip:SetOwner(button, 'ANCHOR_RIGHT')
			GameTooltip:SetText(LOCALIZED_CLASS_NAMES_MALE[class], RAID_CLASS_COLORS[class]:GetRGB())
			GameTooltip:Show()
		end)
		button:SetScript('OnLeave', GameTooltip_Hide)
	end
end

local function CreatePage()
	local page = CreateFrame('Frame', nil, window)
	page:SetPoint('TOPLEFT', 12, -108)
	page:SetPoint('BOTTOMRIGHT', -12, 44)
	page.widgets = {}

	-- The backdrop sits one level below the page, unraised it would share the window's level
	if Widgets.Skins then
		page:SetPoint('TOPLEFT', 20, -128)
		page:SetPoint('BOTTOMRIGHT', -20, 58)
		page:OffsetFrameLevel(1)
		page:CreateBackdrop()
		page.backdrop:SetPoint('TOPLEFT', -8, 4)
		page.backdrop:SetPoint('BOTTOMRIGHT', 8, -4)
		Widgets:Panel(page.backdrop)
	end

	page.icon = page:CreateTexture(nil, 'ARTWORK')
	page.icon:SetSize(32, 32)
	page.icon:SetPoint('TOPLEFT', 4, -4)

	page.title = Widgets:Title(page, '', 'GameFontNormalLarge')
	page.title:SetPoint('LEFT', page.icon, 'RIGHT', 8, 0)

	return page
end

local function CreateScroll(parent, width, frameType)
	local scroll = CreateFrame('ScrollFrame', nil, parent, 'ScrollFrameTemplate')
	scroll.ScrollBar:SetHideIfUnscrollable(true)

	local content = CreateFrame(frameType or 'Frame', nil, scroll)
	content:SetSize(width, 1)
	scroll:SetScrollChild(content)

	if Widgets.Skins then
		Widgets.Skins:HandleTrimScrollBar(scroll.ScrollBar)
	end

	return scroll, content
end

local function SetMinimapHidden(hide)
	Private.db.minimap.hide = hide
	LDBI:Refresh(Name, Private.db.minimap)
end

local function CreateSettingsPage()
	local page = CreatePage()

	local function Get(key) return function() return Private.db[key] end end
	local function Set(key) return function(value) Private.db[key] = value Private:UpdateStyle() end end

	local general = Widgets:Group(page, L["General"])
	Widgets:Checkbox(general, L["Enable"], Get('enabled'), Set('enabled'))
	Widgets:Checkbox(general, L["Minimap Icon"], function() return not Private.db.minimap.hide end, function(value) SetMinimapHidden(not value) end)

	local visibility = Widgets:Group(page, L["Visibility"])
	Widgets:Checkbox(visibility, L["Hide in Combat"], Get('hideCombat'), Set('hideCombat'))
	Widgets:Checkbox(visibility, L["Hide While Resting"], Get('hideResting'), Set('hideResting'), L["In cities and inns."])
	Widgets:Checkbox(visibility, L["Hide on Flight Paths"], Get('hideTaxi'), Set('hideTaxi'))

	local icons = Widgets:Group(page, L["Icons"])
	Widgets:Slider(icons, L["Icon Size"], 16, 80, 1, Get('iconSize'), Set('iconSize'))
	Widgets:Slider(icons, L["Choice Icon Size"], 12, 60, 1, Get('choiceSize'), Set('choiceSize'), L["Size of the small icons next to a reminder that show what you can use for it."])
	Widgets:Slider(icons, L["Spacing"], 0, 30, 1, Get('spacing'), Set('spacing'), L["Space between two reminders."])
	Widgets:Dropdown(icons, L["Growth Direction"], GrowthOptions, 160, Get('growth'), Set('growth'), L["The side the next icon appears on. A centered row stays in the middle of its position."])

	local text = Widgets:Group(page, L["Text"])
	Widgets:Checkbox(text, L["Show Text"], Get('showText'), Set('showText'), L["Shows the name or custom text next to each icon."])
	Widgets:ColorSwatch(text, L["Text Color"], Get('textColor'), function(r, g, b)
		local textColor = Private.db.textColor
		textColor.r, textColor.g, textColor.b = r, g, b
		Private:UpdateStyle()
	end)

	local position = Widgets:Dropdown(text, L["Text Position"], TextPositionOptions, 160, Get('textPosition'), Set('textPosition'), L["The choice icons move to a side without text."])
	position.newRow = true
	Widgets:Slider(text, L["Text Width"], 20, 200, 1, Get('textWidth'), Set('textWidth'), L["Longer text is cut off. More width can also move the icons further apart."])

	local font = Widgets:Group(page, L["Font"])
	Widgets:Slider(font, L["Font Size"], 6, 32, 1, Get('textSize'), Set('textSize'))
	Widgets:Dropdown(font, L["Font Outline"], OutlineOptions, 160, Get('textOutline'), Set('textOutline'), L["The Slug options draw sharper edges."])
	Widgets:Dropdown(font, L["Count Outline"], OutlineOptions, 160, Get('countOutline'), Set('countOutline'), L["Outline of the numbers on the group count and choice icons."])

	function page:Refresh()
		ShowSectionName(page.icon, page.title)
		Widgets:Refresh(page)
	end

	return page
end

local function GetProfiles(others)
	local options = {}
	for name in next, LuckyMokRemindersDB.profiles do
		if not others or name ~= Private.profile then
			tinsert(options, { value = name, text = name })
		end
	end

	sort(options, function(a, b) return a.text < b.text end)
	return options
end

-- The popup does not block the window, a profile switched behind it drops the question
local function Confirm(text, callback)
	local profile = Private.profile
	StaticPopup_Show('LUCKYMOKREMINDERS_CONFIRM', text, nil, function()
		if Private.profile == profile then
			callback()
		end
	end)
end

local function CreateProfilesPage()
	local page = CreatePage()

	local function GetOthers() return GetProfiles(true) end

	local general = Widgets:Group(page, L["General"])
	Widgets:Dropdown(general, L["Current Profile"], GetProfiles, 160, function() return Private.profile end, function(name)
		Private:SetProfile(name)
	end, L["Every character remembers its own profile. New ones start with Default."])

	-- In the second and third column, next to the current profile
	local newTitle = Widgets:Title(general, L["New Profile"])
	newTitle:SetPoint('TOPLEFT', 252, -8)

	local input = Widgets:InputBox(general, 226)
	input:SetPoint('TOPLEFT', newTitle, 'BOTTOMLEFT', 6, -6)
	input:SetMaxLetters(50)
	Widgets:Tooltip(input, L["New Profile"], L["Creates a profile with the default settings and switches to it."])

	local function AddProfile()
		local name = strtrim(input:GetText())
		if name ~= '' then
			input:ClearFocus()
			Private:SetProfile(name)
		end
	end

	input:SetScript('OnEnterPressed', AddProfile)

	local add = Widgets:Button(general, L["Add"], 100, AddProfile)
	add:SetPoint('LEFT', input, 'RIGHT', 8, 0)

	local copy = Widgets:Dropdown(general, L["Copy From"], GetOthers, 160, nil, function(name)
		Confirm(format(L["Replace every setting of %s with those of %s?"], Private.profile, name), function() Private:CopyProfile(name) end)
	end, L["Replaces the settings of the current profile with those of another one."])
	copy.newRow = true
	copy.dropdown:SetDefaultText(L["Choose a Profile"])

	local delete = Widgets:Dropdown(general, L["Delete"], GetOthers, 160, nil, function(name)
		Confirm(format(L["Delete the profile %s?"], name), function()
			Private:DeleteProfile(name)
			RefreshConfig()
		end)
	end, L["Characters that use the deleted profile go back to Default."])
	delete.dropdown:SetDefaultText(L["Choose a Profile"])

	local reset = Widgets:Button(general, L["Restore Defaults"], 180, function()
		Confirm(format(L["Reset every setting of %s?"], Private.profile), function() Private:ResetProfile() end)
	end)
	reset:SetPoint('LEFT', delete.dropdown, 'RIGHT', 80, 0)

	local panel = CreateFrame('Frame', nil, page, not Widgets.Skins and 'InsetFrameTemplate' or nil)
	panel:SetPoint('TOPLEFT', general, 'BOTTOMLEFT', 0, -26)
	panel:SetPoint('BOTTOMRIGHT', 0, 34)

	local stringTitle = Widgets:Title(page, L["Profile String"])
	stringTitle:SetPoint('BOTTOMLEFT', panel, 'TOPLEFT', 12, 4)

	-- ElvUI's color updates call the key
	if Widgets.Skins then
		panel.callbackBackdropColor = function() panel:SetBackdropColor(0, 0, 0) end
		panel:SetTemplate()
	else
		panel.Bg:SetColorTexture(0, 0, 0)
	end

	local scroll, box = CreateScroll(panel, 700, 'EditBox')
	scroll:SetPoint('TOPLEFT', 6, -6)
	scroll:SetPoint('BOTTOMRIGHT', -24, 6)
	scroll:EnableMouse(true)
	scroll:SetScript('OnMouseDown', function() box:SetFocus() end)
	box:SetMultiLine(true)
	box:SetAutoFocus(false)
	box:SetFontObject('ChatFontNormal')
	box:SetScript('OnEscapePressed', function() box:ClearFocus() end)

	local export = Widgets:Button(page, L["Export"], 120, function()
		box:SetText(Private:ExportProfile())
		box:SetFocus()
		box:HighlightText()
	end)
	export:SetPoint('BOTTOMLEFT', 0, 4)
	Widgets:Tooltip(export, L["Export"], L["Puts the current profile into the box as text. Copy it with Ctrl+C."])

	local import = Widgets:Button(page, L["Import"], 120, function() Private:ImportProfile(box:GetText()) end)
	import:SetPoint('LEFT', export, 'RIGHT', 8, 0)
	Widgets:Tooltip(import, L["Import"], L["Paste a profile string into the box first."])

	function page:Refresh()
		ShowSectionName(page.icon, page.title, section)
		Widgets:Refresh(page)

		local others = #GetOthers() > 0
		copy.dropdown:SetEnabled(others)
		delete.dropdown:SetEnabled(others)

		input:SetText('')
		box:SetText('')
	end

	return page
end

local function CreateEntryRow(list, index)
	local row = CreateListRow(list, 700, 28)
	row:SetPoint('TOPLEFT', 0, -(index - 1) * 28)
	row.icon:SetPoint('LEFT', 32, 0)

	row.enable = Widgets:Checkbox(row, '', function()
		return row.entry.settings.enabled
	end, function(value)
		row.entry.settings.enabled = value
		Private:UpdateStyle()
		RefreshConfig()
	end)
	row.enable:SetPoint('LEFT', 2, 0)

	row:SetScript('OnClick', function(self) SelectEntry(section, self.entry) end)

	return row
end

local function ShowEntries(list, entries)
	list.rows = list.rows or {}

	for index, item in ipairs(entries) do
		local row = list.rows[index] or CreateEntryRow(list, index)
		list.rows[index] = row

		row.entry = item
		row.enable:Refresh()
		ShowEntryName(row.icon, row.text, item)
		row:Show()
	end

	for i = #entries + 1, #list.rows do
		list.rows[i]:Hide()
	end

	list:SetHeight(#entries * 28)
end

-- Every reminder of a section with its on and off switch, and the box for new custom ones
local function CreateSectionPage()
	local page = CreatePage()

	local note = Widgets:Title(page, L["These reminders are shared by all classes."], 'GameFontHighlightSmall')
	note:SetPoint('LEFT', page.title, 'RIGHT', 8, 0)

	local presets = Widgets:Group(page, L["Reminders"])
	local list = CreateFrame('Frame', nil, presets)
	list:SetWidth(700)
	list.Refresh = function() ShowEntries(list, GetPresets(section)) end
	Widgets:Add(presets, list)

	local customTitle = Widgets:Title(page, L["New Custom Reminder"])
	customTitle:SetPoint('TOPLEFT', presets, 'BOTTOMLEFT', 12, -16)

	local input = Widgets:InputBox(page, 300)
	input:SetPoint('TOPLEFT', customTitle, 'BOTTOMLEFT', 6, -6)
	Widgets:Tooltip(input, L["Spell IDs"], L["Spell IDs separated by commas, any of them counts. Use one reminder per buff."])
	page.input = input

	local function AddCustom()
		local spells = ParseSpells(input:GetText())
		if #spells > 0 then
			input:SetText('')
			input:ClearFocus()
			Private:AddCustom(section, spells)
			RefreshConfig()
		end
	end

	input:SetScript('OnEnterPressed', AddCustom)

	local add = Widgets:Button(page, L["Add"], 100, AddCustom)
	add:SetPoint('LEFT', input, 'RIGHT', 10, 0)

	-- Leaves room for the box, hidden without custom reminders
	local custom = Widgets:Group(page, L["Custom"])
	custom:SetPoint('TOPLEFT', presets, 'BOTTOMLEFT', 0, -80)
	custom:SetPoint('TOPRIGHT', presets, 'BOTTOMRIGHT', 0, -80)

	local scroll, content = CreateScroll(custom, 700)
	scroll:SetWidth(700)
	scroll.applies = function() return #Private:LoadSection(section).custom > 0 end
	Widgets:Add(custom, scroll)

	function scroll:Refresh()
		ShowEntries(content, GetCustom(section))
		-- A longer list scrolls, 164 is everything on the page besides the two lists
		scroll:SetHeight(min(content:GetHeight(), page:GetHeight() - presets:GetHeight() - 164))
	end

	function page:Refresh()
		ShowSectionName(page.icon, page.title, section)
		note:SetShown(section == 'GENERAL')
		Widgets:Refresh(page)
	end

	return page
end

-- Weapon reminders only, a checkbox for everything the class can put on the weapon
local function CreateUsableList(page)
	local list = CreateFrame('Frame', nil, page)
	local rows, itemRows = {}, {}

	local title = Widgets:Title(list, L["Spells and Items"])
	title:SetPoint('TOPLEFT', 12, 0)

	local note = Widgets:Title(list, L["Unchecked ones are never offered or used."], 'GameFontHighlightSmall')
	note:SetPoint('LEFT', title, 'RIGHT', 8, 0)

	local scroll, content = CreateScroll(list, 720)
	scroll:SetPoint('TOPLEFT', 0, -20)
	scroll:SetPoint('BOTTOMRIGHT', -20, 0)
	page.usableScroll = scroll

	-- Only spells carry a name, item names can arrive later
	local function ShowRow(row)
		local id, name = row.usable.id, row.usable.name
		if name then
			row.icon:SetTexture(GetSpellTexture(id))
			row.text:SetText(name)
		else
			local quality = GetItemReagentQualityInfo(id)
			name = GetItemNameByID(id) or ''
			row.icon:SetTexture(GetItemIconByID(id))
			row.text:SetText(quality and name .. ' ' .. CreateAtlasMarkup(quality.iconSmall, 16, 16) or name)
		end

		if entry.settings.excluded[id] then
			row.text:SetTextColor(0.5, 0.5, 0.5)
		else
			row.text:SetTextColor(1, 1, 1)
		end
	end

	local function CreateRow(index)
		local row = CreateListRow(content, 236, 22)
		row:SetPoint('TOPLEFT', (index - 1) % 3 * 240, -floor((index - 1) / 3) * 22)
		row.icon:SetPoint('LEFT', 30, 0)
		row.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)

		row.enable = Widgets:Checkbox(row, '', function()
			return not entry.settings.excluded[row.usable.id]
		end, function(value)
			Private:SetExcluded(entry.settings, row.usable.ids, not value)
			ShowRow(row)
		end)
		row.enable:SetPoint('LEFT', 2, 0)
		row.enable:EnableMouse(false)

		row:SetScript('OnClick', function() row.enable:Click() end)
		row:SetScript('OnLeave', GameTooltip_Hide)
		row:SetScript('OnEnter', function()
			GameTooltip:SetOwner(row, 'ANCHOR_RIGHT')

			if row.usable.name then
				GameTooltip:SetSpellByID(row.usable.id)
			else
				GameTooltip:SetItemByID(row.usable.id)
			end

			GameTooltip:Show()
		end)

		return row
	end

	list:RegisterEvent('ITEM_DATA_LOAD_RESULT')
	list:SetScript('OnEvent', function(_, _, itemID, success)
		local row = itemRows[itemID]
		if row and success and list:IsVisible() then
			ShowRow(row)
		end
	end)

	function list:Refresh()
		list:SetShown(entry.def.enchant ~= nil)
		if not entry.def.enchant then return end

		wipe(itemRows)

		local usable = GetUsable(entry.def, section)
		for index, item in ipairs(usable) do
			local row = rows[index] or CreateRow(index)
			rows[index] = row

			row.usable = item
			row.enable:Refresh()
			ShowRow(row)
			row:Show()

			if not item.name and not GetItemNameByID(item.id) then
				itemRows[item.id] = row
				RequestLoadItemDataByID(item.id)
			end
		end

		for i = #usable + 1, #rows do
			rows[i]:Hide()
		end

		content:SetHeight(ceil(#usable / 3) * 22)
	end

	Widgets:Add(page, list)
	return list
end

local function CreateReminderPage()
	local page = CreatePage()

	local subtitle = Widgets:Title(page, '', 'GameFontHighlightSmall')
	subtitle:SetPoint('BOTTOMLEFT', page.icon, 'BOTTOMRIGHT', 8, 1)
	page.title:ClearAllPoints()
	page.title:SetPoint('TOPLEFT', page.icon, 'TOPRIGHT', 8, -1)

	local function Get(key) return function() return entry.settings[key] end end
	local function Set(key)
		return function(value)
			entry.settings[key] = value
			CommitBoxes()
			Private:UpdateStyle()
			RefreshConfig()
		end
	end

	local general = Widgets:Group(page, L["General"])
	Widgets:Checkbox(general, L["Enable"], Get('enabled'), Set('enabled'))
	Widgets:Checkbox(general, L["Click to Use"], Get('click'), Set('click'), L["Out of combat, clicking the reminder casts its spell or uses its item."])

	local choices = Widgets:Checkbox(general, L["Show Choices"], Get('choices'), Set('choices'), L["Out of combat, smaller icons next to the reminder show everything you can use for it. Click one to use it."])
	choices.applies = function() return entry.def.choices end

	local count = Widgets:Checkbox(general, L["Group Count"], Get('group'), Set('group'), L["A second icon shows how many group members in range are missing the buff. In combat it stays hidden for buffs addons cannot read there."])
	count.applies = function() return entry.def.group end

	local healer = Widgets:Checkbox(general, L["Only for Healers"], Get('healer'), Set('healer'), L["Reminds you as long as no healer in your group has a Soulstone. Stays hidden without a healer."])
	healer.applies = function() return entry.def.target end

	local anyone = Widgets:Checkbox(general, L["Count Other Warlocks"], Get('anyone'), Set('anyone'), L["The Soulstone of any warlock hides the reminder, not only your own."])
	anyone.applies = function() return entry.def.target end

	local showIn = Widgets:Group(page, L["Show In"])
	for _, option in ipairs(ShowOptions) do
		local check = Widgets:Checkbox(showIn, option.text, function()
			return entry.settings.show[option.key]
		end, function(value)
			entry.settings.show[option.key] = value
			Private:UpdateStyle()
		end, option.tooltip)
		check.applies = option.applies
	end

	local customText = Widgets:EditBox(page, L["Custom Text"], L["Shown with the icon. Leave it empty for the default."], 300, function()
		return entry.settings.text ~= '' and entry.settings.text or entry.def.text or ''
	end, Set('text'))
	customText:SetPoint('TOPLEFT', showIn, 'BOTTOMLEFT', 12, -16)

	local extra = Widgets:EditBox(page, L["Additional IDs for this reminder"], L["Spell IDs separated by commas that count as the buff too."], 300, function()
		return concat(entry.settings.extra or {}, ', ')
	end, function(text)
		Private:SetExtraSpells(entry.settings, ParseSpells(text))
		RefreshConfig()
	end)
	extra:SetPoint('TOPLEFT', customText, 'BOTTOMLEFT', 0, -10)

	-- An empty list or only unknown IDs keep the old ones
	local spells = Widgets:EditBox(page, L["Spell IDs"], L["Spell IDs separated by commas, any of them counts. Use one reminder per buff."], 300, function()
		return concat(entry.def.spells or {}, ', ')
	end, function(text)
		local list = ParseSpells(text)
		if #list > 0 then
			entry.settings.spells = list
			entry.def.spells = list
			Private:SyncCustom()
		end

		RefreshConfig()
	end)
	spells:SetPoint('TOPLEFT', customText, 'BOTTOMLEFT', 0, -10)

	local usable = CreateUsableList(page)
	usable:SetPoint('TOPLEFT', customText, 'BOTTOMLEFT', -12, -14)
	usable:SetPoint('BOTTOMRIGHT', 0, 4)

	local back = Widgets:Button(page, L["Back"], 80, function() SelectEntry(section) end)
	back:SetPoint('TOPRIGHT', -4, -8)

	local delete = Widgets:Button(page, L["Delete"], 100, function()
		local index = entry.index
		SelectEntry(section)
		Private:RemoveCustom(section, index)
		RefreshConfig()
	end)
	delete:SetPoint('RIGHT', back, 'LEFT', -8, 0)

	function page:Refresh()
		ShowEntryName(page.icon, page.title, entry)
		subtitle:SetText(section == 'GENERAL' and L["Shared Reminders"] or LOCALIZED_CLASS_NAMES_MALE[section])
		delete:SetShown(entry.index ~= nil)
		spells:SetShown(entry.index ~= nil)
		extra:SetShown(entry.def.spells ~= nil and not entry.def.target and not entry.index)

		Widgets:Refresh(page)
	end

	return page
end

StaticPopupDialogs.LUCKYMOKREMINDERS_CONFIRM = {
	text = '%s',
	button1 = ACCEPT,
	button2 = CANCEL,
	OnAccept = function(_, callback) callback() end,
	whileDead = 1,
	hideOnEscape = 1,
}

StaticPopupDialogs.LUCKYMOKREMINDERS_LINK = {
	text = Private.Name,
	button1 = OKAY,
	hasEditBox = 1,
	editBoxWidth = 260,
	-- Pooled dialogs keep the letter limit of the last popup
	maxLetters = 0,
	OnShow = function(self, link)
		self.EditBox:SetText(link)
		self.EditBox:HighlightText()
	end,
	-- Blizzard clears the box after hiding, restoring it there would leak the link into the next popup
	EditBoxOnTextChanged = function(self, link)
		if self:IsVisible() and self:GetText() ~= link then
			self:SetText(link)
			self:HighlightText()
		end
	end,
	EditBoxOnEnterPressed = StaticPopup_StandardEditBoxOnEscapePressed,
	EditBoxOnEscapePressed = StaticPopup_StandardEditBoxOnEscapePressed,
	whileDead = 1,
	hideOnEscape = 1,
}

local function CreateWindow()
	window = CreateFrame('Frame', 'LuckyMokRemindersConfig', UIParent, 'DefaultPanelTemplate')
	window:Hide()
	-- High enough for the longest weapon list, the 51 entries of a Forever rogue
	-- Blizzard's default UI is only 768 high and shrinks the window to fit
	window:SetSize(780, 860)
	FrameUtil.UpdateScaleForFit(window, 0, 20)
	window:SetPoint('CENTER')
	window:SetFrameStrata('HIGH')
	window:SetToplevel(true)
	window:EnableMouse(true)
	window:SetMovable(true)
	window:SetClampedToScreen(true)
	window:SetDontSavePosition(true)
	window:RegisterForDrag('LeftButton')
	window:SetScript('OnDragStart', function() window:StartMoving() end)
	window:SetScript('OnDragStop', function() window:StopMovingOrSizing() end)

	local title = window.TitleContainer.TitleText
	title:SetFontObject('GameFontNormalLarge')
	title:SetPoint('TOP', 0, -3)
	title:SetText(Private.Name)

	tinsert(UISpecialFrames, 'LuckyMokRemindersConfig')

	-- The template script closes through HideUIPanel, which is blocked in combat
	window.CloseButton = CreateFrame('Button', nil, window, 'UIPanelCloseButtonDefaultAnchors')
	window.CloseButton:SetScript('OnClick', function() window:Hide() end)

	CreateNavigation()
	settingsPage = CreateSettingsPage()
	profilesPage = CreateProfilesPage()
	sectionPage = CreateSectionPage()
	reminderPage = CreateReminderPage()

	local footer = CreateFrame('Frame', nil, window)
	footer:SetPoint('BOTTOMLEFT', 12, 12)
	footer:SetPoint('BOTTOMRIGHT', -12, 12)
	footer:SetHeight(Widgets.Skins and 34 or 22)

	local reset = Widgets:Button(footer, L["Reset Position"], 160, function()
		Confirm(L["Reset the position of the reminders?"], function() Private:ResetPosition() end)
	end)
	reset:SetPoint('CENTER')

	-- SetUnlocked keeps the label in sync, the slash command toggles it too
	local lock = Widgets:Button(footer, Private.unlocked and L["Lock"] or L["Unlock"], 120, function() Private:SetUnlocked(not Private.unlocked) end)
	lock:SetPoint('RIGHT', reset, 'LEFT', -8, 0)
	Private.LockButton = lock

	local discord = Widgets:Button(footer, 'Discord', 120, function() StaticPopup_Show('LUCKYMOKREMINDERS_LINK', nil, nil, 'https://discord.luckyone.dev') end)
	discord:SetPoint('LEFT', reset, 'RIGHT', 8, 0)

	if Widgets.Skins then
		Widgets.Skins:HandleFrame(window)
		Widgets:Panel(footer)
	end

	window:SetScript('OnShow', RefreshConfig)
	window:SetScript('OnHide', CommitBoxes)
end

local function ToggleConfig()
	if not window then
		CreateWindow()
	end

	window:SetShown(not window:IsShown())
	window:Raise()
end

local launcher = LDB:NewDataObject(Name, {
	type = 'data source',
	text = Private.Name,
	icon = [[Interface\Icons\Spell_Misc_Food]],
	OnClick = function(_, button)
		if button == 'LeftButton' then
			ToggleConfig()
		elseif button == 'RightButton' then
			if IsShiftKeyDown() then
				SetMinimapHidden(true)

				if settingsPage then
					settingsPage:Refresh()
				end
			else
				Private:SetUnlocked(not Private.unlocked)
			end
		end
	end,
	OnTooltipShow = function(tooltip)
		tooltip:AddLine(Private.Name)
		tooltip:AddLine('\n')
		tooltip:AddLine(L["Minimap_Tooltip"])
	end,
})

-- An open reminder belongs to the old profile, its section stays selected
function Private:ResetOptions()
	LDBI:Refresh(Name, Private.db.minimap)

	if window then
		SelectEntry(section)
	end
end

-- Blizzard's settings only get a button, the window works in combat and next to the icons
function Private:CreateOptions()
	-- ElvUI is initialized by now (OptionalDeps)
	local E = _G.ElvUI and unpack(_G.ElvUI)
	if E then
		Widgets.Skins, Widgets.Media = E:GetModule('Skins'), E.media
	end

	local panel = CreateFrame('Frame')
	local title = Widgets:Title(panel, Private.Name, 'GameFontNormalLarge')
	title:SetPoint('TOPLEFT', 16, -16)

	local open = Widgets:Button(panel, L["Open Settings"], 160, ToggleConfig)
	open:SetPoint('TOPLEFT', title, 'BOTTOMLEFT', 0, -12)

	local category = Settings.RegisterCanvasLayoutCategory(panel, 'LuckyMokReminders')
	Settings.RegisterAddOnCategory(category)

	LDBI:Register(Name, launcher, Private.db.minimap)
end

SLASH_LUCKYMOKREMINDERS1 = '/lmr'
SLASH_LUCKYMOKREMINDERS2 = '/luckymok'
SlashCmdList.LUCKYMOKREMINDERS = function(msg)
	if not Private.db then return end

	local command = strlower(strtrim(msg or ''))
	if command == 'unlock' or command == 'lock' or command == 'move' then
		Private:SetUnlocked(command ~= 'lock' and not Private.unlocked)
	elseif command == 'reset' then
		Private:ResetPosition()
	else
		ToggleConfig()
	end
end
