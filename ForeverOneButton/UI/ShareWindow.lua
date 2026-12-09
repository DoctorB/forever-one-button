-- Forever One Button: the share window (/fob share).
--
-- Shows the address and the line to copy (Core/Share.lua). Closing the
-- window keeps the log; only "I sent it" removes the entries that were
-- shown, so a share that never reached the site can be made again.
-- The line is in a single-line box on purpose: a multi-line box stalls the
-- client on very long text, while Ctrl+A / Ctrl+C still copy all of it.
local ADDON_NAME, ns = ...

local ShareWindow = {}
ns.ShareWindow = ShareWindow

local frame
local pending -- the share on screen, until "I sent it"

local function ReadOnly(box, text)
    box.fixed = text
    box:SetText(text)
    box:SetScript("OnTextChanged", function(self, userInput)
        if userInput then
            self:SetText(self.fixed)
            self:HighlightText()
        end
    end)
    box:SetScript("OnEditFocusGained", function(self) self:HighlightText() end)
    box:SetScript("OnMouseUp", function(self) self:HighlightText() end)
    box:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
end

-- Single-line box on a dark field (never multi-line, see above).
local function Box(parent, anchor, y)
    local S = ns.Style
    local field = S.Box(CreateFrame("Frame", nil, parent), S.PALETTE.window, S.PALETTE.buttonBorder)
    field:SetSize(436, 26)
    field:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 0, y)
    local box = CreateFrame("EditBox", nil, field)
    box:SetPoint("TOPLEFT", field, "TOPLEFT", 8, -1)
    box:SetPoint("BOTTOMRIGHT", field, "BOTTOMRIGHT", -8, 1)
    box:SetAutoFocus(false)
    box:EnableMouse(true)
    box:SetFontObject("ChatFontNormal")
    return box
end

local function Build()
    local S = ns.Style
    local P = S.PALETTE
    frame = S.Window("ForeverOneButtonShare", 500, 318, ns.TITLE .. ": share the diagnostic log")

    local card = S.Card(frame)
    card:SetPoint("TOPLEFT", frame, "TOPLEFT", 16, -(S.HEADER + 14))
    card:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -16, 58)

    local step1 = S.Label(card, 12, P.text)
    step1:SetPoint("TOPLEFT", card, "TOPLEFT", 16, -14)
    step1:SetText("1. Open this address in your browser:")
    frame.url = Box(card, step1, -6)
    ReadOnly(frame.url, ns.Share.URL)

    local step2 = S.Label(card, 12, P.text)
    step2:SetPoint("TOPLEFT", step1, "BOTTOMLEFT", 0, -42)
    step2:SetText("2. Click the line below, press Ctrl+A, Ctrl+C, and paste it there:")
    frame.line = Box(card, step2, -6)
    frame.line:SetMaxLetters(0)

    frame.stats = S.Label(card, 12, P.gold)
    frame.stats:SetPoint("TOPLEFT", step2, "BOTTOMLEFT", 0, -44)
    frame.stats:SetWidth(436)

    local note = S.Label(card, 11, P.muted)
    note:SetPoint("TOPLEFT", frame.stats, "BOTTOMLEFT", 0, -8)
    note:SetWidth(436)
    note:SetWordWrap(true)
    note:SetText("Spells, game messages and timings only: your character and realm names are removed.")

    frame.sent = S.Button(frame, "I sent it", 120, 28, "primary", function() ShareWindow.Sent() end)
    frame.sent:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", 16, 16)
    frame.sent:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetText("Click after the site has accepted the log: the shared entries are removed so they are not sent twice.", nil, nil, nil, nil, true)
        GameTooltip:Show()
    end)
    frame.sent:SetScript("OnLeave", function() GameTooltip:Hide() end)

    local close = S.Button(frame, "Close", 100, 28, "secondary", function() frame:Hide() end)
    close:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -16, 16)
end

local function Duration(seconds)
    if type(seconds) ~= "number" or seconds < 0 then return "?" end
    local minutes = math.floor(seconds / 60 + 0.5)
    if minutes < 60 then return minutes .. " min" end
    return string.format("%d h %02d min", math.floor(minutes / 60), minutes % 60)
end

function ShareWindow.Open()
    local share, reason = ns.Share.Build()
    if not share then
        pending = nil
        if reason == "empty" then
            ns.Print("the diagnostic log is empty: /fob log on, play a while, then /fob share")
        end
        return false
    end
    if not frame then Build() end
    if ns.ShareReminder then ns.ShareReminder.MarkShown() end
    pending = share
    ReadOnly(frame.line, share.text)
    frame.stats:SetText(string.format("%d entries, about %s of play, %d KB to paste%s.",
        share.entries, Duration(share.played),
        math.ceil(#share.text / 1024), share.compressed and "" or " (not compressed)"))
    frame.sent:Show()
    frame:Show()
    frame.line:SetFocus()
    frame.line:HighlightText()
    return true
end

function ShareWindow.Sent()
    if not pending then return end
    local removed = ns.Share.Forget(pending.last)
    pending = nil
    if frame then frame:Hide() end
    ns.Print(string.format("thank you: %d shared entries removed from the log", removed))
end
