--!native
--!optimize 2
--!strict

local ImRect    = require("../module")
local templates = require("../templates")
local themes    = require("../themes")


type Active_Widget    = ImRect.Active_Widget
type Rect             = ImRect.Rect
type Text_Input_Theme = themes.Text_Input_Theme

export type Text_Input_Actions = number

local Text_Input_Action = table.freeze({
	NONE     = 0,
	ENTERED  = 1,
	ESCAPED  = 2,
	MODIFIED = 4,
})

export type Auto_Complete_Proc = (input: string, data: any) -> ({ string }, number)
export type Auto_Complete = {
	proc: Auto_Complete_Proc,
	data: any,
}

export type Text_Input_State = Active_Widget & {
	rect: Rect,
	text: string,
	last_text: string,
	active: boolean,
	status_flags: number,
	connections: { RBXScriptConnection },
	suggestion_inst: Frame?,
}

local function make_text_input_state(_hash: number): Active_Widget
	local s: any = {
		rect = { x = 0, y = 0, w = 0, h = 0 },
		text = "",
		last_text = "",
		active = false,
		status_flags = 0,
		connections = {},
		suggestion_inst = nil,
	}
	return s
end

ImRect.register_widget_kind("TextInput", make_text_input_state)

local apply_rect_to_instance = ImRect.apply_rect_to_instance
local to_color3 = ImRect.to_color3

local function ensure_connections(state: Text_Input_State)
	if #state.connections > 0 then return end
	local f = state.instance :: Frame
	local box = f:FindFirstChild("TextBox") :: TextBox

	state.connections[#state.connections + 1] = box.Focused:Connect(function()
		state.active = true
		state.last_text = box.Text
	end)

	state.connections[#state.connections + 1] = box.FocusLost:Connect(function(enter_pressed: boolean)
		state.active = false
		if enter_pressed then
			state.text = box.Text
		else
			box.Text = state.last_text
			state.text = state.last_text
		end
	end)

	state.connections[#state.connections + 1] = box:GetPropertyChangedSignal("Text"):Connect(function()
		state.text = box.Text
	end)
end

local function apply_visual(state: Text_Input_State, theme: Text_Input_Theme, current: string)
	local f = state.instance :: Frame
	apply_rect_to_instance(f, state.rect)

	local box = f:FindFirstChild("TextBox") :: TextBox

	local hovered = bit32.band(state.status_flags, ImRect.Status_Flags.OVER) ~= 0
	local surface = if state.active then theme.surface_color_down
		elseif hovered then theme.surface_color_over
		else theme.surface_color

	f.BackgroundColor3 = to_color3(surface)
	f.BackgroundTransparency = 1 - surface.a

	local stroke = f:FindFirstChildOfClass("UIStroke")
	if stroke then
		local frame = if state.active then theme.frame_color_down
			elseif hovered then theme.frame_color_over
			else theme.frame_color
		stroke.Color = to_color3(frame)
		stroke.Thickness = math.max(theme.rectangle_shape.frame_thickness * state.rect.h, 0)
	end

	local corner = f:FindFirstChildOfClass("UICorner")
	if corner then
		local r = theme.rectangle_shape.roundedness * math.min(state.rect.w, state.rect.h)
		corner.CornerRadius = UDim.new(0, math.max(r, 0))
	end

	box.TextColor3 = to_color3(theme.text_color)
	box.TextSize   = math.max(state.rect.h * 0.55, 10)
	-- TODO(marcus): Selection should use Robloxs UIStroke instance
		-- to_color3(theme.selection_color)
	if theme.label_theme.alignment == ImRect.Text_Alignment.Left then
		box.TextXAlignment = Enum.TextXAlignment.Left
	elseif theme.label_theme.alignment == ImRect.Text_Alignment.Right then
		box.TextXAlignment = Enum.TextXAlignment.Right
	else
		box.TextXAlignment = Enum.TextXAlignment.Center
	end

	if not state.active and box.Text ~= current then
		box.Text = current
	end
end

local function text_input(
	r: Rect,
	current_text: string,
	theme: Text_Input_Theme?,
	identifier: number?,
	loc: ImRect.Source_Location?,
	auto_complete: Auto_Complete?
): (Text_Input_Actions, string, Text_Input_State)
	local th = theme or themes.get_default_theme().text_input_theme
	local idr = identifier or 0
	local location = loc or ImRect.get_caller_location(2)
	local hash = ImRect.get_hash(location, idr)

	local raw_state, _ = ImRect.find_or_create_state("TextInput", hash)
	local state = raw_state :: Text_Input_State

	if state.instance == nil then
		state.instance = templates.acquire("TextInput", ImRect.get_root_screen_gui())
		ensure_connections(state)
	end

	ImRect.copy_rect_into(state.rect, r)
	state.status_flags = ImRect.get_status_flags(r)

	if not state.active then
		state.text = current_text
		state.last_text = current_text
	end

	apply_visual(state, th, current_text)

	local actions = Text_Input_Action.NONE
	if state.text ~= current_text and not state.active then
		actions = bit32.bor(actions, Text_Input_Action.MODIFIED)
	end

	local box = (state.instance :: Frame):FindFirstChild("TextBox") :: TextBox
	if box.Text ~= state.text and box:IsFocused() then
		state.text = box.Text
	end

	if auto_complete and state.active and state.text ~= "" then
		local results, _longest = auto_complete.proc(state.text, auto_complete.data)
		if results and #results > 0 then
			actions = bit32.bor(actions, Text_Input_Action.MODIFIED)
		end
	end

	ImRect.stop_using_state(state)
	return actions, state.text, state
end

return {
	text_input = text_input,
	Text_Input_Action = Text_Input_Action,
}
