--- Server side: every request from a client is checked here (types, lengths, rate limit), never trusted.
Util = {}

local last = {}

--- true when the player may act again (one action per `ms` for that key)
function Util.rateLimit(source, key, ms)
    local now = GetGameTimer()
    local id = ('%s:%s'):format(source, key)
    if last[id] and now - last[id] < ms then
        if Config.Debug then lib.print.info(('%s hit the rate limit on %s'):format(source, key)) end
        return false
    end
    last[id] = now
    return true
end

--- Trims and limits a string from a client; nil when it isn't a usable one
function Util.text(value, max)
    if type(value) ~= 'string' then return nil end
    value = value:gsub('[%c]', ''):match('^%s*(.-)%s*$')
    if value == '' then return nil end
    return value:sub(1, max or 64)
end

AddEventHandler('playerDropped', function()
    local prefix = source .. ':'
    for id in pairs(last) do
        if id:sub(1, #prefix) == prefix then last[id] = nil end
    end
end)

-- the example request from the panel
lib.callback.register(cache.resource .. '/server/send', function(source, value)
    if not Util.rateLimit(source, 'send', 1000) then return { error = 'busy' } end
    value = Util.text(value, 32)
    if not value then return { error = 'invalid' } end
    return { ok = true, value = value:upper() }
end)
