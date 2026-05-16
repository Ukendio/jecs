--!native
--!optimize 2
--!strict

local ImRect    = require("../module")
local templates = require("../templates")
local themes    = require("../themes")


type Active_Widget = ImRect.Active_Widget
type Rect          = ImRect.Rect
type Color         = ImRect.Color
type Button_Theme  = themes.Button_Theme

export type Button_State = Active_Widget & {
	status: number,
	rect: Rect,
	frame_pixels: number,

	over_duration: number,
	over_effect_t: number,
	down_duration: number,
	down_effect_t: number,

	action_duration:   number,
	action_duration_2: number,

	over_factor:    number,
	pressed_factor: number,

	pressed: boolean,

	user_data_float: number,
	user_data_s64:   number,
}

local function make_button_state(_hash: number): Active_Widget
	local s: any = {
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
		_scratch_surface = { r = 0, g = 0, b = 0, a = 1 },
		_scratch_frame   = { r = 0, g = 0, b = 0, a = 1 },
		_scratch_text    = { r = 0, g = 0, b = 0, a = 1 },
	}
	return s
end

ImRect.register_widget_kind("Button", make_button_state)

local TAU = math.pi * 2
local move_toward       = ImRect.move_toward
local lerp_color_into   = ImRect.lerp_color_into
local copy_color_into   = ImRect.copy_color_into
local to_color3         = ImRect.to_color3
local apply_rect_to_instance = ImRect.apply_rect_to_instance

local function update_over_state(state: Button_State, theme: Button_Theme, status: number, dt: number)
	local OVER = ImRect.Status_Flags.OVER
	local DOWN = ImRect.Status_Flags.DOWN
	local is_over = bit32.band(status, OVER) ~= 0
	if is_over then
		state.over_effect_t = move_toward(state.over_effect_t, 1, dt * theme.over_fade_in_speed)
		state.over_duration += dt
	else
		state.over_effect_t = move_toward(state.over_effect_t, 0, dt * theme.over_fade_out_speed)
		if state.over_effect_t == 0 then state.over_duration = 0 end
	end

	-- `DOWN` is set globally whenever M1 is held (`get_status_flags` ORs it
	-- in regardless of cursor position so widgets that initiated a click
	-- and were dragged off still register as "currently pressed"). We must
	-- only animate toward the down state when *this* widget is the one
	-- being interacted with i.e. the cursor is over it, or it's tracking
	-- its own pressed state. Otherwise every widget on screen would dim
	-- into its `surface_color_down` whenever the user clicks anything.
	-- `DOWN` is global while M1 is held, so don't use it by itself to decide
	-- whether this widget should appear pressed. Only transition to the down
	-- state if this widget is hovered or tracking its own pressed state.
	-- Otherwise every widget would dim to `surface_color_down` on any click.	
	local interacting = bit32.band(status, DOWN) ~= 0 and (is_over or state.pressed)
	if interacting then
		state.down_effect_t = move_toward(state.down_effect_t, 1, dt * theme.down_fade_in_speed)
		state.down_duration += dt
	else
		state.down_effect_t = move_toward(state.down_effect_t, 0, dt * theme.down_fade_out_speed)
		if state.down_effect_t == 0 then state.down_duration = 0 end
	end
end

local function update_action_durations(state: Button_State, theme: Button_Theme, begin: boolean, dt: number): number
	if begin then
		state.action_duration   = 0
		state.action_duration_2 = 0
	end

	local pressed_factor = 0.0
	if state.action_duration >= 0 then
		state.action_duration += dt
		local denom = theme.press_duration
		if denom == 0 then denom = 1 end
		local factor = state.action_duration / denom
		pressed_factor = 1 - factor
		if pressed_factor < 0 then state.action_duration = -1 end
		pressed_factor = math.clamp(pressed_factor, 0, 1)
		pressed_factor *= pressed_factor
	end

	if state.action_duration_2 >= 0 then
		state.action_duration_2 += dt
	end

	return pressed_factor
end

local function update_production_value_button(state: Button_State, status: number, theme: Button_Theme, changed: boolean)
	local dt = state.cosmetic_dt
	update_over_state(state, theme, status, dt)
	local pressed_factor = update_action_durations(state, theme, changed, dt)

	local blend_factor = math.sin(TAU * state.over_duration * 0.5)
	blend_factor += 1
	blend_factor *= 0.5
	blend_factor = math.clamp(blend_factor, 0, 1)

	local STROBE_BASE = 0.6
	local base = STROBE_BASE * state.over_effect_t
	local over_factor = base + state.over_effect_t * blend_factor * 0.4

	state.over_factor    = over_factor
	state.pressed_factor = pressed_factor
