local Name, Private = ...
local L = Private.L
local Widgets = Private.Widgets

local LibStub = LibStub
local LDB = LibStub('LibDataBroker-1.1')
local LDBI = LibStub('LibDBIcon-1.0')

local concat = table.concat
local format = string.format
local gmatch = string.gmatch
local ipairs = ipairs
local next = next
local sort = table.sort
local strlower = string.lower
local strtrim = strtrim
local tinsert = table.insert
local tonumber = tonumber
local unpack = unpack

local CreateFrame = CreateFrame
local DoesSpellExist = C_Spell.DoesSpellExist
local GetClassAtlas = GetClassAtlas
local GetPixelToUIUnitFactor = PixelUtil.GetPixelToUIUnitFactor
local IsShiftKeyDown = IsShiftKeyDown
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
local navButtons, sectionRows = {}, {}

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
	{ key = 'world', text = L["World"], x = 0, y = -18 },
	{ key = 'dungeon', text = L["Dungeon"], tooltip = Private.DungeonTooltip, x = 145, y = -18 },
	{ key = 'raid', text = L["Raid"], x = 290, y = -18 },
	{ key = 'pvp', text = L["PvP"], tooltip = L["Arenas and battlegrounds."], x = 435, y = -18 },
	{ key = 'group', text = L["Only in a Group"], x = 0, y = -44 },
	{ key = 'combat', text = L["Only in Combat"], x = 290, y = -44 },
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

