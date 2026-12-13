--- The big score on this player's map: a blip, the container at the spot and the search. The first
--- one to finish the search takes it, the server decides who that is.
BigScoreClient = {}

local cfg = Config.BigScore
local current = nil -- { id, spot }
local blip = nil

local function notify(key, kind, ...)
    Bridge.Notify.showNotify(locale(key, ...), kind or 'inform')
end

local function stop()
    current = nil
    Drops.release('bigscore')
    if blip then RemoveBlip(blip) blip = nil end
end

local function search(d)
    local big = current
    if not big or d.busy then return end
    d.busy = true
    local started = lib.callback.await(cache.resource .. '/server/bigscore/start', false, big.id)
    if not started or not started.ok then
        d.busy = false
        return notify('error_' .. (started and started.error or 'busy'), 'error')
    end
    Drops.showItem(d, 'goods')
    CreateThread(function() Drops.swing(d, 0.0, 1.0) end)
    local done = Drops.work(d, cfg.duration, locale('progress_big'))
    Drops.hideItem(d)
    Drops.swing(d, 1.0, 0.0)
    d.busy = false
    if not done then return end
    local result = lib.callback.await(cache.resource .. '/server/bigscore/take', false, big.id)
    if result and result.ok then
        PlaySoundFrontend(-1, 'LOCAL_PLYR_CASH_COUNTER_COMPLETE', 'DLC_HEISTS_GENERAL_FRONTEND_SOUNDS', true)
        notify('big_won', 'success', FormatMoney(result.cash or 0))
    else
        notify('error_' .. (result and result.error or 'busy'), 'error')
    end
end

local function start(view)
    stop()
    if type(view) ~= 'table' or not Config.Spots[view.spot] then return end
    current = { id = view.id, spot = view.spot }
    local c = Config.Spots[view.spot].coords
    blip = AddBlipForCoord(c.x, c.y, c.z)
    SetBlipSprite(blip, cfg.blip.sprite)
    SetBlipColour(blip, cfg.blip.color)
    SetBlipScale(blip, cfg.blip.scale)
    SetBlipFlashes(blip, true)
    SetBlipAsShortRange(blip, false)
    BeginTextCommandSetBlipName('STRING')
    AddTextComponentSubstringPlayerName(locale('blip_big'))
    EndTextCommandSetBlipName(blip)
    Drops.add('bigscore', view.spot, {
        {
            label = locale('target_big'),
            icon = 'fa-solid fa-sack-dollar',
            onSelect = search,
        },
    })
end

--- The phone opened: the server says whether there is one going on
function BigScoreClient.sync(view)
    if not view then
        if current then stop() end
        return
    end
    if not current or current.id ~= view.id then start(view) end
end

function BigScoreClient.spot()
    return current and current.spot or nil
end

RegisterNetEvent(cache.resource .. '/client/bigscore/start', start)
RegisterNetEvent(cache.resource .. '/client/bigscore/stop', stop)

AddEventHandler('onResourceStop', function(resource)
    if resource == cache.resource then stop() end
end)
