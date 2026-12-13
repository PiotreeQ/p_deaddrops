--- The burner phone item: using it opens the phone, destroying it takes it away for good.

CreateThread(function()
    while not Bridge.Framework or not Bridge.Inventory do Wait(100) end
    Bridge.Framework.registerItem(Config.Phone.item, function(source)
        TriggerClientEvent(cache.resource .. '/client/phone/use', source)
    end)
end)

--- Everything the phone shows when it opens. From now on the player gets offers
lib.callback.register(cache.resource .. '/server/phone/open', function(source)
    if not Util.rateLimit(source, 'open', 500) then return false end
    if not Util.hasItem(source, Config.Phone.item) then return false end
    Jobs.listen(source)
    local view = Jobs.view(source)
    view.reputation = Util.reputationView(source)
    view.number = Util.number(source)
    view.bigScore = BigScore.view()
    return view
end)

lib.callback.register(cache.resource .. '/server/phone/destroy', function(source)
    if not Util.rateLimit(source, 'destroy', 2000) then return false end
    if not Bridge.Inventory.removeItem(source, Config.Phone.item, 1) then return false end
    Jobs.burn(source)
    return true
end)

-- a new character on the same player: nothing of the old one may stay
local function logout(source)
    source = tonumber(source) or source
    Jobs.forget(source)
    Util.forget(source)
    Util.dropNumber(source)
    TriggerClientEvent(cache.resource .. '/client/phone/reset', source)
end

AddEventHandler('esx:playerLogout', function(source) logout(source) end)
AddEventHandler('QBCore:Server:OnPlayerUnload', function(source) logout(source) end)
AddEventHandler('qbx_core:server:playerLoggedOut', function(source) logout(source) end)
