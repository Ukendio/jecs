local ImRect          = require("../ImRect/module")
local themes          = require("../ImRect/themes")
local button_widget   = require("../ImRect/widgets/button")
local label_widget    = require("../ImRect/widgets/label")
local dropdown_widget = require("../ImRect/widgets/dropdown")

local Treemap = require("./treemap")
local Capture = require("./capture")


type Rect      = ImRect.Rect
type Tree_Node = Capture.Tree_Node

local current_tree: Tree_Node? = nil
local zoom_path = ""
local hover_node: Tree_Node? = nil
local hover_rect: Rect = { x = 0, y = 0, w = 0, h = 0 }
local pinned_node: Tree_Node? = nil
local last_tree_signature = ""

local VIEW_MODE_CHOICES = { "Treemap", "Rows" }
local BORDERS_CHOICES   = { "None", "Modules and Files", "All Levels" }
local METRIC_CHOICES    = { "Bytes", "Path Hash", "Depth" }
local PRIMARY_SORT_CHOICES   = { "Module", "Size", "Name" }
local SECONDARY_SORT_CHOICES = { "Size", "Name" }
local BAR_HEIGHT_CHOICES     = { "Log", "Linear" }
local TAB_CHOICES       = { "Settings", "Info", "Graphs", "Allocs" }

local view_mode_ref     = { value = 1 }
local borders_ref       = { value = 2 }
local metric_ref        = { value = 1 }
local primary_sort_ref  = { value = 1 }
local secondary_sort_ref= { value = 1 }
local bar_height_ref    = { value = 1 }
local include_modules   = false
local min_size          = 10
local selected_tab      = 3

local on_recapture: (() -> ())? = nil

type Tile = {
	value: number,
	rect: Rect?,
	node: Tree_Node,
}
local scratch_per_depth: { { Tile } } = {}

local function scratch_for_depth(d: number): { Tile }
	local s = scratch_per_depth[d]
	if not s then s = {}; scratch_per_depth[d] = s end
	table.clear(s)
	return s
end

local tile_theme: themes.Button_Theme = nil :: any
local breadcrumb_theme: themes.Button_Theme = nil :: any
local label_left: themes.Label_Theme = nil :: any
local label_right: themes.Label_Theme = nil :: any
local label_tooltip: themes.Label_Theme = nil :: any
local label_tile_name: themes.Label_Theme = nil :: any
local label_tile_size: themes.Label_Theme = nil :: any
local themes_initted = false

local next_widget_id = 0

local function format_bytes(n: number): string
	if n < 1024 then return string.format("%d B", n) end
	if n < 1024 * 1024 then return string.format("%.1f KB", n / 1024) end
	if n < 1024 * 1024 * 1024 then return string.format("%.2f MB", n / (1024 * 1024)) end
	return string.format("%.2f GB", n / (1024 * 1024 * 1024))
end

local function fnv1a(s: string): number
	local h = 2166136261
	for i = 1, #s do
		h = bit32.bxor(h, string.byte(s, i))
		h = bit32.band(h * 16777619, 0xffffffff)
	end
	return h
end

local function hash_unit(s: string): number
	return (fnv1a(s) % 100000) / 100000
end

local function stable_id(node: Tree_Node): number
	return fnv1a(node.full_path) % 16777216
end

local function color_for(node: Tree_Node, depth: number): (number, number, number)
	local t = hash_unit(node.full_path)

	local orange_r, orange_g, orange_b = 0.96, 0.74, 0.46
	local cream_r,  cream_g,  cream_b  = 0.94, 0.91, 0.82
	local cyan_r,   cyan_g,   cyan_b   = 0.40, 0.83, 0.95

	local r, g, b
	if t < 0.18 then

		local k = t / 0.18
		r = orange_r + (cream_r - orange_r) * k
		g = orange_g + (cream_g - orange_g) * k
		b = orange_b + (cream_b - orange_b) * k
	elseif t > 0.82 then

		local k = (t - 0.82) / 0.18
		r = cream_r + (cyan_r - cream_r) * k
		g = cream_g + (cyan_g - cream_g) * k
		b = cream_b + (cyan_b - cream_b) * k
	else

		local v = (t - 0.18) / 0.64 - 0.5
		r = cream_r + v * 0.05
		g = cream_g + v * 0.03
		b = cream_b - v * 0.04
	end

	local k = 1.0 - math.min(depth, 8) * 0.012
	return r * k, g * k, b * k
