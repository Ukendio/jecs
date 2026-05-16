--!native
--!optimize 2
--!strict

local ImRect = require("./module")

type Color = { r: number, g: number, b: number, a: number }
local C = ImRect.color
local darken  = ImRect.darken_color
local whiten  = ImRect.whiten_color
local rgb_to_hsv = ImRect.rgb_to_hsv
local hsv_to_rgb = ImRect.hsv_to_rgb
local lerp = ImRect.lerp

local function lerp_c(a: Color, b: Color, t: number): Color
	return {
		r = lerp(a.r, b.r, t),
		g = lerp(a.g, b.g, t),
		b = lerp(a.b, b.b, t),
		a = lerp(a.a, b.a, t),
	}
end

local function desaturate(c: Color, amount: number?): Color
	local amt = amount or 1
	local h, s, v = rgb_to_hsv(c.r, c.g, c.b)
	s = lerp(s, 0, amt)
	local r, g, b = hsv_to_rgb(h, s, v)
	return { r = r, g = g, b = b, a = c.a }
end

export type Rectangle_Shape = {
	roundedness: number,
	frame_thickness: number,
	rounding_flags: number,
}

export type Label_Theme = {
	text_color: Color,
	alignment: number,
	alignment_pad_ems: number,
}

export type Button_Theme = {
	rectangle_shape: Rectangle_Shape,

	surface_color: Color,
	surface_color_over: Color,
	surface_color_flash: Color,
	surface_color_down: Color,

	text_color: Color,
	text_color_over: Color,
	text_color_pressed: Color,

	frame_color: Color,
	frame_color_over: Color,
	frame_color_flash: Color,
	frame_color_down: Color,

	label_theme: Label_Theme,

	press_duration: number,
	over_fade_in_speed: number,
	over_fade_out_speed: number,
	down_fade_in_speed: number,
	down_fade_out_speed: number,

	is_toggle: boolean,
}

export type Checkbox_Theme = Button_Theme & {
	button_color_selected: Color,
	text_color_selected: Color,
	is_radio_button: boolean,
}

export type Text_Input_Theme = Button_Theme & {
	selection_color: Color,
	cursor_color: Color,
	text_color_autocomplete: Color,
	text_color_autocomplete_failed: Color,
}

export type Slider_Theme = {
	foreground: Button_Theme,
	background: Button_Theme,
	spinbox_theme: Button_Theme,
	text_input_theme: Text_Input_Theme,
	use_spinboxes: boolean,
	text_editable: boolean,
}

export type Dropdown_Theme = {
	theme_for_current_value: Button_Theme,
	theme_for_each_choice: Button_Theme,
	theme_for_current_choice: Button_Theme,
}

export type Background_Theme = {
	shape: Rectangle_Shape,
	color: Color,
	frame_color: Color,
}

export type Scrollable_Region_Theme = {
	region_background: Background_Theme,
	scrollbar_background: Background_Theme,
	scrollbar_nib_theme: Button_Theme,
	scrollbar_size: number,
	horizontal_margin_size: number,
	vertical_margin_size: number,
	margin_flags: number,
}

export type Slidable_Region_Theme = {
	first_background: Background_Theme,
	second_background: Background_Theme,
	divider_theme: Button_Theme,
	orientation: number,
	initial_divider_position: number,
}

export type Subwindow_Theme = {
	title_bar: Button_Theme,
	region_background: Background_Theme,
	close_button: Button_Theme,
	resize_corner_color: Color,
}

export type Color_Picker_Theme = {
	background: Background_Theme,
	stash_button_theme: Button_Theme,
	mode_switch_button_theme: Button_Theme,
	apply_and_revert_button_theme: Button_Theme,
	type_ins_input_theme: { text_input_theme: Text_Input_Theme },
	starting_color_pick_mode: number,
	inner_circle_diameter: number,
	outer_circle_diameter: number,
	horizontal_padding: number,
	vertical_padding: number,
	stashed_color_width: number,
	margin_between_color_input_and_stashed_colors: number,
	initial_stashed_colors: { Color },
}

