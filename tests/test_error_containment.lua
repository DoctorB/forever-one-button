-- Errors at the boundaries: the refresh loop, the event handlers and the
-- timers record an error once (first message, then a count) instead of
-- raising it into the client's error window every 50 ms; nothing is
-- published while the refresh fails, and it recovers by itself.
local H = dofile("tests/harness/wow.lua")
local ns = H.Boot(nil)
local lib = H.InstallQueue()
H.spells[100] = {name = "A"}
H.Check(ns.Actions.Assign(1, "spell", 100), "assign")
lib.Set({100})
ns.Diagnostics.SetEnabled(true)

local function FaultLines()
    local count = 0
    for _, line in ipairs(ForeverOneButtonLog.entries) do
        if line:find("|fault|", 1, true) then count = count + 1 end
    end
    return count
end

H.inCombat = true
H.Fire("PLAYER_REGEN_DISABLED")
H.Tick(0.1)
H.Equal(ns.Model.pixelHead, 100, "published")

-- The refresh fails after the queue is built (here: drawing the cells).
local refreshCooldowns = ns.Grid.RefreshCooldowns
ns.Grid.RefreshCooldowns = function() error("broken cell") end
local ok = pcall(H.Tick, 1)
H.Check(ok, "the error does not leave the refresh loop")
H.Equal(ns.Model.pixelHead, nil, "nothing published while the refresh fails")
local fault = ns.faults.refresh
H.Check(fault ~= nil, "recorded")
H.Check(fault.count >= 15, "every failed refresh counted: " .. fault.count)
H.Check(fault.message:find("broken cell", 1, true) ~= nil, "first message kept")
H.Equal(FaultLines(), 1, "written to the log once")
H.Equal(ns.Model.Refresh(), false, "a failed refresh reports no change")

ns.Grid.RefreshCooldowns = refreshCooldowns
H.Tick(0.2)
H.Equal(ns.Model.pixelHead, 100, "published again once a refresh completes")

-- An event handler.
ns.Events.handlers.PLAYER_TARGET_CHANGED = function() error("broken handler") end
ok = pcall(H.Fire, "PLAYER_TARGET_CHANGED")
H.Check(ok, "the error does not leave the event handler")
H.Fire("PLAYER_TARGET_CHANGED")
H.Equal(ns.faults.events.count, 2, "counted")
H.Equal(FaultLines(), 2, "one more log line, not one per error")

-- A secret error value is never turned into text.
ns.Fault("secret-test", H.Secret())
H.Equal(ns.faults["secret-test"].message, "secret", "secret error recorded as secret")

-- A timer callback.
local run = ns.AutoFill.Run
ns.AutoFill.Run = function() error("broken fill") end
ns.AutoFill.Request()
ok = pcall(H.Advance, 1)
H.Check(ok, "the error does not leave the timer")
H.Check(ns.faults.autofill ~= nil, "timer error recorded")
ns.AutoFill.Run = run
ns.AutoFill.Request()
H.Advance(1)
H.Equal(ns.faults.autofill.count, 1, "the next request runs again")

-- /fob status shows the counts.
H.printed = {}
SlashCmdList.FOREVERONEBUTTON("status")
local shown = table.concat(H.printed, "\n")
H.Check(shown:find("errors in refresh", 1, true) ~= nil, "status lists the errors")

for key in pairs(ns.faults) do ns.faults[key] = nil end
H.inCombat = false
H.Done("test_error_containment")
