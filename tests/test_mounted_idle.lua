-- Mounted or on a flight path (owner request 2026-12-13): the add-on idles.
-- Empty queue, no pixel press, no interrupt or defensive, until on foot.
local H = dofile("tests/harness/wow.lua")
local ns = H.Boot(nil)
local lib = H.InstallQueue()
H.spells[100] = {name = "A"}
H.Check(ns.Actions.Assign(1, "spell", 100), "assign")
lib.Set({100})

H.inCombat = true
H.Fire("PLAYER_REGEN_DISABLED")
H.Tick(0.1)
H.Equal(ns.Model.pixelHead, 100, "on foot: head published")
H.Equal(ns.Model.snapshot.count, 1, "on foot: one suggestion")

H.mounted = true
H.Tick(0.1)
H.Equal(ns.State.Mounted(), true, "mounted")
H.Equal(ns.Model.pixelHead, nil, "mounted: no head")
H.Equal(ns.Model.snapshot.count, 0, "mounted: nothing suggested")
H.Equal(ns.Model.observation.mounted, true, "observation says mounted")
H.Equal(ns.Model.interrupt, nil, "mounted: no interrupt")
local idle = ns.Model.snapshot
H.Tick(0.1)
H.Check(ns.Model.snapshot == idle, "mounted: the same idle snapshot, no refresh churn")

H.mounted = false
H.Tick(0.1)
H.Equal(ns.Model.pixelHead, 100, "dismounted: head back")
H.Equal(ns.Model.snapshot.count, 1, "dismounted: suggestion back")
H.Equal(ns.Model.observation.mounted, false, "observation says on foot")

_G.UnitOnTaxi = function() return true end
H.Tick(0.1)
H.Equal(ns.State.Mounted(), true, "flight path counts as mounted")
H.Equal(ns.Model.pixelHead, nil, "flight path: no head")
_G.UnitOnTaxi = function() return false end
H.Tick(0.1)
H.Equal(ns.Model.pixelHead, 100, "landed: head back")
_G.UnitOnTaxi = nil
H.Equal(ns.State.Mounted(), false, "unknown taxi answer never idles")

H.Done("mounted idle")
