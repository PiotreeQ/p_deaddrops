--- Small server helpers every module shares: spam limits, notifications, reputation and the
--- police count. Nothing a client sends is trusted, every module checks it again.
Util = {}

local clocks = {} -- source -> { key -> GetGameTimer() of the last accepted call }

--- false when the same player did `key` less than `ms` ago
function Util.rateLimit(source, key, ms)
    local now = GetGameTimer()
    local own = clocks[source]
    if not own then
        own = {}
        clocks[source] = own
    end
    if own[key] and now - own[key] < ms then
        if Config.Debug then lib.print.info(('%s hit the rate limit on %s'):format(source, key)) end
        return false
    end
    own[key] = now
    return true
end

function Util.notify(source, key, kind, ...)
    Bridge.Notify.showNotify(source, locale(key, ...), kind or 'inform')
end

function Util.coords(source)
    local ped = GetPlayerPed(source)
    if not ped or ped == 0 then return nil end
    return GetEntityCoords(ped)
end

--- Distance on the ground only: the drop's height is found by the client, the config's z may be off
function Util.flatDistance(a, b)
    return #(vec2(a.x, a.y) - vec2(b.x, b.y))
end

function Util.hasItem(source, item, count)
    local ok, amount = pcall(Bridge.Inventory.getItemCount, source, item)
    return ok and (tonumber(amount) or 0) >= (count or 1)
end

-- ===== items ====================================================================================
-- Item names differ between inventories (ox uses WEAPON_PISTOL, qb weapon_pistol), so the real name
-- is looked up once. Items the inventory doesn't know are left out of the offers.

local items = {}

--- The name the inventory knows and its label, or nil when there is no such item
--- An item by name, or the first one of a list that exists on this server: { name, label } or nil
function Util.item(name)
    if type(name) == 'table' then
        for _, one in ipairs(name) do
            local found = Util.item(one)
            if found then return found end
        end
        return nil
    end
    local known = items[name]
    if known ~= nil then return known or nil end
    if not Bridge.Inventory then return nil end -- not ready yet: ask again later
    for _, candidate in ipairs({ name, name:upper(), name:lower() }) do
        local ok, data = pcall(Bridge.Inventory.getItemData, candidate)
        if ok and type(data) == 'table' then
            known = { name = candidate, label = data.label or candidate }
            break
        end
    end
    items[name] = known or false
    if not known and Config.Debug then lib.print.info(('item %s does not exist on this server'):format(name)) end
    return known
end

-- ===== reputation ===============================================================================
-- Every contact keeps its own trust in the player. `p_deaddrops` keeps the total (for the exports),
-- `p_deaddrops_contacts` the points with each contact.

local reputation = {} -- source -> { identifier, points, done, failed, contacts = { [name] = { points, done, failed } } }

CreateThread(function()
    MySQL.query.await([[
        CREATE TABLE IF NOT EXISTS `p_deaddrops` (
            `identifier` VARCHAR(64) NOT NULL,
            `reputation` INT NOT NULL DEFAULT 0,
            `done` INT NOT NULL DEFAULT 0,
            `failed` INT NOT NULL DEFAULT 0,
            PRIMARY KEY (`identifier`)
        )
    ]])
    MySQL.query.await([[
        CREATE TABLE IF NOT EXISTS `p_deaddrops_contacts` (
            `identifier` VARCHAR(64) NOT NULL,
            `contact` VARCHAR(32) NOT NULL,
            `reputation` INT NOT NULL DEFAULT 0,
            `done` INT NOT NULL DEFAULT 0,
            `failed` INT NOT NULL DEFAULT 0,
            PRIMARY KEY (`identifier`, `contact`)
        )
    ]])
end)

--- The player's reputation, loaded from the database the first time it is needed
function Util.reputation(source)
    local rep = reputation[source]
    if rep then return rep end
    local identifier = Bridge.Framework.getUniqueId(source)
    if not identifier then return nil end
    identifier = tostring(identifier)
    local row = MySQL.single.await('SELECT `reputation`, `done`, `failed` FROM `p_deaddrops` WHERE `identifier` = ?', { identifier })
    rep = {
        identifier = identifier,
        points = row and row.reputation or 0, done = row and row.done or 0, failed = row and row.failed or 0,
        contacts = {},
    }
    local rows = MySQL.query.await('SELECT `contact`, `reputation`, `done`, `failed` FROM `p_deaddrops_contacts` WHERE `identifier` = ?', { identifier }) or {}
    for _, r in ipairs(rows) do
        rep.contacts[r.contact] = { points = r.reputation, done = r.done, failed = r.failed }
    end
    reputation[source] = rep
    return rep
