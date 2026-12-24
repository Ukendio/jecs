--!optimize 2
--!native

local jecs = require("@jecs")
local testkit = require("@modules/testkit")
local color = testkit.color
local BENCH, START = testkit.benchmark(10)

local function TITLE(s: string)
	print()
	print(color.white(s))
end

math.randomseed(42)

local N = 2 ^ 16
local REPS = 3
local DontFragment = jecs.DontFragment

do
	TITLE(color.white_underline(`regular query (fragmenting), {N} entities`))

	local world = jecs.world()
	local Base = world:component()
	local X = world:component()
	local Y = world:component()

	for i = 1, N do
		local e = world:entity()
		world:set(e, Base, i)
		if i <= N // 2 then
			world:set(e, X, i)
		end
		if i <= N // 4 then
			world:set(e, Y, i)
		end
	end

	BENCH(`1 term, all match ({N} rows)`, function()
		for _ = 1, START(REPS) do
			for _ in world:query(Base) do
			end
		end
	end)

	BENCH(`1 term, half match ({N // 2} rows)`, function()
		for _ = 1, START(REPS) do
			for _ in world:query(X) do
			end
		end
	end)

	BENCH(`2 terms, quarter match ({N // 4} rows)`, function()
		for _ = 1, START(REPS) do
			for _ in world:query(X, Y) do
			end
		end
	end)

	BENCH(`1 term + without, scanned {N}, matched {N // 2}`, function()
		for _ = 1, START(REPS) do
			for _ in world:query(Base):without(X) do
			end
		end
	end)
end

do
	TITLE(color.white_underline(`DontFragment query (sparse), {N} entities`))

	local world = jecs.world()
	local Base = world:component()
	local A = world:component()
	world:add(A, DontFragment)
	local B = world:component()
	world:add(B, DontFragment)
	local Eighth = world:component()

	for i = 1, N do
		local e = world:entity()
		world:set(e, Base, i)
		if i <= N // 2 then
			world:set(e, A, i)
		end
		if i <= N // 4 then
			world:set(e, B, i)
		end
		if i <= N // 8 then
			world:set(e, Eighth, i)
		end
	end

	BENCH(`1 term, half match ({N // 2} rows)`, function()
		for _ = 1, START(REPS) do
			for _ in world:query(A) do
			end
		end
	end)

	BENCH(`2 terms A,B: scan A, scanned {N // 2}, matched {N // 4}`, function()
		for _ = 1, START(REPS) do
			for _ in world:query(A, B) do
			end
		end
	end)

	BENCH(`2 terms B,A: scan B, scanned {N // 4}, matched {N // 4}`, function()
		for _ = 1, START(REPS) do
			for _ in world:query(B, A) do
			end
		end
	end)

	BENCH(`1 term + without(DF), scanned {N // 2}, matched {N // 2 - N // 4}`, function()
		for _ = 1, START(REPS) do
			for _ in world:query(A):without(B) do
			end
		end
	end)

	BENCH(`1 term + without(fragmenting), scanned {N // 2}, matched {N // 2 - N // 8}`, function()
		for _ = 1, START(REPS) do
			for _ in world:query(A):without(Eighth) do
			end
		end
	end)
end

do
	TITLE(color.white_underline(`mixed fragmenting + DontFragment, {N} entities`))

	local world = jecs.world()
	local Base = world:component()
	local Frag = world:component()
	local A = world:component()
	world:add(A, DontFragment)
	local Rare = world:component()
	world:add(Rare, DontFragment)

	for i = 1, N do
		local e = world:entity()
		world:set(e, Base, i)
		if i <= N // 2 then
			world:set(e, Frag, i)
			world:set(e, A, i)
		end
		if i <= N // 64 then
			world:set(e, Rare, i)
		end
	end

	BENCH(`Frag, A: archetypes ({N // 2} rows)`, function()
		for _ = 1, START(REPS) do
			for _ in world:query(Frag, A) do
			end
		end
	end)

	BENCH(`A, Frag: sparse pool ({N // 2} rows)`, function()
		for _ = 1, START(REPS) do
			for _ in world:query(A, Frag) do
			end
		end
	end)

	BENCH(`Frag, Rare: archetypes, scanned {N // 2}, matched {N // 64}`, function()
		for _ = 1, START(REPS) do
			for _ in world:query(Frag, Rare) do
			end
		end
	end)

	BENCH(`Rare, Frag: sparse pool, scanned {N // 64}, matched {N // 64}`, function()
		for _ = 1, START(REPS) do
			for _ in world:query(Rare, Frag) do
			end
		end
	end)

	BENCH(`fragmenting term, without(DF), scanned {N}, matched {N // 2}`, function()
		for _ = 1, START(REPS) do
			for _ in world:query(Base):without(A) do
			end
		end
	end)
