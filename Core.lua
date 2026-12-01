-- MetBefore - core: saved data, names, group scanning, reminders and slash commands
local ADDON, ns = ...
local L = ns.L

local MB = {}
ns.MB = MB
_G.MetBefore = MB -- public access (for macros or other addons)

MB.version = "1.3.0"

-- rank: lower = more important (sorted first, sets the alert border and sound)
-- warn: plays the raid warning sound instead of the softer one
-- crop: icon texture coordinates (WoW spell icons have a border worth trimming)
MB.STATUS = {
    good    = { hex = "ff33dd55", r = 0.20, g = 0.87, b = 0.33, label = L.GOOD, rank = 4,
                icon = "Interface\\RaidFrame\\ReadyCheck-Ready", setting = "alertGood" },
    bad     = { hex = "ffff4444", r = 1.00, g = 0.27, b = 0.27, label = L.BAD, rank = 2, warn = true,
                icon = "Interface\\RaidFrame\\ReadyCheck-NotReady", setting = "alertBad" },
    abusive = { hex = "ffc77dff", r = 0.78, g = 0.49, b = 1.00, label = L.ABUSIVE, rank = 1, warn = true,
                icon = "Interface\\AddOns\\MetBefore\\Media\\Abusive", setting = "alertAbusive" },
    revenge = { hex = "ffff9933", r = 1.00, g = 0.60, b = 0.20, label = L.REVENGE, rank = 3,
                icon = "Interface\\Icons\\Ability_Warrior_Revenge", crop = { 0.08, 0.92, 0.08, 0.92 },
                setting = "alertRevenge" },
    neutral = { hex = "ffbbbbbb", r = 0.73, g = 0.73, b = 0.73, label = L.NEUTRAL, rank = 5,
                icon = "Interface\\RaidFrame\\ReadyCheck-Waiting", setting = "alertNeutral" },
}
MB.STATUS_ORDER = { "good", "bad", "revenge", "abusive", "neutral" }

-- Puts a status icon on a texture
function MB:SetStatusIcon(tex, status)
    local s = self.STATUS[status] or self.STATUS.neutral
    tex:SetTexture(s.icon)
    if s.crop then tex:SetTexCoord(s.crop[1], s.crop[2], s.crop[3], s.crop[4]) else tex:SetTexCoord(0, 1, 0, 1) end
    tex:Show()
end

-- The most important status in a list of entries (for the alert border and sound)
function MB:WorstStatus(entries)
    local worst = "neutral"
    for _, e in ipairs(entries) do
        local s = self.STATUS[e.status]
        if s and s.rank < self.STATUS[worst].rank then worst = e.status end
    end
    return worst
end

