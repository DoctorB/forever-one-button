-- Forever One Button: the suggestion queue.
--
-- Only the entries of the active tree's list are candidates (plus the class's
-- gap closers): a spell the list does not name, such as the other stance, is
-- never suggested, nor one the target cannot be affected by (Engine/Targets.lua). Each entry is ready when it is known, usable, off cooldown,
-- in range, not held back by a gate, not a DoT already ticking and not an
-- on-next-swing attack already queued. Ready
-- entries come first in list order; the others follow as "coming up". With
-- nothing ready in a fight, position 1 is a deliberate wait.
--
-- The result has the shape the panel and the pixel read:
--   {status, detail, entries = {{kind, id, base, ready}...}, count, tree, context}
-- A spell queued by the client during the global cooldown holds the spells
-- below it (Queue.PENDING_HOLD).
-- and an unchanged queue returns the previous snapshot object.
local ADDON_NAME, ns = ...

local Queue = {}
ns.Queue = Queue

Queue.MAX_ENTRIES = 10
Queue.GAP_CLOSER_MIN_YARDS = 8 -- Charge and Intercept start at 8 yards
Queue.GAP_CLOSER_DEBOUNCE = 3
local ATTACK_SPELL = 6603 -- "Attack": skipped while already swinging
-- A spell pressed during the global cooldown is queued by the client and
-- reported as current until it goes off. While it is, the spells below it
-- in the list wait: when the next one was suggested and pressed, the
-- client replaced the queued spell with it (Rogue, 2026-11-08:
-- Slice and Dice queued, Sinister Strike suggested, pressed and cast in
-- its place; "Another action is in progress"). Not for on-next-swing
-- attacks, which stay queued until the swing, and at most PENDING_HOLD
-- seconds, so a spell that stays current for another reason holds nothing.
Queue.PENDING_HOLD = 1.5
local pendingSince = {}

local STATUS, ENTRY = ns.STATUS, ns.ENTRY

local function Result(status, detail)
    return {status = status, detail = detail, entries = {}, count = 0}
end

local function Same(a, b)
    if not b or a.status ~= b.status or a.count ~= b.count or a.tree ~= b.tree or a.context ~= b.context
        or a.detail ~= b.detail or a.leveling ~= b.leveling or a.why ~= b.why then
        return false
    end
    for i = 1, a.count do
        local x, y = a.entries[i], b.entries[i]
        if x.kind ~= y.kind or x.id ~= y.id or x.ready ~= y.ready or x.burst ~= y.burst
            or x.emergency ~= y.emergency then
            return false
        end
    end
    return true
end

-- True when the client reports the spell as current: Attack swinging, or an
-- on-next-swing attack (Heroic Strike, Cleave, Maul, Raptor Strike) already
-- queued. Unknown or secret answers count as false.
local function Current(spellID)
    if not (C_Spell and C_Spell.IsCurrentSpell) then return false end
    local ok, on = pcall(C_Spell.IsCurrentSpell, spellID)
    return ok and not ns.IsSecret(on) and on == true
end
Queue.Current = Current

local function Attacking() return Current(ATTACK_SPELL) end

