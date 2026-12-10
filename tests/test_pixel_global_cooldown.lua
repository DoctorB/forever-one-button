-- Global cooldown: the pixel publishes protocol black until the global
-- cooldown is within the client's spell queue window (0.4 s by default), so
-- presses are not refused with "Ability is not ready yet" (Mac log of
-- 2026-12-10: 1,751 refusals for 1,065 casts). The grid keeps the queue.
local H = dofile("tests/harness/wow.lua")
local ns = H.Boot(nil)
local lib = H.InstallQueue()
H.spells[100] = {name = "A"}
H.spells[200] = {name = "B"}
H.Check(ns.Actions.Assign(1, "spell", 100), "assign")
lib.Set({100})

H.inCombat = true
H.Fire("PLAYER_REGEN_DISABLED")
H.Tick(0.1)
H.Equal(ns.Model.pixelHead, 100, "not on the global cooldown: published")

-- B is cast: A is on the global cooldown, timers secret (counted from the cast).
H.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "g1", 200)
H.spells[100].onGCD = true
H.secretCooldowns = true
H.Tick(0.1) -- 0.1 s after the cast: 1.4 s left
H.Equal(ns.Model.pixelHead, nil, "1.4 s of global cooldown left: black")
H.Equal(ns.Model.observation.globalCooldown, true)
H.Tick(0.9) -- 1.0 s after: 0.5 s left
H.Equal(ns.Model.pixelHead, nil, "0.5 s left: still black")
H.Tick(0.2) -- 1.2 s after: 0.3 s left, inside the queue window
H.Equal(ns.Model.pixelHead, 100, "0.3 s left: published, the client queues the press")
H.spells[100].onGCD = false
H.secretCooldowns = false
H.Tick(0.1)
H.Equal(ns.Model.pixelHead, 100, "global cooldown over")

-- Unknown answer (no isOnGCD): never holds.
H.spells[100].onGCD = nil
H.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "g2", 200)
H.Tick(0.1)
H.Equal(ns.Model.pixelHead, 100, "unknown: published as before")

-- A wider spell queue window lets the press through earlier.
H.Equal(ns.State.SpellQueueWindow(), 0.4, "default window")
local cvar = C_CVar
C_CVar = {GetCVar = function(name) if name == "SpellQueueWindow" then return "800" end end}
H.Equal(ns.State.SpellQueueWindow(), 0.8, "window from the client setting")
C_CVar = cvar

-- Items never wait.
H.Equal(ns.Model.GlobalCooldownHold(-2459), false, "an item")
H.Done("test_pixel_global_cooldown")
