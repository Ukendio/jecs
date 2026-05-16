--!native
--!optimize 2
--!strict

local UserInputService  = game:GetService("UserInputService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

export type Rect = {
	x: number,
	y: number,
	w: number,
	h: number,
}

export type Color = { r: number, g: number, b: number, a: number }

export type Source_Location = {
	source: string,
	line: number,
}

export type Active_Widget = {
	widget_type: string,
	hash: number,

	deactivate_proc:           ((Active_Widget) -> ())?,
	serial_events_proc:        ((Active_Widget, { any }) -> ())?,
	check_for_activation_proc: ((Active_Widget, any) -> boolean)?,

	last_getrect_frame: number,
	is_on_state_stack:  boolean,
	last_update_time:   number,
	cosmetic_dt:        number,

	instance:      GuiObject?,
	template_kind: string,
	exists_on_occluder: Active_Widget?,

	[any]: any,
}

local Status_Flags = table.freeze({
	NONE    = 0,
	OVER    = 1,
	FOCUS   = 2,
	DOWN    = 4,
	PRESSED = 8,
})

local Status_Flags_Ignore = table.freeze({
	NOTHING    = 0,
	LEFT_CLICK = 1,
	TOOLTIP    = 2,
	SCISSOR    = 4,
})

local Key_State = table.freeze({
	NONE  = 0,
	DOWN  = 1,
	START = 2,
	END   = 4,
})

local Text_Alignment = table.freeze({
	Left   = 0,
	Center = 1,
	Right  = 2,
})

local Rounding_Flags = table.freeze({
	NORTHEAST = 1,
	NORTHWEST = 2,
	SOUTHWEST = 4,
	SOUTHEAST = 8,
	NORTH = 3,
	SOUTH = 12,
	EAST  = 9,
	WEST  = 6,
	ALL   = 15,
})

local state_table: { [number]: Active_Widget } = {}
local state_stack: { Active_Widget } = {}

local active_widget: Active_Widget? = nil
local active_widget_is_grabbing = false

local mouse_x = 0
local mouse_y = 0
local mouse_delta_x = 0
local mouse_delta_y = 0
local mouse_button_left_state  = Key_State.NONE
local mouse_button_right_state = Key_State.NONE
local shift_key_state          = Key_State.NONE
local some_widget_received_left_mouse_button = false

local current_getrect_frame = 0
local current_time = 0
local last_current_time = math.huge
local current_dt = 0

local render_target_width  = 1
local render_target_height = 1
local root_screen_gui: ScreenGui? = nil

local scissor_stack: { Rect } = {}

type Popup_Info = {
	proc: (any) -> (),
	data: any,
	z: number,
	serial: number,
}
local popups: { Popup_Info } = {}
local drawing_popups = false

local subwindows: { Active_Widget } = {}

type Widget_Factory = (hash: number) -> Active_Widget
local widget_factories: { [string]: Widget_Factory } = {}

local disable_the_duplicate_widget_error = false

local prev_left_down  = false
local prev_right_down = false
local prev_shift_down = false

local left_held  = false
local right_held = false

local TEMPLATES_FOLDER_NAME = "ImRect_Templates"
local templates_root: Folder? = nil

type Parent_Frame = {
	inst: Instance,
	x: number,
	y: number,
}
local parent_stack: { Parent_Frame } = {}

local WIDGET_ERROR_MESSAGE = [[
Error: A widget was drawn, more than once during a frame,
from the same point in the source code. This is not legal.
The most common ways for this to happen are to draw a widget
(for example a button) inside a 'for' loop
or inside a wrapper function.
Because ImRect identifies widgets by the location
where they are drawn (in order to make it easy
to write simple code that draws complex UIs
without having to instantiate and remember a bunch of objects),
in these cases these look like the same widget to ImRect,
even though you mean them to be different ones.

If you are drawing inside a 'for' loop, the simplest fix
is to pass the 'identifier' argument when drawing the widget,
and assign it to it_index or some other unique integer
inside the loop. If drawing inside a wrapper function,
you can pass the caller_location of your wrapper function
to the 'loc' argument in widget drawing.
]]

local KNUTH_GR_32 = 2654435769
local MOD53       = 2 ^ 53

local function djb2_hash(s: string): number
	local h = 5381
	for i = 1, #s do
		h = (h * 33 + string.byte(s, i)) % MOD53
	end
	return h
end

local function knuth_hash(n: number): number
	return (n * KNUTH_GR_32) % MOD53
end

local function combine_hashes(a: number, b: number): number
	return (a * KNUTH_GR_32 + b) % MOD53
end

local function get_hash_explicit(source: string, line: number, identifier: number): number
	local name_hash = djb2_hash(source)
	local line_hash = knuth_hash(line)
	local id_hash   = knuth_hash(identifier)
	return combine_hashes(name_hash, combine_hashes(line_hash, id_hash))
end

local function get_caller_location(level: number?): Source_Location
	local lvl = (level or 2) + 1
	local source: any, line: any = debug.info(lvl, "sl")
	return { source = source or "?", line = line or 0 }
end

local function get_hash(loc: Source_Location, identifier: number): number
	return get_hash_explicit(loc.source, loc.line, identifier)
end

local function get_rect(x: number, y: number, w: number, h: number): Rect
	return { x = x, y = y, w = w, h = h }
end

local function copy_rect(r: Rect): Rect
	return { x = r.x, y = r.y, w = r.w, h = r.h }
end

local function expand(rect: Rect, amount: number): Rect
	return {
		x = rect.x - amount,
		y = rect.y - amount,
		w = rect.w + 2 * amount,
		h = rect.h + 2 * amount,
	}
end

local function expand_x(rect: Rect, amount: number): Rect
	return { x = rect.x - amount, y = rect.y, w = rect.w + 2 * amount, h = rect.h }
end

local function expand_y(rect: Rect, amount: number): Rect
	return { x = rect.x, y = rect.y - amount, w = rect.w, h = rect.h + 2 * amount }
end

local function shrink(rect: Rect, amount: number): Rect
	return expand(rect, -amount)
end

local function shrink_x(rect: Rect, amount: number): Rect
	return expand_x(rect, -amount)
end

local function shrink_y(rect: Rect, amount: number): Rect
	return expand_y(rect, -amount)
end

local function cut_left(rect: Rect, amount: number, margin: number?): (Rect, Rect)
	local m = (margin or 0) * 0.5
	local left = { x = rect.x, y = rect.y, w = amount - m, h = rect.h }
	local remainder = {
		x = rect.x + amount + m,
		y = rect.y,
		w = rect.w - amount - m,
		h = rect.h,
	}
	return left, remainder
end

local function cut_right(rect: Rect, amount: number, margin: number?): (Rect, Rect)
	local m = (margin or 0) * 0.5
	local remainder = {
		x = rect.x,
		y = rect.y,
		w = rect.w - amount - m,
		h = rect.h,
	}
	local right = {
		x = remainder.x + remainder.w + (margin or 0),
		y = rect.y,
		w = amount - m,
		h = rect.h,
	}
	return right, remainder
end

local function cut_top(rect: Rect, amount: number, margin: number?): (Rect, Rect)
	local m = (margin or 0) * 0.5
	local top = { x = rect.x, y = rect.y, w = rect.w, h = amount - m }
	local remainder = {
		x = rect.x,
		y = rect.y + amount + m,
		w = rect.w,
		h = rect.h - amount - m,
	}
	return top, remainder
end

local function cut_bottom(rect: Rect, amount: number, margin: number?): (Rect, Rect)
	local m = (margin or 0) * 0.5
	local remainder = {
		x = rect.x,
		y = rect.y,
		w = rect.w,
		h = rect.h - amount - m,
	}
	local bottom = {
		x = rect.x,
		y = remainder.y + remainder.h + (margin or 0),
		w = rect.w,
		h = amount - m,
	}
	return bottom, remainder
end

local function is_inside(x: number, y: number, r: Rect): boolean
	return x >= r.x and x <= r.x + r.w and y >= r.y and y <= r.y + r.h
end

local function intersect(a: Rect, b: Rect): Rect
	local x = math.max(a.x, b.x)
	local y = math.max(a.y, b.y)
	local w = math.max(math.min(a.x + a.w, b.x + b.w) - x, 0)
	local h = math.max(math.min(a.y + a.h, b.y + b.h) - y, 0)
	return { x = x, y = y, w = w, h = h }
end

local function bound(a: Rect, b: Rect): Rect
	local x  = math.min(a.x, b.x)
	local y  = math.min(a.y, b.y)
	local x1 = math.max(a.x + a.w, b.x + b.w)
	local y1 = math.max(a.y + a.h, b.y + b.h)
	return { x = x, y = y, w = x1 - x, h = y1 - y }
end

local function is_visible_in_scissor(rect: Rect): boolean
	local top = scissor_stack[#scissor_stack]
	if top == nil then return true end
	local a_x0, a_x1 = top.x, top.x + top.w
	local a_y0, a_y1 = top.y, top.y + top.h
	local b_x0, b_x1 = rect.x, rect.x + rect.w
	local b_y0, b_y1 = rect.y, rect.y + rect.h
	return not (a_x0 > b_x1 or a_x1 < b_x0 or a_y0 > b_y1 or a_y1 < b_y0)
end

local function is_point_visible_in_scissor(x: number, y: number): boolean
	local top = scissor_stack[#scissor_stack]
	if top == nil then return true end
	return x >= top.x and x <= top.x + top.w and y >= top.y and y <= top.y + top.h
end

local function lerp(a: number, b: number, t: number): number
	return a + (b - a) * t
end

local function lerp_color(a: Color, b: Color, t: number): Color
	return {
		r = a.r + (b.r - a.r) * t,
		g = a.g + (b.g - a.g) * t,
		b = a.b + (b.b - a.b) * t,
		a = a.a + (b.a - a.a) * t,
	}
end

local function lerp_color_into(out: Color, b: Color, t: number)
	out.r += (b.r - out.r) * t
	out.g += (b.g - out.g) * t
	out.b += (b.b - out.b) * t
	out.a += (b.a - out.a) * t
end

local function copy_color_into(out: Color, src: Color)
	out.r = src.r
	out.g = src.g
	out.b = src.b
	out.a = src.a
end

local function color(r: number, g: number, b: number, a: number?): Color
	return { r = r, g = g, b = b, a = a or 1 }
end

local function to_color3(c: Color): Color3
	return Color3.new(c.r, c.g, c.b)
end

local function to_transparency(c: Color): number
	return 1 - c.a
end

local function rgb_to_hsv(r: number, g: number, b: number): (number, number, number)
	local mx = math.max(r, g, b)
	local mn = math.min(r, g, b)
	local d = mx - mn
	local h = 0
	if d > 0 then
		if mx == r then
			h = ((g - b) / d) % 6
		elseif mx == g then
			h = (b - r) / d + 2
		else
			h = (r - g) / d + 4
		end
		h = h / 6
		if h < 0 then h = h + 1 end
	end
	local s = if mx == 0 then 0 else d / mx
	return h, s, mx
end

local function hsv_to_rgb(h: number, s: number, v: number): (number, number, number)
	if s == 0 then return v, v, v end
	local hh = (h % 1) * 6
	local i = math.floor(hh)
	local f = hh - i
	local p = v * (1 - s)
	local q = v * (1 - s * f)
	local t = v * (1 - s * (1 - f))
	if i == 0 then return v, t, p
	elseif i == 1 then return q, v, p
	elseif i == 2 then return p, v, t
	elseif i == 3 then return p, q, v
	elseif i == 4 then return t, p, v
	else return v, p, q end
end

local function darken_color(c: Color, t: number): Color
	return { r = c.r * (1 - t), g = c.g * (1 - t), b = c.b * (1 - t), a = c.a }
end

local function whiten_color(c: Color, t: number): Color
	local h, s, v = rgb_to_hsv(c.r, c.g, c.b)
	s = math.clamp(s - t, 0, 1)
	v = math.clamp(v + t, 0, 1)
	local r, g, b = hsv_to_rgb(h, s, v)
	return { r = r, g = g, b = b, a = c.a }
end

local function brighten_color(c: Color, amount: number): Color
	local h, s, v = rgb_to_hsv(c.r, c.g, c.b)
	v = math.clamp(v + amount, 0, 1)
	local r, g, b = hsv_to_rgb(h, s, v)
	return { r = r, g = g, b = b, a = c.a }
end

local function move_toward(a: number, b: number, amount_increasing: number, amount_decreasing: number?): number
	local dec = amount_decreasing or amount_increasing
	if a > b then
		a -= dec
		if a < b then a = b end
	else
		a += amount_increasing
		if a > b then a = b end
	end
	return a
end

local function animate(f: number, condition: boolean, dt: number, up_rate: number, down_rate: number): number
	if condition then
		return move_toward(f, 1, dt * up_rate)
	else
		return move_toward(f, 0, dt * down_rate)
	end
end

local function register_widget_kind(kind: string, factory: Widget_Factory)
	widget_factories[kind] = factory
end

local function start_using_state(widget: Active_Widget)
	widget.exists_on_occluder = nil
	if widget.last_getrect_frame == current_getrect_frame
		and not drawing_popups
		and not disable_the_duplicate_widget_error
	then
		warn(WIDGET_ERROR_MESSAGE)
	end

	if widget.last_update_time ~= 0 then
		widget.cosmetic_dt = current_time - widget.last_update_time
	else
		widget.cosmetic_dt = current_dt
	end
	widget.last_update_time = current_time
	widget.last_getrect_frame = current_getrect_frame

	table.insert(state_stack, widget)
	widget.is_on_state_stack = true
end

local function stop_using_state(widget: Active_Widget)
	local old = table.remove(state_stack)
	widget.is_on_state_stack = false
	if old ~= widget then
		warn("ImRect: stop_using_state mismatch")
	end
end

local function find_or_create_state(
	kind: string,
	hash: number,
	start_using: boolean?
): (Active_Widget, boolean)
	local should_start = start_using ~= false

	local existing = state_table[hash]
	if existing and existing.widget_type == kind then
		if should_start then start_using_state(existing) end
		return existing, false
	end

	local factory = widget_factories[kind]
	if factory == nil then
		error(string.format("ImRect: no widget factory registered for kind '%s'", kind))
	end
	local state = factory(hash)
	state.widget_type = kind
	state.hash = hash
	state.template_kind = kind
	state.last_getrect_frame = -1
	state.last_update_time = 0
	state.cosmetic_dt = 0
	state.is_on_state_stack = false

	state_table[hash] = state
	if should_start then start_using_state(state) end
	return state, true
end

local function deactivate(widget: Active_Widget)
	if widget.deactivate_proc then
		widget.deactivate_proc(widget)
	end
end

local function active_widget_deactivate_all(except: Active_Widget?)
	if active_widget and active_widget ~= except then
		for _, w in state_stack do
			if w == active_widget then return end
		end
		deactivate(active_widget)
		active_widget = nil
	end
end

local function active_widget_add(widget: Active_Widget, is_grabbing: boolean?)
	if active_widget ~= widget then
		active_widget_deactivate_all(widget)
		active_widget = widget
	end
	active_widget_is_grabbing = is_grabbing == true
end

local function active_widget_remove(widget: Active_Widget)
	if widget == active_widget then
		deactivate(widget)
		active_widget = nil
	end
end

local function push_scissor(rect: Rect)
	local r = rect
	local top = scissor_stack[#scissor_stack]
	if top then r = intersect(top, rect) end
	table.insert(scissor_stack, r)
end

local function pop_scissor()
	table.remove(scissor_stack)
end

local function get_status_flags(r: Rect, ignore: number?): number
	local status = 0
	local ig = ignore or 0

	if bit32.band(ig, Status_Flags_Ignore.SCISSOR) == 0 and not is_point_visible_in_scissor(mouse_x, mouse_y) then
		return status
	end

	if active_widget and active_widget_is_grabbing then
		return status
	end

	if is_inside(mouse_x, mouse_y, r) then
		status = bit32.bor(status, Status_Flags.OVER)
		if bit32.band(ig, Status_Flags_Ignore.LEFT_CLICK) == 0
			and bit32.band(mouse_button_left_state, Key_State.START) ~= 0
		then
			status = bit32.bor(status, Status_Flags.PRESSED)
			some_widget_received_left_mouse_button = true
		end
	end

	if left_held then
		status = bit32.bor(status, Status_Flags.DOWN)
	end

	return status
end

local function add_popup(proc: (any) -> (), data: any, z: number)
	popups[#popups + 1] = {
		proc   = proc,
		data   = data,
		z      = z,
		serial = #popups + 1,
	}
end

local function add_subwindow_to_popup_list(state: Active_Widget)
	table.insert(subwindows, state)
end

local function popup_compare(a: Popup_Info, b: Popup_Info): boolean
	if a.z == b.z then return a.serial < b.serial end
	return a.z < b.z
end

local function apply_xy_to_instance(instance: GuiObject, x: number, y: number, w: number, h: number)
	local top = parent_stack[#parent_stack]
	local desired_parent: Instance
	local local_x: number
	local local_y: number
	if top then
		desired_parent = top.inst
		local_x = x - top.x
		local_y = y - top.y
	else
		desired_parent = root_screen_gui :: Instance
		local_x = x
		local_y = y
	end
	if instance.Parent ~= desired_parent then
		instance.Parent = desired_parent
	end
	local new_pos = UDim2.fromOffset(local_x, local_y)
	local new_size = UDim2.fromOffset(w, h)
	if instance.Position ~= new_pos then instance.Position = new_pos end
	if instance.Size ~= new_size then instance.Size = new_size end
end

local function apply_rect_to_instance(instance: GuiObject, r: Rect)
	apply_xy_to_instance(instance, r.x, r.y, r.w, r.h)
end

local function copy_rect_into(dest: Rect, src: Rect)
	dest.x = src.x
	dest.y = src.y
	dest.w = src.w
	dest.h = src.h
end

local function push_parent(inst: Instance, x: number, y: number)
	table.insert(parent_stack, { inst = inst, x = x, y = y })
end

local function pop_parent()
	table.remove(parent_stack)
end

local function compute_key_state(prev_down: boolean, now_down: boolean): number
	local s = 0
	if now_down then s = bit32.bor(s, Key_State.DOWN) end
	if now_down and not prev_down then s = bit32.bor(s, Key_State.START) end
	if (not now_down) and prev_down then s = bit32.bor(s, Key_State.END) end
	return s
end

local function get_or_create_templates_root(): Folder
	if templates_root ~= nil then return templates_root end
	local existing = ReplicatedStorage:FindFirstChild(TEMPLATES_FOLDER_NAME)
	if existing and existing:IsA("Folder") then
		templates_root = existing
		return existing
	end
	local folder = Instance.new("Folder")
	folder.Name = TEMPLATES_FOLDER_NAME
	folder.Parent = ReplicatedStorage
	templates_root = folder
	return folder
end

local function set_root_screen_gui(gui: ScreenGui)
	root_screen_gui = gui
end

local function get_root_screen_gui(): ScreenGui
	assert(root_screen_gui ~= nil, "ImRect: set_root_screen_gui must be called before drawing widgets.")
	return root_screen_gui :: ScreenGui
end

local initialized = false

local function ui_init(opts: { gui: ScreenGui }?)
	if initialized then return end
	initialized = true
	if opts and opts.gui then set_root_screen_gui(opts.gui) end
	get_or_create_templates_root()
end

local function sample_mouse()
	local mp = UserInputService:GetMouseLocation()
	local rb_x = mp.X
	local rb_y = mp.Y

	mouse_delta_x = rb_x - mouse_x
	mouse_delta_y = rb_y - mouse_y
	mouse_x = rb_x
	mouse_y = rb_y

	local lh = UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton1)
	local rh = UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton2)
	local sh = UserInputService:IsKeyDown(Enum.KeyCode.LeftShift)
		or UserInputService:IsKeyDown(Enum.KeyCode.RightShift)

	mouse_button_left_state  = compute_key_state(prev_left_down,  lh)
	mouse_button_right_state = compute_key_state(prev_right_down, rh)
	shift_key_state          = compute_key_state(prev_shift_down, sh)
	left_held                = lh
	right_held               = rh
	prev_left_down           = lh
	prev_right_down          = rh
	prev_shift_down          = sh
end

local function ui_per_frame_update(width: number, height: number, _current_time: number): (boolean, boolean)
	assert(#state_stack == 0, "ImRect: state_stack must be empty at frame start.")

	if active_widget and active_widget.last_getrect_frame < current_getrect_frame then
		active_widget_deactivate_all()
	end

	current_getrect_frame += 1
	some_widget_received_left_mouse_button = false

	if last_current_time == math.huge then
		current_dt = 0
	else
		current_dt = _current_time - last_current_time
	end
	last_current_time = current_time
	current_time = _current_time

	render_target_width  = math.max(width, 1)
	render_target_height = math.max(height, 1)

	table.clear(popups)

	sample_mouse()

	return false, active_widget ~= nil
end

local function draw_popups()
	table.sort(popups, popup_compare)

	for _, sub in subwindows do
		if sub.wants_draw then
			local proc = sub.wants_draw_proc
			if proc then (proc :: (Active_Widget) -> ())(sub) end
			sub.wants_draw = false
		end
	end

	drawing_popups = true
	for _, p in popups do
		p.proc(p.data)
	end
	drawing_popups = false

	if bit32.band(mouse_button_left_state, Key_State.START) ~= 0
		and not some_widget_received_left_mouse_button
	then
		if not (active_widget and active_widget_is_grabbing) then
			active_widget_deactivate_all()
		end
	end

	local frame = current_getrect_frame
	for _, st in state_table do
		if st.last_getrect_frame < frame - 1 then
			local inst = st.instance
			if inst then inst.Visible = false end
		end
	end
end

local ImRect = {
	Status_Flags        = Status_Flags,
	Status_Flags_Ignore = Status_Flags_Ignore,
	Key_State           = Key_State,
	Text_Alignment      = Text_Alignment,
	Rounding_Flags      = Rounding_Flags,

	get_hash            = get_hash,
	get_hash_explicit   = get_hash_explicit,
	get_caller_location = get_caller_location,

	get_rect    = get_rect,
	copy_rect   = copy_rect,
	expand      = expand,
	expand_x    = expand_x,
	expand_y    = expand_y,
	shrink      = shrink,
	shrink_x    = shrink_x,
	shrink_y    = shrink_y,
	cut_left    = cut_left,
	cut_right   = cut_right,
	cut_top     = cut_top,
	cut_bottom  = cut_bottom,
	is_inside   = is_inside,
	intersect   = intersect,
	bound       = bound,
	is_visible_in_scissor       = is_visible_in_scissor,
	is_point_visible_in_scissor = is_point_visible_in_scissor,

	color           = color,
	lerp_color      = lerp_color,
	lerp_color_into = lerp_color_into,
	copy_color_into = copy_color_into,
	to_color3       = to_color3,
	to_transparency = to_transparency,
	rgb_to_hsv      = rgb_to_hsv,
	hsv_to_rgb      = hsv_to_rgb,
	darken_color    = darken_color,
	whiten_color    = whiten_color,
	brighten_color  = brighten_color,
	lerp            = lerp,

	move_toward = move_toward,
	animate     = animate,

	register_widget_kind = register_widget_kind,
	find_or_create_state = find_or_create_state,
	start_using_state    = start_using_state,
	stop_using_state     = stop_using_state,

	active_widget_add            = active_widget_add,
	active_widget_remove         = active_widget_remove,
	active_widget_deactivate_all = active_widget_deactivate_all,

	push_scissor = push_scissor,
	pop_scissor  = pop_scissor,

	get_status_flags = get_status_flags,

	add_popup                   = add_popup,
	add_subwindow_to_popup_list = add_subwindow_to_popup_list,

	apply_rect_to_instance = apply_rect_to_instance,
	apply_xy_to_instance   = apply_xy_to_instance,
	copy_rect_into         = copy_rect_into,
	push_parent            = push_parent,
	pop_parent             = pop_parent,

	get_or_create_templates_root = get_or_create_templates_root,
	set_root_screen_gui          = set_root_screen_gui,
	get_root_screen_gui          = get_root_screen_gui,

	get_mouse_x           = function() return mouse_x end,
	get_mouse_y           = function() return mouse_y end,
	get_mouse_delta_x     = function() return mouse_delta_x end,
	get_mouse_delta_y     = function() return mouse_delta_y end,
	get_left_state        = function() return mouse_button_left_state end,
	get_right_state       = function() return mouse_button_right_state end,
	get_shift_state       = function() return shift_key_state end,
	get_left_held         = function() return left_held end,
	get_right_held        = function() return right_held end,
	get_current_dt        = function() return current_dt end,
	get_current_time      = function() return current_time end,
	get_current_frame     = function() return current_getrect_frame end,
	get_target_width      = function() return render_target_width end,
	get_target_height     = function() return render_target_height end,
	get_active_widget     = function() return active_widget end,
	get_disable_dup_error = function() return disable_the_duplicate_widget_error end,
	set_disable_dup_error = function(v: boolean) disable_the_duplicate_widget_error = v end,

	ui_init             = ui_init,
	ui_per_frame_update = ui_per_frame_update,
	draw_popups         = draw_popups,
}

return ImRect
