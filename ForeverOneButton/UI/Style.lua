-- Forever One Button: flat dark style for the options and share windows.
--
-- Plain textures only (no BackdropTemplate, no Blizzard button templates):
-- a background with a 1 px border, labels in the game font at a chosen size
-- and colour, flat buttons, on/off switches, -/+ steppers and the window
-- chrome (header with icon, title and close button, rule under it).
local ADDON_NAME, ns = ...

local Style = {}
ns.Style = Style

Style.PALETTE = {
    window = {0.082, 0.090, 0.106}, card = {0.106, 0.118, 0.137}, border = {0.169, 0.184, 0.212},
    line = {0.137, 0.149, 0.173}, track = {0.165, 0.180, 0.208}, text = {0.91, 0.90, 0.88},
    soft = {0.765, 0.776, 0.800}, muted = {0.608, 0.627, 0.659}, dim = {0.49, 0.51, 0.54},
    gold = {0.886, 0.706, 0.298}, goldDark = {0.78, 0.60, 0.20}, ink = {0.10, 0.08, 0.02},
    orange = {0.94, 0.627, 0.294}, header = {0.090, 0.098, 0.114},
    button = {0.149, 0.165, 0.192}, buttonBorder = {0.227, 0.247, 0.282},
}
local P = Style.PALETTE

-- "|cffrrggbb" escape for a palette colour, to colour part of a text.
function Style.Hex(color)
    return string.format("|cff%02x%02x%02x", math.floor(color[1] * 255 + 0.5),
        math.floor(color[2] * 255 + 0.5), math.floor(color[3] * 255 + 0.5))
end

local function Paint(texture, color, alpha)
    texture:SetColorTexture(color[1], color[2], color[3], alpha or 1)
end
Style.Paint = Paint

-- Background and 1 px border drawn with plain textures.
function Style.Box(frame, background, border)
    frame.bg = frame:CreateTexture(nil, "BACKGROUND")
    frame.bg:SetAllPoints()
    Paint(frame.bg, background or P.card)
    frame.edges = {}
    for index, side in ipairs({{"TOPLEFT", "TOPRIGHT", nil, 1}, {"BOTTOMLEFT", "BOTTOMRIGHT", nil, 1},
        {"TOPLEFT", "BOTTOMLEFT", 1, nil}, {"TOPRIGHT", "BOTTOMRIGHT", 1, nil}}) do
        local edge = frame:CreateTexture(nil, "BORDER")
        edge:SetPoint(side[1], frame, side[1], 0, 0)
        edge:SetPoint(side[2], frame, side[2], 0, 0)
        if side[3] then edge:SetWidth(side[3]) else edge:SetHeight(side[4]) end
        Paint(edge, border or P.border)
        frame.edges[index] = edge
    end
    return frame
end

-- Repaints a box made by Style.Box (selected tabs, switches).
-- alpha applies to background and border alike (0 = invisible).
function Style.Repaint(frame, background, border, alpha)
    Paint(frame.bg, background, alpha)
    for _, edge in ipairs(frame.edges) do Paint(edge, border, alpha) end
end

-- A plain coloured rectangle (rules, bands).
function Style.Rect(parent, color, layer)
    local texture = parent:CreateTexture(nil, layer or "ARTWORK")
    Paint(texture, color)
    return texture
end

-- A card: a framed panel on the window background.
function Style.Card(parent)
    return Style.Box(CreateFrame("Frame", nil, parent), P.card, P.border)
end

-- Text at a given size and colour in the game's font.
function Style.Label(parent, size, color, justify)
    local text = parent:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    if text.GetFont then
        local file, _, flags = text:GetFont()
        if file then text:SetFont(file, size or 12, flags) end
    end
    text:SetJustifyH(justify or "LEFT")
    text:SetWordWrap(false)
    local c = color or P.text
    text:SetTextColor(c[1], c[2], c[3])
    return text
end

-- Tooltip with a title and a wrapped explanation, shown on hover.
function Style.Tooltip(widget, title, text)
    if not text then return end
    widget:SetScript("OnEnter", function(self)
        if not GameTooltip then return end
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(title, 1, 0.82, 0)
        GameTooltip:AddLine(text, 1, 1, 1, true)
        GameTooltip:Show()
    end)
    widget:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
end

-- Flat button. kind: "primary" (gold), "secondary" (grey), "link" (text
-- only, underlined on hover). The caption is button.label.
function Style.Button(parent, label, width, height, kind, onClick)
    local button = CreateFrame("Button", nil, parent)
    button:SetSize(width or 110, height or 26)
    button.kind = kind or "secondary"
    local textColor = P.text
    if button.kind == "link" then
        textColor = P.muted
        local underline = button:CreateTexture(nil, "HIGHLIGHT")
        Paint(underline, P.gold)
        underline:SetHeight(1)
        underline:SetPoint("BOTTOMLEFT", button, "BOTTOMLEFT", 2, 4)
        underline:SetPoint("BOTTOMRIGHT", button, "BOTTOMRIGHT", -2, 4)
    else
        local primary = button.kind == "primary"
        Style.Box(button, primary and P.gold or P.button, primary and P.goldDark or P.buttonBorder)
        local hover = button:CreateTexture(nil, "HIGHLIGHT")
        hover:SetAllPoints()
        hover:SetColorTexture(1, 1, 1, 0.08)
        if primary then textColor = P.ink end
    end
    button.label = Style.Label(button, button.kind == "link" and 11 or 12, textColor, "CENTER")
    button.label:SetPoint("CENTER", button, "CENTER", 0, 0)
    button.label:SetText(label or "")
    button:SetScript("OnClick", function(self) if onClick then onClick(self) end end)
    return button