export type Color_Animation_Editor_Theme = {
	background: Background_Theme,
	keyframe_color: Color,
	horizontal_padding: number,
	vertical_padding: number,
}

export type Overall_Theme = {
	background_color: Color,
	background_color_bright: Color,
	text_color: Color,
	title_bar_color: Color,
	title_bar_color_hilit: Color,

	button_theme: Button_Theme,
	checkbox_theme: Checkbox_Theme,
	label_theme: Label_Theme,
	text_input_theme: Text_Input_Theme,
	slider_theme: Slider_Theme,
	dropdown_theme: Dropdown_Theme,
	scrollable_region_theme: Scrollable_Region_Theme,
	slidable_region_theme: Slidable_Region_Theme,
	subwindow_theme: Subwindow_Theme,
	color_picker_theme: Color_Picker_Theme,
	color_animation_editor_theme: Color_Animation_Editor_Theme,
}

local function make_label_theme(text: Color): Label_Theme
	return {
		text_color        = text,
		alignment         = ImRect.Text_Alignment.Center,
		alignment_pad_ems = 1.0,
	}
end

local function make_button_theme(
	main: Color, over: Color, flash: Color, down: Color,
	frame: Color, frame_over: Color, frame_flash: Color, frame_down: Color,
	text: Color, text_over: Color, text_pressed: Color
): Button_Theme
	return {
		rectangle_shape = {
			roundedness     = 0.18,
			frame_thickness = 0.02,
			rounding_flags  = ImRect.Rounding_Flags.ALL,
		},
		surface_color       = main,
		surface_color_over  = over,
		surface_color_flash = flash,
		surface_color_down  = down,

		text_color           = text,
		text_color_over      = text_over,
		text_color_pressed   = text_pressed,

		frame_color         = frame,
		frame_color_over    = frame_over,
		frame_color_flash   = frame_flash,
		frame_color_down    = frame_down,

		label_theme = make_label_theme(text),

		press_duration       = 0.7,
		over_fade_in_speed   = 10.0,
		over_fade_out_speed  = 4.0,
		down_fade_in_speed   = 12.0,
		down_fade_out_speed  = 4.0,

		is_toggle = false,
	}
end

local function make_background(color: Color, frame: Color, rounding: number?): Background_Theme
	return {
		shape = {
			roundedness     = rounding or 0.18,
			frame_thickness = 0.02,
			rounding_flags  = ImRect.Rounding_Flags.ALL,
		},
		color       = color,
		frame_color = frame,
	}
end

