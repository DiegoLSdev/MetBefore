-- MetBefore - add / edit note window
local ADDON, ns = ...
local L = ns.L
local MB = ns.MB

local Editor = {}
ns.Editor = Editor

local frame
local backdrop = {
    bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background-Dark",
    edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
    tile = true, tileSize = 32, edgeSize = 32,
    insets = { left = 11, right = 12, top = 12, bottom = 11 },
}
local boxBackdrop = {
    bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
    edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
    tile = true, tileSize = 16, edgeSize = 14,
    insets = { left = 3, right = 3, top = 3, bottom = 3 },
}
local BT = BackdropTemplateMixin and "BackdropTemplate" or nil

local function label(parent, text, anchor, x, y)
    local fs = parent:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    fs:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", x or 0, y or -10)
    fs:SetText(text)
    return fs
end

local function setStatus(status)
    frame.status = status
    for key, btn in pairs(frame.statusButtons) do
        -- every button keeps its icon; the chosen one is highlighted and fully opaque
        if key == status then
            btn:LockHighlight()
            btn.check:SetAlpha(1)
        else
            btn:UnlockHighlight()
            btn.check:SetAlpha(0.35)
        end
    end
end

local function setFaction(faction)
    frame.faction = MB.ValidFaction(faction)
    for key, btn in pairs(frame.factionButtons) do
        if key == frame.faction then btn:LockHighlight() else btn:UnlockHighlight() end
        btn.check:SetShown(key == frame.faction)
    end
end

local function save()
    local input = MB.trim(frame.nameBox:GetText())
    local note = MB.trim(frame.noteBox:GetText())
    local lvl = tonumber(frame.levelBox:GetText())
    -- a reminder set from another character is kept when editing from this one
    local existing = frame.originalKey and MB.db.players[frame.originalKey]
    local keep = (not lvl and existing and existing.remindFor and existing.remindFor ~= MB.charKey) and "keepLevel" or nil
    local e, key = MB:Save(input, frame.status or "neutral", note, lvl, keep)
    if not e then return end
    e.faction = frame.faction
    -- if an existing entry was renamed, remove the old one
    if frame.originalKey and frame.originalKey ~= key then
        local old = MB.db.players[frame.originalKey]
        if old then
            e.met = math.max(e.met or 0, old.met or 0)
            e.lastSeen = e.lastSeen or old.lastSeen
            e.added = math.min(e.added or time(), old.added or time())
            MB.db.players[frame.originalKey] = nil
            MB:Changed()
        end
    end
    MB:Print(string.format(L.SAVED, MB:StatusColored(MB:DisplayName(e), e.status)))
    frame:Hide()
end

