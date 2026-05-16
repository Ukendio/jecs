--!native
--!optimize 2
--!strict

local ImRect    = require("../module")
local templates = require("../templates")
local themes    = require("../themes")


type Active_Widget   = ImRect.Active_Widget
type Rect            = ImRect.Rect
type Dropdown_Theme  = themes.Dropdown_Theme
type Button_Theme    = themes.Button_Theme

export type Dropdown_State = Active_Widget & {
	rect: Rect,
	open: boolean,
	popup_inst: Frame?,
	popup_items: { TextButton },
	popup_item_count: number,
	status: number,
}

local function make_dropdown_state(_hash: number): Active_Widget
	local s: any = {
		rect = { x = 0, y = 0, w = 0, h = 0 },
		open = false,
		popup_inst = nil,
		popup_items = {},
		popup_item_count = 0,
		status = 0,
	}
	return s
end

ImRect.register_widget_kind("Dropdown", make_dropdown_state)

local apply_rect_to_instance = ImRect.apply_rect_to_instance
local to_color3 = ImRect.to_color3
local lerp_color = ImRect.lerp_color

local function paint_button_like(inst: Frame, theme: Button_Theme, r: Rect, hovered: boolean)
	local surface = theme.surface_color
	if hovered then surface = lerp_color(surface, theme.surface_color_over, 1) end
	inst.BackgroundColor3 = to_color3(surface)
	inst.BackgroundTransparency = 1 - surface.a

	local stroke = inst:FindFirstChildOfClass("UIStroke")
	if stroke then
		stroke.Color = to_color3(theme.frame_color)
		stroke.Thickness = math.max(theme.rectangle_shape.frame_thickness * r.h, 0)
	end

	local corner = inst:FindFirstChildOfClass("UICorner")
	if corner then
		local rd = theme.rectangle_shape.roundedness * math.min(r.w, r.h)
		corner.CornerRadius = UDim.new(0, math.max(rd, 0))
	end
end

local function dropdown(
	r: Rect,
	choices: { string },
	value_ref: { value: number },
	theme: Dropdown_Theme?,
	identifier: number?,
	loc: ImRect.Source_Location?
): (boolean, Dropdown_State)
	local th = theme or themes.get_default_theme().dropdown_theme
	local idr = identifier or 0
	local location = loc or ImRect.get_caller_location(2)
	local hash = ImRect.get_hash(location, idr)

	local raw_state, _ = ImRect.find_or_create_state("Dropdown", hash)
	local state = raw_state :: Dropdown_State

	if state.instance == nil then
		state.instance = templates.acquire("Dropdown", ImRect.get_root_screen_gui())
	end

	ImRect.copy_rect_into(state.rect, r)
	local inst = state.instance :: Frame
	apply_rect_to_instance(inst, r)
	inst.Visible = true

	local current = ""
	if value_ref.value >= 1 and value_ref.value <= #choices then
		current = choices[value_ref.value]
	end

	local status = ImRect.get_status_flags(r)
	state.status = status
	local hovered = bit32.band(status, ImRect.Status_Flags.OVER) ~= 0
	paint_button_like(inst, th.theme_for_current_value, r, hovered)

	local label = inst:FindFirstChild("Label") :: TextLabel
	label.Text = current
	label.TextColor3 = to_color3(th.theme_for_current_value.text_color)
	label.TextSize = math.max(r.h * 0.55, 10)
	label.TextXAlignment = Enum.TextXAlignment.Left

	local PRESSED = ImRect.Status_Flags.PRESSED
	if bit32.band(status, PRESSED) ~= 0 then
		state.open = not state.open
	end

	local changed = false

	if state.open then
		if state.popup_inst == nil then
			state.popup_inst = templates.acquire("DropdownPopup", ImRect.get_root_screen_gui()) :: Frame
		end
		local popup = state.popup_inst :: Frame
		popup.Visible = true
		popup.ZIndex = 100

		local item_h = r.h
		local total_h = item_h * #choices
		local popup_x = r.x
		local popup_y = r.y - total_h
		local popup_w = r.w
		local popup_h = total_h
		ImRect.apply_xy_to_instance(popup, popup_x, popup_y, popup_w, popup_h)

		local popup_rect_scratch = state.rect
		popup_rect_scratch.x = popup_x
		popup_rect_scratch.y = popup_y
		popup_rect_scratch.w = popup_w
		popup_rect_scratch.h = popup_h
		paint_button_like(popup, th.theme_for_each_choice, popup_rect_scratch, false)
		popup_rect_scratch.x = r.x
		popup_rect_scratch.y = r.y
		popup_rect_scratch.w = r.w
		popup_rect_scratch.h = r.h

		local clicked_index = -1
		local mx = ImRect.get_mouse_x()
		local my = ImRect.get_mouse_y()
		local left_start = bit32.band(ImRect.get_left_state(), ImRect.Key_State.START) ~= 0

		local items = state.popup_items
		while state.popup_item_count < #choices do
			local btn = Instance.new("TextButton")
			btn.AutoButtonColor = false
			btn.BorderSizePixel = 0
			btn.Font = Enum.Font.GothamMedium
			btn.TextXAlignment = Enum.TextXAlignment.Left
			btn.ZIndex = 101
			btn.Parent = popup
			state.popup_item_count += 1
			items[state.popup_item_count] = btn
		end

		for i = 1, #items do
			if i > #choices then
				items[i].Visible = false
			end
		end

		local text_size = math.max(r.h * 0.55, 10)

		for i, choice_text in choices do
			local item_y_top = (i - 1) * item_h
			local item_y_jai = popup_y + item_y_top
			local item_hovered = mx >= popup_x and mx <= popup_x + popup_w
				and my >= item_y_jai and my <= item_y_jai + item_h

			local btn = items[i]
			btn.Visible = true
			btn.LayoutOrder = i
			btn.Position = UDim2.fromOffset(0, item_y_top)
			btn.Size = UDim2.new(1, 0, 0, item_h)
			btn.TextSize = text_size
			btn.Text = "  " .. choice_text

			local is_current = i == value_ref.value
			local theme_for_choice = if is_current then th.theme_for_current_choice
				else th.theme_for_each_choice
			btn.BackgroundColor3 = to_color3(if is_current
				then theme_for_choice.surface_color
				elseif item_hovered then theme_for_choice.surface_color_over
				else theme_for_choice.surface_color)
			btn.TextColor3 = to_color3(theme_for_choice.text_color)

			if item_hovered and left_start then
				clicked_index = i
			end
		end

		if clicked_index > 0 then
			value_ref.value = clicked_index
			state.open = false
			changed = true
			popup.Visible = false
		end
	else
		if state.popup_inst then
			state.popup_inst.Visible = false
		end
	end

	ImRect.stop_using_state(state)
	return changed, state
end

return {
	dropdown = dropdown,
}

