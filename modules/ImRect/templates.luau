--!native
--!optimize 2
--!strict

local ImRect = require("./module")

local pools: { [string]: { GuiObject } } = {}

local function take_from_pool(kind: string): GuiObject?
	local p = pools[kind]
	if p and #p > 0 then
		return table.remove(p) :: GuiObject
	end
	return nil
end

local function release_to_pool(kind: string, inst: GuiObject)
	inst.Visible = false
	local p = pools[kind]
	if not p then
		p = {}
		pools[kind] = p
	end
	table.insert(p, inst)
end

local function build_button(): Frame
	local f = Instance.new("Frame")
	f.Name = "ImRect_Button"
	f.BackgroundColor3 = Color3.new(0.08, 0.08, 0.08)
	f.BorderSizePixel = 0
	f.AnchorPoint = Vector2.new(0, 0)

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 8)
	corner.Parent = f

	local stroke = Instance.new("UIStroke")
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Color = Color3.new(0.4, 0.4, 0.5)
	stroke.Thickness = 2
	stroke.Parent = f

	local label = Instance.new("TextLabel")
	label.Name = "Label"
	label.BackgroundTransparency = 1
	label.Size = UDim2.fromScale(1, 1)
	label.Position = UDim2.fromScale(0, 0)
	label.Text = ""
	label.Font = Enum.Font.GothamMedium
	label.TextSize = 18
	label.TextColor3 = Color3.new(0.82, 0.82, 0.82)
	label.TextXAlignment = Enum.TextXAlignment.Center
	label.TextYAlignment = Enum.TextYAlignment.Center
	label.Parent = f

	return f
end

local function build_label(): TextLabel
	local label = Instance.new("TextLabel")
	label.Name = "ImRect_Label"
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.GothamMedium
	label.TextSize = 18
	label.TextColor3 = Color3.new(0.82, 0.82, 0.82)
	label.Text = ""
	return label
end

local function build_checkbox(): Frame
	local f = Instance.new("Frame")
	f.Name = "ImRect_Checkbox"
	f.BackgroundTransparency = 1
	f.BorderSizePixel = 0

	local box = Instance.new("Frame")
	box.Name = "Box"
	box.Size = UDim2.fromOffset(20, 20)
	box.Position = UDim2.fromOffset(0, 0)
	box.BackgroundColor3 = Color3.new(0.55, 0.55, 0.55)
	box.BorderSizePixel = 0
	box.Parent = f

	local box_corner = Instance.new("UICorner")
	box_corner.CornerRadius = UDim.new(0, 4)
	box_corner.Parent = box

	local box_stroke = Instance.new("UIStroke")
	box_stroke.Color = Color3.new(0.4, 0.4, 0.5)
	box_stroke.Thickness = 1.5
	box_stroke.Parent = box

	local check = Instance.new("TextLabel")
	check.Name = "Check"
	check.BackgroundTransparency = 1
	check.Size = UDim2.fromScale(1, 1)
	check.Text = ""
	check.Font = Enum.Font.GothamBold
	check.TextScaled = true
	check.TextColor3 = Color3.new(0.9, 0.7, 0.9)
	check.Visible = false
	check.Parent = box

	local label = Instance.new("TextLabel")
	label.Name = "Label"
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.GothamMedium
	label.TextSize = 18
	label.TextColor3 = Color3.new(0.82, 0.82, 0.82)
	label.TextXAlignment = Enum.TextXAlignment.Left
	label.TextYAlignment = Enum.TextYAlignment.Center
	label.Text = ""
	label.Parent = f

	return f
end

local function build_radio_button(): Frame
	local f = build_checkbox()
	f.Name = "ImRect_RadioButton"
	local box = f:FindFirstChild("Box") :: Frame
	local corner = box:FindFirstChildOfClass("UICorner")
	if corner then corner.CornerRadius = UDim.new(1, 0) end
	local check = box:FindFirstChild("Check") :: TextLabel
	check.Text = "●"
	return f
end

