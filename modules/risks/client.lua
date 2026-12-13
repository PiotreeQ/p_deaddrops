--- What can go wrong on the way, on this player's side: people waiting at the second stop, a car
--- that follows after the first one, and a dye pack in an opened package. The server rolls them,
--- this side spawns and watches them.
Risks = {}

local ambushCfg = Config.Risks.ambush
local tailCfg = Config.Risks.tail

local current = nil  -- the job id the risks below belong to
local ambush = nil   -- { spot, peds = {}, spawned }
local tail = nil     -- { vehicle, peds = {}, far = GetGameTimer() since when it is far, lost }

local function release(entities)
    for _, e in ipairs(entities) do
        if DoesEntityExist(e) then SetEntityAsNoLongerNeeded(e) end
    end
end

local function remove(entities)
    for _, e in ipairs(entities) do
        if DoesEntityExist(e) then DeleteEntity(e) end
    end
end

-- ===== ambush ===================================================================================

local group = nil

local function hostile()
    if not group then
        local _, hash = AddRelationshipGroup('PDD_AMBUSH')
        group = hash
    end
    SetRelationshipBetweenGroups(5, group, joaat('PLAYER'))
    SetRelationshipBetweenGroups(5, joaat('PLAYER'), group)
    return group
end

local function spawnAmbush(spotIndex)
    local spot = Config.Spots[spotIndex].coords
    local count = math.random(ambushCfg.count[1], ambushCfg.count[2])
    local rel = hostile()
    local peds = {}
    for i = 1, count do
        local model = lib.requestModel(ambushCfg.models[math.random(#ambushCfg.models)], 5000)
        if model then
            -- around the spot, on the ground, a few metres out
            local angle = (i / count) * math.pi * 2 + math.random()
            local dist = 6.0 + math.random() * 6.0
            local x, y = spot.x + math.cos(angle) * dist, spot.y + math.sin(angle) * dist
            local found, z = GetGroundZFor_3dCoord(x, y, spot.z + 2.0, false)
            local ped = CreatePed(4, model, x, y, found and z or spot.z, math.random(0, 359) + 0.0, true, true)
            SetModelAsNoLongerNeeded(model)
            if ped ~= 0 then
                SetPedRelationshipGroupHash(ped, rel)
                SetEntityMaxHealth(ped, ambushCfg.health + 100)
                SetEntityHealth(ped, ambushCfg.health + 100)
                SetPedAccuracy(ped, ambushCfg.accuracy)
                SetPedCombatAttributes(ped, 46, true)
                SetPedCombatAttributes(ped, 5, true)
                SetPedFleeAttributes(ped, 0, false)
                SetPedDropsWeaponsWhenDead(ped, false)
                local weapon = ambushCfg.weapons[math.random(#ambushCfg.weapons)]
                GiveWeaponToPed(ped, joaat(weapon), 60, false, true)
                -- waiting, then going for the player once they are close
                TaskStartScenarioInPlace(ped, 'WORLD_HUMAN_SMOKING', 0, true)
                peds[#peds + 1] = ped
            end
        end
    end
    return peds
end

local function watchAmbush()
    CreateThread(function()
        local a = ambush
        while ambush == a do
            local spot = Config.Spots[a.spot].coords
            local dist = #(GetEntityCoords(cache.ped) - spot)
            if not a.spawned and dist < 90.0 then
                a.spawned = true
                a.peds = spawnAmbush(a.spot)
            end
            if a.spawned and not a.attacking and dist < 35.0 then
                a.attacking = true
                for _, ped in ipairs(a.peds) do
                    if DoesEntityExist(ped) then
                        ClearPedTasks(ped)
                        TaskCombatPed(ped, cache.ped, 0, 16)
                    end
                end
            end
            Wait(500)
        end
    end)
end

-- ===== tail =====================================================================================

local function spawnTail()
    local ped = cache.ped
    local from = GetEntityCoords(ped)
    local back = from - GetEntityForwardVector(cache.vehicle or ped) * 120.0
    local ok, node, heading = GetClosestVehicleNodeWithHeading(back.x, back.y, back.z, 1, 3.0, 0)
    if not ok then return nil end
    local car = lib.requestModel(tailCfg.cars[math.random(#tailCfg.cars)], 5000)
    local driverModel = lib.requestModel(tailCfg.driver, 5000)
    if not car or not driverModel then return nil end
    local vehicle = CreateVehicle(car, node.x, node.y, node.z, heading, true, true)
    SetModelAsNoLongerNeeded(car)
    if vehicle == 0 then return nil end
    SetVehicleOnGroundProperly(vehicle)
    SetVehicleColours(vehicle, 0, 0)
    SetVehicleWindowTint(vehicle, 1)
    local peds = {}
    for seat = -1, 0 do
        local p = CreatePedInsideVehicle(vehicle, 4, driverModel, seat, true, true)
        SetBlockingOfNonTemporaryEvents(p, true)
        SetDriverAbility(p, 1.0)
        SetDriverAggressiveness(p, 0.6)
        peds[#peds + 1] = p
    end
    SetModelAsNoLongerNeeded(driverModel)
    return { vehicle = vehicle, peds = peds }
end

local function watchTail()
    CreateThread(function()
        local t = tail
        local spawnAt = GetGameTimer() + 8000 -- a little after the first stop
        while tail == t do
            if not t.vehicle and GetGameTimer() > spawnAt then
                local made = spawnTail()
                if made then
                    t.vehicle, t.peds = made.vehicle, made.peds
                    -- the server keeps an eye on the car (whether it was lost, whether it followed to the
                    -- drop), and in a duo job the partner sees it on their map
                    lib.callback.await(cache.resource .. '/server/jobs/tail', false, NetworkGetNetworkIdFromEntity(made.vehicle))
                else
                    spawnAt = GetGameTimer() + 5000
                end
            end
            if t.vehicle then
                local driver = t.peds[1]
                local alive = DoesEntityExist(t.vehicle) and not IsEntityDead(t.vehicle) and driver and DoesEntityExist(driver) and not IsEntityDead(driver)
                local dist = alive and #(GetEntityCoords(t.vehicle) - GetEntityCoords(cache.ped)) or 9999.0
                if alive then
                    -- keeps following, at a distance
                    local target = cache.vehicle
                    if target then
                        TaskVehicleEscort(driver, t.vehicle, target, -1, 45.0, 786603, 18.0, 20, 20.0)
                    else
                        local c = GetEntityCoords(cache.ped)
                        TaskVehicleDriveToCoordLongrange(driver, t.vehicle, c.x, c.y, c.z, 18.0, 786603, 20.0)
                    end
                end
                if dist > tailCfg.lose then
                    t.far = t.far or GetGameTimer()
                else
                    t.far = nil
                end
                if not alive or (t.far and GetGameTimer() - t.far > tailCfg.seconds * 1000) then
                    -- lost them
                    local job = current
                    tail = nil
                    release({ t.vehicle, table.unpack(t.peds) })
                    if Jobs.job and Jobs.job.id == job then
                        lib.callback.await(cache.resource .. '/server/jobs/lost', false)
                    end
                    return
                end
            end
            Wait(2500)
        end
    end)
end

--- Still on the player's back near the second stop: the deal is off
function Risks.tailed()
    local t = tail
    if not t or not t.vehicle or not DoesEntityExist(t.vehicle) then return false end
    return #(GetEntityCoords(t.vehicle) - GetEntityCoords(cache.ped)) < tailCfg.near
end

-- ===== the job changed ==========================================================================

local function clear(soft)
    if ambush then
        if soft then release(ambush.peds or {}) else remove(ambush.peds or {}) end
        ambush = nil
    end
    if tail then
        local list = { tail.vehicle }
        for _, p in ipairs(tail.peds or {}) do list[#list + 1] = p end
        if soft then release(list) else remove(list) end
        tail = nil
    end
end

function Risks.update(job)
    if not job or job.role == 'lookout' then
        clear(true)
        current = nil
        return
    end
    if current ~= job.id then
        clear(true)
        current = job.id
    end
    if job.ambush and not ambush then
        ambush = { spot = job.spot }
        watchAmbush()
    end
    if job.tail and not tail then
        tail = {}
        watchTail()
    elseif not job.tail and tail then
        local list = { tail.vehicle }
        for _, p in ipairs(tail.peds or {}) do list[#list + 1] = p end
        release(list)
        tail = nil
    end
end

-- ===== dye pack =================================================================================

function Risks.dyePack()
    local ped = cache.ped
    lib.requestNamedPtfxAsset('core', 5000)
    UseParticleFxAssetNextCall('core')
    -- a red cloud around the player
    local fx = StartParticleFxLoopedOnEntity('exp_grd_flare', ped, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 1.5, false, false, false)
    AnimpostfxPlay('DrugsDrivingIn', 0, true)
    PlaySoundFrontend(-1, 'TIMER_STOP', 'HUD_MINI_GAME_SOUNDSET', true)
    Jobs.notify('package_dye', 'error')
    -- red all over: the clothes keep it until changed
    for _, pack in ipairs({ 'Splashback_Face_0', 'Splashback_Face_1', 'Splashback_Torso_0', 'Splashback_Torso_1' }) do
        ApplyPedDamagePack(ped, pack, 0.0, 1.0)
    end
    SetTimeout(8000, function()
        StopParticleFxLooped(fx, false)
        AnimpostfxStop('DrugsDrivingIn')
    end)
end

AddEventHandler('onResourceStop', function(resource)
    if resource == cache.resource then clear(false) end
end)
