
local Treemap = {}

export type Rect = {
	x: number,
	y: number,
	w: number,
	h: number,
}

export type Item = {
	value: number,
	rect: Rect?,
	[any]: any,
}

local function worst_aspect(row_total: number, row_min: number, row_max: number, w: number): number
	if row_total <= 0 or row_min <= 0 or w <= 0 then return math.huge end
	local s2 = row_total * row_total
	local w2 = w * w

	return math.max((w2 * row_max) / s2, s2 / (w2 * row_min))
end

local function layout_row(
	row_values: { number },
	row_items: { Item },
	x: number,
	y: number,
	w: number,
	h: number
): (number, number, number, number)
	local total = 0
	for _, v in row_values do total += v end
	if total <= 0 then return x, y, w, h end

	if w <= h then
		local row_h = total / w
		local cx = x
		for i, v in row_values do
			local rect_w = v / row_h
			row_items[i].rect = { x = cx, y = y, w = rect_w, h = row_h }
			cx += rect_w
		end
		return x, y + row_h, w, h - row_h
	else
		local row_w = total / h
		local cy = y
		for i, v in row_values do
			local rect_h = v / row_w
			row_items[i].rect = { x = x, y = cy, w = row_w, h = rect_h }
			cy += rect_h
		end
		return x + row_w, y, w - row_w, h
	end
end

function Treemap.squarify(items: { Item }, bounds: Rect)
	if bounds.w <= 0 or bounds.h <= 0 then return end

	table.sort(items, function(a: Item, b: Item)
		if a.value ~= b.value then return a.value > b.value end
		local ak, bk = (a :: any).sort_key, (b :: any).sort_key
		if ak and bk then return ak < bk end
		return false
	end)

	for _, it in items do it.rect = nil end

	local total = 0
	for _, it in items do
		if it.value > 0 then total += it.value end
	end
	if total <= 0 then return end

	local scale = (bounds.w * bounds.h) / total

	local x, y, w, h = bounds.x, bounds.y, bounds.w, bounds.h

	local row_values: { number } = {}
	local row_items: { Item } = {}
	local row_total = 0
	local row_min = math.huge
	local row_max = 0

	local n = #items
	local i = 1
	while i <= n do
		local it = items[i]
		if it.value <= 0 then i += 1; continue end

		local val = it.value * scale
		local short = math.min(w, h)
		if short <= 0 then break end

		local new_total = row_total + val
		local new_min = math.min(row_min, val)
		local new_max = math.max(row_max, val)

		local current = if #row_values > 0
			then worst_aspect(row_total, row_min, row_max, short)
			else math.huge
		local candidate = worst_aspect(new_total, new_min, new_max, short)

		if #row_values == 0 or candidate <= current then
			row_values[#row_values + 1] = val
			row_items[#row_items + 1] = it
			row_total = new_total
			row_min = new_min
			row_max = new_max
			i += 1
		else

			x, y, w, h = layout_row(row_values, row_items, x, y, w, h)
			row_values = {}
			row_items = {}
			row_total = 0
			row_min = math.huge
			row_max = 0
		end
	end

	if #row_values > 0 then
		layout_row(row_values, row_items, x, y, w, h)
	end
end

return Treemap