local function build_text_input(): Frame
	local f = Instance.new("Frame")
	f.Name = "ImRect_TextInput"
	f.BackgroundColor3 = Color3.new(0.08, 0.08, 0.08)
	f.BorderSizePixel = 0

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 6)
	corner.Parent = f

	local stroke = Instance.new("UIStroke")
	stroke.Color = Color3.new(0.4, 0.4, 0.5)
	stroke.Thickness = 1.5
	stroke.Parent = f

	local padding = Instance.new("UIPadding")
	padding.PaddingLeft  = UDim.new(0, 8)
	padding.PaddingRight = UDim.new(0, 8)
	padding.Parent = f

	local box = Instance.new("TextBox")
	box.Name = "TextBox"
	box.BackgroundTransparency = 1
	box.Size = UDim2.fromScale(1, 1)
	box.Position = UDim2.fromOffset(0, 0)
	box.ClearTextOnFocus = false
	box.Font = Enum.Font.GothamMedium
	box.TextSize = 18
	box.TextColor3 = Color3.new(0.82, 0.82, 0.82)
	box.TextXAlignment = Enum.TextXAlignment.Left
	box.TextYAlignment = Enum.TextYAlignment.Center
	box.Text = ""
	box.PlaceholderText = ""
	box.MultiLine = false
	box.Parent = f

	return f
end

local function build_slider(): Frame
	local f = Instance.new("Frame")
	f.Name = "ImRect_Slider"
	f.BackgroundColor3 = Color3.new(0.05, 0.05, 0.05)
	f.BorderSizePixel = 0

	local bg_corner = Instance.new("UICorner")
	bg_corner.CornerRadius = UDim.new(0, 8)
	bg_corner.Parent = f

	local bg_stroke = Instance.new("UIStroke")
	bg_stroke.Color = Color3.new(0.4, 0.4, 0.5)
	bg_stroke.Thickness = 1.5
	bg_stroke.Parent = f

	local fill = Instance.new("Frame")
	fill.Name = "Fill"
	fill.AnchorPoint = Vector2.new(0, 0)
	fill.Position = UDim2.fromScale(0, 0)
	fill.Size = UDim2.fromScale(0.5, 1)
	fill.BackgroundColor3 = Color3.new(0.15, 0.15, 0.20)
	fill.BorderSizePixel = 0
	fill.Parent = f

	local fill_corner = Instance.new("UICorner")
	fill_corner.CornerRadius = UDim.new(0, 8)
	fill_corner.Parent = fill

	local label = Instance.new("TextLabel")
	label.Name = "Label"
	label.BackgroundTransparency = 1
	label.Size = UDim2.fromScale(1, 1)
	label.Position = UDim2.fromOffset(0, 0)
	label.Font = Enum.Font.GothamMedium
	label.TextSize = 18
	label.TextColor3 = Color3.new(0.95, 0.95, 0.95)
	label.Text = ""
	label.Parent = f

	local function make_spinbox(name: string): TextButton
		local b = Instance.new("TextButton")
		b.Name = name
		b.BackgroundColor3 = Color3.new(0.40, 0.40, 0.50)
		b.BorderSizePixel = 0
		b.AutoButtonColor = false
		b.TextColor3 = Color3.new(1, 1, 1)
		b.Font = Enum.Font.GothamBold
		b.TextScaled = true
		b.Size = UDim2.fromOffset(20, 20)
		b.Visible = false
		b.Parent = f
		return b
	end
	make_spinbox("SpinDown").Text = "−"
	make_spinbox("SpinUp").Text = "+"

	return f
end

local function build_dropdown(): Frame
	local f = build_button()
	f.Name = "ImRect_Dropdown"
	local label = f:FindFirstChild("Label") :: TextLabel
	label.TextXAlignment = Enum.TextXAlignment.Left
	local pad = Instance.new("UIPadding")
	pad.PaddingLeft = UDim.new(0, 10)
	pad.PaddingRight = UDim.new(0, 24)
	pad.Parent = f
	local chevron = Instance.new("TextLabel")
	chevron.Name = "Chevron"
	chevron.BackgroundTransparency = 1
	chevron.AnchorPoint = Vector2.new(1, 0.5)
	chevron.Position = UDim2.new(1, -6, 0.5, 0)
	chevron.Size = UDim2.fromOffset(16, 16)
	chevron.Font = Enum.Font.GothamBold
	chevron.TextScaled = true
	chevron.TextColor3 = Color3.new(0.82, 0.82, 0.82)
	chevron.Text = "▾"
	chevron.Parent = f
	return f
