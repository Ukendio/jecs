--!native
--!optimize 2
--!strict

local UserInputService = game:GetService("UserInputService")

local ImRect    = require("../module")
local templates = require("../templates")
local themes    = require("../themes")


type Active_Widget    = ImRect.Active_Widget
type Rect             = ImRect.Rect
type Subwindow_Theme  = themes.Subwindow_Theme

export type Subwindow_Info = {
	rect: Rect,
	open: boolean,
	wants_a_raise: boolean,
	title_text: string,
	draw: ((state: Subwindow_State, rect: Rect, data: any) -> ())?,
	fixed_aspect_ratio: number,
	snap_to_size: { x: number, y: number },
	[any]: any,
}

export type Subwindow_State = Active_Widget & {
	info: Subwindow_Info,
	theme: Subwindow_Theme,
	dragging: boolean,
	resizing: boolean,
	drag_offset_x: number,
	drag_offset_y: number,
	close_pressed: boolean,
	close_conn: RBXScriptConnection?,
	close_attached: TextButton?,
	wants_draw_proc: ((Active_Widget) -> ())?,
	body_rect_scratch: Rect,
	-- last mouse sample used for delta-based drag/resize tracking. We use the
	-- raw `UserInputService:GetMouseLocation()` here because deltas are
	-- inset-invariant, sidestepping the IgnoreGuiInset coord mapping problem.
	last_mouse_x: number,
	last_mouse_y: number,
}

local function make_subwindow_state(_hash: number): Active_Widget
	local s: any = {
		info = nil,
		theme = nil,
		dragging = false,
		resizing = false,
		drag_offset_x = 0,
		drag_offset_y = 0,
		close_pressed = false,
		close_conn = nil,
		close_attached = nil,
		wants_draw_proc = nil,
		body_rect_scratch = { x = 0, y = 0, w = 0, h = 0 },
		last_mouse_x = 0,
		last_mouse_y = 0,
	}
	return s
end

ImRect.register_widget_kind("Subwindow", make_subwindow_state)

local apply_rect_to_instance = ImRect.apply_rect_to_instance
local to_color3 = ImRect.to_color3

local function subwindow_info(rect: Rect, title: string,
	draw_proc: ((Subwindow_State, Rect, any) -> ())?,
	fixed_aspect_ratio: number?): Subwindow_Info
	return {
		rect = rect,
		open = true,
		wants_a_raise = false,
		title_text = title,
		draw = draw_proc,
		fixed_aspect_ratio = fixed_aspect_ratio or 0,
		snap_to_size = { x = 0, y = 0 },
	}
end

local function paint(state: Subwindow_State)
	local info = state.info
	local th = state.theme
	local f = state.instance :: Frame
	apply_rect_to_instance(f, info.rect)
	f.BackgroundColor3 = to_color3(th.region_background.color)
	f.BackgroundTransparency = 1 - th.region_background.color.a

	local stroke = f:FindFirstChildOfClass("UIStroke")
	if stroke then
		stroke.Color = to_color3(th.region_background.frame_color)
	end

	local title_bar = f:FindFirstChild("TitleBar") :: Frame
	title_bar.BackgroundColor3 = to_color3(th.title_bar.surface_color)
	local title_text = title_bar:FindFirstChild("TitleText") :: TextLabel
	title_text.Text = info.title_text
	title_text.TextColor3 = to_color3(th.title_bar.text_color)

	local close_btn = title_bar:FindFirstChild("CloseButton") :: TextButton
	close_btn.BackgroundColor3 = to_color3(th.close_button.surface_color)
	close_btn.TextColor3 = to_color3(th.close_button.text_color)

	local resize = f:FindFirstChild("ResizeHandle") :: Frame
	resize.BackgroundColor3 = to_color3(th.resize_corner_color)
end

