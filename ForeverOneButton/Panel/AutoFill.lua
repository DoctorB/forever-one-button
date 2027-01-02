-- Forever One Button: automatic, stable cell filling (owner decision, 2026-10-15).
--
-- Source: the abilities the engine can suggest for this character, in a
-- fixed order: the active tree's priority list (single target, cleave, aoe),
-- then the class's gap closers, interrupts and defensives. Known spells only,
-- at the rank the character presses (Engine/Ranks.lua).
--
-- Rules:
--   * a pool spell not on the grid takes the first free cell, in pool order,
--     and keeps that cell: nothing is ever moved;
--   * a new rank of a spell replaces the old rank in the SAME cell, in every
--     cell, also the user's and also with the automatic fill off;
--   * a spell the user removed from a cell is never put back automatically;
--   * cells the user filled are never touched, except for the rank;
--   * out of combat only; requests in combat run when combat ends;
--   * with no free cell, an automatic cell whose spell the current tree no
--     longer uses (not in the pool) makes room for a pool spell or the
--     healing item (owner decision 2026-11-22: Shield Wall and the potion
--     were left out of a full grid while Hamstring, from another tree, kept
--     its cell). Only when a cell is needed, the user's cells never;
--   * the cell the pixel never names (Bridge/Model.lua SKIPPED_SLOT, cell 20)
--     is never filled, and an automatic cell there is emptied so its spell
--     or item moves to a cell the pixel can name (owner decision 2027-01-02:
--     Challenging Shout sat in cell 20 and was never suggested; with dual
--     spec the grid is nearly full).
-- This never looks at the current queue: what is suggested at a given moment
-- has no influence on which cell a spell gets.
local ADDON_NAME, ns = ...

local AutoFill = {}
ns.AutoFill = AutoFill

AutoFill.DELAY_SECONDS = 0.5 -- coalesces SPELLS_CHANGED / ACTIONBAR_SLOT_CHANGED bursts
AutoFill.pending = false
AutoFill.status = "not run"
AutoFill.overflow = 0

local scheduled = false
local CONTEXTS = {"st", "cleave", "aoe"}

