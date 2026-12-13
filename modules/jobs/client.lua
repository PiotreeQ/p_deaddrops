--- Client side of the jobs: the text messages on the phone, the job in progress and its drop (the
--- container, the padlock, the target, the blip and the GPS). The server decides every step.
Jobs = {}
Jobs.messages = {} -- newest last: { id, from, time, title, body, offer?, job?, read }
Jobs.job = false   -- the job in progress, as the server sent it
Jobs.reputation = nil
Jobs.number = nil   -- this burner's number

local cfg = Config.Drops
local nextMessage = 0
local deadline = 0  -- GetGameTimer() when the job runs out
local warned = false
local blip, area = nil, nil

local function notify(key, kind, ...)
    Bridge.Notify.showNotify(locale(key, ...), kind or 'inform')
end
Jobs.notify = notify

local function clock()
    return ('%02d:%02d'):format(GetClockHours(), GetClockMinutes())
end

--- "Grove St, Davis" for a spot
function Jobs.place(index)
    local spot = Config.Spots[index]
    if not spot then return '?' end
    spot = spot.coords
    local street = GetStreetNameFromHashKey(GetStreetNameAtCoord(spot.x, spot.y, spot.z))
    local zone = GetLabelText(GetNameOfZone(spot.x, spot.y, spot.z))
    if zone == 'NULL' or zone == '' then return street end
    if street == '' then return zone end
    return ('%s, %s'):format(street, zone)
end

--- The name a contact goes by on the phone
function Jobs.contactName(contact)
    local c = contact and Config.Contacts[contact]
    return c and c.name or locale('ui_unknown')
end

-- ===== messages =================================================================================

local function offerText(offer)
    local place = Jobs.place(offer.spot)
    local body
    if offer.kind == 'invite' then
        return locale('sms_invite', offer.from, FormatMoney(offer.amount), offer.minutes)
    elseif offer.kind == 'courier' then
        body = locale('sms_courier', place, offer.minutes, FormatMoney(offer.amount))
    elseif offer.kind == 'duo' then
        body = locale('sms_duo', place, Config.Duo.sync, offer.minutes, FormatMoney(offer.amount))
    elseif offer.kind == 'buy' then
        body = locale('sms_buy', offer.count, offer.label, FormatMoney(offer.amount), place, offer.minutes)
    else
        body = locale('sms_sell', offer.count, offer.label, FormatMoney(offer.amount), place, offer.minutes)
    end
    if offer.condition then
        body = body .. ' ' .. locale('cond_' .. offer.condition, math.floor(Config.Risks.conditions.bonus * 100))
    end
    return body
end

