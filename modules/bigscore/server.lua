--- The big score: now and then every burner gets the same text. Something big waits at one spot and
--- the first one to search it takes it all. The police get a tip a few minutes later.
BigScore = {}

local EVENT = cache.resource .. '/client/bigscore/'
local cfg = Config.BigScore
local current = nil -- { id, spot, expires, searching = { source, started } }
local nextId = 0

function BigScore.spot()
    return current and current.spot or nil
end

--- What the phone and the map need: false when there is none
function BigScore.view()
    if not current then return false end
    return { id = current.id, spot = current.spot, left = current.expires - os.time() }
end

--- Players with a burner on them who opened it this session
local function phones()
    local list = {}
    for _, id in ipairs(Jobs.listenerList()) do
        if Util.hasItem(id, Config.Phone.item) then list[#list + 1] = id end
    end
    return list
end

local function stop(key)
    if not current then return end
    current = nil
    for _, id in ipairs(phones()) do
        TriggerClientEvent(EVENT .. 'stop', id)
        if key then Jobs.text(id, key) end
    end
end

local function start()
    if current then return false end
    local list = phones()
    if #list < cfg.phones or Util.police() < cfg.police then return false end

    local busy = Jobs.busySpots()
    local spots = {}
    for i in ipairs(Config.Spots) do
        if not busy[i] then spots[#spots + 1] = i end
    end
    if #spots == 0 then return false end
    nextId = nextId + 1
    current = { id = nextId, spot = spots[math.random(#spots)], expires = os.time() + cfg.minutes * 60 }

    local view = BigScore.view()
    for _, id in ipairs(list) do
        Jobs.text(id, 'sms_big_score', nil, current.spot, { cfg.minutes })
        TriggerClientEvent(EVENT .. 'start', id, view)
    end

    local this = current
    SetTimeout(cfg.policeAfter * 60000, function()
        if current == this then
            Util.alertPolice(Config.Spots[this.spot].coords, 'alert_big_score', nil, math.max(1, math.floor((this.expires - os.time()) / 60)))
        end
    end)
    return true
end
BigScore.start = start

lib.callback.register(cache.resource .. '/server/bigscore/start', function(source, id)
    if not current or current.id ~= tonumber(id) then return { error = 'big_gone' } end
    if not Util.rateLimit(source, 'big_start', 1000) then return { error = 'busy' } end
    if not Util.hasItem(source, Config.Phone.item) then return { error = 'big_gone' } end
    local coords = Util.coords(source)
    if not coords or Util.flatDistance(coords, Config.Spots[current.spot].coords) > Config.Drops.distance + 3.0 then return { error = 'far' } end
    -- one at a time: someone else is already at it
    local s = current.searching
    if s and s.source ~= source and GetPlayerName(s.source) and GetGameTimer() - s.started < cfg.duration + 3000 then
        return { error = 'big_busy' }
    end
    current.searching = { source = source, started = GetGameTimer() }
    return { ok = true }
end)

lib.callback.register(cache.resource .. '/server/bigscore/take', function(source, id)
    if not current or current.id ~= tonumber(id) then return { error = 'big_gone' } end
    if not Util.rateLimit(source, 'big_take', 1500) then return { error = 'busy' } end
    local s = current.searching
    if not s or s.source ~= source or GetGameTimer() - s.started < cfg.duration * 0.8 then return { error = 'busy' } end
    local coords = Util.coords(source)
    if not coords or Util.flatDistance(coords, Config.Spots[current.spot].coords) > Config.Drops.distance + 3.0 then return { error = 'far' } end

    local spot = current.spot
    local cash = math.random(cfg.cash[1], cfg.cash[2])
    Bridge.Framework.addMoney(source, Config.Account, cash)
    for _, entry in ipairs(cfg.items) do
        local item = Util.item(entry.name)
        if item and math.random(100) <= entry.chance then
            local count = math.random(entry.count[1], entry.count[2])
            if Bridge.Inventory.canCarryItem(source, item.name, count) then
                Bridge.Inventory.addItem(source, item.name, count)
            end
        end
    end
    current.searching = nil
    TriggerEvent('p_deaddrops:bigScore', source, cash)

    -- everyone else hears it is gone
    local winner = source
    stop(nil)
    for _, other in ipairs(phones()) do
        if other ~= winner then Jobs.text(other, 'sms_big_taken') end
    end
    Jobs.text(winner, 'sms_big_won', nil, nil, { FormatMoney(cash) })
    -- the police may still catch them nearby
    Util.alertPolice(Config.Spots[spot].coords, 'alert_big_taken')
    return { ok = true, cash = cash }
end)

CreateThread(function()
    if not cfg.enabled then return end
    local due = os.time() + math.random(cfg.interval[1], cfg.interval[2]) * 60
    while true do
        Wait(15000)
        local now = os.time()
        if current and current.expires < now then
            stop('sms_big_gone')
            due = now + math.random(cfg.interval[1], cfg.interval[2]) * 60
        elseif not current and due <= now then
            -- not enough players or police right now: look again in a few minutes
            if start() then
                due = now + (cfg.minutes + math.random(cfg.interval[1], cfg.interval[2])) * 60
            else
                due = now + 300
            end
        end
    end
end)

if Config.Debug then
    lib.addCommand('bigscore', { help = 'p_deaddrops: start a big score now', restricted = 'group.admin' }, function(source)
        local minimum = cfg.phones
        cfg.phones = 1
        if not start() then Util.notify(source, 'error_big_gone', 'error') end
        cfg.phones = minimum
    end)
end
