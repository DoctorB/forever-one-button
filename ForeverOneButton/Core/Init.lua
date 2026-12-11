-- Forever One Button: namespace, constants and secret-value helpers.
-- Every module receives the private addon table from the client as `...`;
-- nothing here is exported to _G except the SavedVariables and frame names.
local ADDON_NAME, ns = ...

ns.NAME = "ForeverOneButton"
ns.TITLE = "Forever One Button"
ns.VERSION = "1.2.27"

-- Diagnostic Pixel Protocol v3 (HCOneButton) encodes action slots 1..20 as
-- R = slot * 12, G = 96. Cells 21..30 (owner request 2026-11-25) use a second
-- bank, R = (slot - 20) * 12, G = 160 (Pixel/DiagnosticPixel.lua): a v3
-- decoder reads them as an unknown colour.
ns.MAX_SLOTS = 30

-- Queue snapshot states (Engine/Queue.lua).
ns.STATUS = {
    OK = "ok",           -- queue built; may still be empty
    MISSING = "missing", -- no priority list for this class
    ERROR = "error",     -- the build raised an error
}

-- Queue entry kinds: spell (spell ID), item (-itemID, so spells and items
-- never share an ID) or a deliberate wait.
ns.ENTRY = {
    SPELL = "spell",
    ITEM = "item",
    WAIT = "wait",
}

-- ID logged for a wait (the value used since 0.1.0, so logs stay comparable).
ns.WAIT_ID = -999999999

local issecretvalue = issecretvalue

-- True only when the client says the value is secret. `issecretvalue` is
-- verified present on Forever 1.60.1.70374 (forever-chatguard compatibility
-- record); absent outside Forever, where nothing is secret.
function ns.IsSecret(value)
    if issecretvalue == nil then return false end
    return issecretvalue(value) == true
end

-- A value that is present and safe to compare or index with.
function ns.Readable(value)
    if ns.IsSecret(value) then return false end
    return value ~= nil
end

-- Calls a client API and returns its first result only when it is readable.
function ns.SafeCall(fn, ...)
    if type(fn) ~= "function" then return nil end
    local ok, value = pcall(fn, ...)
    if not ok or not ns.Readable(value) then return nil end
    return value
end

function ns.InCombat()
    return InCombatLockdown ~= nil and InCombatLockdown() == true
end

function ns.Print(message)
    if DEFAULT_CHAT_FRAME and DEFAULT_CHAT_FRAME.AddMessage then
        DEFAULT_CHAT_FRAME:AddMessage("|cff4fc3f7Forever One Button|r: " .. tostring(message))
    end
end

-- Spell/item presentation helpers. Every client call is guarded: a missing
-- API or a secret result simply yields nil.
function ns.SpellName(spellID)
    if not C_Spell then return nil end
    local name = ns.SafeCall(C_Spell.GetSpellName, spellID)
    if type(name) == "string" then return name end
    return nil
end

function ns.SpellIcon(spellID)
    if not C_Spell then return nil end
    return ns.SafeCall(C_Spell.GetSpellTexture, spellID)
end

function ns.ItemName(itemID)
    if not C_Item then return nil end
    local name = ns.SafeCall(C_Item.GetItemNameByID, itemID)
    if type(name) == "string" then return name end
    return nil
end

function ns.ItemIcon(itemID)
    if not C_Item then return nil end
    return ns.SafeCall(C_Item.GetItemIconByID, itemID)
end

-- Errors at the boundaries ----------------------------------------------------
-- The refresh loop, the event handlers and the timers run inside pcall: an
-- error there must never reach the client's error window, nor repeat in it
-- every 50 ms. Each place (`where`) keeps its first message and a count;
-- only the first occurrence is written to the diagnostic log
-- ("fault|<where>|<message>"); /fob status shows the counts.
ns.faults = {} -- [where] = {count = n, message = first message}

local function FaultMessage(err)
    if ns.IsSecret(err) then return "secret" end
    if type(err) == "string" then return err end
    if type(err) == "number" or type(err) == "boolean" then return tostring(err) end
    return type(err)
end

function ns.Fault(where, err)
    local fault = ns.faults[where]
    if fault then
        fault.count = fault.count + 1
        return
    end
    local message = FaultMessage(err)
    ns.faults[where] = {count = 1, message = message}
    if ns.Log then pcall(ns.Log, "fault", where, message) end
end

-- A handler that records its errors instead of raising them. Built once,
-- when the handler is installed (no closure per call).
function ns.Guard(where, handler)
    return function(...)
        local ok, err = pcall(handler, ...)
        if not ok then ns.Fault(where, err) end
    end
end
