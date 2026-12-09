-- SPDX-License-Identifier: GPL-3.0-or-later
-- Copyright (c) 2026 DoctorB
--
-- Forever One Button: leveling priority lists (levels 1-59), one per class
-- talent tree, in the format of Data/Rotations.lua (entries {id, gates},
-- rank-1 IDs, contexts st / aoe). The imported lists model level-60
-- characters; these follow the abilities a character learns while leveling.
-- An entry the character does not know yet is skipped, so a list grows with
-- the character. `base` is used for a tree without its own list.
-- Written for Forever One Button; IDs are checked against the class
-- abilities of the imported data (tests/test_leveling.lua).
local _, ns = ...
ns.Data = ns.Data or {}

-- Gate helpers: plain tables, as in the imported data.
local function buffMissing(id, dur) return {t = "buff", id = id, dur = dur, neg = true} end
local function dot(id) return {t = "dot", id = id} end
local function rageAtLeast(n) return {t = "power", res = "rage", op = ">=", n = n} end
local function rageBelow(n) return {t = "power", res = "rage", op = "<", n = n} end
local function manaAtLeast(pct) return {t = "power", res = "mana", op = ">=", n = pct, ispct = true} end
local function manaBelow(pct) return {t = "power", res = "mana", op = "<", n = pct, ispct = true} end
local function energyAtLeast(n) return {t = "power", res = "energy", op = ">=", n = n} end
local function targetsAtLeast(n) return {t = "targets", op = ">=", n = n} end
local function execute(pct) return {t = "execute", op = "<", pct = pct or 20} end
local function targetAtLeast(pct) return {t = "execute", op = ">=", pct = pct} end
local function elite() return {t = "elite"} end
local function hard() return {t = "hard"} end
-- "dagger" in the main hand, "shield" in the off hand; unknown does not block.
local function equipped(kind) return {t = "equip", kind = kind} end
local function healthAbove(pct) return {t = "health", op = ">", pct = pct} end
local function healthBelow(pct) return {t = "health", op = "<", pct = pct} end
local function combo(op, n) return {t = "resource", res = "combo_points", op = op, n = n} end
local function unknown(id) return {t = "known", id = id, neg = true} end
local function stacksBelow(id, n) return {t = "stack", id = id, op = "<", n = n, tgt = true} end
local function near(yards) return {t = "near", n = yards} end
local function totemDown(slot) return {t = "totem", slot = slot, neg = true} end
local function onCooldown(id) return {t = "cd", id = id, neg = true} end
local function stealthed() return {t = "stealth"} end
local function fleeing() return {t = "fleeing"} end
local function castAgo(id, seconds) return {t = "since", id = id, op = ">=", n = seconds} end
-- Leave `keep` rage for Shield Bash after paying `cost`, against a kind of
-- target seen casting (owner request 2026-11-15: 12 of 26 enemy casts in
-- combat went uninterrupted for lack of rage).
local function bashRage(cost) return {t = "reserve", id = 72, res = "rage", n = cost + 10} end
local function inGroup() return {t = "group"} end
local function loose() return {t = "loose"} end
local function notPlayer() return {t = "player", neg = true} end
local function freeAtLeast(n) return {t = "free", op = ">=", n = n} end
local function again(entry) entry.again = true; return entry end
local function any(...) return {t = "any", g = {...}} end
local function all(...) return {t = "all", g = {...}} end
local function e(id, ...) return {id = id, gates = {...}} end

-- Long cooldowns and damage racials, every class: hard fights only (an
-- elite or boss, a player, 2 or more enemies, a target 3 or more levels
-- above); melee builds also wait for the enemy in melee.
local RACIAL_IDS = {
    20572,                                     -- Blood Fury
    20554,                                     -- Berserking
    1259799,                                   -- Elune's Light
    1259813,                                   -- Eureka!
}
local function Racials(melee)
    local out = {}
    for i, id in ipairs(RACIAL_IDS) do
        out[i] = melee and e(id, hard(), near(5)) or e(id, hard())
    end
    return out
end
local RANGED_RACIALS = Racials(false)

