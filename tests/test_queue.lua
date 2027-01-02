-- Suggestion engine: priority lists, gates, ranks, trees, contexts, gap
-- closers, DoTs, wait, and the stance loop JustAC 6.0.0 produced.
local H = dofile("tests/harness/wow.lua")
local ns = H.Boot(nil)
local Q = ns.Queue
local RAGE = 1

local NAMES = {
    [6673] = "Battle Shout", [7386] = "Sunder Armor", [772] = "Rend", [78] = "Heroic Strike",
    [2687] = "Bloodrage", [2457] = "Battle Stance", [71] = "Defensive Stance", [100] = "Charge",
    [6343] = "Thunder Clap", [5308] = "Execute", [7384] = "Overpower", [1715] = "Hamstring",
    [6572] = "Revenge", [845] = "Cleave", [1160] = "Demoralizing Shout",
}
for id, name in pairs(NAMES) do
    H.spells[id] = {name = name}
    H.known[id] = true
end
H.known[7384], H.known[5308], H.known[845], H.known[1160] = nil, nil, nil, nil
H.forms = {2457, 71}
H.activeForm = 1
H.units.player = {health = 100, healthMax = 100, power = {[RAGE] = 50}, powerMax = {[RAGE] = 100}}
H.units.target = {health = 100, healthMax = 100, attackable = true, guid = "mob-1"}
H.auras.player[6673] = {expirationTime = H.now + 120} -- Battle Shout up

local function Fresh() H.now = H.now + 1 end
local function Ids(snapshot)
    local out = {}
    for i = 1, snapshot.count do
        local e = snapshot.entries[i]
        out[i] = (e.kind == ns.ENTRY.WAIT and "wait" or tostring(e.id)) .. (e.ready and "" or "~")
    end
    return table.concat(out, ",")
end
local function Build() Fresh(); return Q.Build(nil) end
local function Has(snapshot, id) return ("," .. Ids(snapshot) .. ","):find("," .. id .. "~?,") ~= nil end

-- Arms (no talent data: the default tree), one target, in melee.
local s = Build()
H.Equal(s.status, ns.STATUS.OK, "status")
H.Equal(s.tree, "arms", "default tree")
H.Equal(s.context, "st", "one target")
-- Sunder (no stack yet), Rend, Heroic Strike (rage 50 >= 40, one target),
-- Bloodrage (rage < 90, health > 50); Battle Stance is skipped (already in
-- it); Battle Shout waits (buff up); Hamstring waits (rage not > 80).
H.Equal(Ids(s), "7386,772,78,2687,6673~,1715~", "arms list order")
H.Equal(Q.Head(s), 7386, "head")
-- The diagnostic log reads why each candidate waits.
H.Check(s.why:find("7386+", 1, true) ~= nil, "ready entry marked +: " .. s.why)
H.Check(s.why:find("6673-gate", 1, true) ~= nil, "Battle Shout held by its gate: " .. s.why)
H.spells[772].noResources = true
local starved = Build()
H.Check(starved.why:find("772-res", 1, true) ~= nil, "Rend short of rage: " .. starved.why)
H.spells[772].noResources = nil

-- An unchanged queue is the same snapshot object.
Fresh()
H.Check(Q.Build(s) == s, "unchanged queue reuses the snapshot")

-- Heroic Strike already queued (on the next swing): not pressed again until
-- the swing; repeated presses could land after the target has died.
local function ReadyOf(snapshot, id)
    for i = 1, snapshot.count do
        if snapshot.entries[i].id == id then return snapshot.entries[i].ready end
    end
