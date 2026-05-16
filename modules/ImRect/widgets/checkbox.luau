--!native
--!optimize 2
--!strict

local ImRect       = require("../module")
local templates    = require("../templates")
local themes       = require("../themes")
local button_widget = require("./button")


type Active_Widget   = ImRect.Active_Widget
type Rect            = ImRect.Rect
type Checkbox_Theme  = themes.Checkbox_Theme
type Button_State    = button_widget.Button_State

export type Checkbox_State = Active_Widget & {
	base: Button_State,
	selected_t: number,
}

local function make_checkbox_state(_hash: number): Active_Widget
	local s: any = {
		base = {
			status = 0,
			rect = { x = 0, y = 0, w = 0, h = 0 },
			frame_pixels = 0,
			over_duration = 0,
			over_effect_t = 0,
			down_duration = 0,
			down_effect_t = 0,
			action_duration   = -1,
			action_duration_2 = -1,
			over_factor    = 0,
			pressed_factor = 0,
			pressed = false,
			user_data_float = 0,
			user_data_s64 = 0,
			cosmetic_dt = 0,
			_scratch_surface = { r = 0, g = 0, b = 0, a = 1 },
			_scratch_frame   = { r = 0, g = 0, b = 0, a = 1 },
			_scratch_text    = { r = 0, g = 0, b = 0, a = 1 },
		},
		selected_t = 0,
		_scratch_surface = { r = 0, g = 0, b = 0, a = 1 },
		_scratch_text    = { r = 0, g = 0, b = 0, a = 1 },
	}
	return s
end

ImRect.register_widget_kind("Checkbox", make_checkbox_state)
ImRect.register_widget_kind("RadioButton", make_checkbox_state)

local move_toward       = ImRect.move_toward
local lerp_color_into   = ImRect.lerp_color_into
local copy_color_into   = ImRect.copy_color_into
local to_color3         = ImRect.to_color3
local apply_rect_to_instance = ImRect.apply_rect_to_instance

local function apply_visual(state: Checkbox_State, theme: Checkbox_Theme, text: string, selected: boolean)
	local f = state.instance :: Frame
	apply_rect_to_instance(f, state.base.rect)

	local h = state.base.rect.h
	local box_size = math.min(h, math.max(h * 0.75, 14))
	local box = f:FindFirstChild("Box") :: Frame
	box.Size = UDim2.fromOffset(box_size, box_size)
	box.Position = UDim2.fromOffset(0, (h - box_size) * 0.5)

	local surface = state._scratch_surface
	copy_color_into(surface, theme.surface_color)
	lerp_color_into(surface, theme.surface_color_over,  state.base.over_factor)
	lerp_color_into(surface, theme.surface_color_down,  state.base.down_effect_t)
	lerp_color_into(surface, theme.surface_color_flash, state.base.pressed_factor)
	if selected then
		lerp_color_into(surface, theme.button_color_selected, state.selected_t)
	end
	box.BackgroundColor3 = to_color3(surface)
	box.BackgroundTransparency = 1 - surface.a

	local stroke = box:FindFirstChildOfClass("UIStroke")
	if stroke then
		local frame = state.base._scratch_frame
		copy_color_into(frame, theme.frame_color)
		lerp_color_into(frame, theme.frame_color_over, state.base.over_factor)
		stroke.Color = to_color3(frame)
	end

	local check = box:FindFirstChild("Check") :: TextLabel
	check.Visible = selected

	local label = f:FindFirstChild("Label") :: TextLabel
	label.Position = UDim2.fromOffset(box_size + h * 0.2, 0)
	label.Size = UDim2.new(1, -(box_size + h * 0.2), 1, 0)
	label.Text = text
	local tc = state._scratch_text
	copy_color_into(tc, theme.text_color)
	lerp_color_into(tc, theme.text_color_over,    state.base.over_factor)
	lerp_color_into(tc, theme.text_color_pressed, state.base.pressed_factor)
	if selected then
		lerp_color_into(tc, theme.text_color_selected, state.selected_t)
	end
	label.TextColor3 = to_color3(tc)
	label.TextTransparency = 1 - tc.a
	label.TextSize = math.max(h * 0.55, 8)
end

local function base_checkbox(
	r: Rect,
	text: string,
	selected: boolean,
	theme: Checkbox_Theme?,
	identifier: number?,
	loc: ImRect.Source_Location?
): (boolean, Checkbox_State)
	local th = theme or themes.get_default_theme().checkbox_theme
	local idr = identifier or 0
	local location = loc or ImRect.get_caller_location(2)
	local hash = ImRect.get_hash(location, idr)

	local kind = if th.is_radio_button then "RadioButton" else "Checkbox"
	local raw_state, _ = ImRect.find_or_create_state(kind, hash)
	local state = raw_state :: Checkbox_State

	if state.instance == nil then
		state.instance = templates.acquire(kind, ImRect.get_root_screen_gui())
	end

	ImRect.copy_rect_into(state.base.rect, r)
	state.base.cosmetic_dt = state.cosmetic_dt

	local status = ImRect.get_status_flags(r)
	state.base.status = status

	local PRESSED = ImRect.Status_Flags.PRESSED
	local changed = bit32.band(status, PRESSED) ~= 0
	if changed then
		ImRect.active_widget_deactivate_all()
	end

	local target = if selected then 1 else 0
	local denom  = th.press_duration
	if denom == 0 then denom = 1 end
	local rate = if selected then 1 / denom else 1
	state.selected_t = move_toward(state.selected_t, target, state.cosmetic_dt * rate)

	button_widget.update_production_value_button(state.base, status, th, changed)
	apply_visual(state, th, text, selected)

	ImRect.stop_using_state(state)
	return changed, state
end

local function radio_button(
	r: Rect,
	text: string,
	current_value: { value: any },
	button_value: any,
	theme: Checkbox_Theme?,
	identifier: number?,
	loc: ImRect.Source_Location?
): (boolean, Checkbox_State)
	local th = theme or themes.get_default_theme().checkbox_theme
	if not th.is_radio_button then
		th = table.clone(th)
		th.is_radio_button = true
	end
	local selected = current_value.value == button_value
	local changed, state = base_checkbox(r, text, selected, th, identifier, loc or ImRect.get_caller_location(2))
	if changed then
		current_value.value = button_value
	end
	return changed, state
end

local function checkbox_flags(
	r: Rect,
	text: string,
	current_value: { value: number },
	button_value: number,
	theme: Checkbox_Theme?,
	identifier: number?,
	loc: ImRect.Source_Location?
): (boolean, Checkbox_State)
	local selected = bit32.band(current_value.value, button_value) ~= 0
	local changed, state = base_checkbox(r, text, selected, theme, identifier, loc or ImRect.get_caller_location(2))
	if changed then
		current_value.value = bit32.bxor(current_value.value, button_value)
	end
	return changed, state
end

return {
	base_checkbox  = base_checkbox,
	radio_button   = radio_button,
	checkbox_flags = checkbox_flags,
}
