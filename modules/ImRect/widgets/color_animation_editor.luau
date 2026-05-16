--!native
--!optimize 2
--!strict

local ImRect    = require("../module")
local templates = require("../templates")
local themes    = require("../themes")


type Active_Widget                = ImRect.Active_Widget
type Rect                         = ImRect.Rect
type Color_Animation_Editor_Theme = themes.Color_Animation_Editor_Theme

export type Interpolation = {
	mode: number,
}

local INTERP_LINEAR = 0

export type Color_Animation_Editor_State = Active_Widget & {
	rect: Rect,
	keyframes: { ColorSequenceKeypoint },
	interpolation: Interpolation,
	dragging_index: number,
	num_clipboard_samples: number,
	handle_pool: { Frame },
	handle_pool_count: number,
}

local function make_state(_hash: number): Active_Widget
	local s: any = {
		rect = { x = 0, y = 0, w = 0, h = 0 },
		keyframes = {},
		interpolation = { mode = INTERP_LINEAR },
		dragging_index = -1,
		num_clipboard_samples = 256,
		handle_pool = {},
		handle_pool_count = 0,
	}
	return s
end

ImRect.register_widget_kind("ColorAnimationEditor", make_state)

local apply_rect_to_instance = ImRect.apply_rect_to_instance
local to_color3 = ImRect.to_color3

local function set_default_keyframes(state: Color_Animation_Editor_State)
	if #state.keyframes == 0 then
		table.insert(state.keyframes, ColorSequenceKeypoint.new(0,   Color3.new(1, 0, 0)))
		table.insert(state.keyframes, ColorSequenceKeypoint.new(0.5, Color3.new(0, 1, 0)))
		table.insert(state.keyframes, ColorSequenceKeypoint.new(1,   Color3.new(0, 0, 1)))
	end
end

local function set_keyframes(state: Color_Animation_Editor_State, frames: { ColorSequenceKeypoint })
	state.keyframes = {}
	for _, kf in frames do
		table.insert(state.keyframes, kf)
	end
end

local function get_keyframes(state: Color_Animation_Editor_State): { ColorSequenceKeypoint }
	local out: { ColorSequenceKeypoint } = {}
	for _, kf in state.keyframes do
		table.insert(out, kf)
	end
	return out
end

local function sort_keyframes(state: Color_Animation_Editor_State)
	table.sort(state.keyframes, function(a: ColorSequenceKeypoint, b: ColorSequenceKeypoint)
		return a.Time < b.Time
	end)
end

local function build_color_sequence(state: Color_Animation_Editor_State): ColorSequence
	if #state.keyframes == 0 then
		return ColorSequence.new(Color3.new(0, 0, 0))
	end
	if #state.keyframes == 1 then
		return ColorSequence.new(state.keyframes[1].Value)
	end
	if #state.keyframes <= 20 then
		return ColorSequence.new(state.keyframes)
	end
	local clipped: { ColorSequenceKeypoint } = {}
	for i = 1, 20 do
		table.insert(clipped, state.keyframes[i])
	end
	return ColorSequence.new(clipped)
end