-- Warrior ----------------------------------------------------------------
local BATTLE_SHOUT = e(6673, buffMissing(6673, 120))
local BLOODRAGE = e(2687, rageBelow(30), healthAbove(50))
-- Long cooldowns and damage racials: hard fights only (elites, bosses,
-- players, 2 or more enemies, a target 3 or more levels above), with the
-- enemy in melee, so they are not spent running in or on an easy kill.
local function burst(id) return e(id, hard(), near(5)) end
local RACIALS = Racials(true)
-- Reckless Swings (Forever Fury talent, costs health): only short of rage,
-- above half health, with the enemy in melee and not about to die.
local RECKLESS_SWINGS = e(1329555, rageBelow(10), healthAbove(50), near(5), targetAtLeast(20))
-- Heroic Strike: early, whenever affordable (it comes after Rend, Sunder and
-- Thunder Clap in the lists); once Bloodthirst or Mortal Strike is known,
-- only the excess. In game (2026-10-16, level 13) a 20-rage threshold left
-- the queue waiting with 15-19 rage.
local HEROIC_STRIKE = e(78, any(all(unknown(23881), unknown(12294)), rageAtLeast(45)))
-- Hamstring on a target running away (owner request, 2026-11-06): a fleeing
-- humanoid comes back with friends. Once per flight: the slow lasts 15 s.
local HAMSTRING = e(1715, fleeing(), castAgo(1715, 10))
-- Thunder Clap on a target just out of melee but surely within 8 yards (it
-- runs away, or you are still closing in): nothing else reaches it there.
-- Not in the 1.5 s after Charge or Intercept, which carry you in anyway.
local function beyondMelee() return {t = "near", n = 5, neg = true, strict = true} end
local function within8() return {t = "near", n = 8, strict = true} end
local THUNDER_CLAP_REACH = all(any(beyondMelee(), fleeing()), within8(), castAgo(100, 1.5), castAgo(20252, 1.5))
-- Defensive Stance only with little rage left: a log of 2026-11-15 (15
-- protection fights) showed the stance taken 0.1 s after Charge from Battle
-- Stance, before the Charge rage was spent, and the first attack 1.1 s
-- later. Below 5 the swap costs almost nothing; above, Rend, Sunder or a
-- shout spend it in Battle Stance first. Not in the first 1.5 s after
-- Charge either: the second log of 2026-11-15 showed the stance on the pixel
-- 13 ms after Charge, read with the rage still at 0 from before the pull.
local DEFENSIVE_STANCE = e(71, buffMissing(71), rageBelow(5), castAgo(100, 1.5))
-- Protection against players (owner request 2026-11-25, PvP in battlegrounds
-- and in the open world). Forever data (SpellShapeshift, builds 70959 and
-- 71091): Hamstring needs Battle or Berserker Stance, Disarm Defensive
-- Stance. Hamstring: Battle Stance, Hamstring, at once back to Defensive
-- Stance; only on a target surely a player and surely in melee, once every
-- 12 s, and only when the stance change keeps at least the 10 rage of
-- Hamstring and loses at most 10 (Tactical Mastery). Back to Defensive
-- Stance right after Hamstring, or 2 s after the change when Hamstring could
-- not be pressed (the player ran out of reach). Disarm on a melee class
-- player while the player's health is below 60 %.
local function playerSure() return {t = "player", strict = true} end
local function meleeSure() return {t = "near", n = 5, strict = true} end
local function recent(id, seconds) return {t = "since", id = id, op = "<", n = seconds} end
local DISARM_CLASSES = {WARRIOR = true, ROGUE = true, PALADIN = true, SHAMAN = true}
local PVP_DEFENSIVE_BACK = e(71, buffMissing(71), recent(2457, 15), any(recent(1715, 3), castAgo(2457, 2)))
local PVP_HAMSTRING = e(1715, playerSure(), castAgo(1715, 12))
-- Not with Heroic Strike or Cleave queued: the swing spends the rage, and
-- Hamstring then waits in Battle Stance (2 swaps of 66 in the log of
-- 2026-11-25).
local function notQueued(id) return {t = "queued", id = id, neg = true} end
local PVP_BATTLE_STANCE = e(2457, playerSure(), meleeSure(), castAgo(1715, 12), castAgo(2457, 12),
    {t = "stanceRage", need = 10, lose = 10}, notQueued(78), notQueued(845))
