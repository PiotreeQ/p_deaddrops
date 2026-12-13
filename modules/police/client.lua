--- The police side on an officer's screen: tips and trackers on the map, taking
--- a burner off a suspect, and reading a seized burner.

local EVENT = cache.resource .. '/client/police/'
local officer = false
local follows = {} -- server id of a tracked player -> { blip, stop }

local function notify(key, kind, ...)
    Bridge.Notify.showNotify(locale(key, ...), kind or 'inform')
end

local function label(blip, text)
    BeginTextCommandSetBlipName('STRING')
    AddTextComponentSubstringPlayerName(text)
    EndTextCommandSetBlipName(blip)
end

-- ===== tips =====================================================================================

RegisterNetEvent(EVENT .. 'alert', function(data)
    if type(data) ~= 'table' then return end
    PlaySoundFrontend(-1, 'Event_Start_Text', 'GTAO_FM_Events_Soundset', true)
    Bridge.Notify.showNotify(data.text, 'warning')
    if data.follow then
        local own = follows[data.follow]
        if own and DoesBlipExist(own.blip) then RemoveBlip(own.blip) end
        local c = data.coords or vec3(0.0, 0.0, 0.0)
        local blip = AddBlipForCoord(c.x, c.y, c.z)
        SetBlipSprite(blip, 480)
        SetBlipColour(blip, data.color)
        SetBlipScale(blip, data.scale)
        SetBlipFlashes(blip, true)
        label(blip, locale('blip_tracker'))
        follows[data.follow] = { blip = blip, stop = GetGameTimer() + data.time * 1000 }
        return
    end
    if not data.coords then return end
    local c = data.coords
    local area = AddBlipForRadius(c.x, c.y, c.z, 60.0)
    SetBlipColour(area, data.color)
    SetBlipAlpha(area, 110)
    local blip = AddBlipForCoord(c.x, c.y, c.z)
    SetBlipSprite(blip, data.sprite)
    SetBlipColour(blip, data.color)
    SetBlipScale(blip, data.scale)
    SetBlipFlashes(blip, true)
    label(blip, locale('blip_tip'))
    SetTimeout(data.time * 1000, function()
        if DoesBlipExist(blip) then RemoveBlip(blip) end
        if DoesBlipExist(area) then RemoveBlip(area) end
    end)
end)

RegisterNetEvent(EVENT .. 'follow', function(id, coords)
    local own = follows[id]
    if not own or not DoesBlipExist(own.blip) then return end
    SetBlipCoords(own.blip, coords.x, coords.y, coords.z)
end)

CreateThread(function()
    while true do
        Wait(2000)
        local now = GetGameTimer()
        for id, own in pairs(follows) do
            if now > own.stop then
                if DoesBlipExist(own.blip) then RemoveBlip(own.blip) end
                follows[id] = nil
            end
        end
    end
end)

-- ===== taking a burner ==========================================================================

local HANDS_UP = {
    { 'missminuteman_1ig_2', 'handsup_base' },
    { 'missminuteman_1ig_2', 'handsup_enter' },
    { 'random@mugging3', 'handsup_standing_base' },
    { 'random@arrests@busted', 'idle_a' },
    { 'mp_arresting', 'idle' },
}

local function handsUp(ped)
    for _, a in ipairs(HANDS_UP) do
        if IsEntityPlayingAnim(ped, a[1], a[2], 3) then return true end
    end
    return false
end

--- The server asks whether this player has their hands up or is cuffed (an officer wants their phone)
lib.callback.register(cache.resource .. '/client/police/handsUp', function()
    local ped = cache.ped
    return handsUp(ped) or IsPedCuffed(ped) or IsPedDeadOrDying(ped, true)
end)

local function canSeize(ped)
    if not officer then return false end
    if IsPedDeadOrDying(ped, true) or IsPedCuffed(ped) or handsUp(ped) then return true end
    local player = NetworkGetPlayerIndexFromPed(ped)
    if player == -1 then return false end
    local state = Player(GetPlayerServerId(player)).state
    return state.isCuffed or state.cuffed or state.handcuffed or state.isHandcuffed or state.isDead or state.dead
        or state.inLastStand or state.ziptied or false
end

local function seize(entity)
    local player = NetworkGetPlayerIndexFromPed(entity)
    if player == -1 then return end
    local target = GetPlayerServerId(player)
    local done = Bridge.Progress.Start({
        duration = Config.Police.seize.duration,
        label = locale('progress_seize'),
        anim = { dict = 'anim@gangops@facility@servers@bodysearch@', clip = 'player_search', flag = 49 },
        disable = { move = true, car = true, combat = true },
    })
    if not done then return end
    local result = lib.callback.await(cache.resource .. '/server/police/seize', false, target)
    if result and result.ok then
        notify('police_seized', 'success', result.number)
    else
        notify('police_' .. (result and result.error or 'busy'), 'error')
    end
end

local targetAdded = false

local function setOfficer(on)
    officer = on
    if on and not targetAdded then
        targetAdded = true
        Bridge.Target.addPlayer({
            {
                name = 'p_deaddrops/seize',
                label = locale('target_seize'),
                icon = 'fa-solid fa-mobile-screen-button',
                distance = Config.Police.seize.distance,
                canInteract = function(entity) return canSeize(entity) end,
                onSelect = function(data)
                    local entity = type(data) == 'table' and data.entity or data
                    seize(entity)
                end,
            },
        })
    end
end

RegisterNetEvent(EVENT .. 'officer', function(on)
    setOfficer(on == true)
end)

-- ===== reading a seized burner ==================================================================

RegisterNetEvent(EVENT .. 'evidence', function()
    local data = lib.callback.await(cache.resource .. '/server/police/evidence', false)
    if not data then return notify('police_not_officer', 'error') end
    Phone.openEvidence(data)
end)

AddEventHandler('onResourceStop', function(resource)
    if resource ~= cache.resource then return end
    for _, own in pairs(follows) do
        if DoesBlipExist(own.blip) then RemoveBlip(own.blip) end
    end
    if targetAdded then Bridge.Target.removePlayer({ 'p_deaddrops/seize' }) end
end)