-- Data reminders and custom ones, index is the position in the custom list
local function GetEntries(name)
	local db = Private:LoadSection(name)
	local entries = {}

	for _, def in ipairs(Private.Reminders) do
		if Private:IsInSection(def, name) then
			tinsert(entries, { def = def, settings = db.reminders[def.key] })
		end
	end

	for index, custom in ipairs(db.custom) do
		tinsert(entries, { def = { spells = custom.spells }, settings = custom, index = index })
	end

	return entries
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

	local width = (600 - padding * 2) / 3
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

	local enable = Widgets:Checkbox(page, L["Enable"], Get('enabled'), Set('enabled'))
	enable:SetPoint('TOPLEFT', 0, -48)

	local hideCombat = Widgets:Checkbox(page, L["Hide in Combat"], Get('hideCombat'), Set('hideCombat'))
	hideCombat:SetPoint('TOPLEFT', 0, -80)

	local hideResting = Widgets:Checkbox(page, L["Hide While Resting"], Get('hideResting'), Set('hideResting'), L["In cities and inns."])
	hideResting:SetPoint('TOPLEFT', 0, -112)

	local hideTaxi = Widgets:Checkbox(page, L["Hide on Flight Paths"], Get('hideTaxi'), Set('hideTaxi'))
	hideTaxi:SetPoint('TOPLEFT', 0, -144)

	local minimapIcon = Widgets:Checkbox(page, L["Minimap Icon"], function() return not Private.db.minimap.hide end, function(value) SetMinimapHidden(not value) end)
	minimapIcon:SetPoint('TOPLEFT', 0, -176)

	local growth = Widgets:Dropdown(page, L["Growth Direction"], GrowthOptions, 160, Get('growth'), Set('growth'), L["The side the next icon appears on. A centered row stays in the middle of its position."])
	growth:SetPoint('TOPLEFT', 4, -220)

	local iconSize = Widgets:Slider(page, L["Icon Size"], 16, 80, 1, Get('iconSize'), Set('iconSize'))
	iconSize:SetPoint('TOPLEFT', 4, -284)

	local spacing = Widgets:Slider(page, L["Spacing"], 0, 30, 1, Get('spacing'), Set('spacing'), L["Space between two reminders."])
	spacing:SetPoint('TOPLEFT', 4, -348)

	local choiceSize = Widgets:Slider(page, L["Choice Icon Size"], 12, 60, 1, Get('choiceSize'), Set('choiceSize'), L["Size of the small icons next to a reminder that show what you can use for it."])
	choiceSize:SetPoint('TOPLEFT', 4, -412)

	local showText = Widgets:Checkbox(page, L["Show Text"], Get('showText'), Set('showText'), L["Shows the name or custom text next to each icon."])
	showText:SetPoint('TOPLEFT', 310, -48)

	local position = Widgets:Dropdown(page, L["Text Position"], TextPositionOptions, 160, Get('textPosition'), Set('textPosition'), L["The choice icons move to a side without text."])
	position:SetPoint('TOPLEFT', 314, -92)

	local outline = Widgets:Dropdown(page, L["Font Outline"], OutlineOptions, 160, Get('textOutline'), Set('textOutline'), L["The Slug options draw sharper edges."])
	outline:SetPoint('TOPLEFT', 314, -156)

	local size = Widgets:Slider(page, L["Font Size"], 6, 32, 1, Get('textSize'), Set('textSize'))
	size:SetPoint('TOPLEFT', 314, -220)

	local width = Widgets:Slider(page, L["Text Width"], 20, 200, 1, Get('textWidth'), Set('textWidth'), L["Longer text is cut off. More width can also move the icons further apart."])
	width:SetPoint('TOPLEFT', 314, -284)

	local color = Widgets:ColorSwatch(page, L["Text Color"], Get('textColor'), function(r, g, b)
		local textColor = Private.db.textColor
		textColor.r, textColor.g, textColor.b = r, g, b
		Private:UpdateStyle()
	end)
	color:SetPoint('TOPLEFT', 316, -352)

	local countOutline = Widgets:Dropdown(page, L["Count Outline"], OutlineOptions, 160, Get('countOutline'), Set('countOutline'), L["Outline of the numbers on the group count and choice icons."])
	countOutline:SetPoint('TOPLEFT', 314, -412)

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

	local current = Widgets:Dropdown(page, L["Current Profile"], GetProfiles, 160, function() return Private.profile end, function(name)
		Private:SetProfile(name)
	end, L["Every character remembers its own profile. New ones start with Default."])
	current:SetPoint('TOPLEFT', 4, -48)

	local newTitle = Widgets:Title(page, L["New Profile"])
	newTitle:SetPoint('TOPLEFT', 314, -48)

	local input = Widgets:InputBox(page, 130)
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

	local add = Widgets:Button(page, L["Add"], 100, AddProfile)
	add:SetPoint('LEFT', input, 'RIGHT', 8, 0)

	local copy = Widgets:Dropdown(page, L["Copy From"], GetOthers, 160, nil, function(name)
		Confirm(format(L["Replace every setting of %s with those of %s?"], Private.profile, name), function() Private:CopyProfile(name) end)
	end, L["Replaces the settings of the current profile with those of another one."])
	copy:SetPoint('TOPLEFT', 4, -108)
	copy.dropdown:SetDefaultText(L["Choose a Profile"])

	local delete = Widgets:Dropdown(page, L["Delete"], GetOthers, 160, nil, function(name)
		Confirm(format(L["Delete the profile %s?"], name), function()
			Private:DeleteProfile(name)
			RefreshConfig()
		end)
	end, L["Characters that use the deleted profile go back to Default."])
	delete:SetPoint('TOPLEFT', 314, -108)
	delete.dropdown:SetDefaultText(L["Choose a Profile"])

	local reset = Widgets:Button(page, L["Restore Defaults"], 200, function()
		Confirm(format(L["Reset every setting of %s?"], Private.profile), function() Private:ResetProfile() end)
	end)
	reset:SetPoint('TOPLEFT', 4, -168)

	local stringTitle = Widgets:Title(page, L["Profile String"])
	stringTitle:SetPoint('TOPLEFT', 4, -206)

	local panel = CreateFrame('Frame', nil, page, not Widgets.Skins and 'InsetFrameTemplate' or nil)
	panel:SetPoint('TOPLEFT', 0, -224)
	panel:SetPoint('BOTTOMRIGHT', 0, 34)

	-- ElvUI's color updates call the key
	if Widgets.Skins then
		panel.callbackBackdropColor = function() panel:SetBackdropColor(0, 0, 0) end
		panel:SetTemplate()
	else
		panel.Bg:SetColorTexture(0, 0, 0)
	end

	local scroll, box = CreateScroll(panel, 560, 'EditBox')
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