local PVP_DISARM = e(676, playerSure(), {t = "class", set = DISARM_CLASSES}, healthBelow(60), bashRage(20))
-- The usual Defensive Stance entry comes second (`again`) after the return.
DEFENSIVE_STANCE.again = true
-- Concussion Blow (protection talent, 5 s stun, 45 s cooldown, any
-- stance; owner request 2026-12-07: never suggested in battlegrounds, pressed
-- by hand). On a player surely in melee, on cooldown; against creatures on
-- elites only (Leveling protection list).
local PVP_CONCUSSION = e(12809, playerSure(), meleeSure(), bashRage(15))
local PVP_HEAD = {PVP_DEFENSIVE_BACK, PVP_HAMSTRING, PVP_DISARM, PVP_CONCUSSION, PVP_BATTLE_STANCE}
-- Group tanking (protection). Taunt (no rage, 10 s cooldown) only when the
-- threat reading says the target attacks someone else. Never on a player:
-- a battleground is a group too, and a taunt does nothing to a player
-- (owner decision 2026-11-22, after a Warsong Gulch log).
local TAUNT = e(355, inGroup(), loose(), notPlayer())
-- Shield Block: the imported data files it as mitigation, which the queue
-- leaves out; `rotation` keeps it in this list.
local SHIELD_BLOCK = e(2565, inGroup(), any(elite(), targetsAtLeast(2)), equipped("shield"), bashRage(10))
SHIELD_BLOCK.rotation = true
-- Sunder Armor kept up for threat after 5 stacks: a second entry, used only
-- when the first (up to 5) waits (Engine/Queue.lua `again`). Not on a
-- player: there is no threat to hold.
local SUNDER_THREAT = e(7386, inGroup(), notPlayer(), bashRage(15))
-- Sunder Armor up to 5 stacks, never on a player (owner decisions
-- 2026-11-22: in the first Warsong Gulch log Sunder took about half the
-- rage spent; once per player it still opened 29 of the fights against a
-- new player in the fifth battleground). The rage goes to Revenge, Rend
-- and Heroic Strike. Five only on elites and bosses or in a group, where
-- the fight lasts; alone against an ordinary enemy one application.
local SUNDER_STACKS = e(7386, stacksBelow(7386, 5), any(elite(), inGroup(), stacksBelow(7386, 1)),
    notPlayer(), bashRage(15))
