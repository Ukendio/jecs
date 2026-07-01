local jecs = require("@jecs")
local world = jecs.world()

local Transform = world:component()

world:set(Transform, jecs.OnAdd, function(entity, id, data)
	-- Runs after Transform is added and its value is set.
	print(`Transform added to entity {entity}`)
end)

world:set(Transform, jecs.OnRemove, function(entity, id, delete)
	-- Runs before Transform is removed. Its value can still be read here.
	-- delete is true when the entity is being deleted.
	print(`Removing Transform from entity {entity}`)
end)

world:set(Transform, jecs.OnChange, function(entity, id, data)
	-- Runs when world:set updates an existing Transform.
	print(`Transform changed on entity {entity}`)
end)

--[[
	Hooks run inside a world operation. Do not make structural changes to the
	world from inside a OnRemove hook.
	If you have to, use task.defer to schedule the work after the current code returns.
	Do not yield from the hook or any surrounding query loop.

	You can also put the changes in a command buffer and apply them after the
	current world operation and any surrounding query loops have finished.
]]

local Health = world:component()
local Dead = world:component()

world:set(Health, jecs.OnRemove, function(entity: jecs.Entity, id)
	-- world:remove(entity, Dead) -- This is unsafe as it causes re-entrancy.

	task.defer(function()
		-- The entity may have been deleted before this runs.
		if world:contains(entity) then
			world:remove(entity, Dead)
		end
	end)
end)
