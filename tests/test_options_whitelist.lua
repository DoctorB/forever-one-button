-- Options are limited to bindings and the necessary UI/pixel settings
-- (criterion 10, docs/BINDINGS_AND_OPTIONS.md). Nothing is imported from
-- HCOneButton or other saved data.
local H = dofile("tests/harness/wow.lua")

-- HCOneButton data present on the same account must not seed anything.
HCOB_DB = {actionSlotKeys = {"SHIFT-1"}, diagPixel = false, prePullSafety = true, warriorAutoRend = true, locked = false}

local raw = {
    schema = 1, -- 0.1.0 layout: its account-wide cells migrate to the character spamButton = true, pullAdvisor = true, autoPull = true, priority = {1, 2}, rotation = "x",
    cells = {[1] = {kind = "macro", id = 1}, [2] = {kind = "spell", id = 5}, [3] = {kind = "spell", id = 5},
        [4] = {kind = "item", id = -3}, [31] = {kind = "spell", id = 9}, [6] = {kind = "spell", id = 6, extra = "spam"}},
    keys = {[1] = "BUTTON1", [2] = "shift-2", [3] = "SHIFT-2", [4] = "ctrl+alt+q", [31] = "F"},
    grid = {columns = 999, slots = -4, scale = "big", cellSize = 33.4, foo = true, locked = false, point = {"NOWHERE", "CENTER", 1, 2}},
    pixel = {enabled = false, color = {1, 0, 0}, size = 32, point = {"TOPLEFT", "TOPLEFT", 5, -5}},
}
local ns = H.Boot(raw)
local db = ForeverOneButtonDB

