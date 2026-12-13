--- The hiding places on the map: a container at a spot with a door or lid that swings open, what lies
--- inside, a padlock, and the target options. Jobs and the big score both use it. Containers are
--- only spawned for the player who needs them, when they get close.
Drops = {}

local cfg = Config.Drops
local list = {} -- key -> drop: { key, spot, options, point, entity, lid, item, lock, container, busy }
local leftovers = {} -- drop -> true: done with, still standing until the player walks away

local function ease(t) return t * t * (3.0 - 2.0 * t) end

--- Puts the door or lid somewhere between closed (0.0) and open (1.0)
function Drops.setLid(d, t)
    if not d.lid or not DoesEntityExist(d.lid) then return end
    local c = d.container
    local k = ease(t)
    local pos = c.closed.pos + (c.open.pos - c.closed.pos) * k
    local rot = c.closed.rot + (c.open.rot - c.closed.rot) * k
    local up = (c.lift or 0.0) * math.sin(math.pi * k)
    AttachEntityToEntity(d.lid, d.entity, -1, pos.x, pos.y, pos.z + up, rot.x, rot.y, rot.z,
        false, false, false, false, 2, true)
end

--- Opens (0.0 to 1.0) or closes (1.0 to 0.0) the container, waits until it is done
function Drops.swing(d, from, to)
    local start = GetGameTimer()
    while list[d.key] == d and d.lid and DoesEntityExist(d.lid) do
        local t = math.min(1.0, (GetGameTimer() - start) / cfg.swing)
        Drops.setLid(d, from + (to - from) * t)
        if t >= 1.0 then break end
        Wait(0)
    end
end

function Drops.hideItem(d)
    if d.item then
        if DoesEntityExist(d.item) then DeleteEntity(d.item) end
        d.item = nil
    end
end

--- The package, money or goods lying in the container
function Drops.showItem(d, what)
    Drops.hideItem(d)
    if not d.entity then return end
    local name = cfg.items[what]
    local model = name and lib.requestModel(name, 5000)
    if not model or list[d.key] ~= d or not d.entity then return end
    local min = GetModelDimensions(model)
    local at = GetEntityCoords(d.entity)
    d.item = CreateObject(model, at.x, at.y, at.z, false, false, false)
    SetModelAsNoLongerNeeded(model)
    SetEntityCollision(d.item, false, false)
    local inside = d.container.inside
    AttachEntityToEntity(d.item, d.entity, -1, inside.x, inside.y, inside.z - min.z, 0.0, 0.0, d.container.itemTurn or 0.0,
        false, false, false, false, 2, true)
end

--- A padlock on the front of the container (code locked stops)
function Drops.setLock(d, on)
    d.locked = on
    if not on then
        if d.lock and DoesEntityExist(d.lock) then
            -- it falls off
            local lock = d.lock
            d.lock = nil
            DetachEntity(lock, true, false)
            SetEntityCollision(lock, true, true)
            ActivatePhysics(lock)
            SetTimeout(8000, function()
                if DoesEntityExist(lock) then DeleteEntity(lock) end
            end)
        end
        return
    end
    if d.lock or not d.entity or not d.container.lock then return end
    local model = lib.requestModel(Config.Codes.model, 5000)
    if not model or list[d.key] ~= d or not d.entity then return end
    local at = GetEntityCoords(d.entity)
    d.lock = CreateObject(model, at.x, at.y, at.z, false, false, false)
    SetModelAsNoLongerNeeded(model)
    SetEntityCollision(d.lock, false, false)
    local l = d.container.lock
    AttachEntityToEntity(d.lock, d.entity, -1, l.pos.x, l.pos.y, l.pos.z, l.rot.x, l.rot.y, l.rot.z,
        false, false, false, false, 2, true)
end

local function despawn(d)
    if d.entity then
        Bridge.Target.removeLocalEntity(d.entity, d.names)
    end
    Drops.hideItem(d)
    for _, field in ipairs({ 'lock', 'lid', 'entity' }) do
        if d[field] and DoesEntityExist(d[field]) then DeleteEntity(d[field]) end
        d[field] = nil
    end
    d.busy = false
end