SUNDER_THREAT.again = true
-- Enemies on someone else in the group (owner request 2026-11-16, e.g. four
-- mobs with one targeted): threat on all of them without a target change.
-- Challenging Shout (level 26) from 2 of them; Thunder Clap and
-- Demoralizing Shout first in the list from 1, Demoralizing Shout also
-- while its debuff is up (`refresh`), at most every 6 s. The usual Thunder
-- Clap and Demoralizing Shout entries are their `again` entries.
local CHALLENGING_SHOUT = e(1161, inGroup(), freeAtLeast(2))
local THUNDER_CLAP_FREE = e(6343, any(all(inGroup(), freeAtLeast(1)), THUNDER_CLAP_REACH), bashRage(20))
local DEMO_SHOUT_FREE = e(1160, inGroup(), freeAtLeast(1), castAgo(1160, 6), bashRage(10))
DEMO_SHOUT_FREE.refresh = true
local WARRIOR_AOE_HEAD = {
    BATTLE_SHOUT, BLOODRAGE,
    e(6343, targetsAtLeast(2)),           -- Thunder Clap
    e(1160, targetsAtLeast(2), dot(1160)), -- Demoralizing Shout
    e(1680),                               -- Whirlwind
    e(845, rageAtLeast(20)),               -- Cleave
}
local warrior = {
    arms = {
        st = {
            HAMSTRING, e(6343, THUNDER_CLAP_REACH), -- Thunder Clap
            BATTLE_SHOUT, BLOODRAGE,
            RACIALS[1], RACIALS[2], RACIALS[3], RACIALS[4],
            e(12292, targetsAtLeast(2), near(5)), -- Sweeping Strikes
            e(5308, execute()),                -- Execute
            e(7384),                           -- Overpower (after a dodge)
            e(12294),                          -- Mortal Strike
            e(772, dot(772)),                  -- Rend
            e(7386, stacksBelow(7386, 1)),     -- Sunder Armor, once
            e(1680, targetsAtLeast(2)),        -- Whirlwind
            again(e(6343, targetsAtLeast(2))), -- Thunder Clap
            e(845, targetsAtLeast(2), rageAtLeast(30)), -- Cleave
            HEROIC_STRIKE,
            e(1240193, rageAtLeast(40)),       -- Slam
            e(2457, buffMissing(2457)),        -- Battle Stance
        },
        aoe = {
            HAMSTRING, WARRIOR_AOE_HEAD[1], WARRIOR_AOE_HEAD[2],
            RACIALS[1], RACIALS[2], RACIALS[3], RACIALS[4],
            e(12292, near(5)),                 -- Sweeping Strikes
            WARRIOR_AOE_HEAD[3], WARRIOR_AOE_HEAD[4],
            e(5308, execute()), e(12294), WARRIOR_AOE_HEAD[5], WARRIOR_AOE_HEAD[6],
            e(7384), e(772, dot(772)), HEROIC_STRIKE,
            e(2457, buffMissing(2457)),
        },
    },
    fury = {
        st = {
            HAMSTRING, e(6343, THUNDER_CLAP_REACH), -- Thunder Clap
            BATTLE_SHOUT, BLOODRAGE, RECKLESS_SWINGS,
            RACIALS[1], RACIALS[2], RACIALS[3], RACIALS[4],
            burst(12328),                      -- Death Wish
            burst(1719),                       -- Recklessness (Berserker Stance)
            e(5308, execute()),                -- Execute
            e(23881),                          -- Bloodthirst
            e(1680, onCooldown(23881)),        -- Whirlwind while Bloodthirst cools down
            e(7384),                           -- Overpower (after a dodge, Battle Stance)
            e(772, dot(772)),                  -- Rend
            e(7386, stacksBelow(7386, 1)),     -- Sunder Armor, once
            again(e(6343, targetsAtLeast(2))), -- Thunder Clap
            e(845, targetsAtLeast(2), rageAtLeast(30)), -- Cleave
            HEROIC_STRIKE,
            e(2458, buffMissing(2458)),        -- Berserker Stance (Battle Stance until learned)
        },
        aoe = {
            HAMSTRING, WARRIOR_AOE_HEAD[1], WARRIOR_AOE_HEAD[2], RECKLESS_SWINGS,
            RACIALS[1], RACIALS[2], RACIALS[3], RACIALS[4],
            WARRIOR_AOE_HEAD[3], WARRIOR_AOE_HEAD[4],
            burst(12328), burst(1719),         -- Death Wish, Recklessness
            e(5308, execute()), e(23881), WARRIOR_AOE_HEAD[5], WARRIOR_AOE_HEAD[6],
            e(772, dot(772)), HEROIC_STRIKE,
            e(2458, buffMissing(2458)),
        },
    },
    -- Protection keeps rage for Shield Bash against casters (bashRage).
    -- In a group it tanks (owner decision 2026-11-16): Taunt on a target
    -- attacking someone else, Shield Block on elites and packs (a block also
    -- opens Revenge), and Sunder Armor again after 5 stacks for threat,
    -- before Heroic Strike. Alone none of the three.
    protection = {
        st = {
            PVP_HEAD[1], PVP_HEAD[2], PVP_HEAD[3], PVP_HEAD[4], PVP_HEAD[5],
            TAUNT, CHALLENGING_SHOUT, THUNDER_CLAP_FREE, DEMO_SHOUT_FREE,
            e(6673, buffMissing(6673, 120), bashRage(10)), -- Battle Shout
            BLOODRAGE,
            RACIALS[1], RACIALS[2], RACIALS[3], RACIALS[4],
            e(23922, equipped("shield"), bashRage(20)), -- Shield Slam
            e(6572, bashRage(5)),              -- Revenge (after a block, dodge or parry)
            -- Concussion Blow on elites: a second entry (`again`), used when
            -- the player entry at the top waits, as it always does on a creature.
            again(e(12809, elite(), notPlayer(), bashRage(15))),
            SHIELD_BLOCK,
            SUNDER_STACKS,                     -- Sunder Armor up to 5 (never on a player)
            e(772, dot(772), bashRage(10)),    -- Rend
            -- Demoralizing Shout; against a player only with 2 or more enemies.
            again(e(1160, dot(1160), any(notPlayer(), targetsAtLeast(2)), bashRage(10))),
            again(e(6343, targetsAtLeast(2), bashRage(20))), -- Thunder Clap
            e(845, targetsAtLeast(2), rageAtLeast(30)), -- Cleave
            e(5308, execute()),                -- Execute
            SUNDER_THREAT,
            -- Heroic Strike: whenever affordable until Shield Slam is known,
            -- then only with spare rage. A level-11 log (2026-11-08) with a
            -- 40-rage threshold from the start: the button waited 436 s of
            -- about 900 s in combat with nothing else to press.
            e(78, any(unknown(23922), rageAtLeast(40)), bashRage(15)),
            DEFENSIVE_STANCE,
        },
        aoe = {
            PVP_HEAD[1], PVP_HEAD[2], PVP_HEAD[3], PVP_HEAD[4], PVP_HEAD[5],
            TAUNT, CHALLENGING_SHOUT, THUNDER_CLAP_FREE, DEMO_SHOUT_FREE,
            e(6673, buffMissing(6673, 120), bashRage(10)), BLOODRAGE,
            RACIALS[1], RACIALS[2], RACIALS[3], RACIALS[4],
            again(e(6343, bashRage(20))),      -- Thunder Clap
            again(e(1160, dot(1160), bashRage(10))), -- Demoralizing Shout
            e(6572, bashRage(5)), e(23922, equipped("shield"), bashRage(20)),
            SHIELD_BLOCK,
            e(845, rageAtLeast(25)),           -- Cleave (already keeps 5 more)
            SUNDER_STACKS,
            SUNDER_THREAT,
            DEFENSIVE_STANCE,
        },
    },
}

