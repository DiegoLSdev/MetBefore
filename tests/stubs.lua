-- Minimal WoW API stubs for testing outside the game
local Obj = {}
local function new(kind)
  local o = { _kind = kind, _scripts = {}, _shown = kind ~= "Frame_hidden", _text = "" }
  return setmetatable(o, Obj)
end
Obj.__index = function(t, k)
  local m = rawget(Obj, "_m")[k]
  if m then return m end
  if type(k) == "string" and k:match("^%u") then return function() end end
  return nil
end
Obj._m = {
  SetText = function(s, v) s._text = v or "" end,
  GetText = function(s) return s._text end,
  Insert = function(s, v) s._text = s._text .. v end,
  Show = function(s) s._shown = true; if s._scripts.OnShow then s._scripts.OnShow(s) end end,
  Hide = function(s) s._shown = false end,
  SetShown = function(s, v) if v then s:Show() else s:Hide() end end,
  IsShown = function(s) return s._shown end,
  SetChecked = function(s, v) s._checked = v end,
  GetChecked = function(s) return s._checked end,
  SetScript = function(s, n, f) s._scripts[n] = f end,
  GetScript = function(s, n) return s._scripts[n] end,
  HookScript = function(s, n, f) s._scripts[n] = f end,
  HasScript = function() return true end,
  GetStringHeight = function() return 14 end,
  GetStringWidth = function() return 70 end,
  GetWidth = function() return 480 end,
  GetPoint = function() return "TOP", nil, "TOP", 0, -140 end,
  CreateFontString = function() return new("FontString") end,
  CreateTexture = function() return new("Texture") end,
  RegisterEvent = function(s, e) s._events = s._events or {}; s._events[e] = true end,
  StartMoving = function() end, StopMovingOrSizing = function() end,
}
_G.CreateFrame = function(kind, name, parent, template)
  local f = new(kind); f._shown = true
  if name then _G[name] = f end
  return f
end
UIParent = new("Frame"); GameTooltip = new("GameTooltip"); DEFAULT_CHAT_FRAME = { AddMessage = function(_, m) print("[chat] " .. m:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end }
UISpecialFrames = {}; tinsert = table.insert; ChatFontNormal = {}
BackdropTemplateMixin = {}
strjoin = function(sep, ...) return table.concat({ ... }, sep) end
tostringall = function(...) local t = { ... }; for i = 1, select("#", ...) do t[i] = tostring(t[i]) end; return unpack(t, 1, select("#", ...)) end
GetLocale = function() return "enUS" end
GetNormalizedRealmName = function() return "Forever" end
GetRealmName = function() return "Forever" end
UNKNOWNOBJECT = "Unknown"
RAID_CLASS_COLORS = { WARRIOR = { r = .78, g = .61, b = .43, colorStr = "ffc79c6e" }, MAGE = { r = .41, g = .8, b = .94, colorStr = "ff69ccf0" }, PRIEST = { r = 1, g = 1, b = 1, colorStr = "ffffffff" } }
LOCALIZED_CLASS_NAMES_MALE = { WARRIOR = "Warrior", MAGE = "Mage", PRIEST = "Priest" }
SOUNDKIT = { RAID_WARNING = 8959, READY_CHECK = 8960 }
SOUNDS = {}
PlaySound = function(id) SOUNDS[#SOUNDS + 1] = id end
NOW = 1763780000
time = function() return NOW end
TIMERS = {}
C_Timer = { After = function(d, f) TIMERS[#TIMERS + 1] = f end }
function RUN_TIMERS() local t = TIMERS; TIMERS = {}; for _, f in ipairs(t) do f() end end
IsShiftKeyDown = function() return false end
GetRealZoneText = function() return ZONE or "Blackrock Depths" end
-- Simulated units
UNITS = { player = { name = "Diego", level = 20, class = "PRIEST" } }
UnitExists = function(u) return UNITS[u] ~= nil end
UnitIsPlayer = function(u) return UNITS[u] ~= nil end
UnitName = function(u) local x = UNITS[u]; if x then return x.name, x.realm end end
UnitLevel = function(u) local x = UNITS[u]; return x and x.level or 0 end
UnitClass = function(u) local x = UNITS[u]; if x then return x.class, x.class end end
IsInRaid = function() return false end
GetNumSubgroupMembers = function() local n = 0; for i = 1, 4 do if UNITS["party" .. i] then n = i end end; return n end
IsInGroup = function() return GetNumSubgroupMembers() > 0 end
GetNumGroupMembers = function() return GetNumSubgroupMembers() + 1 end
-- Modern menu API
MENU_HOOKS = {}
Menu = { ModifyMenu = function(tag, f) MENU_HOOKS[tag] = f end }
TooltipDataProcessor = { AddTooltipPostCall = function(_, f) TOOLTIP_HOOK = f end }
Enum = { TooltipDataType = { Unit = 2 } }
SlashCmdList = {}
date = os.date
-- Factions and battlegrounds
INSTANCE = nil
IsInInstance = function() if INSTANCE then return true, INSTANCE end return false, "none" end
UnitFactionGroup = function(u) local x = UNITS[u]; if x then return x.faction or "Alliance" end end
GetBattlefieldArenaFaction = function() return 1 end -- Alliance
SCORES = {}
GetNumBattlefieldScores = function() return #SCORES end
-- classic order: name, kb, hk, deaths, honor, faction, rank, race, class, classToken
GetBattlefieldScore = function(i) local s = SCORES[i]; return s.name, 0, 0, 0, 0, s.faction, 0, "Human", "x", s.class end
REQUESTS = 0
RequestBattlefieldScoreData = function() REQUESTS = REQUESTS + 1 end
SetBattlefieldScoreFaction = function() end
C_Timer.NewTicker = function(d, f) return { Cancel = function(t) t.cancelled = true end } end