end

local function ensure_themes()
	if themes_initted then return end
	local base = themes.theme_default()

	tile_theme = table.clone(base.button_theme)
	tile_theme.rectangle_shape = table.clone(base.button_theme.rectangle_shape)
	tile_theme.rectangle_shape.roundedness     = 0.0
	tile_theme.rectangle_shape.frame_thickness = 0.005
	tile_theme.label_theme = table.clone(base.button_theme.label_theme)
	tile_theme.label_theme.alignment = ImRect.Text_Alignment.Left

	breadcrumb_theme = table.clone(base.button_theme)
	breadcrumb_theme.rectangle_shape = table.clone(base.button_theme.rectangle_shape)
	breadcrumb_theme.rectangle_shape.roundedness = 0.25
	breadcrumb_theme.label_theme = table.clone(base.button_theme.label_theme)
	breadcrumb_theme.label_theme.alignment = ImRect.Text_Alignment.Center

	label_left = table.clone(base.label_theme)
	label_left.alignment = ImRect.Text_Alignment.Left

	label_right = table.clone(base.label_theme)
	label_right.alignment = ImRect.Text_Alignment.Right

	label_tooltip = table.clone(base.label_theme)
	label_tooltip.alignment = ImRect.Text_Alignment.Left
	label_tooltip.text_color = ImRect.color(0.95, 0.95, 0.95, 1)

	label_tile_name = table.clone(base.label_theme)
	label_tile_name.alignment = ImRect.Text_Alignment.Left
	label_tile_name.text_color = ImRect.color(0.06, 0.06, 0.09, 1)

	label_tile_size = table.clone(base.label_theme)
	label_tile_size.alignment = ImRect.Text_Alignment.Left
	label_tile_size.text_color = ImRect.color(0.1, 0.1, 0.13, 1)

	themes_initted = true
end

local function set_tile_color(r: number, g: number, b: number)
	tile_theme.surface_color       = ImRect.color(r, g, b, 1)
	tile_theme.surface_color_over  = ImRect.color(math.min(r + 0.10, 1), math.min(g + 0.10, 1), math.min(b + 0.10, 1), 1)
	tile_theme.surface_color_flash = ImRect.color(math.min(r + 0.18, 1), math.min(g + 0.18, 1), math.min(b + 0.18, 1), 1)
	tile_theme.surface_color_down  = ImRect.color(r * 0.82, g * 0.82, b * 0.82, 1)

	tile_theme.frame_color       = ImRect.color(0.05, 0.05, 0.07, 0.85)
	tile_theme.frame_color_over  = ImRect.color(0.98, 0.98, 0.98, 1)
	tile_theme.frame_color_flash = ImRect.color(1.0, 1.0, 1.0, 1)
	tile_theme.frame_color_down  = ImRect.color(0.4, 0.4, 0.5, 1)
end

type Panel = {
	inst: Frame,
}
local panels: { [string]: Panel } = {}

local function panel(key: string, rect: Rect, r: number, g: number, b: number, a: number, z: number?)
	local p = panels[key]
	if not p then
		local f = Instance.new("Frame")
		f.Name = "Codex_View_Panel_" .. key
		f.BorderSizePixel = 0
		f.Parent = ImRect.get_root_screen_gui()
		p = { inst = f }
		panels[key] = p
	end

	p.inst.ZIndex = z or 0
	p.inst.BackgroundColor3 = Color3.new(r, g, b)
	p.inst.BackgroundTransparency = 1 - a
	p.inst.Position = UDim2.fromOffset(rect.x, rect.y)
	p.inst.Size = UDim2.fromOffset(rect.w, rect.h)
end

type Managed_Label = {
	inst: TextLabel,
}
local managed_labels: { [string]: Managed_Label } = {}