end

local function build_dropdown_popup(): Frame
	local f = Instance.new("Frame")
	f.Name = "ImRect_DropdownPopup"
	f.BackgroundColor3 = Color3.new(0.08, 0.08, 0.08)
	f.BorderSizePixel = 0
	f.ClipsDescendants = true
	f.ZIndex = 100

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 6)
	corner.Parent = f

	local stroke = Instance.new("UIStroke")
	stroke.Color = Color3.new(0.4, 0.4, 0.5)
	stroke.Thickness = 1.5
	stroke.Parent = f

	local list = Instance.new("UIListLayout")
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.FillDirection = Enum.FillDirection.Vertical
	list.HorizontalAlignment = Enum.HorizontalAlignment.Left
	list.Parent = f

	return f
end

local function build_scrollable_region(): ScrollingFrame
	local sf = Instance.new("ScrollingFrame")
	sf.Name = "ImRect_ScrollableRegion"
	sf.BackgroundColor3 = Color3.new(0.08, 0.08, 0.08)
	sf.BorderSizePixel = 0
	sf.ScrollBarThickness = 12
	sf.ScrollBarImageColor3 = Color3.new(0.40, 0.40, 0.50)
	sf.ScrollingDirection = Enum.ScrollingDirection.Y
	sf.CanvasSize = UDim2.fromOffset(0, 0)
	sf.AutomaticCanvasSize = Enum.AutomaticSize.None
	sf.ClipsDescendants = true

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 6)
	corner.Parent = sf

	local stroke = Instance.new("UIStroke")
	stroke.Color = Color3.new(0.4, 0.4, 0.5)
	stroke.Thickness = 1.5
	stroke.Parent = sf

	return sf
end

local function build_slidable_region(): Frame
	local f = Instance.new("Frame")
	f.Name = "ImRect_SlidableRegion"
	f.BackgroundTransparency = 1
	f.BorderSizePixel = 0
	f.ClipsDescendants = true

	local first = Instance.new("Frame")
	first.Name = "First"
	first.BackgroundColor3 = Color3.new(0.10, 0.10, 0.13)
	first.BorderSizePixel = 0
	first.ClipsDescendants = true
	first.Parent = f
	local c1 = Instance.new("UICorner")
	c1.CornerRadius = UDim.new(0, 6)
	c1.Parent = first

	local second = Instance.new("Frame")
	second.Name = "Second"
	second.BackgroundColor3 = Color3.new(0.10, 0.10, 0.13)
	second.BorderSizePixel = 0
	second.ClipsDescendants = true
	second.Parent = f
	local c2 = Instance.new("UICorner")
	c2.CornerRadius = UDim.new(0, 6)
	c2.Parent = second

	local divider = Instance.new("Frame")
	divider.Name = "Divider"
	divider.BackgroundColor3 = Color3.new(0.40, 0.40, 0.50)
	divider.BorderSizePixel = 0
	divider.Active = true
	divider.Parent = f
	local cd = Instance.new("UICorner")
	cd.CornerRadius = UDim.new(0, 3)
	cd.Parent = divider

	return f
end