-- Rogue --------------------------------------------------------------------
-- Leveling fights are short (log of 2026-11-13: 168 fights, median 6.5 s).
-- Slice and Dice at 1 point opened nearly every fight and in 100 of 174
-- casts the target died before the buff ran out, so it waits for 3 points
-- (2 points still wasted half the casts in the log of 2026-11-14) on a
-- target above half health; 12 s is the duration assumed below. At 5
-- points Eviscerate comes first (owner decision 2026-11-14: Slice and Dice
-- still took 5 points in 14 of 47 casts), so Slice and Dice uses 3-4.
-- Eviscerate spends the points before the target dies: 5 points, 3 below
-- 35 %, 2 below 20 %.
local SLICE_AND_DICE = e(5171, buffMissing(5171, 12), combo(">=", 3), combo("<=", 4), targetAtLeast(50))
-- Expose Armor (owner decision 2026-11-14): only where the fight is long,
-- elites and bosses, at 5 points, once while it lasts (Engine/Dots.lua).
local EXPOSE_ARMOR = e(8647, elite(), combo(">=", 5))
local EVISCERATE = e(2098, any(combo(">=", 5), all(combo(">=", 3), execute(35)), all(combo(">=", 2), execute(20))))
local MELEE_RACIALS = Racials(true)
local rogue = {
    base = {
        st = {
            -- Openers (owner decision 2026-11-14): Garrote; Cheap Shot when
            -- Garrote is refused because the target faces the player
            -- (Engine/Targets.lua) or is not learned yet.
            e(703, stealthed()),               -- Garrote from stealth
            e(1833, stealthed()),              -- Cheap Shot from stealth
            SLICE_AND_DICE, EXPOSE_ARMOR, EVISCERATE,
            MELEE_RACIALS[1], MELEE_RACIALS[2], MELEE_RACIALS[3], MELEE_RACIALS[4],
            e(13750, hard(), near(5)),         -- Adrenaline Rush
            e(13877, targetsAtLeast(2)),       -- Blade Flurry
            e(1752, energyAtLeast(40)),        -- Sinister Strike
        },
    },
    assassination = {
        st = {
            e(703, stealthed()),               -- Garrote from stealth
            SLICE_AND_DICE,
            MELEE_RACIALS[1], MELEE_RACIALS[2], MELEE_RACIALS[3], MELEE_RACIALS[4],
            e(14177, combo(">=", 4)),          -- Cold Blood before a finisher
            EXPOSE_ARMOR, EVISCERATE,
            e(1310707),                        -- Mutilate
            e(1752, energyAtLeast(40)),        -- Sinister Strike until Mutilate
        },
    },
    subtlety = {
        st = {
            e(8676, stealthed(), equipped("dagger")), -- Ambush from stealth (dagger)
            e(14183, stealthed()),             -- Premeditation
            SLICE_AND_DICE,
            MELEE_RACIALS[1], MELEE_RACIALS[2], MELEE_RACIALS[3], MELEE_RACIALS[4],
            EXPOSE_ARMOR, EVISCERATE,
            e(16511),                          -- Hemorrhage
            e(1752, energyAtLeast(40)),        -- Sinister Strike until Hemorrhage
        },
    },
}

