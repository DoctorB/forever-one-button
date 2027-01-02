-- Cooldowns learnt from refusals (ARIANOLOVER log of 2026-12-24: Revenge,
-- Thunder Clap and Shield Slam called ready 0.1-1.5 s before their
-- cooldown ended and refused with "Ability is not ready yet"), and
-- interrupts waiting for the global cooldown like the rest of the queue
-- (Shield Bash refused 72 times in the same log).
local H = dofile("tests/harness/wow.lua")
local ns = H.Boot(nil)
local lib = H.InstallQueue()
local S = ns.State

local REVENGE, SUNDER, BASH = 100, 200, 300
H.spells[REVENGE] = {name = "Revenge"}
H.spells[SUNDER] = {name = "Sunder"}
H.spells[BASH] = {name = "Shield Bash"}
H.Check(ns.Actions.Assign(1, "spell", REVENGE), "assign Revenge")
H.Check(ns.Actions.Assign(2, "spell", SUNDER), "assign Sunder")
H.Check(ns.Actions.Assign(3, "spell", BASH), "assign Shield Bash")
lib.Set({SUNDER})
H.inCombat = true
H.Fire("PLAYER_REGEN_DISABLED")

local function Cast(id) H.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "c", id) end
local function Refuse(id)
    H.Fire("UNIT_SPELLCAST_FAILED", "player", "f", id)
    H.Fire("UI_ERROR_MESSAGE", 62, "Ability is not ready yet.")
end

-- The client calls Revenge ready (no cooldown, not on the global cooldown).
H.spells[REVENGE].onGCD = false
H.spells[SUNDER].onGCD = false
-- (The queue reads State.OnCooldown: a spell on cooldown waits with "cd".)
Cast(REVENGE)
H.Tick(3.5)
H.Equal(S.OnCooldown(REVENGE), false, "3.5 s later the client calls it ready again")

-- Refused: the cooldown is longer than 3.5 s.
Refuse(REVENGE)
H.Equal(S.OnCooldown(REVENGE), true, "refusal: on cooldown for a step more")
H.Equal(S.OnCooldown(SUNDER), false, "other spells untouched")
H.Tick(S.LEARN_STEP)
H.Equal(S.OnCooldown(REVENGE), false, "asked again a step later")

-- Refused again until the real cooldown (5 s) ends, then cast.
while S.SecondsSinceCast(REVENGE) < 5 do
    Refuse(REVENGE)
    H.Tick(S.LEARN_STEP + 0.01)
end
Cast(REVENGE)
H.Check(S.SecondsSinceCast(REVENGE) == 0, "cast at the end of the cooldown")

-- Next time it waits the learnt cooldown without a refusal.
H.Tick(4.6)
H.Equal(S.OnCooldown(REVENGE), true, "learnt: still waiting at 4.6 s")
H.Tick(0.6)
H.Equal(S.OnCooldown(REVENGE), false, "learnt wait over")

-- Never longer than the shortest recast seen.
Cast(REVENGE)
H.Tick(5.0)
Cast(REVENGE) -- 5.0 s apart: the cooldown is at most 5 s
H.Tick(5.0)
H.Equal(S.OnCooldown(REVENGE), false, "capped by the shortest recast")

-- A refusal later than the shortest recast seen is no cooldown (log of
-- 2026-12-28: Sunder refused 45.9 s after its cast, learnt as 8.99 s).
local SHOUT = 400
H.spells[SHOUT] = {name = "Shout", onGCD = false}
Cast(SHOUT)
H.Tick(9.0)
Cast(SHOUT) -- 9 s apart
H.Tick(45.9)
Refuse(SHOUT)
H.Equal(S.LearnedCooldown(SHOUT), false, "refusal after the shortest recast: nothing learnt")
H.Equal(S.OnCooldown(SHOUT), false, "still ready")
Cast(SHOUT)
H.Tick(2.0)
H.Equal(S.OnCooldown(SHOUT), false, "no hold after the next cast")

-- A refusal while the global cooldown runs teaches nothing.
Cast(SUNDER)
H.Tick(0.1)
H.spells[SUNDER].onGCD = true
H.secretCooldowns = true
Refuse(SUNDER)
H.Equal(S.LearnedCooldown(SUNDER), false, "global cooldown refusal: nothing learnt")
H.spells[SUNDER].onGCD = false
H.secretCooldowns = false

-- Unknown global cooldown: nothing learnt either.
H.spells[SUNDER].onGCD = nil
H.Tick(2)
Refuse(SUNDER)
H.Equal(S.LearnedCooldown(SUNDER), false, "unknown global cooldown: nothing learnt")
H.spells[SUNDER].onGCD = false

-- A level or talent change forgets what was learnt.
Cast(REVENGE)
H.Tick(4.0)
Refuse(REVENGE)
H.Equal(S.LearnedCooldown(REVENGE), true, "learnt again")
H.Fire("PLAYER_LEVEL_UP", 42)
H.Equal(S.LearnedCooldown(REVENGE), false, "level up: forgotten")

-- A refusal inside the spell queue window, with the global cooldown still
-- running, teaches nothing either: another press may already be queued
-- (ARIANOLOVER log of 2027-01-02: Bloodthirst pressed 0.13 s before the end
-- of the global cooldown, with Sunder Armor queued, refused, learnt as
-- 17.77 s; cast fine 1.6 s later).
H.Tick(30) -- the recast below comes 30 s after the last one
Cast(REVENGE)
H.Tick(10)
Cast(SUNDER)
H.Tick(1.35) -- 0.15 s of global cooldown left
H.spells[REVENGE].onGCD = true
H.spells[REVENGE].gcdStart, H.spells[REVENGE].gcdDuration = GetTime() - 1.35, 1.5
Refuse(REVENGE)
H.Equal(S.LearnedCooldown(REVENGE), false, "refusal in the queue window: nothing learnt")
H.Tick(0.3)
H.spells[REVENGE].onGCD = false
H.spells[REVENGE].gcdStart, H.spells[REVENGE].gcdDuration = nil, nil
Refuse(REVENGE)
H.Equal(S.LearnedCooldown(REVENGE), true, "refused again after the global cooldown: learnt")
H.Fire("PLAYER_LEVEL_UP", 43)

-- Interrupts wait for the global cooldown too.
H.Tick(6)
local suggest = ns.Interrupts.Suggest
ns.Interrupts.Suggest = function() return {id = BASH} end
H.spells[BASH].onGCD = false
H.Tick(0.1)
H.Equal(ns.Model.pixelHead, BASH, "interrupt first")
Cast(SUNDER)
H.spells[BASH].onGCD = true
H.secretCooldowns = true
H.Tick(0.1)
H.Equal(ns.Model.pixelHead, nil, "interrupt during the global cooldown: black")
H.Tick(1.1) -- 0.3 s left, inside the queue window
H.Equal(ns.Model.pixelHead, BASH, "interrupt published when the client would queue it")
H.spells[BASH].onGCD = false
H.secretCooldowns = false
ns.Interrupts.Suggest = suggest
H.Done("test_learned_cooldown")
