--!native
--!optimize 2
--!strict

local ImRect    = require("../module")
local templates = require("../templates")
local themes    = require("../themes")


type Active_Widget          = ImRect.Active_Widget
type Rect                   = ImRect.Rect
type Slidable_Region_Theme  = themes.Slidable_Region_Theme

local ORIENTATION_HORIZONTAL = 0
local ORIENTATION_VERTICAL   = 1

export type Slidable_Region_State = Active_Widget & {
	theme: Slidable_Region_Theme?,
	rect: Rect,
	first_rect: Rect,
	second_rect: Rect,
	divider_rect: Rect,
	divider_t: number,
	dragging: boolean,
	drawing_second: boolean,
	first_inst: Frame?,
	second_inst: Frame?,
}

local function make_slidable_state(_hash: number): Active_Widget
	local s: any = {
		theme = nil,
		rect = { x = 0, y = 0, w = 0, h = 0 },
		first_rect = { x = 0, y = 0, w = 0, h = 0 },
		second_rect = { x = 0, y = 0, w = 0, h = 0 },
		divider_rect = { x = 0, y = 0, w = 0, h = 0 },
		divider_t = 0.5,
		dragging = false,
		drawing_second = false,
		first_inst = nil,
		second_inst = nil,
	}
	return s
end

ImRect.register_widget_kind("SlidableRegion", make_slidable_state)

local apply_rect_to_instance = ImRect.apply_rect_to_instance
local to_color3 = ImRect.to_color3

local function compute_rects_into(state: Slidable_Region_State, r: Rect, t: number, orientation: number, divider_thickness: number)
	local first   = state.first_rect
	local divider = state.divider_rect
	local second  = state.second_rect
	if orientation == ORIENTATION_HORIZONTAL then
		local split_x = r.x + (r.w - divider_thickness) * t
		first.x, first.y, first.w, first.h = r.x, r.y, split_x - r.x, r.h
		divider.x, divider.y, divider.w, divider.h = split_x, r.y, divider_thickness, r.h
		second.x, second.y, second.w, second.h =
			split_x + divider_thickness, r.y,
			r.w - (split_x - r.x) - divider_thickness, r.h
	else
		local split_y = r.y + (r.h - divider_thickness) * t
		first.x, first.y, first.w, first.h = r.x, r.y, r.w, split_y - r.y
		divider.x, divider.y, divider.w, divider.h = r.x, split_y, r.w, divider_thickness
		second.x, second.y, second.w, second.h =
			r.x, split_y + divider_thickness, r.w,
			r.h - (split_y - r.y) - divider_thickness
	end
end

local function slidable_region(
	r: Rect,
	theme: Slidable_Region_Theme?,
	identifier: number?,
	loc: ImRect.Source_Location?
): (Slidable_Region_State, Rect, Rect, Rect)
	local th = theme or themes.get_default_theme().slidable_region_theme
	local idr = identifier or 0
	local location = loc or ImRect.get_caller_location(2)
	local hash = ImRect.get_hash(location, idr)

	local raw_state, created = ImRect.find_or_create_state("SlidableRegion", hash)
	local state = raw_state :: Slidable_Region_State

	if state.instance == nil then
		state.instance = templates.acquire("SlidableRegion", ImRect.get_root_screen_gui())
	end
	if created then
		state.divider_t = th.initial_divider_position
	end

	state.theme = th
	ImRect.copy_rect_into(state.rect, r)
	local f = state.instance :: Frame
	apply_rect_to_instance(f, r)

	local divider_thickness = math.max(8, math.min(r.w, r.h) * 0.012)
	compute_rects_into(state, r, state.divider_t, th.orientation, divider_thickness)
	local first, divider_rect, second = state.first_rect, state.divider_rect, state.second_rect

	local div_status = ImRect.get_status_flags(divider_rect)
	local OVER = ImRect.Status_Flags.OVER
	local PRESSED = ImRect.Status_Flags.PRESSED
	local hovered = bit32.band(div_status, OVER) ~= 0

	if bit32.band(div_status, PRESSED) ~= 0 then
		state.dragging = true
		ImRect.active_widget_add(state, true)
	end
	if state.dragging and not ImRect.get_left_held() then
		state.dragging = false
		ImRect.active_widget_remove(state)
	end

	if state.dragging then
		if th.orientation == ORIENTATION_HORIZONTAL then
			state.divider_t = math.clamp((ImRect.get_mouse_x() - r.x) / math.max(r.w, 1), 0, 1)
		else
			state.divider_t = math.clamp((ImRect.get_mouse_y() - r.y) / math.max(r.h, 1), 0, 1)
		end
		compute_rects_into(state, r, state.divider_t, th.orientation, divider_thickness)
	end

	local first_inst  = f:FindFirstChild("First")   :: Frame
	local second_inst = f:FindFirstChild("Second")  :: Frame
	local divider_inst = f:FindFirstChild("Divider") :: Frame
	state.first_inst = first_inst
	state.second_inst = second_inst

	first_inst.Position  = UDim2.fromOffset(first.x - r.x, first.y - r.y)
	first_inst.Size      = UDim2.fromOffset(first.w, first.h)
	second_inst.Position = UDim2.fromOffset(second.x - r.x, second.y - r.y)
	second_inst.Size     = UDim2.fromOffset(second.w, second.h)
	divider_inst.Position = UDim2.fromOffset(divider_rect.x - r.x, divider_rect.y - r.y)
	divider_inst.Size     = UDim2.fromOffset(divider_rect.w, divider_rect.h)

	first_inst.BackgroundColor3  = to_color3(th.first_background.color)
	first_inst.BackgroundTransparency = 1 - th.first_background.color.a
	second_inst.BackgroundColor3 = to_color3(th.second_background.color)
	second_inst.BackgroundTransparency = 1 - th.second_background.color.a
	divider_inst.BackgroundColor3 = to_color3(
		if hovered then th.divider_theme.surface_color_over else th.divider_theme.surface_color
	)

	ImRect.push_scissor(first)
	ImRect.push_parent(first_inst, first.x, first.y)
	state.drawing_second = false
	return state, first, second, divider_rect
end

local function switch_to_bottom_rect(state: Slidable_Region_State)
	ImRect.pop_parent()
	ImRect.pop_scissor()
	ImRect.push_scissor(state.second_rect)
	ImRect.push_parent(state.second_inst :: Frame, state.second_rect.x, state.second_rect.y)
	state.drawing_second = true
end

local function finish(state: Slidable_Region_State)
	ImRect.pop_parent()
	ImRect.pop_scissor()
	ImRect.stop_using_state(state)
end

return {
	slidable_region       = slidable_region,
	switch_to_bottom_rect = switch_to_bottom_rect,
	finish                = finish,
	ORIENTATION_HORIZONTAL = ORIENTATION_HORIZONTAL,
	ORIENTATION_VERTICAL   = ORIENTATION_VERTICAL,
}
