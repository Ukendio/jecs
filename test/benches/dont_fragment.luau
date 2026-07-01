local jecs = require("@jecs")
local testkit = require("@modules/testkit")
local mirror = require("@mirror")

local BENCH, START = testkit.benchmark()

local function TITLE(s: string)
	print()
	print(testkit.color.white(s))
end

local N = 2 ^ 14

local function setup(component_count: number)
	local world = jecs.world()
	local comps = {}
	for i = 1, component_count do
		comps[i] = world:component()
	end
	local Frag = world:component()
	local Sparse = world:component()
	world:add(Sparse, jecs.DontFragment)

	local entities = table.create(N) :: {jecs.Entity}
	for i = 1, N do
		local e = world:entity()
		for _, c in comps do
			world:set(e, c, i)
		end
		entities[i] = e
	end

	-- warm archetypes/edges so the benches measure the ops, not table creation
	world:add(entities[1], Frag)
	world:remove(entities[1], Frag)
	world:add(entities[1], Sparse)
	world:remove(entities[1], Sparse)

	return world, entities, Frag, Sparse
end

do
	TITLE("add/remove 31st id, entities with 30 components")
	local world, entities, Frag, Sparse = setup(30)

	BENCH("add fragmenting", function()
		for i = 1, START(N) do
			world:add(entities[i], Frag)
		end
	end)

	BENCH("remove fragmenting", function()
		for i = 1, START(N) do
			world:remove(entities[i], Frag)
		end
	end)

	BENCH("add sparse (DontFragment)", function()
		for i = 1, START(N) do
			world:add(entities[i], Sparse)
		end
	end)

	BENCH("remove sparse (DontFragment)", function()
		for i = 1, START(N) do
			world:remove(entities[i], Sparse)
		end
	end)
end

do
	TITLE("add/remove 3rd id, entities with 2 components (reference)")
	local world, entities, Frag, Sparse = setup(2)

	local w = mirror.world()
	local id = w:entity()
	local ents = table.create(N) :: {jecs.Entity}
	local comps = {}
	for i = 1, 2 do
		comps[i] = world:component()
	end
	for i = 1, N do
		local e = world:entity()
		for _, c in comps do
			world:set(e, c, i)
		end
		entities[i] = e
	end

	BENCH("add fragmenting", function()
		for i = 1, START(N) do
			world:add(entities[i], Frag)
		end
	end)

	BENCH("remove fragmenting", function()
		for i = 1, START(N) do
			world:remove(entities[i], Frag)
		end
	end)
	
	BENCH("add fragmenting M", function()
		for i = 1, START(N) do
			world:add(entities[i], id)
		end
	end)

	BENCH("remove fragmenting M", function()
		for i = 1, START(N) do
			world:remove(entities[i], id)
		end
	end)

	BENCH("add sparse (DontFragment)", function()
		for i = 1, START(N) do
			world:add(entities[i], Sparse)
		end
	end)

	BENCH("remove sparse (DontFragment)", function()
		for i = 1, START(N) do
			world:remove(entities[i], Sparse)
		end
	end)
end
