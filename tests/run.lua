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
local function check(c, msg) if not c then error("FALLO: " .. msg, 2) end print("OK  " .. msg) end

fire("ADDON_LOADED", "MetBefore")
fire("PLAYER_LOGIN"); RUN_TIMERS()
check(MetBeforeDB and MetBeforeDB.players, "DB creada")

-- Normalización
check(MB:Normalize("fulanito") == "fulanito-forever", "nombre corto -> clave con reino")
check(select(2, MB:Normalize("fulanito")) == "Fulanito", "mayúscula inicial")
check(MB:Normalize("Fulanito-Otro Reino") == "fulanito-otroreino", "reino con espacio")
check(MB:Normalize("dos palabras") == nil, "nombre con espacio no vale")
check(MB:Normalize("Ñandú") ~= nil, "nombre con tilde vale")
check(MB:ParseLevel("Al nivel 25 nos juntamos") == 25, "lee 'nivel 25'")
check(MB:ParseLevel("lvl30 strat") == 30, "lee 'lvl30'")
check(MB:ParseLevel("tanque bueno") == nil, "sin nivel")

-- Comandos rápidos
SlashCmdList.METBEFORE("+ Jainita Al nivel 25 nos juntamos otra vez")
local j = MB:GetByName("jainita")
check(j and j.status == "good" and j.remindLevel == 25, "/mb + guarda guay con recordatorio 25")
SlashCmdList.METBEFORE("- Thrallito falta al respeto a los principiantes")
check(MB:GetByName("Thrallito").status == "bad", "/mb - guarda no volver")

