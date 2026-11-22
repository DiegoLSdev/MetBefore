-- MetBefore - ventana para añadir o editar una nota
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
        if key == status then
            btn:LockHighlight()
            btn.check:Show()
        else
            btn:UnlockHighlight()
            btn.check:Hide()
        end
    end
end

local function save()
    local input = MB.trim(frame.nameBox:GetText())
    local note = MB.trim(frame.noteBox:GetText())
    local lvl = tonumber(frame.levelBox:GetText())
    -- un recordatorio puesto desde otro personaje no se borra al editar desde este
    local existing = frame.originalKey and MB.db.players[frame.originalKey]
    local keep = (not lvl and existing and existing.remindFor and existing.remindFor ~= MB.charKey) and "keepLevel" or nil
    local e, key = MB:Save(input, frame.status or "neutral", note, lvl, keep)
    if not e then return end
    -- si se ha cambiado el nombre de una entrada existente, se borra la antigua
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
    frame:SetSize(360, 330)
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
    tinsert(UISpecialFrames, "MetBeforeEditor") -- Esc cierra

    frame.title = frame:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    frame.title:SetPoint("TOP", 0, -18)

    local close = CreateFrame("Button", nil, frame, "UIPanelCloseButton")
    close:SetPoint("TOPRIGHT", -6, -6)

    -- Nombre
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

    -- Estado
    local statusLabel = label(frame, L.EDITOR_STATUS, nameBox, -6, -10)
    frame.statusButtons = {}
    local prev
    for _, key in ipairs(MB.STATUS_ORDER) do
        local s = MB.STATUS[key]
        local btn = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
        btn:SetSize(100, 24)
        if prev then
            btn:SetPoint("LEFT", prev, "RIGHT", 6, 0)
        else
            btn:SetPoint("TOPLEFT", statusLabel, "BOTTOMLEFT", 0, -4)
        end
        btn:SetText(MB:StatusColored(s.label, key))
        btn.check = btn:CreateTexture(nil, "OVERLAY")
        btn.check:SetTexture(s.icon)
        btn.check:SetSize(14, 14)
        btn.check:SetPoint("LEFT", 6, 0)
        btn:SetScript("OnClick", function() setStatus(key) end)
        frame.statusButtons[key] = btn
        prev = btn
    end

    -- Nota (varias líneas)
    local noteLabel = label(frame, L.EDITOR_NOTE, frame.statusButtons.good, 0, -10)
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
        -- Intro guarda; Mayús + Intro hace salto de línea
        if IsShiftKeyDown() then self:Insert("\n") else save() end
    end)
    noteBox:SetScript("OnTextChanged", function(self, userInput)
        if not userInput then return end
        -- si la nota dice "nivel 25", rellenamos el recordatorio solo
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

    -- Recordatorio de nivel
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

    -- Botones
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

-- input: nombre (opcional). status/note: valores iniciales (opcionales)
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
