--!optimize 2
--!native

local jecs = require("@jecs")
local testkit = require("@modules/testkit")
local BENCH, START = testkit.benchmark(10)

local function TITLE(s: string)
	print()
	print(testkit.color.white(s))
end

local pair = jecs.pair
local ChildOf = jecs.ChildOf
local __ = jecs.Wildcard

local N = 2 ^ 10

do
	TITLE(`parents with one child each, {N} parents`)

	local function setup()
		local world = jecs.world()
		local Health = world:component()

		-- Keeps the archetypes and records that every parent shares around.
		local child = world:entity()
		world:set(child, Health, 0)
		world:add(child, pair(ChildOf, world:entity()))

		local parents = table.create(N) :: { jecs.Entity }
		local children = table.create(N) :: { jecs.Entity }
		for i = 1, N do
			parents[i] = world:entity()
			children[i] = world:entity()
			world:set(children[i], Health, i)
		end

		return world, Health, parents, children
	end

	BENCH("parent to a new entity", function()
		local world, _, parents, children = setup()

		for i = 1, START(N) do
			world:add(children[i], pair(ChildOf, parents[i]))
		end
	end)

	BENCH("reparent", function()
		local world, _, parents, children = setup()
		for i = 1, N do
			world:add(children[i], pair(ChildOf, parents[i]))
		end

		for i = 1, START(N) do
			world:add(children[i], pair(ChildOf, parents[i % N + 1]))
		end
	end)

	for _, count in { 0, 1, 20 } do
		BENCH(`delete parent, {count} cached queries`, function()
			local world, Health, parents, children = setup()
			for _ = 1, count do
				world:query(Health):cached()
			end
			for i = 1, N do
				world:add(children[i], pair(ChildOf, parents[i]))
			end

			for i = 1, START(N) do
				world:delete(parents[i])
			end
		end)
	end
end

do
	TITLE("query 100 entities after parents have come and gone")

	for _, count in { 0, 1000, 10000 } do
		local world = jecs.world()
		local Health = world:component()
		for i = 1, 100 do
			world:set(world:entity(), Health, i)
		end

		for i = 1, count do
			local parent = world:entity()
			local child = world:entity()
			world:set(child, Health, i)
			world:add(child, pair(ChildOf, parent))
			world:delete(parent)
		end

		BENCH(`{count} parents`, function()
			for _ = 1, START(100) do
				for _ in world:query(Health) do
				end
			end
		end)
	end
end

do
	TITLE(`read, {N} children`)

	local world = jecs.world()
	local parent = world:entity()
	local children = table.create(N) :: { jecs.Entity }
	for i = 1, N do
		children[i] = world:entity()
		world:add(children[i], pair(ChildOf, parent))
	end

	BENCH("world:parent()", function()
		for i = 1, START(N) do
			world:parent(children[i])
		end
	end)

	BENCH("world:target()", function()
		for i = 1, START(N) do
			world:target(children[i], ChildOf)
		end
	end)

	BENCH("world:has((ChildOf, *))", function()
		for i = 1, START(N) do
			world:has(children[i], pair(ChildOf, __))
		end
	end)

	BENCH("world:children()", function()
		START(N)
		for _ in world:children(parent) do
		end
	end)
end
