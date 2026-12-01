-- MetBefore - main window: your list and recent players
local ADDON, ns = ...
local L = ns.L
local MB = ns.MB

local List = {}
ns.List = List

local WIDTH, HEIGHT = 680, 490
local ROW_H = { people = 38, recent = 26 }
local BT = BackdropTemplateMixin and "BackdropTemplate" or nil

local frame
local state = { tab = "people", filter = "all", faction = "all", search = "" }
local FACTION_CYCLE = { all = "Alliance", Alliance = "Horde", Horde = "all" }

local backdrop = {
    bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background-Dark",
    edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
    tile = true, tileSize = 32, edgeSize = 32,
    insets = { left = 11, right = 12, top = 12, bottom = 11 },
}

local function ago(t)
    if not t then return "" end
    local d = time() - t
    if d < 3600 then return math.max(1, math.floor(d / 60)) .. " min" end
    if d < 86400 then return math.floor(d / 3600) .. " h" end
    return MB:FormatDate(t)
end

---------------------------------------------------------------------------
-- Displayed data
---------------------------------------------------------------------------
local function peopleData()
    local out = {}
    local q = state.search:lower()
    for key, e in pairs(MB.db.players) do
        local okFilter = (state.filter == "all" or e.status == state.filter)
            and (state.faction == "all" or e.faction == state.faction)
        local okSearch = q == "" or (e.name or ""):lower():find(q, 1, true)
            or (e.note or ""):lower():find(q, 1, true)
            or (e.realm or ""):lower():find(q, 1, true)
        if okFilter and okSearch then
            out[#out + 1] = { key = key, e = e, sort = math.max(e.updated or 0, e.lastSeen or 0) }
        end
    end
    table.sort(out, function(a, b)
        if a.sort ~= b.sort then return a.sort > b.sort end
        return a.e.name < b.e.name
    end)
    return out
end

local function recentData()
    local out = {}
    local q = state.search:lower()
    for _, r in ipairs(MB.db.recent) do
        local okFaction = state.faction == "all" or r.faction == state.faction
        local okSearch = q == "" or (r.name or ""):lower():find(q, 1, true) or (r.zone or ""):lower():find(q, 1, true)
        if okFaction and okSearch then
            out[#out + 1] = r
        end
    end
    return out
end

---------------------------------------------------------------------------
-- Rows
---------------------------------------------------------------------------
local function rowTooltip(row)
    local e = row.entry
    if not e then return end
    GameTooltip:SetOwner(row, "ANCHOR_RIGHT")
    GameTooltip:AddLine(MB:ClassColored(MB:DisplayName(e), e.class))
    local s = MB.STATUS[e.status] or MB.STATUS.neutral
    GameTooltip:AddLine(s.label, s.r, s.g, s.b)
    if e.note and e.note ~= "" then GameTooltip:AddLine(e.note, 1, 1, 1, true) end
    if e.remindLevel then
        GameTooltip:AddLine(string.format(L.ALERT_REMINDER, e.remindLevel), 1, 0.82, 0)
    end
    if (e.met or 0) > 0 then
        GameTooltip:AddLine(e.met == 1 and L.MET_ONCE or string.format(L.MET_TIMES, e.met), 0.7, 0.7, 0.7)
    end
    if e.lastSeen then
        local when = MB:FormatDate(e.lastSeen) .. ((e.lastZone and e.lastZone ~= "") and (" (" .. e.lastZone .. ")") or "")
        GameTooltip:AddLine(string.format(L.LAST_SEEN, when), 0.7, 0.7, 0.7)
    end
    GameTooltip:Show()
end

local function createRow(parent)
    local row = CreateFrame("Button", nil, parent)
    row:SetHeight(ROW_H.people)
    row:SetPoint("LEFT", 0, 0)
    row:SetPoint("RIGHT", 0, 0)
    row:RegisterForClicks("AnyUp")

    local hl = row:CreateTexture(nil, "HIGHLIGHT")
    hl:SetAllPoints()
    hl:SetColorTexture(1, 1, 1, 0.08)

    row.stripe = row:CreateTexture(nil, "BACKGROUND")
    row.stripe:SetAllPoints()
    row.stripe:SetColorTexture(1, 1, 1, 0.03)

    row.icon = row:CreateTexture(nil, "ARTWORK")
    row.icon:SetSize(16, 16)
    row.icon:SetPoint("TOPLEFT", 6, -4)

    row.name = row:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    row.faction = row:CreateTexture(nil, "ARTWORK")
    row.faction:SetSize(16, 16)
    row.faction:SetPoint("LEFT", row.icon, "RIGHT", 4, 0)

    row.name:SetPoint("LEFT", row.faction, "RIGHT", 4, 0)
    row.name:SetJustifyH("LEFT")

    row.info = row:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    row.info:SetPoint("LEFT", row.name, "RIGHT", 8, 0)

    row.right = row:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    row.right:SetPoint("TOPRIGHT", -8, -6)
    row.right:SetJustifyH("RIGHT")

    row.note = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    row.note:SetPoint("TOPLEFT", row.icon, "BOTTOMLEFT", 22, -2)
    row.note:SetPoint("RIGHT", -8, 0)
    row.note:SetJustifyH("LEFT")
    row.note:SetWordWrap(false)

    row.add = CreateFrame("Button", nil, row, "UIPanelButtonTemplate")
    row.add:SetSize(80, 20)
    row.add:SetPoint("RIGHT", -6, 0)
    row.add:SetText(L.RECENT_ADD)

    row:SetScript("OnEnter", rowTooltip)
    row:SetScript("OnLeave", function() GameTooltip:Hide() end)
    return row
end

local function fillPeopleRow(row, item, i)
    local e = item.e
    local s = MB.STATUS[e.status] or MB.STATUS.neutral
    row.entry = e
    row:SetHeight(ROW_H.people)
    MB:SetStatusIcon(row.icon, e.status)
    row.icon:ClearAllPoints()
    row.icon:SetPoint("TOPLEFT", 6, -4)
    MB:SetFactionIcon(row.faction, e.faction)
    row.name:SetText(MB:ClassColored(MB:DisplayName(e), e.class))
    row.info:SetText(e.level and ("(" .. e.level .. ")") or "")
    row.right:SetText(MB:StatusColored(s.label, e.status) .. "   " .. MB:FormatDate(e.updated or e.added))
    row.right:Show()
    row.note:SetText((e.note and e.note ~= "") and e.note or ("|cff777777" .. L.NO_NOTE .. "|r"))
    row.note:Show()
    row.add:Hide()
    row:SetScript("OnClick", function() MB:OpenEditor(e.name .. "-" .. e.realm) end)
end

local function fillRecentRow(row, r, i)
    local saved = MB.db.players[r.key]
    row.entry = saved
    row:SetHeight(ROW_H.recent)
    row.icon:ClearAllPoints()
    row.icon:SetPoint("LEFT", 6, 0)
    if saved then
        MB:SetStatusIcon(row.icon, saved.status)
    else
        row.icon:SetTexture(nil)
    end
    local display = (r.realm and r.realm ~= MB:GetMyRealm()) and (r.name .. "-" .. r.realm) or r.name
    MB:SetFactionIcon(row.faction, (saved and saved.faction) or r.faction)
    row.name:SetText(MB:ClassColored(display, r.class))
    local info = {}
    if r.level then info[#info + 1] = string.format(L.CLASS_LEVEL, r.level, MB:ClassName(r.class)) end
    if r.zone and r.zone ~= "" then info[#info + 1] = r.zone end
    info[#info + 1] = ago(r.time)
    row.info:SetText(table.concat(info, "  ·  "))
    row.right:Hide()
    row.note:Hide()
    row.add:Show()
    row.add:SetText(saved and L.MENU_EDIT or L.RECENT_ADD)
    local function open() MB:OpenEditor(r.name .. "-" .. r.realm) end
    row.add:SetScript("OnClick", open)
    row:SetScript("OnClick", open)
end

---------------------------------------------------------------------------
-- Window
---------------------------------------------------------------------------
local function makeButton(parent, text, w)
    local b = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
    b:SetSize(w or 90, 22)
    b:SetText(text)
    return b
end

local function makeCheck(parent, text, settingKey)
    local cb = CreateFrame("CheckButton", nil, parent, "UICheckButtonTemplate")
    cb:SetSize(22, 22)
    cb.label = cb:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    cb.label:SetPoint("LEFT", cb, "RIGHT", 2, 0)
    cb.label:SetText(text)
    cb:SetScript("OnClick", function(self) MB.db.settings[settingKey] = self:GetChecked() and true or false end)
    cb.settingKey = settingKey
    return cb
end

local function updateFactionButton()
    local b = frame.factionBtn
    if MB:SetFactionIcon(b.icon, state.faction) then
        b:SetText("   " .. MB:FactionName(state.faction))
    else
        b:SetText(L.FACTION_ALL)
    end
end

local function updateTabButtons()
    for key, b in pairs(frame.tabs) do
        if key == state.tab then b:LockHighlight() else b:UnlockHighlight() end
    end
    for key, b in pairs(frame.filters) do
        if key == state.filter then b:LockHighlight() else b:UnlockHighlight() end
        b:SetShown(state.tab == "people")
    end
end

local function build()
    frame = CreateFrame("Frame", "MetBeforeList", UIParent, BT)
    frame:SetSize(WIDTH, HEIGHT)
    frame:SetPoint("CENTER")
    frame:SetFrameStrata("MEDIUM")
    frame:SetToplevel(true)
    frame:SetClampedToScreen(true)
    frame:SetMovable(true)
    frame:EnableMouse(true)
    frame:RegisterForDrag("LeftButton")
    frame:SetScript("OnDragStart", frame.StartMoving)
    frame:SetScript("OnDragStop", frame.StopMovingOrSizing)
    if frame.SetBackdrop then frame:SetBackdrop(backdrop) end
    tinsert(UISpecialFrames, "MetBeforeList")

    local title = frame:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    title:SetPoint("TOPLEFT", 22, -18)
    title:SetText("|cff66ccff" .. L.LIST_TITLE .. "|r")

    local close = CreateFrame("Button", nil, frame, "UIPanelCloseButton")
    close:SetPoint("TOPRIGHT", -6, -6)

    -- Tabs
    frame.tabs = {}
    frame.tabs.people = makeButton(frame, L.TAB_PEOPLE, 100)
    frame.tabs.people:SetPoint("TOPLEFT", 140, -16)
    frame.tabs.recent = makeButton(frame, L.TAB_RECENT, 100)
    frame.tabs.recent:SetPoint("LEFT", frame.tabs.people, "RIGHT", 4, 0)
    for key, b in pairs(frame.tabs) do
        b:SetScript("OnClick", function() state.tab = key; List:Refresh() end)
    end

    -- Faction filter: Both -> Alliance -> Horde
    local factionBtn = makeButton(frame, "", 116)
    factionBtn:SetPoint("LEFT", frame.tabs.recent, "RIGHT", 8, 0)
    factionBtn.icon = factionBtn:CreateTexture(nil, "OVERLAY")
    factionBtn.icon:SetSize(16, 16)
    factionBtn.icon:SetPoint("LEFT", 6, 0)
    factionBtn:SetScript("OnClick", function()
        state.faction = FACTION_CYCLE[state.faction] or "all"
        List:Refresh()
    end)
    frame.factionBtn = factionBtn

    local newBtn = makeButton(frame, "+ " .. L.ADD_NEW, 90)
    newBtn:SetPoint("TOPRIGHT", -36, -16)
    newBtn:SetScript("OnClick", function() MB:OpenEditor(MB:TargetName()) end)

    -- Search box
    local search = CreateFrame("EditBox", nil, frame, "InputBoxTemplate")
    search:SetSize(140, 22)
    search:SetPoint("TOPLEFT", 28, -48)
    search:SetAutoFocus(false)
    search.placeholder = search:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    search.placeholder:SetPoint("LEFT", 2, 0)
    search.placeholder:SetText(L.SEARCH)
    search:SetScript("OnTextChanged", function(self)
        state.search = MB.trim(self:GetText())
        self.placeholder:SetShown(self:GetText() == "")
        List:Refresh()
    end)
    search:SetScript("OnEscapePressed", function(self) self:SetText(""); self:ClearFocus() end)
    search:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
    frame.search = search

    -- Filters
    frame.filters = {}
    local prev = search
    local filterKeys = { "all" }
    for _, k in ipairs(MB.STATUS_ORDER) do filterKeys[#filterKeys + 1] = k end
    for _, key in ipairs(filterKeys) do
        local text = key == "all" and L.FILTER_ALL or MB:StatusColored(MB.STATUS[key].label, key)
        local b = makeButton(frame, text, key == "all" and 56 or 80)
        b:SetPoint("LEFT", prev, "RIGHT", prev == search and 12 or 4, 0)
        b:SetScript("OnClick", function() state.filter = key; List:Refresh() end)
        frame.filters[key] = b
        prev = b
    end

    -- Scrolling list
    local listBg = CreateFrame("Frame", nil, frame, BT)
    listBg:SetPoint("TOPLEFT", 20, -78)
    listBg:SetPoint("BOTTOMRIGHT", -20, 92)
    if listBg.SetBackdrop then
        listBg:SetBackdrop({
            bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
            edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
            tile = true, tileSize = 16, edgeSize = 14,
            insets = { left = 3, right = 3, top = 3, bottom = 3 },
        })
        listBg:SetBackdropColor(0, 0, 0, 0.5)
        listBg:SetBackdropBorderColor(0.4, 0.4, 0.4, 1)
    end

    local scroll = CreateFrame("ScrollFrame", "MetBeforeListScroll", listBg, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", 6, -6)
    scroll:SetPoint("BOTTOMRIGHT", -28, 6)
    local content = CreateFrame("Frame", nil, scroll)
    content:SetSize(WIDTH - 40 - 34, 10)
    scroll:SetScrollChild(content)
    frame.scroll, frame.content = scroll, content
    frame.rows = {}

    frame.empty = listBg:CreateFontString(nil, "OVERLAY", "GameFontDisable")
    frame.empty:SetPoint("CENTER")
    frame.empty:SetJustifyH("CENTER")

    -- Footer: counter and options
    frame.count = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    frame.count:SetPoint("BOTTOMRIGHT", -26, 72)

    -- Row 1: which statuses trigger an alert. Row 2: other options + preview buttons.
    frame.checks = {}
    local alertLabel = frame:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    alertLabel:SetPoint("BOTTOMLEFT", 24, 49)
    alertLabel:SetText(L.OPT_ALERT_WHEN)
    local statusOpts = {}
    for _, k in ipairs(MB.STATUS_ORDER) do
        statusOpts[#statusOpts + 1] = { MB:StatusColored(MB.STATUS[k].label, k), MB.STATUS[k].setting }
    end
    local rows = {
        { y = 44, x = 30 + math.max(110, alertLabel:GetStringWidth() or 110), opts = statusOpts },
        { y = 18, x = 20, opts = { { L.OPT_SOUND, "sound" }, { L.OPT_TOOLTIP, "tooltip" },
                                   { L.OPT_WHISPER, "whisper" } } },
    }
    for _, r in ipairs(rows) do
        local x = r.x
        for _, o in ipairs(r.opts) do
            local cb = makeCheck(frame, o[1], o[2])
            cb:SetPoint("BOTTOMLEFT", x, r.y)
            x = x + 30 + math.max(50, (cb.label:GetStringWidth() or 60))
            frame.checks[#frame.checks + 1] = cb
        end
    end

    local preview = makeButton(frame, L.PREVIEW, 120)
    preview:SetPoint("BOTTOMRIGHT", -22, 18)
    preview:SetScript("OnClick", function() MB:Preview() end)
    frame.preview = preview

    local previewBG = makeButton(frame, L.PREVIEW_BG, 110)
    previewBG:SetPoint("RIGHT", preview, "LEFT", -4, 0)
    previewBG:SetScript("OnClick", function() MB:PreviewBattleground() end)
    frame.previewBG = previewBG

    frame:SetScript("OnShow", function() List:Refresh() end)
    frame:Hide()
end

function List:Refresh()
    if not frame or not frame:IsShown() then return end
    updateTabButtons()
    updateFactionButton()

    local data = state.tab == "people" and peopleData() or recentData()
    local rowH = ROW_H[state.tab]
    local width = frame.scroll:GetWidth()
    if not width or width <= 0 then width = WIDTH - 74 end
    frame.content:SetWidth(width)

    for i, item in ipairs(data) do
        local row = frame.rows[i]
        if not row then
            row = createRow(frame.content)
            frame.rows[i] = row
        end
        row:ClearAllPoints()
        row:SetPoint("TOPLEFT", frame.content, "TOPLEFT", 0, -(i - 1) * rowH)
        row:SetPoint("RIGHT", frame.content, "RIGHT", 0, 0)
        if state.tab == "people" then fillPeopleRow(row, item, i) else fillRecentRow(row, item, i) end
        row.stripe:SetShown(i % 2 == 0)
        row:Show()
    end
    for i = #data + 1, #frame.rows do frame.rows[i]:Hide() end
    frame.content:SetHeight(math.max(1, #data * rowH))

    if #data == 0 then
        local emptyText = state.tab == "people" and L.EMPTY_LIST or L.EMPTY_RECENT
        if state.search ~= "" or state.faction ~= "all" or (state.tab == "people" and state.filter ~= "all") then emptyText = "—" end
        frame.empty:SetText(emptyText)
        frame.empty:Show()
    else
        frame.empty:Hide()
    end

    local total, by = MB:Counts()
    local parts = { string.format(L.COUNT, total) }
    for _, k in ipairs(MB.STATUS_ORDER) do
        if (by[k] or 0) > 0 then parts[#parts + 1] = MB:StatusColored(by[k] .. " " .. MB.STATUS[k].label, k) end
    end
    frame.count:SetText(table.concat(parts, "  ·  "))
    for _, cb in ipairs(frame.checks) do cb:SetChecked(MB.db.settings[cb.settingKey] and true or false) end
end

function List:Show()
    if not frame then build() end
    frame:Show()
end

function List:Toggle()
    if not frame then build() end
    frame:SetShown(not frame:IsShown())
end