-- Auto-repeat spells (Auto Shot, a wand's Shoot) toggle off when pressed
-- again: never suggested while running.
local function Repeating(spellID)
    if not (C_Spell and C_Spell.IsAutoRepeatSpell) then return false end
    local ok, on = pcall(C_Spell.IsAutoRepeatSpell, spellID)
    return ok and not ns.IsSecret(on) and on == true
end

local function NextSwing(entry, id)
    local nextSwing = ns.Data.Defaults.nextSwing or {}
    return nextSwing[id] or nextSwing[entry.id] or false
end

-- True when a known melee range reference (Defaults.rangeReferences, up to
-- Queue.MELEE_YARDS) does not reach the target.
local function BeyondMelee()
    for refID, yards in pairs(ns.Data.Defaults.rangeReferences) do
        if yards <= Queue.MELEE_YARDS then
            local known = ns.Ranks.HighestKnown(refID)
            if known and ns.State.InRange(known) == false then return true end
        end
    end
    return false
end

-- Ready or the tier it waits in: 1 cooldown/resources, 2 barred (wrong
-- stance or form), 3 held back (gate, range, DoT up, already queued), and
-- the reason, for the diagnostic log: cd, res, use, cur, range, dot, gate.
-- A queued on-next-swing attack is not pressed again: it waits for the
-- swing, and repeated presses can land after the target has died.
local function Evaluate(entry, id, ctx)
    local usable, noResources = ns.State.Usable(id)
    if ns.State.OnCooldown(id) == true then return false, 1, "cd" end
    if noResources == true then return false, 1, "res" end
    if usable == false then return false, 2, "use" end
    if Current(id) then return false, 3, "cur" end
    if ctx.targetAttackable then
        local inRange = ns.State.InRange(id)
        -- An on-next-swing attack has no range of its own: out of melee the
        -- client refuses every press (logs of 2026-11-27: 288 refusals).
        -- Its own answer and a single melee strike still in reach are not
        -- enough (log of 2026-11-28: ready with Sunder Armor and Rend out
        -- of range): one melee strike out of range holds it.
        if inRange ~= false and NextSwing(entry, id) and BeyondMelee() then inRange = false end
        if inRange == false then return false, 3, "range" end
    end
    -- `refresh` (Data/Leveling.lua): cast again while the debuff is up.
    if not entry.refresh and ns.Dots.Active(id) == true then return false, 3, "dot" end
    if ns.Gates.Blocks(entry.gates, ctx) then return false, 3, "gate" end
    return true
end

-- An entry only used from stealth (Garrote, Cheap Shot...): it opens the
-- fight, so the combat-only pixel publishes it (Bridge/Model.lua).
local function StealthOpener(entry)
    for _, gate in ipairs(entry.gates or {}) do
        if gate.t == "stealth" and not gate.neg then return true end
    end
    return nil
end

-- A list's home stance that is not learned yet (Berserker Stance before
-- level 30) stands for the stance the abilities use until then, with the
-- same "not already in it" gate.
Queue.STANCE_FALLBACK = {[2458] = 2457}
local fallbackEntries = {}
function Queue.HomeStance(entry)
    local fallback = Queue.STANCE_FALLBACK[entry.id]
    if not fallback or ns.Ranks.HighestKnown(entry.id) then return entry end
    fallbackEntries[fallback] = fallbackEntries[fallback]
        or {id = fallback, gates = {{t = "buff", id = fallback, neg = true}}}
    return fallbackEntries[fallback]
end

-- Out of melee reach for a gap closer. A Warrior's range references are
-- Charge (25 yd) and the melee strikes (5 yd): between 8 and 25 yards no
-- reference answers for 8 yards, and Charge never led the queue (in-game
-- check 42, 2026-11-21). Then the melee references decide; the gap
-- closer's own range check (Charge refuses a target closer than 8 yards)
-- keeps it out of the 5-8 yard band.
Queue.MELEE_YARDS = 5
local function OutOfReach()
    local within = ns.State.TargetWithin(Queue.GAP_CLOSER_MIN_YARDS)
    if within ~= nil then return within == false end
    return ns.State.TargetWithin(Queue.MELEE_YARDS) == false
end

-- No gap closer while another one is still carrying the player in: right
-- after Charge the target still reads out of reach, and Intercept came up
-- 0.1-0.2 s after each of 7 Charges (ARIANOLOVER log of 2027-01-02), its
-- 10 rage and cooldown spent for nothing.
local function GapCloserRecent(closers)
    for _, first in ipairs(closers) do
        local since = ns.State.SecondsSinceCast(first)
        if since and since < Queue.GAP_CLOSER_DEBOUNCE then return true end
    end
    return false
end

local function GapCloser(class, ctx)
    if not ctx.targetAttackable or not OutOfReach() then return nil end
    local closers = ns.Data.Defaults.gapClosers[class] or {}
    if GapCloserRecent(closers) then return nil end
    for _, first in ipairs(closers) do
        local id = ns.Ranks.Pressed(first)
        if id and ns.State.OnCooldown(id) ~= true
            and ns.State.Usable(id) ~= false and ns.State.InRange(id) ~= false then
            return id, first
        end
    end
    return nil
