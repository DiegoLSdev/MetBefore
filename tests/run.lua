dofile((arg[0]:match("^(.*)/") or ".") .. "/stubs.lua")
local ns = {}
local dir = arg[1] or "."
for line in io.lines(dir .. "/MetBefore.toc") do
  if line:match("%.lua$") then
    local chunk = assert(loadfile(dir .. "/" .. line))
    chunk("MetBefore", ns)
  end
end
local MB = ns.MB
local ev = MB.eventFrame
local function fire(e, ...) ev._scripts.OnEvent(ev, e, ...) end
local function check(c, msg) if not c then error("FAIL: " .. msg, 2) end print("OK  " .. msg) end

fire("ADDON_LOADED", "MetBefore")
fire("PLAYER_LOGIN"); RUN_TIMERS()
check(MetBeforeDB and MetBeforeDB.players, "DB created")

-- Name normalization
check(MB:Normalize("fulanito") == "fulanito-forever", "short name -> key with realm")
check(select(2, MB:Normalize("fulanito")) == "Fulanito", "first letter uppercased")
check(MB:Normalize("Fulanito-Otro Reino") == "fulanito-otroreino", "realm with a space")
check(MB:Normalize("dos palabras") == nil, "name with a space is rejected")
check(MB:Normalize("Ñandú") ~= nil, "accented name is accepted")
check(MB:ParseLevel("Al nivel 25 nos juntamos") == 25, "reads 'nivel 25'")
check(MB:ParseLevel("lvl30 strat") == 30, "reads 'lvl30'")
check(MB:ParseLevel("tanque bueno") == nil, "no level")

-- Quick commands
SlashCmdList.METBEFORE("+ Jainita Meet again at level 25")
local j = MB:GetByName("jainita")
check(j and j.status == "good" and j.remindLevel == 25, "/mb + saves cool with level 25 reminder")
SlashCmdList.METBEFORE("- Thrallito rude to new players")
check(MB:GetByName("Thrallito").status == "bad", "/mb - saves avoid")

