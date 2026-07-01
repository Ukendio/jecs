--[[
	Component inheritance lets one component behave like another component.
	In jecs this is expressed with the built-in IsA relationship:

		pair(jecs.IsA, Base)

	When a component has an IsA relationship to a base component, entities with the
	derived component also match the base component. This is resolved at the
	storage level, so world:has, world:get, world:set, world:query, and world:each
	can use the base id directly. A known limitation at the moment is that Base
	cannot use the DontFragment trait.
]]

local jecs = require("@jecs")
local pair = jecs.pair
local world = jecs.world()

local Damage = world:component() :: jecs.Id<number>
local FireDamage = world:component() :: jecs.Id<number>
local BurningFireDamage = world:component() :: jecs.Id<number>

world:add(FireDamage, pair(jecs.IsA, Damage))
world:add(BurningFireDamage, pair(jecs.IsA, FireDamage))

local fireball = world:entity()
world:set(fireball, FireDamage, 25)

print(world:has(fireball, FireDamage)) -- true
print(world:has(fireball, Damage)) -- true
print(world:get(fireball, Damage)) -- 25

-- Transitive inheritance works too. BurningFireDamage IsA FireDamage, and
-- FireDamage IsA Damage, so a BurningFireDamage entity also has Damage.
local burn = world:entity()
world:set(burn, BurningFireDamage, 5)

print(world:has(burn, FireDamage)) -- true
print(world:has(burn, Damage)) -- true
print(world:get(burn, Damage)) -- 5

-- Querying the base component includes entities with derived components.
for entity, damage in world:query(Damage) do
	print(`Entity {entity} has damage {damage}`)
end

--[[
	Adding components does not walk up the inheritance tree. But setting the base
    id on an entity that already inherits it creates an owned override.

    Take the fireball scenario:

    Setting FireDamage did not store a Damage value anywhere. The fireball has
    one number, stored under FireDamage and Damage just becomes an alias for it
    that you can read FireDamage from.
    But when you set Damage directly, it gives the fireball a separate value,
    that the entity owns which overrides the one it inherited. So now Damage
    reads as 40 while DamageDamage keeps 25.
]]

world:set(fireball, Damage, 40)

print(world:get(fireball, FireDamage)) -- 25
print(world:get(fireball, Damage)) -- 40

-- Removing the override reveals the inherited value again.
world:remove(fireball, Damage)

print(world:has(fireball, Damage)) -- true
print(world:get(fireball, Damage)) -- 25
