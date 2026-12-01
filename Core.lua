-- MetBefore - core: saved data, names, group scanning, reminders and slash commands
local ADDON, ns = ...
local L = ns.L

local MB = {}
ns.MB = MB
_G.MetBefore = MB -- public access (for macros or other addons)

MB.version = "1.1.0"

MB.STATUS = {
    good    = { hex = "ff33dd55", r = 0.20, g = 0.87, b = 0.33, label = L.GOOD,
                icon = "Interface\\RaidFrame\\ReadyCheck-Ready" },
    bad     = { hex = "ffff4444", r = 1.00, g = 0.27, b = 0.27, label = L.BAD,
                icon = "Interface\\RaidFrame\\ReadyCheck-NotReady" },
    neutral = { hex = "ffbbbbbb", r = 0.73, g = 0.73, b = 0.73, label = L.NEUTRAL,
                icon = "Interface\\RaidFrame\\ReadyCheck-Waiting" },
}
MB.STATUS_ORDER = { "good", "bad", "neutral" }

local DEFAULTS = {
    sound = true,
    tooltip = true,
    alertGood = true,
    alertBad = true,
    alertNeutral = false,
    whisper = true,
}

local MAX_RECENT = 60

---------------------------------------------------------------------------
-- Utilities
---------------------------------------------------------------------------
local function trim(s)
    return (s and s:gsub("^%s+", ""):gsub("%s+$", "")) or ""
end
MB.trim = trim

function MB:Print(...)
    local msg = strjoin and strjoin(" ", tostringall(...)) or table.concat({ ... }, " ")
    DEFAULT_CHAT_FRAME:AddMessage("|cff66ccffMetBefore|r: " .. msg)
end

function MB:GetMyRealm()
    local realm = GetNormalizedRealmName and GetNormalizedRealmName()
    if not realm or realm == "" then
        realm = (GetRealmName() or ""):gsub("[%s%-]", "")
    end
    return realm
end

-- Uppercases the first letter (ASCII only; accented letters are left as they are)
local function capitalize(name)
    local first = name:sub(1, 1)
    if first:match("%l") then
        return first:upper() .. name:sub(2)
    end
    return name
end

-- Turns "bob", "Bob-Realm" or "Bob-Long Realm" into (key, name, realm)
function MB:Normalize(input)
    input = trim(input)
    input = input:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
    if input == "" then return nil end
    local name, realm = input:match("^([^%-]+)%-(.+)$")
    if not name then
        name, realm = input, nil
    end
    name = trim(name)
    if name == "" or name:find("[%s%d]") then
        return nil -- WoW names have no spaces or digits
    end
    realm = realm and trim(realm):gsub("[%s%-]", "") or ""
    if realm == "" then realm = self:GetMyRealm() end
    name = capitalize(name)
    local key = (name .. "-" .. realm):lower()
    return key, name, realm
end

-- Full name of a unit ("party1", "target", ...)
function MB:UnitKey(unit)
    if not unit or not UnitExists(unit) or not UnitIsPlayer(unit) then return nil end
    local name, realm = UnitName(unit)
    if not name or name == "" or name == UNKNOWNOBJECT then return nil end
    if not realm or realm == "" then realm = self:GetMyRealm() end
    return self:Normalize(name .. "-" .. realm)
end

function MB:DisplayName(entry)
    if not entry then return "?" end
    if entry.realm and entry.realm ~= self:GetMyRealm() then
        return entry.name .. "-" .. entry.realm
    end
    return entry.name
end

function MB:ClassColored(text, classFile)
    local c = classFile and RAID_CLASS_COLORS and RAID_CLASS_COLORS[classFile]
    if c then
        local hex = c.colorStr or string.format("ff%02x%02x%02x", c.r * 255, c.g * 255, c.b * 255)
        return "|c" .. hex .. text .. "|r"
    end
    return text
end

function MB:StatusColored(text, status)
    local s = self.STATUS[status] or self.STATUS.neutral
    return "|c" .. s.hex .. text .. "|r"
end

function MB:ClassName(classFile)
    if not classFile then return "" end
    return (LOCALIZED_CLASS_NAMES_MALE and LOCALIZED_CLASS_NAMES_MALE[classFile]) or classFile
end

function MB:FormatDate(t)
    if not t then return "" end
    return date("%d/%m/%Y", t)
end

-- Looks for "level 25", "lvl 25", "lv 25" (and Spanish "nivel 25", "nv 25") inside a note
function MB:ParseLevel(note)
    if not note then return nil end
    local n = note:lower()
    for _, pat in ipairs({ "nivel%s*(%d+)", "niv%.?%s*(%d+)", "nv%.?%s*(%d+)", "lvl%.?%s*(%d+)",
                           "level%s*(%d+)", "lv%.?%s*(%d+)" }) do
        local lvl = tonumber(n:match(pat))
        if lvl and lvl >= 1 and lvl <= 100 then return lvl end
    end
    return nil