-- Group: Thrallito and a stranger join
UNITS.party1 = { name = "Thrallito", level = 21, class = "WARRIOR" }
UNITS.party2 = { name = "Random", level = 20, class = "MAGE" }
SOUNDS = {}
fire("GROUP_ROSTER_UPDATE"); fire("GROUP_ROSTER_UPDATE"); RUN_TIMERS()
check(#SOUNDS == 1 and SOUNDS[1] == 8959, "alert with warning sound (once per burst)")
check(MB:GetByName("Thrallito").met == 1 and MB:GetByName("Thrallito").class == "WARRIOR", "counts the encounter and stores class")
check(#MetBeforeDB.recent == 2, "recent players stored")
check(MetBeforeAlert and MetBeforeAlert:IsShown(), "alert frame visible")

-- Another update with the same people: no repeat
SOUNDS = {}
fire("GROUP_ROSTER_UPDATE"); RUN_TIMERS()
check(#SOUNDS == 0, "no repeat alert for the same people")

-- Jainita joins
UNITS.party3 = { name = "Jainita", level = 24, class = "MAGE" }
fire("GROUP_ROSTER_UPDATE"); RUN_TIMERS()
check(#SOUNDS == 1 and SOUNDS[1] == 8960, "cool alert with soft sound")

-- Leave the group and regroup
UNITS.party1, UNITS.party2, UNITS.party3 = nil, nil, nil
fire("GROUP_ROSTER_UPDATE"); RUN_TIMERS()
UNITS.party1 = { name = "Thrallito", level = 22, class = "WARRIOR" }
SOUNDS = {}
fire("GROUP_ROSTER_UPDATE"); RUN_TIMERS()
check(#SOUNDS == 1 and MB:GetByName("Thrallito").met == 2, "alerts again in a new group")

-- /reload while grouped: no alert
MB.inGroup = {}; MB.ready = false; SOUNDS = {}
fire("PLAYER_LOGIN"); fire("GROUP_ROSTER_UPDATE"); RUN_TIMERS()
check(#SOUNDS == 0, "no repeat alert after /reload")

-- Level reminder
SOUNDS = {}
UNITS.player.level = 25
fire("PLAYER_LEVEL_UP", 25); RUN_TIMERS()
check(#SOUNDS == 1, "reminder when reaching level 25")
fire("PLAYER_LEVEL_UP", 26); RUN_TIMERS()
check(#SOUNDS == 1, "reminder does not repeat")

-- Whisper
SOUNDS = {}
fire("CHAT_MSG_WHISPER", "hola", "Thrallito-Forever")
fire("CHAT_MSG_WHISPER", "hola", "Thrallito-Forever")
check(#SOUNDS == 1, "whisper alert, once per session")

-- Tooltip
UNITS.mouseover = UNITS.party1
local tt = setmetatable({ lines = {}, GetUnit = function() return "Thrallito", "mouseover" end,
  AddLine = function(s, l) s.lines[#s.lines + 1] = l end, Show = function() end, IsShown = function() return true end }, {})
GameTooltip = tt
TOOLTIP_HOOK(tt)
check(#tt.lines >= 2 and tt.lines[2]:find("new players"), "note in tooltip")

-- Right-click menu
local items = {}
local root = { CreateDivider = function() end, CreateTitle = function(_, t) items[#items + 1] = t end,
  CreateButton = function(_, t, f) items[#items + 1] = t; items.fn = items.fn or f end }
MENU_HOOKS.MENU_UNIT_PARTY(nil, root, { unit = "party1" })
check(#items == 2, "menu: edit note for a saved player")
items = {}
MENU_HOOKS.MENU_UNIT_PLAYER(nil, root, { name = "Newbie", server = nil })
check(#items == 6, "menu: add + cool / avoid / revenge / abusive for a new player")
items.fn()
check(MetBeforeEditor:IsShown() and MetBeforeEditor.nameBox:GetText() == "Newbie", "menu opens the editor with the name")
items = {}
MENU_HOOKS.MENU_UNIT_PLAYER(nil, root, { unit = "player" })
check(#items == 0, "menu: nothing on yourself")

-- Editor: save a note that mentions a level
local ed = MetBeforeEditor
ed.noteBox:SetText("Great healer, group again at level 30")
ed.noteBox._scripts.OnTextChanged(ed.noteBox, true)
check(ed.levelBox:GetText() == "30", "editor fills the level from the note")
ed.statusButtons.good._scripts.OnClick()
ed.noteBox._scripts.OnEnterPressed(ed.noteBox)
local n = MB:GetByName("Newbie")
check(n and n.status == "good" and n.remindLevel == 30 and not ed:IsShown(), "editor saves and closes")

-- Editor: rename
MB:OpenEditor("Newbie")
ed.nameBox:SetText("Newbro")
ed.levelBox:SetText("")
ed.levelBox._scripts.OnEnterPressed()
check(MB:GetByName("Newbie") == nil and MB:GetByName("Newbro"), "rename moves the entry")

-- List
SlashCmdList.METBEFORE("")
check(MetBeforeList:IsShown(), "/mb opens the list")
local L = MetBeforeList
local shown = 0; for _, r in ipairs(L.rows) do if r:IsShown() then shown = shown + 1 end end
check(shown == 3, "list shows 3 players")
L.filters.bad._scripts.OnClick(); shown = 0; for _, r in ipairs(L.rows) do if r:IsShown() then shown = shown + 1 end end
check(shown == 1, "avoid filter")
L.filters.all._scripts.OnClick()
L.search:SetText("new pla"); L.search._scripts.OnTextChanged(L.search)
shown = 0; for _, r in ipairs(L.rows) do if r:IsShown() then shown = shown + 1 end end
check(shown == 1, "search inside notes")
L.search:SetText(""); L.search._scripts.OnTextChanged(L.search)
L.tabs.recent._scripts.OnClick()
shown = 0; for _, r in ipairs(L.rows) do if r:IsShown() then shown = shown + 1 end end
check(shown == 3, "recent tab (Thrallito, Random, Jainita)")
local function checkbox(key) for _, cb in ipairs(L.checks) do if cb.settingKey == key then return cb end end end
local function toggle(key, v) local cb = checkbox(key); cb._checked = v; cb._scripts.OnClick(cb) end
check(L.preview ~= nil, "options have a preview button")

-- Preview follows the alert options
local Alert = MetBeforeAlert
local function previewNames()
  L.preview._scripts.OnClick()
  local names = {}
  for _, r in ipairs(Alert.rows) do if r:IsShown() then names[#names + 1] = r.name:GetText():gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "") end end
  return table.concat(names, ",")
end
Alert:Hide()
check(previewNames() == "Skreevix,Draknor,Vaelith,Liora", "preview shows abusive, avoid, revenge, cool by default (in that order)")
toggle("alertBad", false)
check(previewNames() == "Skreevix,Vaelith,Liora", "preview without avoid alerts")
toggle("alertNeutral", true)
check(previewNames() == "Skreevix,Vaelith,Liora,Bramwick", "preview with neutral alerts")
toggle("alertGood", false); toggle("alertNeutral", false); toggle("alertRevenge", false); toggle("alertAbusive", false)
Alert:Hide()
previewNames()
check(not Alert:IsShown(), "preview with every alert off shows nothing")

-- Group alerts respect the toggles
UNITS.party1, UNITS.party2, UNITS.party3 = nil, nil, nil
fire("GROUP_ROSTER_UPDATE"); RUN_TIMERS()
UNITS.party1 = { name = "Thrallito", level = 22, class = "WARRIOR" }
SOUNDS = {}
fire("GROUP_ROSTER_UPDATE"); RUN_TIMERS()
check(#SOUNDS == 0, "no group alert when avoid alerts are off")
toggle("alertGood", true); toggle("alertBad", true); toggle("alertRevenge", true); toggle("alertAbusive", true)

toggle("sound", false)
check(MetBeforeDB.settings.sound == false, "sound checkbox saves the setting")

-- Factions: group scan stores the faction
check(MB:GetByName("Thrallito").faction == "Alliance", "group scan stores faction")

-- Battleground: split your team and the enemy team
local function alertText()
  local t = {}
  for _, h in pairs(Alert.headers or {}) do if h:IsShown() then t[#t + 1] = "#" .. h.text:GetText() end end
  table.sort(t)
  for _, r in ipairs(Alert.rows) do if r:IsShown() then t[#t + 1] = (r.name:GetText():gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end end
  return table.concat(t, ",")
end
MB:Save("Hordito", "bad", "ganks lowbies")
MB:Save("Orcito", "good", "fair fight")
UNITS.party1 = nil
fire("GROUP_ROSTER_UPDATE"); RUN_TIMERS()
INSTANCE = "pvp"; ZONE = "Warsong Gulch"
fire("PLAYER_ENTERING_WORLD")
check(MB.bgActive and REQUESTS >= 1, "entering a battleground starts watching the scoreboard")
SCORES = {
  { name = "Diego", faction = 1, class = "PRIEST" },
  { name = "Jainita", faction = 1, class = "MAGE" },
  { name = "Hordito-OtherRealm", faction = 0, class = "WARRIOR" },
  { name = "Orcito", faction = 0, class = "WARRIOR" },
  { name = "Stranger", faction = 0, class = "MAGE" },
}
MB:Save("Hordito-OtherRealm", "bad", "ganks lowbies")
Alert:Hide()
fire("UPDATE_BATTLEFIELD_SCORE"); fire("UPDATE_BATTLEFIELD_SCORE"); RUN_TIMERS()
local txt = alertText()
check(Alert:IsShown() and txt:find("#Enemy team") and txt:find("#Your team"), "BG alert has Your team and Enemy team sections")
check(txt:find("Jainita") and txt:find("Hordito%-OtherRealm") and txt:find("Orcito"), "BG alert lists players from both teams")
local tm, en = {}, {}
check(MB:GetByName("Hordito-OtherRealm").faction == "Horde" and MB:GetByName("Jainita").faction == "Alliance", "BG stores factions")
Alert:Hide()
fire("UPDATE_BATTLEFIELD_SCORE"); RUN_TIMERS()
check(not Alert:IsShown(), "BG does not repeat alerts for the same players")
SCORES[#SCORES + 1] = { name = "Thrallito", faction = 0, class = "WARRIOR" }
fire("UPDATE_BATTLEFIELD_SCORE"); RUN_TIMERS()
check(Alert:IsShown() and alertText() == "#Enemy team,Thrallito", "late joiner in the enemy team alerts alone")
Alert:Hide()
UNITS.raid1 = { name = "Jainita", level = 25, class = "MAGE" }
IsInRaid = function() return true end
fire("GROUP_ROSTER_UPDATE"); RUN_TIMERS()
check(not Alert:IsShown(), "BG raid roster does not double alert")
IsInRaid = function() return false end; UNITS.raid1 = nil
INSTANCE = nil; ZONE = nil
fire("ZONE_CHANGED_NEW_AREA")
check(not MB.bgActive, "leaving the battleground stops watching")

-- BG preview follows the options
Alert:Hide()
L.previewBG._scripts.OnClick()
check(alertText() == "#Enemy team,#Your team,Fenwick,Liora,Torvald,Skreevix,Vaelith,Ashgar", "BG preview: both teams, most important first")
toggle("alertGood", false)
L.previewBG._scripts.OnClick()
check(alertText() == "#Enemy team,#Your team,Fenwick,Skreevix,Vaelith", "BG preview without cool alerts")
toggle("alertGood", true)

-- Faction filter in the list
L.tabs.people._scripts.OnClick()
L.factionBtn._scripts.OnClick()  -- Alliance
local function visible() local n = 0; for _, r in ipairs(L.rows) do if r:IsShown() then n = n + 1 end end return n end
local alliance = visible()
L.factionBtn._scripts.OnClick()  -- Horde
local horde = visible()
L.factionBtn._scripts.OnClick()  -- both
check(alliance == 1 and horde == 3 and visible() == 6, "faction filter (1 Alliance, 3 Horde, 6 total)")

-- Editor faction picker
MB:OpenEditor("Newbro")
check(MetBeforeEditor.faction == nil, "editor: unknown faction for a never-seen player")
MetBeforeEditor.factionButtons.Horde._scripts.OnClick()
MetBeforeEditor.levelBox._scripts.OnEnterPressed()
check(MB:GetByName("Newbro").faction == "Horde", "editor saves the chosen faction")

-- New statuses: revenge and abusive
SlashCmdList.METBEFORE("revenge Gankzor ganked me at the flight master")
SlashCmdList.METBEFORE("rat Ratface camps lowbies")
check(MB:GetByName("Gankzor").status == "revenge" and MB:GetByName("Ratface").status == "abusive", "/mb revenge and /mb rat")
local by = select(2, MB:Counts())
check(by.revenge == 1 and by.abusive == 1, "counts per status")
check(MB:WorstStatus({ MB:GetByName("Gankzor"), MB:GetByName("Ratface"), MB:GetByName("Jainita") }) == "abusive", "abusive is the most important status")
check(MB.STATUS.abusive.icon:find("Media\\Abusive") and MB.STATUS.revenge.icon:find("Ability_Warrior_Revenge"), "status icons: rat and Revenge")
L.filters.abusive._scripts.OnClick(); shown = 0; for _, r in ipairs(L.rows) do if r:IsShown() then shown = shown + 1 end end
check(shown == 1, "abusive filter")
L.filters.all._scripts.OnClick()
MB:OpenEditor("Gankzor")
check(MetBeforeEditor.status == "revenge", "editor opens with revenge selected")
MetBeforeEditor.statusButtons.abusive._scripts.OnClick()
MetBeforeEditor.levelBox._scripts.OnEnterPressed()
check(MB:GetByName("Gankzor").status == "abusive", "editor saves abusive")
SOUNDS = {}; MetBeforeDB.settings.sound = true
UNITS.party1 = { name = "Gankzor", level = 30, class = "ROGUE" }
fire("GROUP_ROSTER_UPDATE"); RUN_TIMERS()
check(SOUNDS[1] == 8959, "abusive plays the raid warning")
UNITS.party1 = nil; fire("GROUP_ROSTER_UPDATE"); RUN_TIMERS()

-- Delete
SlashCmdList.METBEFORE("del Newbro")
check(MB:GetByName("Newbro") == nil, "/mb del deletes")
SlashCmdList.METBEFORE("test")
SlashCmdList.METBEFORE("help")
SlashCmdList.METBEFORE("jainita")
print("\nALL OK")
