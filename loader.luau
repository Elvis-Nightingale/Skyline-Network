local SUPPORTED_GAMES = {
    [139802517550914] = "https://raw.githubusercontent.com/Elvis-Nightingale/Skyline-Network/refs/heads/main/100%20Days%20at%20Sea.luau",
    [126509999114328] = "https://raw.githubusercontent.com/Elvis-Nightingale/Skyline-Network/refs/heads/main/99%20Nights%20in%20the%20Forest.luau",
    [80469437126309]  = "https://raw.githubusercontent.com/Elvis-Nightingale/Skyline-Network/refs/heads/main/MM2.luau",
    [127888232241302] = "https://raw.githubusercontent.com/Elvis-Nightingale/Skyline-Network/refs/heads/main/Anime%20Pixel%20Legends.luau",
    [134649509355224] = "https://raw.githubusercontent.com/Elvis-Nightingale/Skyline-Network/refs/heads/main/Snipe%20For%20Animals.luau",
}

local NOTIFICATION_TITLE = "Skyline Network"
local NOTIFICATION_DURATION = 5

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
