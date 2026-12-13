--- The burner phone in the hand: the prop, the animation, the keys and what the page on its screen
--- asks for. Others see the phone in your hand, only you see what is on it.
Phone = {}
Phone.isOpen = false

local cfg = Config.Phone
local STATE_KEY = 'burnerPhone'
local prop = nil
local busy = false
local anim = nil

-- the phone's buttons: arrows, Enter to pick, Backspace / ESC / right mouse to go back.
-- WASD stays free: the player can walk with the phone out
local KEYS = {
    [172] = 'up', [173] = 'down', [174] = 'left', [175] = 'right',
    [176] = 'select', [177] = 'back',
}

-- off while the phone is out: fighting, weapons, the game's own phone and pause menu, and every
-- other use of the phone's buttons
local BLOCKED = {
    24, 25, 37, 44, 45, 47, 58, 140, 141, 142, 143, 257, 263, 264, -- attack, aim, weapons, cover, melee
    27, 199, 200, 202,                                               -- game phone, pause, ESC
    14, 15, 16, 17, 81, 82, 85, 99, 100,                              -- weapon and radio wheels
    172, 173, 174, 175, 176, 177,                                    -- the phone's buttons
}

local function notify(key, kind, ...)
    Bridge.Notify.showNotify(locale(key, ...), kind or 'inform')
end

local function attachProp(ped, modelName)
    local model = lib.requestModel(modelName or cfg.model, 10000)
    if not model then return nil end
    local a = cfg.attach
    local object = CreateObject(model, GetEntityCoords(ped), false, false, false)
    SetEntityCollision(object, false, false)
    AttachEntityToEntity(object, ped, GetPedBoneIndex(ped, a.bone), a.pos.x, a.pos.y, a.pos.z, a.rot.x, a.rot.y, a.rot.z,
        true, true, false, true, 1, true)
    SetModelAsNoLongerNeeded(model)
    return object
end

--- Not while dead, cuffed, swimming or driving off
local function canUse()
    local ped = cache.ped
    local state = LocalPlayer.state
    if IsEntityDead(ped) or IsPedRagdoll(ped) or IsPedSwimming(ped) or IsPedFalling(ped) then return false end
    if state.isDead or state.dead or state.inLastStand or state.isCuffed or state.invBusy then return false end
    if cache.vehicle and cache.seat == -1 and GetEntitySpeed(cache.vehicle) > 2.0 then return false end
    return true
end

-- ===== what the page shows ======================================================================

-- a seized burner opened by an officer: its texts and job instead of the officer's own
local evidence = nil

local function data()
    if evidence then
        return {
            clock = ('%02d:%02d'):format(GetClockHours(), GetClockMinutes()),
            messages = Jobs.list(evidence.messages),
            unread = 0,
            job = Jobs.describe(evidence.job),
            number = evidence.number,
            evidence = true,
        }
    end
    return {
        clock = ('%02d:%02d'):format(GetClockHours(), GetClockMinutes()),
        messages = Jobs.list(),
        unread = Jobs.unread(),
        job = Jobs.view(),
        reputation = Jobs.reputation,
        number = Jobs.number,
        evidence = false,
    }
end

--- Sends the page what changed (new message, job moved on). Nothing while the phone is away
function Phone.refresh()
    if Phone.isOpen then Screen.send('data', data()) end
end