local function generate_color_samples(state: Color_Animation_Editor_State, output_samples: { { r: number, g: number, b: number } })
	local count = #output_samples
	if count == 0 or #state.keyframes == 0 then return end
	sort_keyframes(state)
	for i = 1, count do
		local t = (i - 1) / math.max(count - 1, 1)
		local before: ColorSequenceKeypoint = state.keyframes[1]
		local after: ColorSequenceKeypoint = state.keyframes[#state.keyframes]
		for j = 1, #state.keyframes - 1 do
			if state.keyframes[j].Time <= t and state.keyframes[j + 1].Time >= t then
				before = state.keyframes[j]
				after  = state.keyframes[j + 1]
				break
			end
		end
		local seg = (after.Time - before.Time)
		local seg_t = if seg > 0 then (t - before.Time) / seg else 0
		local bv = before.Value
		local av = after.Value
		output_samples[i] = {
			r = bv.R + (av.R - bv.R) * seg_t,
			g = bv.G + (av.G - bv.G) * seg_t,
			b = bv.B + (av.B - bv.B) * seg_t,
		}
	end
end

local function color_animation_editor(
	r: Rect,
	theme: Color_Animation_Editor_Theme?,
	identifier: number?,
	loc: ImRect.Source_Location?
): Color_Animation_Editor_State
	local th = theme or themes.get_default_theme().color_animation_editor_theme
	local idr = identifier or 0
	local location = loc or ImRect.get_caller_location(2)
	local hash = ImRect.get_hash(location, idr)

	local raw_state, created = ImRect.find_or_create_state("ColorAnimationEditor", hash)
	local state = raw_state :: Color_Animation_Editor_State

	if state.instance == nil then
		state.instance = templates.acquire("ColorAnimationEditor", ImRect.get_root_screen_gui())
	end
	if created then
		set_default_keyframes(state)
	end

	ImRect.copy_rect_into(state.rect, r)
	local f = state.instance :: Frame
	apply_rect_to_instance(f, r)
	f.BackgroundColor3 = to_color3(th.background.color)
	f.BackgroundTransparency = 1 - th.background.color.a

	local strip = f:FindFirstChild("Strip") :: Frame
	local gradient = strip:FindFirstChildOfClass("UIGradient") :: UIGradient
	gradient.Color = build_color_sequence(state)

	local handles_root = strip:FindFirstChild("Handles") :: Frame
	local pool = state.handle_pool
	while state.handle_pool_count < #state.keyframes do
		local handle = Instance.new("Frame")
		handle.AnchorPoint = Vector2.new(0.5, 0.5)
		handle.Size = UDim2.fromOffset(14, 30)
		handle.BorderSizePixel = 0
		handle.Parent = handles_root
		local hc = Instance.new("UICorner")
		hc.CornerRadius = UDim.new(0, 3)
		hc.Parent = handle
		local hs = Instance.new("UIStroke")
		hs.Color = to_color3(th.keyframe_color)
		hs.Thickness = 1.5
		hs.Parent = handle
		state.handle_pool_count += 1
		pool[state.handle_pool_count] = handle
	end
	for i = 1, state.handle_pool_count do
		if i > #state.keyframes then pool[i].Visible = false end
	end

	-- Convert the strip's AbsolutePosition (physical screen pixels) into the
	-- ScreenGui's gui-local coordinate space so it can be compared against
	-- the mouse coords (which `sample_mouse` now keeps in gui-local space).
	local strip_abs = strip.AbsolutePosition
	local screen_abs = ImRect.get_root_screen_gui().AbsolutePosition
	local strip_gx = strip_abs.X - screen_abs.X
	local strip_gy = strip_abs.Y - screen_abs.Y
	local strip_size = strip.AbsoluteSize
	local mx, my = ImRect.get_mouse_x(), ImRect.get_mouse_y()
	local left_start = bit32.band(ImRect.get_left_state(), ImRect.Key_State.START) ~= 0
	local right_start = bit32.band(ImRect.get_right_state(), ImRect.Key_State.START) ~= 0
	local left_held = ImRect.get_left_held()

	local hovered_index = -1
	for i, kf in state.keyframes do
		local handle = pool[i]
		handle.Visible = true
		handle.Position = UDim2.fromScale(kf.Time, 0.5)
		handle.BackgroundColor3 = kf.Value

		local handle_x = strip_gx + kf.Time * strip_size.X
		local handle_y = strip_gy + strip_size.Y * 0.5
		local dx = mx - handle_x
		local dy = my - handle_y
		if math.abs(dx) <= 8 and math.abs(dy) <= 16 then
			hovered_index = i
		end
	end

	if state.dragging_index > 0 then
		if not left_held then
			state.dragging_index = -1
			ImRect.active_widget_remove(state)
		else
			local kf = state.keyframes[state.dragging_index]
			if kf then
				local t = math.clamp((mx - strip_gx) / math.max(strip_size.X, 1), 0, 1)
				state.keyframes[state.dragging_index] = ColorSequenceKeypoint.new(t, kf.Value)
				sort_keyframes(state)
			end
		end
	elseif left_start and hovered_index > 0 then
		state.dragging_index = hovered_index
		ImRect.active_widget_add(state, true)
	elseif right_start and hovered_index > 0 and #state.keyframes > 1 then
		table.remove(state.keyframes, hovered_index)
	elseif left_start and ImRect.is_inside(mx, my, r) then
		local rel_x = mx - strip_gx
		if rel_x >= 0 and rel_x <= strip_size.X then
			local t = math.clamp(rel_x / strip_size.X, 0, 1)
			table.insert(state.keyframes, ColorSequenceKeypoint.new(t, Color3.new(1, 1, 1)))
			sort_keyframes(state)
		end
	end

	ImRect.stop_using_state(state)
	return state
end

local function get_desired_aspect_ratio(_theme: Color_Animation_Editor_Theme?): number
	return 4.69
end

return {
	color_animation_editor = color_animation_editor,
	get_desired_aspect_ratio = get_desired_aspect_ratio,
	set_keyframes = set_keyframes,
	get_keyframes = get_keyframes,
	generate_color_samples = generate_color_samples,
	INTERP_LINEAR = INTERP_LINEAR,
}