local function set_theme_from_base_colors(
	main: Color,
	border: Color,
	interact: Color,
	atop_surface_text: Color,
	atop_border_text: Color
): Overall_Theme
	local extra_low  = darken(border, 0.1)
	local extra_high = whiten(interact, 0.1)
	local hot_surface_text = whiten(atop_surface_text, 0.2)
	local hot_border_text  = whiten(atop_border_text,  0.2)

	local bg = darken(main, 0.1)
	local bg_bright = darken(border, 0.1)
	local region_bg = lerp_c(main, bg, 0.2)

	local button = make_button_theme(
		main, interact, whiten(main, 0.2), darken(main, 0.2),
		border, main, extra_high, border,
		atop_surface_text, hot_surface_text, atop_border_text
	)
	button.label_theme.text_color = atop_surface_text

	local checkbox: Checkbox_Theme = {
		rectangle_shape       = button.rectangle_shape,
		surface_color         = C(.55, .55, .55, 1),
		surface_color_over    = C(.80, .80, .80, 1),
		surface_color_flash   = C(.90, .70, .90, 1),
		surface_color_down    = C(.90, .70, .90, 1),
		text_color            = atop_surface_text,
		text_color_over       = hot_surface_text,
		text_color_pressed    = atop_border_text,
		frame_color           = button.frame_color,
		frame_color_over      = button.frame_color_over,
		frame_color_flash     = button.frame_color_flash,
		frame_color_down      = button.frame_color_down,
		label_theme           = { text_color = atop_surface_text, alignment = ImRect.Text_Alignment.Left, alignment_pad_ems = 0.2 },
		press_duration        = button.press_duration,
		over_fade_in_speed    = button.over_fade_in_speed,
		over_fade_out_speed   = button.over_fade_out_speed,
		down_fade_in_speed    = button.down_fade_in_speed,
		down_fade_out_speed   = button.down_fade_out_speed,
		is_toggle             = false,
		button_color_selected = hot_surface_text,
		text_color_selected   = hot_surface_text,
		is_radio_button       = false,
	}

	local text_input: Text_Input_Theme = {
		rectangle_shape = { roundedness = 0.18, frame_thickness = 0.07, rounding_flags = ImRect.Rounding_Flags.ALL },
		surface_color = main,
		surface_color_over  = button.surface_color_over,
		surface_color_flash = button.surface_color_flash,
		surface_color_down  = button.surface_color_down,
		text_color           = atop_surface_text,
		text_color_over      = hot_surface_text,
		text_color_pressed   = atop_border_text,
		frame_color          = border,
		frame_color_over     = button.frame_color_over,
		frame_color_flash    = button.frame_color_flash,
		frame_color_down     = button.frame_color_down,
		label_theme          = { text_color = atop_surface_text, alignment = ImRect.Text_Alignment.Left, alignment_pad_ems = 0.5 },
		press_duration       = button.press_duration,
		over_fade_in_speed   = button.over_fade_in_speed,
		over_fade_out_speed  = button.over_fade_out_speed,
		down_fade_in_speed   = button.down_fade_in_speed,
		down_fade_out_speed  = button.down_fade_out_speed,
		is_toggle            = false,
		selection_color      = extra_high,
		cursor_color         = atop_surface_text,
		text_color_autocomplete        = darken(main, 0.2),
		text_color_autocomplete_failed = C(0.9, 0.3, 0.3, 1),
	}

	local slider: Slider_Theme = {
		foreground = make_button_theme(
			interact, extra_high, extra_high, border,
			main, interact, interact, main,
			whiten(extra_high, 0.5), whiten(extra_high, 0.5), whiten(extra_high, 0.5)
		),
		background = make_button_theme(
			extra_low, extra_low, extra_low, extra_low,
			border, border, border, border,
			atop_surface_text, atop_surface_text, atop_surface_text
		),
		spinbox_theme = button,
		text_input_theme = text_input,
		use_spinboxes = true,
		text_editable = true,
	}

	local dropdown: Dropdown_Theme = {
		theme_for_current_value  = button,
		theme_for_each_choice    = button,
		theme_for_current_choice = button,
	}

	local scrollable: Scrollable_Region_Theme = {
		region_background    = make_background(region_bg, border),
		scrollbar_background = make_background(main, border, 0.5),
		scrollbar_nib_theme  = button,
		scrollbar_size       = 0.02,
		horizontal_margin_size = 0.005,
		vertical_margin_size   = 0.005,
		margin_flags = 3,
	}

	local slidable: Slidable_Region_Theme = {
		first_background  = make_background(region_bg, border),
		second_background = make_background(region_bg, border),
		divider_theme     = button,
		orientation       = 0,
		initial_divider_position = 0.5,
	}

	local subwindow: Subwindow_Theme = {
		title_bar         = make_button_theme(
			border, interact, extra_high, extra_low,
			extra_low, main, extra_high, button.frame_color_down,
			atop_border_text, hot_border_text, atop_border_text
		),
		region_background = make_background(region_bg, border),
		close_button      = make_button_theme(
			border, main, extra_high, border,
			border, main, extra_high, border,
			atop_border_text, atop_surface_text, atop_border_text
		),
		resize_corner_color = border,
	}

	local desat_surface = desaturate(main)
	local desat_border  = desaturate(border)
	local desat_low     = desaturate(extra_low)

	local picker: Color_Picker_Theme = {
		background = make_background(desat_surface, desat_border),
		stash_button_theme = make_button_theme(
			desat_border, desat_surface, extra_high, darken(desat_border, 0.2),
			desat_low, desat_surface, extra_high, desat_low,
			atop_border_text, hot_border_text, atop_border_text
		),
		mode_switch_button_theme = button,
		apply_and_revert_button_theme = button,
		type_ins_input_theme = { text_input_theme = text_input },
		starting_color_pick_mode = 0,
		inner_circle_diameter = 0.55,
		outer_circle_diameter = 0.95,
		horizontal_padding = 0.04,
		vertical_padding   = 0.04,
		stashed_color_width = 0.10,
		margin_between_color_input_and_stashed_colors = 0.02,
		initial_stashed_colors = {},
	}

	local cae: Color_Animation_Editor_Theme = {
		background = make_background(region_bg, border),
		keyframe_color = atop_border_text,
		horizontal_padding = 0.02,
		vertical_padding   = 0.05,
	}

	return {
		background_color        = bg,
		background_color_bright = bg_bright,
		text_color              = atop_surface_text,
		title_bar_color         = border,
		title_bar_color_hilit   = interact,

		button_theme            = button,
		checkbox_theme          = checkbox,
		label_theme             = make_label_theme(atop_surface_text),
		text_input_theme        = text_input,
		slider_theme            = slider,
		dropdown_theme          = dropdown,
		scrollable_region_theme = scrollable,
		slidable_region_theme   = slidable,
		subwindow_theme         = subwindow,
		color_picker_theme      = picker,
		color_animation_editor_theme = cae,
	}
