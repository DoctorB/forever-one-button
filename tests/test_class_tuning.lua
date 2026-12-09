-- Leveling lists of every class (Data/Leveling.lua) and shared engine rules:
-- equipment a spell needs (shield, dagger), long cooldowns in hard fights,
-- Fireball before Frostbolt, Shadow Word: Death only with health to spare,
-- Enhancement Flame Shock in a group or on an elite, feral Bear Form before
-- Cat Form, DoTs kept on a dying elite, healing items the character can use.
local H = dofile("tests/harness/wow.lua")
local ns = H.Boot(nil)

local MANA = 0
H.units.player = {level = 30, health = 100, healthMax = 100, power = {[MANA] = 100}, powerMax = {[MANA] = 100}}
H.units.target = {health = 100, healthMax = 100, attackable = true, guid = "mob", level = 30}
H.inCombat = true

local function Learn(spells)
    for id, name in pairs(spells) do
        H.known[id] = true
        H.spells[id] = {name = name, inRange = true}
    end
end
local function Forget(spells)
    for id in pairs(spells) do H.known[id], H.spells[id] = nil, nil end
end
local function Class(class, talents)
    H.class, H.talents = class, talents
    ns.Trees.Invalidate()
end
local function Build()
    H.Advance(0.5)
    return ns.Queue.Build(nil)
end
local function Ready(id)
    local s = Build()
    for i = 1, s.count do
        if s.entries[i].id == id then return s.entries[i].ready == true end
    end
    return false
end
local function Head()
    local s = Build()
    for i = 1, s.count do
        if s.entries[i].ready then return s.entries[i].id end
    end
    return nil
end

-- Warrior protection: Shield Slam needs a shield.
local WARRIOR = {[23922] = "Shield Slam", [71] = "Defensive Stance"}
Learn(WARRIOR)
H.forms, H.activeForm = {2457, 71}, 2
H.units.player.power = {[1] = 60}
H.units.player.powerMax = {[1] = 100}
Class("WARRIOR", {Arms = 0, Fury = 0, Protection = 20})
H.offHand = {id = 1201, classID = 2, subclassID = 7} -- a one-handed sword
H.Check(not Ready(23922), "no shield: no Shield Slam")
H.offHand = {id = 2129, classID = 4, subclassID = 6}
H.Check(Ready(23922), "shield: Shield Slam")
H.offHand = nil
H.Check(not Ready(23922), "empty off hand: no Shield Slam")
Forget(WARRIOR)
H.forms, H.activeForm = {}, nil

-- Rogue subtlety: Ambush from stealth only with a dagger.
local ROGUE = {[8676] = "Ambush", [1752] = "Sinister Strike"}
Learn(ROGUE)
H.units.player.power = {[3] = 100}
H.units.player.powerMax = {[3] = 100}
Class("ROGUE", {Assassination = 0, Combat = 0, Subtlety = 20})
H.stealthed = true
H.mainHand = {id = 2092, classID = 2, subclassID = 15}
H.Equal(Head(), 8676, "dagger, stealth: Ambush")
H.mainHand = {id = 2488, classID = 2, subclassID = 7}
H.Check(not Ready(8676), "sword, stealth: no Ambush")
H.stealthed = nil
H.mainHand = nil
Forget(ROGUE)

-- Hunter: Rapid Fire waits for a hard fight.
local HUNTER = {[3045] = "Rapid Fire", [3044] = "Arcane Shot"}
Learn(HUNTER)
H.units.player.power = {[MANA] = 100}
H.units.player.powerMax = {[MANA] = 100}
Class("HUNTER", nil)
H.Check(not Ready(3045), "hunter, ordinary enemy: Rapid Fire held")
H.units.target.classification = "elite"
H.Check(Ready(3045), "hunter, elite: Rapid Fire")
H.units.target.classification = nil
Forget(HUNTER)

-- Mage levels 1-3: Fireball until Frostbolt is learned.
local MAGE = {[133] = "Fireball"}
Learn(MAGE)
H.units.player.level = 2
Class("MAGE", nil)
H.Equal(Head(), 133, "mage without Frostbolt: Fireball")
Learn({[116] = "Frostbolt"})
H.Equal(Head(), 116, "Frostbolt learned: Frostbolt first")
H.Check(not Ready(133), "Frostbolt learned: no Fireball in the base list")
Forget({[116] = true, [133] = true})
H.units.player.level = 30

-- Priest: Shadow Word: Death on a dying target only with health to spare.
local PRIEST = {[1309595] = "Shadow Word: Death", [585] = "Smite"}
Learn(PRIEST)
Class("PRIEST", nil)
H.units.target.health = 15
H.Check(Ready(1309595), "target at 15 %, full health: Shadow Word: Death")
H.units.player.health = 30
H.Check(not Ready(1309595), "own health 30 %: no Shadow Word: Death")
H.units.player.health = 100
H.units.target.health = 100
Forget(PRIEST)

-- Enhancement shaman: Flame Shock in a group or on an elite; alone against an
-- ordinary enemy Earth Shock.
local SHAMAN = {[8050] = "Flame Shock", [8042] = "Earth Shock"}
Learn(SHAMAN)
Class("SHAMAN", {Elemental = 0, Enhancement = 20, Restoration = 0})
H.Equal(Head(), 8042, "enhancement alone: Earth Shock, no Flame Shock")
H.Check(not Ready(8050), "enhancement alone: Flame Shock held")
H.inGroup = true
H.Equal(Head(), 8050, "enhancement in a group: Flame Shock first")
H.inGroup = false
H.units.target.classification = "elite"
H.Equal(Head(), 8050, "enhancement, elite: Flame Shock first")
H.units.target.classification = nil
Forget(SHAMAN)

-- Feral druid before Cat Form: Bear Form.
local DRUID = {[5487] = "Bear Form", [8921] = "Moonfire"}
Learn(DRUID)
Class("DRUID", {Balance = 0, ["Feral Combat"] = 11, Restoration = 0})
H.Equal(Build().tree, "feral", "feral talents")
H.Equal(Head(), 5487, "feral without Cat Form: Bear Form first")
Forget(DRUID)

-- DoTs: not started on an ordinary enemy about to die, still on an elite.
local WARLOCK = {[172] = "Corruption", [686] = "Shadow Bolt"}
Learn(WARLOCK)
Class("WARLOCK", nil)
H.units.target.health = 30
H.Check(not Ready(172), "ordinary enemy at 30 %: no Corruption")
H.units.target.classification = "elite"
H.Check(Ready(172), "elite at 30 %: Corruption")
H.units.target.classification = nil
H.units.target.health = 100
Forget(WARLOCK)

-- Healing items: one the character cannot use (level, zone) is skipped.
local items = ns.Data.Consumables.healingItems
H.bags[items[1]], H.bags[items[2]] = 1, 1
H.Equal(ns.Defensives.BestHealingItem(), items[1], "the best item first")
H.unusable[items[1]] = true
H.Equal(ns.Defensives.BestHealingItem(), items[2], "an unusable item is skipped")
H.unusable[items[1]] = nil
H.bags[items[1]], H.bags[items[2]] = nil, nil

H.Done("test_class_tuning")
