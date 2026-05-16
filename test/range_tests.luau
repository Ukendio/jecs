-- Entity-range tests adapted from Flecs (test/api/src/Entity.c and New.c).
-- The point of this file is to make differences between revisions of
-- world:range / world:entity easy to see: run it against the current commit
-- and against a past one, and the PASS/FAIL columns tell you which behavior
-- has changed.
--
-- The contract being tested:
--   1. world:range(begin_, end_) bounds the AUTO-allocator only. Auto-gen ids
--      land in [begin_, end_).
--   2. Explicit world:entity(id) is an escape hatch — accepted anywhere, in
--      or out of range, without poisoning future auto-gen.
--   3. After deleting an in-range entity, the next auto-gen recycles its id
--      (same ECS_ID, incremented generation).
--   4. Deleting an OUT-of-range explicit entity does NOT make its id available
--      for auto-gen recycle. Out-of-range ids stay dead.
--   5. Multiple out-of-range explicits don't break the in-range auto-gen pool.

local jecs = require("@jecs")
local testkit = require("@modules/testkit")

local it = testkit.test()
local TEST, CASE = it.TEST, it.CASE
local CHECK, FINISH = it.CHECK, it.FINISH
local CHECK_EXPECT_ERR = it.CHECK_EXPECT_ERR

local ECS_ID = jecs.ECS_ID
local ECS_GENERATION = jecs.ECS_GENERATION

TEST("range: auto-gen ids land inside [begin, end)", function()
	local world = jecs.world()
	-- range_end must be above the internal component count (~270) so the
	-- pool is non-empty when range is set.
	world:range(10000, 20000)
	for _ = 1, 50 do
		local e = world:entity()
		CHECK(ECS_ID(e) >= 10000)
		CHECK(ECS_ID(e) < 20000)
	end
end)

TEST("range: auto-gen errors when the pool is exhausted", function()
	local world = jecs.world()
	-- range_end is exclusive; this leaves a tiny pool above the initial
	-- internal component count, so we'll exhaust it quickly.
	world:range(0, world.entity_index.max_id + 3)
	world:entity()
	world:entity()
	CHECK_EXPECT_ERR(function()
		-- Three mints exhausts the pool; the fourth must error.
		world:entity()
	end)
end)

TEST("range: explicit id INSIDE range advances max_id", function()
	local world = jecs.world()
	world:range(0, 10000)
	local e = world:entity(500)
	CHECK(e == 500)
	-- After an in-range explicit claim, auto-gen resumes ABOVE that id.
	local auto = world:entity()
	CHECK(ECS_ID(auto) > 500)
	CHECK(ECS_ID(auto) < 10000)
end)

TEST("range: explicit id OUTSIDE range is accepted (escape hatch)", function()
	local world = jecs.world()
	world:range(10000, 20000)
	local oob = world:entity(50000)
	CHECK(oob == 50000)
	CHECK(world:contains(oob))
	-- Auto-gen must continue inside [10000, 20000) even after an out-of-range
	-- claim. A past version that bumped max_id to 50000 would trip the range
	-- assertion here.
	local auto = world:entity()
	CHECK(ECS_ID(auto) >= 10000)
	CHECK(ECS_ID(auto) < 20000)
	CHECK(world:contains(auto))
end)

TEST("range: many out-of-range explicits don't poison auto-gen", function()
	local world = jecs.world()
	world:range(0, 1000)
	world:entity(5000)
	world:entity(7500)
	world:entity(12345)
	local a = world:entity()
	local b = world:entity()
	local c = world:entity()
	CHECK(ECS_ID(a) < 1000)
	CHECK(ECS_ID(b) < 1000)
	CHECK(ECS_ID(c) < 1000)
	CHECK(ECS_ID(a) ~= ECS_ID(b))
	CHECK(ECS_ID(b) ~= ECS_ID(c))
end)

TEST("range: in-range delete recycles id with bumped generation", function()
	local world = jecs.world()
	world:range(0, 1000)
	local e = world:entity()
	local id, gen = ECS_ID(e), ECS_GENERATION(e)
	world:delete(e)
	CHECK(not world:contains(e))
	local recycled = world:entity()
	CHECK(ECS_ID(recycled) == id)
	CHECK(ECS_GENERATION(recycled) == gen + 1)
end)

TEST("range: in-range recycle still works AFTER an out-of-range explicit", function()
	-- This is the case the original code got wrong: the OOB inflates
	-- alive_count past max_id, the recycle-guard `alive_count < max_id` then
	-- returns false on every subsequent call, and the next mint silently
	-- overwrites the dead slot rather than reusing it.
	local world = jecs.world()
	world:range(0, 1000)
	world:entity(5000)
	local a = world:entity()
	local _ = world:entity()
	world:delete(a)
	local recycled = world:entity()
	CHECK(ECS_ID(recycled) == ECS_ID(a))
	CHECK(ECS_GENERATION(recycled) == ECS_GENERATION(a) + 1)
	CHECK(world:contains(recycled))
	-- And the OOB stays alive through all of this.
	CHECK(world:contains(5000))
end)

TEST("range: out-of-range deletes do NOT pollute the auto-gen pool", function()
	-- Mirrors the existing 'delete outside partitioned range' test from
	-- tests.luau: a deleted out-of-range explicit must not be handed out
	-- by the next auto-gen call.
	local world = jecs.world()
	world:range(1000, 5000)
	local server_id = 271 -- pretend this came from another world
	local e = world:entity(server_id)
	world:delete(e)
	local next_auto = world:entity()
	CHECK(ECS_ID(next_auto) ~= server_id)
	CHECK(ECS_ID(next_auto) >= 1000)
	CHECK(ECS_ID(next_auto) < 5000)
end)

TEST("range: claiming an already-alive id is a no-op", function()
	local world = jecs.world()
	world:range(0, 1000)
	local e1 = world:entity(500)
	local e2 = world:entity(500)
	CHECK(ECS_ID(e1) == ECS_ID(e2))
	CHECK(world:contains(e1))
end)

TEST("range: non-zero begin pre-populates and explicit claim works there", function()
	local world = jecs.world()
	world:range(500, 1000)
	-- A pre-populated slot can be claimed explicitly.
	-- We pick an id < range_begin to exercise the pre-pop branch.
	local low = world:entity(250)
	CHECK(low == 250)
	CHECK(world:contains(low))
	-- Auto-gen starts past range_begin.
	local auto = world:entity()
	CHECK(ECS_ID(auto) > 500)
	CHECK(ECS_ID(auto) < 1000)
end)

TEST("range: components and pairs work normally inside the range", function()
	local world = jecs.world()
	world:range(0, 1000)
	local A = world:component()
	local B = world:component()
	local e = world:entity()
	world:set(e, A, "hello")
	world:add(e, jecs.pair(B, e))
	CHECK(world:get(e, A) == "hello")
	CHECK(world:has(e, jecs.pair(B, e)))
end)

TEST("range: delete + recycle preserves the generation chain across reuses", function()
	local world = jecs.world()
	world:range(0, 1000)
	local e = world:entity()
	local id = ECS_ID(e)
	for gen = 0, 5 do
		CHECK(ECS_GENERATION(e) == gen)
		world:delete(e)
		e = world:entity()
		CHECK(ECS_ID(e) == id)
	end
end)

return FINISH()
 1000)
	local e = world:entity()
	local id = ECS_ID(e)
	for gen = 0, 5 do
		CHECK(ECS_GENERATION(e) == gen)
		world:delete(e)
		e = world:entity()
		CHECK(ECS_ID(e) == id)
	end
end)

return FINISH()