local function build_subwindow(): Frame
	local f = Instance.new("Frame")
	f.Name = "ImRect_Subwindow"
	f.BackgroundColor3 = Color3.new(0.10, 0.10, 0.13)
	f.BorderSizePixel = 0
	f.ClipsDescendants = false
	f.ZIndex = 10

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 6)
	corner.Parent = f

	local stroke = Instance.new("UIStroke")
	stroke.Color = Color3.new(0.40, 0.40, 0.50)
	stroke.Thickness = 1.5
	stroke.Parent = f

	-- TextButton (not Frame) so its `GuiState` is computed by Roblox natively
	-- and we don't have to do manual mouse hit-testing against the title bar
	-- rect (which is fragile under IgnoreGuiInset).
	local title_bar = Instance.new("TextButton")
	title_bar.Name = "TitleBar"
	title_bar.BackgroundColor3 = Color3.new(0.80, 0.30, 0.30)
	title_bar.BorderSizePixel = 0
	title_bar.Size = UDim2.new(1, 0, 0, 28)
	title_bar.Position = UDim2.fromScale(0, 0)
	title_bar.Active = true
	title_bar.AutoButtonColor = false
	title_bar.Text = ""
	title_bar.Parent = f
	local tc = Instance.new("UICorner")
	tc.CornerRadius = UDim.new(0, 6)
	tc.Parent = title_bar

	local title_text = Instance.new("TextLabel")
	title_text.Name = "TitleText"
	title_text.BackgroundTransparency = 1
	title_text.Size = UDim2.new(1, -40, 1, 0)
	title_text.Position = UDim2.fromOffset(8, 0)
	title_text.Font = Enum.Font.GothamBold
	title_text.TextSize = 16
	title_text.TextColor3 = Color3.new(0.99, 0.99, 0.99)
	title_text.TextXAlignment = Enum.TextXAlignment.Left
	title_text.Text = ""
	title_text.Parent = title_bar

	local close_btn = Instance.new("TextButton")
	close_btn.Name = "CloseButton"
	close_btn.Size = UDim2.fromOffset(20, 20)
	close_btn.AnchorPoint = Vector2.new(1, 0.5)
	close_btn.Position = UDim2.new(1, -6, 0.5, 0)
	close_btn.BackgroundColor3 = Color3.new(0.40, 0.40, 0.50)
	close_btn.BorderSizePixel = 0
	close_btn.AutoButtonColor = false
	close_btn.Text = "×"
	close_btn.TextColor3 = Color3.new(0.99, 0.99, 0.99)
	close_btn.Font = Enum.Font.GothamBold
	close_btn.TextScaled = true
	close_btn.Parent = title_bar
	local cc = Instance.new("UICorner")
	cc.CornerRadius = UDim.new(0, 4)
	cc.Parent = close_btn

	local body = Instance.new("Frame")
	body.Name = "Body"
	body.BackgroundTransparency = 1
	body.BorderSizePixel = 0
	body.Position = UDim2.fromOffset(0, 28)
	body.Size = UDim2.new(1, 0, 1, -28)
	body.ClipsDescendants = true
	body.Parent = f

	-- TextButton (not Frame) for the same reason as TitleBar: native GuiState.
	local resize_handle = Instance.new("TextButton")
	resize_handle.Name = "ResizeHandle"
	resize_handle.AnchorPoint = Vector2.new(1, 1)
	resize_handle.Position = UDim2.fromScale(1, 1)
	resize_handle.Size = UDim2.fromOffset(14, 14)
	resize_handle.BackgroundColor3 = Color3.new(0.40, 0.40, 0.50)
	resize_handle.BorderSizePixel = 0
	resize_handle.Active = true
	resize_handle.AutoButtonColor = false
	resize_handle.Text = ""
	resize_handle.ZIndex = 11
	resize_handle.Parent = f
	local rc = Instance.new("UICorner")
	rc.CornerRadius = UDim.new(0, 3)
	rc.Parent = resize_handle

	return f
end