end

local function colors_for_button(theme: Button_Theme, state: Button_State): (Color, Color)
	local surface = state._scratch_surface
	copy_color_into(surface, theme.surface_color)
	lerp_color_into(surface, theme.surface_color_over,  state.over_factor)
	lerp_color_into(surface, theme.surface_color_down,  state.down_effect_t)
	lerp_color_into(surface, theme.surface_color_flash, state.pressed_factor)

	local frame = state._scratch_frame
	copy_color_into(frame, theme.frame_color)
	lerp_color_into(frame, theme.frame_color_over,  state.over_factor)
	lerp_color_into(frame, theme.frame_color_down,  state.down_effect_t)
	lerp_color_into(frame, theme.frame_color_flash, state.pressed_factor)

	return surface, frame
end

local function apply_visual(state: Button_State, theme: Button_Theme, text: string)
	local inst = state.instance :: Frame
	apply_rect_to_instance(inst, state.rect)
	inst.Visible = true

	local surface, frame = colors_for_button(theme, state)
	inst.BackgroundColor3       = to_color3(surface)
	inst.BackgroundTransparency = 1 - surface.a

	local stroke = inst:FindFirstChildOfClass("UIStroke")
	if stroke then
		stroke.Color = to_color3(frame)
		stroke.Transparency = 1 - frame.a
		stroke.Thickness = math.max(theme.rectangle_shape.frame_thickness * state.rect.h, 0)
	end

	local corner = inst:FindFirstChildOfClass("UICorner")
	if corner then
		local r = theme.rectangle_shape.roundedness * math.min(state.rect.w, state.rect.h)
		corner.CornerRadius = UDim.new(0, math.max(r, 0))
	end

	local label = inst:FindFirstChild("Label") :: TextLabel?
	if label then
		label.Text = text
		local lt = theme.label_theme
		local tc = state._scratch_text
		copy_color_into(tc, lt.text_color)
		lerp_color_into(tc, theme.text_color_over,    state.over_factor)
		lerp_color_into(tc, theme.text_color_pressed, state.pressed_factor)
		label.TextColor3 = to_color3(tc)
		label.TextTransparency = 1 - tc.a
		if lt.alignment == ImRect.Text_Alignment.Left then
			label.TextXAlignment = Enum.TextXAlignment.Left
		elseif lt.alignment == ImRect.Text_Alignment.Right then
			label.TextXAlignment = Enum.TextXAlignment.Right
		else
			label.TextXAlignment = Enum.TextXAlignment.Center
		end
		label.TextSize = math.max(state.rect.h * 0.55, 8)
	end
end

local function button(
	r: Rect,
	text: string,
	theme: Button_Theme?,
	identifier: number?,
	loc: ImRect.Source_Location?
): (boolean, Button_State, boolean)
	local th = theme or themes.get_default_theme().button_theme
	local idr = identifier or 0
	local location = loc or ImRect.get_caller_location()
	local hash = ImRect.get_hash(location, idr)

	local raw_state, _ = ImRect.find_or_create_state("Button", hash)
	local state = raw_state :: Button_State

	if state.instance == nil then
		state.instance = templates.acquire("Button", ImRect.get_root_screen_gui())
	end

	ImRect.copy_rect_into(state.rect, r)

	local status = ImRect.get_status_flags(r)
	state.status = status

	local result = false
	local released = false

	local PRESSED = ImRect.Status_Flags.PRESSED
	local OVER    = ImRect.Status_Flags.OVER
	local DOWN    = ImRect.Status_Flags.DOWN

	if th.is_toggle then
		if bit32.band(status, PRESSED) ~= 0 then
			state.pressed = not state.pressed
			result = state.pressed
			released = not result
			ImRect.active_widget_deactivate_all()
		end
	else
		if state.pressed then
			local left = ImRect.get_left_state()
			if bit32.band(left, ImRect.Key_State.DOWN) == 0 then
				if bit32.band(status, OVER) ~= 0 then released = true end
				state.pressed = false
				ImRect.active_widget_deactivate_all()
			end
		else
			if bit32.band(status, PRESSED) ~= 0 then
				state.pressed = true
				result = true
				ImRect.active_widget_deactivate_all()
			end
		end
	end

	if state.pressed then
		status = bit32.bor(status, DOWN)
	end

	update_production_value_button(state, status, th, result)
	apply_visual(state, th, text)

	ImRect.stop_using_state(state)
	return result, state, released
end

return {
	button = button,
	colors_for_button = colors_for_button,
	update_production_value_button = update_production_value_button,
	apply_visual = apply_visual,
}