end

local function theme_default(): Overall_Theme
	local main     = C(0.08, 0.08, 0.08, 1)
	local border   = C(0.40, 0.40, 0.50, 1)
	local interact = C(0.15, 0.15, 0.20, 1)
	local atop_surface_text = C(0.82, 0.82, 0.82, 1)
	local atop_border_text  = C(0.99, 0.99, 0.99, 1)
	local t = set_theme_from_base_colors(main, border, interact, atop_surface_text, atop_border_text)
	t.background_color = C(0.10, 0.10, 0.10, 1)
	return t
end

local function theme_grayscale(): Overall_Theme
	local main     = C(0.20, 0.20, 0.22, 1)
	local border   = C(0.16, 0.16, 0.18, 1)
	local interact = C(0.53, 0.51, 0.54, 1)
	local atop = C(0.6, 0.6, 0.6, 1)
	local t = set_theme_from_base_colors(main, border, interact, atop, atop)
	t.background_color = C(0.10, 0.09, 0.12, 1)
	t.button_theme.frame_color = darken(border, 0.3)
	t.subwindow_theme.close_button.surface_color = C(0.16, 0.16, 0.18, 1)
	t.subwindow_theme.close_button.surface_color_over = C(0.89, 0.25, 0.16, 1)
	t.subwindow_theme.close_button.text_color = C(0.89, 0.25, 0.16, 1)
	t.subwindow_theme.close_button.text_color_over = C(0.16, 0.16, 0.18, 1)
	return t
end

local function theme_bentonite(): Overall_Theme
	local surface = C(0.16, 0.16, 0.16, 1)
	local border  = C(0.28, 0.24, 0.22, 1)
	local interact = C(0.76, 0.70, 0.55, 1)
	local atop_surface = C(0.62, 0.60, 0.55, 1)
	local atop_border  = C(0.89, 0.84, 0.75, 1)
	local t = set_theme_from_base_colors(surface, border, interact, atop_surface, atop_border)
	t.button_theme.surface_color, t.button_theme.frame_color = t.button_theme.frame_color, t.button_theme.surface_color
	t.button_theme.surface_color_down = surface
	t.text_input_theme.selection_color = whiten(t.button_theme.surface_color, 0.1)
	return t
end