-- Grupo: entra Thrallito y alguien desconocido
UNITS.party1 = { name = "Thrallito", level = 21, class = "WARRIOR" }
UNITS.party2 = { name = "Random", level = 20, class = "MAGE" }
SOUNDS = {}
fire("GROUP_ROSTER_UPDATE"); fire("GROUP_ROSTER_UPDATE"); RUN_TIMERS()
check(#SOUNDS == 1 and SOUNDS[1] == 8959, "aviso con sonido de alerta (una sola vez por ráfaga)")
check(MB:GetByName("Thrallito").met == 1 and MB:GetByName("Thrallito").class == "WARRIOR", "cuenta encuentro y guarda clase")
check(#MetBeforeDB.recent == 2, "recientes guardados")
check(MetBeforeAlert and MetBeforeAlert:IsShown(), "ventana de aviso visible")

-- Otro update con la misma gente: no repite
SOUNDS = {}
fire("GROUP_ROSTER_UPDATE"); RUN_TIMERS()
check(#SOUNDS == 0, "no repite aviso con la misma gente")

-- Entra Jainita
UNITS.party3 = { name = "Jainita", level = 24, class = "MAGE" }
fire("GROUP_ROSTER_UPDATE"); RUN_TIMERS()
check(#SOUNDS == 1 and SOUNDS[1] == 8960, "aviso guay con sonido suave")

-- Salir del grupo y volver
UNITS.party1, UNITS.party2, UNITS.party3 = nil, nil, nil
fire("GROUP_ROSTER_UPDATE"); RUN_TIMERS()
UNITS.party1 = { name = "Thrallito", level = 22, class = "WARRIOR" }
SOUNDS = {}
fire("GROUP_ROSTER_UPDATE"); RUN_TIMERS()
check(#SOUNDS == 1 and MB:GetByName("Thrallito").met == 2, "vuelve a avisar en un grupo nuevo")

-- /reload estando en grupo: no avisa
MB.inGroup = {}; MB.ready = false; SOUNDS = {}
fire("PLAYER_LOGIN"); fire("GROUP_ROSTER_UPDATE"); RUN_TIMERS()
check(#SOUNDS == 0, "tras /reload no repite aviso")

-- Recordatorio de nivel
SOUNDS = {}
UNITS.player.level = 25
fire("PLAYER_LEVEL_UP", 25); RUN_TIMERS()
check(#SOUNDS == 1, "recordatorio al llegar a nivel 25")
fire("PLAYER_LEVEL_UP", 26); RUN_TIMERS()
check(#SOUNDS == 1, "el recordatorio no se repite")

-- Susurro
SOUNDS = {}
fire("CHAT_MSG_WHISPER", "hola", "Thrallito-Forever")
fire("CHAT_MSG_WHISPER", "hola", "Thrallito-Forever")
check(#SOUNDS == 1, "aviso por susurro, una vez por sesión")

-- Tooltip
UNITS.mouseover = UNITS.party1
local tt = setmetatable({ lines = {}, GetUnit = function() return "Thrallito", "mouseover" end,
  AddLine = function(s, l) s.lines[#s.lines + 1] = l end, Show = function() end, IsShown = function() return true end }, {})
GameTooltip = tt
TOOLTIP_HOOK(tt)
check(#tt.lines >= 2 and tt.lines[2]:find("principiantes"), "nota en el tooltip")

-- Menú de clic derecho
local items = {}
local root = { CreateDivider = function() end, CreateTitle = function(_, t) items[#items + 1] = t end,
  CreateButton = function(_, t, f) items[#items + 1] = t; items.fn = items.fn or f end }
MENU_HOOKS.MENU_UNIT_PARTY(nil, root, { unit = "party1" })
check(#items == 2, "menú: editar nota para quien ya está apuntado")
items = {}
MENU_HOOKS.MENU_UNIT_PLAYER(nil, root, { name = "Nuevo", server = nil })
check(#items == 4, "menú: añadir / guay / no volver para alguien nuevo")
items.fn()
check(MetBeforeEditor:IsShown() and MetBeforeEditor.nameBox:GetText() == "Nuevo", "el menú abre el editor con el nombre")
items = {}
MENU_HOOKS.MENU_UNIT_PLAYER(nil, root, { unit = "player" })
check(#items == 0, "menú: nada sobre uno mismo")

-- Editor: guardar con nota que incluye nivel
local ed = MetBeforeEditor
ed.noteBox:SetText("Buen heal, repetir a nivel 30")
ed.noteBox._scripts.OnTextChanged(ed.noteBox, true)
check(ed.levelBox:GetText() == "30", "el editor rellena el nivel desde la nota")
ed.statusButtons.good._scripts.OnClick()
ed.noteBox._scripts.OnEnterPressed(ed.noteBox)
local n = MB:GetByName("Nuevo")
check(n and n.status == "good" and n.remindLevel == 30 and not ed:IsShown(), "el editor guarda y se cierra")

-- Editor: renombrar
MB:OpenEditor("Nuevo")
ed.nameBox:SetText("Nuevito")
ed.levelBox:SetText("")
ed.levelBox._scripts.OnEnterPressed()
check(MB:GetByName("Nuevo") == nil and MB:GetByName("Nuevito"), "renombrar mueve la entrada")

-- Lista
SlashCmdList.METBEFORE("")
check(MetBeforeList:IsShown(), "/mb abre la lista")
local L = MetBeforeList
local shown = 0; for _, r in ipairs(L.rows) do if r:IsShown() then shown = shown + 1 end end
check(shown == 3, "la lista muestra 3 personas")
L.filters.bad._scripts.OnClick(); shown = 0; for _, r in ipairs(L.rows) do if r:IsShown() then shown = shown + 1 end end
check(shown == 1, "filtro no volver")
L.filters.all._scripts.OnClick()
L.search:SetText("principi"); L.search._scripts.OnTextChanged(L.search)
shown = 0; for _, r in ipairs(L.rows) do if r:IsShown() then shown = shown + 1 end end
check(shown == 1, "buscar en las notas")
L.search:SetText(""); L.search._scripts.OnTextChanged(L.search)
L.tabs.recent._scripts.OnClick()
shown = 0; for _, r in ipairs(L.rows) do if r:IsShown() then shown = shown + 1 end end
check(shown == 3, "pestaña recientes (Thrallito, Random, Jainita)")
L.checks[1]._checked = false; L.checks[1]._scripts.OnClick(L.checks[1])
check(MetBeforeDB.settings.sound == false, "casilla de sonido guarda la opción")

-- Borrar
SlashCmdList.METBEFORE("del Nuevito")
check(MB:GetByName("Nuevito") == nil, "/mb del borra")
SlashCmdList.METBEFORE("test")
SlashCmdList.METBEFORE("help")
SlashCmdList.METBEFORE("jainita")
print("\nTODO OK")