end

-- Light knob on the gold track: on and off read at a glance (in game 2026-12-09
-- the dark knob was hard to see).
local KNOB_ON = { 0.98, 0.96, 0.90 }

-- On/off switch: a 36x20 track with a knob, gold when on, grey when off.
-- A CheckButton: the client flips the checked state on click, then OnClick
-- runs; SetChecked from code must be followed by Style.SetSwitch to repaint.
function Style.Switch(parent, onClick)
    local switch = CreateFrame("CheckButton", nil, parent)
    switch:SetSize(36, 20)
    switch.isSwitch = true
    Style.Box(switch, P.track, P.track)
    switch.knob = switch:CreateTexture(nil, "ARTWORK")
    switch.knob:SetSize(16, 16)
    local hover = switch:CreateTexture(nil, "HIGHLIGHT")
    hover:SetAllPoints()
    hover:SetColorTexture(1, 1, 1, 0.08)
    switch:SetScript("OnClick", function(self)
        local on = self:GetChecked() and true or false
        Style.SetSwitch(self, on)
        if onClick then onClick(on) end
    end)
    Style.SetSwitch(switch, false)
    return switch
end

function Style.SetSwitch(switch, on)
    on = on and true or false
    switch:SetChecked(on)
    Style.Repaint(switch, on and P.gold or P.track, on and P.gold or P.track)
    Paint(switch.knob, on and KNOB_ON or P.dim)
    switch.knob:ClearAllPoints()
    if on then
        switch.knob:SetPoint("RIGHT", switch, "RIGHT", -2, 0)
    else
        switch.knob:SetPoint("LEFT", switch, "LEFT", 2, 0)
    end
end

-- "-" value "+" in one framed strip. Returns the strip; strip.minus,
-- strip.plus and strip.value are the parts.
function Style.Stepper(parent, onMinus, onPlus)
    local strip = Style.Box(CreateFrame("Frame", nil, parent), P.card, P.border)
    strip:SetSize(110, 26)
    strip.minus = Style.Button(strip, "-", 28, 24, "secondary", onMinus)
    strip.minus:SetPoint("LEFT", strip, "LEFT", 1, 0)
    strip.plus = Style.Button(strip, "+", 28, 24, "secondary", onPlus)
    strip.plus:SetPoint("RIGHT", strip, "RIGHT", -1, 0)
    strip.value = Style.Label(strip, 13, P.text, "CENTER")
    strip.value:SetPoint("CENTER", strip, "CENTER", 0, 0)
    return strip
end

-- Section heading in small grey capitals.
function Style.Heading(parent, text)
    local heading = Style.Label(parent, 11, P.muted)
    heading:SetText(string.upper(text))
    return heading
end

-- Window chrome on a template-less frame: background and border, header
-- with the add-on icon, title (and optional grey note), close button and
-- a rule under it. Movable by dragging, closed by Esc.
Style.HEADER = 48
function Style.Window(name, width, height, title, note)
    local frame = CreateFrame("Frame", name, UIParent)
    frame:Hide()
    Style.Box(frame, P.window, P.border)
    frame:SetSize(width, height)
    frame:SetPoint("CENTER")
    frame:SetFrameStrata("DIALOG")
    frame:SetClampedToScreen(true)
    frame:SetMovable(true)
    frame:EnableMouse(true)
    frame:RegisterForDrag("LeftButton")
    frame:SetScript("OnDragStart", frame.StartMoving)
    frame:SetScript("OnDragStop", frame.StopMovingOrSizing)
    if UISpecialFrames then table.insert(UISpecialFrames, name) end

    local icon = frame:CreateTexture(nil, "ARTWORK")
    icon:SetSize(20, 20)
    icon:SetPoint("TOPLEFT", frame, "TOPLEFT", 18, -14)
    icon:SetTexture("Interface\\AddOns\\ForeverOneButton\\Media\\icon")
    frame.title = Style.Label(frame, 15, P.gold)
    frame.title:SetPoint("LEFT", icon, "RIGHT", 10, 0)
    frame.title:SetText(title)
    if note then
        frame.note = Style.Label(frame, 11, P.dim)
        frame.note:SetPoint("LEFT", frame.title, "RIGHT", 8, 0)
        frame.note:SetText(note)
    end
    frame.closeButton = Style.Button(frame, "", 28, 28, "secondary", function() frame:Hide() end)
    frame.closeButton:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -14, -10)
    local cross = frame.closeButton:CreateTexture(nil, "ARTWORK")
    cross:SetSize(16, 16)
    cross:SetPoint("CENTER")
    cross:SetTexture("Interface\\Buttons\\UI-StopButton")
    local rule = Style.Rect(frame, P.line)
    rule:SetHeight(1)
    rule:SetPoint("TOPLEFT", frame, "TOPLEFT", 1, -Style.HEADER)
    rule:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -1, -Style.HEADER)
    return frame
end