local function theme_nimbus(): Overall_Theme
	local border = C(0.65, 0.82, 0.94, 1)
	local surface = C(0.87, 0.89, 0.90, 1)
	local interact = C(0.39, 0.71, 1.00, 1)
	local atop_border  = C(0.31, 0.31, 0.33, 1)
	local atop_surface = C(0.40, 0.40, 0.40, 1)
	local t = set_theme_from_base_colors(surface, border, interact, atop_surface, atop_border)
	t.button_theme.surface_color_over = C(0.72, 0.77, 0.91, 1)
	t.button_theme.surface_color_flash = interact
	t.button_theme.surface_color_down = interact
	t.button_theme.frame_color = C(0.62, 0.75, 0.84, 1)
	t.button_theme.frame_color_over = interact
	t.checkbox_theme.button_color_selected = interact
	t.checkbox_theme.text_color_pressed = C(0, 0.03, 0.03, 1)
	t.background_color = darken(surface, 0.05)
	t.dropdown_theme.theme_for_current_choice.surface_color = interact
	t.dropdown_theme.theme_for_current_choice.text_color = atop_border
	t.slider_theme.foreground.surface_color = border
	t.slider_theme.foreground.frame_color = border
	t.slider_theme.foreground.text_color = atop_surface
	return t
end

local function theme_blood_vampire(): Overall_Theme
	local border = C(0.28, 0.0, 0.0, 1)
	local surface = C(0.10, 0.07, 0.06, 1)
	local interact = C(0.40, 0.10, 0.15, 1)
	local atop_surface = C(0.60, 0.60, 0.60, 1)
	local atop_border  = C(0.90, 0.90, 0.90, 1)
	local medium_red = C(0.55, 0.08, 0.09, 1)
	local bright_red = C(0.80, 0.20, 0.05, 1)
	local t = set_theme_from_base_colors(surface, border, interact, atop_surface, atop_border)

	t.dropdown_theme.theme_for_current_value.surface_color = C(0.30, 0.07, 0.05, 1)
	t.dropdown_theme.theme_for_current_value.surface_color_over = C(0.40, 0.10, 0.15, 1)
	t.dropdown_theme.theme_for_current_choice.surface_color = bright_red
	t.dropdown_theme.theme_for_each_choice.surface_color = C(0.15, 0.05, 0.05, 1)
	t.button_theme = t.dropdown_theme.theme_for_current_value
	t.text_input_theme.surface_color = C(0.15, 0.05, 0.05, 1)
	t.text_input_theme.frame_color = C(0.73, 0.35, 0.30, 1)
	t.text_input_theme.frame_color_over = bright_red
	t.text_input_theme.selection_color = medium_red
	t.text_input_theme.text_color_autocomplete_failed = bright_red
	t.slider_theme.foreground.surface_color = medium_red
	t.slider_theme.background.frame_color_over = bright_red
	t.checkbox_theme.button_color_selected = medium_red
	t.background_color = C(0.12, 0.09, 0.11, 1)
	t.subwindow_theme.close_button.surface_color_over = bright_red
	return t
end

local function theme_freddie_freeloader(): Overall_Theme
	local surface = C(0.21, 0.25, 0.38, 1)
	local border  = C(0.30, 0.35, 0.53, 1)
	local interact = C(0.39, 0.49, 1.00, 1)
	local atop_surface = C(0.80, 0.80, 0.80, 1)
	local atop_border  = C(0.99, 0.99, 0.99, 1)
	local button_blue = C(0.32, 0.42, 0.64, 1)
	local t = set_theme_from_base_colors(surface, border, interact, atop_surface, atop_border)
	t.button_theme.surface_color, t.button_theme.frame_color = t.button_theme.frame_color, t.button_theme.surface_color
	t.button_theme.surface_color = button_blue
	t.button_theme.frame_color = darken(button_blue, 0.2)
	t.button_theme.text_color = atop_border
	t.checkbox_theme.button_color_selected = interact
	t.checkbox_theme.surface_color_over = desaturate(interact, -0.25)
	t.text_input_theme.frame_color = button_blue
	t.text_input_theme.text_color_over = atop_border
	t.text_input_theme.selection_color = whiten(interact, 0.3)
	t.slider_theme.background.frame_color_over = interact
	t.dropdown_theme.theme_for_current_choice.surface_color = interact
	t.dropdown_theme.theme_for_current_choice.text_color = atop_border
	t.dropdown_theme.theme_for_current_value = t.button_theme
	t.subwindow_theme.close_button.surface_color_over = interact
	t.subwindow_theme.close_button.text_color_over = surface
	t.background_color = C(0.12, 0.13, 0.22, 1)
	return t
