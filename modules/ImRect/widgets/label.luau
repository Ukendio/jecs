--!native
--!optimize 2
--!strict

local ImRect    = require("../module")
local templates = require("../templates")
local themes    = require("../themes")


type Active_Widget = ImRect.Active_Widget
type Rect          = ImRect.Rect
type Label_Theme   = themes.Label_Theme

export type Label_State = Active_Widget & {
	rect: Rect,
}

local function make_label_state(_hash: number): Active_Widget
	local s: any = {
		rect = { x = 0, y = 0, w = 0, h = 0 },
	}
	return s
end

ImRect.register_widget_kind("Label", make_label_state)

local apply_rect_to_instance = ImRect.apply_rect_to_instance
local to_color3 = ImRect.to_color3

local function label(
	r: Rect,
	text: string,
	theme: Label_Theme?,
	identifier: number?,
	loc: ImRect.Source_Location?
): number
	local th = theme or themes.get_default_theme().label_theme
	local idr = identifier or 0
	local location = loc or ImRect.get_caller_location(2)
	local hash = ImRect.get_hash(location, idr)

	local raw_state, _ = ImRect.find_or_create_state("Label", hash)
	local state = raw_state :: Label_State

	if state.instance == nil then
		state.instance = templates.acquire("Label", ImRect.get_root_screen_gui())
	end

	ImRect.copy_rect_into(state.rect, r)

	local tl = state.instance :: TextLabel
	apply_rect_to_instance(tl, r)
	tl.Visible = true
	tl.Text = text
	tl.TextColor3 = to_color3(th.text_color)
	tl.TextTransparency = 1 - th.text_color.a
	tl.TextSize = math.max(r.h * 0.55, 8)

	if th.alignment == ImRect.Text_Alignment.Left then
		tl.TextXAlignment = Enum.TextXAlignment.Left
	elseif th.alignment == ImRect.Text_Alignment.Right then
		tl.TextXAlignment = Enum.TextXAlignment.Right
	else
		tl.TextXAlignment = Enum.TextXAlignment.Center
	end
	tl.TextYAlignment = Enum.TextYAlignment.Center

	ImRect.stop_using_state(state)

	local approx_width = #text * tl.TextSize * 0.55
	return approx_width
end

return {
	label = label,
}
