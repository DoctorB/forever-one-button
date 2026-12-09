-- Forever One Button: options window.
--
-- Exposes exactly the whitelist in docs/BINDINGS_AND_OPTIONS.md: grid layout,
-- pixel position/visibility, the cell -> action -> key associations and the
-- engine features (burst cue, interrupts, defensives, reminders).
-- Flat dark style from UI/Style.lua: no Blizzard templates. Non-secure;
-- closed on entering combat, refuses to open in combat.
local ADDON_NAME, ns = ...

local Options = {}
ns.Options = Options

local S = ns.Style
local P = S.PALETTE

local LABELS = {
    slots = "Cells",
    columns = "Columns",
    cellSize = "Cell size",
    spacing = "Spacing",
    scale = "Scale",
    queueDepth = "Numbered moves",
}
local NUMERIC_SUBS = {
    slots = "How many the grid shows",
    columns = "Cells in each row",
    cellSize = "Edge of each cell",
    spacing = "Gap between cells",
    scale = "Size of the whole grid",
    queueDepth = "Next moves numbered",
}
local NUMERIC_TIPS = {
    slots = "How many cells the grid shows.",
    columns = "Cells in each row.",
    cellSize = "Edge of each cell.",
    spacing = "Gap between cells.",
    scale = "Size of the whole grid.",
    queueDepth = "How many upcoming moves get a number on their cell.",
}
Options.NUMERIC_ORDER = {"slots", "columns", "cellSize", "spacing", "scale", "queueDepth"}

-- Window geometry. Each page sits PAGE_TOP below the window's top and
-- PAGE_INSET inside its sides, above the footer; content must end within
-- PAGE_HEIGHT.
local FRAME_WIDTH, FRAME_HEIGHT = 620, 660
local PAGE_TOP, PAGE_INSET, FOOTER = S.HEADER + 56, 18, 48
Options.PAGE_HEIGHT = FRAME_HEIGHT - PAGE_TOP - FOOTER - 8
Options.PAGE_WIDTH = FRAME_WIDTH - 2 * PAGE_INSET
-- Lowest point reached by each page's content, recorded while building.
Options.pageExtents = {}

local frame, pages, tabs, captureFrame, pixelPanel
local refreshers = {}

local function Report(ok, message)
    if message then ns.Print(message) elseif not ok then ns.Print("change refused") end
    Options.Refresh()
end

local AddTooltip = S.Tooltip
Options.AddTooltip = AddTooltip

-- Grey capital heading over a card; returns the y under it.
local HEADING_HEIGHT = 18
local function Heading(page, text, y)
    local heading = S.Heading(page, text)
    heading:SetPoint("TOPLEFT", page, "TOPLEFT", 2, y)
    return y - HEADING_HEIGHT
end

-- One row inside a card, from `left` to `right` (offsets from the card's
-- left edge), `top` below its top: bold label, optional grey line under
-- it, a separator under the row unless it is the last one. Returns the
-- label, the grey line and the y of the row's vertical centre.
local function Row(card, top, left, right, height, text, sub, last)
    local label = S.Label(card, 13, P.text)
    label:SetWidth(right - left - 130)
    local subLabel
    if sub then
        label:SetPoint("TOPLEFT", card, "TOPLEFT", left, top - math.floor(height / 2) + 13)
        subLabel = S.Label(card, 11, P.muted)
        subLabel:SetPoint("TOPLEFT", card, "TOPLEFT", left, top - math.floor(height / 2) - 2)
        subLabel:SetWidth(right - left - 130)
        subLabel:SetText(sub)
    else
        label:SetPoint("TOPLEFT", card, "TOPLEFT", left, top - math.floor(height / 2) + 6)
    end
    label:SetText(text)
    if not last then
        local line = S.Rect(card, P.line)
        line:SetHeight(1)
        line:SetPoint("TOPLEFT", card, "TOPLEFT", left, top - height)
        line:SetWidth(right - left)
    end
    -- Hover anywhere on the row shows the tooltip; clicks still reach the
    -- window so it can be dragged.
    local hover = CreateFrame("Frame", nil, card)
    hover:SetPoint("TOPLEFT", card, "TOPLEFT", left, top)
    hover:SetSize(right - left - 120, height)
    if hover.SetMouseMotionEnabled then
        hover:SetMouseMotionEnabled(true)
        if hover.SetMouseClickEnabled then hover:SetMouseClickEnabled(false) end
    end
    return label, subLabel, top - height / 2, hover
end

-- Places a control's right edge at `right` on the row's centre line.
local function PlaceRight(control, card, right, centre)
    control:SetPoint("RIGHT", card, "TOPLEFT", right, centre)
end

