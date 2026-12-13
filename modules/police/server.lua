--- The police side: taking a burner off a suspect as evidence, and opening that evidence. Tips, dye packs and trackers come from Util.alertPolice.

local EVENT = cache.resource .. '/client/police/'
local evidence = {} -- officer identifier -> { { number, messages, suspect, job, time } }, newest first

-- ===== who is an officer ========================================================================
-- the client needs to know it for the target option on players

local known = {}

CreateThread(function()
    while not Bridge.Framework do Wait(100) end
    while true do
        local now = {}
        for _, id in ipairs(GetPlayers()) do
            id = tonumber(id)
            if Util.hasPoliceJob(id) then now[id] = true end
        end
        for id in pairs(now) do
            if not known[id] then TriggerClientEvent(EVENT .. 'officer', id, true) end
        end
        for id in pairs(known) do
            if not now[id] then TriggerClientEvent(EVENT .. 'officer', id, false) end
        end
        known = now
        Wait(10000)
    end
end)

AddEventHandler('playerDropped', function()
    known[source] = nil
end)

CreateThread(function()
    while not Bridge.Framework do Wait(100) end
    Bridge.Framework.registerItem(Config.Police.seize.item, function(source)
        TriggerClientEvent(EVENT .. 'evidence', source)
    end)
end)

-- ===== taking a burner ==========================================================================

--- Cuffed, dead or down: from the state bags the usual scripts set. Hands up is seen by the officer
local RESTRAINED = { 'isCuffed', 'cuffed', 'handcuffed', 'isHandcuffed', 'isDead', 'dead', 'inLastStand', 'isEscorted', 'ziptied' }

local function restrained(target)
    local state = Player(target).state
    for _, key in ipairs(RESTRAINED) do
        if state[key] then return true end
    end
    local ped = GetPlayerPed(target)
    return ped ~= 0 and GetEntityHealth(ped) <= 0
end

lib.callback.register(cache.resource .. '/server/police/seize', function(source, target)
    if not Util.rateLimit(source, 'seize', 3000) then return { error = 'busy' } end
    target = tonumber(target)
    if not Util.hasPoliceJob(source) then return { error = 'not_officer' } end
    if not target or target == source or not GetPlayerName(target) then return { error = 'far' } end
    local a, b = Util.coords(source), Util.coords(target)
    if not a or not b or #(a - b) > Config.Police.seize.distance + 1.5 then return { error = 'far' } end
    -- hands up or cuffed is asked from the suspect's own game, not taken from the officer's word
    if not restrained(target) then
        local ok, up = pcall(lib.callback.await, cache.resource .. '/client/police/handsUp', target)
        if not ok or up ~= true then return { error = 'not_restrained' } end
    end
    if not Util.hasItem(target, Config.Phone.item) then return { error = 'no_burner' } end

    local item = Config.Police.seize.item
    if not Bridge.Inventory.canCarryItem(source, item, 1) then return { error = 'no_space' } end

    -- what is on it right now: the texts from the suspect's own phone, the job from here
    local okMessages, messages = pcall(lib.callback.await, cache.resource .. '/client/phone/evidence', target)
    if not Bridge.Inventory.removeItem(target, Config.Phone.item, 1) then return { error = 'no_burner' } end

    local number = Util.number(target)
    local officer = tostring(Bridge.Framework.getUniqueId(source) or source)
    evidence[officer] = evidence[officer] or {}
    table.insert(evidence[officer], 1, {
        number = number,
        messages = okMessages and type(messages) == 'table' and messages or {},
        suspect = target,
        job = Jobs.evidence(target),
        time = os.date('%H:%M'),
    })
    while #evidence[officer] > 10 do table.remove(evidence[officer]) end

    Bridge.Inventory.addItem(source, item, 1, { description = locale('evidence_description', number) })
    -- the suspect's phone is gone: no more texts until they get a new one
    Jobs.burnQuiet(target)
    TriggerClientEvent(cache.resource .. '/client/phone/reset', target)
    Util.notify(target, 'phone_seized', 'error')
    return { ok = true, number = number }
end)

--- The last phone the officer took: its texts, and the job as it is now (the next stop moves on)
lib.callback.register(cache.resource .. '/server/police/evidence', function(source)
    if not Util.rateLimit(source, 'evidence', 1000) then return false end
    if not Util.hasPoliceJob(source) then return false end
    if not Util.hasItem(source, Config.Police.seize.item) then return false end
    local officer = tostring(Bridge.Framework.getUniqueId(source) or source)
    local list = evidence[officer]
    local e = list and list[1]
    if not e then return { number = '----', messages = {}, job = false } end
    local live = GetPlayerName(e.suspect) and Jobs.evidence(e.suspect)
    if live and e.job and live.id == e.job.id then e.job = live end
    if e.job and not live then e.job.gone = true end
    return { number = e.number, messages = e.messages, job = e.job, time = e.time }
end)