local DEFAULTS = {
    sound = true,
    tooltip = true,
    alertGood = true,
    alertBad = true,
    alertRevenge = true,
    alertAbusive = true,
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

---------------------------------------------------------------------------
-- Factions
---------------------------------------------------------------------------
local function validFaction(f)
    if f == "Alliance" or f == "Horde" then return f end
end
MB.ValidFaction = validFaction

function MB:FactionName(f)
    if f == "Alliance" then return FACTION_ALLIANCE or L.ALLIANCE end
    if f == "Horde" then return FACTION_HORDE or L.HORDE end
    return ""
end

function MB:OtherFaction(f)
    if f == "Alliance" then return "Horde" end
    if f == "Horde" then return "Alliance" end
end

-- Puts the Alliance/Horde crest on a texture. Returns false (and hides it) when the faction is unknown.
function MB:SetFactionIcon(tex, faction)
    if validFaction(faction) then
        tex:SetTexture("Interface\\TargetingFrame\\UI-PVP-" .. faction)
        tex:SetTexCoord(0.03, 0.62, 0.01, 0.61)
        tex:Show()
        return true
    end
    tex:Hide()
    return false
end

function MB:InBattleground()
    if not IsInInstance then return false end
    local inInstance, kind = IsInInstance()
    return inInstance and kind == "pvp" or false
end

-- The side you are on (inside a battleground, the side you fight for)
function MB:MyFaction()
    if self:InBattleground() and GetBattlefieldArenaFaction then
        local f = GetBattlefieldArenaFaction()
        if f == 0 then return "Horde" elseif f == 1 then return "Alliance" end
    end
    return validFaction(UnitFactionGroup and UnitFactionGroup("player"))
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

    -- Fill in class/level/faction from the recent list if we have it
    local r = self:FindRecent(key)
    if r then
        e.class = e.class or r.class
        e.level = e.level or r.level
        e.faction = e.faction or r.faction
    end
    if type(info) == "table" then
        e.class = info.class or e.class
        e.level = info.level or e.level
        e.faction = info.faction or e.faction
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

-- total, and a table status -> count
function MB:Counts()
    local total, by = 0, {}
    for _, e in pairs(self.db.players) do
        total = total + 1
        by[e.status] = (by[e.status] or 0) + 1
    end
    return total, by
end

-- Tells the windows that something changed
function MB:Changed()
    if ns.List and ns.List.Refresh then ns.List:Refresh() end
end

-- Reads class/level/faction from a unit
local function unitInfo(unit)
    local _, classFile = UnitClass(unit)
    local level = UnitLevel(unit)
    if level and level <= 0 then level = nil end
    local faction = validFaction(UnitFactionGroup and UnitFactionGroup(unit))
    return classFile, level, faction
end
MB.UnitInfo = unitInfo

function MB:FindRecent(key)
    for _, r in ipairs(self.db.recent) do
        if r.key == key then return r end
    end
end

function MB:AddRecent(key, name, realm, classFile, level, faction)
    local list = self.db.recent
    for i = #list, 1, -1 do
        if list[i].key == key then table.remove(list, i) end
    end
    table.insert(list, 1, {
        key = key, name = name, realm = realm, class = classFile, level = level, faction = faction,
        zone = GetRealZoneText and GetRealZoneText() or nil, time = time(),
    })
    while #list > MAX_RECENT do table.remove(list) end
end

---------------------------------------------------------------------------
-- Group scanning
---------------------------------------------------------------------------
MB.inGroup = {}   -- key -> true for whoever is already in the current group (no repeated alerts)

local function shouldAlert(self, e)
    local st = self.STATUS[e.status] or self.STATUS.neutral
    return self.db.settings[st.setting] and true or false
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

    -- In a battleground the raid is your team: the scoreboard scan handles alerts for both teams.
    -- Here we only refresh what we know about saved players, and keep the normal group state untouched.
    if self:InBattleground() then
        for _, unit in ipairs(units) do
            local e = self:GetByUnit(unit)
            if e then
                local classFile, level, faction = unitInfo(unit)
                e.class, e.level, e.faction = classFile or e.class, level or e.level, faction or e.faction
            end
        end
        return {}
    end

    local now = {}
    local found = {}
    local myKey = self:Normalize(self.charKey)
    local changed = false

    for _, unit in ipairs(units) do
        local key, name, realm = self:UnitKey(unit)
        if key and key ~= myKey and not now[key] then
            now[key] = true
            local classFile, level, faction = unitInfo(unit)
            local isNew = not self.inGroup[key] and not quiet
            if isNew then
                self:AddRecent(key, name, realm, classFile, level, faction)
                changed = true
            end
            local e = self.db.players[key]
            if e then
                e.class = classFile or e.class
                e.level = level or e.level
                e.faction = faction or e.faction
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
        self:SortEntries(found)
        self:Notify(L.ALERT_GROUP, found)
    end
    if changed then self:Changed() end
    return found
end

-- most important status first (abusive, avoid, revenge, cool, neutral), then by name
function MB:SortEntries(list)
    table.sort(list, function(a, b)
        local ra = (self.STATUS[a.status] or self.STATUS.neutral).rank
        local rb = (self.STATUS[b.status] or self.STATUS.neutral).rank
        if ra ~= rb then return ra < rb end
        return a.name < b.name
    end)
    return list
end

-- Shows the alert on screen, in chat and with a sound
function MB:Notify(header, entries, extraLine)
    self:NotifySections(header, { { entries = entries } }, extraLine)
end

-- sections: list of { header = "text" or nil, faction = "Alliance" | "Horde" | nil, entries = { ... } }
function MB:NotifySections(title, sections, extraLine)
    local all = {}
    for _, sec in ipairs(sections) do
        for _, e in ipairs(sec.entries) do
            all[#all + 1] = e
            local s = self.STATUS[e.status] or self.STATUS.neutral
            local note = (e.note and e.note ~= "") and e.note or L.NO_NOTE
            local prefix = sec.header and (title .. " " .. sec.header .. ":") or title
            self:Print(prefix, self:StatusColored("[" .. s.label .. "]", e.status),
                self:ClassColored(self:DisplayName(e), e.class) .. ":", note)
        end
    end
    if ns.Alert then ns.Alert:ShowSections(title, sections, extraLine) end
    if self.db.settings.sound and PlaySound then
        local kit = SOUNDKIT or {}
        local worst = self:WorstStatus(all)
        if self.STATUS[worst].warn then
            PlaySound(kit.RAID_WARNING or 8959, "Master")
        elseif worst == "revenge" and kit.PVP_THROUGH_QUEUE then
            PlaySound(kit.PVP_THROUGH_QUEUE, "Master") -- battle horn
        else
            PlaySound(kit.READY_CHECK or 8960, "Master")
        end
    end
end

---------------------------------------------------------------------------
-- Battlegrounds: who from your list is on your team and who is on the enemy team
---------------------------------------------------------------------------
MB.bgSeen = {}   -- key -> true for players already alerted in this battleground

local function factionFromIndex(f)
    if f == 0 then return "Horde" elseif f == 1 then return "Alliance" end
end

-- name, faction ("Alliance"/"Horde"), classToken of scoreboard row i
local function scoreRow(i)
    if C_PvP and C_PvP.GetScoreInfo then
        local info = C_PvP.GetScoreInfo(i)
        if info and info.name then
            return info.name, factionFromIndex(info.faction), info.classToken
        end
    end
    if GetBattlefieldScore then
        local r = { GetBattlefieldScore(i) }
        local classToken
        for j = 7, 11 do
            if type(r[j]) == "string" and RAID_CLASS_COLORS and RAID_CLASS_COLORS[r[j]] then
                classToken = r[j]
                break
            end
        end
        return r[1], factionFromIndex(r[6]), classToken
    end
end

function MB:RequestScores()
    if not self.bgActive then return end
    -- the scoreboard can be filtered to one side; show both unless the player is looking at it
    if SetBattlefieldScoreFaction and not (WorldStateScoreFrame and WorldStateScoreFrame:IsShown()) then
        SetBattlefieldScoreFaction(nil)
    end
    if RequestBattlefieldScoreData then RequestBattlefieldScoreData() end
end

-- Builds the "Your team" / "Enemy team" sections
function MB:TeamSections(mine, team, enemy)
    self:SortEntries(team)
    self:SortEntries(enemy)
    return {
        { header = L.YOUR_TEAM, faction = mine, entries = team },
        { header = L.ENEMY_TEAM, faction = self:OtherFaction(mine), entries = enemy },
    }
end

function MB:ScanBattleground(force)
    if not self.db then return end
    local mine = self:MyFaction()
    local myKey = self:Normalize(self.charKey)
    local zone = GetRealZoneText and GetRealZoneText() or nil
    local team, enemy = {}, {}
    local n = GetNumBattlefieldScores and GetNumBattlefieldScores() or 0

    for i = 1, n do
        local name, faction, classToken = scoreRow(i)
        local key = name and self:Normalize(name)
        if key and key ~= myKey then
            local e = self.db.players[key]
            if e then
                e.class = classToken or e.class
                e.faction = faction or e.faction
                local isNew = not self.bgSeen[key]
                if isNew then
                    e.met = (e.met or 0) + 1
                    e.lastSeen = time()
                    e.lastZone = zone or e.lastZone
                end
                if (isNew or force) and shouldAlert(self, e) then
                    if faction and mine and faction ~= mine then
                        enemy[#enemy + 1] = e
                    else
                        team[#team + 1] = e
                    end
                end
            end
            self.bgSeen[key] = true
        end
    end

    if #team + #enemy > 0 then
        self:NotifySections(zone or L.BATTLEGROUND, self:TeamSections(mine, team, enemy))
        self:Changed()
    end
    return team, enemy
end

-- Called when changing zones: starts or stops watching the scoreboard
function MB:UpdateBattlegroundState()
    local inBG = self:InBattleground()
    if inBG and not self.bgActive then
        self.bgActive = true
        self.bgSeen = {}
        self:RequestScores()
        if C_Timer.NewTicker then
            self.bgTicker = C_Timer.NewTicker(15, function() MB:RequestScores() end)
        end
    elseif not inBG and self.bgActive then
        self.bgActive = false
        self.bgSeen = {}
        if self.bgTicker then self.bgTicker:Cancel() end
        self.bgTicker = nil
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
    local day = 86400
    local samples = {
        { name = "Skreevix", realm = realm, status = "abusive", class = "ROGUE", level = 26,
          note = L.TEST_NOTE_ABUSIVE, met = 3, lastSeen = time() - day * 2 },
        { name = "Draknor", realm = realm, status = "bad", class = "WARRIOR", level = 23,
          note = L.TEST_NOTE_BAD, met = 2, lastSeen = time() - day * 3 },
        { name = "Vaelith", realm = realm, status = "revenge", class = "ROGUE", level = 27,
          note = L.TEST_NOTE_REVENGE, met = 4, lastSeen = time() - day },
        { name = "Liora", realm = realm, status = "good", class = "PRIEST", level = 24,
          note = L.TEST_NOTE_GOOD, met = 1, lastSeen = time() - day * 9, remindLevel = 25 },
        { name = "Bramwick", realm = realm, status = "neutral", class = "HUNTER", level = 22,
          note = L.TEST_NOTE_NEUTRAL, met = 1, lastSeen = time() - day },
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

-- Shows a sample battleground alert (your team / enemy team) using your current alert options
function MB:PreviewBattleground()
    local realm = self:GetMyRealm()
    local mine = self:MyFaction() or "Alliance"
    local other = self:OtherFaction(mine)
    local day = 86400
    local allies = {
        { name = "Liora", realm = realm, status = "good", class = "PRIEST", level = 24, faction = mine,
          note = L.TEST_NOTE_GOOD, met = 1, lastSeen = time() - day * 9 },
        { name = "Torvald", realm = realm, status = "good", class = "PALADIN", level = 25, faction = mine,
          note = L.TEST_NOTE_SAVED, met = 2, lastSeen = time() - day * 4 },
        { name = "Fenwick", realm = realm, status = "bad", class = "HUNTER", level = 25, faction = mine,
          note = L.TEST_NOTE_BG_BAD, met = 2, lastSeen = time() - day * 5 },
    }
    local enemies = {
        { name = "Vaelith", realm = realm, status = "revenge", class = "ROGUE", level = 27, faction = other,
          note = L.TEST_NOTE_REVENGE, met = 4, lastSeen = time() - day },
        { name = "Skreevix", realm = realm, status = "abusive", class = "ROGUE", level = 26, faction = other,
          note = L.TEST_NOTE_ABUSIVE, met = 3, lastSeen = time() - day * 2 },
        { name = "Ashgar", realm = realm, status = "good", class = "SHAMAN", level = 25, faction = other,
          note = L.TEST_NOTE_ENEMY_GOOD, met = 3, lastSeen = time() - day * 2 },
    }
    local team, enemy = {}, {}
    for _, e in ipairs(allies) do if shouldAlert(self, e) then team[#team + 1] = e end end
    for _, e in ipairs(enemies) do if shouldAlert(self, e) then enemy[#enemy + 1] = e end end
    if #team + #enemy == 0 then
        self:Print(L.PREVIEW_NONE)
        return
    end
    self:NotifySections(L.BATTLEGROUND .. " " .. L.PREVIEW_TAG, self:TeamSections(mine, team, enemy))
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
    elseif cmd == "revenge" or cmd == "rev" then
        self:QuickSave("revenge", rest)
    elseif cmd == "abusive" or cmd == "rat" then
        self:QuickSave("abusive", rest)
    elseif cmd == "del" or cmd == "delete" or cmd == "remove" then
        local key = self:Normalize(rest ~= "" and rest or (self:TargetName() or ""))
        if not (key and self:Delete(key)) then
            self:Print(string.format(L.NOT_FOUND, rest))
        end
    elseif cmd == "check" then
        if self:InBattleground() then self:ScanBattleground(true) else self:ScanGroup(true) end
    elseif cmd == "test" or cmd == "preview" then
        if rest:lower() == "bg" then self:PreviewBattleground() else self:Preview() end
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
ev:RegisterEvent("PLAYER_ENTERING_WORLD")
ev:RegisterEvent("ZONE_CHANGED_NEW_AREA")
ev:RegisterEvent("UPDATE_BATTLEFIELD_SCORE")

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

local bgScanPending = false
local function scheduleBattlegroundScan()
    if bgScanPending then return end
    bgScanPending = true
    C_Timer.After(1, function()
        bgScanPending = false
        if MB.bgActive then MB:ScanBattleground() end
    end)
end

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
    elseif event == "PLAYER_ENTERING_WORLD" or event == "ZONE_CHANGED_NEW_AREA" then
        if MB.db then MB:UpdateBattlegroundState() end
    elseif event == "UPDATE_BATTLEFIELD_SCORE" then
        if MB.bgActive then scheduleBattlegroundScan() end
    elseif event == "CHAT_MSG_WHISPER" then
        local _, sender = ...
        MB:OnWhisper(sender)
    end
end)
