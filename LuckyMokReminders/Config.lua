local Name, Private = ...
local L = Private.L
local Widgets = Private.Widgets

local LibStub = LibStub
local LDB = LibStub('LibDataBroker-1.1')
local LDBI = LibStub('LibDBIcon-1.0')

local concat = table.concat
local gmatch = string.gmatch
local ipairs = ipairs
local strlower = string.lower
local strtrim = strtrim
local tinsert = table.insert
local tonumber = tonumber
local unpack = unpack

local CreateFrame = CreateFrame
local DoesSpellExist = C_Spell.DoesSpellExist
local GetClassAtlas = GetClassAtlas
local IsShiftKeyDown = IsShiftKeyDown
local Settings = Settings
local StaticPopup_Show = StaticPopup_Show

local CLASS_SORT_ORDER = CLASS_SORT_ORDER
local LOCALIZED_CLASS_NAMES_MALE = LOCALIZED_CLASS_NAMES_MALE
local RAID_CLASS_COLORS = RAID_CLASS_COLORS
local StaticPopupDialogs = StaticPopupDialogs
local UIParent = UIParent
local UISpecialFrames = UISpecialFrames

-- Built on first open
local window, treeContent, settingsPage, sectionPage, reminderPage
local treeRows, sectionRows = {}, {}

-- What the right side shows: a reminder, else the page of its section, else the settings
local section, entry
local SelectEntry
local expanded = { [Private.Class] = true }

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
	{ key = 'dungeon', text = L["Dungeon"], tooltip = Private.DungeonTooltip, x = 125, y = -18 },
	{ key = 'raid', text = L["Raid"], x = 250, y = -18 },
	{ key = 'pvp', text = L["PvP"], tooltip = L["Arenas and battlegrounds."], x = 375, y = -18 },
	{ key = 'group', text = L["Only in a Group"], x = 0, y = -44 },
	{ key = 'combat', text = L["Only in Combat"], x = 250, y = -44 },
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

local function ShowSectionName(icon, text, name)
	if name and name ~= 'GENERAL' then
		icon:SetAtlas(GetClassAtlas(name))
		text:SetText(LOCALIZED_CLASS_NAMES_MALE[name])
		text:SetTextColor(RAID_CLASS_COLORS[name]:GetRGB())
	else
		icon:SetTexture(name and [[Interface\Icons\Spell_Misc_Food]] or [[Interface\Icons\Trade_Engineering]])
		icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
		text:SetText(name and L["General Reminders"] or L["Settings"])
		text:SetTextColor(1, 0.82, 0)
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

local function RefreshTree()
	local count = 0

	local function ShowRow(name, item)
		count = count + 1

		local row = treeRows[count]
		if not row then
			row = CreateListRow(treeContent, 234, 22)
			row:SetPoint('TOPLEFT', 0, -(count - 1) * 22)

			row.selected = row:CreateTexture(nil, 'BACKGROUND')
			row.selected:SetAllPoints()
			row.selected:SetColorTexture(0.29, 0.92, 0.17, 0.2)

			row.toggle = CreateFrame('Button', nil, row)
			row.toggle:SetSize(18, 18)
			row.toggle:SetPoint('RIGHT', -4, 0)
			row.toggle:SetHighlightTexture([[Interface\Buttons\UI-PlusButton-Hilight]], 'ADD')
			row.toggle:SetScript('OnClick', function()
				expanded[row.section] = not expanded[row.section]
				RefreshTree()
			end)

			-- A click on the section that is already open folds it
			row:SetScript('OnClick', function(self)
				if self.section and not self.entry then
					expanded[self.section] = not (expanded[self.section] and section == self.section and not entry)
				end

				SelectEntry(self.section, self.entry)
			end)

			treeRows[count] = row
		end

		row.section, row.entry = name, item
		row.icon:SetPoint('LEFT', item and 20 or 4, 0)
		row.text:SetPoint('RIGHT', item and -4 or -26, 0)
		row.selected:SetShown(name == section and (item and item.settings) == (entry and entry.settings))
		row.toggle:SetShown(name ~= nil and not item)
		row.toggle:SetNormalTexture(expanded[name] and Widgets.MinusTexture or Widgets.PlusTexture)

		if item then
			ShowEntryName(row.icon, row.text, item)
		else
			ShowSectionName(row.icon, row.text, name)
		end

		row:Show()
	end

	local function ShowSection(name)
		ShowRow(name)

		if expanded[name] then
			for _, item in ipairs(GetEntries(name)) do
				ShowRow(name, item)
			end
		end
	end

	ShowRow()
	ShowSection('GENERAL')

	for _, class in ipairs(CLASS_SORT_ORDER) do
		ShowSection(class)
	end

	for i = count + 1, #treeRows do
		treeRows[i]:Hide()
	end

	treeContent:SetHeight(count * 22)