--- What a seized burner shows: the texts as the suspect had them
lib.callback.register(cache.resource .. '/client/phone/evidence', function()
    local list = {}
    for _, m in ipairs(Jobs.messages) do
        list[#list + 1] = { id = m.id, from = m.from, time = m.time, title = m.title, body = m.body, read = true }
    end
    return list
end)

-- ===== open and close ===========================================================================

--- The pose that holds the phone, stopped on one frame: a hand that sways makes the screen
--- and the camera on it shake. The body is held still while the phone is open anyway
local function holdIdle(ped)
    local used = anim
    -- upper body only (49 = loop, upper body, player keeps control): the legs can walk
    TaskPlayAnim(ped, used.dict, used.idle, 4.0, 4.0, -1, 49, 0.0, false, false, false)
    CreateThread(function()
        Wait(400)
        if Phone.isOpen and anim == used and IsEntityPlayingAnim(ped, used.dict, used.idle, 3) then
            SetEntityAnimSpeed(ped, used.dict, used.idle, 0.0)
        end
    end)
end

local function inputLoop()
    CreateThread(function()
        local nextClock = 0
        -- the close-up camera: once the phone is up, and only while the player stands still
        local camFrom = GetGameTimer() + (cfg.cameraDelay or 2000)
        local stillSince = nil
        while Phone.isOpen do
            for i = 1, #BLOCKED do DisableControlAction(0, BLOCKED[i], true) end
            SetPauseMenuActive(false)

            for control, key in pairs(KEYS) do
                if IsDisabledControlJustPressed(0, control) then Screen.send('key', key) end
            end

            local ped = cache.ped
            if not canUse() and not (cache.vehicle and cache.seat == -1) then
                Phone.close()
                break
            end
            if not IsEntityPlayingAnim(ped, anim.dict, anim.idle, 3) and not IsEntityPlayingAnim(ped, anim.dict, anim.enter, 3) then
                holdIdle(ped)
            end

            local now = GetGameTimer()
            local moving = GetEntitySpeed(cache.vehicle or ped) > 0.3 or IsPedRagdoll(ped)
            if moving then
                stillSince = nil
                Screen.blur()
            elseif not stillSince then
                stillSince = now
            elseif now >= camFrom and now - stillSince > 600 then
                Screen.focus()
            end
            if GetGameTimer() >= nextClock then
                nextClock = GetGameTimer() + 10000
                Screen.send('clock', ('%02d:%02d'):format(GetClockHours(), GetClockMinutes()))
            end
            Wait(0)
        end
    end)
end

local function show()
    local ped = cache.ped
    anim = cache.vehicle and cfg.anim.car or cfg.anim.foot
    lib.requestAnimDict(anim.dict, 5000)
    prop = attachProp(ped)
    if not prop then
        busy = false
        return
    end
    TaskPlayAnim(ped, anim.dict, anim.enter, 4.0, 4.0, -1, 48, 0.0, false, false, false)

    Phone.isOpen = true
    LocalPlayer.state:set(STATE_KEY, true, true)
    local open = data()
    open.theme = cfg.theme
    open.locale = lib.getLocales()
    Screen.show(prop)
    Screen.send('open', open)
    busy = false
    inputLoop()
end

function Phone.open()
    if Phone.isOpen or busy then return end
    if not canUse() then return notify('phone_cant_use', 'error') end
    busy = true

    local view = lib.callback.await(cache.resource .. '/server/phone/open', false)
    if not view then
        busy = false
        return
    end
    evidence = nil
    Jobs.sync(view)
    show()
end

--- An officer reads a seized burner. The messages are as they were, the job as it is now
function Phone.openEvidence(view)
    if Phone.isOpen or busy then return end
    if not canUse() then return notify('phone_cant_use', 'error') end
    busy = true
    for _, m in ipairs(view.messages or {}) do m.read = true end
    evidence = view
    show()
end

function Phone.close()
    if not Phone.isOpen then return end
    Phone.isOpen = false
    evidence = nil
    LocalPlayer.state:set(STATE_KEY, false, true)
    Screen.send('close')
    Screen.hide()
    Screen.blur()

    local ped, object, used = cache.ped, prop, anim
    prop = nil
    CreateThread(function()
        if used then
            -- the held pose is a stopped full-body loop: it has to go, or the player stays frozen in it
            StopAnimTask(ped, used.dict, used.idle, 4.0)
            StopAnimTask(ped, used.dict, used.enter, 4.0)
            if not IsEntityDead(ped) then
                TaskPlayAnim(ped, used.dict, used.exit, 4.0, 4.0, -1, 48, 0.0, false, false, false)
                Wait(700)
                StopAnimTask(ped, used.dict, used.exit, 2.0)
            end
            ClearPedSecondaryTask(ped)
            RemoveAnimDict(used.dict)
        end
        if object and DoesEntityExist(object) then DeleteEntity(object) end
    end)
end

RegisterNetEvent(cache.resource .. '/client/phone/use', function()
    if Phone.isOpen then Phone.close() else Phone.open() end
end)

RegisterNetEvent(cache.resource .. '/client/phone/reset', function()
    Phone.close()
    Jobs.reset()
end)

-- ===== what is picked on the phone ==============================================================

Screen.onMessage(function(msg)
    if msg.type == 'close' then
        Phone.close()
    elseif evidence and msg.type ~= 'gps' then
        return
    elseif msg.type == 'read' then
        Jobs.markRead(tonumber(msg.id))
    elseif msg.type == 'accept' then
        local result = lib.callback.await(cache.resource .. '/server/jobs/accept', false, tonumber(msg.offer))
        if result and result.ok then
            Screen.send('accepted')
        else
            Screen.send('notice', locale('error_' .. (result and result.error or 'busy'), result and result.seconds or 0))
        end
    elseif msg.type == 'decline' then
        local id = tonumber(msg.offer)
        lib.callback.await(cache.resource .. '/server/jobs/decline', false, id)
        for _, message in ipairs(Jobs.messages) do
            if message.offer and message.offer.id == id then message.offer = nil end
        end
        Phone.refresh()
    elseif msg.type == 'delete' then
        -- one text (id) or every text of a finished job (no id)
        local id = tonumber(msg.id)
        local gone = Jobs.delete(id)
        Phone.refresh()
        if gone == 0 then
            Screen.send('notice', locale('ui_nothing_done'))
        else
            Screen.send('notice', locale(gone == 1 and 'ui_deleted_one' or 'ui_deleted', gone))
        end
    elseif msg.type == 'gps' then
        if evidence then
            local spot = evidence.job and Config.Spots[evidence.job.spot]
            if spot then SetNewWaypoint(spot.coords.x, spot.coords.y) end
        else
            Jobs.gps()
        end
        Screen.send('notice', locale('ui_gps_set'))
    elseif msg.type == 'invite' then
        local result = lib.callback.await(cache.resource .. '/server/jobs/invite', false, tostring(msg.number or ''))
        if result and result.ok then
            Screen.send('notice', locale('ui_invite_sent'))
        else
            Screen.send('notice', locale('error_' .. (result and result.error or 'busy')))
        end
    elseif msg.type == 'destroy' then
        if evidence then return end
        if lib.callback.await(cache.resource .. '/server/phone/destroy', false) then
            Phone.close()
            Jobs.reset()
            notify('phone_destroyed', 'inform')
        end
    end
end)

-- ===== the phone in other players' hands ========================================================

local others = {} -- server id -> { prop, ped }
local watching = false

local function dropOther(serverId)
    local other = others[serverId]
    if other and other.prop and DoesEntityExist(other.prop) then DeleteEntity(other.prop) end
    others[serverId] = nil
end

local function watchOthers()
    if watching then return end
    watching = true
    CreateThread(function()
        while next(others) do
            local coords = GetEntityCoords(cache.ped)
            for serverId, other in pairs(others) do
                local player = GetPlayerFromServerId(serverId)
                local ped = player ~= -1 and GetPlayerPed(player) or 0
                local near = ped ~= 0 and #(coords - GetEntityCoords(ped)) <= cfg.propRange
                if other.prop and (not near or other.ped ~= ped or not DoesEntityExist(other.prop)) then
                    if DoesEntityExist(other.prop) then DeleteEntity(other.prop) end
                    other.prop, other.ped = nil, nil
                end
                if near and not other.prop then
                    other.prop = attachProp(ped, cfg.modelOff or cfg.model)
                    other.ped = ped
                    -- put away while the model was loading
                    if others[serverId] ~= other and other.prop then DeleteEntity(other.prop) end
                end
            end
            Wait(1000)
        end
        watching = false
    end)
end

AddStateBagChangeHandler(STATE_KEY, nil, function(bagName, _, value)
    local serverId = tonumber(bagName:match('^player:(%d+)$'))
    if not serverId or serverId == cache.serverId then return end
    if value then
        others[serverId] = others[serverId] or {}
        watchOthers()
    else
        dropOther(serverId)
    end
end)

AddEventHandler('onResourceStop', function(resource)
    if resource ~= cache.resource then return end
    if prop and DoesEntityExist(prop) then DeleteEntity(prop) end
    for serverId in pairs(others) do dropOther(serverId) end
    if Phone.isOpen then
        ClearPedTasksImmediately(cache.ped)
        LocalPlayer.state:set(STATE_KEY, false, true)
    end
end)
