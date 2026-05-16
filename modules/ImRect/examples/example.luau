--!native
--!optimize 2
--!strict

local ImRect = require("../module")
local themes = require("../themes")

local button_widget         = require("../widgets/button")
local checkbox_widget       = require("../widgets/checkbox")
local label_widget          = require("../widgets/label")
local text_input_widget     = require("../widgets/text_input")
local slider_widget         = require("../widgets/slider")
local dropdown_widget       = require("../widgets/dropdown")
local scrollable_widget     = require("../widgets/scrollable_region")
local slidable_widget       = require("../widgets/slidable_region")
local subwindow_widget      = require("../widgets/subwindow")
local color_picker_widget   = require("../widgets/color_picker")
local color_anim_widget     = require("../widgets/color_animation_editor")

local get_rect = ImRect.get_rect

type Grocery_Info = { name: string, should_get: boolean, _flag_ref: { value: number } }

local SCALE = 1
local window_width  = 1920 * SCALE
local window_height = 1080 * SCALE

local scroll_value                  = { value = 0 }
local scroll_value_dragdrop_region  = { value = 0 }
local horizontal_scroll_value       = { value = 0 }
local vertical_scroll_value         = { value = 0 }

local groceries: { Grocery_Info } = {
	{ name = "Apples",     should_get = false, _flag_ref = { value = 0 } },
	{ name = "Bananas",    should_get = false, _flag_ref = { value = 0 } },
	{ name = "Moon Chips", should_get = false, _flag_ref = { value = 0 } },
	{ name = "Chai Juice", should_get = false, _flag_ref = { value = 0 } },
}

local dropped_files: { string } = {}

local spells: { string } = { "rezrov", "gondar", "gnusto", "aimfiz" }
local current_spell = { value = -1 }

local INITIAL_STRING_A = "Lord Dimwit Flathead"
local INITIAL_STRING_B = "Flood Control Dam #3"
local INITIAL_STRING_C = "The Troll Room"
local INITIAL_STRING_T = "Golden Monkey"

local string_a = INITIAL_STRING_A
local string_b = INITIAL_STRING_B
local string_c = INITIAL_STRING_C
local string_t = INITIAL_STRING_T

local Damage_Resistance = table.freeze({
	PIERCING   = 0x01,
	SLASHING   = 0x02,
	CRUSHING   = 0x04,
	BLUNT      = 0x08,
	ELECTRICAL = 0x40,
	MAGIC      = 0x80,
	POISON     = 0x100,
	ELEMENTAL  = 0x200,
	EMOTIONAL  = 0x400,
})

local DAMAGE_RESISTANCE_NAMES = {
	"PIERCING", "SLASHING", "CRUSHING", "BLUNT",
	"ELECTRICAL", "MAGIC", "POISON", "ELEMENTAL", "EMOTIONAL",
}
local DAMAGE_RESISTANCE_VALUES = {
	Damage_Resistance.PIERCING, Damage_Resistance.SLASHING, Damage_Resistance.CRUSHING,
	Damage_Resistance.BLUNT, Damage_Resistance.ELECTRICAL, Damage_Resistance.MAGIC,
	Damage_Resistance.POISON, Damage_Resistance.ELEMENTAL, Damage_Resistance.EMOTIONAL,
}

local damage_resistance = { value = 0 }

local teas = {
	"Earl Gray", "Singapore Breakfast", "Bengal Spice", "Hot Cinnamon Spice",
	"Tie Guanyin", "Lapsang Souchong", "Royal Pu-Erh", "Chai Juice",
	"Snore and Peace", "Golden Monkey", "Genmaicha", "Jasmine Pearls",
	"Sencha", "Gyokuro", "White Claw", "Rooibos", "Alishan Oolong",
}

local TEXT_FIELD_1_RAW = [[
I thence
Invoke thy aid to my adventurous song,
That with no middle flight intends to soar
Above th' Aonian mount, while it pursues
Things unattempted yet in prose or rhyme.
And chiefly thou, O Spirit, that dost prefer
Before all temples th' upright heart and pure,
Instruct me, for thou know'st; thou from the first
Wast present, and, with mighty wings outspread,
Dove-like sat'st brooding on the vast Abyss,
And mad'st it pregnant: what in me is dark
Illumine, what is low raise and support;
That, to the height of this great argument,
I may assert Eternal Providence,
And justify the ways of God to men.
]]
local TEXT_FIELD_1_LINES = string.split(TEXT_FIELD_1_RAW, "\n")