-- Hunter -------------------------------------------------------------------
-- Ranged shots keep their minimum range and melee strikes their reach: the
-- client's range answer holds each back where it cannot hit.
local HUNTER_ST = {
    e(1130, dot(1130)),                        -- Hunter's Mark
    RANGED_RACIALS[1], RANGED_RACIALS[2], RANGED_RACIALS[3], RANGED_RACIALS[4],
    e(3045, hard()),                           -- Rapid Fire
    e(19574, hard()),                          -- Bestial Wrath (with a pet)
    e(1495),                                   -- Mongoose Bite (after a dodge)
    e(2973),                                   -- Raptor Strike in melee
    e(1978, dot(1978), manaAtLeast(20)),       -- Serpent Sting
    e(19434, manaAtLeast(30)),                 -- Aimed Shot
    e(3044, manaAtLeast(40)),                  -- Arcane Shot
    e(2643, any(targetsAtLeast(2), manaAtLeast(70))), -- Multi-Shot
}
local hunter = {
    base = {
        st = HUNTER_ST,
        aoe = {
            e(1130, dot(1130)),
            e(1510, targetsAtLeast(3), manaAtLeast(40)), -- Volley
            e(2643),                           -- Multi-Shot
            e(2973), e(1495),
            e(1978, dot(1978), manaAtLeast(30)),
        },
    },
}

