local _, Private = ...

local floor = math.floor
local ipairs = ipairs
local strtrim = strtrim
local tinsert = table.insert
local type = type
local unpack = unpack

local CreateFrame = CreateFrame
local CreateMinimalSliderFormatter = CreateMinimalSliderFormatter

local ColorPickerFrame = ColorPickerFrame
local GameTooltip = GameTooltip
local MinimalSliderWithSteppersMixin = MinimalSliderWithSteppersMixin

-- With ElvUI loaded, CreateOptions adds its Skins module and Media
local Widgets = {}
Private.Widgets = Widgets

-- Every widget with a value sits in the widgets list of its parent, Refresh reads them all again
function Widgets:Add(parent, widget)
	parent.widgets = parent.widgets or {}
	tinsert(parent.widgets, widget)
end

function Widgets:Refresh(parent)
	for _, widget in ipairs(parent.widgets) do
		widget:Refresh()
	end
end

-- Lighter than ElvUI's widgets so they stand out on it
-- SetTemplate and ElvUI's color updates call the key
function Widgets:Panel(frame)
	frame.callbackBackdropColor = function()
		local r, g, b = unpack(Widgets.Media.backdropcolor)
		frame:SetBackdropColor(r + 0.06, g + 0.06, b + 0.06)
	end

	frame:SetTemplate()
end

function Widgets:Tooltip(frame, title, text, owner)
	if not text then return end

	frame:EnableMouseMotion(true)
	frame:HookScript('OnEnter', function()
		GameTooltip:SetOwner(owner or frame, 'ANCHOR_RIGHT')
		GameTooltip:SetText(title)
		GameTooltip:AddLine(text, 1, 1, 1, true)
		GameTooltip:Show()
	end)

	frame:HookScript('OnLeave', GameTooltip_Hide)
end

function Widgets:Title(parent, text, template)
	local title = parent:CreateFontString(nil, 'ARTWORK', template or 'GameFontNormal')
	title:SetText(text)
	title:SetJustifyH('LEFT')

	return title
end

function Widgets:Button(parent, text, width, onClick)
	local button = CreateFrame('Button', nil, parent, 'UIPanelButtonTemplate')
	button:SetSize(width, 22)
	button:SetText(text)
	button:SetScript('OnClick', onClick)

	if Widgets.Skins then
		Widgets.Skins:HandleButton(button)
	end

	return button
end

function Widgets:Checkbox(parent, label, get, set, tooltip)
	local check = CreateFrame('CheckButton', nil, parent, 'UICheckButtonTemplate')
	check:SetSize(26, 26)
	check.Text:SetFontObject('GameFontHighlight')
	check.Text:SetText(label)
	check:SetHitRectInsets(0, -check.Text:GetStringWidth(), 0, 0)
	check:SetScript('OnClick', function() set(check:GetChecked()) end)
	check.Refresh = function() check:SetChecked(get()) end
	Widgets:Tooltip(check, label, tooltip)

	if Widgets.Skins then
		Widgets.Skins:HandleCheckBox(check)
	end

	Widgets:Add(parent, check)
	return check
end

function Widgets:Slider(parent, label, minValue, maxValue, step, get, set, tooltip)
	local frame = CreateFrame('Frame', nil, parent)
	frame:SetSize(240, 46)

	local title = Widgets:Title(frame, label)
	title:SetPoint('TOPLEFT')

	local slider = CreateFrame('Frame', nil, frame, 'MinimalSliderWithSteppersTemplate')
	slider:SetPoint('TOPLEFT', title, 'BOTTOMLEFT', -4, -2)
	slider:SetSize(210, 24)
	slider:RegisterCallback(MinimalSliderWithSteppersMixin.Event.OnValueChanged, function(_, value)
		value = floor(value / step + 0.5) * step
		if value ~= get() then
			set(value)
		end
	end, frame)

	-- ElvUI insets the bar for the 40 high Settings slider, keep its 14 pixel bar on this 24 high one
	if Widgets.Skins then
		Widgets.Skins:HandleStepSlider(slider)

		---@diagnostic disable-next-line: undefined-field
		local backdrop = slider.Slider.backdrop
		backdrop:SetPoint('TOPLEFT', 10, -5)
		backdrop:SetPoint('BOTTOMRIGHT', -10, 5)

		slider.Slider.barStep:SetStatusBarColor(1, 0.82, 0, 0.8)
		slider.RightText:SetTextColor(1, 1, 1)

		Widgets.Skins:HandleNextPrevButton(slider.Back, 'left', nil, true, nil, nil, 18)
		slider.Back:SetPoint('RIGHT', slider.Slider, 'LEFT', -1, 0)
		Widgets.Skins:HandleNextPrevButton(slider.Forward, 'right', nil, true, nil, nil, 18)
		slider.Forward:SetPoint('LEFT', slider.Slider, 'RIGHT', 1, 0)
	end

	local formatters = { [MinimalSliderWithSteppersMixin.Label.Right] = CreateMinimalSliderFormatter(MinimalSliderWithSteppersMixin.Label.Right) }
	frame.Refresh = function() slider:Init(get(), minValue, maxValue, (maxValue - minValue) / step, formatters) end

	-- Not on the arrows, they turn off under the mouse at the end of the range and could leave the tooltip open
	for _, part in ipairs({ frame, slider, slider.Slider }) do
		Widgets:Tooltip(part, label, tooltip, frame)
	end

	Widgets:Add(parent, frame)
	return frame