end

do
	TITLE(color.white_underline(`3/4-term specialized iterators, {N} entities`))

	local world = jecs.world()
	local F1 = world:component()
	local F2 = world:component()
	local A = world:component()
	world:add(A, DontFragment)
	local B = world:component()
	world:add(B, DontFragment)
	local C = world:component()
	world:add(C, DontFragment)
	local D = world:component()
	world:add(D, DontFragment)

	for i = 1, N do
		local e = world:entity()
		if i <= N // 2 then
			world:set(e, F1, i)
			world:set(e, A, i)
		end
		if i <= N // 4 then
			world:set(e, F2, i)
			world:set(e, B, i)
		end
		if i <= N // 8 then
			world:set(e, C, i)
		end
		if i <= N // 16 then
			world:set(e, D, i)
		end
	end

	BENCH(`df_only A,B,C: scan A, scanned {N // 2}, matched {N // 8}`, function()
		for _ = 1, START(REPS) do
			for _ in world:query(A, B, C) do
			end
		end
	end)

	BENCH(`df_only A,B,C,D: scan A, scanned {N // 2}, matched {N // 16}`, function()
		for _ = 1, START(REPS) do
			for _ in world:query(A, B, C, D) do
			end
		end
	end)

	BENCH(`A,F1,F2: sparse pool, scanned {N // 2}, matched {N // 4}`, function()
		for _ = 1, START(REPS) do
			for _ in world:query(A, F1, F2) do
			end
		end
	end)

	BENCH(`A,B,F1: sparse pool, scanned {N // 2}, matched {N // 4}`, function()
		for _ = 1, START(REPS) do
			for _ in world:query(A, B, F1) do
			end
		end
	end)

	BENCH(`F1,A,B: archetypes, scanned {N // 2}, matched {N // 4}`, function()
		for _ = 1, START(REPS) do
			for _ in world:query(F1, A, B) do
			end
		end
	end)

	BENCH(`F1,A,B,C: archetypes, scanned {N // 2}, matched {N // 8}`, function()
		for _ = 1, START(REPS) do
			for _ in world:query(F1, A, B, C) do
			end
		end
	end)
end

do
	TITLE(color.white_underline(`generic conjunctive iterators, {N} entities`))

	local world = jecs.world()
	local F1 = world:component()
	local F2 = world:component()
	local A = world:component()
	world:add(A, DontFragment)
	local B = world:component()
	world:add(B, DontFragment)
	local C = world:component()
	world:add(C, DontFragment)
	local D = world:component()
	world:add(D, DontFragment)

	for i = 1, N do
		local e = world:entity()
		if i <= N // 2 then
			world:set(e, F1, i)
			world:set(e, A, i)
		end
		if i <= N // 4 then
			world:set(e, F2, i)
			world:set(e, B, i)
		end
		if i <= N // 8 then
			world:set(e, C, i)
		end
		if i <= N // 16 then
			world:set(e, D, i)
		end
	end

	BENCH(`A,F1,F2,B,C: sparse pool, scanned {N // 2}, matched {N // 8}`, function()
		for _ = 1, START(REPS) do
			for _ in world:query(A, F1, F2, B, C) do
			end
		end
	end)

	BENCH(`F1,A,B,C,F2: archetypes, scanned {N // 2}, matched {N // 8}`, function()
		for _ = 1, START(REPS) do
			for _ in world:query(F1, A, B, C, F2) do
			end
		end
	end)

	BENCH(`A,F1,F2 without(D): sparse pool, scanned {N // 2}, matched {N // 4 - N // 16}`, function()
		for _ = 1, START(REPS) do
			for _ in world:query(A, F1, F2):without(D) do
			end
		end
	end)

	BENCH(`F1,F2,A with(B): archetypes, scanned {N // 4}, matched {N // 4}`, function()
		for _ = 1, START(REPS) do
			for _ in world:query(F1, F2, A):with(B) do
			end
		end
	end)
end