-- Paladin ------------------------------------------------------------------
-- A seal lasts 30 s; Judgement spends it, then the seal comes back.
local PALADIN_SEALS = {
    e(20375, buffMissing(20375, 30)),                  -- Seal of Command
    e(20154, unknown(20375), buffMissing(20154, 30)),  -- Seal of Righteousness until then
}
local function PaladinList(extra)
    local list = {PALADIN_SEALS[1], PALADIN_SEALS[2],
        e(20271),                              -- Judgement
        e(24275, execute()),                   -- Hammer of Wrath
    }
    for _, racial in ipairs(MELEE_RACIALS) do list[#list + 1] = racial end
    for _, entry in ipairs(extra) do list[#list + 1] = entry end
    list[#list + 1] = e(879, manaAtLeast(40))  -- Exorcism (undead and demons)
    list[#list + 1] = e(26573, targetsAtLeast(2), manaAtLeast(40)) -- Consecration
    return list
end
local paladin = {
    base = {st = PaladinList({e(679)})},                                        -- Holy Strike
    holy = {st = PaladinList({e(1311606, manaAtLeast(40)), e(679)})},           -- Holy Shock
    protection = {st = PaladinList({e(20925, buffMissing(20925, 10)), e(407632), e(679)})}, -- Holy Shield, Hammer of the Righteous
    retribution = {st = PaladinList({e(679)})},
}

-- Shaman -------------------------------------------------------------------
local shaman = {
    base = {
        st = {
            RANGED_RACIALS[1], RANGED_RACIALS[2], RANGED_RACIALS[3], RANGED_RACIALS[4],
            e(8050, dot(8050)),                -- Flame Shock
            e(408490),                         -- Lava Burst
            e(421, targetsAtLeast(2), manaAtLeast(30)), -- Chain Lightning
            e(8042, manaAtLeast(50)),          -- Earth Shock
            e(403),                            -- Lightning Bolt
        },
        aoe = {
            e(408341, near(10)),               -- Fire Nova
            e(8190, totemDown(1), near(10)),   -- Magma Totem
            e(421),                            -- Chain Lightning
            e(8050, dot(8050)),
            e(403),
        },
    },
    enhancement = {
        st = {
            e(324, buffMissing(324, 600)),     -- Lightning Shield
            MELEE_RACIALS[1], MELEE_RACIALS[2], MELEE_RACIALS[3], MELEE_RACIALS[4],
            e(17364),                          -- Stormstrike
            -- Flame Shock where the fight lasts (a group or an elite); alone
            -- against an ordinary enemy Earth Shock on cooldown.
            e(8050, dot(8050), any(inGroup(), elite()), manaAtLeast(25)), -- Flame Shock
            e(8042, manaAtLeast(40)),          -- Earth Shock
            e(3599, totemDown(1), manaAtLeast(30)), -- Searing Totem
            e(8075, totemDown(2), manaAtLeast(50)), -- Strength of Earth Totem
        },
        aoe = {
            e(324, buffMissing(324, 600)),
            e(408341, near(10)),               -- Fire Nova
            e(8190, totemDown(1), near(10)),   -- Magma Totem
            e(17364),
            e(8050, dot(8050)),
        },
    },
}

-- Priest -------------------------------------------------------------------
-- The wand (Shoot) is the filler at the end, used when mana runs short.
local priest = {
    base = {
        st = {
            RANGED_RACIALS[1], RANGED_RACIALS[2], RANGED_RACIALS[3], RANGED_RACIALS[4],
            e(10060, hard()),                  -- Power Infusion
            e(589, dot(589)),                  -- Shadow Word: Pain
            e(14914, manaAtLeast(40)),         -- Holy Fire
            e(402174, manaAtLeast(30)),        -- Penance
            e(8092, manaAtLeast(30)),          -- Mind Blast
            e(1309595, execute(20), healthAbove(40)), -- Shadow Word: Death (costs health)
            e(585, manaAtLeast(50)),           -- Smite
            e(5019),                           -- Shoot (wand)
        },
        aoe = {
            e(15237, targetsAtLeast(3), near(10), manaAtLeast(40)), -- Holy Nova
            e(589, dot(589)),
            e(8092, manaAtLeast(30)),
            e(5019),
        },
    },
    shadow = {
        st = {
            RANGED_RACIALS[1], RANGED_RACIALS[2], RANGED_RACIALS[3], RANGED_RACIALS[4],
            e(589, dot(589)),                  -- Shadow Word: Pain
            e(2944),                           -- Devouring Plague
            e(8092, manaAtLeast(25)),          -- Mind Blast
            e(1309595, execute(20), healthAbove(40)), -- Shadow Word: Death (costs health)
            e(15407, manaAtLeast(25)),         -- Mind Flay
            e(585, unknown(15407), manaAtLeast(50)), -- Smite until Mind Flay
            e(5019),                           -- Shoot (wand)
        },
    },
}

-- Mage ---------------------------------------------------------------------
local MAGE_AOE = {
    e(122, near(8), targetsAtLeast(2)),        -- Frost Nova
    e(11113, near(10), targetsAtLeast(2)),     -- Blast Wave
    e(120, near(10), targetsAtLeast(2)),       -- Cone of Cold
    e(1449, near(10), targetsAtLeast(3)),      -- Arcane Explosion
    e(10, targetsAtLeast(3)),                  -- Blizzard
    e(2120, targetsAtLeast(3)),                -- Flamestrike
}
-- Fireball until Frostbolt is learned (levels 1-3): every tree but fire,
-- which has its own Fireball.
local FIREBALL_FIRST = e(133, unknown(116), manaAtLeast(10))
local function MageList(spells, noFireball)
    local list = {e(12051, manaBelow(15))}     -- Evocation
    for _, racial in ipairs(RANGED_RACIALS) do list[#list + 1] = racial end
    for _, entry in ipairs(spells) do list[#list + 1] = entry end
    if not noFireball then list[#list + 1] = FIREBALL_FIRST end
    list[#list + 1] = e(2136, manaAtLeast(30)) -- Fire Blast
    list[#list + 1] = e(5019)                  -- Shoot (wand)
    return list
end
local mage = {
    base = {st = MageList({e(116, manaAtLeast(10))}), aoe = MAGE_AOE},          -- Frostbolt
    arcane = {
        st = MageList({e(12042, hard()), e(12043), -- Arcane Power, Presence of Mind
            e(400574, manaAtLeast(40)), e(5143, manaAtLeast(25)), e(116, manaAtLeast(10))}), -- Arcane Blast, Arcane Missiles
        aoe = MAGE_AOE,
    },
    fire = {st = MageList({e(11129, hard()), e(133, manaAtLeast(10))}, true), aoe = MAGE_AOE}, -- Combustion, Fireball
    frost = {st = MageList({e(116, manaAtLeast(10)), e(1312002, manaAtLeast(20))}), aoe = MAGE_AOE}, -- Frostbolt, Ice Lance
}

-- Warlock ------------------------------------------------------------------
local LIFE_TAP = e(1454, manaBelow(30), healthAbove(60))
local warlock = {
    base = {
        st = {
            LIFE_TAP,
            RANGED_RACIALS[1], RANGED_RACIALS[2], RANGED_RACIALS[3], RANGED_RACIALS[4],
            e(980, dot(980)),                  -- Bane of Agony
            e(172, dot(172)),                  -- Corruption
            e(18265, dot(18265)),              -- Siphon Life
            e(348, dot(348)),                  -- Immolate
            e(689, healthBelow(50), manaAtLeast(20)), -- Drain Life when hurt
            e(1120, execute(20)),              -- Drain Soul to finish
            e(686, manaAtLeast(25)),           -- Shadow Bolt
            e(5019),                           -- Shoot (wand)
        },
        aoe = {
            LIFE_TAP,
            e(1949, near(10), healthAbove(60), targetsAtLeast(3)), -- Hellfire
            e(5740, targetsAtLeast(3)),        -- Rain of Fire
            e(980, dot(980)), e(172, dot(172)),
            e(5019),
        },
    },
    destruction = {
        st = {
            LIFE_TAP,
            RANGED_RACIALS[1], RANGED_RACIALS[2], RANGED_RACIALS[3], RANGED_RACIALS[4],
            e(348, dot(348)),                  -- Immolate
            e(1293817),                        -- Conflagrate
            e(17877, execute(20)),             -- Shadowburn
            e(172, dot(172)),                  -- Corruption
            e(686, manaAtLeast(20)),           -- Shadow Bolt
            e(5019),
        },
    },
}

-- Druid --------------------------------------------------------------------
local DRUID_CASTER = {
    st = {
        RANGED_RACIALS[1], RANGED_RACIALS[2], RANGED_RACIALS[3], RANGED_RACIALS[4],
        e(8921, dot(8921)),                    -- Moonfire
        e(5570, dot(5570)),                    -- Insect Swarm
        e(5176),                               -- Wrath
    },
    aoe = {
        e(16914, targetsAtLeast(3)),           -- Hurricane
        e(8921, dot(8921)), e(5570, dot(5570)), e(5176),
    },
}
local druid = {
    base = DRUID_CASTER,
    balance = {
        st = {
            e(24858, buffMissing(24858)),      -- Moonkin Form
            DRUID_CASTER.st[1], DRUID_CASTER.st[2], DRUID_CASTER.st[3], DRUID_CASTER.st[4],
            DRUID_CASTER.st[5], DRUID_CASTER.st[6],
            e(2912, manaAtLeast(60)),          -- Starfire with mana to spare
            e(5176),
        },
        aoe = DRUID_CASTER.aoe,
    },
    feral = {
        st = {
            -- Before Cat Form (level 20) feral fights in Bear Form, which
            -- has its own list (Engine/Trees.lua).
            e(5487, unknown(768), buffMissing(5487)), -- Bear Form
            e(768, buffMissing(768)),          -- Cat Form
            e(6785, stealthed()),              -- Ravage from Prowl
            e(1822, dot(1822)),                -- Rake
            e(1079, combo(">=", 5), dot(1079)), -- Rip
            e(22568, combo(">=", 5)),          -- Ferocious Bite
            e(407995),                         -- Primal Bite
            MELEE_RACIALS[1], MELEE_RACIALS[2], MELEE_RACIALS[3], MELEE_RACIALS[4],
            e(5221),                           -- Shred
            e(1082),                           -- Claw
        },
    },
    feral_bear = {
        st = {
            e(99, dot(99)),                    -- Demoralizing Roar
            MELEE_RACIALS[1], MELEE_RACIALS[2], MELEE_RACIALS[3], MELEE_RACIALS[4],
            e(414644, stacksBelow(414644, 5)), -- Lacerate
            e(779, targetsAtLeast(2)),         -- Swipe
            e(6807, rageAtLeast(15)),          -- Maul
        },
        aoe = {
            e(99, dot(99)), e(779), e(6807, rageAtLeast(25)),
        },
    },
}

ns.Data.Leveling = {
    WARRIOR = warrior, ROGUE = rogue, HUNTER = hunter, PALADIN = paladin, SHAMAN = shaman,
    PRIEST = priest, MAGE = mage, WARLOCK = warlock, DRUID = druid,
}