end

local function RefreshConfig()
	RefreshTree()

	local page = (entry and reminderPage) or (section and sectionPage) or settingsPage
	settingsPage:SetShown(page == settingsPage)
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

local function CreatePage()
	local page = CreateFrame('Frame', nil, window)
	page:SetPoint('TOPLEFT', 284, -32)
	page:SetPoint('BOTTOMRIGHT', -12, 44)
	page.widgets = {}

	page.icon = page:CreateTexture(nil, 'ARTWORK')
	page.icon:SetSize(32, 32)
	page.icon:SetPoint('TOPLEFT', 4, -4)

	page.title = Widgets:Title(page, '', 'GameFontNormalLarge')
	page.title:SetPoint('LEFT', page.icon, 'RIGHT', 8, 0)

	return page
end

local function CreateScroll(parent, width)
	local scroll = CreateFrame('ScrollFrame', nil, parent, 'ScrollFrameTemplate')
	scroll.ScrollBar:SetHideIfUnscrollable(true)

	local content = CreateFrame('Frame', nil, scroll)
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
	local db = Private.db
	local page = CreatePage()

	local function Get(key) return function() return db[key] end end
	local function Set(key) return function(value) db[key] = value Private:UpdateStyle() end end

	local enable = Widgets:Checkbox(page, L["Enable"], Get('enabled'), Set('enabled'))
	enable:SetPoint('TOPLEFT', 0, -48)

	local hideCombat = Widgets:Checkbox(page, L["Hide in Combat"], Get('hideCombat'), Set('hideCombat'))
	hideCombat:SetPoint('TOPLEFT', 0, -76)

	local hideResting = Widgets:Checkbox(page, L["Hide While Resting"], Get('hideResting'), Set('hideResting'))
	hideResting:SetPoint('TOPLEFT', 0, -104)

	local hideTaxi = Widgets:Checkbox(page, L["Hide on Flight Paths"], Get('hideTaxi'), Set('hideTaxi'))
	hideTaxi:SetPoint('TOPLEFT', 0, -132)

	local minimapIcon = Widgets:Checkbox(page, L["Minimap Icon"], function() return not db.minimap.hide end, function(value) SetMinimapHidden(not value) end)
	minimapIcon:SetPoint('TOPLEFT', 0, -160)

	local growth = Widgets:Dropdown(page, L["Growth Direction"], GrowthOptions, 160, Get('growth'), Set('growth'))
	growth:SetPoint('TOPLEFT', 4, -200)

	local iconSize = Widgets:Slider(page, L["Icon Size"], 16, 80, 1, Get('iconSize'), Set('iconSize'))
	iconSize:SetPoint('TOPLEFT', 4, -260)

	local spacing = Widgets:Slider(page, L["Spacing"], 0, 30, 1, Get('spacing'), Set('spacing'))
	spacing:SetPoint('TOPLEFT', 4, -316)

	local choiceSize = Widgets:Slider(page, L["Choice Icon Size"], 12, 60, 1, Get('choiceSize'), Set('choiceSize'))
	choiceSize:SetPoint('TOPLEFT', 4, -372)

	local showText = Widgets:Checkbox(page, L["Show Text"], Get('showText'), Set('showText'))
	showText:SetPoint('TOPLEFT', 270, -48)

	local position = Widgets:Dropdown(page, L["Text Position"], TextPositionOptions, 160, Get('textPosition'), Set('textPosition'))
	position:SetPoint('TOPLEFT', 274, -84)

	local outline = Widgets:Dropdown(page, L["Font Outline"], OutlineOptions, 160, Get('textOutline'), Set('textOutline'))
	outline:SetPoint('TOPLEFT', 274, -144)

	local size = Widgets:Slider(page, L["Font Size"], 6, 32, 1, Get('textSize'), Set('textSize'))
	size:SetPoint('TOPLEFT', 274, -204)

	local width = Widgets:Slider(page, L["Text Width"], 20, 200, 1, Get('textWidth'), Set('textWidth'))
	width:SetPoint('TOPLEFT', 274, -260)

	local color = Widgets:ColorSwatch(page, L["Text Color"], Get('textColor'), function(r, g, b)
		local textColor = db.textColor
		textColor.r, textColor.g, textColor.b = r, g, b
		Private:UpdateStyle()
	end)
	color:SetPoint('TOPLEFT', 276, -320)

	local countOutline = Widgets:Dropdown(page, L["Count Outline"], OutlineOptions, 160, Get('countOutline'), Set('countOutline'))
	countOutline:SetPoint('TOPLEFT', 274, -372)

	function page:Refresh()
		ShowSectionName(page.icon, page.title)
		Widgets:Refresh(page)
	end

	return page