end
H.Equal(ReadyOf(s, 78), true, "Heroic Strike ready before it is queued")
H.currentSpells[78] = true
s = Build()
H.Equal(ReadyOf(s, 78), false, "queued Heroic Strike waits for the swing")
H.Equal(Ids(s), "7386,772,2687,6673~,78~,1715~", "queued Heroic Strike moves to the waiting entries")
H.Equal(Q.Head(s), 7386, "head unchanged")
H.currentSpells[78] = nil
s = Build()
H.Equal(ReadyOf(s, 78), true, "swing done: Heroic Strike ready again")
-- A spell queued during the global cooldown holds the spells below it: the
-- next one is not suggested, so a press cannot replace the queued spell (Rogue 2026-11-08, Slice and Dice / Sinister Strike).
H.currentSpells[7386] = true
s = Build()
H.Equal(Q.Head(s), nil, "Sunder queued: nothing below it is pressed")
H.Equal(s.entries[1].kind, ns.ENTRY.WAIT, "a deliberate wait")
H.Check(s.why:find("772-held", 1, true) ~= nil, "Rend held: " .. s.why)
H.Check(s.why:find("7386-cur", 1, true) ~= nil, "Sunder pending")
H.currentSpells[7386] = nil
H.currentSpells[772] = true
s = Build()
H.Equal(Q.Head(s), 7386, "a spell above the queued one is still suggested")
H.Check(s.why:find("2687-held", 1, true) ~= nil, "Bloodrage, below Rend, held: " .. s.why)
-- Current for longer than a global cooldown: not a queued press, holds nothing.
Build()
s = Build()
H.Check(s.why:find("held", 1, true) == nil, "no hold after PENDING_HOLD: " .. s.why)
H.currentSpells[772] = nil
H.currentSpells[78] = true
s = Build()
H.Check(s.why:find("held", 1, true) == nil, "a queued Heroic Strike holds nothing: " .. s.why)
H.currentSpells[78] = nil
H.currentSpells[772] = true
s = Build()
H.Check(s.why:find("2687-held", 1, true) ~= nil, "queued again: the hold starts over")
H.currentSpells[772] = nil
s = Build()
H.Equal(Q.Head(s), 7386, "nothing queued: normal list")
H.secretSpellbook = true
H.Equal(Q.Current(78), false, "a secret answer is not 'queued'")
H.secretSpellbook = false

-- Ranks: the pressed rank is suggested.
H.known[284] = true
H.spells[284] = {name = "Heroic Strike"}
s = Build()
H.Check(Ids(s):find("284"), "Heroic Strike rank 2")

-- Rage 20: Heroic Strike held back; Bloodrage still fine.
H.units.player.power[RAGE] = 20
s = Build()
H.Equal(Ids(s), "7386,772,2687,6673~,284~,1715~", "low rage")

-- Rend cast on this target: ticking, so it waits; another target: needed again.
H.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "g", 772)
s = Build()
H.Equal(Ids(s), "7386,2687,6673~,772~,284~,1715~", "Rend ticking")
H.units.target.guid = "mob-2"
s = Build()
H.Check(Ids(s):find("772,"), "Rend on a new target")
H.units.target.guid = "mob-1"

-- Nothing ready in a fight: wait first, then what comes up.
H.inCombat = true
for id in pairs(NAMES) do H.spells[id].noResources = true end
H.spells[284].noResources = true
s = Build()
H.Equal(s.entries[1].kind, ns.ENTRY.WAIT, "wait when nothing is ready")
H.Equal(Q.Head(s), nil, "wait has no pixel head")
for id in pairs(NAMES) do H.spells[id].noResources = nil end
H.spells[284].noResources = nil

-- Out of melee: Charge first.
H.spells[100].inRange = true
local refs = ns.Data.Defaults.rangeReferences
for id, yards in pairs(refs) do
    H.known[id] = true
    H.spells[id] = H.spells[id] or {name = "probe " .. id}
    H.spells[id].inRange = yards >= 25 -- target between 8 and 25 yards
