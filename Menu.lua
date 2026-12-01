-- MetBefore - entry in the player right-click menu
local ADDON, ns = ...
local L = ns.L
local MB = ns.MB

local MENUS = {
    "MENU_UNIT_PLAYER", "MENU_UNIT_PARTY", "MENU_UNIT_RAID_PLAYER", "MENU_UNIT_RAID",
    "MENU_UNIT_FRIEND", "MENU_UNIT_FRIEND_OFFLINE", "MENU_UNIT_ENEMY_PLAYER",
    "MENU_UNIT_TARGET", "MENU_UNIT_FOCUS", "MENU_UNIT_CHAT_ROSTER",
    "MENU_UNIT_GUILD", "MENU_UNIT_GUILD_OFFLINE",
    "MENU_UNIT_COMMUNITIES_GUILD_MEMBER", "MENU_UNIT_COMMUNITIES_MEMBER",
    "MENU_UNIT_COMMUNITIES_WOW_MEMBER", "MENU_UNIT_WORLD_STATE_SCORE",
    "MENU_UNIT_PVP_SCOREBOARD",
}

-- Gets "Name-Realm" from the menu context
local function nameFromContext(unit, name, server)
    if unit and UnitIsPlayer and UnitExists(unit) and UnitIsPlayer(unit) then
        local _, n, r = MB:UnitKey(unit)
        if n then return n .. "-" .. r end
    end
    if name and name ~= "" then
        if not name:find("-", 1, true) and server and server ~= "" then
            return name .. "-" .. server
        end
        return name
    end
end

local function isSelf(full)
    local key = full and MB:Normalize(full)
    return key and key == MB:Normalize(MB.charKey)
end

local function addModern()
    for _, tag in ipairs(MENUS) do
        Menu.ModifyMenu(tag, function(owner, root, contextData)
            if not MB.db or not contextData then return end
            local full = nameFromContext(contextData.unit, contextData.name, contextData.server)
            if not full or isSelf(full) then return end
            local e = MB:GetByName(full)
            root:CreateDivider()
            root:CreateTitle("MetBefore")
            root:CreateButton(e and L.MENU_EDIT or L.MENU_ADD, function() MB:OpenEditor(full) end)
            if not e then
                for _, key in ipairs(MB.STATUS_ORDER) do
                    if key ~= "neutral" then
                        local st = MB.STATUS[key]
                        local icon = "|T" .. st.icon .. ":14:14|t "
                        root:CreateButton(icon .. MB:StatusColored(st.label, key), function() MB:OpenEditor(full, key) end)
                    end
                end
            end
        end)
    end
end

-- Clients with the old menu system (UIDropDownMenu)
local function addLegacy()
    local valid = {
        SELF = false, PLAYER = true, PARTY = true, RAID_PLAYER = true, RAID = true, FRIEND = true,
        FRIEND_OFFLINE = true, ENEMY_PLAYER = true, TARGET = true, FOCUS = true, CHAT_ROSTER = true,
        GUILD = true, GUILD_OFFLINE = true,
    }
    hooksecurefunc("UnitPopup_ShowMenu", function(dropdown, which, unit, name, userData)
        if not MB.db or not valid[which] then return end
        if (UIDROPDOWNMENU_MENU_LEVEL or 1) > 1 then return end
        local server = dropdown and dropdown.server
        local full = nameFromContext(unit, name or (dropdown and dropdown.name), server)
        if not full or isSelf(full) then return end
        local e = MB:GetByName(full)
        local info = UIDropDownMenu_CreateInfo()
        info.text = "MetBefore: " .. (e and L.MENU_EDIT or L.MENU_ADD)
        info.notCheckable = true
        info.func = function() MB:OpenEditor(full) end
        UIDropDownMenu_AddButton(info)
    end)
end

if Menu and Menu.ModifyMenu then
    addModern()
elseif UnitPopup_ShowMenu and UIDropDownMenu_AddButton then
    addLegacy()
end
