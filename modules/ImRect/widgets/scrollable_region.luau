--!native
--!optimize 2
--!strict

local ImRect    = require("../module")
local templates = require("../templates")
local themes    = require("../themes")


type Active_Widget         = ImRect.Active_Widget
type Rect                  = ImRect.Rect
type Scrollable_Region_Theme = themes.Scrollable_Region_Theme

export type Scrollable_Region_State = Active_Widget & {
	theme: Scrollable_Region_Theme?,
	outer_rect: Rect,
	inner_rect: Rect,
	bar_rect: Rect,
}

local function make_scrollable_state(_hash: number): Active_Widget
	local s: any = {
		theme = nil,
		outer_rect = { x = 0, y = 0, w = 0, h = 0 },
		inner_rect = { x = 0, y = 0, w = 0, h = 0 },
		bar_rect   = { x = 0, y = 0, w = 0, h = 0 },
	}
	return s
end

ImRect.register_widget_kind("ScrollableRegion", make_scrollable_state)

local apply_rect_to_instance = ImRect.apply_rect_to_instance
local to_color3 = ImRect.to_color3

local function begin_scrollable_region(
	r: Rect,
	theme: Scrollable_Region_Theme?,
	identifier: number?,
	loc: ImRect.Source_Location?
): (Scrollable_Region_State, Rect)
	local th = theme or themes.get_default_theme().scrollable_region_theme
	local idr = identifier or 0
	local location = loc or ImRect.get_caller_location(2)
	local hash = ImRect.get_hash(location, idr)

	local raw_state, _ = ImRect.find_or_create_state("ScrollableRegion", hash)
	local state = raw_state :: Scrollable_Region_State

	if state.instance == nil then
		state.instance = templates.acquire("ScrollableRegion", ImRect.get_root_screen_gui())
	end

	state.theme      = th
	state.outer_rect = r

	local rth = ImRect.get_target_height()
	local margin_x = if bit32.band(th.margin_flags, 1) ~= 0
		then math.floor(th.horizontal_margin_size * rth + 0.5)
		else 0
	local margin_y = if bit32.band(th.margin_flags, 2) ~= 0
		then math.floor(th.vertical_margin_size * rth + 0.5)
		else 0

	local scrollbar_size = math.floor(th.scrollbar_size * rth + 0.5)

	local bar_rect, content_area = ImRect.cut_right(r, scrollbar_size)
	local inside = {
		x = content_area.x + margin_x,
		y = content_area.y + margin_y,
		w = content_area.w - margin_x * 2,
		h = content_area.h - margin_y * 2,
	}

	state.bar_rect   = bar_rect
	state.inner_rect = inside

	local sf = state.instance :: ScrollingFrame
	apply_rect_to_instance(sf, r)
	sf.BackgroundColor3 = to_color3(th.region_background.color)
	sf.BackgroundTransparency = 1 - th.region_background.color.a
	sf.ScrollBarThickness = scrollbar_size
	sf.ScrollBarImageColor3 = to_color3(th.scrollbar_nib_theme.surface_color)

	local stroke = sf:FindFirstChildOfClass("UIStroke")
	if stroke then
		stroke.Color = to_color3(th.region_background.frame_color)
		stroke.Thickness = math.max(th.region_background.shape.frame_thickness * r.h, 0)
	end
	local corner = sf:FindFirstChildOfClass("UICorner")
	if corner then
		local rd = th.region_background.shape.roundedness * math.min(r.w, r.h)
		corner.CornerRadius = UDim.new(0, math.max(rd, 0))
	end

	ImRect.push_scissor(inside)
	ImRect.push_parent(sf, inside.x, inside.y)
	return state, inside
end

local function end_scrollable_region(
	state: Scrollable_Region_State,
	max_x: number,
	max_y: number,
	scroll_ref: { value: number }
)
	ImRect.pop_parent()
	ImRect.pop_scissor()
	local inner = state.inner_rect

	local content_h = math.max(max_y - inner.y, inner.h)
	local content_w = math.max(max_x - inner.x, inner.w)
	local sf = state.instance :: ScrollingFrame
	sf.CanvasSize = UDim2.fromOffset(content_w, content_h)
	sf.CanvasPosition = Vector2.new(0, math.max(scroll_ref.value, 0))

	scroll_ref.value = sf.CanvasPosition.Y
	ImRect.stop_using_state(state)
end

return {
	begin_scrollable_region = begin_scrollable_region,
	end_scrollable_region   = end_scrollable_region,
}