-- Interrupt spells of the data this character knows, best first (lockout
-- kicks before crowd control, then the data's tiebreaker). Crowd control
-- joins when the interrupt mode can suggest it (not "kickOnly"; fears only
-- with interruptFears), so the suggested spell has a cell (Gouge, owner
-- request 2026-11-14).
local MECH_FEAR = 5
local function KnownInterrupts()
    local mode = ns.Settings.Feature("interruptMode")
    local fears = ns.Settings.Feature("interruptFears")
    local out = {}
    for id, info in pairs(ns.Data.Interrupts.abilities) do
        local wanted = info.kind == "interrupt"
            or (mode ~= "kickOnly" and (info.mech ~= MECH_FEAR or fears))
        if wanted and ns.Ranks.HighestKnown(id) then
            out[#out + 1] = {id = id, kick = info.kind == "interrupt", pri = info.pri or 9}
        end
    end
    table.sort(out, function(a, b)
        if a.kick ~= b.kick then return a.kick end
        if a.pri ~= b.pri then return a.pri < b.pri end
        return a.id < b.id
    end)
    for i, item in ipairs(out) do out[i] = item.id end
    return out
end

-- Pool: spell IDs at the pressed rank. Returns list or nil, status.
function AutoFill.ReadPool()
    local class = ns.Trees.Class()
    local trees = class and ns.Data.Rotations.classes[class]
    if not trees then return nil, "no priority list for this class" end
    local out, seen = {}, {}
    local function Add(first)
        first = ns.Ranks.Base(first)
        if seen[first] then return end
        seen[first] = true
        local id = ns.Ranks.Pressed(first)
        if id then out[#out + 1] = id end
    end
    local roles = ns.Data.Defaults.abilityRoles
    local contexts = ns.Trees.Contexts(class, ns.Trees.Pick(class)) or {}
    for _, key in ipairs(CONTEXTS) do
        for _, listed in ipairs(contexts[key] or {}) do
            local entry = ns.Queue.HomeStance(listed)
            local role = roles[entry.id]
            if role == nil or role == "mixed" or entry.rotation == true then Add(entry.id) end
        end
    end
    for _, id in ipairs(ns.Data.Defaults.gapClosers[class] or {}) do Add(id) end
    for _, id in ipairs(KnownInterrupts()) do Add(id) end
    for _, id in ipairs(ns.Data.Defaults.defensive[class] or {}) do Add(id) end
    return out, "ok"
end

local function Override(spellID)
    if not C_Spell or not C_Spell.GetOverrideSpell then return nil end
    return ns.SafeCall(C_Spell.GetOverrideSpell, spellID)
end

-- Cell already holding this spell: same ID, override in either direction, or
-- another rank (same name). Returns slot, sameRank.
local function FindCell(cells, spellID, name)
    for slot = 1, ns.MAX_SLOTS do
        local cell = cells[slot]
        if cell and cell.kind == "spell" then
            if cell.id == spellID or Override(cell.id) == spellID or Override(spellID) == cell.id then
                return slot, true
            end
        end
    end
    if name then
        for slot = 1, ns.MAX_SLOTS do
            local cell = cells[slot]
            if cell and cell.kind == "spell" and ns.SpellName(cell.id) == name then return slot, false end
        end
    end
    return nil
end

-- Cells beyond the number shown are never filled: they have no key and the
-- pixel never names them.
local function Shown()
    return math.min(ns.MAX_SLOTS, ns.Settings.Get().grid.slots or ns.MAX_SLOTS)
end

-- The cell the pixel never names (Bridge/Model.lua, loaded later).
local function Skipped(slot)
    return ns.Model ~= nil and slot == ns.Model.SKIPPED_SLOT
end

local function FirstFreeCell(cells)
    for slot = 1, Shown() do
        if not cells[slot] and not Skipped(slot) then return slot end
    end
    return nil
end

-- The pool as a lookup: IDs and names (another rank or an override of a
-- pool spell is still in use).
local function PoolLookup(pool)
    local keep = {ids = {}, names = {}}
    for _, id in ipairs(pool) do
        keep.ids[id] = true
        local name = ns.SpellName(id)
        if name then keep.names[name] = true end
    end
    return keep
end

local function InPool(keep, spellID)
    if keep.ids[spellID] then return true end
    local override = Override(spellID)
    if override and keep.ids[override] then return true end
    local name = ns.SpellName(spellID)
    return name ~= nil and keep.names[name] == true
end

-- A free cell, or else the last automatic spell cell the pool no longer
-- uses (emptied for the caller). nil when the grid is really full.
local function CellForNew(cells, keep)
    local slot = FirstFreeCell(cells)
    if slot or not keep then return slot end
    for stale = Shown(), 1, -1 do
        local cell = cells[stale]
        if cell and not Skipped(stale) and cell.auto and cell.kind == "spell" and not InPool(keep, cell.id) then
            ns.Actions.RemoveAuto(stale)
            return stale
        end
    end
    return nil
end

-- One automatic item cell for the best healing item owned; a better one
-- replaces it in the same cell, and with none left the cell is emptied
-- (not dismissed: the next healing item comes back). A healing item the
-- user placed is left alone.
local function PlaceHealingItem(cells, dismissed, keep)
    if not ns.Settings.Feature("healingItems") or dismissed[ns.Actions.HEALING_ITEM_KEY] then return false end
    local best = ns.Defensives.BestHealingItem()
    local healing = {}
    for _, id in ipairs(ns.Data.Consumables.healingItems) do healing[id] = true end
    for slot = 1, ns.MAX_SLOTS do
        local cell = cells[slot]
        if cell and cell.kind == "item" and healing[cell.id] then
            if not cell.auto or cell.id == best then return false end
            if best then ns.Actions.SetAutoItem(slot, best) else ns.Actions.RemoveAuto(slot) end
            return true
        end
    end
    if not best then return false end
    local slot = CellForNew(cells, keep)
    if not slot then return false end
    ns.Actions.SetAutoItem(slot, best)
    return true
end

-- Every spell cell, automatic or the user's, moves to the highest rank known
-- in the same cell, also with the automatic fill off.
local function UpgradeRanks(cells)
    local changed = false
    for slot = 1, ns.MAX_SLOTS do
        local cell = cells[slot]
        local higher = cell and cell.kind == "spell" and ns.Ranks.Higher(cell.id)
        if higher then
            cell.id = higher
            changed = true
        end
    end
    return changed
end

function AutoFill.Run()
    if ns.InCombat() then
        AutoFill.pending = true
        return false
    end
    AutoFill.pending = false
    local char = ns.Settings.Char()
    local cells, dismissed = char.cells, char.dismissed
    local upgraded = UpgradeRanks(cells)
    if not ns.Settings.Get().autoFill then
        AutoFill.status = "off"
        if upgraded then ns.Actions.Apply() end
        return upgraded
    end
    local pool, status = AutoFill.ReadPool()
    AutoFill.status = status
    if not pool then
        if upgraded then ns.Actions.Apply() end
        return upgraded
    end

    local changed, overflow = upgraded, 0
    -- An automatic cell on the skipped cell (filled before 1.2.33) is
    -- emptied; the loop below places its spell or item elsewhere.
    local skipped = ns.Model and ns.Model.SKIPPED_SLOT
    if skipped and cells[skipped] and cells[skipped].auto then
        ns.Actions.RemoveAuto(skipped)
        changed = true
    end
    local keep = PoolLookup(pool)
    for _, spellID in ipairs(pool) do
        local name = ns.SpellName(spellID)
        if not dismissed[name or ("spell:" .. spellID)] then
            local slot, sameRank = FindCell(cells, spellID, name)
            if slot then
                if not sameRank and cells[slot].auto then
                    ns.Actions.SetAuto(slot, spellID) -- new rank, same cell
                    changed = true
                end
            else
                slot = CellForNew(cells, keep)
                if slot then
                    ns.Actions.SetAuto(slot, spellID)
                    changed = true
                else
                    overflow = overflow + 1
                end
            end
        end
    end
    if PlaceHealingItem(cells, dismissed, keep) then changed = true end
    AutoFill.overflow = overflow
    if changed then ns.Actions.Apply() end
    return changed
end

-- Coalesced request from events. The timer callback records its errors
-- (ns.Fault) instead of raising them.
local RunScheduled = ns.Guard("autofill", function()
    scheduled = false
    AutoFill.Run()
end)
function AutoFill.Request()
    if scheduled then return end
    if not C_Timer or not C_Timer.After then return AutoFill.Run() end
    scheduled = true
    C_Timer.After(AutoFill.DELAY_SECONDS, RunScheduled)
end

function AutoFill.SetEnabled(enabled)
    ns.Settings.Get().autoFill = enabled and true or false
    if enabled then return AutoFill.Run() end
    AutoFill.status = "off"
    return true
end

-- Forget the spells the user removed, then fill again.
function AutoFill.ResetDismissed()
    if ns.InCombat() then return false, "changes to cells and keys are blocked in combat" end
    wipe(ns.Settings.Char().dismissed)
    AutoFill.Run()
    return true
end
