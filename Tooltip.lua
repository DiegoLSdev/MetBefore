-- MetBefore - muestra tu nota en el tooltip al pasar el ratón por encima de un jugador
local ADDON, ns = ...
local L = ns.L
local MB = ns.MB

local function addLines(tooltip)
    if not MB.db or not MB.db.settings.tooltip then return end
    if not tooltip or not tooltip.GetUnit then return end
    local _, unit = tooltip:GetUnit()
    if not unit then
        -- algunos marcos no pasan la unidad; probamos con el ratón
        if UnitExists("mouseover") then unit = "mouseover" else return end
    end
    local e = MB:GetByUnit(unit)
    if not e then return end
    -- evita duplicar la línea si el tooltip se refresca
    if tooltip.metBeforeKey == e and tooltip:IsShown() and tooltip.metBeforeDone then return end

    local s = MB.STATUS[e.status] or MB.STATUS.neutral
    tooltip:AddLine("|TInterface\\Icons\\INV_Misc_Book_09:14:14:0:0|t MetBefore: " .. MB:StatusColored(s.label, e.status))
    if e.note and e.note ~= "" then
        tooltip:AddLine(e.note, 1, 1, 1, true)
    end
    if (e.met or 0) > 0 then
        tooltip:AddLine(e.met == 1 and L.MET_ONCE or string.format(L.MET_TIMES, e.met), 0.6, 0.6, 0.6)
    end
    tooltip.metBeforeKey = e
    tooltip.metBeforeDone = true
    tooltip:Show()
end

local function onCleared(tooltip)
    tooltip.metBeforeKey = nil
    tooltip.metBeforeDone = nil
end

if TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall and Enum and Enum.TooltipDataType then
    TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Unit, function(tooltip)
        if tooltip == GameTooltip then addLines(tooltip) end
    end)
elseif GameTooltip:HasScript("OnTooltipSetUnit") then
    GameTooltip:HookScript("OnTooltipSetUnit", addLines)
end
GameTooltip:HookScript("OnTooltipCleared", onCleared)