local function add(message)
    nextMessage = nextMessage + 1
    message.id = nextMessage
    message.from = message.from or locale('ui_unknown')
    message.time = message.time or clock()
    message.read = false
    local list = Jobs.messages
    list[#list + 1] = message
    -- an old phone keeps the last 20, like the real ones
    while #list > 20 do table.remove(list, 1) end
end

--- The phone buzzes: a sound, and a note on the screen when the phone is open, or else a notification
local function buzz(from)
    Phone.refresh()
    local sound = Config.Phone.sound
    if sound then PlaySoundFrontend(-1, sound.name, sound.set, true) end
    if Phone.isOpen then
        Screen.send('notice', locale('ui_message_from', from or locale('ui_unknown')))
    else
        notify('phone_buzz')
    end
end

local function addOffer(offer)
    -- the time left is kept as a moment on our own clock
    offer.expiresAt = GetGameTimer() + (offer.left or 0) * 1000
    local title = offer.kind == 'invite' and locale('title_invite') or locale('title_' .. offer.kind)
    -- an offer turns into a job with the same id; an invite is about the runner's job
    add({ title = title, body = offerText(offer), offer = offer, job = offer.job or offer.id, from = Jobs.contactName(offer.contact) })
end

RegisterNetEvent(cache.resource .. '/client/jobs/offer', function(offer)
    if type(offer) ~= 'table' then return end
    addOffer(offer)
    buzz(Jobs.messages[#Jobs.messages].from)
end)

RegisterNetEvent(cache.resource .. '/client/jobs/offerGone', function(id)
    for _, message in ipairs(Jobs.messages) do
        if message.offer and message.offer.id == id then message.offer = nil end
    end
    Phone.refresh()
end)

RegisterNetEvent(cache.resource .. '/client/jobs/text', function(data)
    if type(data) ~= 'table' then return end
    local values = {}
    if data.spot then values[1] = Jobs.place(data.spot) end
    for _, v in ipairs(data.extra or {}) do values[#values + 1] = v end
    add({ title = locale('title_text'), body = locale(data.key, table.unpack(values)), from = Jobs.contactName(data.from), job = data.job })
    buzz(Jobs.messages[#Jobs.messages].from)
end)

RegisterNetEvent(cache.resource .. '/client/jobs/reputation', function(view)
    Jobs.reputation = view
    Phone.refresh()
end)

--- What the server knows when the phone opens: the offers still waiting (lost if the player
--- rejoined) are put back in the inbox
function Jobs.sync(view)
    Jobs.reputation = view.reputation
    Jobs.number = view.number
    local known = {}
    for _, message in ipairs(Jobs.messages) do
        if message.offer then known[message.offer.id] = message end
    end
    local alive = {}
    for _, offer in ipairs(view.offers or {}) do
        alive[offer.id] = true
        if not known[offer.id] then addOffer(offer) end
    end
    -- offers the server no longer has can't be answered (invites come and go on their own)
    for id, message in pairs(known) do
        if not alive[id] and message.offer.kind ~= 'invite' then message.offer = nil end
    end
    Jobs.set(view.job)
    if BigScoreClient then BigScoreClient.sync(view.bigScore) end
end

function Jobs.markRead(id)
    for _, message in ipairs(Jobs.messages) do
        if message.id == id then message.read = true end
    end
end

function Jobs.unread()
    local count = 0
    for _, message in ipairs(Jobs.messages) do
        if not message.read then count = count + 1 end
    end
    return count
end

local function liveOffer(m, now)
    return m.offer and m.offer.expiresAt and m.offer.expiresAt > now and m.offer.id or nil
end

--- A text about a job that is over: not the job in progress (a lookout's job has the runner's id)
--- and no offer that can still be answered. Other texts (new contacts, the big score) never are
local function finished(m, now)
    if not m.job or liveOffer(m, now) then return false end
    return not (Jobs.job and Jobs.job.id == m.job)
end

--- The list the phone page shows, newest first
function Jobs.list(messages)
    local list = {}
    local now = GetGameTimer()
    local own = messages == nil
    messages = messages or Jobs.messages
    for i = #messages, 1, -1 do
        local m = messages[i]
        list[#list + 1] = {
            id = m.id, from = m.from, time = m.time, title = m.title, body = m.body, read = m.read,
            offer = liveOffer(m, now), done = own and finished(m, now) or nil,
        }
    end
    return list
end

--- Deletes one text, or with `id` nil all the texts of finished jobs. Returns how many went
function Jobs.delete(id)
    local now = GetGameTimer()
    local kept, gone = {}, 0
    for _, m in ipairs(Jobs.messages) do
        if (id and m.id == id) or (not id and finished(m, now)) then
            gone = gone + 1
        else
            kept[#kept + 1] = m
        end
    end
    Jobs.messages = kept
    return gone
end

function Jobs.reset()
    Jobs.messages = {}
    Jobs.set(false)
end

-- ===== the job in progress ======================================================================

local STEP_KEYS = {
    take = { package = 'step_take_package', goods = 'step_take_goods', cash = 'step_take_cash' },
    leave = { package = 'step_leave_package', goods = 'step_leave_goods', cash = 'step_leave_cash' },
}

--- What the phone's job screen shows about a job (also a job of a seized phone)
function Jobs.describe(job, left)
    if not job then return false end
    local what
    if job.what == 'goods' then what = ('%sx %s'):format(job.count, job.label)
    elseif job.what == 'package' then what = job.count and job.count > 1 and tostring(job.count) or ''
    else what = FormatMoney(job.amount) end
    local step = locale(STEP_KEYS[job.action][job.what], what)
    if job.what == 'package' and job.count and job.count > 1 then step = locale('step_' .. job.action .. '_packages', job.count) end
    local note
    if job.kind == 'duo' then
        step = locale(job.step == 1 and 'step_duo_open' or 'step_duo_leave')
        if not job.partner then
            note = nil
        elseif job.waiting then
            note = locale('ui_wait_partner')
        elseif job.step == 1 then
            note = locale('ui_together', Config.Duo.sync)
        end
    end
    return {
        title = locale('title_' .. job.kind),
        from = Jobs.contactName(job.contact),
        step = step,
        place = Jobs.place(job.spot),
        left = left or math.max(0, math.floor(job.left or 0)),
        stop = job.step,
        code = job.locked and job.code or nil,
        tell = job.tell or nil,
        half = job.half or nil,
        note = note,
        condition = job.condition and locale('ui_cond_' .. job.condition) or nil,
        role = job.role and locale('ui_role_' .. job.role) or nil,
        partner = job.partner and ('555-' .. job.partner) or nil,
        invite = job.role == 'runner' and not job.partner or nil,
        -- in a duo job the one with the tail doesn't know: only the partner sees it
        tail = (job.kind ~= 'duo' and job.tail) or job.spotted or nil,
        gone = job.gone or nil,
    }
end

function Jobs.view()
    local job = Jobs.job
    if not job then return false end
    return Jobs.describe(job, math.max(0, math.floor((deadline - GetGameTimer()) / 1000)))
end

local function clearSpot()
    Drops.release('job')
    if blip then RemoveBlip(blip) blip = nil end
    if area then RemoveBlip(area) area = nil end
end

--- What the server needs to know about how it was done (conditions, a tail)
local function actInfo()
    local ped = cache.ped
    local last = GetVehiclePedIsIn(ped, true)
    local vehicle = last ~= 0 and #(GetEntityCoords(last) - GetEntityCoords(ped)) or 9999.0
    return {
        hour = GetClockHours(),
        inVehicle = cache.vehicle and true or false,
        vehicle = vehicle,
        mask = GetPedDrawableVariation(ped, 1) ~= 0,
        tailed = Risks and Risks.tailed() or false,
    }
end

--- Search the container or hide the thing in it: the server notes the start, then checks the end
local function useDrop(d)
    local job = Jobs.job
    if not job or d.busy then return end
    d.busy = true
    local started = lib.callback.await(cache.resource .. '/server/jobs/start', false)
    if not started or not started.ok then
        d.busy = false
        return notify('error_' .. (started and started.error or 'busy'), 'error')
    end

    if job.action == 'take' then Drops.showItem(d, job.what) end
    CreateThread(function() Drops.swing(d, 0.0, 1.0) end)
    local label = locale(job.action == 'take' and 'progress_take' or 'progress_leave')
    local done = Drops.work(d, cfg.duration[job.action], label)

    -- taken: gone from the container. Left: it lies there until the door is shut
    if done and job.action == 'take' then Drops.hideItem(d) end
    if done and job.action == 'leave' then Drops.showItem(d, job.what) end
    Drops.swing(d, 1.0, 0.0)
    Drops.hideItem(d)
    d.busy = false
    if not done then return end

    local result = lib.callback.await(cache.resource .. '/server/jobs/act', false, job.id, actInfo())
    if not result or not result.ok then
        notify('error_' .. (result and result.error or 'busy'), 'error')
    elseif result.waiting then
        notify('duo_waiting', 'inform', result.waiting)
    elseif result.half then
        notify('duo_half', 'inform')
    end
end

--- The padlock: the code from the text, then straight on to the search
local function unlock(d)
    local job = Jobs.job
    if not job or d.busy then return end
    d.busy = true
    local input = lib.inputDialog(locale('code_title'), {
        { type = 'input', label = locale('code_label'), placeholder = '0000', required = true, min = 4, max = 4 },
    })
    d.busy = false
    if not input or not input[1] then return end
    local result = lib.callback.await(cache.resource .. '/server/jobs/unlock', false, job.id, tostring(input[1]))
    if result and result.ok then
        PlaySoundFrontend(-1, 'Hack_Success', 'DLC_HEIST_BIOLAB_PREP_HACKING_SOUNDS', true)
        Drops.setLock(d, false)
        if Jobs.job then Jobs.job.locked = false end
        notify('code_ok', 'success')
        useDrop(d)
    elseif result and result.error == 'wrong_code' then
        PlaySoundFrontend(-1, 'Hack_Failed', 'DLC_HEIST_BIOLAB_PREP_HACKING_SOUNDS', true)
        notify('code_wrong', 'error', result.left)
    elseif result and result.error == 'jammed' then
        PlaySoundFrontend(-1, 'Hack_Failed', 'DLC_HEIST_BIOLAB_PREP_HACKING_SOUNDS', true)
        notify('code_jammed', 'error', result.seconds)
    else
        notify('error_' .. (result and result.error or 'busy'), 'error')
    end
end

local function showSpot(job)
    clearSpot()
    local spot = Config.Spots[job.spot]
    if not spot then return end
    local take = job.action == 'take'
    Drops.add('job', job.spot, {
        {
            label = locale('target_code'),
            icon = 'fa-solid fa-lock',
            canInteract = function() return Jobs.job and Jobs.job.locked and not Jobs.job.waiting end,
            onSelect = unlock,
        },
        {
            label = locale(take and 'target_take' or 'target_leave'),
            icon = take and 'fa-solid fa-magnifying-glass' or 'fa-solid fa-box',
            canInteract = function() return Jobs.job and not Jobs.job.locked and not Jobs.job.waiting end,
            onSelect = useDrop,
        },
    }, function(d)
        if Jobs.job and Jobs.job.locked then Drops.setLock(d, true) end
    end)

    local b = cfg.blip
    local c = spot.coords
    if b.radius and b.radius > 0 then
        -- an area somewhere around the spot, not the spot itself
        local angle, dist = math.random() * math.pi * 2, math.random() * b.radius * 0.7
        local x, y = c.x + math.cos(angle) * dist, c.y + math.sin(angle) * dist
        area = AddBlipForRadius(x, y, c.z, b.radius)
        SetBlipColour(area, b.color)
        SetBlipAlpha(area, 120)
        blip = AddBlipForCoord(x, y, c.z)
    else
        blip = AddBlipForCoord(c.x, c.y, c.z)
    end
    SetBlipSprite(blip, b.sprite)
    SetBlipColour(blip, b.color)
    SetBlipScale(blip, b.scale)
    SetBlipAsShortRange(blip, false)
    BeginTextCommandSetBlipName('STRING')
    AddTextComponentSubstringPlayerName(locale('blip_drop'))
    EndTextCommandSetBlipName(blip)

    if cfg.waypoint then Jobs.gps() end
end

function Jobs.gps()
    if not blip then return end
    local coords = GetBlipCoords(blip)
    SetNewWaypoint(coords.x, coords.y)
end

function Jobs.set(job)
    local old = Jobs.job
    Jobs.job = job or false
    if not job then
        clearSpot()
    else
        deadline = GetGameTimer() + (job.left or 0) * 1000
        if not old or old.id ~= job.id then warned = false end
        -- a new stop: a new spot. The same stop again (phone opened): leave it as it is
        if not old or old.id ~= job.id or old.step ~= job.step or old.spot ~= job.spot or not Drops.get('job') then
            -- the last stop's container stays until the player walks away
            Drops.release('job')
            showSpot(job)
        elseif old.locked ~= job.locked then
            local d = Drops.get('job')
            if d then Drops.setLock(d, job.locked) end
        end
    end
    if Risks then Risks.update(Jobs.job) end
    Phone.refresh()
end

RegisterNetEvent(cache.resource .. '/client/jobs/job', function(job)
    Jobs.set(type(job) == 'table' and job or false)
end)

-- one warning when time is almost up
CreateThread(function()
    while true do
        Wait(1000)
        if Jobs.job and not warned and deadline - GetGameTimer() < 60000 then
            warned = true
            notify('job_hurry', 'warning')
        end
    end
end)

-- ===== duo: what the partner sees ===============================================================

local marks = {} -- kind -> { blip, until = GetGameTimer() }

--- Police near your partner (a short-lived area, not the officer), or the car tailing your partner
RegisterNetEvent(cache.resource .. '/client/jobs/mark', function(data)
    if type(data) ~= 'table' or not data.coords then return end
    local c = data.coords
    local m = marks[data.kind]
    if m and DoesBlipExist(m.blip) then
        SetBlipCoords(m.blip, c.x, c.y, c.z)
    else
        local b
        if data.kind == 'police' then
            b = AddBlipForRadius(c.x, c.y, c.z, 60.0)
            SetBlipColour(b, 1)
            SetBlipAlpha(b, 140)
        else
            b = AddBlipForCoord(c.x, c.y, c.z)
            SetBlipSprite(b, 225)
            SetBlipColour(b, 1)
            SetBlipScale(b, 0.8)
            BeginTextCommandSetBlipName('STRING')
            AddTextComponentSubstringPlayerName(locale('blip_tail'))
            EndTextCommandSetBlipName(b)
        end
        m = { blip = b }
        marks[data.kind] = m
    end
    m['until'] = GetGameTimer() + (tonumber(data.seconds) or 10) * 1000
end)

CreateThread(function()
    while true do
        Wait(1000)
        for kind, m in pairs(marks) do
            if GetGameTimer() > m['until'] or not Jobs.job then
                if DoesBlipExist(m.blip) then RemoveBlip(m.blip) end
                marks[kind] = nil
            end
        end
    end
end)

AddEventHandler('onResourceStop', function(resource)
    if resource ~= cache.resource then return end
    for _, m in pairs(marks) do
        if DoesBlipExist(m.blip) then RemoveBlip(m.blip) end
    end
end)

-- ===== opening the package ======================================================================

RegisterNetEvent(cache.resource .. '/client/jobs/openPackage', function()
    local job = Jobs.job
    if not job or (job.kind ~= 'courier' and job.kind ~= 'duo') or job.step ~= 2 then
        return notify('package_sealed')
    end
    local answer = lib.alertDialog({
        header = locale('package_open_title'),
        content = locale('package_open_text'),
        centered = true,
        cancel = true,
    })
    if answer ~= 'confirm' then return end
    local done = Bridge.Progress.Start({
        duration = Config.Open.duration,
        label = locale('progress_open'),
        anim = { dict = 'mp_arresting', clip = 'a_uncuff', flag = 49 },
        disable = { car = true, combat = true },
    })
    if not done then return end
    local result = lib.callback.await(cache.resource .. '/server/jobs/open', false)
    if not result or not result.ok then
        return notify('error_' .. (result and result.error or 'busy'), 'error')
    end
    notify('package_cash', 'success', FormatMoney(result.cash or 0))
    if result.dye and Risks then Risks.dyePack() end
    if result.tracker then notify('package_tracker', 'error') end
end)

AddEventHandler('onResourceStop', function(resource)
    if resource == cache.resource then clearSpot() end
end)

-- ===== testing ==================================================================================

if Config.Debug then
    RegisterCommand('dropspot', function(_, args)
        local spot = Config.Spots[tonumber(args[1]) or 0]
        if not spot then return print(('/dropspot 1-%d'):format(#Config.Spots)) end
        local p = spot.coords
        SetEntityCoords(cache.ped, p.x, p.y, p.z, false, false, false, false)
        print(('spot %s (%s): %s'):format(args[1], spot.type, Jobs.place(tonumber(args[1]))))
    end, false)

    CreateThread(function()
        for i, spot in ipairs(Config.Spots) do
            local b = AddBlipForCoord(spot.coords.x, spot.coords.y, spot.coords.z)
            SetBlipSprite(b, 1)
            SetBlipScale(b, 0.6)
            SetBlipAsShortRange(b, true)
            BeginTextCommandSetBlipName('STRING')
            AddTextComponentSubstringPlayerName(('Drop %d (%s)'):format(i, spot.type))
            EndTextCommandSetBlipName(b)
        end
    end)
end
