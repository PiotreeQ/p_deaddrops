--- Offers and jobs. Offers come in as text messages from the contacts on the burner phone; an
--- accepted offer becomes a job with two stops. Every step is checked here: the stop, the distance,
--- the time spent at the spot, the lock code, the money and the items. The client only shows what
--- this side decided.
Jobs = {}

local EVENT = cache.resource .. '/client/jobs/'

local listeners = {} -- source -> { next = os.time() of the next offer, ping = os.time() the burner is heard next }
local offers = {}    -- source -> { [id] = offer }
local invites = {}   -- source -> { [id] = { runner = source, expires } }
local active = {}    -- runner source -> job
local partnerOf = {} -- partner (lookout) source -> runner source
local cooldowns = {} -- source -> os.time() when the next job can be taken
local nextId = 0

local function newId()
    nextId = nextId + 1
    return nextId
end

local function random(range)
    return math.random(range[1], range[2])
end

local function chance(percent)
    return math.random(100) <= (percent or 0)
end

local function bonus(source, contact)
    local level = Util.contactLevel(source, contact)
    return Config.Reputation.levels[level].bonus or 0.0
end

-- ===== heat =====================================================================================

local heat = {} -- spot -> { points, at = os.time() of the last change, rest = os.time() until burned }

local function heatOf(spot)
    local h = heat[spot]
    if not h then return 0 end
    local gone = math.floor((os.time() - h.at) / (Config.Heat.decay * 60))
    if gone > 0 then
        h.points = math.max(0, h.points - gone)
        h.at = h.at + gone * Config.Heat.decay * 60
    end
    return h.points
end

local function addHeat(spot)
    heatOf(spot)
    local h = heat[spot] or { points = 0, at = os.time() }
    heat[spot] = h
    h.points = h.points + Config.Heat.add
    if h.points >= Config.Heat.burn then
        h.rest = os.time() + Config.Heat.rest * 60
        h.points = 0
    end
end

--- A burned spot is left out of new jobs for a while
local function burned(spot)
    local h = heat[spot]
    return h and h.rest and h.rest > os.time() or false
end

