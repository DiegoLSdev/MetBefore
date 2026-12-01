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
check(#items == 4, "menu: add / cool / avoid for a new player")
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
check(previewNames() == "Thrallito,Jainita", "preview shows avoid + cool by default")
toggle("alertBad", false)
check(previewNames() == "Jainita", "preview without avoid alerts")
toggle("alertNeutral", true)
check(previewNames() == "Jainita,Anduinito", "preview with neutral alerts")
toggle("alertGood", false); toggle("alertNeutral", false)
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
toggle("alertGood", true); toggle("alertBad", true)

toggle("sound", false)
check(MetBeforeDB.settings.sound == false, "sound checkbox saves the setting")

-- Delete
SlashCmdList.METBEFORE("del Newbro")
check(MB:GetByName("Newbro") == nil, "/mb del deletes")
SlashCmdList.METBEFORE("test")
SlashCmdList.METBEFORE("help")
SlashCmdList.METBEFORE("jainita")
print("\nALL OK")