end

--- The player's standing with one contact: { points, done, failed } (zeros for a new one)
function Util.contactRep(source, contact)
    local rep = Util.reputation(source)
    if not rep then return { points = 0, done = 0, failed = 0 } end
    local own = rep.contacts[contact]
    if not own then
        own = { points = 0, done = 0, failed = 0 }
        rep.contacts[contact] = own
    end
    return own
end

function Util.contactLevel(source, contact)
    return (LevelOf(Util.contactRep(source, contact).points))
end

--- The highest level the player has with any contact
function Util.bestLevel(source)
    local best = 1
    for name in pairs(Config.Contacts) do
        best = math.max(best, Util.contactLevel(source, name))
    end
    return best
end

--- Contacts that talk to the player: the ones without `unlock`, and the others once earned
function Util.contactKnown(source, contact)
    local c = Config.Contacts[contact]
    if not c then return false end
    if not c.unlock then return true end
    if (Util.contactRep(source, contact).points or 0) > 0 then return true end
    for name, other in pairs(Config.Contacts) do
        if name ~= contact and not other.unlock and Util.contactLevel(source, name) >= c.unlock then return true end
    end
    return false
end

--- What the phone shows: every known contact with its level
function Util.reputationView(source)
    local rep = Util.reputation(source)
    if not rep then return nil end
    local list = {}
    for name, c in pairs(Config.Contacts) do
        if Util.contactKnown(source, name) then
            local own = Util.contactRep(source, name)
            local level, nextPoints = LevelOf(own.points)
            list[#list + 1] = { id = name, name = c.name, level = level, points = own.points, next = nextPoints, done = own.done }
        end
    end
    table.sort(list, function(a, b) return a.name < b.name end)
    local level = LevelOf(rep.points)
    return { level = level, points = rep.points, done = rep.done, contacts = list }
end

--- Adds (or takes, with a negative number) points with a contact. `result` = 'done' | 'failed' | nil
function Util.addReputation(source, points, result, contact)
    local rep = Util.reputation(source)
    if not rep then return end
    local knewBefore = {}
    for name in pairs(Config.Contacts) do knewBefore[name] = Util.contactKnown(source, name) end

    rep.points = math.max(0, rep.points + points)
    if result == 'done' then rep.done = rep.done + 1 end
    if result == 'failed' then rep.failed = rep.failed + 1 end
    MySQL.prepare([[
        INSERT INTO `p_deaddrops` (`identifier`, `reputation`, `done`, `failed`) VALUES (?, ?, ?, ?)
        ON DUPLICATE KEY UPDATE `reputation` = VALUES(`reputation`), `done` = VALUES(`done`), `failed` = VALUES(`failed`)
    ]], { rep.identifier, rep.points, rep.done, rep.failed })

    if contact and Config.Contacts[contact] then
        local own = Util.contactRep(source, contact)
        own.points = math.max(0, own.points + points)
        if result == 'done' then own.done = own.done + 1 end
        if result == 'failed' then own.failed = own.failed + 1 end
        MySQL.prepare([[
            INSERT INTO `p_deaddrops_contacts` (`identifier`, `contact`, `reputation`, `done`, `failed`) VALUES (?, ?, ?, ?, ?)
            ON DUPLICATE KEY UPDATE `reputation` = VALUES(`reputation`), `done` = VALUES(`done`), `failed` = VALUES(`failed`)
        ]], { rep.identifier, contact, own.points, own.done, own.failed })
    end

    -- a new contact gets in touch
    for name in pairs(Config.Contacts) do
        if not knewBefore[name] and Util.contactKnown(source, name) then
            TriggerClientEvent(cache.resource .. '/client/jobs/text', source, { key = 'sms_intro_' .. name, from = name })
        end
    end
    TriggerClientEvent(cache.resource .. '/client/jobs/reputation', source, Util.reputationView(source))
end

-- the character can change without a reconnect (multicharacter logout)
function Util.forget(source)
    reputation[source] = nil
end

-- ===== burner numbers ===========================================================================
-- Every player who opens a burner gets a number for the session: 555-xxxx

local numbers = {}  -- source -> '4471'
local owners = {}   -- '4471' -> source

function Util.number(source)
    local own = numbers[source]
    if own then return own end
    repeat
        own = ('%04d'):format(math.random(1000, 9999))
    until not owners[own]
    numbers[source], owners[own] = own, source
    return own
end

function Util.numberOwner(number)
    return owners[tostring(number)]
end

local function dropNumber(source)
    local own = numbers[source]
    if own then owners[own] = nil end
    numbers[source] = nil
end
Util.dropNumber = dropNumber

-- ===== police ===================================================================================

local police = {} -- source -> true, the officers on duty right now

function Util.police()
    local count = 0
    for _ in pairs(police) do count = count + 1 end
    return count
end

function Util.isPolice(source)
    return police[source] == true
end

function Util.policeList()
    local list = {}
    for id in pairs(police) do list[#list + 1] = id end
    return list
end

--- An officer by job right now (also off duty), checked on the spot
function Util.hasPoliceJob(source)
    local ok, job = pcall(Bridge.Framework.getPlayerJob, source)
    if not ok or not job then return false end
    for _, name in ipairs(Config.Police.jobs) do
        if job.name == name then return true end
    end
    return false
end

CreateThread(function()
    while not Bridge.Framework do Wait(100) end
    while true do
        local now = {}
        for _, id in ipairs(GetPlayers()) do
            id = tonumber(id)
            if Util.hasPoliceJob(id) then
                local okDuty, onDuty = true, true
                if Bridge.Framework.CheckJobDuty then okDuty, onDuty = pcall(Bridge.Framework.CheckJobDuty, id) end
                if not okDuty or onDuty ~= false then now[id] = true end
            end
        end
        police = now
        Wait(15000)
    end
end)

--- A tip for every officer on duty: a notification and an area on the map. `follow` = a player
--- whose spot is sent again every few seconds (a tracker), for `minutes`
function Util.alertPolice(coords, key, follow, minutes, ...)
    local a = Config.Police.alert
    local data = {
        text = locale(key, ...), coords = coords and vec3(coords.x, coords.y, coords.z) or nil,
        sprite = a.sprite, color = a.color, scale = a.scale, time = (minutes or a.time) * 60, follow = follow,
    }
    for id in pairs(police) do
        TriggerClientEvent(cache.resource .. '/client/police/alert', id, data)
    end
    if follow then
        CreateThread(function()
            local stop = os.time() + (minutes or a.time) * 60
            while os.time() < stop do
                Wait(5000)
                local c = Util.coords(follow)
                if not c then break end
                for id in pairs(police) do
                    TriggerClientEvent(cache.resource .. '/client/police/follow', id, follow, vec3(c.x, c.y, c.z))
                end
            end
        end)
    end
end

--- The dispatch call of a witness: through p_bridge's dispatch, at the player's spot
--- A call to the police through p_bridge's dispatch, at the player. `kind`: 'signal' for a burner
--- heard on a job (Config.Dispatch.signal changes the title and code), nil for something seen at a drop
function Util.dispatch(source, kind)
    if not Bridge.Dispatch then return end
    local d = Config.Dispatch
    local over = kind and d[kind] or {}
    pcall(Bridge.Dispatch.SendAlert, source, {
        title = over.title or d.title, code = over.code or d.code, icon = over.icon or d.icon,
        blip = over.blip or d.blip, time = d.time,
        priority = 'medium', job = Config.Police.jobs,
    })
end

AddEventHandler('playerDropped', function()
    clocks[source] = nil
    reputation[source] = nil
    police[source] = nil
    dropNumber(source)
end)

exports('getReputation', function(source)
    return Util.reputationView(source)
end)

exports('addReputation', function(source, points, contact)
    if type(points) ~= 'number' then return end
    Util.addReputation(source, math.floor(points), nil, contact)
end)
