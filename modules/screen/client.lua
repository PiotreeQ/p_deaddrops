--- The live screen of the burner phone: a small DUI page (web/build) shown on the display of the prop
--- in the hand. Two ways:
---  * texture: the page becomes the model's own screen texture (AddReplaceTexture). It sits on the
---             mesh and moves with the hand exactly. Used with the phone model this resource streams.
---  * sprite:  the page is drawn over the display every frame (DrawSpritePoly), for a model without
---             its own screen texture. It trails a frame behind a moving hand.
--- Only your own phone has a live screen: nobody reads your burner over your shoulder.
Screen = {}

local cfg = Config.Phone
-- the page is laid out at 384 x 320 and drawn 3x larger, so the close-up camera stays sharp
local DUI_W, DUI_H = 1152, 960

local dui = nil
local ready = false
local queue = {}
local entity = nil
local drawing = false
local brightness = -1

-- where the display sits on the model; /burnerscreen changes it while testing
local place = { offset = cfg.screen.offset, size = cfg.screen.size, rot = cfg.screen.rot }
-- the red outline of the display, only while /burnerscreen is being used to place it
local outline = false

local function post(action, data)
    if ready then
        dui:sendMessage({ action = action, data = data })
    else
        queue[#queue + 1] = { action = action, data = data }
    end
end
Screen.send = post

--- The page is made once and kept: opening the phone again is instant
local function create()
    if dui then return end
    dui = lib.dui:new({ url = ('nui://%s/web/build/index.html'):format(cache.resource), width = DUI_W, height = DUI_H })
    CreateThread(function()
        local deadline = GetGameTimer() + 10000
        while not IsDuiAvailable(dui.duiObject) and GetGameTimer() < deadline do Wait(100) end
        Wait(500) -- the page needs a moment to hook its message listener
        ready = true
        for i = 1, #queue do dui:sendMessage(queue[i]) end
        queue = {}
    end)
end

-- ===== the display's corners ====================================================================

--- Turns a vector by x, y, z degrees (the same order the game rotates entities in)
local function turn(v, rot)
    local x, y, z = math.rad(rot.x), math.rad(rot.y), math.rad(rot.z)
    -- around x
    v = vec3(v.x, v.y * math.cos(x) - v.z * math.sin(x), v.y * math.sin(x) + v.z * math.cos(x))
    -- around y
    v = vec3(v.x * math.cos(y) + v.z * math.sin(y), v.y, -v.x * math.sin(y) + v.z * math.cos(y))
    -- around z
    return vec3(v.x * math.cos(z) - v.y * math.sin(z), v.x * math.sin(z) + v.y * math.cos(z), v.z)
end

--- top-left, top-right, bottom-left, bottom-right in the world
local function corners()
    local right = turn(vec3(place.size.x / 2, 0.0, 0.0), place.rot)
    local up = turn(vec3(0.0, place.size.y / 2, 0.0), place.rot)
    local c = place.offset
    local function world(v) return GetOffsetFromEntityInWorldCoords(entity, v.x, v.y, v.z) end
    return world(c - right + up), world(c + right + up), world(c - right - up), world(c + right - up)
end
Screen.corners = corners

-- ===== drawing ==================================================================================

--- A screen drawn at full strength is fine at noon and a floodlight at midnight: the game's
--- exposure goes up in the dark and makes it bloom. So it is dimmed towards the night
local function updateBrightness()
    local hour = GetClockHours() + GetClockMinutes() / 60.0
    local day
    if hour >= 7.0 and hour <= 19.0 then
        day = 1.0
    elseif hour >= 21.0 or hour <= 5.0 then
        day = 0.0
    elseif hour < 7.0 then
        day = (hour - 5.0) / 2.0
    else
        day = (21.0 - hour) / 2.0
    end
    local value = math.floor(cfg.brightness.night + (cfg.brightness.day - cfg.brightness.night) * day + 0.5)
    if value == brightness then return end
    brightness = value
    post('dim', brightness / 255)
end

local function draw()
    local tl, tr, bl, br = corners()
    if outline then
        DrawLine(tl.x, tl.y, tl.z, tr.x, tr.y, tr.z, 255, 60, 60, 255)
        DrawLine(tr.x, tr.y, tr.z, br.x, br.y, br.z, 255, 60, 60, 255)
        DrawLine(br.x, br.y, br.z, bl.x, bl.y, bl.z, 255, 60, 60, 255)
        DrawLine(bl.x, bl.y, bl.z, tl.x, tl.y, tl.z, 255, 60, 60, 255)
    end
    if cfg.screen.texture then return end -- the page is on the mesh already
    local txd, txn = dui.dictName, dui.txtName
    DrawSpritePoly(tl.x, tl.y, tl.z, bl.x, bl.y, bl.z, tr.x, tr.y, tr.z, 255, 255, 255, 255, txd, txn,
        0.0, 0.0, 1.0, 0.0, 1.0, 1.0, 1.0, 0.0, 1.0)
    DrawSpritePoly(tr.x, tr.y, tr.z, bl.x, bl.y, bl.z, br.x, br.y, br.z, 255, 255, 255, 255, txd, txn,
        1.0, 0.0, 1.0, 0.0, 1.0, 1.0, 1.0, 1.0, 1.0)
end

local swapped = false

local function swapTexture(on)
    local tex = cfg.screen.texture
    if not tex or on == swapped then return end
    swapped = on
    if on then
        AddReplaceTexture(tex.dict, tex.name, dui.dictName, dui.txtName)
    else
        RemoveReplaceTexture(tex.dict, tex.name)
    end
end

--- Starts drawing the page on `prop`
function Screen.show(prop)
    create()
    entity = prop
    if drawing then return end
    drawing = true
    CreateThread(function()
        local nextCheck = 0
        while drawing and entity and DoesEntityExist(entity) do
            if GetGameTimer() >= nextCheck then
                nextCheck = GetGameTimer() + 2000
                updateBrightness()
            end
            if ready then
                swapTexture(true)
                -- a swapped texture needs no drawing: only the placing outline does
                if cfg.screen.texture and not outline then Wait(250) else draw() end
            end
            Wait(0)
        end
        drawing = false
    end)
end

function Screen.hide()
    drawing = false
    entity = nil
    if dui then swapTexture(false) end
end

-- ===== camera ===================================================================================
-- Moves in front of the display, upright along its top edge, close enough to read it.

local function cross(a, b)
    return vec3(a.y * b.z - a.z * b.y, a.z * b.x - a.x * b.z, a.x * b.y - a.y * b.x)
end

local cam = nil

--- Euler angles (the game's order) of a camera looking along `forward` with `up` on top
local function lookRotation(forward, up)
    local right = cross(forward, up)
    return math.deg(math.asin(forward.z)), math.deg(math.atan(-right.z, up.z)), math.deg(math.atan(-forward.x, forward.y))
end

--- Puts the camera in front of the display. The phone code calls it only once the phone is up and
--- the player stands still. The camera is fixed to the phone itself, so the game moves them together
--- in the same frame: the display stays dead still in view. It sits a little back with a narrow
--- lens, as the game blurs anything a few centimetres from the camera.
--- Now and then the game puts a fixed camera a little off from the offset it was given, and it
--- looks past the display: right after fixing it, the camera's real place is measured and the
--- offset corrected by the difference (a few times, until it is within 2 mm)
function Screen.focus()
    if cam or not cfg.camera or not drawing or not entity or not DoesEntityExist(entity) then return end
    local dist = cfg.cameraDistance or 0.2

    -- all in the phone's own space
    local right = turn(vec3(1.0, 0.0, 0.0), place.rot)
    local up = turn(vec3(0.0, 1.0, 0.0), place.rot)
    local front = cross(right, up)
    local pos = place.offset + front * dist
    local rx, ry, rz = lookRotation(-front, up)

    local made = CreateCam('DEFAULT_SCRIPTED_CAMERA', true)
    HardAttachCamToEntity(made, entity, rx, ry, rz, pos.x, pos.y, pos.z, true)
    SetCamFov(made, math.deg(2 * math.atan(place.size.y * 0.85 / dist))) -- the display, bezel included
    SetCamNearClip(made, 0.05)
    -- nothing that softens the picture
    SetCamUseShallowDofMode(made, false)
    SetCamDofStrength(made, 0.0)
    SetCamMotionBlurStrength(made, 0.0)
    cam = made
    RenderScriptCams(true, true, 600, true, false)

    CreateThread(function()
        local offset = pos
        for _ = 1, 4 do
            Wait(0)
            Wait(0)
            if cam ~= made or not entity or not DoesEntityExist(entity) then return end
            local real = GetCamCoord(made)
            local miss = GetOffsetFromEntityGivenWorldCoords(entity, real.x, real.y, real.z) - pos
            if #miss < 0.002 then return end
            offset = offset - miss
            DetachCam(made)
            HardAttachCamToEntity(made, entity, rx, ry, rz, offset.x, offset.y, offset.z, true)
        end
    end)
end

function Screen.blur()
    if not cam then return end
    local old = cam
    cam = nil
    RenderScriptCams(false, true, 400, true, false)
    DestroyCam(old, false)
end

-- ===== the page reports what was chosen on it ===================================================

local handler = nil

--- `fn(msg)` gets every { type = ... } the page sends
function Screen.onMessage(fn)
    handler = fn
end

RegisterNUICallback('phone', function(data, cb)
    cb({})
    if handler and type(data) == 'table' and type(data.type) == 'string' then handler(data) end
end)

-- ===== tuning the display on another model ======================================================

if Config.Debug then
    local function line()
        local o, s, r = place.offset, place.size, place.rot
        return ('offset = vec3(%.4f, %.4f, %.4f), size = vec2(%.4f, %.4f), rot = vec3(%.1f, %.1f, %.1f)')
            :format(o.x, o.y, o.z, s.x, s.y, r.x, r.y, r.z)
    end

    -- /burnerscreen offset 0 0.02 0.01 | size 0.034 0.028 | rot 0 0 90 | print | off (hides the outline)
    RegisterCommand('burnerscreen', function(_, args)
        local what = args[1]
        local a, b, c = tonumber(args[2]), tonumber(args[3]), tonumber(args[4])
        outline = what ~= 'off'
        if what == 'off' then return end
        if what == 'offset' and a and b and c then
            place.offset = vec3(a, b, c)
        elseif what == 'size' and a and b then
            place.size = vec2(a, b)
        elseif what == 'rot' and a and b and c then
            place.rot = vec3(a, b, c)
        elseif what ~= 'print' then
            return print('/burnerscreen offset x y z | size w h | rot x y z | print | off')
        end
        print(line())
    end, false)
end

AddEventHandler('onResourceStop', function(resource)
    if resource ~= cache.resource then return end
    if swapped then RemoveReplaceTexture(cfg.screen.texture.dict, cfg.screen.texture.name) end
    if cam then
        RenderScriptCams(false, false, 0, true, false)
        DestroyCam(cam, false)
    end
end)
