--!native
--!optimize 2
--!strict

local AssetService = game:GetService("AssetService")

local ImRect    = require("../module")
local templates = require("../templates")
local themes    = require("../themes")


type Active_Widget      = ImRect.Active_Widget
type Rect               = ImRect.Rect
type Color_Picker_Theme = themes.Color_Picker_Theme

local Color_Pick_Mode = table.freeze({
	HSV_CIRCLE  = 0,
	HSV_SLIDERS = 1,
	RGB_SLIDERS = 2,
	TYPE_INS    = 3,
})

export type Color_Ref = { r: number, g: number, b: number }

export type Color_Picker_State = Active_Widget & {
	rect: Rect,

	color_pick_mode: number,
	original_rgb_color: Color_Ref,

	current_h: number,
	current_s: number,
	current_v: number,

	stashed_colors: { Color_Ref },
	stash_items: { TextButton },
	stash_item_count: number,
	ring_image: EditableImage?,
	ring_size_cached: number,
	ring_v_cached: number,
	dragging_ring: boolean,
}

local function make_picker_state(_hash: number): Active_Widget
	local s: any = {
		rect = { x = 0, y = 0, w = 0, h = 0 },
		color_pick_mode = Color_Pick_Mode.HSV_CIRCLE,
		original_rgb_color = { r = 0, g = 0, b = 0 },
		current_h = 0,
		current_s = 0,
		current_v = 1,
		stashed_colors = {},
		stash_items = {},
		stash_item_count = 0,
		ring_image = nil,
		ring_size_cached = 0,
		ring_v_cached = -1,
		dragging_ring = false,
	}
	return s
end

ImRect.register_widget_kind("ColorPicker", make_picker_state)

local apply_rect_to_instance = ImRect.apply_rect_to_instance
local to_color3 = ImRect.to_color3
local rgb_to_hsv = ImRect.rgb_to_hsv
local hsv_to_rgb = ImRect.hsv_to_rgb

local RING_PX = 192

local function repaint_ring(state: Color_Picker_State)
	if state.ring_image == nil then return end
	if state.ring_v_cached == state.current_v then return end
	state.ring_v_cached = state.current_v

	local img = state.ring_image :: EditableImage
	local size = RING_PX
	local cx, cy = size * 0.5, size * 0.5
	local r_outer = size * 0.5
	local r_inner = r_outer * 0.0

	local buffer_size = size * size * 4
	local buf = buffer.create(buffer_size)

	for y = 0, size - 1 do
		for x = 0, size - 1 do
			local dx = x - cx
			local dy = y - cy
			local dist = math.sqrt(dx * dx + dy * dy)
			local i = (y * size + x) * 4
			if dist <= r_outer and dist >= r_inner then
				local theta = math.atan2(dy, dx)
				local h = (theta / (2 * math.pi))
				if h < 0 then h = h + 1 end
				local s = math.clamp(dist / r_outer, 0, 1)
				local r, g, b = hsv_to_rgb(h, s, state.current_v)
				buffer.writeu8(buf, i + 0, math.floor(r * 255))
				buffer.writeu8(buf, i + 1, math.floor(g * 255))
				buffer.writeu8(buf, i + 2, math.floor(b * 255))
				buffer.writeu8(buf, i + 3, 255)
			else
				buffer.writeu8(buf, i + 0, 0)
				buffer.writeu8(buf, i + 1, 0)
				buffer.writeu8(buf, i + 2, 0)
				buffer.writeu8(buf, i + 3, 0)
			end
		end
	end
	
	img:WritePixelsBuffer(Vector2.zero, Vector2.new(size, size), buf)
end

local function set_current_rgb(state: Color_Picker_State, c: Color_Ref)
	state.current_h, state.current_s, state.current_v = rgb_to_hsv(c.r, c.g, c.b)
end

local function update_cursor(state: Color_Picker_State)
	local f = state.instance :: Frame
	local ring = f:FindFirstChild("Ring") :: ImageLabel
	local cursor = ring:FindFirstChild("RingCursor") :: Frame
	local s = state.current_s
	local h = state.current_h
	local angle = h * 2 * math.pi
	local nx = 0.5 + math.cos(angle) * 0.5 * s
	-- The image renderer uses screen Y-down convention (theta = atan2(dy, dx),
	-- where dy = pixel_y - center_y is positive going downwards). Place the
	-- cursor with the same convention so it lands on the pixel of the color
	-- it represents using `-sin` here was math-Y-up and made vertical
	-- positions read as inverted.
	-- The renderer uses a Y-down coordinate system, so the cursor must too.
	-- Using `-sin` assumed Y-up, which inverted the vertical position.
	local ny = 0.5 + math.sin(angle) * 0.5 * s
	cursor.Position = UDim2.fromScale(nx, ny)
	cursor.BackgroundColor3 = to_color3(ImRect.color(hsv_to_rgb(h, s, state.current_v)))
end