local function add_subwindow(
	info: Subwindow_Info,
	theme: Subwindow_Theme?,
	identifier: number?,
	loc: ImRect.Source_Location?,
	_z: number?
): Subwindow_State
	local th = theme or themes.get_default_theme().subwindow_theme
	local idr = identifier or 0
	local location = loc or ImRect.get_caller_location(2)
	local hash = ImRect.get_hash(location, idr)

	local raw_state, created = ImRect.find_or_create_state("Subwindow", hash, false)
	local state = raw_state :: Subwindow_State

	state.theme = th
	state.info = info

	if state.instance == nil then
		state.instance = templates.acquire("Subwindow", ImRect.get_root_screen_gui())
	end

	if created then
		ImRect.add_subwindow_to_popup_list(state)
	end

	state.wants_draw = true

	state.wants_draw_proc = function(w: Active_Widget)
		local s = w :: Subwindow_State
		ImRect.start_using_state(s)
		paint(s)

		local f = s.instance :: Frame
		local title_bar = f:FindFirstChild("TitleBar") :: TextButton
		local resize_btn = f:FindFirstChild("ResizeHandle") :: TextButton
		local close_btn = title_bar:FindFirstChild("CloseButton") :: TextButton

		-- Wire the close button to flip `open` off. The button's `Activated`
		-- event already handles mouse hit-testing natively, so we don't need
		-- to fight the inset math. Track the connection so we don't add a new
		-- one every frame.
		if s.close_attached ~= close_btn then
			if s.close_conn then s.close_conn:Disconnect() end
			s.close_attached = close_btn
			s.close_conn = close_btn.Activated:Connect(function()
				s.info.open = false
			end)
		end

		-- Mouse delta is inset-invariant: regardless of how Roblox maps
		-- `GetMouseLocation` to canvas coords, the *difference* between two
		-- samples in the same coordinate system is identical to the delta in
		-- any other. Use that for drag/resize tracking.
		local mp = UserInputService:GetMouseLocation()
		local dx = mp.X - s.last_mouse_x
		local dy = mp.Y - s.last_mouse_y
		s.last_mouse_x = mp.X
		s.last_mouse_y = mp.Y

		local title_pressed  = title_bar.GuiState  == Enum.GuiState.Press
		local resize_pressed = resize_btn.GuiState == Enum.GuiState.Press

		-- Begin drag/resize when the engine reports a Press state on the
		-- respective control. We use `GuiState` rather than a manual
		-- left-just-clicked check because GuiState is computed natively by
		-- Roblox and is inset-aware.
		if not s.dragging and not s.resizing then
			if resize_pressed then
				s.resizing = true
				ImRect.active_widget_add(s, true)
				-- Reset delta accumulator: dx/dy this frame includes mouse
				-- motion that happened *before* the press, which we don't
				-- want to apply.
				dx, dy = 0, 0
			elseif title_pressed then
				s.dragging = true
				ImRect.active_widget_add(s, true)
				dx, dy = 0, 0
			end
		end

		-- End drag/resize when neither control is pressed any longer.
		if (s.dragging and not title_pressed) or (s.resizing and not resize_pressed) then
			s.dragging = false
			s.resizing = false
			ImRect.active_widget_remove(s)
		end

		if s.dragging then
			s.info.rect.x += dx
			s.info.rect.y += dy
		elseif s.resizing then
			local new_w = math.max(80, s.info.rect.w + dx)
			local new_h = math.max(50, s.info.rect.h + dy)
			if s.info.fixed_aspect_ratio > 0 then
				new_h = new_w / s.info.fixed_aspect_ratio
			end
			s.info.rect.w = new_w
			s.info.rect.h = new_h
		end

		paint(s)

		local body = f:FindFirstChild("Body") :: Frame
		local body_rect_global = s.body_rect_scratch
		body_rect_global.x = s.info.rect.x
		body_rect_global.y = s.info.rect.y + 28
		body_rect_global.w = s.info.rect.w
		body_rect_global.h = s.info.rect.h - 28

		if s.info.draw then
			ImRect.push_scissor(body_rect_global)
			ImRect.push_parent(body, body_rect_global.x, body_rect_global.y)
			;(s.info.draw :: any)(s, body_rect_global, nil)
			ImRect.pop_parent()
			ImRect.pop_scissor()
		end

		ImRect.stop_using_state(s)
	end

	return state
end

return {
	add_subwindow  = add_subwindow,
	subwindow_info = subwindow_info,
}
