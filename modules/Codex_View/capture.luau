local SceneAnalysisService = game:GetService("SceneAnalysisService")
local HttpService = game:GetService("HttpService")
local ServerStorage = game:GetService("ServerStorage")

local Capture = {}

export type Entry = {
	path: string,
	bytes: number,
}

export type Snapshot = {
	captured_at: number,
	total_bytes: number,
	entries: { Entry },
}

export type Tree_Node = {
	name: string,
	full_path: string,
	bytes: number,
	is_leaf: boolean,
	children: { Tree_Node },
}

local SAVE_NAME = "__codex_view_last_capture"

local BYTE_KEYS = { "MemoryBytes", "Bytes", "BytesUsed", "Memory", "Size" }
local PATH_KEYS = { "Path", "ScriptPath", "FullName", "Name" }
local LIST_KEYS = { "Scripts", "Entries", "Items", "Data", "Results" }

local function read_first_number(t: { [any]: any }, keys: { string }): number?
	for _, k in keys do
		local v = t[k]
		if typeof(v) == "number" then return v end
	end
	return nil
end

local function read_first_string(t: { [any]: any }, keys: { string }): string?
	for _, k in keys do
		local v = t[k]
		if typeof(v) == "string" and v ~= "" then return v end
	end
	return nil
end

local function entry_from_table(t: { [any]: any }): Entry?
	local bytes = read_first_number(t, BYTE_KEYS)
	local path = read_first_string(t, PATH_KEYS)
	if bytes and path then
		return { path = path, bytes = bytes }
	end

	local inst = t.Script or t.Instance or t.Object
	if bytes and typeof(inst) == "Instance" then
		return { path = inst:GetFullName(), bytes = bytes }
	end
	return nil
end

local function walk_tree(node: any, out: { Entry })
	if typeof(node) ~= "table" then return end

	local children = node.Children
	if typeof(children) == "table" and #children > 0 then
		for _, child in children do
			walk_tree(child, out)
		end
		return
	end

	local e = entry_from_table(node)
	if e then out[#out + 1] = e end
end

local function normalise(raw: any): { Entry }
	local out: { Entry } = {}
	if typeof(raw) ~= "table" then return out end

	if typeof(raw.Children) == "table" then
		walk_tree(raw, out)
		if #out > 0 then return out end
	end

	if #raw > 0 then
		for _, t in raw do
			if typeof(t) == "table" then
				local e = entry_from_table(t)
				if e then out[#out + 1] = e end
			end
		end
		if #out > 0 then return out end
	end

	for _, k in LIST_KEYS do
		local sub = raw[k]
		if typeof(sub) == "table" then
			for _, t in sub do
				if typeof(t) == "table" then
					local e = entry_from_table(t)
					if e then out[#out + 1] = e end
				end
			end
			if #out > 0 then return out end
		end
	end

	for k, v in raw do
		if typeof(k) == "string" and typeof(v) == "number" then
			out[#out + 1] = { path = k, bytes = v }
		elseif typeof(k) == "Instance" and typeof(v) == "number" then
			out[#out + 1] = { path = (k :: Instance):GetFullName(), bytes = v }
		end
	end

	return out
end

function Capture.capture(): (Snapshot?, string?)
	local raw = SceneAnalysisService:GetScriptMemoryAsync()

	local entries = normalise(raw)
	if #entries == 0 then
		return nil, "GetScriptMemoryAsync returned no recognisable entries."
	end

	local total = 0
	for _, e in entries do total += e.bytes end

	return {
		captured_at = os.time(),
		total_bytes = total,
		entries = entries,
	}, nil
end

function Capture.from_entries(entries: { Entry }): Snapshot
	local total = 0
	for _, e in entries do total += e.bytes end
	return {
		captured_at = os.time(),
		total_bytes = total,
		entries = entries,
	}
end

local function ensure_child(parent: Tree_Node, name: string): Tree_Node
	for _, c in parent.children do
		if c.name == name then return c end
	end
	local node: Tree_Node = {
		name = name,
		full_path = if parent.full_path == "" then name else `{parent.full_path}.{name}`,
		bytes = 0,
		is_leaf = false,
		children = {},
	}
	parent.children[#parent.children + 1] = node
	return node
end

local function split_path(path: string): { string }
	local segments = {}
	for seg in string.gmatch(path, "[^%.]+") do
		segments[#segments + 1] = seg
	end
	return segments
end

local function sum_bytes(node: Tree_Node): number
	if node.is_leaf or #node.children == 0 then return node.bytes end
	local total = 0
	for _, c in node.children do total += sum_bytes(c) end
	node.bytes = total
	return total
end

function Capture.build_tree(snapshot: Snapshot): Tree_Node
	local root: Tree_Node = {
		name = "",
		full_path = "",
		bytes = 0,
		is_leaf = false,
		children = {},
	}

	for _, entry in snapshot.entries do
		local segs = split_path(entry.path)
		if #segs == 0 then continue end

		local node = root
		for i, seg in segs do
			node = ensure_child(node, seg)
			if i == #segs then
				node.is_leaf = true
				node.bytes = entry.bytes
			end
		end
	end

	sum_bytes(root)
	return root
end

function Capture.find_node(root: Tree_Node, path: string): Tree_Node?
	if path == "" or path == root.full_path then return root end
	local segs = split_path(path)
	local node = root
	for _, seg in segs do
		local found: Tree_Node? = nil
		for _, c in node.children do
			if c.name == seg then found = c; break end
		end
		if not found then return nil end
		node = found
	end
	return node
end

function Capture.encode(snapshot: Snapshot): string
	return HttpService:JSONEncode(snapshot)
end

function Capture.decode(json: string): Snapshot?
	return HttpService:JSONDecode(json)
end

function Capture.save(snapshot: Snapshot, name: string?)
	local key = name or SAVE_NAME
	local existing = ServerStorage:FindFirstChild(key)
	local sv: StringValue
	if existing and existing:IsA("StringValue") then
		sv = existing :: StringValue
	else
		if existing then (existing :: Instance):Destroy() end
		sv = Instance.new("StringValue")
		sv.Name = key
		sv.Parent = ServerStorage
	end
	sv.Value = Capture.encode(snapshot)
end

function Capture.load(name: string?): Snapshot?
	local key = name or SAVE_NAME
	local sv = ServerStorage:FindFirstChild(key)
	if not sv or not sv:IsA("StringValue") then return nil end
	local sv_typed = sv :: StringValue
	if sv_typed.Value == "" then return nil end
	return Capture.decode(sv_typed.Value)
end

return Capture
