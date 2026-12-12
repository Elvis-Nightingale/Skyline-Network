-- ============================================
-- CONFIGURATION
-- Add new entries here as { [PlaceId] = "URL" }
-- ============================================
local SUPPORTED_GAMES = {
    [139802517550914] = "https://raw.githubusercontent.com/Elvis-Nightingale/Skyline-Network/refs/heads/main/100%20Days%20at%20Sea.luau",
    -- Example of future additions:
    -- [123456789] = "https://raw.githubusercontent.com/.../Game2.luau",
    -- [987654321] = "https://raw.githubusercontent.com/.../Game3.luau",
}

local NOTIFICATION_TITLE = "Skyline Network"
local NOTIFICATION_DURATION = 5

-- ============================================
-- NOTIFICATION HELPER
-- ============================================
local function notify(text)
    local StarterGui = game:GetService("StarterGui")
    local success, err = pcall(function()
        StarterGui:SetCore("SendNotification", {
            Title = NOTIFICATION_TITLE,
            Text = text,
            Duration = NOTIFICATION_DURATION,
        })
    end)
    if not success then
        warn("[Skyline Network] Could not send notification: " .. tostring(err))
    end
end

-- ============================================
-- MAIN LOGIC
-- ============================================
local scriptUrl = SUPPORTED_GAMES[game.PlaceId]

if scriptUrl then
    local success, err = pcall(function()
        loadstring(game:HttpGet(scriptUrl))()
    end)

    if not success then
        warn("[Skyline Network] Failed to load script: " .. tostring(err))
    end
else
    notify("Game not supported")
end
