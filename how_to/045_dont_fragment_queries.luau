--[[
	Queries are allowed to freely mix what kind of terms you want to use, whether
	they are fragmenting or not. But the performance can vary depending on which
	term comes first Queries that mix fragmenting and DontFragment terms freely,
	but WHICH term comes first decides and you as a competent programmer must
	evaluate for your own game what actually works best for each system on a case
	by case basis

	When you put the first term as fragmenting, the query walks matching archetypes
	as usual and every DontFragment term becomes a per-ropw probe into its pool.

	However, when it is non-fragmenting, i.e. uses the DontFragment trait, the
	query then instead walks the pool first and every fragmenting term is then
	checked by looking at hte currently iterated entity's archetype

	Generally you want to put the term that matches the FEWEST entities first and
	the query scans only those. If the query is only composed of non-fragmenting
	terms then it is capable of selecting the smallest pool automatically.
]]

local jecs = require("@jecs")
local world = jecs.world()

local Model = world:component() :: jecs.Id<number>

local Burning = world:component() :: jecs.Id<number>
world:add(Burning, jecs.DontFragment)

for i = 1, 1000 do
	local e = world:entity()
	world:set(e, Model, i)
	if i <= 10 then
		world:set(e, Burning, i)
	end
end

--[[
	Both of these return the same ten entities. The first scans all 1000
	rows of the Model archetypes and probes Burning on each; the second
	scans only the ten entities in Burning's pool and looks each one's
	Model up from its archetype. When the sparse pool is rare, leading
	with it is dramatically cheaper.
]]

local n = 0
for _ in world:query(Model, Burning) do -- scan archetypes: 1000 scanned
	n += 1
end
assert(n == 10)

n = 0
for _ in world:query(Burning, Model) do -- scan pool: 10 scanned
	n += 1
end
assert(n == 10)

--[[
	The same rule applies between two DontFragment terms: the first
	term's pool is walked, the rest are probed. Reorder so the smallest
	pool leads.
]]

local Frozen = world:component()
world:add(Frozen, jecs.DontFragment)

for entity, heat in world:query(Burning, Model):without(Frozen) do
	-- burning entities that are not also frozen
end

--[[
	Relationship pairs whose relation uses the DontFragment trait are stored
	sparsely too, one pool per concrete pair, so adding pair(Targeting, enemy) for
	a thousand enemies creates a thousand small pools instead of a thousand
	archetypes. Such pairs can be queried three ways:
]]

local Targeting = world:component<<number>>()
world:add(Targeting, jecs.DontFragment)

local dummy = world:entity()
local hunter = world:entity()
world:set(hunter, jecs.pair(Targeting, dummy), 99)

n = 0
for entity, threat in world:query(jecs.pair(Targeting, jecs.Wildcard)) do
	assert(threat == 99)
	n += 1
end
assert(n == 1)

assert(world:target(hunter, Targeting) == dummy)