end
H.inCombat = false
s = Build()
H.Equal(s.entries[1].id, 100, "Charge as gap closer")
H.Check(s.entries[1].gapCloser, "marked as gap closer")
H.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "g", 100)
s = Build()
H.Check(s.entries[1].id ~= 100, "no Charge right after Charge")
-- Nor Intercept (ARIANOLOVER log of 2027-01-02: Intercept shown 0.1-0.2 s
-- after each of 7 Charges, 10 rage and a 30 s cooldown spent while Charge
-- was already carrying the warrior in); nor Charge right after Intercept.
H.known[20252], H.spells[20252] = true, {name = "Intercept", inRange = true}
s = Build()
H.Check(not s.entries[1].gapCloser, "no Intercept right after Charge")
H.now = H.now + Q.GAP_CLOSER_DEBOUNCE + 0.1
H.spells[100].cooldown = true
s = Build()
H.Equal(s.entries[1].id, 20252, "Intercept once the Charge has had its time")
H.spells[100].cooldown = nil
H.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "i", 20252)
s = Build()
H.Check(not s.entries[1].gapCloser, "no Charge right after Intercept")
H.known[20252], H.spells[20252] = nil, nil
-- Forever's own Charge (1240287, share of 2026-11-20) is the same gap closer.
H.known[100] = nil
H.known[1240287], H.spells[1240287] = true, {name = "Charge", inRange = true}
H.now = H.now + 10
s = Build()
H.Equal(s.entries[1].id, 1240287, "Forever's Charge as gap closer")
H.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "g2", 1240287)
s = Build()
H.Check(s.entries[1].id ~= 1240287, "no Charge right after Forever's Charge")
H.known[1240287], H.spells[1240287] = nil, nil
H.known[100] = true
for id in pairs(refs) do H.spells[id].inRange = true end

-- A Warrior knows only Charge (25 yd) and melee references (5 yd): nothing
-- answers for 8 yards (in-game check 42 failed this way, 2026-11-21).
local warriorRefs = {[100] = true, [772] = true, [7386] = true, [1715] = true}
for id in pairs(refs) do
    if not warriorRefs[id] then H.known[id] = nil end
end
local function Place(charge, melee)
    H.spells[100].inRange = charge
    for id in pairs(warriorRefs) do
        if id ~= 100 then H.spells[id].inRange = melee end
    end
end
H.now = H.now + 10
Place(true, false) -- 8 to 25 yards
s = Build()
H.Equal(s.entries[1].id, 100, "Charge between 8 and 25 yards with warrior references only")
H.Check(s.entries[1].gapCloser, "marked as gap closer, warrior references only")
Place(false, false) -- 5 to 8 yards, or beyond 25: Charge refuses
s = Build()
H.Check(not s.entries[1].gapCloser, "no Charge when Charge cannot reach")
Place(true, true) -- in melee
s = Build()
H.Check(not s.entries[1].gapCloser, "no Charge in melee")
-- Heroic Strike has no range of its own: out of melee it waits, like the
-- other strikes (logs of 2026-11-27: pressed and refused ten times a second).
local heroic = ns.Ranks.HighestKnown(78)
H.Check(s.why:find(heroic .. "-range", 1, true) == nil, "Heroic Strike in reach in melee: " .. s.why)
Place(false, false)
s = Build()
H.Check(s.why:find(heroic .. "-range", 1, true) ~= nil, "Heroic Strike waits out of melee: " .. s.why)
-- One melee strike still answering "in reach" and Heroic Strike's own "in
-- range" do not free it (log of 2026-11-28).
H.spells[1715].inRange = true
H.spells[heroic].inRange = true
s = Build()
H.Check(s.why:find(heroic .. "-range", 1, true) ~= nil, "one strike out of range holds Heroic Strike: " .. s.why)
H.spells[heroic].inRange = nil
Place(true, true)
for id in pairs(refs) do
    H.known[id] = true
    H.spells[id].inRange = true
end

-- Execute below 20% once known.
H.known[5308] = true
H.spells[5308] = {name = "Execute"}
H.units.target.health = 15
s = Build()
H.Check(Ids(s):find("^7386,5308"), "Execute in execute range")
H.units.target.health = 100

-- Three enemies: the aoe list (Thunder Clap after Battle Shout).
for i = 1, 3 do H.units["nameplate" .. i] = {attackable = true, threat = 1} end
s = Build()
H.Equal(s.context, "aoe", "aoe context")
H.Equal(s.entries[1].id, 6343, "Thunder Clap leads the aoe list")
for i = 1, 3 do H.units["nameplate" .. i] = nil end

