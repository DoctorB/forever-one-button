-- Warrior leveling (Data/Leveling.lua): long cooldowns and damage racials
-- only in hard fights (elite or boss, player, 2+ enemies, target 3+ levels
-- above) with the enemy in melee; Reckless Swings only short of rage, above
-- half health, in melee, target not about to die; protection Sunder Armor up
-- to 5 only on elites or in a group, once against an ordinary enemy alone.
local H = dofile("tests/harness/wow.lua")
local ns = H.Boot(nil)

local RAGE = 1
local SPELLS = {[6673] = "Battle Shout", [772] = "Rend", [7386] = "Sunder Armor", [78] = "Heroic Strike",
    [1715] = "Hamstring", [12328] = "Death Wish", [1719] = "Recklessness", [20572] = "Blood Fury",
    [1329555] = "Reckless Swings", [23881] = "Bloodthirst", [2458] = "Berserker Stance"}
for id, name in pairs(SPELLS) do
    H.known[id] = true
    H.spells[id] = {name = name, inRange = true}
end
H.forms = {2458}
H.activeForm = 1
H.talents = {Arms = 0, Fury = 20, Protection = 0}
H.units.player = {level = 30, health = 100, healthMax = 100, power = {[RAGE] = 30}, powerMax = {[RAGE] = 100}}
H.units.target = {health = 100, healthMax = 100, attackable = true, guid = "mob", level = 30}
H.auras.player[6673] = {expirationTime = H.now + 120}
ns.Queue.Build(nil)
H.inCombat = true

local function Ready(id)
    H.Advance(0.5)
    local s = ns.Queue.Build(nil)
    for i = 1, s.count do
        if s.entries[i].id == id then return s.entries[i].ready == true end
    end
    return false
end
local function Melee(inMelee)
    for _, id in ipairs({772, 7386, 1715}) do H.spells[id].inRange = inMelee end
end

-- Death Wish, Recklessness and Blood Fury wait for a hard fight.
for _, id in ipairs({12328, 1719, 20572}) do
    H.Check(not Ready(id), SPELLS[id] .. ": ordinary enemy of the same level, held")
end
H.units.target.classification = "elite"
for _, id in ipairs({12328, 1719, 20572}) do
    H.Check(Ready(id), SPELLS[id] .. ": elite in melee")
end
Melee(false)
for _, id in ipairs({12328, 1719, 20572}) do
    H.Check(not Ready(id), SPELLS[id] .. ": elite out of melee, held")
end
Melee(true)
H.units.target.classification = nil
H.units.target.level = 33
H.Check(Ready(12328), "Death Wish: ordinary enemy 3 levels above")
H.units.target.level = 32
H.Check(not Ready(12328), "Death Wish: ordinary enemy 2 levels above, held")
H.units.target.level = -1
H.Check(Ready(12328), "Death Wish: a ?? level enemy")
H.units.target.level = 30
H.units.target.guid = "Player-1-0000003"
H.units.target.player = true
H.Check(Ready(12328), "Death Wish: a player")
H.units.target.player, H.units.target.guid = nil, "mob"

-- Reckless Swings: short of rage, above half health, in melee.
H.units.player.power[RAGE] = 5
H.Check(Ready(1329555), "Reckless Swings: 5 rage, full health, in melee")
H.units.player.health = 40
H.Check(not Ready(1329555), "Reckless Swings: health 40 %, held")
H.units.player.health = 100
H.units.target.health = 15
H.Check(not Ready(1329555), "Reckless Swings: target nearly dead, held")
H.units.target.health = 100
Melee(false)
H.Check(not Ready(1329555), "Reckless Swings: out of melee, held")
Melee(true)
H.units.player.power[RAGE] = 30
H.Check(not Ready(1329555), "Reckless Swings: 30 rage, held")

-- Thunder Clap on a target just out of melee but within 8 yards (fury list).
H.known[6343], H.spells[6343] = true, {name = "Thunder Clap", inRange = true}
H.Check(not Ready(6343), "one enemy in melee: no Thunder Clap")
local duel, swing = nil, nil
CheckInteractDistance = function(_, index) if index == 3 then return duel end end
C_SwingTimer = {IsTargetWithinSwingRange = function() return swing end}
Melee(false)
H.Check(not Ready(6343), "out of melee, distance unknown: no Thunder Clap")
duel, swing = true, false
H.Check(Ready(6343), "beyond melee, within 8 yards: Thunder Clap")
H.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "c1", 100)
H.Check(not Ready(6343), "right after Charge: no Thunder Clap")
H.Advance(2)
H.Check(Ready(6343), "2 s after Charge: Thunder Clap")
duel = false
H.Check(not Ready(6343), "beyond 8 yards: no Thunder Clap")
Melee(true)
duel, swing = nil, nil
CheckInteractDistance, C_SwingTimer = nil, nil
H.known[6343], H.spells[6343] = nil, nil

-- Protection Sunder Armor: once against an ordinary enemy alone, up to 5 on
-- an elite or in a group.
H.talents = {Arms = 0, Fury = 0, Protection = 20}
H.forms = {2457, 71}
H.activeForm = 2
ns.Trees.Invalidate()
H.Fire("PLAYER_TARGET_CHANGED")
H.Check(Ready(7386), "protection, ordinary enemy: the first Sunder")
H.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "s1", 7386)
H.Check(not Ready(7386), "protection alone, ordinary enemy, 1 stack: no more Sunder")
H.units.target.classification = "elite"
H.Check(Ready(7386), "protection alone, elite, 1 stack: Sunder again")
H.units.target.classification = nil
H.inGroup = true
H.Check(Ready(7386), "protection in a group, ordinary enemy, 1 stack: Sunder again")
H.inGroup = false

H.Done("test_warrior_burst")