local function build()
    frame = CreateFrame("Frame", "MetBeforeEditor", UIParent, BT)
    frame:SetSize(360, 420)
    frame:SetPoint("CENTER", 0, 80)
    frame:SetFrameStrata("DIALOG")
    frame:SetToplevel(true)
    frame:SetClampedToScreen(true)
    frame:SetMovable(true)
    frame:EnableMouse(true)
    frame:RegisterForDrag("LeftButton")
    frame:SetScript("OnDragStart", frame.StartMoving)
    frame:SetScript("OnDragStop", frame.StopMovingOrSizing)
    if frame.SetBackdrop then frame:SetBackdrop(backdrop) end
    tinsert(UISpecialFrames, "MetBeforeEditor") -- Esc closes

    frame.title = frame:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    frame.title:SetPoint("TOP", 0, -18)

    local close = CreateFrame("Button", nil, frame, "UIPanelCloseButton")
    close:SetPoint("TOPRIGHT", -6, -6)

    -- Name
    local nameLabel = frame:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    nameLabel:SetPoint("TOPLEFT", 24, -48)
    nameLabel:SetText(L.EDITOR_NAME)

    local nameBox = CreateFrame("EditBox", nil, frame, "InputBoxTemplate")
    nameBox:SetSize(300, 22)
    nameBox:SetPoint("TOPLEFT", nameLabel, "BOTTOMLEFT", 6, -4)
    nameBox:SetAutoFocus(false)
    nameBox:SetMaxLetters(60)
    nameBox:SetScript("OnEnterPressed", function() frame.noteBox:SetFocus() end)
    nameBox:SetScript("OnTabPressed", function() frame.noteBox:SetFocus() end)
    nameBox:SetScript("OnEscapePressed", function() frame:Hide() end)
    frame.nameBox = nameBox

    -- Status
    local statusLabel = label(frame, L.EDITOR_STATUS, nameBox, -6, -10)
    frame.statusButtons = {}
    local prev, rowStart
    for i, key in ipairs(MB.STATUS_ORDER) do
        local s = MB.STATUS[key]
        local btn = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
        btn:SetSize(100, 24)
        if i == 1 then
            btn:SetPoint("TOPLEFT", statusLabel, "BOTTOMLEFT", 0, -4)
            rowStart = btn
        elseif (i - 1) % 3 == 0 then
            -- three buttons per row
            btn:SetPoint("TOPLEFT", rowStart, "BOTTOMLEFT", 0, -4)
            rowStart = btn
        else
            btn:SetPoint("LEFT", prev, "RIGHT", 6, 0)
        end
        btn:SetText("   " .. MB:StatusColored(s.label, key))
        btn.check = btn:CreateTexture(nil, "OVERLAY")
        MB:SetStatusIcon(btn.check, key)
        btn.check:SetSize(16, 16)
        btn.check:SetPoint("LEFT", 6, 0)
        btn:SetScript("OnClick", function() setStatus(key) end)
        frame.statusButtons[key] = btn
        prev = btn
    end

    -- Note (multi-line)
    local noteLabel = label(frame, L.EDITOR_NOTE, rowStart, 0, -10)
    local noteBg = CreateFrame("Frame", nil, frame, BT)
    noteBg:SetSize(312, 80)
    noteBg:SetPoint("TOPLEFT", noteLabel, "BOTTOMLEFT", 0, -4)
    if noteBg.SetBackdrop then
        noteBg:SetBackdrop(boxBackdrop)
        noteBg:SetBackdropColor(0, 0, 0, 0.6)
        noteBg:SetBackdropBorderColor(0.5, 0.5, 0.5, 1)
    end
    local noteBox = CreateFrame("EditBox", nil, noteBg)
    noteBox:SetMultiLine(true)
    noteBox:SetFontObject(ChatFontNormal)
    noteBox:SetPoint("TOPLEFT", 8, -6)
    noteBox:SetPoint("BOTTOMRIGHT", -8, 6)
    noteBox:SetAutoFocus(false)
    noteBox:SetMaxLetters(400)
    noteBox:SetScript("OnEscapePressed", function() frame:Hide() end)
    noteBox:SetScript("OnTabPressed", function() frame.levelBox:SetFocus() end)
    noteBox:SetScript("OnEnterPressed", function(self)
        -- Enter saves; Shift + Enter adds a new line
        if IsShiftKeyDown() then self:Insert("\n") else save() end
    end)
    noteBox:SetScript("OnTextChanged", function(self, userInput)
        if not userInput then return end
        -- if the note says "level 25", fill in the reminder automatically
        if frame.levelAuto or MB.trim(frame.levelBox:GetText()) == "" then
            local lvl = MB:ParseLevel(self:GetText())
            if lvl then
                frame.levelBox:SetText(tostring(lvl))
                frame.levelAuto = true
            elseif frame.levelAuto then
                frame.levelBox:SetText("")
            end
        end
    end)
    noteBg:EnableMouse(true)
    noteBg:SetScript("OnMouseDown", function() noteBox:SetFocus() end)
    frame.noteBox = noteBox

    -- Level reminder
    local levelLabel = label(frame, L.EDITOR_LEVEL, noteBg, 0, -10)
    local levelBox = CreateFrame("EditBox", nil, frame, "InputBoxTemplate")
    levelBox:SetSize(40, 22)
    levelBox:SetPoint("TOPLEFT", levelLabel, "BOTTOMLEFT", 6, -4)
    levelBox:SetAutoFocus(false)
    levelBox:SetNumeric(true)
    levelBox:SetMaxLetters(3)
    levelBox:SetScript("OnEnterPressed", save)
    levelBox:SetScript("OnEscapePressed", function() frame:Hide() end)
    levelBox:SetScript("OnTextChanged", function(_, userInput)
        if userInput then frame.levelAuto = false end
    end)
    frame.levelBox = levelBox
    local levelHint = frame:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    levelHint:SetPoint("LEFT", levelBox, "RIGHT", 10, 0)
    levelHint:SetText(L.EDITOR_LEVEL_HINT)

    -- Faction (filled in automatically when the player has been seen; click again to clear)
    local factionLabel = label(frame, L.EDITOR_FACTION, levelBox, -6, -10)
    frame.factionButtons = {}
    local prevF
    for _, key in ipairs({ "Alliance", "Horde" }) do
        local btn = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
        btn:SetSize(110, 24)
        if prevF then
            btn:SetPoint("LEFT", prevF, "RIGHT", 6, 0)
        else
            btn:SetPoint("TOPLEFT", factionLabel, "BOTTOMLEFT", 0, -4)
        end
        btn:SetText("     " .. MB:FactionName(key))
        btn.icon = btn:CreateTexture(nil, "OVERLAY")
        btn.icon:SetSize(18, 18)
        btn.icon:SetPoint("LEFT", 6, 0)
        MB:SetFactionIcon(btn.icon, key)
        btn.check = btn:CreateTexture(nil, "OVERLAY")
        btn.check:SetTexture("Interface\\Buttons\\UI-CheckBox-Check")
        btn.check:SetSize(16, 16)
        btn.check:SetPoint("RIGHT", -6, 0)
        btn:SetScript("OnClick", function()
            setFaction(frame.faction ~= key and key or nil)
        end)
        frame.factionButtons[key] = btn
        prevF = btn
    end

    -- Buttons
    local saveBtn = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
    saveBtn:SetSize(96, 24)
    saveBtn:SetPoint("BOTTOMRIGHT", -22, 20)
    saveBtn:SetText(L.SAVE)
    saveBtn:SetScript("OnClick", save)

    local cancelBtn = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
    cancelBtn:SetSize(96, 24)
    cancelBtn:SetPoint("RIGHT", saveBtn, "LEFT", -6, 0)
    cancelBtn:SetText(L.CANCEL)
    cancelBtn:SetScript("OnClick", function() frame:Hide() end)

    local delBtn = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
    delBtn:SetSize(80, 24)
    delBtn:SetPoint("BOTTOMLEFT", 22, 20)
    delBtn:SetText(L.DELETE)
    delBtn:SetScript("OnClick", function()
        if frame.originalKey then MB:Delete(frame.originalKey) end
        frame:Hide()
    end)
    frame.delBtn = delBtn

    frame:Hide()
