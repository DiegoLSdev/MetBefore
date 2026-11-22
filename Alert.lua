-- MetBefore - aviso en pantalla
local ADDON, ns = ...
local L = ns.L
local MB = ns.MB

local Alert = {}
ns.Alert = Alert

local WIDTH = 380
local MAX_ROWS = 6
local SHOW_SECONDS = 15

local backdrop = {
    bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
    edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
    tile = true, tileSize = 16, edgeSize = 16,
    insets = { left = 4, right = 4, top = 4, bottom = 4 },
}

local frame

local function createRow(parent, i)
    local row = CreateFrame("Frame", nil, parent)
    row:SetWidth(WIDTH - 24)

    row.icon = row:CreateTexture(nil, "ARTWORK")
    row.icon:SetSize(18, 18)
    row.icon:SetPoint("TOPLEFT", 0, 0)

    row.name = row:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    row.name:SetPoint("LEFT", row.icon, "RIGHT", 6, 0)
    row.name:SetJustifyH("LEFT")

    row.status = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    row.status:SetPoint("LEFT", row.name, "RIGHT", 8, 0)

    row.note = row:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    row.note:SetPoint("TOPLEFT", row.icon, "BOTTOMLEFT", 24, -3)
    row.note:SetWidth(WIDTH - 48)
    row.note:SetJustifyH("LEFT")
    row.note:SetWordWrap(true)

    row.meta = row:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    row.meta:SetPoint("TOPLEFT", row.note, "BOTTOMLEFT", 0, -2)
    row.meta:SetJustifyH("LEFT")
    return row
end

local function savePosition()
    local point, _, relPoint, x, y = frame:GetPoint()
    MB.db.settings.alertPos = { point, relPoint, x, y }
end

local function applyPosition()
    frame:ClearAllPoints()
    local p = MB.db and MB.db.settings.alertPos
    if p then
        frame:SetPoint(p[1], UIParent, p[2], p[3], p[4])
    else
        frame:SetPoint("TOP", UIParent, "TOP", 0, -140)
    end
end

local function build()
    frame = CreateFrame("Button", "MetBeforeAlert", UIParent, BackdropTemplateMixin and "BackdropTemplate" or nil)
    frame:SetWidth(WIDTH)
    frame:SetFrameStrata("HIGH")
    frame:SetClampedToScreen(true)
    frame:SetMovable(true)
    frame:EnableMouse(true)
    frame:RegisterForClicks("AnyUp")
    frame:RegisterForDrag("LeftButton")
    if frame.SetBackdrop then
        frame:SetBackdrop(backdrop)
        frame:SetBackdropColor(0.05, 0.05, 0.08, 0.92)
    end

    frame.title = frame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    frame.title:SetPoint("TOPLEFT", 12, -10)

    frame.header = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    frame.header:SetPoint("LEFT", frame.title, "RIGHT", 8, 0)

    frame.extra = frame:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    frame.extra:SetJustifyH("LEFT")

    frame.rows = {}
    for i = 1, MAX_ROWS do frame.rows[i] = createRow(frame, i) end

    frame:SetScript("OnDragStart", function(self)
        if IsShiftKeyDown() then self:StartMoving() end
    end)
    frame:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        savePosition()
    end)
    frame:SetScript("OnClick", function(self, button)
        self:Hide()
        if button == "RightButton" and ns.List then ns.List:Show() end
    end)
    frame:SetScript("OnEnter", function(self)
        self.paused = true
        if GameTooltip then
            GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
            GameTooltip:AddLine(L.DRAG_HINT, 1, 1, 1, true)
            GameTooltip:Show()
        end
    end)
    frame:SetScript("OnLeave", function(self)
        self.paused = false
        if GameTooltip then GameTooltip:Hide() end
    end)
    frame:SetScript("OnUpdate", function(self, elapsed)
        if self.paused then return end
        self.remaining = (self.remaining or 0) - elapsed
        if self.remaining <= 0 then
            self:Hide()
        elseif self.remaining < 1 then
            self:SetAlpha(self.remaining)
        end
    end)
    frame:Hide()
    applyPosition()
end

local function metLine(e)
    local parts = {}
    if e.level or e.class then
        parts[#parts + 1] = string.format(L.CLASS_LEVEL, e.level or "?", MB:ClassName(e.class))
    end
    local met = e.met or 0
    if met == 1 then
        parts[#parts + 1] = L.MET_ONCE
    elseif met > 1 then
        parts[#parts + 1] = string.format(L.MET_TIMES, met)
    end
    if e.lastSeen then
        local when = MB:FormatDate(e.lastSeen)
        if e.lastZone and e.lastZone ~= "" then when = when .. " (" .. e.lastZone .. ")" end
        parts[#parts + 1] = string.format(L.LAST_SEEN, when)
    end
    return table.concat(parts, "  ·  ")
end

function Alert:Show(header, entries, extraLine)
    if not frame then build() end
    frame.title:SetText(L.ALERT_TITLE)
    frame.header:SetText(header or "")

    local worst = "neutral"
    for _, e in ipairs(entries) do
        if e.status == "bad" then worst = "bad" break end
        if e.status == "good" then worst = "good" end
    end
    local c = MB.STATUS[worst]
    if frame.SetBackdropBorderColor then frame:SetBackdropBorderColor(c.r, c.g, c.b, 1) end

    local y = -32
    for i = 1, MAX_ROWS do
        local row, e = frame.rows[i], entries[i]
        if e then
            local s = MB.STATUS[e.status] or MB.STATUS.neutral
            row.icon:SetTexture(s.icon)
            row.name:SetText(MB:ClassColored(MB:DisplayName(e), e.class))
            row.status:SetText(MB:StatusColored(s.label, e.status))
            row.note:SetText((e.note and e.note ~= "") and e.note or L.NO_NOTE)
            row.meta:SetText(metLine(e))
            row:ClearAllPoints()
            row:SetPoint("TOPLEFT", frame, "TOPLEFT", 12, y)
            local h = 18 + 3 + (row.note:GetStringHeight() or 14) + 2 + (row.meta:GetStringHeight() or 10)
            row:SetHeight(h)
            row:Show()
            y = y - h - 10
        else
            row:Hide()
        end
    end
    if extraLine or #entries > MAX_ROWS then
        frame.extra:SetText(extraLine or ("+" .. (#entries - MAX_ROWS) .. "  /mb"))
        frame.extra:ClearAllPoints()
        frame.extra:SetPoint("TOPLEFT", frame, "TOPLEFT", 14, y)
        frame.extra:Show()
        y = y - 16
    else
        frame.extra:Hide()
    end

    frame:SetHeight(-y + 4)
    frame:SetAlpha(1)
    frame.remaining = (worst == "bad") and (SHOW_SECONDS + 10) or SHOW_SECONDS
    frame:Show()
end

function Alert:ResetPosition()
    if frame then applyPosition() end
end
