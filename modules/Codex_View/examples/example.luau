
local Codex_View = require("../module")
local ImRect     = require("../../ImRect/module")

local INSET = 40

local viewport_w = 1920
local viewport_h = 1080
local initialised = false

local function get_snapshot(): Codex_View.Snapshot
	local snap, err = Codex_View.capture()
	if snap then

		Codex_View.save(snap)
		return snap
	end
	warn("[Codex_View] live capture failed: " .. tostring(err))

	local stored = Codex_View.load()
	if stored then return stored end
	
	error("Could not load old file")
end

local function ensure_initialised()
	if initialised then return end
	initialised = true

	local snapshot = get_snapshot()
	local tree = Codex_View.build_tree(snapshot)

	print(string.format(
		"[Codex_View] %d entries, %.2f MB total, captured %s",
		#snapshot.entries,
		snapshot.total_bytes / (1024 * 1024),
		os.date("!%Y-%m-%d %H:%M:%S", snapshot.captured_at)
	))

	Codex_View.set_tree(tree, snapshot)
end

local recapture_wired = false
local function wire_recapture()
	if recapture_wired then return end
	recapture_wired = true
	Codex_View.set_recapture_handler(function()
		initialised = false
	end)
end

local function set_viewport(width: number, height: number)
	viewport_w = math.max(width, 1)
	viewport_h = math.max(height, 1)
end

local function draw_one_frame(_dt: number)
	ensure_initialised()
	wire_recapture()

	local view_rect = ImRect.get_rect(
		INSET, INSET,
		math.max(viewport_w - INSET * 2, 1),
		math.max(viewport_h - INSET * 2, 1)
	)
	Codex_View.draw_one_frame(view_rect)
end

local function recapture()
	initialised = false
end

return {
	set_viewport   = set_viewport,
	draw_one_frame = draw_one_frame,
	recapture      = recapture,
}