end

---------------------------------------------------------------------------
-- Data
---------------------------------------------------------------------------
function MB:InitDB()
    MetBeforeDB = MetBeforeDB or {}
    local db = MetBeforeDB
    db.version = 1
    db.players = db.players or {}
    db.recent = db.recent or {}
    db.settings = db.settings or {}
    for k, v in pairs(DEFAULTS) do
        if db.settings[k] == nil then db.settings[k] = v end
    end
    MetBeforeCharDB = MetBeforeCharDB or {}
    MetBeforeCharDB.reminded = MetBeforeCharDB.reminded or {}
    self.db = db
    self.charDB = MetBeforeCharDB
    self.charKey = (UnitName("player") or "?") .. "-" .. self:GetMyRealm()
end

function MB:Get(key)
    return key and self.db and self.db.players[key]
end

function MB:GetByUnit(unit)
    return self:Get(self:UnitKey(unit))
end

function MB:GetByName(input)
    return self:Get(self:Normalize(input or ""))
end

-- Saves (or updates) a player. Returns the entry, or nil if the name is invalid.
function MB:Save(input, status, note, remindLevel, info)
    local key, name, realm = self:Normalize(input or "")
    if not key then
        self:Print(L.INVALID_NAME)
        return nil
    end
    local now = time()
    local e = self.db.players[key]
    if not e then
        e = { name = name, realm = realm, added = now, met = 0 }
        self.db.players[key] = e
    end
    e.status = self.STATUS[status] and status or e.status or "neutral"
    if note ~= nil then e.note = trim(note) end
    e.updated = now

    remindLevel = tonumber(remindLevel)
    if remindLevel and remindLevel >= 1 and remindLevel <= 100 then
        if e.remindLevel ~= remindLevel or e.remindFor ~= self.charKey then
            e.remindLevel = remindLevel
            e.remindFor = self.charKey
            -- no point reminding if you are already that level
            if (UnitLevel("player") or 0) >= remindLevel then
                self.charDB.reminded[key .. ":" .. remindLevel] = true
            else
                self.charDB.reminded[key .. ":" .. remindLevel] = nil
            end
        end
    elseif remindLevel == nil and info ~= "keepLevel" then
        e.remindLevel, e.remindFor = nil, nil
    end

    -- Fill in class/level from the recent list if we have it
    if not e.class then
        for _, r in ipairs(self.db.recent) do
            if r.key == key then
                e.class, e.level = r.class, r.level
                break
            end
        end
    end
    if type(info) == "table" then
        e.class = info.class or e.class
        e.level = info.level or e.level
    end

    self:Changed()
    return e, key
end

function MB:Delete(key)
    local e = self.db.players[key]
    if e then
        self.db.players[key] = nil
        self:Print(string.format(L.REMOVED, self:DisplayName(e)))
        self:Changed()
        return true
    end
end

function MB:Counts()
    local total, good, bad = 0, 0, 0
    for _, e in pairs(self.db.players) do
        total = total + 1
        if e.status == "good" then good = good + 1 elseif e.status == "bad" then bad = bad + 1 end
    end
    return total, good, bad
end

-- Tells the windows that something changed
function MB:Changed()
    if ns.List and ns.List.Refresh then ns.List:Refresh() end
end

-- Reads class/level from a unit
local function unitInfo(unit)
    local _, classFile = UnitClass(unit)
    local level = UnitLevel(unit)
    if level and level <= 0 then level = nil end
    return classFile, level
end

function MB:AddRecent(key, name, realm, classFile, level)
    local list = self.db.recent
    for i = #list, 1, -1 do
        if list[i].key == key then table.remove(list, i) end
    end
    table.insert(list, 1, {
        key = key, name = name, realm = realm, class = classFile, level = level,
        zone = GetRealZoneText and GetRealZoneText() or nil, time = time(),
    })
    while #list > MAX_RECENT do table.remove(list) end
end

---------------------------------------------------------------------------
-- Group scanning
---------------------------------------------------------------------------
MB.inGroup = {}   -- key -> true for whoever is already in the current group (no repeated alerts)

local function shouldAlert(self, e)
    local s = self.db.settings
    if e.status == "good" then return s.alertGood end
    if e.status == "bad" then return s.alertBad end
    return s.alertNeutral
end

