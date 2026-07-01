--[[
	One common occurrence in games is the churn of entities with the same set of
	components. For example, when a projectile is destroyed, it spawns another, and
	both would use the same archetype.
	If we had destroyed that archetype when it became empty. It would mean we have
	to rebuild the next time we create a projectile

	However, unfortunately as jecs takes a rather aggressive approach to caching it
	can quickly turn back to bite us in the behind, especially when a game has
	elapsed for a long time.

	Sometimes people create archetypes that never get occupied again whether by
	pure chance or with intent and this becomes rather problematic as we do not
	opportunistically or incrementally look for memory that can be compacted.
	Because the generalized system that would have to be imposed would be far too
	steep for the runtime performance to handle, let alone be accurate to the most
	efficient intervals or rather sync points for a specific game.

	In this library, we have a different convention that helps with compacting
	memory, in a way that has no intrusive performance cost.

	That facility is called `world:cleanup()`. This method allows you to reclaim
	that unused storage when you choose. It destroys empty archetypes, compacts the
	memory for the world's component_index, entity_index, archetypes_map, etc.
]]

local jecs = require("@jecs")
local world = jecs.world()
local Projectile = world:entity()
local Expired = world:entity()

local projectile = world:entity()
world:add(projectile, Projectile)
world:add(projectile, Expired)

local function remove_expired_projectiles()
	for entity in world:query(Projectile, Expired) do
		world:delete(entity)
	end
end

--[[
	The projectile system does not need to decide when to reclaim archetypes.
	Neither does every other system that adds or removes components. We can make
	that decision once, where we call the systems.

	A game loop gives us a convenient place: after all the systems for a frame
	have returned, we know they have finished using the world's storage. We can
	put cleanup there:
]]

remove_expired_projectiles()
-- Run the rest of the frame's systems here.
world:cleanup()

--[[
	You choose how often to do this. Cleanup walks the world's archetypes and
	component caches, so it has a cost of its own. It may be wiser to instead do it
	inbetween rounds or after unloading a level may be a better time. Waiting
	longer keeps more storage available for reuse.

	Wherever you put it, finish all iteration and world operations first. Do not
	call cleanup inside a query loop or a world callback, or resume an iterator
	that was active when cleanup ran. Cleanup relies on this; it does not check
	for it at runtime.
]]