local function SetValueText(strip, name)
    local v = ns.Settings.Get().grid[name]
    strip.value:SetText(name == "scale" and string.format("%.2f", v) or tostring(v))
end

-- "Diagnostic pixel" settings in a small panel opened from the Layout
-- footer, so the main page shows only the grid and the interface.
local function BuildPixelPanel(anchor)
    local db = ns.Settings.Get
    pixelPanel = S.Box(CreateFrame("Frame", nil, frame), P.card, P.buttonBorder)
    pixelPanel:SetFrameStrata("FULLSCREEN_DIALOG")
    pixelPanel:EnableMouse(true)
    local rows = {
        {"Show pixel", "The small coloured square that says which cell to press.",
            function() return db().pixel.enabled end, function(v) ns.Pixel.SetEnabled(v); return true end},
        {"Lock pixel position", "Unlock to drag the square somewhere else.",
            function() return db().pixel.locked end, function(v) ns.Pixel.SetLocked(v); return true end},
        {"Only in combat", "Out of combat the square stays black.",
            function() return db().pixel.combatOnly end, function(v) ns.Pixel.SetCombatOnly(v); return true end},
    }
    local width, rowHeight = 300, 36
    local heading = S.Heading(pixelPanel, "Diagnostic pixel")
    heading:SetPoint("TOPLEFT", pixelPanel, "TOPLEFT", 16, -12)
    local y = -28
    for index, row in ipairs(rows) do
        local _, _, centre, hover = Row(pixelPanel, y, 16, width - 16, rowHeight, row[1], nil, index == #rows)
        local switch = S.Switch(pixelPanel, function(v) Report(row[4](v)) end)
        PlaceRight(switch, pixelPanel, width - 16, centre)
        AddTooltip(switch, row[1], row[2])
        AddTooltip(hover, row[1], row[2])
        refreshers[#refreshers + 1] = function() S.SetSwitch(switch, row[3]()) end
        y = y - rowHeight
    end
    local reset = S.Button(pixelPanel, "Reset pixel position", 150, 26, "secondary",
        function() ns.Pixel.ResetPosition(); Report(true) end)
    reset:SetPoint("TOPLEFT", pixelPanel, "TOPLEFT", 16, y - 8)
    pixelPanel:SetSize(width, -(y - 8 - 26 - 14))
    pixelPanel:SetPoint("BOTTOMRIGHT", anchor, "TOPRIGHT", 0, 6)
    pixelPanel:Hide()
end

local LAYOUT_ROW, PLAIN_ROW = 44, 36
local function BuildLayoutPage(page)
    local y = Heading(page, "Grid", 0)
    -- Six -/+ rows in two columns.
    local grid = S.Card(page)
    grid:SetPoint("TOPLEFT", page, "TOPLEFT", 0, y)
    local rowsPerColumn = math.ceil(#Options.NUMERIC_ORDER / 2)
    grid:SetSize(Options.PAGE_WIDTH, rowsPerColumn * LAYOUT_ROW + 12)
    local columnWidth = (Options.PAGE_WIDTH - 32 - 24) / 2
    for index, name in ipairs(Options.NUMERIC_ORDER) do
        local limits = ns.Settings.GRID_LIMITS[name]
        local step = name == "scale" and 0.05 or 1
        local column, line = (index - 1) % 2, math.floor((index - 1) / 2)
        local left = 16 + column * (columnWidth + 24)
        local top = -6 - line * LAYOUT_ROW
        local _, _, centre, hover = Row(grid, top, left, left + columnWidth, LAYOUT_ROW, LABELS[name],
            NUMERIC_SUBS[name], line == rowsPerColumn - 1)
        local function Change(delta)
            local current = ns.Settings.Get().grid[name]
            Report(ns.Settings.SetGridValue(name, current + delta))
        end
        local strip = S.Stepper(grid, function() Change(-step) end, function() Change(step) end)
        PlaceRight(strip, grid, left + columnWidth, centre)
        local tip = string.format("%s From %s to %s.", NUMERIC_TIPS[name], tostring(limits.min), tostring(limits.max))
        AddTooltip(strip.minus, LABELS[name], tip)
        AddTooltip(strip.plus, LABELS[name], tip)
        AddTooltip(hover, LABELS[name], tip)
        refreshers[#refreshers + 1] = function() SetValueText(strip, name) end
    end
    y = y - (rowsPerColumn * LAYOUT_ROW + 12) - 14

    y = Heading(page, "Display", y)
    local db = ns.Settings.Get
    local rows = {
        {"Show grid", nil, "Show or hide the whole grid.",
            function() return db().grid.shown end, ns.Grid.SetShown},
        {"Lock grid position", "Right-click the grid bar does the same",
            "Unlock to drag the grid by its title bar (or right-click the title bar).",
            function() return db().grid.locked end, ns.Grid.SetLocked},
        {"Fill cells automatically", "Your best spells go in the free cells",
            "Moves of your class go into the first free cell. A filled cell never moves.",
            function() return db().autoFill end, function(v) ns.AutoFill.SetEnabled(v); return true end},
        {"Hide Blizzard's bottom bar", nil,
            "Hides the main action bar, the menu and the bag buttons. Their keys keep working; the stance and experience bars stay.",
            function() return db().hideBlizzardBar end, function(v) return ns.BlizzardBar.SetHidden(v) end},
        {"Show minimap button", nil,
            "Left-click opens these options, right-click locks or unlocks the grid. Drag it along the minimap edge. Without it, type /fob.",
            function() return db().minimap.shown end, ns.MinimapButton.SetShown},
    }
    local display = S.Card(page)
    display:SetPoint("TOPLEFT", page, "TOPLEFT", 0, y)
    local top = -6
    for index, row in ipairs(rows) do
        local height = row[2] and LAYOUT_ROW or PLAIN_ROW
        local _, _, centre, hover = Row(display, top, 16, Options.PAGE_WIDTH - 16, height, row[1], row[2], index == #rows)
        local switch = S.Switch(display, function(v) Report(row[5](v)) end)
        PlaceRight(switch, display, Options.PAGE_WIDTH - 16, centre)
        AddTooltip(switch, row[1], row[3])
        AddTooltip(hover, row[1], row[3])
        refreshers[#refreshers + 1] = function() S.SetSwitch(switch, row[4]()) end
        top = top - height
    end
    display:SetSize(Options.PAGE_WIDTH, -top + 6)
    y = y + top - 6

    -- Footer: note on the left, buttons on the right.
    local note = S.Label(page, 11, P.dim)
    note:SetPoint("BOTTOMLEFT", page, "BOTTOMLEFT", 0, 18)
    note:SetWidth(Options.PAGE_WIDTH - 260)
    note:SetText("Changes apply at once. In combat they wait until it ends.")
    local pixelButton = S.Button(page, "Pixel settings", 110, 28, "secondary", function()
        if pixelPanel:IsShown() then pixelPanel:Hide() else pixelPanel:Show() end
    end)
    pixelButton:SetPoint("BOTTOMRIGHT", page, "BOTTOMRIGHT", 0, 10)
    local reset = S.Button(page, "Reset grid layout", 130, 28, "secondary",
        function() Report(ns.Settings.ResetLayout()) end)
    reset:SetPoint("RIGHT", pixelButton, "LEFT", -8, 0)
    BuildPixelPanel(pixelButton)
    return -y
end

-- Engine features, split over two pages in display order. Each row is
-- {setting, label, tooltip, parent}: a row with a parent is indented and
-- dimmed while the parent is off. Booleans are switches, enums a button
-- that shows the value and moves to the next one, numbers a -/+ stepper.
Options.FEATURE_PAGES = {
    {title = "Combat", rows = {
        {"burstCue", "Burst cue", "A ready burst cooldown moves to position 2, with a purple border."},
        {"interrupts", "Interrupts", "When the target casts, an icon left of the grid shows the interrupt; its cell gets a red \"!\"."},
        {"interruptMode", "Interrupt style", "Kick only: never crowd control. Kick first: crowd control only on casts that cannot be kicked. CC first: crowd control before the kick.", "interrupts"},
        {"interruptFears", "Fears may interrupt", "Fears count as interrupts. A feared enemy may run into others.", "interrupts"},
        {"defensives", "Defensive column", "Defensives in a column right of the grid; the first ready one puts an orange \"D\" on its cell."},
        {"holdEmergencies", "Save big defensives for low health", "Immunities and big heals wait until health is low.", "defensives"},
        {"healingItems", "Healing potion or healthstone", "The best one in your bags, in the defensive column and in a cell."},
        {"emergencyHeal", "Emergency heal", "At critical health a heal takes position 1."},
        {"emergencyHealBelow", "Critical health below", "Health that counts as critical.", "emergencyHeal"},
        {"petCues", "Pet heal, revive and summon", "Suggests healing, reviving or calling your pet."},
        {"petHealBelow", "Pet heal below", "Pet health that brings the pet heal.", "petCues"},
        {"groupHeals", "Group heals", "Heals allies when they are low."},
        {"ccBreak", "Escape from loss of control", "Suggests the move that breaks a stun, fear or root."},
    }},
    {title = "Reminders", rows = {
        {"precombat", "Reminder row", "Out of combat, buttons under the grid for what is missing. Click to use."},
        {"classBuffs", "Class buffs", "Your own buffs, when missing.", "precombat"},
        {"flask", "Flask or elixir", "When you carry one and none is active.", "precombat"},
        {"food", "Well Fed food", "When you carry it and are not Well Fed.", "precombat"},
        {"scroll", "Scroll", "When you carry one and it is not active.", "precombat"},
        {"weaponEnchant", "Weapon coatings", "Poison, stone, oil or imbue: one press each.", "precombat"},
        {"poisonMainHand", "Poison, main hand", "Rogue poison for the main hand.", "weaponEnchant"},
        {"poisonOffHand", "Poison, off hand", "Rogue poison for the off hand.", "weaponEnchant"},
        {"recovery", "Eat, drink or bandage", "After a fight, when health or mana is low.", "precombat"},
        {"stealthReminder", "Stealth", "Rogue and feral druid: stealth out of combat.", "precombat"},
        {"topoffHeal", "Top-off heal", "Heal yourself out of combat. Below 35% health it is always suggested.", "precombat"},
        {"topoffBelow", "Top-off heal below", "Health under which the top-off heal is suggested.", "topoffHeal"},
    }},
}
-- Short grey line under each feature label; the tooltip has the details.
Options.FEATURE_SUBS = {
    burstCue = "A ready burst cooldown moves to position 2",
    interrupts = "An icon left of the grid when the target casts",
    interruptMode = "Kick or crowd control first",
    interruptFears = "A feared enemy may run into others",
    defensives = "Defensives in a column right of the grid",
    holdEmergencies = "Immunities and big heals wait for low health",
    healingItems = "The best one in your bags",
    emergencyHeal = "At critical health a heal takes position 1",
    emergencyHealBelow = "Health that counts as critical",
    petCues = "Heal, revive or call your pet",
    petHealBelow = "Pet health that brings the pet heal",
    groupHeals = "Heals allies when they are low",
    ccBreak = "Breaks a stun, fear or root",
    precombat = "Out of combat, buttons under the grid",
    classBuffs = "Your own buffs, when missing",
    flask = "When you carry one and none is active",
    food = "When you carry it and are not Well Fed",
    scroll = "When you carry one and it is not active",
    weaponEnchant = "Poison, stone, oil or imbue",
    poisonMainHand = "Rogue poison for the main hand",
    poisonOffHand = "Rogue poison for the off hand",
    recovery = "After a fight, when health or mana is low",
    stealthReminder = "Rogue and feral druid, out of combat",
    topoffHeal = "Heal yourself out of combat",
    topoffBelow = "Health under which it is suggested",
}
Options.FEATURE_ORDER = {}
for _, featurePage in ipairs(Options.FEATURE_PAGES) do
    for _, row in ipairs(featurePage.rows) do Options.FEATURE_ORDER[#Options.FEATURE_ORDER + 1] = row end
end
local POISON_NAMES = {instant = "Instant", deadly = "Deadly", crippling = "Crippling",
    mindNumbing = "Mind-numbing", wound = "Wound", off = "None"}
Options.ENUM_NAMES = {
    interruptMode = {kickOnly = "Kick only", kickPrefer = "Kick first", ccPrefer = "CC first"},
    poisonMainHand = POISON_NAMES, poisonOffHand = POISON_NAMES,
}
local ENUM_ORDER = {interruptMode = {"kickOnly", "kickPrefer", "ccPrefer"},
    poisonMainHand = ns.Coatings.POISON_CHOICES, poisonOffHand = ns.Coatings.POISON_CHOICES}
local INDENT, FEATURE_ROW = 18, 34

-- A row is active while every parent up its chain is on.
local function ParentsOn(parentOf, name)
    local parent = parentOf[name]
    while parent do
        if not ns.Settings.Feature(parent) then return false end
        parent = parentOf[parent]
    end
    return true
end

local function SetRowEnabled(widgets, enabled)
    for _, w in ipairs(widgets) do
        if w.SetEnabled then w:SetEnabled(enabled) end
        w:SetAlpha(enabled and 1 or 0.4)
    end
end

local function BuildFeaturesPage(page, title, rows)
    local y = Heading(page, title, 0)
    local card = S.Card(page)
    card:SetPoint("TOPLEFT", page, "TOPLEFT", 0, y)
    local right = Options.PAGE_WIDTH - 16
    local parentOf = {}
    for _, row in ipairs(rows) do parentOf[row[1]] = row[4] end
    local top = -6
    for index, row in ipairs(rows) do
        local name, text, tip, parent = row[1], row[2], row[3], row[4]
        local spec = ns.Settings.FEATURES[name]
        local depth, p = 0, parent
        while p do depth = depth + 1; p = parentOf[p] end
        local label, sub, centre, hover = Row(card, top, 16 + depth * INDENT, right, FEATURE_ROW, text,
            Options.FEATURE_SUBS[name], index == #rows)
        AddTooltip(hover, text, tip)
        local widgets = {label, sub}
        if spec.kind == "boolean" then
            local switch = S.Switch(card, function(v) Report(ns.Settings.SetFeature(name, v)) end)
            switch.feature = name
            PlaceRight(switch, card, right, centre)
            AddTooltip(switch, text, tip)
            widgets[#widgets + 1] = switch
            refreshers[#refreshers + 1] = function() S.SetSwitch(switch, ns.Settings.Feature(name)) end
        elseif spec.kind == "enum" then
            local choice = S.Button(card, "", 110, 26, "secondary", function()
                local order = ENUM_ORDER[name]
                local current = ns.Settings.Feature(name)
                for i, v in ipairs(order) do
                    if v == current then return Report(ns.Settings.SetFeature(name, order[i % #order + 1])) end
                end
            end)
            choice.isChoice = true
            PlaceRight(choice, card, right, centre)
            AddTooltip(choice, text, tip)
            widgets[#widgets + 1] = choice
            refreshers[#refreshers + 1] = function()
                local v = ns.Settings.Feature(name)
                choice.label:SetText((Options.ENUM_NAMES[name][v] or tostring(v)) .. "  " .. S.Hex(P.gold) .. ">|r")
            end
        else
            local strip = S.Stepper(card,
                function() Report(ns.Settings.SetFeature(name, ns.Settings.Feature(name) - 5)) end,
                function() Report(ns.Settings.SetFeature(name, ns.Settings.Feature(name) + 5)) end)
            PlaceRight(strip, card, right, centre)
            AddTooltip(strip.minus, text, tip)
            AddTooltip(strip.plus, text, tip)
            widgets[#widgets + 1] = strip.minus
            widgets[#widgets + 1] = strip.plus
            widgets[#widgets + 1] = strip.value
            refreshers[#refreshers + 1] = function() strip.value:SetText(ns.Settings.Feature(name) .. "%") end
        end
        if parent then
            refreshers[#refreshers + 1] = function() SetRowEnabled(widgets, ParentsOn(parentOf, name)) end
        end
        top = top - FEATURE_ROW
    end
    card:SetSize(Options.PAGE_WIDTH, -top + 6)
    local note = S.Label(page, 11, P.dim)
    note:SetPoint("BOTTOMLEFT", page, "BOTTOMLEFT", 0, 18)
    note:SetText("Point at a row for more about it. Indented rows follow the one above them.")
    return -(y + top - 6)
end

local function ActionLabel(cell)
    if not cell then return S.Hex(P.dim) .. "Empty|r" end
    if cell.kind == "spell" then
        return (ns.SpellName(cell.id) or "Spell") .. (cell.auto and (S.Hex(P.dim) .. "  - automatic|r") or "")
    end
    return ns.ItemName(cell.id) or "Item"
end

local function ActionIcon(cell)
    if not cell then return nil end
    if cell.kind == "spell" then return ns.SpellIcon(cell.id) end
    return ns.ItemIcon(cell.id)
end

-- "CTRL-SHIFT-1" -> "Ctrl-Shift-1"; mouse names shortened.
local KEY_WORDS = {CTRL = "Ctrl", ALT = "Alt", SHIFT = "Shift", BUTTON3 = "Mouse 3", BUTTON4 = "Mouse 4",
    BUTTON5 = "Mouse 5", MOUSEWHEELUP = "Wheel up", MOUSEWHEELDOWN = "Wheel down"}
function Options.KeyText(key)
    local parts = {}
    for part in string.gmatch(key, "[^-]+") do parts[#parts + 1] = KEY_WORDS[part] or part end
    if key:sub(-1) == "-" then parts[#parts + 1] = "-" end
    return table.concat(parts, "-")
end

local function StartCapture(slot)
    if ns.InCombat() then return Report(false, "changes to cells and keys are blocked in combat") end
    captureFrame.slot = slot
    captureFrame.text:SetText(string.format("Press a key for cell %d", slot))
    captureFrame:Show()
end

-- Tooltips of the cell buttons.
local CELL_TIPS = {
    Bind = "Press a new key for this cell.",
    Unbind = "Remove the key from this cell.",
    Default = "Give back the default key (Shift-1 ... Ctrl-Shift-0, then Ctrl-1 ... Ctrl-0).",
    Clear = "Empty the cell. An automatic spell will not come back.",
}
-- Which key link a cell shows: "Unbind" while it has its default key,
-- "Default" when the key was changed or removed.
function Options.KeyLink(slot)
    local bound = ns.Settings.KeyFor(slot)
    if bound and ns.Settings.Get().keys[slot] == nil then return "Unbind" end
    return "Default"
end

local CELL_ROW, CELL_HEAD, TOOLBAR = 28, 26, 38
-- 30 rows do not fit the page: 15 at a time, switched by "1-15" / "16-30".
Options.CELL_GROUP = 15
local function BuildCellsPage(page)
    local hint = S.Label(page, 12, P.muted)
    hint:SetPoint("TOPLEFT", page, "TOPLEFT", 0, -9)
    hint:SetText("Drag a spell or item onto a grid cell to fill it.")
    local segments = S.Box(CreateFrame("Frame", nil, page), P.window, P.border)
    segments:SetPoint("TOPRIGHT", page, "TOPRIGHT", 0, 0)
    local card = S.Card(page)
    card:SetPoint("TOPLEFT", page, "TOPLEFT", 0, -TOOLBAR)
    local rows = math.min(ns.MAX_SLOTS, Options.CELL_GROUP)
    card:SetSize(Options.PAGE_WIDTH, CELL_HEAD + rows * CELL_ROW)

    local groups = {}
    local groupCount = math.ceil(ns.MAX_SLOTS / Options.CELL_GROUP)
    local function ShowGroup(index)
        for i, group in ipairs(groups) do
            local open = i == index
            if open then group.holder:Show() else group.holder:Hide() end
            group.button.selected = open
            S.Repaint(group.button, P.button, P.button, open and 1 or 0)
            local c = open and P.text or P.muted
            group.button.label:SetTextColor(c[1], c[2], c[3])
        end
        Options.cellGroup = index
    end
    for i = 1, groupCount do
        local holder = CreateFrame("Frame", nil, card)
        holder:SetAllPoints(card)
        local first = (i - 1) * Options.CELL_GROUP + 1
        local last = math.min(ns.MAX_SLOTS, i * Options.CELL_GROUP)
        local button = S.Button(segments, first .. "-" .. last, 56, 24, "secondary", function() ShowGroup(i) end)
        button:SetPoint("TOPLEFT", segments, "TOPLEFT", 3 + (i - 1) * 58, -3)
        groups[i] = {holder = holder, button = button}
    end
    segments:SetSize(4 + groupCount * 58, 30)

    -- Column header on a darker band.
    local band = S.Rect(card, P.header, "BORDER")
    band:SetPoint("TOPLEFT", card, "TOPLEFT", 1, -1)
    band:SetSize(Options.PAGE_WIDTH - 2, CELL_HEAD - 1)
    local NUM_X, ICON_X, ACTION_X, KEY_X, SET_X, CLEAR_X, LINK_X = 10, 38, 66, 288, 398, 462, 506
    local function Header(text, x, width, justify)
        local h = S.Label(card, 11, P.muted, justify)
        h:SetPoint("TOPLEFT", card, "TOPLEFT", x, -8)
        if width then h:SetWidth(width) end
        h:SetText(text)
    end
    Header("#", NUM_X, 20, "RIGHT")
    Header("ACTION", ACTION_X)
    Header("KEY", KEY_X)

    for slot = 1, ns.MAX_SLOTS do
        local holder = groups[math.floor((slot - 1) / Options.CELL_GROUP) + 1].holder
        local index = (slot - 1) % Options.CELL_GROUP
        local top = -CELL_HEAD - index * CELL_ROW
        local centre = top - CELL_ROW / 2
        if index < Options.CELL_GROUP - 1 and slot < ns.MAX_SLOTS then
            local line = S.Rect(holder, P.line)
            line:SetHeight(1)
            line:SetPoint("TOPLEFT", card, "TOPLEFT", 1, top - CELL_ROW)
            line:SetWidth(Options.PAGE_WIDTH - 2)
        end
        local num = S.Label(holder, 12, P.dim, "RIGHT")
        num:SetPoint("LEFT", card, "TOPLEFT", NUM_X, centre)
        num:SetWidth(20)
        num:SetText(tostring(slot))
        local iconBox = S.Box(CreateFrame("Frame", nil, holder), P.track, P.buttonBorder)
        iconBox:SetSize(20, 20)
        iconBox:SetPoint("LEFT", card, "TOPLEFT", ICON_X, centre)
        local icon = iconBox:CreateTexture(nil, "ARTWORK")
        icon:SetPoint("TOPLEFT", iconBox, "TOPLEFT", 1, -1)
        icon:SetPoint("BOTTOMRIGHT", iconBox, "BOTTOMRIGHT", -1, 1)
        icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        local action = S.Label(holder, 13, P.text)
        action:SetPoint("LEFT", card, "TOPLEFT", ACTION_X, centre)
        action:SetWidth(KEY_X - ACTION_X - 10)
        local key = S.Label(holder, 12, P.gold)
        key:SetPoint("LEFT", card, "TOPLEFT", KEY_X, centre)
        key:SetWidth(SET_X - KEY_X - 6)
        local bind = S.Button(holder, "Set key", 60, 22, "secondary", function() StartCapture(slot) end)
        bind:SetPoint("LEFT", card, "TOPLEFT", SET_X, centre)
        bind.cellSlot = slot
        AddTooltip(bind, "Set key", CELL_TIPS.Bind)
        local clear = S.Button(holder, "Clear", 40, 22, "link", function() Report(ns.Actions.Clear(slot)) end)
        clear:SetPoint("LEFT", card, "TOPLEFT", CLEAR_X, centre)
        AddTooltip(clear, "Clear", CELL_TIPS.Clear)
        local link = S.Button(holder, "Default", 56, 22, "link", function(self)
            if self.label:GetText() == "Unbind" then
                Report(ns.Actions.Unbind(slot))
            else
                Report(ns.Actions.DefaultKey(slot))
            end
        end)
        link:SetPoint("LEFT", card, "TOPLEFT", LINK_X, centre)
        link.keyLink = slot
        link:SetScript("OnEnter", function(self)
            if not GameTooltip then return end
            local which = self.label:GetText()
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:SetText(which, 1, 0.82, 0)
            GameTooltip:AddLine(CELL_TIPS[which], 1, 1, 1, true)
            GameTooltip:Show()
        end)
        link:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
        refreshers[#refreshers + 1] = function()
            local settings = ns.Settings.Get()
            local cell, bound = ns.Settings.Char().cells[slot], ns.Settings.KeyFor(slot)
            local hidden = slot > settings.grid.slots
            local texture = ActionIcon(cell)
            icon:SetTexture(texture)
            if texture then icon:Show() else icon:Hide() end
            if cell then S.Repaint(iconBox, P.track, P.buttonBorder) else S.Repaint(iconBox, P.card, P.buttonBorder) end
            action:SetText(ActionLabel(cell) .. (hidden and (S.Hex(P.orange) .. "  (not shown)|r") or ""))
            if bound then
                local text = Options.KeyText(bound)
                if ns.Actions.ExternalBinding(bound) then
                    text = S.Hex(P.orange) .. text .. " !|r"
                elseif settings.keys[slot] == nil then
                    text = S.Hex(P.dim) .. text .. "|r"
                end
                key:SetText(text)
            else
                key:SetText(cell and (S.Hex(P.orange) .. "no key|r") or (S.Hex(P.dim) .. "no key|r"))
            end
            if cell then clear:Show() else clear:Hide() end
            link.label:SetText(Options.KeyLink(slot))
            local alpha = hidden and 0.5 or 1
            num:SetAlpha(alpha); iconBox:SetAlpha(alpha); action:SetAlpha(alpha); key:SetAlpha(alpha)
        end
    end
    ShowGroup(1)
    local note = S.Label(page, 11, P.dim)
    -- Two lines at most, inside the footer.
    note:SetPoint("BOTTOMLEFT", page, "BOTTOMLEFT", 0, 10)
    note:SetWidth(Options.PAGE_WIDTH)
    note:SetWordWrap(true)
    note:SetText("Grey key: the default one.  " .. S.Hex(P.orange) .. "!|r the key also has a normal WoW binding; the cell wins while the add-on is loaded.")
    return TOOLBAR + CELL_HEAD + rows * CELL_ROW
end

local function BuildCapture()
    captureFrame = CreateFrame("Frame", "ForeverOneButtonKeyCapture", frame)
    captureFrame:SetAllPoints(frame)
    captureFrame:SetFrameLevel(frame:GetFrameLevel() + 20)
    captureFrame:EnableMouse(true)
    captureFrame:EnableKeyboard(true)
    if captureFrame.SetPropagateKeyboardInput then captureFrame:SetPropagateKeyboardInput(false) end
    local shade = captureFrame:CreateTexture(nil, "BACKGROUND")
    shade:SetAllPoints()
    shade:SetColorTexture(0, 0, 0, 0.75)
    local card = S.Box(CreateFrame("Frame", nil, captureFrame), P.card, P.buttonBorder)
    card:SetSize(320, 96)
    card:SetPoint("CENTER")
    captureFrame.text = S.Label(card, 15, P.gold, "CENTER")
    captureFrame.text:SetPoint("CENTER", card, "CENTER", 0, 12)
    local hint = S.Label(card, 11, P.muted, "CENTER")
    hint:SetPoint("CENTER", card, "CENTER", 0, -16)
    hint:SetText("Mouse buttons 3-5 and the wheel work too.  Esc cancels.")
    local MODIFIERS = {LSHIFT = true, RSHIFT = true, LCTRL = true, RCTRL = true, LALT = true, RALT = true}
    local function Finish(key)
        local slot = captureFrame.slot
        captureFrame:Hide()
        if not key then return end
        local parts = {}
        if IsControlKeyDown and IsControlKeyDown() then parts[#parts + 1] = "CTRL" end
        if IsAltKeyDown and IsAltKeyDown() then parts[#parts + 1] = "ALT" end
        if IsShiftKeyDown and IsShiftKeyDown() then parts[#parts + 1] = "SHIFT" end
        parts[#parts + 1] = key
        Report(ns.Actions.Bind(slot, table.concat(parts, "-")))
    end
    captureFrame:SetScript("OnKeyDown", function(_, key)
        if key == "ESCAPE" then return Finish(nil) end
        if MODIFIERS[key] then return end
        Finish(key)
    end)
    local MOUSE = {MiddleButton = "BUTTON3", Button4 = "BUTTON4", Button5 = "BUTTON5"}
    captureFrame:SetScript("OnMouseDown", function(_, button)
        if MOUSE[button] then Finish(MOUSE[button]) end
    end)
    captureFrame:EnableMouseWheel(true)
    captureFrame:SetScript("OnMouseWheel", function(_, delta)
        Finish(delta > 0 and "MOUSEWHEELUP" or "MOUSEWHEELDOWN")
    end)
    captureFrame:Hide()
end

local TAB_WIDTHS = {76, 104, 80, 96}
local function Build()
    frame = S.Window("ForeverOneButtonOptions", FRAME_WIDTH, FRAME_HEIGHT, ns.TITLE, ns.VERSION)
    frame.closeButton:SetScript("OnClick", function() Options.Close() end)
    frame:SetScript("OnHide", function()
        if captureFrame then captureFrame:Hide() end
        if pixelPanel then pixelPanel:Hide() end
    end)
    local footerRule = S.Rect(frame, P.line)
    footerRule:SetHeight(1)
    footerRule:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", 1, FOOTER)
    footerRule:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -1, FOOTER)

    pages, tabs = {}, {}
    local titles = {"Layout", "Cells & keys"}
    for _, featurePage in ipairs(Options.FEATURE_PAGES) do titles[#titles + 1] = featurePage.title end
    local x = PAGE_INSET
    for index, name in ipairs(titles) do
        local page = CreateFrame("Frame", nil, frame)
        page:SetPoint("TOPLEFT", PAGE_INSET, -PAGE_TOP)
        page:SetPoint("BOTTOMRIGHT", -PAGE_INSET, 0)
        page:Hide()
        pages[index] = page
        local width = TAB_WIDTHS[index] or 96
        local tab = S.Button(frame, name, width, 30, "secondary", function() Options.ShowPage(index) end)
        local file, _, flags = tab.label:GetFont()
        if file then tab.label:SetFont(file, 13, flags) end
        tab:SetPoint("TOPLEFT", frame, "TOPLEFT", x, -(S.HEADER + 12))
        tab.isTab = true
        x = x + width + 6
        tabs[index] = tab
    end
    Options.pageExtents[1] = BuildLayoutPage(pages[1])
    Options.pageExtents[2] = BuildCellsPage(pages[2])
    for i, featurePage in ipairs(Options.FEATURE_PAGES) do
        Options.pageExtents[2 + i] = BuildFeaturesPage(pages[2 + i], featurePage.title, featurePage.rows)
    end
    BuildCapture()
    Options.ShowPage(1)
end

function Options.ShowPage(index)
    for i, page in ipairs(pages) do
        local open = i == index
        if open then page:Show() else page:Hide() end
        local tab = tabs[i]
        tab.selected = open
        S.Repaint(tab, P.card, P.border, open and 1 or 0)
        local c = open and P.gold or P.muted
        tab.label:SetTextColor(c[1], c[2], c[3])
    end
    if pixelPanel then pixelPanel:Hide() end
    Options.currentPage = index
end

function Options.Refresh()
    if not frame or not frame:IsShown() then return end
    for _, refresh in ipairs(refreshers) do refresh() end
end

function Options.Open(page)
    if ns.InCombat() then
        ns.Print("options cannot be opened in combat")
        return false
    end
    if not frame then Build() end
    frame:Show()
    if page then Options.ShowPage(page) end
    Options.Refresh()
    return true
end

function Options.Close()
    if captureFrame then captureFrame:Hide() end
    if pixelPanel then pixelPanel:Hide() end
    if frame then frame:Hide() end
end

function Options.CloseForCombat()
    if captureFrame then captureFrame:Hide() end
    if pixelPanel then pixelPanel:Hide() end
    if frame and frame:IsShown() then frame:Hide() end
end

function Options.IsShown()
    return frame ~= nil and frame:IsShown()
end
