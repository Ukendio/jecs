--[[
	The DontFragement trait changes where a component is stored. A regular
	component lives in archetype columns, which means that adding or removing it
	will move the entity to another archetype, moving all of its component values
	over. This can be inefficient when done in high churn situations, which is
	where this DontFragment trait comes in to put the data in a sparse pool
	instead, which does not change the entity's archetype. This makes it trivially
	fast to change components with the trait on the entity at a O(1) time
	complexity. However, it does mean that it will be slower to read the data in
	queries because it needs to check each row whereas with archetypes, you never
	needed to validate each row.

	It is important that you mark the component with this trait before the
	component is ever added to any entity. This same thing applies for all built-in
	traits that are meant to evaluated once and then cached.
]]

local jecs = require("@jecs")
local world = jecs.world()

local Position = world:component<<vector>>()

local Poisoned = world:component<<number>>()
world:add(Poisoned, jecs.DontFragment)

--[[
	From here on the component behaves exactly like any other: add, set,
	get, has and remove all work the same, and so do queries. The trait
	only changes the storage strategy underneath.
]]

local e = world:entity()
world:set(e, Position, vector.create(1, 2, 3))
world:set(e, Poisoned, 5)

assert(world:has(e, Poisoned))
assert(world:get(e, Poisoned) == 5)

world:remove(e, Poisoned)
assert(not world:has(e, Poisoned))

--[[
	Fragmenting (the default) is the right choice for components that are
	added/removed infrequently and read every frame. Queries iterate them as
	contiguous columns, which is the fastest possible layout.

	DontFragment has a bit of a more nuanced usage. It is great when the component
	is added/removed frequently. And it also helps collapsing different invariants
	into a single group so it is great for things like Status effects or one-frame
	flags. But it does make iterating them scale differently in queries.

	It is also important to note that it cannot be the base for
	component inheritance.
]]

local Stunned = world:entity()
world:add(Stunned, jecs.DontFragment)

local ghost = world:entity()
world:add(ghost, Stunned)