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

local N = 2 ^ 16 - 2
local REPS = 20

local function run(lib: typeof(jecs), label: string)
	TITLE(testkit.color.white_underline(`[{label}] cached query, {N} entities`))

	local world = lib.world()
	local components = {}
	for i = 1, 8 do
		components[i] = world:component()
	end

	math.randomseed(42)
	for _ = 1, N do
		local entity = world:entity()
		local added = 0

		for i = 2, 8 do
			if math.random() >= 0.15 then
				world:set(entity, components[i], { value = true })
				added += 1
			end
		end

		-- Only the entities that have every other component have the first one, so that a single archetype matches.
		if added == 7 then
			world:set(entity, components[1], { value = true })
		end
	end

	local one_archetype = world:query(components[4], components[3], components[2], components[1]):cached()

	BENCH("4 components, 1 archetype", function()
		for _ = 1, START(REPS) do
			for _ in one_archetype do
			end
		end
	end)

	local many_archetypes = world:query(components[4], components[3], components[2]):cached()

	BENCH(`3 components, {#many_archetypes:archetypes()} archetypes`, function()
		for _ = 1, START(REPS) do
			for _ in many_archetypes do
			end
		end
	end)
end

run(jecs, "jecs")
run(mirror :: any, "mirror")
