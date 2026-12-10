--- The NUI panel: open and close it, pass texts and data, and forward its requests to the server.
--- The panel only collects input; the server checks everything again.
local isOpen = false

local function open()
    if isOpen or IsPauseMenuActive() or IsNuiFocused() then return end
    isOpen = true
    SetNuiFocus(true, true)
    -- every text the panel shows comes from locales/*.json
    SendNUIMessage({ action = 'open', data = { locale = lib.getLocales(), name = GetPlayerName(cache.playerId) } })
end

local function close()
    if not isOpen then return end
    isOpen = false
    SetNuiFocus(false, false)
    SendNUIMessage({ action = 'close' })
end

lib.addKeybind({
    name = cache.resource .. '_panel',
    description = locale('key_panel'),
    defaultKey = Config.Key,
    onPressed = open,
})
RegisterCommand(Config.Command, open, false)

RegisterNUICallback('close', function(_, cb)
    cb({})
    close()
end)

-- an example of a request: the panel sends, the server checks and answers
RegisterNUICallback('send', function(data, cb)
    local result = lib.callback.await(cache.resource .. '/server/send', false, type(data) == 'table' and data.value or nil)
    cb(result and result.ok and { ok = true, value = result.value } or { error = locale('error_' .. (result and result.error or 'busy')) })
end)

AddEventHandler('onResourceStop', function(resource)
    if resource == cache.resource and isOpen then SetNuiFocus(false, false) end
end)