end

-- Burst cue: in a fight, the first ready burst cooldown of the class
-- (Defaults.burstTriggers) that the list itself calls moves to position 2,
-- or stays at 1 when it already leads, and is marked. Never on a lone
-- non-boss target about to die.
Queue.DYING_PCT = 20
local function ApplyBurst(entries, class, ctx)
    if not (ns.Settings.Feature("burstCue") and ns.InCombat()) then return end
    if ctx.enemies == 1 and not ctx.targetBoss and ns.State.HealthBelow("target", Queue.DYING_PCT) == true then return end
    local triggers = {}
    for _, id in ipairs(ns.Data.Defaults.burstTriggers[class] or {}) do triggers[id] = true end
    for index, item in ipairs(entries) do
        if item.ready and triggers[item.base] then
            item.burst = true
            if index > 2 then
                table.remove(entries, index)
                table.insert(entries, 2, item)
            end
            return
        end
    end
end

function Queue.Build(previous)
    local class = ns.Trees.Class()
    if not (class and ns.Data.Rotations.classes[class]) then
        local result = Result(STATUS.MISSING, "no priority list for this class")
        if Same(result, previous) then return previous end
        return result
    end
    local enemies = ns.State.EnemyCount()
    local ctx = {targetAttackable = ns.State.TargetAttackable()}
    if ctx.targetAttackable and enemies < 1 then enemies = 1 end
    ctx.enemies = enemies
    ctx.targetBoss = ctx.targetAttackable and ns.State.TargetIsBoss() == true
    local tree = ns.Trees.Pick(class)
    local list, context, leveling = ns.Trees.List(class, tree, ns.Trees.Context(enemies))
    local result = Result(STATUS.OK)
    result.tree, result.context, result.leveling = tree, context, leveling
    if not list then
        result.detail = "no list for " .. tostring(tree) .. " " .. tostring(context)
        if Same(result, previous) then return previous end
        return result
    end

    -- Mana starvation (gate `starved`): something lacks resources and nothing
    -- else is usable. Settled before the gates read it.
    -- A spell is listed once, except for a second entry marked `again`
    -- (Data/Leveling.lua): it stands lower in the list and is used only when
    -- the first one waits. An entry marked `rotation` is kept whatever role
    -- the imported data gives the ability (Shield Block for a tank).
    local candidates, seen, hasAgain = {}, {}, {}
    local roles, activeForm = ns.Data.Defaults.abilityRoles, ns.State.ActiveForm()
    local attacking = Attacking()
    for _, listed in ipairs(list) do
        local entry = Queue.HomeStance(listed)
        local first = entry.id
        local id = ns.Ranks.Pressed(first)
        local role = roles[first]
        local again = entry.again == true and seen[first] == 1
        if id and (not seen[first] or again)
            and (role == nil or role == "mixed" or entry.rotation == true)
            and not (activeForm and activeForm == first)
            and not (first == ATTACK_SPELL and attacking)
            and not Repeating(id)
            and not (ctx.targetAttackable and ns.Targets.Allows(id) == false)
            and not ns.Targets.Held(id)
            and not (not ns.InCombat() and ns.Precombat.Offered(first)) then
            seen[first] = (seen[first] or 0) + 1
            if again then hasAgain[first] = true end
            candidates[#candidates + 1] = {entry = entry, id = id, first = first, again = again or nil}
        end
    end
    local anyUsable = false
    for _, c in ipairs(candidates) do
        local usable, noResources = ns.State.Usable(c.id)
        if noResources then ctx.sawNoResources = true end
        if usable == true and not noResources then anyUsable = true end
    end
    ctx.starved = ctx.sawNoResources == true and not anyUsable

    if #candidates == 0 then
        result.detail = string.format("none of %d list entries known or usable here", #list)
    end

    -- why: each candidate in list order, "5171+" ready or "1757-res" with
    -- the reason it waits (diagnostic log only).
    local ready, waiting, why = {}, {{}, {}, {}}, {}
    local now, heldBy, stillPending = GetTime(), nil, {}
    local nextSwing = ns.Data.Defaults.nextSwing or {}
    local deferred = {} -- first entry waiting, kept until its `again` entry is seen
    for _, c in ipairs(candidates) do
        local earlier = c.again and deferred[c.first]
        if not c.again or earlier then
            local ok, tier, reason = Evaluate(c.entry, c.id, ctx)
            if reason == "cur" then
                pendingSince[c.id] = pendingSince[c.id] or now
                stillPending[c.id] = true
                if not heldBy and not nextSwing[c.id] and not nextSwing[c.first]
                    and now - pendingSince[c.id] <= Queue.PENDING_HOLD then
                    heldBy = c.id
                end
            else
                pendingSince[c.id] = nil
                if ok and heldBy then ok, tier, reason = false, 3, "held" end
            end
            local item = {kind = ENTRY.SPELL, id = c.id, base = c.first, ready = ok, opener = StealthOpener(c.entry)}
            if ok then
                ready[#ready + 1] = item
            elseif earlier then
                table.insert(waiting[earlier.tier], earlier.item)
            elseif hasAgain[c.first] then
                deferred[c.first] = {item = item, tier = tier}
            else
                table.insert(waiting[tier], item)
            end
            if earlier then deferred[c.first] = nil end
            why[#why + 1] = c.id .. (ok and "+" or ("-" .. reason))
        end
    end
    result.why = table.concat(why, ",")
    for id in pairs(pendingSince) do
        if not stillPending[id] then pendingSince[id] = nil end
    end

    local entries = {}
    local gapID, gapFirst = GapCloser(class, ctx)
    if gapID then
        entries[1] = {kind = ENTRY.SPELL, id = gapID, base = gapFirst, ready = true, gapCloser = true}
    elseif #ready == 0 and (ns.InCombat() or ctx.targetAttackable) and #candidates > 0 then
        entries[1] = {kind = ENTRY.WAIT, id = ns.WAIT_ID}
    end
    for _, item in ipairs(ready) do
        if item.base ~= gapFirst then entries[#entries + 1] = item end
    end
    for tier = 1, 3 do
        for _, item in ipairs(waiting[tier]) do
            if item.base ~= gapFirst then entries[#entries + 1] = item end
        end
    end
    ApplyBurst(entries, class, ctx)
    -- Critical health: the emergency heal leads, replacing a wait.
    local heal = ns.Defensives.EmergencyHeal()
    if heal then
        for i = #entries, 1, -1 do
            if entries[i].kind == ENTRY.WAIT or entries[i].id == heal.id then table.remove(entries, i) end
        end
        table.insert(entries, 1, heal)
    end
    for i = 1, math.min(#entries, Queue.MAX_ENTRIES) do result.entries[i] = entries[i] end
    result.count = #result.entries
    result.candidates, result.ready = #candidates, #ready
    if Same(result, previous) then return previous end
    return result
end

-- Position 1 as the pixel needs it: an executable spell, or nil.
function Queue.Head(snapshot)
    if not snapshot or snapshot.status ~= STATUS.OK then return nil end
    local first = snapshot.entries[1]
    if first and first.ready and (first.kind == ENTRY.SPELL or first.kind == ENTRY.ITEM) then return first.id end
    return nil
end

local frame = CreateFrame("Frame")
Queue.frame = frame
frame:RegisterUnitEvent("UNIT_SPELLCAST_SUCCEEDED", "player")
for _, event in ipairs({"SPELLS_CHANGED", "PLAYER_TALENT_UPDATE", "TRAIT_CONFIG_UPDATED", "UPDATE_SHAPESHIFT_FORM"}) do
    pcall(frame.RegisterEvent, frame, event)
end
frame:SetScript("OnEvent", ns.Guard("queue", function(_, event, ...)
    if event == "UNIT_SPELLCAST_SUCCEEDED" then
        local spellID = select(3, ...)
        if type(spellID) == "number" and not ns.IsSecret(spellID) then ns.Dots.NoteCast(spellID) end
    else
        ns.Trees.Invalidate()
    end
end))