local function build_color_picker(): Frame
	local f = Instance.new("Frame")
	f.Name = "ImRect_ColorPicker"
	f.BackgroundColor3 = Color3.new(0.10, 0.10, 0.13)
	f.BorderSizePixel = 0
	f.ClipsDescendants = true

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 6)
	corner.Parent = f

	local ring = Instance.new("ImageLabel")
	ring.Name = "Ring"
	ring.BackgroundTransparency = 1
	ring.AnchorPoint = Vector2.new(0.5, 0)
	ring.Position = UDim2.new(0.5, 0, 0, 12)
	ring.Size = UDim2.fromScale(0.7, 0.7)
	ring.SizeConstraint = Enum.SizeConstraint.RelativeXY
	ring.Image = ""
	ring.Parent = f

	local cursor = Instance.new("Frame")
	cursor.Name = "RingCursor"
	cursor.AnchorPoint = Vector2.new(0.5, 0.5)
	cursor.Size = UDim2.fromOffset(10, 10)
	cursor.BackgroundColor3 = Color3.new(1, 1, 1)
	cursor.BorderSizePixel = 0
	cursor.Parent = ring
	local cur_c = Instance.new("UICorner")
	cur_c.CornerRadius = UDim.new(1, 0)
	cur_c.Parent = cursor
	local cur_s = Instance.new("UIStroke")
	cur_s.Color = Color3.new(0, 0, 0)
	cur_s.Thickness = 1.5
	cur_s.Parent = cursor

	local stash = Instance.new("Frame")
	stash.Name = "Stash"
	stash.BackgroundTransparency = 1
	stash.AnchorPoint = Vector2.new(1, 0)
	stash.Position = UDim2.new(1, -8, 0, 12)
	stash.Size = UDim2.new(0, 28, 0.7, 0)
	stash.Parent = f
	local stash_list = Instance.new("UIListLayout")
	stash_list.FillDirection = Enum.FillDirection.Vertical
	stash_list.SortOrder = Enum.SortOrder.LayoutOrder
	stash_list.Padding = UDim.new(0, 2)
	stash_list.Parent = stash

	local row = Instance.new("Frame")
	row.Name = "Row"
	row.BackgroundTransparency = 1
	row.AnchorPoint = Vector2.new(0.5, 1)
	row.Position = UDim2.new(0.5, 0, 1, -8)
	row.Size = UDim2.new(1, -16, 0, 28)
	row.Parent = f

	return f
end

local function build_color_animation_editor(): Frame
	local f = Instance.new("Frame")
	f.Name = "ImRect_ColorAnimationEditor"
	f.BackgroundColor3 = Color3.new(0.08, 0.08, 0.08)
	f.BorderSizePixel = 0

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 6)
	corner.Parent = f

	local strip = Instance.new("Frame")
	strip.Name = "Strip"
	strip.BackgroundColor3 = Color3.new(1, 1, 1)
	strip.BorderSizePixel = 0
	strip.AnchorPoint = Vector2.new(0.5, 0.5)
	strip.Position = UDim2.fromScale(0.5, 0.5)
	strip.Size = UDim2.new(1, -16, 1, -32)
	strip.Parent = f

	local gradient = Instance.new("UIGradient")
	gradient.Name = "Gradient"
	gradient.Color = ColorSequence.new(Color3.new(1, 0, 0), Color3.new(0, 0, 1))
	gradient.Parent = strip

	local handles = Instance.new("Frame")
	handles.Name = "Handles"
	handles.BackgroundTransparency = 1
	handles.Size = UDim2.fromScale(1, 1)
	handles.Position = UDim2.fromOffset(0, 0)
	handles.Parent = strip

	return f
end

local builders: { [string]: () -> GuiObject } = {
	Button                 = build_button,
	Label                  = build_label,
	Checkbox               = build_checkbox,
	RadioButton            = build_radio_button,
	TextInput              = build_text_input,
	Slider                 = build_slider,
	Dropdown               = build_dropdown,
	DropdownPopup          = build_dropdown_popup,
	ScrollableRegion       = build_scrollable_region,
	SlidableRegion         = build_slidable_region,
	Subwindow              = build_subwindow,
	ColorPicker            = build_color_picker,
	ColorAnimationEditor   = build_color_animation_editor,
}

local function acquire(kind: string, parent: Instance): GuiObject
	local existing = take_from_pool(kind)
	if existing then
		existing.Parent = parent
		existing.Visible = true
		return existing
	end
	local builder = builders[kind]
	if builder == nil then
		error(string.format("ImRect.templates: unknown kind '%s'", kind))
	end
	local inst = builder()
	inst.Parent = parent
	return inst
end

local function release(kind: string, inst: GuiObject)
	local templates_root = ImRect.get_or_create_templates_root()
	inst.Parent = templates_root
	release_to_pool(kind, inst)
end

local function ensure_canonical_templates()
	local templates_root = ImRect.get_or_create_templates_root()
	for kind, builder in builders do
		if templates_root:FindFirstChild(kind) == nil then
			local inst = builder()
			inst.Name = kind
			inst.Visible = false
			inst.Parent = templates_root
		end
	end
end

return {
	acquire = acquire,
	release = release,
	ensure_canonical_templates = ensure_canonical_templates,
	builders = builders,
}