end

-- Every reminder of a section with its on and off switch, and the box for new custom ones
local function CreateSectionPage()
	local page = CreatePage()

	local note = Widgets:Title(page, L["These reminders are shared by all classes."], 'GameFontHighlightSmall')
	note:SetPoint('TOPLEFT', page.icon, 'BOTTOMLEFT', 0, -8)

	local scroll, content = CreateScroll(page, 500)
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
		local row = CreateListRow(content, 500, 28)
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

		row:SetScript('OnClick', function(self)
			expanded[section] = true
			SelectEntry(section, self.entry)
		end)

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
	block:SetSize(520, 72)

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

	Widgets:EditBox(page, L["Custom Text"], L["Shown instead of the name."], 300, Get('text'), Set('text'))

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

	local delete = Widgets:Button(page, L["Delete"], 100, function()
		local index = entry.index
		SelectEntry(section)
		Private:RemoveCustom(section, index)
		RefreshConfig()
	end)
	delete:SetPoint('TOPRIGHT', -4, -8)

	function page:Refresh()
		ShowEntryName(page.icon, page.title, entry)
		subtitle:SetText(section == 'GENERAL' and L["General Reminders"] or LOCALIZED_CLASS_NAMES_MALE[section])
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
	window:SetSize(832, 540)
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
	window.TitleContainer.TitleText:SetText(Private.Name)
	tinsert(UISpecialFrames, 'LuckyMokRemindersConfig')

	-- The template script closes through HideUIPanel, which is blocked in combat
	window.CloseButton = CreateFrame('Button', nil, window, 'UIPanelCloseButtonDefaultAnchors')
	window.CloseButton:SetScript('OnClick', function() window:Hide() end)

	local tree = CreateFrame('Frame', nil, window, not Widgets.Skins and 'InsetFrameTemplate' or nil)
	tree:SetPoint('TOPLEFT', 12, -32)
	tree:SetPoint('BOTTOMLEFT', 12, 44)
	tree:SetWidth(264)

	local scroll
	scroll, treeContent = CreateScroll(tree, 234)
	scroll:SetPoint('TOPLEFT', 6, -6)
	scroll:SetPoint('BOTTOMRIGHT', -24, 6)

	settingsPage = CreateSettingsPage()
	sectionPage = CreateSectionPage()
	reminderPage = CreateReminderPage()

	-- SetUnlocked keeps the label in sync, the slash command toggles it too
	local lock = Widgets:Button(window, Private.unlocked and L["Lock"] or L["Unlock"], 120, function() Private:SetUnlocked(not Private.unlocked) end)
	lock:SetPoint('BOTTOMLEFT', 12, 12)
	Private.LockButton = lock

	local reset = Widgets:Button(window, L["Reset Position"], 160, function() Private:ResetPosition() end)
	reset:SetPoint('LEFT', lock, 'RIGHT', 8, 0)

	local discord = Widgets:Button(window, 'Discord', 120, function() StaticPopup_Show('LUCKYMOKREMINDERS_LINK', nil, nil, 'https://discord.luckyone.dev') end)
	discord:SetPoint('LEFT', reset, 'RIGHT', 8, 0)

	-- Solid, ElvUI reads this in place of its backdrop fade alpha
	if Widgets.Skins then
		window.customBackdropAlpha = 1
		Widgets.Skins:HandleFrame(window)
		tree:SetTemplate('Transparent')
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

-- Blizzard's settings only get a button, the window works in combat and next to the icons
function Private:CreateOptions()
	-- ElvUI is initialized by now (OptionalDeps)
	local E = _G.ElvUI and unpack(_G.ElvUI)
	if E then
		Widgets.Skins = E:GetModule('Skins')
		Widgets.PlusTexture, Widgets.MinusTexture = E.Media.Textures.PlusButton, E.Media.Textures.MinusButton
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
