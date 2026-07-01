local jecs = require("@jecs")
local world = jecs.world()

local Position = world:component() :: jecs.Id<vector>
local Velocity = world:component() :: jecs.Id<vector>

-- Suppose we have two entities with positions. We can keep their positions
-- together in an array, with their entity ids in another array alongside it.

local e1 = world:entity()
local e2 = world:entity()
world:set(e1, Position, vector.create(10, 20, 30))
world:set(e2, Position, vector.create(40, 50, 60))

--[[
	The storage now looks like this:

	    entities     Position
	    e1           (10, 20, 30)
	    e2           (40, 50, 60)

	Each column is a separate array. The values at a given row belong to the
	entity at that row. Jecs calls this group an archetype. Entities with the
	same component set share an archetype, so a query can match the whole group
	and then walk its columns without checking each entity's components.
]]

-- Now give only e1 a velocity.
world:set(e1, Velocity, vector.create(1, 0, 0))

--[[
	The entities need different columns now, so they live in different archetypes:

	    [Position]                [Position, Velocity]
	    e2: (40, 50, 60)          e1: (10, 20, 30), (1, 0, 0)

	Jecs copies e1's Position into the destination and writes its Velocity there.
	It fills the hole in the old archetype with its last row, which here is e2.
	The entity records are updated to point to their new rows.

	Adding or removing a component can therefore copy values from several
	columns. Updating a value that is already there only writes to its column:
]]

world:set(e1, Position, vector.create(11, 20, 30))

--[[
	To find the destination for that first move, jecs builds the sorted component
	list [Position, Velocity] and looks up the archetype for it. If it doesn't
	exist, jecs allocates its columns and registers it with component indices
	and matching cached queries.

	We don't need to repeat that lookup for every entity making the same move.
	The source archetype remembers the destination under Velocity. This is an
	edge between the two archetypes. The next entity can follow that edge:
]]

world:set(e2, Velocity, vector.create(0, 1, 0))

-- Finding the destination is now a table lookup. Moving the row still copies
-- its component values. The reverse edge is cached too, so removing Velocity
-- takes e1 back to [Position].
world:remove(e1, Velocity)

--[[
	Pairs are component ids too. Changing the target changes the id, so these
	two entities have different component sets even though both use Likes:
]]

local pair = jecs.pair
local Likes = world:entity()
local alice = world:entity()
local bob = world:entity()

local e3 = world:entity()
world:add(e3, pair(Likes, alice)) -- [pair(Likes, alice)]

local e4 = world:entity()
world:add(e4, pair(Likes, bob))   -- [pair(Likes, bob)]

world:add(e3, pair(Likes, bob))  -- [pair(Likes, alice), pair(Likes, bob)]

-- Each distinct combination needs its own archetype. A query matching many
-- combinations has more arrays to visit; see 040_fragmentation.luau.
-- DontFragment uses separate storage; see 044_dont_fragment.luau.
