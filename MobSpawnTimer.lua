-- Copyright (c) 2025 Felix Laura
-- See the LICENSE file for the full BSD 3-Clause license text.

local ADDON = ...
MobSpawnTimerDB = MobSpawnTimerDB or {}

-- --------------------------------------------------------------------
-- Mob database
-- --------------------------------------------------------------------
local MOBS = {
    Doomroller = {
        yells = { "Trample their corpses!" }
    },
    Vengeance = {
        yells = { "Insects deserve to be crushed!" }
    },
    Deathtalon = {
        yells = { "Behind the veil, all you find is death!" }
    },
    Terrorfist = {
        yells = { "A massive gronnling is heading for Rangari Refuge!" }
    },
}

-- minutes until boss respawns
local RESPAWN_MINUTES = 60

-- how long before spawn we warn
local WARNING_MINUTES = 5

-- --------------------------------------------------------------------
-- Utility
-- --------------------------------------------------------------------
local function now()
    return time()
end

-- --------------------------------------------------------------------
-- On-Screen Alert Function
-- --------------------------------------------------------------------
local function showOnScreenAlert(message, color)
    color = color or "ffff0000" -- Default to red if no color specified
    
    -- Use the raid warning frame for prominent display
    if RaidNotice_AddMessage then
        RaidNotice_AddMessage(RaidWarningFrame, message, ChatTypeInfo["RAID_WARNING"])
    end
    
    -- Alternative: Use scrolling combat text area
    UIErrorsFrame:AddMessage(message, 1.0, 1.0, 1.0, 1.0, UIERRORS_HOLD_TIME)
end

local function parseTimeToken(t)
    if not t then return nil end
    -- Accept "16:28" or "1628"
    local h, m = t:match("^(%d%d):?(%d%d)$")
    h, m = tonumber(h), tonumber(m)
    if not h or not m then return nil end

    local today = date("*t")
    today.hour = h
    today.min = m
    today.sec = 0
    return time(today)
end

local function getNextSpawn(mob)
    local last = MobSpawnTimerDB[mob]
    if not last then return nil end
    return last + RESPAWN_MINUTES * 60
end

local function formatTime(ts)
    if not ts then return "unknown" end
    return date("%H:%M", ts)
end

-- --------------------------------------------------------------------
-- Spawn alert scheduling
-- --------------------------------------------------------------------
local function scheduleRespawnAlert(mob)
    local nextSpawn = getNextSpawn(mob)
    if not nextSpawn then return end

    local warningAt = nextSpawn - WARNING_MINUTES * 60
    local spawnTimeStr = formatTime(nextSpawn)

    -- Warning alert (5 minutes before)
    C_Timer.After(max(0, warningAt - now()), function()
        -- Define screenMsg here, before using it
        local screenMsg = "|cff00ff00" .. mob .. " SPAWNS SOON!|r\n" .. spawnTimeStr
        local chatMsg = mob .. " spawns soon (" .. spawnTimeStr .. ")"
        
        print("|cff00ff00[MST]|r " .. chatMsg)
        showOnScreenAlert(screenMsg)
    end)

    -- Spawn alert (exact spawn time)
    C_Timer.After(max(0, nextSpawn - now()), function()
        -- Define screenMsg here as well
        local screenMsg = "|cffff0000" .. mob .. " SPAWNING NOW!|r"
        local chatMsg = mob .. " should be spawning now."
        
        print("|cff00ff00[MST]|r " .. chatMsg)
        showOnScreenAlert(screenMsg, "ffff0000")
    end)
end

-- --------------------------------------------------------------------
-- Slash Command
-- --------------------------------------------------------------------
SLASH_MST1 = "/mst"
SLASH_MST2 = "/MST"

SlashCmdList["MST"] = function(msg)
    local mob, t = msg:match("^(%S+)%s+(%S+)$")
    if not mob then
        mob = msg:match("^(%S+)$")
    end

    if msg == nil or msg == "" then
        print("|cff00ff00[MST] Next spawns:")
        for k,_ in pairs(MOBS) do
            local ns = getNextSpawn(k)
            print("  " .. k .. ": " .. formatTime(ns))
        end
        return
    end

    if mob and MOBS[mob] and not t then
        -- Just display next spawn
        local ns = getNextSpawn(mob)
        print("|cff00ff00[MST]|r " .. mob .. " next spawn: " .. formatTime(ns))
        return
    end

    if mob and MOBS[mob] and t then
        local ts = parseTimeToken(t)
        if not ts then
            print("|cffff0000[MST] Invalid time.|r")
            return
        end

        MobSpawnTimerDB[mob] = ts
        print("|cff00ff00[MST]|r " .. mob .. " last death set to " .. formatTime(ts))
        scheduleRespawnAlert(mob)
        local screenMsg = "|cff00ff00[MST]|r " .. mob .. " last death set to " .. formatTime(ts)
        showOnScreenAlert(screenMsg)
        return
    end

    print("|cffff0000[MST] Unknown mob or invalid syntax.|r")
end

-- --------------------------------------------------------------------
-- Event Handler – detect boss yells
-- --------------------------------------------------------------------
local frame = CreateFrame("Frame")
frame:RegisterEvent("CHAT_MSG_MONSTER_YELL")

frame:SetScript("OnEvent", function(self, event, arg1, arg2)
    if event ~= "CHAT_MSG_MONSTER_YELL" then return end
    local text = arg1 or ""
    local mobName = arg2 or ""

    for mob,data in pairs(MOBS) do
        for _,partial in ipairs(data.yells) do
            if text:find(partial, 1, true) then
                MobSpawnTimerDB[mob] = now()
                print("|cff00ff00[MST]|r " .. mob .. " died at " .. formatTime(now()))
                scheduleRespawnAlert(mob)
                return
            end
        end
    end
end)