local slider_float_value = { value = 27.02 }
local slider_int_value   = { value = 3 }

local current_theme = { value = 1 }
local my_theme: themes.Overall_Theme = themes.theme_default()

local picked_color = { r = 0.1, g = 0.8, b = 0.6 }

local subwindow_info_text                  = subwindow_widget.subwindow_info(get_rect(0, 0, 0, 0), "Text")
local subwindow_info_circle                = subwindow_widget.subwindow_info(get_rect(0, 0, 0, 0), "Color Picker")
local subwindow_info_color_animation_editor = subwindow_widget.subwindow_info(get_rect(0, 0, 0, 0), "Color Animation")
subwindow_info_text._flag_ref = { value = 0 }
subwindow_info_circle._flag_ref = { value = 0 }
subwindow_info_color_animation_editor._flag_ref = { value = 0 }
local subwindows_initted = false

local function begins_with_count(str: string, prefix: string): number
	local count = math.min(#str, #prefix)
	for i = 1, count do
		local a = string.byte(str, i)
		local b = string.byte(prefix, i)
		if a == nil or b == nil then return i - 1 end
		local ca = string.lower(string.char(a))
		local cb = string.lower(string.char(b))
		if ca ~= cb then return i - 1 end
	end
	return count
end

local function auto_complete_teas_proc(input: string, _data: any): ({ string }, number)
	local results: { string } = {}
	local longest = 0
	for _, t in teas do
		local cnt = begins_with_count(t, input)
		if cnt == #input then
			table.insert(results, t)
			longest = math.max(longest, #input)
		end
		longest = math.max(longest, cnt)
	end
	return results, longest
end

local auto_complete_teas = { proc = auto_complete_teas_proc, data = nil }

local last_theme_index = -1
local scratch_button_theme: themes.Button_Theme
local scratch_radio_theme:  themes.Checkbox_Theme
local scratch_text_theme:   themes.Text_Input_Theme
local scratch_slr_theme_v:  themes.Slidable_Region_Theme
local scratch_slr_theme_h:  themes.Slidable_Region_Theme
local scratch_btn_inner_theme: themes.Button_Theme
local scratch_label_left:   themes.Label_Theme
local scratch_label_hint:   themes.Label_Theme
local scratch_label_subwindow_hint: themes.Label_Theme
local scratch_label_subwindow_body: themes.Label_Theme
local scratch_subwindow_h_theme: themes.Scrollable_Region_Theme

local function draw_subwindow_text(_state: subwindow_widget.Subwindow_State, r: ImRect.Rect, _data: any)
	local label_rect, story_rect = ImRect.cut_bottom(r, math.max(20, r.h * 0.06))
	label_widget.label(label_rect, "Try shift+scrollwheel", scratch_label_subwindow_hint)

	local h_region, h_inside = scrollable_widget.begin_scrollable_region(story_rect, scratch_subwindow_h_theme, 0)
	local v_region, inside   = scrollable_widget.begin_scrollable_region(h_inside,   scratch_subwindow_h_theme, 1)

	local body_label_theme = scratch_label_subwindow_body

	local lines = TEXT_FIELD_1_LINES
	local line_h = math.max(18, r.h * 0.06)
	local max_width = 0
	local x = inside.x
	local y = inside.y
	for i, ln in lines do
		local lr = get_rect(x, y, math.max(inside.w, 800), line_h)
		label_widget.label(lr, ln, body_label_theme, i + 1000)
		max_width = math.max(max_width, #ln * 8)
		y += line_h
	end
	local max_y = y
	local max_x = x + max_width

	scrollable_widget.end_scrollable_region(v_region, 0, max_y, vertical_scroll_value)
	scrollable_widget.end_scrollable_region(h_region, max_x, 0, horizontal_scroll_value)
end

local function draw_subwindow_circle(_state: subwindow_widget.Subwindow_State, r: ImRect.Rect, _data: any)
	color_picker_widget.color_picker(r, picked_color, my_theme.color_picker_theme)
end

local function draw_subwindow_color_animation_editor(_state: subwindow_widget.Subwindow_State, r: ImRect.Rect, _data: any)
	color_anim_widget.color_animation_editor(r, my_theme.color_animation_editor_theme)
end

local function refresh_scratch_themes()
	scratch_button_theme = table.clone(my_theme.button_theme)
	scratch_button_theme.label_theme = table.clone(my_theme.button_theme.label_theme)

	scratch_radio_theme = table.clone(my_theme.checkbox_theme)
	scratch_radio_theme.is_radio_button = true

	scratch_text_theme = table.clone(my_theme.text_input_theme)
	scratch_text_theme.label_theme = table.clone(my_theme.text_input_theme.label_theme)

	scratch_slr_theme_v = table.clone(my_theme.slidable_region_theme)
	scratch_slr_theme_v.orientation = slidable_widget.ORIENTATION_VERTICAL

	scratch_slr_theme_h = table.clone(my_theme.slidable_region_theme)
	scratch_slr_theme_h.orientation = slidable_widget.ORIENTATION_HORIZONTAL

	scratch_btn_inner_theme = table.clone(my_theme.button_theme)
	scratch_btn_inner_theme.label_theme = table.clone(my_theme.button_theme.label_theme)
	scratch_btn_inner_theme.label_theme.alignment = ImRect.Text_Alignment.Center

	scratch_label_left = table.clone(my_theme.label_theme)
	scratch_label_left.alignment = ImRect.Text_Alignment.Left

	scratch_label_hint = table.clone(my_theme.label_theme)
	scratch_label_hint.alignment = ImRect.Text_Alignment.Left
	scratch_label_hint.text_color = ImRect.color(0.5, 0.5, 0.5, 1)

	scratch_label_subwindow_hint = table.clone(my_theme.label_theme)
	scratch_label_subwindow_hint.text_color = ImRect.color(0.5, 0.5, 0.5, 1)
	scratch_label_subwindow_hint.alignment = ImRect.Text_Alignment.Left

	scratch_label_subwindow_body = table.clone(my_theme.label_theme)
	scratch_label_subwindow_body.text_color = ImRect.color(0.7, 0.7, 0.7, 1)
	scratch_label_subwindow_body.alignment = ImRect.Text_Alignment.Left
	scratch_label_subwindow_body.alignment_pad_ems = 0.5

	scratch_subwindow_h_theme = table.clone(my_theme.scrollable_region_theme)
	scratch_subwindow_h_theme.margin_flags = 0
end

local function draw_one_frame(dt: number)
	if current_theme.value ~= last_theme_index then
		my_theme = themes.get_theme(current_theme.value)
		themes.set_default_theme(my_theme)
		refresh_scratch_themes()
		last_theme_index = current_theme.value
	end

	local k = window_height * 0.1

	local button_theme = scratch_button_theme

	local r = get_rect(k * 0.5, k * 0.1, 3 * k, k)
	button_theme.label_theme.alignment = ImRect.Text_Alignment.Left
	button_widget.button(r, "Hello, Sailor!", button_theme, 1)

	r.y += k
	button_theme.label_theme.alignment = ImRect.Text_Alignment.Center
	button_widget.button(r, "there are", button_theme, 2)

	r.y += k
	button_theme.label_theme.alignment = ImRect.Text_Alignment.Right
	button_widget.button(r, "69,105 leaves.", button_theme, 3)

	local checkbox_theme = my_theme.checkbox_theme
	local radio_theme = scratch_radio_theme

	local row_h = math.max(28, k * 0.4)
	local row_r = get_rect(4 * k, 3.2 * k, 2 * k, row_h)
	local old_y = row_r.y

	local vertical_pad = row_r.h * 0.35
	for i, g in groceries do
		g._flag_ref.value = if g.should_get then 1 else 0
		checkbox_widget.checkbox_flags(row_r, g.name, g._flag_ref, 1, checkbox_theme, i)
		g.should_get = g._flag_ref.value ~= 0
		row_r.y += row_h + vertical_pad
	end

	row_r = get_rect(6 * k, old_y, 2 * k, row_h)
	for i, sp in spells do
		checkbox_widget.radio_button(row_r, sp, current_spell, i, radio_theme, i + 10)
		row_r.y += row_h + vertical_pad
	end

	local text_theme = scratch_text_theme

	r = get_rect(1 * k, 4 * k, 5 * k, math.max(36, k * 0.5))
	text_theme.label_theme.alignment = ImRect.Text_Alignment.Left
	local action_a, new_text_a = text_input_widget.text_input(r, string_a, text_theme, 20)
	if bit32.band(action_a, text_input_widget.Text_Input_Action.MODIFIED) ~= 0 then
		string_a = new_text_a
	end

	text_theme.label_theme.alignment = ImRect.Text_Alignment.Center
	r.y += r.h * 1.5
	local action_b, new_text_b = text_input_widget.text_input(r, string_b, text_theme, 21)
	if bit32.band(action_b, text_input_widget.Text_Input_Action.MODIFIED) ~= 0 then
		string_b = new_text_b
	end

	text_theme.label_theme.alignment = ImRect.Text_Alignment.Right
	r.y += r.h * 1.5
	local action_c, new_text_c = text_input_widget.text_input(r, string_c, text_theme, 22)
	if bit32.band(action_c, text_input_widget.Text_Input_Action.MODIFIED) ~= 0 then
		string_c = new_text_c
	end

	r = get_rect(3 * k, 1.5 * k, 3 * k, math.max(36, k * 0.5))
	text_theme.label_theme.alignment = ImRect.Text_Alignment.Left
	local action_t, new_text_t = text_input_widget.text_input(r, string_t, text_theme, 23, nil, auto_complete_teas)
	if bit32.band(action_t, text_input_widget.Text_Input_Action.MODIFIED) ~= 0 then
		string_t = new_text_t
	end

	do
		r.y += r.h
		label_widget.label(r, "This input field will auto-complete.", scratch_label_hint)
	end

	local slider_theme = my_theme.slider_theme
	r = get_rect(7 * k, 1.5 * k, 3 * k, math.max(36, k * 0.5))
	slider_widget.slider_float(r, slider_float_value, 0.0, 60.0, 3.0, slider_theme, "", "fps", 30)

	r.y += r.h * 1.2
	slider_widget.slider_int(r, slider_int_value, 0, 10, 1, slider_theme, "number ", "", 31)

	local button_height = window_height * 0.03

	do
		r = get_rect(13.8 * k, 4.1 * k, 2.2 * k, button_height)
		dropdown_widget.dropdown(r, themes.THEME_NAMES, current_theme, my_theme.dropdown_theme, 40)
	end

	do
		r = get_rect(7 * k, 3 * k, 2 * k, 5 * k)
		local state, left_or_top, right_or_bottom, _divider = slidable_widget.slidable_region(r, scratch_slr_theme_v, 50)
		do
			local xpad = math.max(8, k * 0.1)
			local ypad = math.max(8, k * 0.1)
			local _orig_s, s = ImRect.cut_top(left_or_top, ypad)
			local _junk, s2 = ImRect.cut_left(s, xpad)
			local stride = row_h + vertical_pad
			s2.h = stride
			for it_index, name in DAMAGE_RESISTANCE_NAMES do
				local val = DAMAGE_RESISTANCE_VALUES[it_index]
				checkbox_widget.checkbox_flags(s2, name, damage_resistance, val, checkbox_theme, it_index + 100)
				s2.y += stride
			end
		end

		slidable_widget.switch_to_bottom_rect(state)

		do
			local s = right_or_bottom
			local state2, _lot, rob, _div = slidable_widget.slidable_region(s, scratch_slr_theme_h, 51)
			slidable_widget.switch_to_bottom_rect(state2)

			do
				local region, inside = scrollable_widget.begin_scrollable_region(rob, my_theme.scrollable_region_theme, 60)
				local NUM_BUTTONS = 30
				local s2 = ImRect.get_rect(inside.x, inside.y, inside.w, button_height)
				local btn_theme = scratch_btn_inner_theme
				for it = 1, NUM_BUTTONS do
					local text = "Button " .. tostring(it)
					button_widget.button(s2, text, btn_theme, it + 200)
					if it ~= NUM_BUTTONS then
						s2.y += math.floor(button_height * 1.1 + 0.5)
					end
				end
				scrollable_widget.end_scrollable_region(region, s2.x + s2.w, s2.y + s2.h, scroll_value)
			end

			slidable_widget.finish(state2)
		end

		slidable_widget.finish(state)
	end

	do
		r = get_rect(9.5 * k, 3 * k, 4 * k, 5 * k)

		local region, inside = scrollable_widget.begin_scrollable_region(r, my_theme.scrollable_region_theme, 70)

		local label_height = window_height * 0.03
		local s = ImRect.get_rect(inside.x, inside.y, inside.w, label_height)

		local label_theme = scratch_label_left

		if #dropped_files > 0 then
			for i, file in dropped_files do
				label_widget.label(s, file, label_theme, i + 300)
				s.y += math.floor(label_height * 1.1 + 0.5)
			end
		else
			label_widget.label(s, "Drag/drop files will appear here.", label_theme, 999)
		end

		scrollable_widget.end_scrollable_region(region, s.x + s.w, s.y + s.h, scroll_value_dragdrop_region)
	end

	do
		if not subwindows_initted then
			subwindow_info_text.rect = get_rect(7.5 * k, 3 * k, 4 * k, 5 * k)
			subwindow_info_text.title_text = "Text"
			subwindow_info_text.draw = draw_subwindow_text

			local aspect = color_picker_widget.get_desired_aspect_ratio(my_theme.color_picker_theme)
			subwindow_info_circle.rect = get_rect(6.5 * k, 3 * k, 3 * k, 3 * k / aspect)
			subwindow_info_circle.title_text = "Color Picker"
			subwindow_info_circle.draw = draw_subwindow_circle
			subwindow_info_circle.fixed_aspect_ratio = aspect

			local aspect2 = color_anim_widget.get_desired_aspect_ratio(my_theme.color_animation_editor_theme)
			subwindow_info_color_animation_editor.rect = get_rect(window_width - 10.1 * k, 0.1 * k, 10 * k, 10 * k / aspect2)
			subwindow_info_color_animation_editor.title_text = "Color Animation"
			subwindow_info_color_animation_editor.draw = draw_subwindow_color_animation_editor
			subwindow_info_color_animation_editor.fixed_aspect_ratio = aspect2

			subwindows_initted = true
		end

		local sw_r = get_rect(14 * k, 1.8 * k, 2.2 * k, button_height)
		local function subwindow_checkbox(info: subwindow_widget.Subwindow_Info, id: number)
			info._flag_ref.value = if info.open then 1 else 0
			local changed = checkbox_widget.checkbox_flags(sw_r, info.title_text, info._flag_ref, 1, checkbox_theme, id)
			if changed then
				info.open = not info.open
				info.wants_a_raise = true
			end
			sw_r.y += button_height + vertical_pad
		end
		subwindow_checkbox(subwindow_info_text, 400)
		subwindow_checkbox(subwindow_info_circle, 401)
		subwindow_checkbox(subwindow_info_color_animation_editor, 402)

		local theme = my_theme.subwindow_theme

		if subwindow_info_text.open then
			subwindow_widget.add_subwindow(subwindow_info_text, theme, 500)
		end
		if subwindow_info_circle.open then
			subwindow_widget.add_subwindow(subwindow_info_circle, theme, 501)
		end
		if subwindow_info_color_animation_editor.open then
			subwindow_widget.add_subwindow(subwindow_info_color_animation_editor, theme, 502)
		end
	end

	local title_height = window_height * 0.08
	local title_rect = get_rect(0, 0, window_width, title_height)
	label_widget.label(title_rect, "Some Widgets", my_theme.label_theme, 9000)

	ImRect.draw_popups()

	local _ = dt
end

local function set_viewport(width: number, height: number)
	window_width = width
	window_height = height
end

return {
	draw_one_frame = draw_one_frame,
	set_viewport = set_viewport,
}