--- Spots a new job can use. `except`: spots it already has
local function freeSpots(...)
    local skip = {}
    for _, i in pairs({ ... }) do skip[i] = true end
    local list = {}
    for i in ipairs(Config.Spots) do
        if not skip[i] and not burned(i) and not (BigScore and BigScore.spot() == i) then list[#list + 1] = i end
    end
    return list
end

--- A spot within `distance` of spot `a`, else the closest one to that range. `...`: spots to leave out
local function pickSecondSpot(a, distance, ...)
    local from = Config.Spots[a].coords
    local fits, best, bestGap = {}, nil, math.huge
    for _, i in ipairs(freeSpots(a, ...)) do
        local d = Util.flatDistance(from, Config.Spots[i].coords)
        if d >= distance[1] and d <= distance[2] then fits[#fits + 1] = i end
        local gap = d < distance[1] and distance[1] - d or d - distance[2]
        if gap < bestGap then best, bestGap = i, gap end
    end
    return #fits > 0 and fits[math.random(#fits)] or best
end

-- ===== texts ====================================================================================

--- A text on the burner: `key` in locales. `spot` (if any) becomes a street name on the client and is
--- the first value in the text, `extra` the ones after it. On a job, a text may get the police called
--- `job`: the id of the job the text is about, so the phone can clear the texts of finished jobs
local heard = {} -- source -> os.time() of the last burner call to the police

--- The burner of a player on a job is heard (a text comes in, the phone is opened, now and then):
--- a chance of a dispatch call at the player, at most one per Config.Police.signal.cooldown
local function signal(source)
    local cfg = Config.Police.signal
    if not cfg or not (active[source] or partnerOf[source]) then return end
    local now = os.time()
    if (heard[source] or 0) + cfg.cooldown > now then return end
    if math.random(100) > cfg.chance then return end
    heard[source] = now
    Util.dispatch(source, 'signal')
end

local function text(source, key, from, spot, extra, job)
    TriggerClientEvent(EVENT .. 'text', source, { key = key, from = from, spot = spot, extra = extra, job = job })
    signal(source)
end
Jobs.text = text

-- ===== offers ===================================================================================

--- The entries of a job type the player may get right now
local function allowedEntries(kind, level)
    if Util.police() < (Config.Police.minimum[kind] or 0) then return {} end
    local list = {}
    for i, entry in ipairs(Config.Jobs[kind] or {}) do
        if entry.level <= level and (not entry.item or Util.item(entry.item)) then list[#list + 1] = i end
    end
    return list
end

local function newCode()
    return ('%04d'):format(math.random(0, 9999))
end

--- Why a contact has no job for this player right now (for /dropoffer)
local function whyNoOffer(source, name)
    local contact = Config.Contacts[name]
    local level = Util.contactLevel(source, name)
    local reasons = {}
    for _, kind in ipairs(contact.kinds) do
        local need = Config.Police.minimum[kind] or 0
        if Util.police() < need then
            reasons[#reasons + 1] = ('%s needs %d police on duty, there are %d'):format(kind, need, Util.police())
        else
            local missing = {}
            for _, entry in ipairs(Config.Jobs[kind] or {}) do
                if entry.level <= level and entry.item and not Util.item(entry.item) then
                    missing[#missing + 1] = type(entry.item) == 'table' and table.concat(entry.item, '/') or entry.item
                end
            end
            if #missing > 0 then
                reasons[#reasons + 1] = ('%s (level %d): no such item on this server: %s'):format(kind, level, table.concat(missing, ', '))
            else
                reasons[#reasons + 1] = ('%s: nothing at level %d'):format(kind, level)
            end
        end
    end
    if #freeSpots() < 2 then reasons[#reasons + 1] = 'not enough free spots' end
    return table.concat(reasons, '; ')
end

local function makeOffer(source, only)
    local spots = freeSpots()
    if #spots < 2 then return nil end

    -- one of the contacts that talk to the player, with a job it can give right now.
    -- `only` (testing): just this contact, even one that is still locked
    local choices = {}
    for name, contact in pairs(Config.Contacts) do
        if (only and name == only) or (not only and Util.contactKnown(source, name)) then
            local level = Util.contactLevel(source, name)
            for _, kind in ipairs(contact.kinds) do
                local entries = allowedEntries(kind, level)
                if #entries > 0 then choices[#choices + 1] = { contact = name, kind = kind, entries = entries, level = level } end
            end
        end
    end
    if #choices == 0 then return nil end

    local pick = choices[math.random(#choices)]
    local index = pick.entries[math.random(#pick.entries)]
    local entry = Config.Jobs[pick.kind][index]
    local a = spots[math.random(#spots)]
    if pick.kind == 'duo' then
        -- a duo job has two boxes close together at the start, one for each player:
        -- start at a spot that has another one close enough, if there is any
        local paired = {}
        for _, i in ipairs(spots) do
            for _, j in ipairs(spots) do
                if i ~= j and Util.flatDistance(Config.Spots[i].coords, Config.Spots[j].coords) <= Config.Duo.split[2] then
                    paired[#paired + 1] = i
                    break
                end
            end
        end
        if #paired > 0 then a = paired[math.random(#paired)] end
    end
    local a2 = pick.kind == 'duo' and pickSecondSpot(a, Config.Duo.split) or nil
    if pick.kind == 'duo' and not a2 then return nil end
    local b = pickSecondSpot(a, entry.distance, a2)
    if not b then return nil end
    local offer = {
        id = newId(),
        contact = pick.contact,
        kind = pick.kind,
        entry = index,
        a = a,
        a2 = a2,
        b = b,
        minutes = entry.minutes,
        expires = os.time() + Config.Offers.expire * 60,
    }

    local extra = bonus(source, pick.contact)
    if pick.kind == 'courier' or pick.kind == 'duo' then
        offer.amount = math.floor(random(entry.pay) * (1.0 + extra))
        offer.count = entry.count or 1
    else
        local item = Util.item(entry.item)
        offer.item, offer.label = item.name, item.label
        offer.count = random(entry.count)
        if pick.kind == 'buy' then
            -- a better name gets a better price
            offer.amount = math.floor(entry.price * offer.count * (1.0 - extra))
        else
            offer.amount = math.floor(entry.price * offer.count * (1.0 + extra))
        end
    end

    -- a bonus for doing it a certain way: only on jobs that pay the player
    local c = Config.Risks.conditions
    if pick.kind ~= 'buy' and chance(c.chance) and #c.list > 0 then
        offer.condition = c.list[math.random(#c.list)]
    end

    -- a padlock on one of the stops
    if pick.level >= Config.Codes.level and chance(Config.Codes.chance) then
        offer.codes = { [math.random(2)] = newCode() }
    end
    -- a duo job: both boxes at the start always have one, and only the partner gets its code
    if pick.kind == 'duo' then
        offer.codes = offer.codes or {}
        offer.codes[1], offer.codes[3] = newCode(), newCode()
        offer.count = 2
    end
    return offer
end

--- What the phone gets about an offer. Spot B stays a secret until the first stop is done
local function offerView(offer)
    return {
        id = offer.id, kind = offer.kind, contact = offer.contact, spot = offer.a, minutes = offer.minutes,
        amount = offer.amount, count = offer.count, label = offer.label, condition = offer.condition,
        left = offer.expires - os.time(),
    }
end

local function sendOffer(source)
    local own = offers[source]
    if not own then
        own = {}
        offers[source] = own
    end
    local count = 0
    for _ in pairs(own) do count = count + 1 end
    if count >= Config.Offers.max then return end

    local offer = makeOffer(source)
    if not offer then return end
    own[offer.id] = offer
    TriggerClientEvent(EVENT .. 'offer', source, offerView(offer))
end

--- The player opened a burner phone: from now on offers come in while they carry one
function Jobs.listen(source)
    signal(source)
    if listeners[source] then return end
    listeners[source] = { next = os.time() + Config.Offers.first, ping = os.time() + Config.Police.signal.every }
end

function Jobs.listening(source)
    return listeners[source] ~= nil
end

function Jobs.listenerList()
    local list = {}
    for id in pairs(listeners) do list[#list + 1] = id end
    return list
end

-- ===== jobs =====================================================================================

-- what happens at each stop: { action at the spot, what changes hands }
local STEPS = {
    courier = { { 'take', 'package' }, { 'leave', 'package' } },
    duo = { { 'take', 'package' }, { 'leave', 'package' } },
    buy = { { 'leave', 'cash' }, { 'take', 'goods' } },
    sell = { { 'leave', 'goods' }, { 'take', 'cash' } },
}

local function spotOf(job)
    return job.step == 1 and job.a or job.b
end

--- The spot a player works at: in a duo job the partner has the second box at the start
local function spotFor(job, lookout)
    if job.kind == 'duo' and job.step == 1 and lookout then return job.a2 end
    return spotOf(job)
end

--- Which padlock a player has in front of them: 1 or 2 by stop, 3 = the partner's box of a duo job
local function lockKey(job, lookout)
    if job.kind == 'duo' and job.step == 1 and lookout then return 3 end
    return job.step
end

local function roleOf(lookout)
    return lookout and 'lookout' or 'runner'
end

--- What the client needs to show and do the job. `lookout` = the view of the duo partner
local function jobView(job, lookout)
    local step = STEPS[job.kind][job.step]
    local key = lockKey(job, lookout)
    local code = job.codes and job.codes[key]
    local duo = job.kind == 'duo'
    local view = {
        id = job.id, kind = job.kind, contact = job.contact, step = job.step, action = step[1], what = step[2],
        spot = spotFor(job, lookout),
        amount = job.amount, count = job.count, label = job.label, condition = job.condition,
        code = code, locked = code ~= nil and not job.unlocked[key] or false,
        -- the tail and the ambush come for the runner. In a duo job only the partner is told about the tail
        tail = not lookout and job.tail and job.step == 2 or false,
        ambush = not lookout and job.ambush and job.step == 2 or false,
        left = job.deadline - os.time(),
    }
    if duo then
        local me = roleOf(lookout)
        view.role = me
        view.partner = lookout and Util.number(job.runner) or (job.partner and Util.number(job.partner)) or nil
        -- the code of your own box comes from your partner, the phone shows the one you read out to them
        view.code = nil
        if job.step == 1 and job.partner then
            view.tell = job.codes[lookout and 1 or 3]
        elseif job.step == 2 and job.codes[2] and not job.unlocked[2] then
            view.half = lookout and ('--' .. job.codes[2]:sub(3, 4)) or (job.codes[2]:sub(1, 2) .. '--')
        end
        view.waiting = (job.step == 1 and job.keys[me] ~= nil) or (job.step == 2 and job.dropped[me]) or false
        view.spotted = lookout and job.tail and job.step == 2 and job.tailNet ~= nil or false
    end
    return view
end

local function sendJob(source)
    local job = active[source]
    TriggerClientEvent(EVENT .. 'job', source, job and jobView(job) or false)
    if job and job.partner then
        TriggerClientEvent(EVENT .. 'job', job.partner, jobView(job, true))
    end
end

--- The job a player is part of: as the runner, or as the lookout of someone's duo job
local function jobOf(source)
    if active[source] then return active[source], false end
    local runner = partnerOf[source]
    if runner and active[runner] then return active[runner], true end
    return nil
end

local function leavePartner(job, key)
    local partner = job.partner
    if not partner then return end
    partnerOf[partner] = nil
    job.partner = nil
    -- the boxes at the start wait for the next partner
    job.keys = {}
    if job.unlocked then job.unlocked[3] = nil end
    TriggerClientEvent(EVENT .. 'job', partner, false)
    if key then text(partner, key, job.contact, nil, nil, job.id) end
end

--- Both players of a duo job (the partner may be missing)
local function crew(job)
    return { job.runner, job.partner }
end

local function pay(source, amount)
    if amount > 0 then Bridge.Framework.addMoney(source, Config.Account, math.floor(amount)) end
end

local function finish(source, result, key)
    local job = active[source]
    if not job then return end
    active[source] = nil
    cooldowns[source] = os.time() + Config.Offers.cooldown

    if result == 'done' then
        local amount = job.amount
        if job.opened then amount = amount * Config.Open.pay end
        if job.bonus then amount = amount * (1.0 + Config.Risks.conditions.bonus) end
        if job.kind == 'duo' and job.partner then
            local share = amount * Config.Duo.share
            pay(job.partner, share)
            amount = amount - share
            Util.addReputation(job.partner, Config.Reputation.done, 'done', job.contact)
            cooldowns[job.partner] = os.time() + Config.Offers.cooldown
            text(job.partner, 'sms_partner_paid', job.contact, nil, { FormatMoney(share) }, job.id)
        end
        -- the goods and the cash of buy and sell jobs changed hands at the stops already
        if job.kind == 'courier' or job.kind == 'duo' then pay(source, amount) end
        local points = Config.Reputation.done + (job.opened and Config.Open.reputation or 0)
        Util.addReputation(source, points, 'done', job.contact)
        text(source, key or (job.opened and 'sms_opened' or (job.bonus and 'sms_done_bonus' or 'sms_done')), job.contact, nil, nil, job.id)
        TriggerEvent('p_deaddrops:jobDone', source, job.kind, job.amount)
    else
        -- the packages of a courier job are no good to anyone now
        if job.kind == 'courier' and job.step == 2 then
            local count = Util.hasItem(source, Config.Package, job.count) and job.count or 1
            pcall(Bridge.Inventory.removeItem, source, Config.Package, count)
        elseif job.kind == 'duo' and job.step == 2 then
            for _, who in pairs(crew(job)) do
                if Util.hasItem(who, Config.Package, 1) then pcall(Bridge.Inventory.removeItem, who, Config.Package, 1) end
            end
        end
        Util.addReputation(source, Config.Reputation.failed, 'failed', job.contact)
        local reason = key or (result == 'destroyed' and 'sms_burned' or 'sms_failed')
        text(source, reason, job.contact, nil, nil, job.id)
        if job.partner then
            Util.addReputation(job.partner, Config.Reputation.failed, 'failed', job.contact)
        end
        TriggerEvent('p_deaddrops:jobFailed', source, job.kind)
    end
    TriggerClientEvent(EVENT .. 'job', source, false)
    leavePartner(job, result ~= 'done' and 'sms_partner_failed' or nil)
end

--- Rolls what may go wrong on this job, sends the code of the first stop
local function begin(source, job)
    local r = Config.Risks
    job.sting = chance(r.sting.chance)
    job.ambush = chance(r.ambush.chance)
    job.tail = chance(r.tail.chance)
    -- a duo job: the codes go out once there is a partner, each one gets the other's
    if job.kind ~= 'duo' and job.codes and job.codes[1] then
        text(source, 'sms_code', job.contact, nil, { job.codes[1] }, job.id)
    end
end

--- A partner joined a duo job: where their box is, and the code each one reads out to the other
local function duoStart(job)
    text(job.partner, 'sms_duo_start', job.contact, job.a2, { Config.Duo.sync }, job.id)
    text(job.partner, 'sms_duo_codes', job.contact, nil, { job.codes[1] }, job.id)
    text(job.runner, 'sms_duo_codes', job.contact, nil, { job.codes[3] }, job.id)
end

lib.callback.register(cache.resource .. '/server/jobs/accept', function(source, id)
    if not Util.rateLimit(source, 'accept', 1000) then return { error = 'busy' } end
    id = tonumber(id)
    if jobOf(source) then return { error = 'active' } end
    -- a short break after each job (not while testing with Config.Debug)
    if not Config.Debug and cooldowns[source] and cooldowns[source] > os.time() then
        return { error = 'cooldown', seconds = cooldowns[source] - os.time() }
    end
    if not Util.hasItem(source, Config.Phone.item) then return { error = 'gone' } end

    -- an invite to keep watch on someone's duo job
    local invite = invites[source] and invites[source][id]
    if invite then
        invites[source][id] = nil
        local job = active[invite.runner]
        if invite.expires < os.time() or not job or job.partner or job.id ~= invite.job then return { error = 'gone' } end
        job.partner = source
        partnerOf[source] = invite.runner
        text(invite.runner, 'sms_partner_in', job.contact, nil, { Util.number(source) }, job.id)
        if job.step == 1 then duoStart(job) end
        sendJob(invite.runner)
        return { ok = true }
    end

    local offer = offers[source] and offers[source][id]
    if not offer or offer.expires < os.time() then return { error = 'gone' } end
    if Util.police() < (Config.Police.minimum[offer.kind] or 0) then return { error = 'police' } end

    offers[source][offer.id] = nil
    local job = {
        id = offer.id, contact = offer.contact, kind = offer.kind, entry = offer.entry, step = 1,
        a = offer.a, a2 = offer.a2, b = offer.b,
        amount = offer.amount, count = offer.count, item = offer.item, label = offer.label,
        condition = offer.condition, codes = offer.codes, unlocked = {}, tries = 0, started = {},
        keys = {}, dropped = {}, -- duo: which boxes are open at the start, which halves are left at the end
        deadline = os.time() + offer.minutes * 60, runner = source,
    }
    active[source] = job
    begin(source, job)
    sendJob(source)
    if job.kind == 'duo' then text(source, 'sms_duo_invite', job.contact, nil, { Util.number(source) }, job.id) end
    return { ok = true }
end)

lib.callback.register(cache.resource .. '/server/jobs/decline', function(source, id)
    id = tonumber(id)
    if offers[source] then offers[source][id] = nil end
    local invite = invites[source] and invites[source][id]
    if invite then
        invites[source][id] = nil
        local job = active[invite.runner]
        if job then text(invite.runner, 'sms_partner_no', job.contact, nil, nil, job.id) end
    end
    return true
end)

--- The runner of a duo job sends it to a partner's number
lib.callback.register(cache.resource .. '/server/jobs/invite', function(source, number)
    if not Util.rateLimit(source, 'invite', 3000) then return { error = 'busy' } end
    local job = active[source]
    if not job or job.kind ~= 'duo' then return { error = 'gone' } end
    if job.partner then return { error = 'has_partner' } end
    local target = Util.numberOwner(tostring(number or ''))
    if not target or target == source or not Jobs.listening(target) or not Util.hasItem(target, Config.Phone.item) then
        return { error = 'no_number' }
    end
    if jobOf(target) then return { error = 'partner_busy' } end
    local id = newId()
    invites[target] = invites[target] or {}
    invites[target][id] = { runner = source, job = job.id, expires = os.time() + Config.Duo.invite }
    TriggerClientEvent(EVENT .. 'offer', target, {
        id = id, job = job.id, kind = 'invite', contact = job.contact, from = Util.number(source),
        amount = math.floor(job.amount * Config.Duo.share), minutes = math.max(1, math.floor((job.deadline - os.time()) / 60)),
        left = Config.Duo.invite,
    })
    return { ok = true }
end)

--- The lock at the stop: the code from the text
lib.callback.register(cache.resource .. '/server/jobs/unlock', function(source, id, code)
    local job, lookout = jobOf(source)
    if not job or job.id ~= tonumber(id) then return { error = 'gone' } end
    if not Util.rateLimit(source, 'unlock', 1500) then return { error = 'busy' } end
    local key = lockKey(job, lookout)
    local want = job.codes and job.codes[key]
    if not want or job.unlocked[key] then return { ok = true } end
    if job.jammed and job.jammed > os.time() then return { error = 'jammed', seconds = job.jammed - os.time() } end

    local coords = Util.coords(source)
    local spot = Config.Spots[spotFor(job, lookout)].coords
    if not coords or Util.flatDistance(coords, spot) > Config.Drops.distance + 3.0 then return { error = 'far' } end

    if tostring(code) == want then
        job.unlocked[key] = true
        job.tries = 0
        sendJob(job.runner)
        return { ok = true }
    end
    job.tries = job.tries + 1
    if job.tries >= Config.Codes.tries then
        job.tries = 0
        job.jammed = os.time() + Config.Codes.lockout
        Util.dispatch(source)
        Util.alertPolice(spot, 'alert_alarm')
        return { error = 'jammed', seconds = Config.Codes.lockout }
    end
    return { error = 'wrong_code', left = Config.Codes.tries - job.tries }
end)

--- A duo job needs both players, and each does their own part only once
local function duoReady(job, lookout)
    if job.kind ~= 'duo' then return true end
    if not job.partner then return false, 'no_partner' end
    local me = roleOf(lookout)
    if (job.step == 1 and job.keys[me]) or (job.step == 2 and job.dropped[me]) then return false, 'waiting' end
    return true
end

--- The player starts searching or hiding at the spot: the time is kept, so a client can't skip it
lib.callback.register(cache.resource .. '/server/jobs/start', function(source)
    local job, lookout = jobOf(source)
    if not job or not Util.rateLimit(source, 'start', 1000) then return { error = 'gone' } end
    local coords = Util.coords(source)
    local spot = Config.Spots[spotFor(job, lookout)].coords
    if not coords or Util.flatDistance(coords, spot) > Config.Drops.distance + 3.0 then return { error = 'far' } end
    local key = lockKey(job, lookout)
    if job.codes and job.codes[key] and not job.unlocked[key] then return { error = 'locked' } end
    local ok, err = duoReady(job, lookout)
    if not ok then return { error = err } end
    job.started[source] = GetGameTimer()
    return { ok = true }
end)

--- Rolls whether someone saw the player at the spot and called it in. Hot spots get more calls
local function witness(source, job, spot)
    local entry = Config.Jobs[job.kind][job.entry]
    local odds = (entry.alert or 0) + heatOf(spot) * Config.Heat.alert
    if chance(odds) then Util.dispatch(source) end
end

--- Whether the player did it the way the contact asked (bonus pay). `info` comes from the client
--- Whether the bonus condition was met. On foot and the mask are checked here on the server; the
--- time of day only the client knows (the server has no game clock), so that one is its word
local function conditionMet(job, info, source)
    if not job.condition then return false end
    info = type(info) == 'table' and info or {}
    local ped = source and GetPlayerPed(source) or 0
    if job.condition == 'night' then
        local hour = tonumber(info.hour) or 12
        return hour >= 21 or hour < 5
    elseif job.condition == 'foot' then
        if ped == 0 or GetVehiclePedIsIn(ped, false) ~= 0 then return false end
        local last = GetVehiclePedIsIn(ped, true)
        if last == 0 or not DoesEntityExist(last) then return true end
        return #(GetEntityCoords(last) - GetEntityCoords(ped)) >= Config.Risks.conditions.footRange
    elseif job.condition == 'mask' then
        return ped ~= 0 and GetPedDrawableVariation(ped, 1) ~= 0
    end
    return false
end

--- The tail car of a job as the server sees it, or nil
local function tailCar(job)
    if not job.tailNet then return nil end
    local car = NetworkGetEntityFromNetworkId(job.tailNet)
    if not car or car == 0 or not DoesEntityExist(car) then return nil end
    return car
end

--- The police get a tip about the second stop: the contact was working with them
local function sting(source, job)
    local spot = Config.Spots[job.b].coords
    local level = Util.contactLevel(source, job.contact)
    local hints = Config.Risks.sting.hint
    if chance(hints[math.min(level, #hints)] or 0) then
        text(source, 'sms_sting_hint', job.contact, nil, nil, job.id)
    end
    SetTimeout(Config.Risks.sting.delay * 1000, function()
        if active[source] == job and job.step == 2 then
            Util.alertPolice(spot, 'alert_tip', nil, math.max(1, math.floor((job.deadline - os.time()) / 60)))
        end
    end)
end

--- Moves the job on, or finishes it. Returns the error key, or nil when it worked
local function act(source, job, info)
    local step = STEPS[job.kind][job.step]
    local action, what = step[1], step[2]

    if what == 'package' and action == 'take' then
        if not Bridge.Inventory.canCarryItem(source, Config.Package, job.count) then return 'no_space' end
        Bridge.Inventory.addItem(source, Config.Package, job.count)
    elseif what == 'package' then
        if not Util.hasItem(source, Config.Package, job.count) then return 'no_package' end
        if not Bridge.Inventory.removeItem(source, Config.Package, job.count) then return 'no_package' end
    elseif what == 'cash' and action == 'leave' then
        if not Bridge.Framework.removeMoney(source, Config.Account, job.amount) then return 'no_money' end
    elseif what == 'cash' then
        local amount = job.amount
        if conditionMet(job, info, source) then
            job.bonus = true
            amount = amount * (1.0 + Config.Risks.conditions.bonus)
        end
        pay(source, amount)
        job.paid = true
    elseif action == 'leave' then
        if not Bridge.Inventory.removeItem(source, job.item, job.count) then return 'no_goods' end
    else
        if not Bridge.Inventory.canCarryItem(source, job.item, job.count) then return 'no_space' end
        Bridge.Inventory.addItem(source, job.item, job.count)
    end

    witness(source, job, spotOf(job))
    addHeat(spotOf(job))
    if job.step == 1 then
        job.step = 2
        text(source, 'sms_' .. job.kind .. '_next', job.contact, job.b, nil, job.id)
        if job.codes and job.codes[2] then text(source, 'sms_code', job.contact, nil, { job.codes[2] }, job.id) end
        if job.tail then text(source, 'sms_tail', job.contact, nil, nil, job.id) end
        if job.sting then sting(source, job) end
        sendJob(source)
    else
        if job.kind == 'courier' and conditionMet(job, info, source) then job.bonus = true end
        finish(source, 'done')
    end
end

--- A duo job. Stop 1: both boxes have to open within Config.Duo.sync seconds of each other, then
--- each player has a half. Stop 2: both halves have to be left at the drop.
--- Returns the error key, or nil and what the client should say
local function actDuo(source, job, lookout, info)
    local me = roleOf(lookout)
    local other = lookout and 'runner' or 'lookout'
    local spot = spotFor(job, lookout)

    if job.step == 1 then
        if not Bridge.Inventory.canCarryItem(source, Config.Package, 1) then return 'no_space' end
        witness(source, job, spot)
        addHeat(spot)
        local at = os.time()
        job.keys[me] = at
        if not job.keys[other] then
            -- the other box has a few seconds, then both shut again
            SetTimeout(Config.Duo.sync * 1000, function()
                if active[job.runner] ~= job or job.step ~= 1 or job.keys[me] ~= at or job.keys[other] then return end
                job.keys = {}
                for _, who in pairs(crew(job)) do text(who, 'sms_duo_sync', job.contact, nil, nil, job.id) end
                sendJob(job.runner)
            end)
            sendJob(job.runner)
            return nil, { waiting = Config.Duo.sync }
        end

        -- both open in time: a half for each
        for _, who in pairs(crew(job)) do
            if Bridge.Inventory.canCarryItem(who, Config.Package, 1) then Bridge.Inventory.addItem(who, Config.Package, 1) end
        end
        job.keys = {}
        job.step = 2
        for _, who in pairs(crew(job)) do text(who, 'sms_duo_next', job.contact, job.b, nil, job.id) end
        if job.codes[2] then
            text(job.runner, 'sms_code_half', job.contact, nil, { job.codes[2]:sub(1, 2) .. '--' }, job.id)
            text(job.partner, 'sms_code_half', job.contact, nil, { '--' .. job.codes[2]:sub(3, 4) }, job.id)
        end
        if job.sting then sting(job.runner, job) end
        sendJob(job.runner)
        return nil
    end

    -- stop 2: leave your half
    if not Util.hasItem(source, Config.Package, 1) or not Bridge.Inventory.removeItem(source, Config.Package, 1) then
        return 'no_package'
    end
    witness(source, job, spot)
    job.dropped[me] = true
    if job.dropped[other] then
        addHeat(spot)
        if conditionMet(job, info, source) then job.bonus = true end
        finish(job.runner, 'done')
        return nil
    end
    sendJob(job.runner)
    return nil, { half = true }
end

lib.callback.register(cache.resource .. '/server/jobs/act', function(source, id, info)
    local job, lookout = jobOf(source)
    if not job or job.id ~= tonumber(id) then return { error = 'gone' } end
    if not Util.rateLimit(source, 'act', 1500) then return { error = 'busy' } end
    if job.deadline < os.time() then
        finish(job.runner, 'failed')
        return { error = 'gone' }
    end

    local coords = Util.coords(source)
    local spot = Config.Spots[spotFor(job, lookout)].coords
    if not coords or Util.flatDistance(coords, spot) > Config.Drops.distance + 3.0 then return { error = 'far' } end
    local ready, why = duoReady(job, lookout)
    if not ready then return { error = why } end

    -- the searching or hiding had to really take place
    local step = STEPS[job.kind][job.step]
    local needed = (Config.Drops.duration[step[1]] or 0) * 0.8
    local started = job.started[source]
    if not started or GetGameTimer() - started < needed then return { error = 'busy' } end
    job.started[source] = nil

    -- led the tail right to the second stop: the client says so, or the server sees the car close
    if job.step == 2 and job.tail and not lookout then
        local tailed = type(info) == 'table' and info.tailed == true
        local car = tailCar(job)
        if car and #(GetEntityCoords(car) - coords) < Config.Risks.tail.near then tailed = true end
        if tailed then
            finish(job.runner, 'failed', 'sms_tailed')
            return { error = 'gone' }
        end
    end

    local err, extra
    if job.kind == 'duo' then
        err, extra = actDuo(source, job, lookout, info)
    else
        err = act(source, job, info)
    end
    if err then return { error = err } end
    local result = { ok = true }
    for k, v in pairs(extra or {}) do result[k] = v end
    return result
end)

--- The tail was lost: no more trouble at the second stop
lib.callback.register(cache.resource .. '/server/jobs/lost', function(source)
    local job = active[source]
    if job and job.tail then
        -- the server checks it: the car is gone or wrecked, its driver is down, or it is far behind
        local car = tailCar(job)
        if car then
            local driver = GetPedInVehicleSeat(car, -1)
            local down = GetEntityHealth(car) <= 0 or driver == 0 or GetEntityHealth(driver) <= 0
            local me = Util.coords(source)
            if not down and me and #(GetEntityCoords(car) - me) < Config.Risks.tail.lose * 0.8 then return false end
        elseif not job.tailNet then
            return false
        end
        job.tail = false
        job.tailNet = nil
        text(source, 'sms_tail_lost', job.contact, nil, nil, job.id)
        if job.partner then text(job.partner, 'sms_tail_lost', job.contact, nil, nil, job.id) end
        sendJob(source)
    end
    return true
end)

--- The tail car of a duo job is on the road: the partner sees it on their map
lib.callback.register(cache.resource .. '/server/jobs/tail', function(source, net)
    local job = active[source]
    net = tonumber(net)
    if not job or not job.tail or job.step ~= 2 or not net then return false end
    job.tailNet = net
    if job.kind == 'duo' and job.partner then
        text(job.partner, 'sms_duo_tail', job.contact, nil, nil, job.id)
        sendJob(source)
    end
    return true
end)

-- ===== opening the package ======================================================================

lib.callback.register(cache.resource .. '/server/jobs/open', function(source)
    if not Util.rateLimit(source, 'open_package', 2000) then return { error = 'busy' } end
    local job = jobOf(source)
    if not job or (job.kind ~= 'courier' and job.kind ~= 'duo') or job.step ~= 2 then return { error = 'nothing' } end
    if job.opened then return { error = 'opened' } end
    if not Util.hasItem(source, Config.Package, 1) then return { error = 'no_package' } end
    job.opened = true

    local o = Config.Open
    local take = math.floor(job.amount * (o.take[1] + math.random() * (o.take[2] - o.take[1])))
    pay(source, take)
    local result = { ok = true, cash = take }
    if chance(o.dye) then
        result.dye = true
        Util.dispatch(source)
        Util.alertPolice(Util.coords(source), 'alert_dye')
    elseif chance(o.tracker) then
        result.tracker = true
        Util.alertPolice(Util.coords(source), 'alert_tracker', source, o.trackerMinutes)
    end
    return result
end)

CreateThread(function()
    while not Bridge.Framework do Wait(100) end
    Bridge.Framework.registerItem(Config.Package, function(source)
        TriggerClientEvent(EVENT .. 'openPackage', source)
    end)
end)

-- ===== leaving ==================================================================================

--- The partner of a duo job is gone. With a half in their pocket the job can't be done anymore
local function partnerGone(source)
    local runner = partnerOf[source]
    local job = runner and active[runner]
    if not job then return end
    if job.step == 2 then
        finish(runner, 'failed', 'sms_half_gone')
        partnerOf[source] = nil
        return
    end
    leavePartner(job)
    text(runner, 'sms_partner_gone', job.contact, nil, nil, job.id)
    sendJob(runner)
end

function Jobs.forget(source)
    if active[source] then finish(source, 'failed') end
    partnerGone(source)
    listeners[source], offers[source], invites[source], cooldowns[source], partnerOf[source] = nil, nil, nil, nil, nil
    heard[source] = nil
end

--- The phone was thrown away: the job is over and the contacts forget the number
function Jobs.burn(source)
    if active[source] then finish(source, 'destroyed') end
    partnerGone(source)
    listeners[source], offers[source], invites[source], partnerOf[source] = nil, nil, nil, nil
end

--- The phone was taken by the police: no more texts, but the job goes on (a new burner shows it again)
function Jobs.burnQuiet(source)
    listeners[source], offers[source], invites[source] = nil, nil, nil
end

--- A copy of everything about a player's job, for the evidence of a seized phone
function Jobs.evidence(source)
    local job, lookout = jobOf(source)
    return job and jobView(job, lookout) or false
end

--- Spots of the jobs going on right now
function Jobs.busySpots()
    local set = {}
    for _, job in pairs(active) do
        set[job.a], set[job.b] = true, true
        if job.a2 then set[job.a2] = true end
    end
    return set
end

-- ===== what the phone shows when it opens =======================================================

function Jobs.view(source)
    local list = {}
    local now = os.time()
    for id, offer in pairs(offers[source] or {}) do
        if offer.expires > now then list[#list + 1] = offerView(offer) else offers[source][id] = nil end
    end
    table.sort(list, function(a, b) return a.id > b.id end)
    local job, lookout = jobOf(source)
    return { offers = list, job = job and jobView(job, lookout) or false }
end

-- ===== timers ===================================================================================

local warned = {} -- source -> os.time() of the last police warning they got about their partner

--- A duo job: each one watches the other's back. Police near one of them: the other is told and
--- sees them on the map. The tail car shows on the partner's map, and the partner spots the
--- people waiting at the drop
local function spotter(job, now)
    local partner = job.partner
    if not partner then return end
    local officers = Util.policeList()
    for _, pair in ipairs({ { job.runner, partner, true }, { partner, job.runner, false } }) do
        local who, tell, isRunner = pair[1], pair[2], pair[3]
        local c = Util.coords(who)
        local spot = Config.Spots[spotFor(job, not isRunner)].coords
        if c and (warned[tell] or 0) + 60 < now then
            for _, officer in ipairs(officers) do
                local o = Util.coords(officer)
                if o and officer ~= tell and (Util.flatDistance(o, c) < Config.Duo.warn or Util.flatDistance(o, spot) < Config.Duo.warn) then
                    warned[tell] = now
                    text(tell, 'sms_cops_partner', job.contact, nil, nil, job.id)
                    TriggerClientEvent(EVENT .. 'mark', tell, { kind = 'police', coords = o, seconds = Config.Duo.mark })
                    break
                end
            end
        end
    end

    if job.tail and job.tailNet and job.step == 2 then
        local car = NetworkGetEntityFromNetworkId(job.tailNet)
        if car and car ~= 0 and DoesEntityExist(car) then
            TriggerClientEvent(EVENT .. 'mark', partner, { kind = 'tail', coords = GetEntityCoords(car), seconds = 8 })
        end
    end

    if job.ambush and job.step == 2 and not job.ambushSeen then
        local c = Util.coords(partner)
        if c and Util.flatDistance(c, Config.Spots[job.b].coords) < Config.Duo.ambush then
            job.ambushSeen = true
            text(partner, 'sms_duo_ambush', job.contact, nil, nil, job.id)
        end
    end
end

CreateThread(function()
    while true do
        Wait(5000)
        local now = os.time()

        for source, job in pairs(active) do
            if job.deadline < now then
                finish(source, 'failed')
            elseif job.kind == 'duo' then
                spotter(job, now)
            end
        end

        for source, own in pairs(offers) do
            for id, offer in pairs(own) do
                if offer.expires < now then
                    own[id] = nil
                    TriggerClientEvent(EVENT .. 'offerGone', source, id)
                end
            end
        end
        for source, own in pairs(invites) do
            for id, invite in pairs(own) do
                if invite.expires < now then
                    own[id] = nil
                    TriggerClientEvent(EVENT .. 'offerGone', source, id)
                end
            end
        end

        for source, listener in pairs(listeners) do
            -- no phone on them anymore: no more messages until they open one again
            if not Util.hasItem(source, Config.Phone.item) then
                listeners[source] = nil
            else
                if listener.next <= now then
                    listener.next = now + random(Config.Offers.interval)
                    if not jobOf(source) then sendOffer(source) end
                end
                -- during a job the burner checks in now and then: it may be heard
                if jobOf(source) and listener.ping <= now then
                    listener.ping = now + Config.Police.signal.every
                    signal(source)
                end
            end
        end
    end
end)

AddEventHandler('playerDropped', function()
    Jobs.forget(source)
    warned[source] = nil
end)

exports('getJob', function(source)
    local job, lookout = jobOf(source)
    return job and jobView(job, lookout) or nil
end)

-- ===== testing ==================================================================================

if Config.Debug then
    lib.addCommand('dropoffer', {
        help = 'p_deaddrops: get an offer right now (optional: contact name)',
        params = { { name = 'contact', type = 'string', optional = true } },
        restricted = 'group.admin',
    }, function(source, args)
        Jobs.listen(source)
        if args.contact and Config.Contacts[args.contact] then
            local offer = makeOffer(source, args.contact)
            if offer then
                offers[source] = offers[source] or {}
                offers[source][offer.id] = offer
                TriggerClientEvent(EVENT .. 'offer', source, offerView(offer))
            else
                local why = whyNoOffer(source, args.contact)
                lib.print.warn(('/dropoffer %s: no offer: %s'):format(args.contact, why))
                Util.notify(source, 'debug_no_offer', 'error', why)
            end
            return
        end
        sendOffer(source)
    end)

    --- dropjob <risk>: the next taken job gets this risk for sure (sting, ambush, tail, code, open)
    lib.addCommand('droprisk', {
        help = 'p_deaddrops: force a risk on your job (sting, ambush, tail, dye, tracker)',
        params = { { name = 'risk', type = 'string' } },
        restricted = 'group.admin',
    }, function(source, args)
        local job = active[source]
        if not job then return end
        if args.risk == 'sting' then job.sting = true end
        if args.risk == 'ambush' then job.ambush = true end
        if args.risk == 'tail' then job.tail = true end
        if args.risk == 'code' then
            job.codes = job.codes or {}
            job.codes[job.step] = '1234'
        end
        if args.risk == 'dye' then Config.Open.dye = 100 end
        if args.risk == 'tracker' then Config.Open.dye, Config.Open.tracker = 0, 100 end
        sendJob(source)
    end)
end
