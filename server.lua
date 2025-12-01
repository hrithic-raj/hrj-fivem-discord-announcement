-- server.lua
local resourceName = GetCurrentResourceName()

-- Helper: Send HTTP (supports POST and PATCH)
local function sendHttp(url, method, data, callback)
    PerformHttpRequest(url, function(statusCode, responseText, headers)
        if callback then
            callback(statusCode, responseText, headers)
        end
    end, method or 'POST', json.encode(data), { ['Content-Type'] = 'application/json' })
end

-- Parse webhook base (we will just use the full webhook URL and append /messages/<id> for edits)
local function sendToWebhook(webhookUrl, payload, cb, method)
    if not webhookUrl or webhookUrl == "" then
        if cb then cb(false, "no webhook configured") end
        return
    end
    -- default method
    method = method or 'POST'
    sendHttp(webhookUrl .. (method == 'PATCH' and "" or ""), method, payload, function(status, text, headers)
        if cb then cb(status, text, headers) end
    end)
end

-- Helper: Send embed (POST), returns response text with message id if needed
local function sendEmbed(webhookUrl, embed, cb)
    local body = { embeds = { embed } }
    sendToWebhook(webhookUrl, body, function(status, text)
        if cb then cb(status, text) end
    end, 'POST')
end

-- Helper: Edit an existing webhook message (PATCH)
local function editWebhookMessage(webhookUrl, messageId, embed, cb)
    if not messageId then
        if cb then cb(false, "no messageId") end
        return
    end
    local url = webhookUrl .. "/messages/" .. tostring(messageId)
    local body = { embeds = { embed } }
    -- Perform PATCH:
    PerformHttpRequest(url, function(status, text, headers)
        if cb then cb(status, text, headers) end
    end, 'PATCH', json.encode(body), { ['Content-Type'] = 'application/json' })
end

-- -----------------------
-- ANNOUNCEMENTS (styled)
-- -----------------------
local function sendAnnouncement(kind)
    -- kind: "up", "down", "restart"
    local title = ""
    local desc = ""
    local color = 3447003
    if kind == "up" then
        title = "🟢 Server Online"
        desc = (Config.RoleToMention ~= "" and (Config.RoleToMention .. "\n\n") or "") .. "**Server is up and running!**\nJoin now and connect to the city — have fun!"
        color = 3066993
    elseif kind == "down" then
        title = "🔴 Server Offline"
        desc = (Config.RoleToMention ~= "" and (Config.RoleToMention .. "\n\n") or "") .. "**Server is going down / shutting down.** We'll be back soon!"
        color = 15158332
    elseif kind == "restart" then
        title = "🔁 Server Restarting"
        desc = (Config.RoleToMention ~= "" and (Config.RoleToMention .. "\n\n") or "") .. "**Server will restart now.** Please wait a moment and rejoin shortly."
        color = 10181046
    end

    local embed = {
        title = title,
        description = desc,
        color = color,
        image = {
            url = Config.AnnouncementBanner and Config.AnnouncementBanner ~= "" and Config.AnnouncementBanner or nil
        },
        footer = {
            text = "Status update • " .. os.date("%Y-%m-%d %H:%M:%S")
        }
    }

    sendEmbed(Config.AnnouncementWebhook, embed, function(status, text)
        -- ignore for now
    end)
end

AddEventHandler("onResourceStart", function(res)
    if res == resourceName then
        sendAnnouncement("up")
        -- ensure persistent embed exists or create it
        Citizen.CreateThread(function()
            Wait(3000)
            TriggerEvent('discord_integration:ensurePlayerEmbed')
        end)
    end
end)

AddEventHandler("onResourceStop", function(res)
    if res == resourceName then
        sendAnnouncement("down")
    end
end)

RegisterCommand("serverrestart", function()
    sendAnnouncement("restart")
end, true)