-- Protection talents: Defensive Stance is on the list and suggested in
-- Battle Stance; in Defensive Stance nothing brings Battle Stance back.
H.talents = {Arms = 0, Fury = 0, Protection = 5}
ns.Trees.Invalidate()
s = Build()
H.Equal(s.tree, "protection", "most points in Protection")
H.Equal(s.entries[1].id, 71, "Defensive Stance from Battle Stance")
H.activeForm = 2
ns.Trees.Invalidate()
H.inCombat = true
-- Thunder Clap needs Battle Stance; no rage for the rest.
H.spells[6343].usable = false
for _, id in ipairs({7386, 284, 6572}) do H.spells[id].noResources = true end
for _ = 1, 20 do
    s = Build()
    H.Check(not Has(s, 2457), "never Battle Stance on the Protection list: " .. Ids(s))
end
H.Equal(s.entries[1].kind, ns.ENTRY.WAIT, "Protection without rage: wait")
for _, id in ipairs({7386, 284, 6572}) do H.spells[id].noResources = nil end
s = Build()
H.Equal(s.entries[1].id, 6572, "rage back: Revenge leads (Shield Slam unknown)")
H.inCombat = false

-- Arms in Defensive Stance: the list asks for Battle Stance; Battle Stance
-- never asks for Defensive Stance.
H.talents = nil
ns.Trees.Invalidate()
for id in pairs(NAMES) do H.spells[id].usable = false end
H.spells[2457].usable = true
s = Build()
H.Equal(s.entries[1].id, 2457, "Arms in Defensive Stance: Battle Stance")
H.activeForm = 1
for id in pairs(NAMES) do H.spells[id].usable = nil end
s = Build()
H.Check(not Has(s, 71), "Arms in Battle Stance never suggests Defensive Stance")

-- Burst cue: a ready Death Wish (on the Arms list) moves to position 2 in a
-- fight; not out of combat, not when switched off, not on a lone dying mob.
H.spells[12328] = {name = "Death Wish"}
H.known[12328] = true
H.auras.player[6673] = nil -- Battle Shout missing: it leads
Build() -- read as absent out of combat, so no remembered expiry
H.inCombat = true
s = Build()
H.Equal(Ids(s):sub(1, 16), "6673,12328,7386,", "Death Wish at position 2")
H.Check(s.entries[2].burst, "marked as burst")
H.inCombat = false
s = Build()
H.Equal(Ids(s):sub(1, 16), "6673,7386,12328,", "no burst cue out of combat")
H.inCombat = true
ns.Settings.SetFeature("burstCue", false)
s = Build()
H.Check(not s.entries[3].burst and s.entries[2].id == 7386, "burst cue off")
ns.Settings.SetFeature("burstCue", true)
H.units.target.health = 10
s = Build()
H.Check(s.entries[2].id ~= 12328, "no burst on a dying non-boss")
H.units.target.classification = "worldboss"
s = Build()
H.Equal(s.entries[2].id, 12328, "burst on a dying boss")
H.units.target.health, H.units.target.classification = 100, nil
H.inCombat = false
H.auras.player[6673] = {expirationTime = H.now + 600}

-- In-game 2026-10-16: the queue stayed empty for 18 s after a pull. With the
-- spellbook answering in secrets in combat, the spells known out of combat
-- stay known and nothing raises.
s = Build()
local before = s.count
H.Check(before > 0, "queue out of combat")
H.inCombat = true
H.secretSpellbook = true
s = Build()
H.Equal(s.status, ns.STATUS.OK, "no error with a secret spellbook")
H.Equal(s.count, before, "same entries with a secret spellbook")
H.Equal(s.candidates > 0, true, "candidates counted")
H.secretSpellbook = false
H.inCombat = false
-- A list where nothing is known says so.
for id in pairs(NAMES) do H.known[id] = nil end
for _, id in ipairs({284, 12328, 5308}) do H.known[id] = nil end
s = Build()
H.Check(s.detail and s.detail:find("none of"), "detail when no list entry is known")
for id in pairs(NAMES) do H.known[id] = true end
H.known[284], H.known[12328] = true, true