-- Every reminder of a section with its on and off switch, and the box for new custom ones
local function CreateSectionPage()
	local page = CreatePage()

	local note = Widgets:Title(page, L["These reminders are shared by all classes."], 'GameFontHighlightSmall')
	note:SetPoint('TOPLEFT', page.icon, 'BOTTOMLEFT', 0, -8)

	local scroll, content = CreateScroll(page, 580)
	scroll:SetPoint('TOPLEFT', 0, -66)
	scroll:SetPoint('BOTTOMRIGHT', -20, 60)

	local customTitle = Widgets:Title(page, L["New Custom Reminder"])
	customTitle:SetPoint('BOTTOMLEFT', 4, 32)

	local input = Widgets:InputBox(page, 300)
	input:SetPoint('BOTTOMLEFT', 10, 6)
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

	local function CreateRow(index)
		local row = CreateListRow(content, 580, 28)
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

	function page:Refresh()
		ShowSectionName(page.icon, page.title, section)
		note:SetShown(section == 'GENERAL')

		local entries = GetEntries(section)
		for index, item in ipairs(entries) do
			local row = sectionRows[index] or CreateRow(index)
			sectionRows[index] = row

			row.entry = item
			row.enable:Refresh()
			ShowEntryName(row.icon, row.text, item)
			row:Show()
		end

		for i = #entries + 1, #sectionRows do
			sectionRows[i]:Hide()
		end

		content:SetHeight(#entries * 28)
	end

	return page
end

local function CreateShowIn(page)
	local block = CreateFrame('Frame', nil, page)
	block:SetSize(600, 72)

	local title = Widgets:Title(block, L["Show In"])
	title:SetPoint('TOPLEFT', 4, 0)

	local checks = {}
	for _, option in ipairs(ShowOptions) do
		local check = Widgets:Checkbox(block, option.text, function()
			return entry.settings.show[option.key]
		end, function(value)
			entry.settings.show[option.key] = value
			Private:UpdateStyle()
		end, option.tooltip)
		check:SetPoint('TOPLEFT', option.x, option.y)
		checks[option.key] = check
	end

	-- A buff for one group member never shows in combat
	function block:Refresh()
		Widgets:Refresh(block)
		checks.combat:SetShown(not entry.def.target)
	end

	Widgets:Add(page, block)
end

local function CreateReminderPage()
	local page = CreatePage()

	local subtitle = Widgets:Title(page, '', 'GameFontHighlightSmall')
	subtitle:SetPoint('TOPLEFT', page.icon, 'BOTTOMLEFT', 0, -6)

	local function Get(key) return function() return entry.settings[key] end end
	local function Set(key)
		return function(value)
			entry.settings[key] = value
			CommitBoxes()
			Private:UpdateStyle()
			RefreshConfig()
		end
	end

	Widgets:Checkbox(page, L["Enable"], Get('enabled'), Set('enabled'))
	CreateShowIn(page)

	Widgets:Checkbox(page, L["Click to Use"], Get('click'), Set('click'), L["Out of combat, clicking the reminder casts its spell or uses its item."])

	-- Applies picks the widgets a reminder has, no function means every reminder
	local choices = Widgets:Checkbox(page, L["Show Choices"], Get('choices'), Set('choices'), L["Out of combat, smaller icons next to the reminder show everything you can use for it. Click one to use it."])
	choices.applies = function() return entry.def.choices end

	local group = Widgets:Checkbox(page, L["Group Count"], Get('group'), Set('group'), L["A second icon shows how many group members are missing the buff. In combat it stays hidden for buffs addons cannot read there."])
	group.applies = function() return entry.def.group end

	local anyone = Widgets:Checkbox(page, L["Count Other Warlocks"], Get('anyone'), Set('anyone'), L["The Soulstone of any warlock hides the reminder, not only your own."])
	anyone.applies = function() return entry.def.target end

	Widgets:EditBox(page, L["Custom Text"], L["Shown with the icon. Leave it empty for the default."], 300, function()
		return entry.settings.text ~= '' and entry.settings.text or entry.def.text or ''
	end, Set('text'))

	local extra = Widgets:EditBox(page, L["Also Counts"], L["Spell IDs separated by commas that count as the buff too."], 300, function()
		return concat(entry.settings.extra or {}, ', ')
	end, function(text)
		Private:SetExtraSpells(entry.settings, ParseSpells(text))
		RefreshConfig()
	end)
	extra.applies = function() return entry.def.spells and not entry.def.target and not entry.index end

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
	spells.applies = function() return entry.index end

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

		local y = -66
		for _, widget in ipairs(page.widgets) do
			local shown = not widget.applies or (widget.applies() and true or false)
			widget:SetShown(shown)

			if shown then
				widget:Refresh()
				widget:SetPoint('TOPLEFT', widget.box and 4 or 0, y)
				y = y - widget:GetHeight() - 6
			end
		end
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
	window:SetSize(640, 704)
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

	local reset = Widgets:Button(footer, L["Reset Position"], 160, function() Private:ResetPosition() end)
	reset:SetPoint('CENTER')

	-- SetUnlocked keeps the label in sync, the slash command toggles it too
	local lock = Widgets:Button(footer, Private.unlocked and L["Lock"] or L["Unlock"], 120, function() Private:SetUnlocked(not Private.unlocked) end)
	lock:SetPoint('RIGHT', reset, 'LEFT', -8, 0)
	Private.LockButton = lock

	local discord = Widgets:Button(footer, 'Discord', 120, function() StaticPopup_Show('LUCKYMOKREMINDERS_LINK', nil, nil, 'https://discord.luckyone.dev') end)
	discord:SetPoint('LEFT', reset, 'RIGHT', 8, 0)

	-- Solid, ElvUI reads this in place of its backdrop fade alpha
	if Widgets.Skins then
		window.customBackdropAlpha = 1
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