end

-- input: name (optional). status/note: initial values (optional)
function Editor:Open(input, status, note)
    if not frame then build() end
    local key = input and MB:Normalize(input)
    local e = key and MB:Get(key)
    frame.originalKey = e and key or nil
    frame.levelAuto = false

    frame.title:SetText(e and L.EDITOR_TITLE_EDIT or L.EDITOR_TITLE_NEW)
    frame.nameBox:SetText(e and MB:DisplayName(e) or (input or ""))
    frame.noteBox:SetText(note and note ~= "" and note or (e and e.note) or "")
    local lvl = (e and e.remindFor == MB.charKey and e.remindLevel) or MB:ParseLevel(note)
    frame.levelBox:SetText(lvl and tostring(lvl) or "")
    frame.levelAuto = (lvl ~= nil and not (e and e.remindLevel))
    setStatus(status or (e and e.status) or "good")
    local recent = key and MB:FindRecent(key)
    setFaction((e and e.faction) or (recent and recent.faction))
    if e then frame.delBtn:Show() else frame.delBtn:Hide() end

    frame:Show()
    frame:Raise()
    if frame.nameBox:GetText() == "" then
        frame.nameBox:SetFocus()
    else
        frame.noteBox:SetFocus()
        frame.noteBox:SetCursorPosition(#frame.noteBox:GetText())
    end
end

function Editor:IsShown()
    return frame and frame:IsShown()
end