-- Fury before level 30: Berserker Stance is not known, so the list's home
-- stance is Battle Stance. In Defensive Stance with everything barred it is
-- suggested; in Battle Stance nothing stance-related appears.
H.talents = {Arms = 0, Fury = 5, Protection = 0}
ns.Trees.Invalidate()
H.activeForm = 2
for _, spell in pairs(H.spells) do spell.usable = false end
H.spells[2457].usable = true
s = Build()
H.Equal(s.tree, "fury", "fury talents")
H.Equal(s.entries[1].id, 2457, "Fury in Defensive Stance: back to Battle Stance")
H.activeForm = 1
for _, spell in pairs(H.spells) do spell.usable = nil end
s = Build()
H.Check(not Has(s, 2457) and not Has(s, 2458) and not Has(s, 71), "Fury in Battle Stance: no stance")
H.known[2458] = true
H.spells[2458] = {name = "Berserker Stance"}
H.forms = {2457, 71, 2458}
s = Build()
H.Check(Has(s, 2458) and not Has(s, 2457), "Berserker Stance known: it is the home stance")
H.known[2458], H.forms = nil, {2457, 71}
H.talents = nil
ns.Trees.Invalidate()

-- Sunder Armor (Arms list: only while the target has none): counted from
-- own casts while target debuffs are unreadable in combat.
H.inCombat = true
H.auras.target[7386] = nil
s = Build()
H.Check(Has(s, 7386) and s.entries[1].id ~= nil, "no Sunder yet")
local sunderReady
for i = 1, s.count do if s.entries[i].id == 7386 then sunderReady = s.entries[i].ready end end
H.Equal(sunderReady, true, "Sunder ready before the first application")
H.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "g", 7386)
s = Build()
for i = 1, s.count do if s.entries[i].id == 7386 then sunderReady = s.entries[i].ready end end
H.Equal(sunderReady, false, "one Sunder on the target: held back")
H.Equal(ns.Dots.Stacks(7386), 1, "one application counted")
H.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "g", 7386)
H.Equal(ns.Dots.Stacks(7386), 2, "two applications")
-- A secret GUID in combat: the target counter still identifies the target.
H.units.target.guid = H.Secret()
H.Equal(ns.Dots.Stacks(7386), 2, "same target with a secret GUID")
H.Fire("PLAYER_TARGET_CHANGED")
H.Equal(ns.Dots.Stacks(7386), 0, "new target")
H.units.target.guid = "mob-1"
H.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "g", 7386)
H.now = H.now + 31
H.Equal(ns.Dots.Stacks(7386), 0, "expired after 30 s")

-- Demoralizing Shout hits the pack around the player: a new target does not
-- ask for it again; it runs out after its duration or at the end of the fight.
H.units.target.guid = "mob-1"
H.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "g", 1160)
H.Equal(ns.Dots.Active(1160), true, "shout up on the target")
H.units.target.guid = "mob-2"
H.Fire("PLAYER_TARGET_CHANGED")
H.Equal(ns.Dots.Active(1160), true, "shout still up on the next mob of the pack")
H.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "g", 772)
H.units.target.guid = "mob-3"
H.Fire("PLAYER_TARGET_CHANGED")
H.Equal(ns.Dots.Active(772), false, "Rend stays per target")
H.units.target.guid = "mob-2"
H.Fire("PLAYER_TARGET_CHANGED")
H.Equal(ns.Dots.Active(772), true, "back on the target that has it: Rend still up")
H.units.target.guid = "mob-3"
H.Fire("PLAYER_TARGET_CHANGED")
H.now = H.now + 46
H.Equal(ns.Dots.Active(1160), false, "shout ran out after 45 s")
H.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "g", 1160)
H.inCombat = false
H.Fire("PLAYER_REGEN_ENABLED")
H.Equal(ns.Dots.Active(1160), false, "next fight: shout again")

-- A class without data.
H.class = "DEATHKNIGHT"
s = Build()
H.Equal(s.status, ns.STATUS.MISSING, "no list for the class")
H.class = "WARRIOR"

H.Done("test_queue")