local function Keys(t)
    local list = {}
    for k in pairs(t) do list[#list + 1] = tostring(k) end
    table.sort(list)
    return table.concat(list, ",")
end
H.Equal(Keys(db), "autoFill,features,grid,hideBlizzardBar,keys,minimap,pixel,schema", "top-level whitelist: no cells, no spam/pull")
H.Equal(db.hideBlizzardBar, false, "Blizzard bar visible by default")
-- Features: every key from Settings.FEATURES with its default; nothing else.
local featureNames = {}
for name in pairs(ns.Settings.FEATURES) do featureNames[#featureNames + 1] = name end
table.sort(featureNames)
H.Equal(Keys(db.features), table.concat(featureNames, ","), "feature whitelist")
H.Equal(db.features.burstCue, true, "burst cue on by default")
H.Equal(db.features.groupHeals, false, "group heals off by default")
H.Equal(db.features.interruptMode, "kickPrefer", "interrupt mode default")
local again = ns.Settings.Sanitize({features = {burstCue = "yes", interruptMode = "spam", petHealBelow = 500,
    autoInterrupt = true}})
H.Equal(again.features.burstCue, false, "non-boolean -> off")
H.Equal(again.features.interruptMode, "kickPrefer", "unknown mode -> default")
H.Equal(again.features.petHealBelow, 90, "number clamped")
H.Equal(again.features.autoInterrupt, nil, "unknown feature dropped")
H.Check(not ns.Settings.SetFeature("burstCue", "maybe"), "boolean feature refuses other values")
H.Check(not ns.Settings.SetFeature("autoCast", true), "unknown feature refused")
ns.Commands.Handle("feature burstcue off")
H.Equal(ns.Settings.Feature("burstCue"), false, "/fob feature, any case")
ns.Commands.Handle("feature burstCue on")
local char = ForeverOneButtonCharDB
H.Equal(Keys(char), "cells,dismissed,schema", "character whitelist")
H.Equal(db.schema, 2, "schema upgraded")
H.Equal(Keys(db.grid), "cellSize,columns,locked,point,queueDepth,scale,shown,slots,spacing", "grid whitelist")
H.Equal(Keys(db.pixel), "combatOnly,enabled,locked,point", "pixel whitelist: no colour, size or protocol fields")
H.Equal(db.pixel.combatOnly, true, "combat-only pixel on by default")
H.Equal(db.grid.columns, 20, "columns clamped")
H.Equal(db.grid.slots, 1, "slots clamped")
H.Equal(db.grid.scale, 1.0, "invalid scale -> default")
H.Equal(db.grid.cellSize, 33, "integer size")
H.Equal(db.grid.locked, false, "lock flag kept")
H.Equal(db.grid.point[1], "CENTER", "invalid anchor -> default")
H.Equal(db.pixel.enabled, false, "pixel visibility kept")
H.Equal(db.pixel.point[3], 5, "pixel position kept")
H.Equal(Keys(char.cells), "2,6", "invalid, duplicate and out-of-range cells dropped")
H.Equal(Keys(char.cells[6]), "id,kind", "no extra cell fields")
H.Equal(Keys(db.keys), "2,4", "invalid, duplicate and out-of-range keys dropped")
H.Equal(db.keys[4], "CTRL-ALT-Q", "keys normalized")
H.Equal(HCOB_DB.actionSlotKeys[1], "SHIFT-1", "HCOneButton data left untouched")

-- Option surfaces: numeric rows match the grid whitelist exactly.
local listed = {}
for _, name in ipairs(ns.Options.NUMERIC_ORDER) do listed[name] = true end
for name in pairs(ns.Settings.GRID_LIMITS) do H.Check(listed[name], "option row for " .. name) end
H.Equal(#ns.Options.NUMERIC_ORDER, 6, "six numeric options")
H.Check(not ns.Settings.SetGridValue("spam", 1), "unknown option refused")
H.Check(not ns.Settings.SetGridValue("pullTimer", 1), "unknown option refused")

-- Open the window and inventory its controls. The window is drawn with
-- plain textures: switches for on/off settings, flat buttons whose caption
-- is button.label.
db.grid.slots = 12
H.Check(ns.Options.Open(), "options open")
local function Caption(f) return f.label and f.label.text end
local function InOptions(f)
    while f do
        if f == _G.ForeverOneButtonOptions then return true end
        f = f.parent
    end
    return false
end
local switches, buttons = {}, {}
for _, f in ipairs(H.frames) do
    if InOptions(f) then H.Check(f.template == nil, "no Blizzard template in the options: " .. tostring(f.template)) end
    if f.isSwitch then switches[#switches + 1] = f end
    if f.type == "Button" and Caption(f) then buttons[#buttons + 1] = f end
end
-- Features page: a switch per boolean feature, -/+ per number.
local featureChecks, featureNumbers = 0, 0
for _, row in ipairs(ns.Options.FEATURE_ORDER) do
    local kind = ns.Settings.FEATURES[row[1]].kind
    if kind == "boolean" then featureChecks = featureChecks + 1 elseif kind == "number" then featureNumbers = featureNumbers + 1 end
end
H.Equal(#switches, 8 + featureChecks, "grid shown/locked, pixel shown/locked/combat only, Blizzard bar, minimap button, automatic fill, features")
for _, s in ipairs(switches) do H.Equal(s.type, "CheckButton", "a switch keeps the checked state of a check button") end
local labels = {}
for _, b in ipairs(buttons) do local t = Caption(b); labels[t] = (labels[t] or 0) + 1 end
H.Equal(labels["Set key"], ns.MAX_SLOTS, "one Set key per cell")
H.Equal(labels["Clear"], ns.MAX_SLOTS, "one Clear per cell")
local keyLinks = {}
for _, b in ipairs(buttons) do if b.keyLink then keyLinks[b.keyLink] = b end end
H.Equal(#keyLinks, ns.MAX_SLOTS, "one Default/Unbind link per cell")
H.Equal(labels["-"], 6 + featureNumbers, "six layout decrement buttons plus the feature numbers")
H.Equal(labels["1-15"], 1, "first cell group button")
H.Equal(labels["16-30"], 1, "second cell group button")
H.Equal(labels["Pixel settings"], 1, "pixel settings behind one button")
H.Equal(labels["Reset pixel position"], 1, "pixel position reset kept")
H.Equal(labels["Reset grid layout"], 1, "grid layout reset kept")
for text in pairs(labels) do
    H.Check(not text:lower():find("spam") and not text:lower():find("pull") and not text:lower():find("priorit"), "no excluded control: " .. text)
end

-- Layout: every feature appears once, and no page runs past the window.
local seen, listedFeatures = {}, 0
for _, row in ipairs(ns.Options.FEATURE_ORDER) do
    H.Check(not seen[row[1]], "feature listed once: " .. row[1])
    seen[row[1]] = true
    listedFeatures = listedFeatures + 1
end
H.Equal(listedFeatures, #featureNames, "every feature has a row")
H.Equal(#ns.Options.pageExtents, 2 + #ns.Options.FEATURE_PAGES, "extent recorded for every page")
for index, extent in ipairs(ns.Options.pageExtents) do
    H.Check(extent <= ns.Options.PAGE_HEIGHT,
        string.format("page %d fits: %d <= %d", index, extent, ns.Options.PAGE_HEIGHT))
end

-- A switch drives its setting: the client flips the checked state, then
-- OnClick runs.
local function Toggle(switch)
    switch:SetChecked(not switch:GetChecked())
    switch:Click()
end
local burstSwitch
for _, s in ipairs(switches) do if s.feature == "burstCue" then burstSwitch = s end end
H.Equal(burstSwitch:GetChecked(), true, "burst cue switch on")
Toggle(burstSwitch)
H.Equal(ns.Settings.Feature("burstCue"), false, "switch turns the feature off")
H.Equal(burstSwitch.knob.color[1] < 0.5, true, "knob painted for off")
Toggle(burstSwitch)
H.Equal(ns.Settings.Feature("burstCue"), true, "and on again")

-- Key capture through the Set key button.
H.spells[5] = {name = "Five"}
local bind3 = {}
for _, b in ipairs(buttons) do if Caption(b) == "Set key" then bind3[b.cellSlot] = b end end
bind3[3]:Click()
local capture = _G.ForeverOneButtonKeyCapture
H.Check(capture.shown, "capture shown")
H.Equal(capture.keyboard, true, "capture takes the keyboard")
H.Equal(capture.propagate, false, "keys do not reach the game while capturing")
capture.scripts.OnKeyDown(capture, "LSHIFT")
H.Check(capture.shown, "bare modifier ignored")
H.ctrl = true
capture.scripts.OnKeyDown(capture, "5")
H.ctrl = false
H.Check(not capture.shown, "capture closed")
H.Equal(db.keys[3], "CTRL-5", "captured key stored for cell 3")
bind3[3]:Click()
capture.scripts.OnKeyDown(capture, "ESCAPE")
H.Equal(db.keys[3], "CTRL-5", "escape cancels")
bind3[7]:Click()
capture.scripts.OnMouseWheel(capture, 1)
H.Equal(db.keys[7], "MOUSEWHEELUP", "mouse wheel captured")

-- The key link: "Default" after a change, "Unbind" on the default key;
-- Unbind leaves the cell without a key, Default gives the default back.
H.Equal(Caption(keyLinks[3]), "Default", "changed key: the link gives the default back")
keyLinks[3]:Click()
H.Equal(db.keys[3], nil, "Default restored the default key")
H.Equal(Caption(keyLinks[3]), "Unbind", "default key: the link removes it")
keyLinks[3]:Click()
H.Equal(ns.Settings.KeyFor(3), nil, "Unbind left the cell without a key")
H.Equal(Caption(keyLinks[3]), "Default", "no key: the link gives the default back")
keyLinks[3]:Click()
H.Equal(ns.Settings.KeyFor(3), "SHIFT-3", "default key back")
-- Clear shows only on a filled cell and empties it.
local clears = {}
for _, b in ipairs(buttons) do if Caption(b) == "Clear" then clears[#clears + 1] = b end end
H.Check(clears[2].shown and not clears[3].shown, "Clear only on filled cells")
clears[2]:Click()
H.Equal(ns.Settings.Char().cells[2], nil, "Clear empties the cell")

-- Pixel settings open in a panel from the Layout footer and close with
-- another page.
ns.Options.ShowPage(1)
local pixelButton, pixelPanel
for _, b in ipairs(buttons) do if Caption(b) == "Pixel settings" then pixelButton = b end end
for _, b in ipairs(buttons) do if Caption(b) == "Reset pixel position" then pixelPanel = b.parent end end
H.Check(not pixelPanel.shown, "pixel panel closed at first")
pixelButton:Click()
H.Check(pixelPanel.shown, "pixel settings open")
ns.Options.ShowPage(2)
H.Check(not pixelPanel.shown, "pixel panel closes with another page")

-- Readability: every row has a tooltip and a short line under it, enums
-- show readable names, keys are written for players, the open tab is marked.
for _, row in ipairs(ns.Options.FEATURE_ORDER) do
    H.Check(type(row[3]) == "string" and row[3] ~= "", "tooltip text for " .. row[1])
    local sub = ns.Options.FEATURE_SUBS[row[1]]
    H.Check(type(sub) == "string" and sub ~= "" and #sub <= 60, "short line for " .. row[1])
    if row[4] then H.Check(ns.Settings.FEATURES[row[4]] ~= nil, "parent exists for " .. row[1]) end
    local spec = ns.Settings.FEATURES[row[1]]
    if spec.kind == "enum" then
        for value in pairs(spec.values) do
            H.Check(ns.Options.ENUM_NAMES[row[1]][value] ~= nil, "readable name for " .. row[1] .. "=" .. value)
        end
    end
end
H.Equal(ns.Options.KeyText("CTRL-SHIFT-1"), "Ctrl-Shift-1", "key text")
H.Equal(ns.Options.KeyText("BUTTON4"), "Mouse 4", "mouse key text")
H.Equal(ns.Options.KeyText("SHIFT--"), "Shift--", "minus key text")
ns.Options.ShowPage(4)
H.Equal(ns.Options.currentPage, 4, "reminders page open")
local tabCount, selected = 0, 0
for _, b in ipairs(buttons) do
    if b.isTab then
        tabCount = tabCount + 1
        if b.selected then selected = selected + 1 end
    end
end
H.Equal(tabCount, 4, "four tabs")
H.Equal(selected, 1, "only the open tab is marked")
-- Enum rows show the value on their button and move to the next one.
local styleButton
for _, b in ipairs(buttons) do if b.isChoice and not styleButton then styleButton = b end end
H.Check(Caption(styleButton):find("Kick first", 1, true) ~= nil, "interrupt style shows its value")
styleButton:Click()
H.Equal(ns.Settings.Feature("interruptMode"), "ccPrefer", "choice moves to the next value")
ns.Settings.SetFeature("interruptMode", "kickPrefer")
-- Dependent rows: off parent dims the child row and disables its control.
ns.Settings.SetFeature("precombat", false)
ns.Options.Refresh()
local greyed, active = 0, 0
for _, f in ipairs(switches) do
    if f.enabled == false then greyed = greyed + 1 elseif f.enabled == true then active = active + 1 end
end
H.Equal(greyed, 8, "reminder row off: its eight switches greyed")
ns.Settings.SetFeature("precombat", true)
ns.Options.Refresh()
greyed = 0
for _, f in ipairs(switches) do
    if f.enabled == false then greyed = greyed + 1 end
end
H.Equal(greyed, 0, "all reminder rows active again")
-- Top-off heal is off by default: its threshold buttons are greyed.
local minusButtons = {}
for _, b in ipairs(buttons) do if Caption(b) == "-" then minusButtons[#minusButtons + 1] = b end end
H.Equal(minusButtons[#minusButtons].enabled, false, "top-off threshold greyed while top-off heal is off")
ns.Settings.SetFeature("topoffHeal", true)
ns.Options.Refresh()
H.Equal(minusButtons[#minusButtons].enabled, true, "top-off threshold active with top-off heal on")
ns.Settings.SetFeature("topoffHeal", false)

-- Entering combat closes the window and any capture.
ns.Options.ShowPage(2)
bind3[8]:Click()
H.Check(capture.shown, "capture open before combat")
H.inCombat = true
H.Fire("PLAYER_REGEN_DISABLED")
H.Check(not capture.shown and not ns.Options.IsShown(), "closed on combat")
H.inCombat = false
H.Fire("PLAYER_REGEN_ENABLED")

H.Done("test_options_whitelist")