end

local function theme_high_contrast(): Overall_Theme
	local surface = C(0.92, 0.92, 0.92, 1)
	local border  = C(0.07, 0.07, 0.07, 1)
	local very_high_grey = lerp_c(surface, border, 0.1)
	local high_grey      = lerp_c(surface, border, 0.3)
	local mid_grey       = lerp_c(surface, border, 0.5)
	local atop_surface = C(0.13, 0.13, 0.13, 1)
	local atop_border  = C(0.92, 0.92, 0.92, 1)
	local t = set_theme_from_base_colors(surface, border, high_grey, atop_surface, atop_border)

	t.button_theme.surface_color, t.button_theme.frame_color = t.button_theme.frame_color, t.button_theme.surface_color
	t.button_theme.text_color = atop_border
	t.button_theme.text_color_over = border
	t.button_theme.text_color_pressed = surface
	t.text_input_theme.text_color_over = border
	t.text_input_theme.text_color_pressed = border
	t.text_input_theme.surface_color_over = very_high_grey
	t.text_input_theme.selection_color = C(0.0, 0.9, 0.9, 1)
	t.checkbox_theme.button_color_selected = surface
	t.checkbox_theme.text_color_selected = C(0.29, 0.29, 0.29, 1)
	t.slider_theme.foreground.surface_color = mid_grey
	t.slider_theme.foreground.surface_color_over = high_grey
	t.slider_theme.foreground.surface_color_down = border
	t.subwindow_theme.title_bar.frame_color = surface
	return t
end

local default_theme_procs = {
	theme_default,
	theme_grayscale,
	theme_bentonite,
	theme_nimbus,
	theme_blood_vampire,
	theme_freddie_freeloader,
	theme_high_contrast,
}

local THEME_NAMES = {
	"Default",
	"Grayscale",
	"Bentonite",
	"Nimbus",
	"Blood Vampire",
	"Freddie Freeloader",
	"HIGH CONTRAST",
}

local theme_cache: { [number]: Overall_Theme } = {}

local function get_theme(index: number): Overall_Theme
	local existing = theme_cache[index]
	if existing then return existing end
	local proc = default_theme_procs[index]
	if proc == nil then proc = theme_default end
	local built = proc()
	theme_cache[index] = built
	return built
end

local default_overall_theme: Overall_Theme = theme_default()

local function set_default_theme(theme: Overall_Theme)
	default_overall_theme = theme
end

local function get_default_theme(): Overall_Theme
	return default_overall_theme
end

return {
	set_theme_from_base_colors = set_theme_from_base_colors,
	make_button_theme          = make_button_theme,
	make_background            = make_background,
	make_label_theme           = make_label_theme,
	desaturate                 = desaturate,
	lerp_c                     = lerp_c,

	theme_default            = theme_default,
	theme_grayscale          = theme_grayscale,
	theme_bentonite          = theme_bentonite,
	theme_nimbus             = theme_nimbus,
	theme_blood_vampire      = theme_blood_vampire,
	theme_freddie_freeloader = theme_freddie_freeloader,
	theme_high_contrast      = theme_high_contrast,
	default_theme_procs      = default_theme_procs,
	THEME_NAMES              = THEME_NAMES,

	set_default_theme = set_default_theme,
	get_default_theme = get_default_theme,
	get_theme         = get_theme,
}
