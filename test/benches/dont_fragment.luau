local jecs = require("@jecs")
local testkit = require("@modules/testkit")
local mirror = require("@mirror")

local BENCH, START = testkit.benchmark(10)

local function TITLE(s: string)
	print()
	print(testkit.color.white(s))
end

local N = 2 ^ 14

local function setup(lib: typeof(jecs), component_count: number)
	local world = lib.world()
	local comps = {}
	for i = 1, component_count do
		comps[i] = world:component()
	end
	local Frag = world:component()
	local Sparse = world:component()
	world:add(Sparse, lib.DontFragment)

	local entities = table.create(N) :: { jecs.Entity }
	for i = 1, N do
		local e = world:entity()
		for _, c in comps do
			world:set(e, c, i)
		end
		entities[i] = e
	end

	return world, entities, Frag, Sparse
end

local function bench(world: jecs.World, entities: { jecs.Entity }, id: jecs.Id, label: string)
	BENCH(`add {label}`, function()
		for _, e in entities do
			world:remove(e, id)
		end

		for i = 1, START(N) do
			world:add(entities[i], id)
		end
	end)

	BENCH(`remove {label}`, function()
		for _, e in entities do
			world:add(e, id)
		end

		for i = 1, START(N) do
			world:remove(entities[i], id)
		end
	end)
end

do
	TITLE("add/remove 31st id, entities with 30 components")
	local world, entities, Frag, Sparse = setup(jecs, 30)

	bench(world, entities, Frag, "fragmenting")
	bench(world, entities, Sparse, "sparse (DontFragment)")
end

do
	TITLE("add/remove 3rd id, entities with 2 components (reference)")
	local world, entities, Frag, Sparse = setup(jecs, 2)
	local mirror_world, mirror_entities, MirrorFrag = setup(mirror :: any, 2)

	bench(world, entities, Frag, "fragmenting")
	bench(mirror_world, mirror_entities, MirrorFrag, "fragmenting (mirror)")
	bench(world, entities, Sparse, "sparse (DontFragment)")
end
