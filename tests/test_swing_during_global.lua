-- Next-swing attacks during the global cooldown (ARIANOLOVER log of
-- 2027-01-01, a dungeon as protection: Heroic Strike ready behind Sunder
-- Armor for 45 minutes and pressed 0 times). While the head waits for the
-- global cooldown, a ready Heroic Strike takes the pixel: it uses none.
local H = dofile("tests/harness/wow.lua")
local ns = H.Boot(nil)
local lib = H.InstallQueue()
local SUNDER, HS, SLAM = 100, 78, 300
H.spells[SUNDER] = {name = "Sunder Armor"}
H.spells[HS] = {name = "Heroic Strike"}
H.spells[SLAM] = {name = "Shield Slam"}
H.Check(ns.Actions.Assign(1, "spell", SUNDER), "assign Sunder")
H.Check(ns.Actions.Assign(2, "spell", HS), "assign Heroic Strike")
H.units.player = {health = 100, healthMax = 100, power = {[1] = 60}, powerMax = {[1] = 100}}
lib.Set({SUNDER, HS})
H.inCombat = true
H.Fire("PLAYER_REGEN_DISABLED")
H.Tick(0.1)
H.Equal(ns.Model.pixelHead, SUNDER, "no global cooldown: the head as before")

-- Sunder cast: the global cooldown runs, Heroic Strike is still ready.
H.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "c1", SUNDER)
H.spells[SUNDER].onGCD = true
H.secretCooldowns = true
H.Tick(0.1)
H.Equal(ns.Model.pixelHead, HS, "global cooldown: Heroic Strike instead of black")
H.Equal(ns.Model.observation.globalCooldown, false)

-- Queued on the swing: no longer ready (the real queue says "cur"), black.
lib.Set({SUNDER})
H.Tick(0.1)
H.Equal(ns.Model.pixelHead, nil, "Heroic Strike queued: black until the queue window")
H.Equal(ns.Model.observation.globalCooldown, true)
H.Tick(1.0) -- 0.3 s left
H.Equal(ns.Model.pixelHead, SUNDER, "queue window: Sunder again")

-- Another ready spell between the head and Heroic Strike.
H.spells[SUNDER].onGCD = false
H.secretCooldowns = false
H.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "c2", SUNDER)
H.spells[SUNDER].onGCD = true
H.secretCooldowns = true
lib.Set({SUNDER, SLAM, HS})
H.Tick(0.1)
H.Equal(ns.Model.pixelHead, HS, "behind other ready spells too")

-- Less than 40 rage (a low-level list where Heroic Strike is ready from
-- 15): the rage stays for the next ability, black as before.
H.units.player.power[1] = 30
H.Tick(0.1)
H.Equal(ns.Model.pixelHead, nil, "30 rage: black")
H.units.player.power[1] = 60
H.Tick(0.1)
H.Equal(ns.Model.pixelHead, HS, "60 rage: Heroic Strike")

-- Unknown rage: black as before.
H.units.player.powerMax = nil
H.Tick(0.1)
H.Equal(ns.Model.pixelHead, nil, "unknown rage: black")
H.units.player.powerMax = {[1] = 100}

-- Heroic Strike without a cell: black as before.
H.inCombat = false
H.Check(ns.Actions.Clear(2), "clear Heroic Strike")
H.inCombat = true
H.Tick(0.1)
H.Equal(ns.Model.pixelHead, nil, "no cell: black")
H.Done("test_swing_during_global")