local function managed_label(key: string,
	rect: Rect, text: string,
	r: number, g: number, b: number, a: number,
	alignment_is_right: boolean, z: number?)
	local m = managed_labels[key]
	if not m then
		local tl = Instance.new("TextLabel")
		tl.Name = "Codex_View_Label_" .. key
		tl.BackgroundTransparency = 1
		tl.BorderSizePixel = 0
		tl.Font = Enum.Font.Code
		tl.TextYAlignment = Enum.TextYAlignment.Center
		tl.Parent = ImRect.get_root_screen_gui()
		m = { inst = tl }
		managed_labels[key] = m
	end
	local tl = m.inst
	tl.Position = UDim2.fromOffset(rect.x, rect.y)
	tl.Size = UDim2.fromOffset(rect.w, rect.h)
	tl.Text = text
	tl.TextColor3 = Color3.new(r, g, b)
	tl.TextTransparency = 1 - a
	tl.TextSize = math.max(rect.h * 0.5, 12)
	tl.TextXAlignment = if alignment_is_right then Enum.TextXAlignment.Right else Enum.TextXAlignment.Left
	tl.ZIndex = z or 5
end

local function descend_singletons(node: Tree_Node): Tree_Node
	local cursor = node
	while #cursor.children == 1 and not cursor.children[1].is_leaf do
		cursor = cursor.children[1]
	end
	return cursor
end

local function find_zoom_node(): Tree_Node?
	local tree = current_tree
	if not tree then return nil end
	local n = Capture.find_node(tree, zoom_path) or tree
	return descend_singletons(n)
end