function MB:GroupUnits()
    local units = {}
    if IsInRaid and IsInRaid() then
        for i = 1, (GetNumGroupMembers() or 0) do units[#units + 1] = "raid" .. i end
    elseif (IsInGroup and IsInGroup()) or (GetNumSubgroupMembers and GetNumSubgroupMembers() > 0) then
        for i = 1, (GetNumSubgroupMembers() or 0) do units[#units + 1] = "party" .. i end
    end
    return units
end

-- force = true: alert for every saved player in the group, even if already alerted
-- quiet = true: only record who is there (on login or after /reload), no alert
function MB:ScanGroup(force, quiet)
    if not self.db then return end
    local units = self:GroupUnits()
    local now = {}
    local found = {}
    local myKey = self:Normalize(self.charKey)
    local changed = false

    for _, unit in ipairs(units) do
        local key, name, realm = self:UnitKey(unit)
        if key and key ~= myKey and not now[key] then
            now[key] = true
            local classFile, level = unitInfo(unit)
            local isNew = not self.inGroup[key] and not quiet
            if isNew then
                self:AddRecent(key, name, realm, classFile, level)
                changed = true
            end
            local e = self.db.players[key]
            if e then
                e.class = classFile or e.class
                e.level = level or e.level
                if isNew then
                    e.met = (e.met or 0) + 1
                    e.lastSeen = time()
                    e.lastZone = GetRealZoneText and GetRealZoneText() or e.lastZone
                end
                if (isNew or force) and shouldAlert(self, e) then
                    found[#found + 1] = e
                end
            end
        end
    end
    self.inGroup = now

    if #found > 0 then
        -- "avoid" first, then "cool"
        table.sort(found, function(a, b)
            if a.status ~= b.status then return a.status == "bad" end
            return a.name < b.name
        end)
        self:Notify(L.ALERT_GROUP, found)
    end
    if changed then self:Changed() end
    return found
end

-- Shows the alert on screen, in chat and with a sound
function MB:Notify(header, entries, extraLine)
    local worst = "neutral"
    for _, e in ipairs(entries) do
        if e.status == "bad" then worst = "bad" break end
        if e.status == "good" then worst = "good" end
    end
    for _, e in ipairs(entries) do
        local s = self.STATUS[e.status] or self.STATUS.neutral
        local note = (e.note and e.note ~= "") and e.note or L.NO_NOTE
        self:Print(header, self:StatusColored("[" .. s.label .. "]", e.status),
            self:ClassColored(self:DisplayName(e), e.class) .. ":", note)
    end
    if ns.Alert then ns.Alert:Show(header, entries, extraLine) end
    if self.db.settings.sound and PlaySound then
        local kit = SOUNDKIT or {}
        if worst == "bad" then
            PlaySound(kit.RAID_WARNING or 8959, "Master")
        else
            PlaySound(kit.READY_CHECK or 8960, "Master")
        end
    end
end

---------------------------------------------------------------------------
-- Level reminders
---------------------------------------------------------------------------
function MB:CheckReminders(level)
    level = level or UnitLevel("player") or 0
    local due = {}
    for key, e in pairs(self.db.players) do
        local lvl = e.remindLevel
        if lvl and e.remindFor == self.charKey and level >= lvl then
            local rk = key .. ":" .. lvl
            if not self.charDB.reminded[rk] then
                self.charDB.reminded[rk] = true
                due[#due + 1] = e
            end
        end
    end
    if #due > 0 then
        table.sort(due, function(a, b) return a.name < b.name end)
        self:Notify(string.format(L.ALERT_REMINDER, due[1].remindLevel), due)
    end
    return due
end

---------------------------------------------------------------------------
-- Whispers
---------------------------------------------------------------------------
MB.whisperSeen = {}
function MB:OnWhisper(sender)
    if not self.db.settings.whisper then return end
    local key = self:Normalize(sender or "")
    local e = self:Get(key)
    if e and not self.whisperSeen[key] and shouldAlert(self, e) then
        self.whisperSeen[key] = true
        self:Notify(L.ALERT_WHISPER, { e })
    end
end

---------------------------------------------------------------------------
-- Slash commands
---------------------------------------------------------------------------
function MB:TargetName()
    if UnitIsPlayer("target") then
        local _, name, realm = self:UnitKey("target")
        if name then return name .. "-" .. realm end
    end
end

function MB:OpenEditor(input, status, note)
    if ns.Editor then ns.Editor:Open(input, status, note) end
end

local function splitNameNote(rest)
    local name, note = rest:match("^(%S+)%s*(.-)$")
    return name, note
end

function MB:QuickSave(status, rest)
    local name, note = splitNameNote(rest)
    if not name then
        name, note = self:TargetName(), ""
        if not name then self:Print(L.NO_TARGET) return end
    end
    local e = self:Save(name, status, note, self:ParseLevel(note), "keepLevel")
    if e then
        self:Print(string.format(L.SAVED, self:StatusColored(self:DisplayName(e), e.status)))
    end
end

-- Shows a sample group alert using your current alert options
function MB:Preview()
    local realm = self:GetMyRealm()
    local samples = {
        { name = "Thrallito", realm = realm, status = "bad", class = "WARRIOR", level = 23,
          note = L.TEST_NOTE_BAD, met = 2, lastSeen = time() - 86400 * 3 },
        { name = "Jainita", realm = realm, status = "good", class = "MAGE", level = 24,
          note = L.TEST_NOTE_GOOD, met = 1, lastSeen = time() - 86400 * 9, remindLevel = 25 },
        { name = "Anduinito", realm = realm, status = "neutral", class = "PRIEST", level = 22,
          note = L.TEST_NOTE_NEUTRAL, met = 1, lastSeen = time() - 86400 },
    }
    local shown = {}
    for _, e in ipairs(samples) do
        if shouldAlert(self, e) then shown[#shown + 1] = e end
    end
    if #shown == 0 then
        self:Print(L.PREVIEW_NONE)
        return
    end
    self:Notify(L.ALERT_GROUP .. " " .. L.PREVIEW_TAG, shown)
end

function MB:Describe(e)
    local s = self.STATUS[e.status] or self.STATUS.neutral
    self:Print(self:StatusColored("[" .. s.label .. "]", e.status),
        self:ClassColored(self:DisplayName(e), e.class) .. ":",
        (e.note and e.note ~= "") and e.note or L.NO_NOTE)
end

function MB:Slash(msg)
    msg = trim(msg)
    local cmd, rest = msg:match("^(%S*)%s*(.-)$")
    cmd = (cmd or ""):lower()

    if cmd == "" then
        if ns.List then ns.List:Toggle() end
    elseif cmd == "add" or cmd == "new" then
        if rest == "" then
            self:OpenEditor(self:TargetName())
        else
            local name, note = splitNameNote(rest)
            self:OpenEditor(name, nil, note)
        end
    elseif cmd == "+" or cmd == "good" or cmd == "cool" then
        self:QuickSave("good", rest)
    elseif cmd == "-" or cmd == "bad" or cmd == "avoid" then
        self:QuickSave("bad", rest)
    elseif cmd == "del" or cmd == "delete" or cmd == "remove" then
        local key = self:Normalize(rest ~= "" and rest or (self:TargetName() or ""))
        if not (key and self:Delete(key)) then
            self:Print(string.format(L.NOT_FOUND, rest))
        end
    elseif cmd == "check" then
        self:ScanGroup(true)
    elseif cmd == "test" or cmd == "preview" then
        self:Preview()
    elseif cmd == "reset" and rest:lower() == "pos" then
        self.db.settings.alertPos = nil
        if ns.Alert then ns.Alert:ResetPosition() end
    elseif cmd == "help" or cmd == "?" then
        for _, line in ipairs(L.HELP) do self:Print(line) end
    else
        local e = self:GetByName(msg)
        if e then
            self:Describe(e)
        else
            for _, line in ipairs(L.HELP) do self:Print(line) end
        end
    end
end

SLASH_METBEFORE1 = "/mb"
SLASH_METBEFORE2 = "/metbefore"
SlashCmdList["METBEFORE"] = function(msg) MB:Slash(msg or "") end

---------------------------------------------------------------------------
-- Events
---------------------------------------------------------------------------
local ev = CreateFrame("Frame")
MB.eventFrame = ev
ev:RegisterEvent("ADDON_LOADED")
ev:RegisterEvent("PLAYER_LOGIN")
ev:RegisterEvent("GROUP_ROSTER_UPDATE")
ev:RegisterEvent("PLAYER_LEVEL_UP")
ev:RegisterEvent("CHAT_MSG_WHISPER")

local scanPending = false
local function scheduleScan()
    -- roster events come in bursts: wait a moment and scan only once
    if scanPending then return end
    scanPending = true
    C_Timer.After(1, function()
        scanPending = false
        if MB.ready then MB:ScanGroup() end
    end)
end
MB.ScheduleScan = scheduleScan

ev:SetScript("OnEvent", function(_, event, ...)
    if event == "ADDON_LOADED" then
        if ... == ADDON then
            MB:InitDB()
            ev:UnregisterEvent("ADDON_LOADED")
        end
    elseif event == "PLAYER_LOGIN" then
        MB:Print(L.LOADED)
        -- logging in while grouped (or after /reload) doesn't alert again: just record who is there
        C_Timer.After(3, function()
            MB:ScanGroup(false, true)
            MB.ready = true
            MB:CheckReminders()
        end)
    elseif event == "GROUP_ROSTER_UPDATE" then
        scheduleScan()
    elseif event == "PLAYER_LEVEL_UP" then
        local level = ...
        C_Timer.After(2, function() MB:CheckReminders(tonumber(level)) end)
    elseif event == "CHAT_MSG_WHISPER" then
        local _, sender = ...
        MB:OnWhisper(sender)
    end
end)
