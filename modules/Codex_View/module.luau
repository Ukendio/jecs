
local Capture = require("./capture")
local Treemap = require("./treemap")
local View    = require("./view")

export type Entry     = Capture.Entry
export type Snapshot  = Capture.Snapshot
export type Tree_Node = Capture.Tree_Node
export type Rect      = Treemap.Rect

local Codex_View = {
	capture       = Capture.capture,
	from_entries  = Capture.from_entries,
	build_tree    = Capture.build_tree,
	find_node     = Capture.find_node,
	encode        = Capture.encode,
	decode        = Capture.decode,
	save          = Capture.save,
	load          = Capture.load,

	squarify      = Treemap.squarify,

	set_tree              = View.set_tree,
	set_zoom              = View.set_zoom,
	get_zoom              = View.get_zoom,
	zoom_out_one_level    = View.zoom_out_one_level,
	set_recapture_handler = View.set_recapture_handler,
	draw_one_frame        = View.draw_one_frame,
}

return Codex_View