local function breadcrumb_segments(): { Tree_Node }
	local out: { Tree_Node } = {}
	local tree = current_tree
	if not tree then return out end
	out[1] = tree
	if zoom_path == "" then return out end

	local cursor = tree
	for seg in string.gmatch(zoom_path, "[^%.]+") do
		local found: Tree_Node? = nil
		for _, c in cursor.children do
			if c.name == seg then found = c; break end
		end
		if not found then break end
		cursor = found
		out[#out + 1] = cursor
	end
	return out
end

local TOOLTIP_PAD = 8
local TOOLTIP_W   = 380
local TOOLTIP_H   = 56

local function draw_tooltip_popup(_data: any)
	local node = hover_node
	if not node then return end

	local rt_w = ImRect.get_target_width()
	local rt_h = ImRect.get_target_height()

	local tx = hover_rect.x + hover_rect.w + TOOLTIP_PAD
	local ty = hover_rect.y
	if tx + TOOLTIP_W > rt_w then tx = hover_rect.x - TOOLTIP_W - TOOLTIP_PAD end
	if tx < 0 then tx = math.max(0, rt_w - TOOLTIP_W - TOOLTIP_PAD) end
	if ty + TOOLTIP_H > rt_h then ty = rt_h - TOOLTIP_H end
	if ty < 0 then ty = 0 end

	local rect = ImRect.get_rect(tx, ty, TOOLTIP_W, TOOLTIP_H)

	local bg_label = table.clone(label_tooltip)
	bg_label.text_color = ImRect.color(0.05, 0.05, 0.07, 0.92)
	label_widget.label(rect, "", bg_label, 90001)

	local kind = if node.is_leaf
		then "script"
		else string.format("folder (%d children)", #node.children)
	local line1_rect = ImRect.get_rect(tx + 8, ty + 4,  TOOLTIP_W - 16, 22)
	local line2_rect = ImRect.get_rect(tx + 8, ty + 28, TOOLTIP_W - 16, 22)

	label_widget.label(line1_rect, node.full_path,                                label_tooltip, 90002)
	label_widget.label(line2_rect, format_bytes(node.bytes) .. "  ·  " .. kind,    label_tooltip, 90003)
end

local function alloc_id(): number
	next_widget_id += 1
	return next_widget_id
end

local function inset_for_depth(d: number): number

	local mode = borders_ref.value
	if mode == 1 then return 0 end
	if mode == 2 then
		if d == 0 then return 2 end
		return 1
	end

	if d == 0 then return 3 end
	return 2
end

local MIN_TILE_PIXELS = 1
local MIN_LABEL_W = 50
local MIN_LABEL_H = 18
local MIN_TWO_LINE_W = 80
local MIN_TWO_LINE_H = 34
local MAX_DEPTH = 16

local render_node: (node: Tree_Node, rect: Rect, depth: number) -> ()

local function render_leaf(node: Tree_Node, rect: Rect, depth: number)
	if rect.w < MIN_TILE_PIXELS or rect.h < MIN_TILE_PIXELS then return end

	local r_x, g_x, b_x = color_for(node, depth)
	set_tile_color(r_x, g_x, b_x)

	local id = stable_id(node)
	local _clicked, state = button_widget.button(rect, "", tile_theme, id)

	if state.instance then
		local inst = state.instance :: Frame
		local gradient = inst:FindFirstChildOfClass("UIGradient")
		if not gradient then
			gradient = Instance.new("UIGradient")
			gradient.Rotation = 90
			gradient.Color = ColorSequence.new({
				ColorSequenceKeypoint.new(0, Color3.new(1, 1, 1)),
				ColorSequenceKeypoint.new(0.5, Color3.new(0.95, 0.95, 0.95)),
				ColorSequenceKeypoint.new(1, Color3.new(0.82, 0.82, 0.82)),
			})
			gradient.Parent = inst
		end
	end

	if bit32.band(state.status, ImRect.Status_Flags.OVER) ~= 0 then
		hover_node = node
		hover_rect = { x = rect.x, y = rect.y, w = rect.w, h = rect.h }
	end

	if _clicked then
		pinned_node = node
	end
end

function render_node(node: Tree_Node, rect: Rect, depth: number)
	if rect.w < MIN_TILE_PIXELS or rect.h < MIN_TILE_PIXELS then return end

	if node.is_leaf or #node.children == 0 then
		render_leaf(node, rect, depth)
		return
	end

	if depth >= MAX_DEPTH then
		render_leaf(node, rect, depth)
		return
	end

	local children = scratch_for_depth(depth)
	for _, c in node.children do
		if c.bytes > 0 then
			children[#children + 1] = {
				value = c.bytes,
				node = c,
				sort_key = c.full_path,
			}
		end
	end
	if #children == 0 then
		render_leaf(node, rect, depth)
		return
	end

	Treemap.squarify(children :: any, rect)

	local inset = inset_for_depth(depth)

	for _, item in children do
		local tr = item.rect
		if not tr then continue end

		local sub_rect: Rect
		if tr.w > inset * 2 + 2 and tr.h > inset * 2 + 2 then
			sub_rect = {
				x = tr.x + inset, y = tr.y + inset,
				w = tr.w - inset * 2, h = tr.h - inset * 2,
			}
		else
			sub_rect = tr
		end

		render_node(item.node, sub_rect, depth + 1)
	end
end

type Row_Group = {
	module_name: string,
	module_path: string,
	leaves: { Tree_Node },
	max_bytes: number,
}

local rows_scratch_leaves: { Tree_Node } = {}
local rows_scratch_groups: { Row_Group } = {}
local rows_scratch_by_path: { [string]: Row_Group } = {}

local function collect_leaves_with_module(node: Tree_Node, module_path: string)
	if node.is_leaf or #node.children == 0 then
		if node.bytes >= min_size then
			rows_scratch_leaves[#rows_scratch_leaves + 1] = node
		end
		return
	end
	for _, c in node.children do
		collect_leaves_with_module(c, node.full_path)
	end
end

local function module_of(leaf: Tree_Node, root: Tree_Node): (string, string)

	local parts = {}
	for seg in string.gmatch(leaf.full_path, "[^%.]+") do
		parts[#parts + 1] = seg
	end
	if #parts <= 1 then
		return root.name, root.full_path
	end

	local _ = root
	local parent_name = parts[#parts - 1]

	local parent_path = parts[1]
	for i = 2, #parts - 1 do parent_path ..= "." .. parts[i] end
	return parent_name, parent_path
end

local function render_rows(node: Tree_Node, rect: Rect, id_base: number)
	table.clear(rows_scratch_leaves)
	table.clear(rows_scratch_groups)
	for k in pairs(rows_scratch_by_path) do rows_scratch_by_path[k] = nil end

	collect_leaves_with_module(node, node.full_path)

	for _, leaf in rows_scratch_leaves do
		local m_name, m_path = module_of(leaf, node)
		local g = rows_scratch_by_path[m_path]
		if not g then
			g = {
				module_name = m_name,
				module_path = m_path,
				leaves = {},
				max_bytes = 0,
			}
			rows_scratch_by_path[m_path] = g
			rows_scratch_groups[#rows_scratch_groups + 1] = g
		end
		g.leaves[#g.leaves + 1] = leaf
		if leaf.bytes > g.max_bytes then g.max_bytes = leaf.bytes end
	end

	if #rows_scratch_groups == 0 then
		label_widget.label(rect, "(no leaves above the Min Size threshold)",
			label_left, id_base)
		return
	end

	local prim = primary_sort_ref.value
	table.sort(rows_scratch_groups, function(a: Row_Group, b: Row_Group)
		if prim == 1 then return a.module_name < b.module_name end
		if prim == 2 then
			local at = 0; for _, l in (a.leaves :: any) do at += l.bytes end
			local bt = 0; for _, l in (b.leaves :: any) do bt += l.bytes end
			return at > bt
		end
		return a.module_name < b.module_name
	end)
	for _, g in rows_scratch_groups do
		local sec = secondary_sort_ref.value
		table.sort(g.leaves, function(a: Tree_Node, b: Tree_Node)
			if sec == 1 then
				if a.bytes ~= b.bytes then return a.bytes > b.bytes end
				return a.full_path < b.full_path
			end
			return a.name < b.name
		end)
	end

	panel("rows_bg", rect, 0.08, 0.08, 0.10, 1.0)

	local gutter = 6
	local n_rows = #rows_scratch_groups
	local row_h = math.floor((rect.h - gutter * (n_rows - 1)) / n_rows)
	if row_h < 4 then row_h = 4 end

	local bar_height_mode = bar_height_ref.value

	for ri, group in rows_scratch_groups do
		local ry = rect.y + (ri - 1) * (row_h + gutter)
		local n_bars = #group.leaves
		if n_bars == 0 then continue end

		local bar_w = math.max(1, math.min(8, rect.w / math.max(n_bars, 1)))
		for li, leaf in group.leaves do

			local frac: number
			if bar_height_mode == 2 then
				frac = leaf.bytes / group.max_bytes
			else
				frac = math.log(1 + leaf.bytes) / math.log(1 + group.max_bytes)
			end
			local bh = math.max(2, math.floor(row_h * frac))
			local bx = rect.x + (li - 1) * bar_w

			local by = ry + (row_h - bh)
			local bar_rect = ImRect.get_rect(bx, by, math.max(1, bar_w - 0.5), bh)

			local rx, gx, bx_c = color_for(leaf, 0)
			set_tile_color(rx, gx, bx_c)
			local clicked, state = button_widget.button(bar_rect, "", tile_theme, stable_id(leaf))

			if state.instance then
				local inst = state.instance :: Frame
				local gradient = inst:FindFirstChildOfClass("UIGradient")
				if not gradient then
					gradient = Instance.new("UIGradient")
					gradient.Rotation = 90
					gradient.Color = ColorSequence.new({
						ColorSequenceKeypoint.new(0, Color3.new(1, 1, 1)),
						ColorSequenceKeypoint.new(0.5, Color3.new(1, 1, 1)),
						ColorSequenceKeypoint.new(1, Color3.new(0.85, 0.85, 0.85)),
					})
					gradient.Parent = inst
				end
			end
			if clicked then pinned_node = leaf end
			if bit32.band(state.status, ImRect.Status_Flags.OVER) ~= 0 then
				hover_node = leaf
				hover_rect = { x = bar_rect.x, y = bar_rect.y, w = bar_rect.w, h = bar_rect.h }
			end
		end

		if include_modules then
			local mlabel_rect = ImRect.get_rect(rect.x + 6, ry + 1, rect.w - 12, 12)
			local mtheme = table.clone(label_left)
			mtheme.text_color = ImRect.color(0.7, 0.7, 0.75, 0.7)
			label_widget.label(mlabel_rect, group.module_name, mtheme,
				id_base + ri * 100000)
		end
	end
end

local Codex_View = {}

function Codex_View.set_tree(tree: Tree_Node, snapshot: Capture.Snapshot?)
	current_tree = tree
	local sig = if snapshot
		then string.format("%d:%d:%d", snapshot.captured_at, snapshot.total_bytes, #snapshot.entries)
		else "unsaved"
	if sig ~= last_tree_signature then
		zoom_path = ""
		hover_node = nil
		last_tree_signature = sig
	end
end

function Codex_View.set_zoom(path: string)
	zoom_path = path
end

function Codex_View.get_zoom(): string
	return zoom_path
end

function Codex_View.zoom_out_one_level()
	if zoom_path == "" then return end
	local last_dot = 0
	for i = #zoom_path, 1, -1 do
		if string.sub(zoom_path, i, i) == "." then last_dot = i; break end
	end
	zoom_path = if last_dot > 0 then string.sub(zoom_path, 1, last_dot - 1) else ""
end

function Codex_View.set_recapture_handler(fn: () -> ())
	on_recapture = fn
end

local TAB_STRIP_W  = 78
local TOOLBAR_H    = 30
local INFO_PANEL_H = 110
local BREADCRUMB_H = 22
local FOOTER_H     = 14

local function draw_left_tabs(strip_rect: Rect, id_base: number)
	local row_h = 32
	local pad = 6
	local y = strip_rect.y + 4
	for i, name in TAB_CHOICES do
		local r = ImRect.get_rect(strip_rect.x + 4, y, strip_rect.w - 8, row_h)
		local theme = if i == selected_tab then tile_theme else breadcrumb_theme
		if i == selected_tab then set_tile_color(0.95, 0.95, 0.96) end
		local clicked = button_widget.button(r, name, theme, id_base + i)
		if clicked then selected_tab = i end
		y += row_h + pad
	end
end

local function draw_toolbar(toolbar_rect: Rect, id_base: number)
	local h = math.max(22, toolbar_rect.h - 6)
	local y = toolbar_rect.y + (toolbar_rect.h - h) / 2
	local x = toolbar_rect.x + 8
	local label_w = 84
	local field_w = 150
	local gap = 14

	label_widget.label(ImRect.get_rect(x, y, label_w, h), "View Mode", label_left, id_base + 1)
	x += label_w + 4
	dropdown_widget.dropdown(ImRect.get_rect(x, y, field_w, h), VIEW_MODE_CHOICES, view_mode_ref, nil, id_base + 2)
	x += field_w + gap

	if view_mode_ref.value == 1 then
		label_widget.label(ImRect.get_rect(x, y, label_w, h), "Borders", label_left, id_base + 3)
		x += label_w + 4
		dropdown_widget.dropdown(ImRect.get_rect(x, y, field_w + 30, h), BORDERS_CHOICES, borders_ref, nil, id_base + 4)
		x += field_w + 30 + gap

		label_widget.label(ImRect.get_rect(x, y, label_w, h), "Metric", label_left, id_base + 5)
		x += label_w + 4
		dropdown_widget.dropdown(ImRect.get_rect(x, y, field_w, h), METRIC_CHOICES, metric_ref, nil, id_base + 6)
	else
		label_widget.label(ImRect.get_rect(x, y, label_w, h), "Primary Sort", label_left, id_base + 10)
		x += label_w + 4
		dropdown_widget.dropdown(ImRect.get_rect(x, y, 110, h), PRIMARY_SORT_CHOICES, primary_sort_ref, nil, id_base + 11)
		x += 110 + gap

		label_widget.label(ImRect.get_rect(x, y, label_w, h), "Secondary Sort", label_left, id_base + 12)
		x += label_w + 4
		dropdown_widget.dropdown(ImRect.get_rect(x, y, 110, h), SECONDARY_SORT_CHOICES, secondary_sort_ref, nil, id_base + 13)
		x += 110 + gap

		label_widget.label(ImRect.get_rect(x, y, 80, h), string.format("Min %d", min_size), label_left, id_base + 14)
		x += 80 + gap

		local imw = 130
		local imrect = ImRect.get_rect(x, y, imw, h)
		if include_modules then set_tile_color(0.30, 0.42, 0.48) end
		local theme = if include_modules then tile_theme else breadcrumb_theme
		local clicked2 = button_widget.button(imrect, if include_modules then "Modules: ON" else "Modules: OFF", theme, id_base + 15)
		if clicked2 then include_modules = not include_modules end
		x += imw + gap

		label_widget.label(ImRect.get_rect(x, y, label_w, h), "Bar Height", label_left, id_base + 16)
		x += label_w + 4
		dropdown_widget.dropdown(ImRect.get_rect(x, y, 100, h), BAR_HEIGHT_CHOICES, bar_height_ref, nil, id_base + 17)
	end

	local btn_w = 96
	local btn_rect = ImRect.get_rect(toolbar_rect.x + toolbar_rect.w - btn_w - 6, y, btn_w, h)
	local clicked = button_widget.button(btn_rect, "Recapture", breadcrumb_theme, id_base + 7)
	if clicked and on_recapture then on_recapture() end
end

local function draw_breadcrumbs(rect: Rect, id_base: number, node: Tree_Node)
	local total_w = 220
	local crumbs_rect, total_rect = ImRect.cut_right(rect, total_w)
	local segments = breadcrumb_segments()
	local pad = 4
	local x = crumbs_rect.x
	local y = crumbs_rect.y
	local h = crumbs_rect.h
	for i, seg in segments do
		local text = if seg.name == "" then "(root)" else seg.name
		local w = math.min(160, math.max(48, #text * 8 + 16))
		if x + w > crumbs_rect.x + crumbs_rect.w then break end
		local r = ImRect.get_rect(x, y, w, h)
		local clicked = button_widget.button(r, text, breadcrumb_theme, id_base + i)
		if clicked then zoom_path = seg.full_path end
		x += w + pad
	end
	label_widget.label(total_rect, "Total: " .. format_bytes(node.bytes), label_right, id_base + 100)
end

local function draw_info_panel(rect: Rect, id_base: number)

	panel("info", rect, 0.08, 0.08, 0.10, 0.96)

	local pad = 18
	local split = math.floor(rect.w * 0.65)
	local path_rect  = { x = rect.x + pad,   y = rect.y + 6, w = split - pad * 2,         h = rect.h - 12 }
	local bytes_rect = { x = rect.x + split, y = rect.y + 6, w = rect.w - split - pad,    h = rect.h - 12 }

	local focus_node = pinned_node or hover_node

	if focus_node then
		managed_label("info_path", path_rect, focus_node.full_path,
			0.95, 0.95, 0.96, 1, false, 5)
	else
		managed_label("info_path", path_rect, "hover a tile to see its full path",
			0.55, 0.55, 0.62, 1, false, 5)
	end

	if focus_node then
		local memory_text = format_bytes(focus_node.bytes)
		local root = current_tree
		if root and root.bytes > 0 then
			memory_text ..= string.format("   (%.1f%% of total)",
				focus_node.bytes / root.bytes * 100)
		end
		managed_label("info_bytes", bytes_rect, memory_text,
			0.95, 0.95, 0.96, 1, true, 5)
	else
		managed_label("info_bytes", bytes_rect, "memory in bytes shows here",
			0.55, 0.55, 0.62, 1, true, 5)
	end
	local _ = id_base
end

local function draw_info_tab(rect: Rect, id_base: number, node: Tree_Node)
	panel("info_tab_bg", rect, 0.13, 0.10, 0.09, 1.0)
	local function counts(n: Tree_Node, c: { folders: number, leaves: number, total: number })
		if n.is_leaf or #n.children == 0 then c.leaves += 1; c.total += n.bytes
		else c.folders += 1; for _, child in n.children do counts(child, c) end end
	end
	local c = { folders = 0, leaves = 0, total = 0 }
	local root = current_tree :: Tree_Node
	counts(root, c)

	local title_theme = table.clone(label_left)
	title_theme.text_color = ImRect.color(0.98, 0.98, 0.98, 1)
	local body_theme = table.clone(label_left)
	body_theme.text_color = ImRect.color(0.90, 0.90, 0.92, 1)

	local x = rect.x + 36
	local y = rect.y + 32
	label_widget.label(ImRect.get_rect(x, y, rect.w - 72, 36), "Roblox Script Memory", title_theme, id_base + 1); y += 40
	label_widget.label(ImRect.get_rect(x, y, rect.w - 72, 26), "SceneAnalysisService:GetScriptMemoryAsync", body_theme, id_base + 2); y += 36
	label_widget.label(ImRect.get_rect(x, y, rect.w - 72, 26), "Capture root: " .. (if node.full_path == "" then "(game)" else node.full_path), body_theme, id_base + 3); y += 30
	label_widget.label(ImRect.get_rect(x, y, rect.w - 72, 26), string.format("Total bytes: %s   (%d B)", format_bytes(c.total), c.total), body_theme, id_base + 4); y += 30
	label_widget.label(ImRect.get_rect(x, y, rect.w - 72, 26), string.format("Folders: %d", c.folders), body_theme, id_base + 5); y += 26
	label_widget.label(ImRect.get_rect(x, y, rect.w - 72, 26), string.format("Scripts (leaves): %d", c.leaves), body_theme, id_base + 6); y += 30
	local dim = table.clone(label_left)
	dim.text_color = ImRect.color(0.55, 0.55, 0.6, 1)
	label_widget.label(ImRect.get_rect(x, y, rect.w - 72, 22), "Switch to the Graphs tab to see the treemap or rows view.", dim, id_base + 7)
end

local function draw_placeholder_tab(rect: Rect, id_base: number, message: string)
	panel("placeholder_bg", rect, 0.10, 0.10, 0.13, 1.0)
	local r = ImRect.get_rect(rect.x, rect.y + rect.h / 2 - 12, rect.w, 24)
	local dim = table.clone(label_left)
	dim.alignment = ImRect.Text_Alignment.Center
	dim.text_color = ImRect.color(0.55, 0.55, 0.6, 1)
	label_widget.label(r, message, dim, id_base)
end

local function draw_graphs_tab(rect: Rect, id_base: number, node: Tree_Node)
	local toolbar_rect, after_toolbar  = ImRect.cut_top(rect, TOOLBAR_H)
	panel("toolbar_bg", toolbar_rect, 0.13, 0.10, 0.09, 1.0)
	local crumb_rect,   after_crumb    = ImRect.cut_top(after_toolbar, BREADCRUMB_H)
	local hint_rect_outer, before_hint = ImRect.cut_bottom(after_crumb, FOOTER_H)

	draw_toolbar(toolbar_rect, id_base + 100)
	draw_breadcrumbs(crumb_rect, id_base + 200, node)

	local info_rect, canvas_rect = ImRect.cut_bottom(before_hint, INFO_PANEL_H)

	hover_node = nil
	local mode = view_mode_ref.value
	if mode == 2 then
		render_rows(node, canvas_rect, id_base + 600)
	else
		render_node(node, canvas_rect, 0)
	end

	draw_info_panel(info_rect, id_base + 700)

	label_widget.label(hint_rect_outer, "  click tile to pin   .   click breadcrumb to zoom out", label_left, id_base + 999)
end

function Codex_View.draw_one_frame(rect: Rect, identifier_base: number?): Tree_Node?
	ensure_themes()
	local id_base = identifier_base or 30000

	if not current_tree then
		label_widget.label(rect, "(no tree loaded - call Codex_View.set_tree first)", label_left, id_base)
		return nil
	end

	local node = find_zoom_node()
	if not node then return nil end

	panel("outer_bg", rect, 0.13, 0.10, 0.09, 1.0)

	local tab_rect, content_rect = ImRect.cut_left(rect, TAB_STRIP_W)
	panel("tabstrip_bg", tab_rect, 0.10, 0.08, 0.07, 1.0)
	draw_left_tabs(tab_rect, id_base + 200)

	if selected_tab == 1 then
		draw_placeholder_tab(content_rect, id_base + 300, "(Settings - theme & layout knobs coming soon)")
	elseif selected_tab == 2 then
		draw_info_tab(content_rect, id_base + 400, node)
	elseif selected_tab == 4 then
		draw_placeholder_tab(content_rect, id_base + 500, "(Allocs - per-script allocation profiler coming soon)")
	else
		draw_graphs_tab(content_rect, id_base + 600, node)
	end

	if hover_node then
		ImRect.add_popup(draw_tooltip_popup, nil, 5)
	end
	return hover_node
end

return Codex_View
