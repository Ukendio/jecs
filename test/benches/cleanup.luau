local jecs = require("@jecs")
local testkit = require("@modules/testkit")

local BENCH, START = testkit.benchmark()

local function TITLE(s: string)
	print()
	print(testkit.color.white(s))
end

local REPS = 11

local function setup(count: number, stride: number)
	local world = jecs.world()
	local tag = world:entity()
	local query = world:query(tag):cached()
	local ids = table.create(count) :: { jecs.Entity }

	for i = 1, count do
		local id = world:entity()
		world:add(id, world:entity())
		world:add(id, tag)
		ids[i] = id
	end

	-- Remove intermediate archetypes created during setup.
	world:cleanup()
	for i = 1, count, stride do
		world:delete(ids[i])
	end

	return world, query:archetypes()
end

for _, count in { 64, 512, 1024 } do
	TITLE(`world:cleanup(), {count} cached archetypes`)

	for _, stride in { count, 2, 1 } do
		local removed = count / stride
		local worlds = table.create(REPS) :: { jecs.World }
		local caches = {}

		-- Each pass needs its own world because cleanup consumes the empty archetypes.
		for i = 1, REPS do
			worlds[i], caches[i] = setup(count, stride)
		end

		BENCH(`remove {removed} of {count}`, function()
			for i = 1, START(REPS) do
				worlds[i]:cleanup()
			end
		end)

		for _, cache in caches do
			assert(#cache == count - removed)
		end
	end
end