local function spawn(d)
    local spot = Config.Spots[d.spot]
    local container = cfg.containers[spot.type] or cfg.containers.box
    local model = lib.requestModel(container.model, 10000)
    local lidModel = lib.requestModel(container.lid, 10000)
    if not model or not lidModel or list[d.key] ~= d or d.entity then return end

    local p = spot.coords
    -- the ground right under the spot: the config's height may be a bit off
    local found, ground = GetGroundZFor_3dCoord(p.x, p.y, p.z + 0.5, false)
    local z = (found and math.abs(ground - p.z) < 1.5) and ground or p.z
    local heading = spot.heading
    if not heading then
        -- the front faces the player coming to the spot
        local from = GetEntityCoords(cache.ped)
        heading = GetHeadingFromVector_2d(p.x - from.x, p.y - from.y)
    end

    local entity = CreateObject(model, p.x, p.y, z, false, false, false)
    SetEntityCoordsNoOffset(entity, p.x, p.y, z, false, false, false)
    SetEntityHeading(entity, heading)
    FreezeEntityPosition(entity, true)
    local lid = CreateObject(lidModel, p.x, p.y, z, false, false, false)
    SetEntityCollision(lid, false, false)
    SetModelAsNoLongerNeeded(model)
    SetModelAsNoLongerNeeded(lidModel)

    d.entity, d.lid, d.container = entity, lid, container
    Drops.setLid(d, 0.0)

    local options = {}
    d.names = {}
    for i, o in ipairs(d.options) do
        local name = ('p_deaddrops/%s/%d'):format(d.key, i)
        d.names[#d.names + 1] = name
        options[#options + 1] = {
            name = name,
            label = o.label,
            icon = o.icon,
            distance = cfg.distance,
            canInteract = function()
                if d.busy or cache.vehicle or LocalPlayer.state.invBusy then return false end
                return not o.canInteract or o.canInteract(d)
            end,
            onSelect = function() o.onSelect(d) end,
        }
    end
    Bridge.Target.addLocalEntity(entity, options)
    if d.onSpawn then d.onSpawn(d) end
end

--- A drop at a spot. `options`: target options { label, icon, canInteract(d), onSelect(d) }.
--- `onSpawn(d)` runs once the container is there (padlock, an item to show...)
local function dropLeftover(d)
    leftovers[d] = nil
    despawn(d)
    if d.point then d.point:remove() end
end

function Drops.add(key, spotIndex, options, onSpawn)
    Drops.remove(key)
    local spot = Config.Spots[spotIndex]
    if not spot then return nil end
    -- an old container still standing at this spot makes room for the new one
    for old in pairs(leftovers) do
        if old.spot == spotIndex then dropLeftover(old) end
    end
    local d = { key = key, spot = spotIndex, options = options, onSpawn = onSpawn }
    list[key] = d
    d.point = lib.points.new({ coords = spot.coords, distance = cfg.showFrom })
    function d.point:onEnter() spawn(d) end
    function d.point:onExit() despawn(d) end
    return d
end

function Drops.get(key)
    return list[key]
end

function Drops.remove(key)
    local d = list[key]
    if not d then return end
    list[key] = nil
    despawn(d)
    if d.point then d.point:remove() end
end

--- Done with a drop, but the container stays where it is (nothing to do with it anymore) until the
--- player walks away, so it doesn't vanish in front of them
function Drops.release(key)
    local d = list[key]
    if not d then return end
    list[key] = nil
    if d.point then d.point:remove() end
    d.point = nil
    if not d.entity then return end
    Bridge.Target.removeLocalEntity(d.entity, d.names)
    d.names = {}
    leftovers[d] = true
    d.point = lib.points.new({ coords = Config.Spots[d.spot].coords, distance = cfg.showFrom })
    function d.point:onExit() dropLeftover(d) end
end

--- Turns the player to the container and plays the search, hide or code animation. Returns true when
--- the progress bar finished
function Drops.work(d, duration, label)
    if not d.entity then return false end
    TaskTurnPedToFaceEntity(cache.ped, d.entity, 600)
    Wait(600)
    local anim = d.container.anim
    return Bridge.Progress.Start({
        duration = duration,
        label = label,
        anim = { dict = anim.dict, clip = anim.clip, flag = 1 },
        disable = { move = true, car = true, combat = true },
    })
end

AddEventHandler('onResourceStop', function(resource)
    if resource ~= cache.resource then return end
    for key in pairs(list) do Drops.remove(key) end
    for d in pairs(leftovers) do dropLeftover(d) end
end)