end

-- Options is a list or a function that returns one, without get the entries are plain buttons
function Widgets:Dropdown(parent, label, options, width, get, set, tooltip)
	local frame = CreateFrame('Frame', nil, parent)
	frame:SetSize(width + 8, 50)

	local title = Widgets:Title(frame, label)
	title:SetPoint('TOPLEFT')

	local dropdown = CreateFrame('DropdownButton', nil, frame, 'WowStyle1DropdownTemplate')
	dropdown:SetPoint('TOPLEFT', title, 'BOTTOMLEFT', 0, -4)
	dropdown:SetWidth(width)
	Widgets:Tooltip(frame, label, tooltip)
	Widgets:Tooltip(dropdown, label, tooltip, frame)
	frame.dropdown = dropdown

	if Widgets.Skins then
		Widgets.Skins:HandleDropDownBox(dropdown, width)
	end

	local function IsSelected(value) return get() == value end

	dropdown:SetupMenu(function(_, rootDescription)
		for _, option in ipairs(type(options) == 'function' and options() or options) do
			if get then
				rootDescription:CreateRadio(option.text, IsSelected, set, option.value)
			else
				rootDescription:CreateButton(option.text, set, option.value)
			end
		end
	end)

	frame.Refresh = function() dropdown:GenerateMenu() end

	Widgets:Add(parent, frame)
	return frame
end

function Widgets:InputBox(parent, width)
	local box = CreateFrame('EditBox', nil, parent, 'InputBoxTemplate')
	box:SetSize(width, 20)
	box:SetAutoFocus(false)

	if Widgets.Skins then
		Widgets.Skins:HandleEditBox(box)
	end

	return box
end

-- Commits on Enter and when it loses focus
function Widgets:EditBox(parent, label, tooltip, width, get, set)
	local frame = CreateFrame('Frame', nil, parent)
	frame:SetSize(width + 12, 42)

	local title = Widgets:Title(frame, label)
	title:SetPoint('TOPLEFT')

	local box = Widgets:InputBox(frame, width)
	box:SetPoint('TOPLEFT', title, 'BOTTOMLEFT', 6, -6)
	Widgets:Tooltip(box, label, tooltip)
	frame.box = box

	box:SetScript('OnEnterPressed', function() box:ClearFocus() end)
	box:SetScript('OnEscapePressed', function() box:SetText(get()) box:ClearFocus() end)
	box:HookScript('OnEditFocusLost', function()
		local text = strtrim(box:GetText())
		if text ~= get() then
			set(text)
		end
	end)

	frame.Refresh = function() box:SetText(get()) end

	Widgets:Add(parent, frame)
	return frame
end

function Widgets:ColorSwatch(parent, label, get, set)
	local button = CreateFrame('Button', nil, parent)
	button:SetSize(20, 20)

	local border = button:CreateTexture(nil, 'BACKGROUND')
	border:SetAllPoints()
	border:SetColorTexture(0.6, 0.6, 0.6)

	if Widgets.Skins then
		border:SetColorTexture(unpack(Widgets.Media.bordercolor))
	end

	local swatch = button:CreateTexture(nil, 'ARTWORK')
	swatch:SetPoint('TOPLEFT', 1, -1)
	swatch:SetPoint('BOTTOMRIGHT', -1, 1)

	local text = Widgets:Title(button, label, 'GameFontHighlight')
	text:SetPoint('LEFT', button, 'RIGHT', 6, 0)

	local function Apply(r, g, b)
		set(r, g, b)
		swatch:SetColorTexture(r, g, b)
	end

	button:SetScript('OnClick', function()
		local color = get()
		ColorPickerFrame:SetupColorPickerAndShow({
			r = color.r, g = color.g, b = color.b,
			swatchFunc = function() Apply(ColorPickerFrame:GetColorRGB()) end,
			cancelFunc = function(previous) Apply(previous.r, previous.g, previous.b) end,
		})
	end)

	button.Refresh = function()
		local color = get()
		swatch:SetColorTexture(color.r, color.g, color.b)
	end

	Widgets:Add(parent, button)
	return button
end
