--!optimize 2
--!native

local jecs = require("@jecs")
local mirror = require("@mirror")
local testkit = require("@modules/testkit")
local BENCH, START = testkit.benchmark(10)

local function TITLE(s: string)
	print()
	print(testkit.color.white(s))
end

local N = 2 ^ 12
local REPS = 10

local function run(lib, label: string)
	TITLE(testkit.color.white_underline(string.format("[%s] IsA inheritance, %d entities", label, N)))

	local world = lib.world()
	local Base = world:component()
	local Derived = world:component()
	world:add(Derived, lib.pair(lib.IsA, Base))
	local D1 = world:component()
	world:add(D1, lib.DontFragment)
	local F1 = world:component()

	local half = N // 2

	local entities = table.create(N)
	for i = 1, N do
		local e = world:entity()
		world:set(e, Derived, i)
		if i <= half then
			world:set(e, F1, i)
			world:set(e, D1, i)
		end
		entities[i] = e
	end

	BENCH(string.format("[%s] query(Base): 1 term, %d inherited rows", label, N), function()
		for _ = 1, START(REPS) do
			for _ in world:query(Base) do
			end
		end
	end)

	BENCH(string.format("[%s] query(Base, F1): 2 frag terms, %d rows", label, half), function()
		for _ = 1, START(REPS) do
			for _ in world:query(Base, F1) do
			end
		end
	end)

	BENCH(string.format("[%s] query(Base, D1): archetype mixed, %d rows", label, half), function()
		for _ = 1, START(REPS) do
			for _ in world:query(Base, D1) do
			end
		end
	end)

	BENCH(string.format("[%s] query(D1, Base): sparse pool mixed, %d rows", label, half), function()
		for _ = 1, START(REPS) do
			for _ in world:query(D1, Base) do
			end
		end
	end)

	BENCH(string.format("[%s] world:get(e, Base): inherited resolve x%d", label, N), function()
		for _ = 1, START(REPS) do
			for i = 1, N do
				world:get(entities[i], Base)
			end
		end
	end)

	BENCH(string.format("[%s] world:set(e, Derived, v): owned churn on based archetype x%d", label, N), function()
		for _ = 1, START(REPS) do
			for i = 1, N do
				world:set(entities[i], Derived, i)
			end
		end
	end)

	BENCH(string.format("[%s] override churn: add+set+remove Base x%d", label, N // 8), function()
		for _ = 1, START(REPS) do
			for i = 1, N // 8 do
				local e = entities[i]
				world:add(e, Base)
				world:set(e, Base, i)
				world:remove(e, Base)
			end
		end
	end)

	BENCH(string.format("[%s] world:each(Base): %d inherited rows", label, N), function()
		for _ = 1, START(REPS) do
			for _ in world:each(Base) do
			end
		end
	end)
end

run(jecs, "jecs")
run(mirror, "mirror")
