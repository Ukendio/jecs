--!native
--!optimize 2
--!strict

local ImRect    = require("../module")
local templates = require("../templates")
local themes    = require("../themes")


type Active_Widget = ImRect.Active_Widget
type Rect          = ImRect.Rect
type Slider_Theme  = themes.Slider_Theme
type Button_Theme  = themes.Button_Theme

export type Slider_Ref = {
	value: number,
}

export type Slider_State = Active_Widget & {
	rect: Rect,
	dragging: boolean,
	drag_grab_t: number,
	inputting_text: boolean,
}

local function make_slider_state(_hash: number): Active_Widget
	local s: any = {
		rect = { x = 0, y = 0, w = 0, h = 0 },
		dragging = false,
		drag_grab_t = 0,
		inputting_text = false,
	}
	return s
end

ImRect.register_widget_kind("Slider", make_slider_state)

local apply_rect_to_instance = ImRect.apply_rect_to_instance
local to_color3 = ImRect.to_color3

local function apply_button_paint(inst: Frame, theme: Button_Theme, _r: Rect)
	inst.BackgroundColor3       = to_color3(theme.surface_color)
	inst.BackgroundTransparency = 1 - theme.surface_color.a
	local stroke = inst:FindFirstChildOfClass("UIStroke")
	if stroke then
		stroke.Color = to_color3(theme.frame_color)
		stroke.Transparency = 1 - theme.frame_color.a
		stroke.Thickness = math.max(theme.rectangle_shape.frame_thickness * _r.h, 0)
	end
	local corner = inst:FindFirstChildOfClass("UICorner")
	if corner then
		local rd = theme.rectangle_shape.roundedness * math.min(_r.w, _r.h)
		corner.CornerRadius = UDim.new(0, math.max(rd, 0))
	end
end

local function format_value(prefix: string, value: number, suffix: string, is_int: boolean): string
	local v
	if is_int then
		v = tostring(math.floor(value + 0.5))
	else
		v = string.format("%.2f", value)
	end
	if prefix == "" and suffix == "" then return v end
	return prefix .. v .. suffix
end

local function slider_internal(
	r: Rect,
	ref: Slider_Ref,
	min_value: number,
	max_value: number,
	spinbox_step: number,
	is_int: boolean,
	theme: Slider_Theme?,
	prefix: string,
	suffix: string,
	identifier: number?,
	loc: ImRect.Source_Location?
): (boolean, boolean)
	local th = theme or themes.get_default_theme().slider_theme
	local idr = identifier or 0
	local location = loc or ImRect.get_caller_location(3)
	local hash = ImRect.get_hash(location, idr)

	local raw_state, _ = ImRect.find_or_create_state("Slider", hash)
	local state = raw_state :: Slider_State

	if state.instance == nil then
		state.instance = templates.acquire("Slider", ImRect.get_root_screen_gui())
	end

	ImRect.copy_rect_into(state.rect, r)
	local inst = state.instance :: Frame
	apply_rect_to_instance(inst, r)
	apply_button_paint(inst, th.background, r)

	local body_rect = r
	if th.use_spinboxes then
		local btn_w = r.h * 0.7
		local _, body = ImRect.cut_right(r, btn_w * 2)
		body_rect = body
	end

	local status = ImRect.get_status_flags(body_rect)
	local OVER = ImRect.Status_Flags.OVER
	local hovering = bit32.band(status, OVER) ~= 0
	local left_state = ImRect.get_left_state()
	local left_start = bit32.band(left_state, ImRect.Key_State.START) ~= 0
	local left_held  = ImRect.get_left_held()

	if left_start and hovering then
		state.dragging = true
		ImRect.active_widget_add(state, true)
	end
	if state.dragging and not left_held then
		state.dragging = false
		ImRect.active_widget_remove(state)
	end

	local changed = false
	local entered = false

	if state.dragging then
		local mx = ImRect.get_mouse_x()
		local t = math.clamp((mx - body_rect.x) / math.max(body_rect.w, 1), 0, 1)
		local new_val = min_value + (max_value - min_value) * t
		if is_int then new_val = math.floor(new_val + 0.5) end
		if new_val ~= ref.value then
			ref.value = new_val
			changed = true
		end
	end

	if th.use_spinboxes then
		local btn_w = r.h * 0.7
		local up_x   = r.x + r.w - btn_w
		local down_x = r.x + r.w - btn_w * 2
		local up   = inst:FindFirstChild("SpinUp")   :: TextButton
		local down = inst:FindFirstChild("SpinDown") :: TextButton
		up.Visible   = true
		down.Visible = true
		up.Position   = UDim2.fromOffset(up_x   - r.x, 0)
		up.Size       = UDim2.fromOffset(btn_w, r.h)
		down.Position = UDim2.fromOffset(down_x - r.x, 0)
		down.Size     = UDim2.fromOffset(btn_w, r.h)

		if left_start then
			local mx = ImRect.get_mouse_x()
			local my = ImRect.get_mouse_y()
			local in_y = my >= r.y and my <= r.y + r.h
			if in_y and mx >= up_x and mx <= up_x + btn_w then
				ref.value = math.min(ref.value + spinbox_step, max_value)
				changed = true
			elseif in_y and mx >= down_x and mx <= down_x + btn_w then
				ref.value = math.max(ref.value - spinbox_step, min_value)
				changed = true
			end
		end
	end

	local fill = inst:FindFirstChild("Fill") :: Frame
	local t = 0
	if max_value > min_value then
		t = math.clamp((ref.value - min_value) / (max_value - min_value), 0, 1)
	end
	fill.Size = UDim2.new(t, 0, 1, 0)
	fill.BackgroundColor3 = to_color3(if hovering then th.foreground.surface_color_over else th.foreground.surface_color)
	fill.BackgroundTransparency = 1 - th.foreground.surface_color.a
	local fc = fill:FindFirstChildOfClass("UICorner")
	if fc then
		local rd = th.foreground.rectangle_shape.roundedness * math.min(r.w, r.h)
		fc.CornerRadius = UDim.new(0, math.max(rd, 0))
	end

	local label = inst:FindFirstChild("Label") :: TextLabel
	label.Text = format_value(prefix, ref.value, suffix, is_int)
	label.TextColor3 = to_color3(th.foreground.text_color)
	label.TextSize = math.max(r.h * 0.55, 10)
	label.TextXAlignment = Enum.TextXAlignment.Center

	if state.dragging and not left_held then
		entered = true
	end

	ImRect.stop_using_state(state)
	return changed, entered
end

local function slider_float(
	r: Rect,
	ref: Slider_Ref,
	min_value: number,
	max_value: number,
	spinbox_step: number,
	theme: Slider_Theme?,
	prefix: string?,
	suffix: string?,
	identifier: number?,
	loc: ImRect.Source_Location?
): (boolean, boolean)
	return slider_internal(
		r, ref, min_value, max_value, spinbox_step, false, theme,
		prefix or "", suffix or "",
		identifier, loc or ImRect.get_caller_location(2)
	)
end

local function slider_int(
	r: Rect,
	ref: Slider_Ref,
	min_value: number,
	max_value: number,
	spinbox_step: number,
	theme: Slider_Theme?,
	prefix: string?,
	suffix: string?,
	identifier: number?,
	loc: ImRect.Source_Location?
): (boolean, boolean)
	return slider_internal(
		r, ref, min_value, max_value, spinbox_step, true, theme,
		prefix or "", suffix or "",
		identifier, loc or ImRect.get_caller_location(2)
	)
end

return {
	slider_float = slider_float,
	slider_int   = slider_int,
}
