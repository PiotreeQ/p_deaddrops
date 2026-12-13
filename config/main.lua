Config = {}

-- Language: set once for every pScripts resource in p_bridge/config.lua (Config.Language).
-- A code with no locales/<code>.json falls back to English.
do
    local lang = Bridge and Bridge.Config and Bridge.Config.Language
    lang = type(lang) == 'string' and lang:lower() or 'en'
    if not LoadResourceFile(GetCurrentResourceName(), ('locales/%s.json'):format(lang)) then lang = 'en' end
    Config.Language = lang
end
lib.locale(Config.Language)
-- ox_lib's own language menu switches every resource to its choice: keep p_bridge's
AddEventHandler('ox_lib:setLocale', function() lib.locale(Config.Language) end)

-- Prints what the script is doing, shows the drop spots on the map and adds the test commands
Config.Debug = true

Config.Currency = '$'

-- ===== burner phone =============================================================================

Config.Phone = {
    item = 'burner_phone',
    -- how the screen looks: 'classic' (green LCD), 'ice' (blue backlight), 'amber' (pager), 'color' (early color)
    theme = 'classic',
    -- the camera moves in front of the phone so the small screen can be read: once the phone is up
    -- in the hand (cameraDelay, ms) and only while the player stands still. Walking brings the
    -- normal camera back. cameraDistance = metres from the screen
    camera = true,
    cameraDelay = 750,
    cameraDistance = 0.25,
    -- The phone in the hand (stream/p_burner_phone.ydr). Its screen texture is swapped for the live
    -- page, so the page sits on the model itself. Other players see `modelOff`, a copy with a dark
    -- screen: nobody reads your burner over your shoulder.
    model = 'p_burner_phone',
    modelOff = 'p_burner_phone_off',
    attach = { bone = 28422, pos = vec3(0.0, 0.0, 0.0), rot = vec3(0.0, 0.0, 0.0) },
    anim = {
        foot = { dict = 'cellphone@', enter = 'cellphone_text_in', idle = 'cellphone_text_read_base', exit = 'cellphone_text_out' },
        car = { dict = 'cellphone@in_car@ds', enter = 'cellphone_text_in', idle = 'cellphone_text_read_base', exit = 'cellphone_text_out' },
    },
    -- The display on the model: `texture` is the screen texture to swap (its dictionary is the
    -- model's name). The middle of the display, its size and rotation are for the camera.
    -- Using a model without its own screen texture? Set texture = false: the page is then drawn
    -- over the display, tune it in game with /burnerscreen (Config.Debug = true).
    screen = {
        texture = { dict = 'p_burner_phone', name = 'p_burner_screen' },
        offset = vec3(0.0, -0.0105, 0.029),
        size = vec2(0.032, 0.0267),
        rot = vec3(90.0, 0.0, 0.0),
    },
    -- 0-255, how bright the screen is at noon and at midnight. A full bright screen blooms at night
    brightness = { day = 235, night = 150 },
    -- other players see the phone in your hand from this far
    propRange = 40.0,
    -- sound when a new message comes in (false = silent, only the notification)
    sound = { name = 'Text_Arrive_Tone', set = 'Phone_SoundSet_Default' },
}

-- ===== offers ===================================================================================
-- Offers come in as text messages to everyone who has opened a burner phone since they joined
-- and still carries one. Each offer comes from one of the contacts below.

Config.Offers = {
    first = 15,               -- seconds after the first use of a phone until the first offer comes in
    interval = { 240, 480 },  -- seconds between new offers (a random time in between)
    max = 3,                  -- the most offers waiting in the inbox at once
    expire = 12,              -- minutes an offer waits for an answer
    cooldown = 120,           -- seconds after a job (done or failed) before the next one can be taken
}

-- How many police have to be on duty before a type of job is offered at all (0 = always)
Config.Police = {
    jobs = { 'police', 'sheriff' },
    minimum = { courier = 0, buy = 0, sell = 1, duo = 0 },
}

-- ===== contacts =================================================================================
-- The people on the other end. Each one gives its own kinds of jobs and keeps its own trust in the
-- player: reputation and levels are per contact (Config.Reputation). A contact with `unlock` only
-- gets in touch once the player reached that level with any other contact.

Config.Contacts = {
    fixer = { name = 'FIXER', kinds = { 'courier' } },
    supplier = { name = 'SUPPLIER', kinds = { 'buy' } },
    fence = { name = 'FENCE', kinds = { 'sell' } },
    broker = { name = 'BROKER', kinds = { 'duo' }, unlock = 3 },
}

-- ===== jobs =====================================================================================
-- Every job has two stops: something is picked up or left at the first spot, then at the second.
--   courier: grab a package at spot A, leave it at spot B, get paid
--   buy:     leave cash at spot A, pick up the goods at spot B
--   sell:    leave goods at spot A, pick up the cash at spot B
--   duo:     a courier job for two: two boxes at the start opened together, both halves to the drop (Config.Duo)
-- `level` = the level with the contact needed for the offer. `minutes` = time for the whole job.
-- `alert` = chance (0-100) that someone sees you at a spot and calls the police.

Config.Account = 'cash' -- where money is paid from and to: 'cash', 'bank' or 'black_money' (ESX)

Config.Package = 'dead_drop_package' -- the item a courier job gives at spot A and takes back at spot B

Config.Jobs = {
    courier = {
        { level = 1, pay = { 800, 1400 }, minutes = 15, distance = { 600, 1800 }, alert = 10 },
        { level = 2, pay = { 1600, 2600 }, minutes = 15, distance = { 1200, 3000 }, alert = 15 },
        { level = 4, pay = { 3200, 5000 }, minutes = 20, distance = { 2500, 6000 }, alert = 25 },
    },
    -- `item`: a name, or a list of names: the first one that exists on your server is used, so the
    -- same config works with different item packs. An entry with no item on your server is skipped
    buy = {
        { level = 1, item = 'lockpick', count = { 2, 5 }, price = 150, minutes = 15, distance = { 400, 1500 }, alert = 5 },
        { level = 2, item = { 'advancedlockpick', 'advanced_lockpick', 'unlock_tool' }, count = { 1, 3 }, price = 450, minutes = 15, distance = { 600, 2000 }, alert = 10 },
        { level = 3, item = 'weapon_switchblade', count = { 1, 1 }, price = 1800, minutes = 20, distance = { 800, 2500 }, alert = 15 },
        { level = 4, item = 'weapon_pistol', count = { 1, 1 }, price = 9500, minutes = 20, distance = { 1500, 4000 }, alert = 25 },
    },
    sell = {
        { level = 1, item = { 'goldchain', 'gold_chain', 'gold', 'copper' }, count = { 2, 6 }, price = 220, minutes = 15, distance = { 600, 2000 }, alert = 10 },
        { level = 2, item = { 'rolex', 'diamond_ring', 'diamond' }, count = { 1, 4 }, price = 650, minutes = 15, distance = { 800, 2500 }, alert = 15 },
        { level = 3, item = { 'goldbar', 'gold_bar', 'diamond' }, count = { 1, 3 }, price = 2400, minutes = 20, distance = { 1500, 4000 }, alert = 25 },
    },
    -- `pay` is for the whole crew, Config.Duo.share says how it is split
    duo = {
        { level = 1, pay = { 6000, 9000 }, minutes = 25, distance = { 1500, 4000 }, alert = 20 },
        { level = 3, pay = { 11000, 16000 }, minutes = 30, distance = { 2500, 6000 }, alert = 30 },
    },
}

-- ===== duo jobs =================================================================================
-- Every burner gets a number (shown under Menu > My number). The player who takes a duo job sends
-- it to a partner's number from the job screen; the partner gets an invite in the inbox.
-- Stop 1: two boxes a short way apart, one for each player. Each box has a padlock and only the
-- partner gets its code, so you read your codes out to each other. Both boxes have to be opened
-- within `sync` seconds of each other, or both shut again. Each box holds half of the package.
-- Stop 2: both halves have to be left at the drop; the code of its padlock (if it has one) comes
-- in two halves too.
-- You watch each other's back: police near one of you show up on the other's map for a moment,
-- only the partner sees the car tailing the runner, and the partner spots people waiting at the drop.

Config.Duo = {
    share = 0.5,          -- part of the pay the partner gets, the one who took the job the rest
    split = { 150, 700 }, -- metres between the two boxes at the start
    sync = 15,            -- seconds: the second box has to be opened this soon after the first
    warn = 150.0,         -- metres: police this close to one of you (or their spot) are shown to the other
    mark = 20,            -- seconds the police mark stays on the map
    ambush = 200.0,       -- metres: the partner spots people waiting at the drop from this close
    invite = 120,         -- seconds an invite waits for an answer
}

-- ===== reputation ===============================================================================
-- Each character builds up trust with every contact. Higher levels get better offers and pay more.

Config.Reputation = {
    done = 2,     -- points for a finished job
    failed = -3,  -- points for a job that ran out of time or a destroyed phone during a job
    -- points needed for each level, and the pay bonus that comes with it
    levels = {
        { points = 0, bonus = 0.0 },
        { points = 10, bonus = 0.05 },
        { points = 30, bonus = 0.10 },
        { points = 60, bonus = 0.15 },
        { points = 100, bonus = 0.25 },
    },
}

-- ===== risks and surprises ======================================================================
-- Rolled when a job is taken. `chance` = 0-100 per job.

Config.Risks = {
    -- the contact is working with the police: they get a tip with the exact second stop.
    -- `hint` = chance by level that the player gets a warning text first (level 1, 2, 3...)
    sting = { chance = 6, delay = 30, hint = { 10, 25, 40, 60, 80 } },

    -- people waiting at the second stop. Spawned by the player's game when they get close
    ambush = {
        chance = 7,
        count = { 2, 3 },
        models = { 'g_m_y_lost_01', 'g_m_y_lost_02', 'g_m_y_mexgoon_01', 'g_m_y_mexgoon_02' },
        weapons = { 'WEAPON_PISTOL', 'WEAPON_SNSPISTOL', 'WEAPON_BAT', 'WEAPON_KNIFE' },
        accuracy = 25,
        health = 150,
    },

    -- a car follows the player after the first stop. Lose it (`lose` metres for `seconds`) or the
    -- deal at the second stop is off
    tail = {
        chance = 10,
        cars = { 'sultan', 'buffalo', 'fugitive', 'washington' },
        driver = 'g_m_m_chicold_01',
        lose = 250.0,
        seconds = 10,
        near = 90.0, -- still this close at the second stop: the job fails
    },

    -- a reward on top of the pay, for doing it a certain way. The player sees it in the offer
    conditions = {
        chance = 30,
        bonus = 0.30,                         -- 30% more pay
        list = { 'night', 'foot', 'mask' },   -- night = 21:00-05:00 in game, foot = no vehicle near
        footRange = 60.0,
    },
}

-- The package of a courier job can be opened (use the item). The player takes a little for
-- themselves, but it may be marked: a dye pack goes off or a tracker tells the police where they are.
-- Opened packages pay less and cost reputation when delivered.
Config.Open = {
    take = { 0.10, 0.20 },   -- part of the job's pay the player finds inside
    dye = 30,                -- chance of a dye pack: a red cloud, the police get an alert
    tracker = 30,            -- chance of a tracker: the police see the player on the map for a while
    trackerMinutes = 3,
    pay = 0.5,               -- part of the pay left for an opened package
    reputation = -3,
    duration = 3000,
}

-- Some stops are locked with a padlock. The code comes in the text; three wrong codes and the alarm
-- goes off (the police get an alert) and the lock is jammed for a while.
Config.Codes = {
    chance = 35,
    level = 2,       -- from this level with the contact
    tries = 3,
    lockout = 60,    -- seconds
    model = 'p_dd_lock',
}

-- Spots used a lot get watched: every use adds heat, heat goes down over time. A hot spot gets
-- more witness calls, a burned one is left out of new jobs for a while.
Config.Heat = {
    add = 1,
    decay = 10,      -- minutes for one point of heat to go away
    burn = 3,        -- heat that burns a spot
    rest = 30,       -- minutes a burned spot is not used
    alert = 5,       -- more chance (0-100) of a witness call per point of heat
}

-- ===== police ===================================================================================

-- A burner on a job is heard now and then: when a text comes in, when the phone is opened, and
-- every `every` seconds. Each time there is a `chance` (0-100) of a dispatch call at the player
-- (p_bridge dispatch, Config.Dispatch.signal), at most one call per `cooldown` seconds per player.
Config.Police.signal = {
    chance = 5,
    every = 90,
    cooldown = 180,
}

-- Officers can take a burner off a player who is cuffed, dead or has their hands up. It becomes
-- evidence (`item`): using it opens the phone with its messages and the job, the next stop included.
Config.Police.seize = {
    item = 'seized_burner',
    duration = 4000,
    distance = 2.0,
}

-- A tip, a dye pack or a tracker shows up for the police like this (on top of the dispatch)
Config.Police.alert = {
    sprite = 161, color = 1, scale = 1.0, time = 3, -- minutes
}

-- ===== big score ================================================================================
-- Now and then every burner gets the same text: something big at one spot, the first one to
-- search it takes it all. The police hear about it a few minutes later.

Config.BigScore = {
    enabled = true,
    interval = { 45, 90 },   -- minutes between big scores
    minutes = 15,            -- how long it waits
    phones = 2,              -- at least this many players with a burner
    police = 0,              -- at least this many police on duty
    policeAfter = 4,         -- minutes until the police get a tip
    duration = 10000,        -- ms of searching
    cash = { 15000, 30000 },
    items = {                -- each one is a chance on top of the cash. `name`: a name or a list, as above
        { name = 'weapon_pistol', count = { 1, 1 }, chance = 30 },
        { name = { 'goldbar', 'gold_bar', 'gold' }, count = { 1, 3 }, chance = 40 },
    },
    blip = { sprite = 587, color = 5, scale = 1.0 },
}

-- ===== drop spots ===============================================================================

Config.Drops = {
    distance = 2.0,      -- how close the player must be to use a spot
    showFrom = 80.0,     -- the drop is spawned when the player gets this close
    waypoint = true,     -- set the GPS on the spot when a job starts or moves on
    blip = { sprite = 501, color = 1, scale = 0.8, radius = 0.0 }, -- radius > 0: only an area around the spot is shown
    duration = { take = 4000, leave = 3500 }, -- ms of searching or hiding
    swing = 600,         -- ms the door or lid takes to open or close

    -- What a spot looks like. Each spot below picks one with its type.
    -- pos and rot place the door or lid on the container, closed and open. lift: how high a lid
    -- goes up on its way. inside: where the item lies in the container. lock: where a padlock hangs.
    -- anim: what the player does while searching or hiding.
    containers = {
        -- grey utility box on a concrete foot
        box = {
            model = 'p_dd_box',
            lid = 'p_dd_box_door',
            closed = { pos = vec3(-0.18, -0.13, 0.0), rot = vec3(0.0, 0.0, 0.0) },
            open = { pos = vec3(-0.18, -0.13, 0.0), rot = vec3(0.0, 0.0, -105.0) },
            inside = vec3(0.0, 0.0, 0.05),
            lock = { pos = vec3(0.142, -0.16, 0.33), rot = vec3(0.0, 0.0, 0.0) },
            anim = { dict = 'amb@prop_human_bum_bin@base', clip = 'base' },
        },
        -- old olive ammo can on the ground
        can = {
            model = 'p_dd_can',
            lid = 'p_dd_can_lid',
            closed = { pos = vec3(0.0, 0.126, 0.25), rot = vec3(0.0, 0.0, 0.0) },
            open = { pos = vec3(0.0, 0.126, 0.25), rot = vec3(-100.0, 0.0, 0.0) },
            inside = vec3(0.0, 0.0, 0.012),
            lock = { pos = vec3(0.0, -0.14, 0.215), rot = vec3(0.0, 0.0, 0.0) },
            anim = { dict = 'amb@medic@standing@kneel@base', clip = 'base' },
        },
        -- newspaper vending box, the window door flips up
        news = {
            model = 'p_dd_news',
            lid = 'p_dd_news_door',
            closed = { pos = vec3(0.0, -0.18, 0.86), rot = vec3(0.0, 0.0, 0.0) },
            open = { pos = vec3(0.0, -0.18, 0.86), rot = vec3(-80.0, 0.0, 0.0) },
            inside = vec3(0.0, 0.01, 0.392),
            lock = { pos = vec3(0.0, -0.192, 0.385), rot = vec3(0.0, 0.0, 0.0) },
            anim = { dict = 'amb@prop_human_bum_bin@base', clip = 'base' },
        },
        -- electric meter cabinet on the wall
        meter = {
            model = 'p_dd_meter',
            lid = 'p_dd_meter_door',
            closed = { pos = vec3(-0.2, -0.04, 0.0), rot = vec3(0.0, 0.0, 0.0) },
            open = { pos = vec3(-0.2, -0.04, 0.0), rot = vec3(0.0, 0.0, -105.0) },
            inside = vec3(0.0, 0.07, 0.862),
            lock = { pos = vec3(0.168, -0.052, 1.055), rot = vec3(0.0, 0.0, 0.0) },
            anim = { dict = 'amb@prop_human_atm@male@idle_a', clip = 'idle_b' },
        },
        -- wheelie bin, the lid flips back against the wall
        bin = {
            model = 'p_dd_bin',
            lid = 'p_dd_bin_lid',
            closed = { pos = vec3(0.0, 0.15, 0.955), rot = vec3(0.0, 0.0, 0.0) },
            open = { pos = vec3(0.0, 0.15, 0.955), rot = vec3(-85.0, 0.0, 0.0) },
            inside = vec3(0.0, -0.19, 0.61),
            lock = { pos = vec3(0.0, -0.537, 0.9), rot = vec3(0.0, 0.0, 0.0) },
            anim = { dict = 'amb@prop_human_bum_bin@base', clip = 'base' },
        },
        -- water meter hatch in a small concrete box on the ground
        hatch = {
            model = 'p_dd_hatch',
            lid = 'p_dd_hatch_lid',
            closed = { pos = vec3(0.0, 0.11, 0.12), rot = vec3(0.0, 0.0, 0.0) },
            open = { pos = vec3(0.0, 0.11, 0.12), rot = vec3(-100.0, 0.0, 0.0) },
            inside = vec3(0.0, -0.09, 0.03),
            lock = { pos = vec3(0.0, -0.352, 0.1), rot = vec3(0.0, 0.0, 0.0) },
            anim = { dict = 'amb@medic@standing@kneel@base', clip = 'base' },
        },
    },

    -- what the player sees in the container while searching or hiding it
    items = {
        package = 'prop_drug_package_02',
        cash = 'prop_paper_bag_small',
        goods = 'prop_cs_package_01',
    },
}

-- Where drops can be: outside, against a wall, with room in front. The container is put on the ground
-- under the given point, so z can be a bit off.
-- type: box, can, news, meter, bin or hatch (Config.Drops.containers). heading: the direction the back of the container
-- faces (towards the wall it stands at). Without it the front faces the player coming to the spot.
-- Add your own: stand on the spot and use p_bridge's /setup point, then paste the coords here.
-- With Config.Debug on, /dropspot <number> takes you to a spot to check it.
Config.Spots = {
    { coords = vec3(84.96, -1959.72, 20.13), heading = 140.0, type = 'hatch' },     -- Grove Street
    { coords = vec3(186.14, -935.74, 29.69), heading = 55.0, type = 'news' },       -- Legion Square
    { coords = vec3(-1190.49, -1572.74, 3.37), heading = 125.0, type = 'news' },    -- Vespucci Beach, Muscle Sands
    { coords = vec3(1123.79, -651.50, 55.71), heading = 11.5, type = 'box' },       -- Mirror Park
    { coords = vec3(-1158.75, -1393.77, 4.04), heading = 35.0, type = 'box' },      -- Vespucci Canals
    { coords = vec3(369.26, -1795.19, 28.10), heading = 230.0, type = 'bin' },      -- Davis, Strawberry Ave
    { coords = vec3(-50.37, -1759.31, 28.44), heading = 320.0, type = 'box' },      -- Davis, Grove St gas station
    { coords = vec3(1141.94, -981.72, 45.16), heading = 97.3, type = 'news' },      -- Murrieta Heights liquor store
    { coords = vec3(-716.46, -902.30, 19.17), heading = 270.1, type = 'meter' },    -- Little Seoul gas station
    { coords = vec3(-1494.51, -381.55, 39.25), heading = 315.0, type = 'news' },    -- Morningwood liquor store
    { coords = vec3(1166.73, -321.06, 68.27), heading = 100.0, type = 'bin' },      -- Mirror Park gas station
    { coords = vec3(-3041.84, 595.01, 6.76), heading = 197.9, type = 'hatch' },     -- Chumash
    { coords = vec3(538.52, 2672.46, 41.18), heading = 186.1, type = 'can' },       -- Harmony
    { coords = vec3(1369.65, 3607.90, 34.02), heading = 110.0, type = 'box' },      -- Sandy Shores, Liquor Ace
    { coords = vec3(1992.57, 3042.39, 46.21), heading = 328.4, type = 'can' },      -- Yellow Jack Inn
    { coords = vec3(1698.57, 4918.25, 41.08), heading = 325.0, type = 'meter' },    -- Grapeseed
    { coords = vec3(-88.34, 6415.33, 30.64), heading = 224.9, type = 'news' },      -- Paleto Bay
    { coords = vec3(2665.21, 3298.01, 54.66), heading = 234.6, type = 'can' },      -- Senora Freeway gas station
}

-- Something seen at a drop is reported to the police through p_bridge's dispatch.
Config.Dispatch = {
    code = '10-66',
    title = 'Suspicious activity',
    icon = 'fa-solid fa-user-secret',
    blip = { sprite = 51, color = 1, scale = 1.0 },
    time = 5, -- minutes the alert stays
    -- a burner heard during a job (Config.Police.signal): its own title and code
    signal = { title = 'Burner phone in use', code = '10-37' },
}