local function color_picker(
	r: Rect,
	color: Color_Ref,
	theme: Color_Picker_Theme?,
	identifier: number?,
	loc: ImRect.Source_Location?
): (boolean, boolean, Color_Picker_State)
	local th = theme or themes.get_default_theme().color_picker_theme
	local idr = identifier or 0
	local location = loc or ImRect.get_caller_location(2)
	local hash = ImRect.get_hash(location, idr)

	local raw_state, created = ImRect.find_or_create_state("ColorPicker", hash)
	local state = raw_state :: Color_Picker_State

	if state.instance == nil then
		state.instance = templates.acquire("ColorPicker", ImRect.get_root_screen_gui())
	end
	if created then
		state.original_rgb_color = { r = color.r, g = color.g, b = color.b }
		set_current_rgb(state, color)
		for _, c in th.initial_stashed_colors do
			table.insert(state.stashed_colors, { r = c.r, g = c.g, b = c.b })
		end
	end

	ImRect.copy_rect_into(state.rect, r)
	local f = state.instance :: Frame
	apply_rect_to_instance(f, r)
	f.BackgroundColor3 = to_color3(th.background.color)
	f.BackgroundTransparency = 1 - th.background.color.a

	local corner = f:FindFirstChildOfClass("UICorner")
	if corner then
		local rd = th.background.shape.roundedness * math.min(r.w, r.h)
		corner.CornerRadius = UDim.new(0, math.max(rd, 0))
	end

	local ring = f:FindFirstChild("Ring") :: ImageLabel
	if state.ring_image == nil then
		state.ring_image = AssetService:CreateEditableImage({ Size = Vector2.new(RING_PX, RING_PX) })
		if state.ring_image then
			local ok = pcall(function()
				ring.ImageContent = Content.fromObject(state.ring_image :: any)
			end)
			if not ok then
				state.ring_image = nil
			end
		end
	end
	if state.ring_image then
		repaint_ring(state)
	else
		-- Fallback: EditableImage isn't available in this environment. Render a
		-- hue ribbon using a UIGradient on the ring's background so the widget
		-- still shows something usable instead of an empty square.
		if ring:FindFirstChild("FallbackGradient") == nil then
			ring.BackgroundTransparency = 0
			ring.BackgroundColor3 = Color3.new(1, 1, 1)
			local g = Instance.new("UIGradient")
			g.Name = "FallbackGradient"
			g.Color = ColorSequence.new({
				ColorSequenceKeypoint.new(0.000, Color3.fromRGB(255,   0,   0)),
				ColorSequenceKeypoint.new(0.166, Color3.fromRGB(255, 255,   0)),
				ColorSequenceKeypoint.new(0.333, Color3.fromRGB(  0, 255,   0)),
				ColorSequenceKeypoint.new(0.500, Color3.fromRGB(  0, 255, 255)),
				ColorSequenceKeypoint.new(0.666, Color3.fromRGB(  0,   0, 255)),
				ColorSequenceKeypoint.new(0.833, Color3.fromRGB(255,   0, 255)),
				ColorSequenceKeypoint.new(1.000, Color3.fromRGB(255,   0,   0)),
			})
			g.Parent = ring
			local cr = Instance.new("UICorner")
			cr.CornerRadius = UDim.new(1, 0)
			cr.Parent = ring
		end
	end

	local ring_size = math.min(r.w, r.h) * 0.75
	ring.Size = UDim2.fromOffset(ring_size, ring_size)
	ring.Position = UDim2.new(0.5, 0, 0, 12)

	update_cursor(state)

	local mx, my = ImRect.get_mouse_x(), ImRect.get_mouse_y()
	local left_start = bit32.band(ImRect.get_left_state(), ImRect.Key_State.START) ~= 0
	local left_held  = ImRect.get_left_held()

	local ring_center_x = r.x + r.w * 0.5
	local ring_center_y = r.y + 12 + ring_size * 0.5
	local rel_x = mx - ring_center_x
	local rel_y = -(my - ring_center_y)
	local dist = math.sqrt(rel_x * rel_x + rel_y * rel_y)
	local in_ring = dist <= ring_size * 0.5

	if left_start and in_ring then
		state.dragging_ring = true
		ImRect.active_widget_add(state, true)
	end
	if state.dragging_ring and not left_held then
		state.dragging_ring = false
		ImRect.active_widget_remove(state)
	end

	local applied = false
	if state.dragging_ring then
		local theta = math.atan2(-rel_y, rel_x)
		local h = theta / (2 * math.pi)
		if h < 0 then h = h + 1 end
		local s = math.clamp(dist / (ring_size * 0.5), 0, 1)
		state.current_h = h
		state.current_s = s
		local nr, ng, nb = hsv_to_rgb(h, s, state.current_v)
		color.r = nr
		color.g = ng
		color.b = nb
		applied = true
	end

	local stash = f:FindFirstChild("Stash") :: Frame
	local stash_items = state.stash_items
	while state.stash_item_count < #state.stashed_colors do
		local b = Instance.new("TextButton")
		b.AutoButtonColor = false
		b.BorderSizePixel = 0
		b.Size = UDim2.new(1, 0, 0, 26)
		b.Text = ""
		b.Parent = stash
		local sc_corner = Instance.new("UICorner")
		sc_corner.CornerRadius = UDim.new(0, 4)
		sc_corner.Parent = b
		state.stash_item_count += 1
		stash_items[state.stash_item_count] = b
	end
	for i = 1, state.stash_item_count do
		local sc = state.stashed_colors[i]
		local b = stash_items[i]
		if sc then
			b.Visible = true
			b.LayoutOrder = i
			b.BackgroundColor3 = Color3.new(sc.r, sc.g, sc.b)
		else
			b.Visible = false
		end
	end

	ImRect.stop_using_state(state)
	return applied, state.dragging_ring, state
end

local function get_desired_aspect_ratio(_theme: Color_Picker_Theme?): number
	return 0.81
end

return {
	color_picker = color_picker,
	get_desired_aspect_ratio = get_desired_aspect_ratio,
	Color_Pick_Mode = Color_Pick_Mode,
}
