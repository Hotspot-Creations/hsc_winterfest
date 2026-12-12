-- HSC Winterfest #5 • physical fair wheel (client local props, synchronized spin events).
-- No NUI page or focus changes. Does not spawn anything until player approaches fairgrounds.
local fair = Config.Activities and Config.Activities.Fair
if not (fair and fair.Enabled) then return end
local cfg = fair.Wheel or {}
if cfg.Enabled == false then return end

local base, disc = nil, nil
local isSpinning = false
local requesting = false
local lastSequence = 0
local textVisible = false
local nextSpawnTry = 0
-- Runtime calibration, separate from saved config; never writes or changes user locations.
local wheelHeightAdjustment = tonumber(cfg.WheelZOffset) or 0.0
-- Local X/Y fine-tuning for custom Sandy Shores map packs.
local discOffsetX = tonumber(cfg.DiscOffsetX) or 0.0
local discOffsetY = tonumber(cfg.DiscOffsetY) or 0.0
local discNaturalOffset = nil
local discAngle = 0.0
-- The pointer never rotates with the disc: it marks the winning sector.
local baseMaxZ = nil
local pointerCfg = cfg.Pointer or {}
local pointerX = tonumber(pointerCfg.OffsetX) or 0.0
local pointerY = tonumber(pointerCfg.OffsetY) or -0.22
local pointerZ = tonumber(pointerCfg.OffsetZ) or 0.0
local approachCfg = cfg.SpinPosition or {}
-- Temporary calibration for this client; it is never saved or sent to the server.
local runtimeStand = nil

local function location()
    if cfg.Spawn and cfg.Spawn.Coords then return cfg.Spawn.Coords end
    for _, node in ipairs(fair.Nodes or {}) do if node.id == 'wheel' then return node.coords end end
end
local function heading()
    local pos = location()
    return tonumber(pos and pos.w) or tonumber(cfg.Heading) or 180.0
end
local function pos3()
    local p = location()
    return p and vector3(p.x, p.y, p.z) or nil
end
local function notify(message, success)
    lib.notify({ title = 'Winterfest Lucky Wheel', description = tostring(message),
        type = success and 'success' or 'error', duration = 6500 })
end
local function loadModel(name)
    local hash = joaat(name)
    if not IsModelValid(hash) then return nil end
    RequestModel(hash)
    local untilTime = GetGameTimer() + 5000
    while not HasModelLoaded(hash) and GetGameTimer() < untilTime do Wait(25) end
    if not HasModelLoaded(hash) then return nil end
    return hash
end
local function removeWheel()
    if textVisible then lib.hideTextUI() textVisible = false end
    if disc and DoesEntityExist(disc) then DeleteEntity(disc) end
    if base and DoesEntityExist(base) then DeleteEntity(base) end
    disc, base = nil, nil
    discNaturalOffset = nil
    baseMaxZ = nil
end

local function setDiscTransform()
    if not (base and disc and DoesEntityExist(base) and DoesEntityExist(disc) and discNaturalOffset) then
        return
    end
    -- The offsets are relative to the frame, so rotating the whole wheel never
    -- introduces a world-axis shift between the frame and spinning face.
    local world = GetOffsetFromEntityInWorldCoords(base,
        discNaturalOffset.x + discOffsetX,
        discNaturalOffset.y + discOffsetY,
        discNaturalOffset.z + wheelHeightAdjustment)
    SetEntityCoordsNoOffset(disc, world.x, world.y, world.z, false, false, false)
    -- Correct rotation order matters here: 1 twists the face out of the frame
    -- at certain headings. 2 keeps its yaw aligned as the wheel rolls.
    SetEntityRotation(disc, 0.0, discAngle, heading(), 2, true)
end

local function createWheel()
    if disc and DoesEntityExist(disc) then return true end
    local pos = pos3()
    if GetGameTimer() < nextSpawnTry then return false end
    if not pos or (cfg.Spawn and cfg.Spawn.Enabled == false) then return false end
    local b = loadModel(cfg.BaseModel or 'vw_prop_vw_luckywheel_01a')
    local d = loadModel(cfg.Model or 'vw_prop_vw_luckywheel_02a')
    if not b or not d then
        print('[HSC Winterfest Wheel] Wheel props unavailable. Check models/client build.')
        nextSpawnTry = GetGameTimer() + 5000
        return false
    end
    -- Use the frame's ground-aligned Z and align the *local* model centres,
    -- including X/Y (old code only corrected Z). Fine-tune with /wfwheeloffset.
    local baseMin, baseMax = GetModelDimensions(b)
    local discMin, discMax = GetModelDimensions(d)
    local baseZ = pos.z - baseMin.z + (tonumber(cfg.BaseZOffset) or 0.0)
    baseMaxZ = baseMax.z
    discNaturalOffset = vector3(
        ((baseMin.x + baseMax.x) - (discMin.x + discMax.x)) * 0.5,
        ((baseMin.y + baseMax.y) - (discMin.y + discMax.y)) * 0.5,
        ((baseMin.z + baseMax.z) - (discMin.z + discMax.z)) * 0.5)

    base = CreateObjectNoOffset(b, pos.x, pos.y, baseZ, false, false, false)
    disc = CreateObjectNoOffset(d, pos.x, pos.y, baseZ, false, false, false)
    if not base or base == 0 or not disc or disc == 0 then
        removeWheel()
        nextSpawnTry = GetGameTimer() + 5000
        return false
    end
    SetEntityHeading(base, heading())
    setDiscTransform()
    -- The previous build disabled collision on BOTH objects, allowing players
    -- to walk straight through the wheel. Keep the stationary support/frame
    -- solid; the rotating disc stays non-solid by default to prevent bumps.
    -- Override from Config.Activities.Fair.Wheel.Collision if needed.
    local collision = cfg.Collision or {}
    SetEntityCollision(base, collision.Frame ~= false, true)
    SetEntityCollision(disc, collision.Disc == true, true)
    FreezeEntityPosition(base, true)
    FreezeEntityPosition(disc, true)
    SetModelAsNoLongerNeeded(b)
    SetModelAsNoLongerNeeded(d)
    return true
end
-- Draw a real 3D world-space triangular pointer at the 12 o'clock position.
-- This is deliberately independent of wheel rotation and requires no streamed model
-- or additional NUI. DrawPoly is two-sided so it remains visible from either side.
local function drawWheelPointer()
    if pointerCfg.Enabled == false then return end
    if not (base and disc and DoesEntityExist(base) and DoesEntityExist(disc) and discNaturalOffset and baseMaxZ) then return end
    local x = discNaturalOffset.x + discOffsetX + pointerX
    local y = discNaturalOffset.y + discOffsetY + pointerY
    local z = baseMaxZ + pointerZ - 0.04
    local width = math.max(0.10, tonumber(pointerCfg.Width) or 0.24)
    local depth = math.max(0.18, tonumber(pointerCfg.Length) or 0.45)
    local r = tonumber(pointerCfg.R) or 255
    local g = tonumber(pointerCfg.G) or 98
    local b = tonumber(pointerCfg.B) or 69
    local function triangle(a, c, d, cr, cg, cb)
        DrawPoly(a.x, a.y, a.z, c.x, c.y, c.z, d.x, d.y, d.z, cr, cg, cb, 255)
        DrawPoly(d.x, d.y, d.z, c.x, c.y, c.z, a.x, a.y, a.z, cr, cg, cb, 255)
    end
    local function pt(lx, ly, lz) return GetOffsetFromEntityInWorldCoords(base, lx, ly, lz) end
    -- Black border plus inset HSC-orange arrow, both fixed above top sector.
    triangle(pt(x-width-0.035,y,z+0.02), pt(x+width+0.035,y,z+0.02),
        pt(x,y,z-depth-0.055), 13, 17, 21)
    triangle(pt(x-width*0.78,y-0.006,z-0.015), pt(x+width*0.78,y-0.006,z-0.015),
        pt(x,y-0.006,z-depth+0.025), r, g, b)
end

-- GTA Online does NOT play the wheel animation at the player's arbitrary position.
-- First walk to a calibrated standing point alongside the front of the wheel.
-- Never ask the server for a prize until the player has actually arrived.
-- Move to the chosen spin point without teleporting. A custom fair map can have
-- stalls or railings between the ped and the wheel: try navmesh navigation first,
-- then a short direct walk. Neither method consumes a spin if it fails.
local function approachWheel()
    if approachCfg.Enabled == false then return true end
    if not createWheel() then return false end
    local ped = PlayerPedId()
    if IsPedInAnyVehicle(ped, false) or IsEntityDead(ped) then return false end
    local wheelPos = pos3()
    local basePos = GetEntityCoords(base)
    local stand = runtimeStand or approachCfg
    local x = tonumber(stand.X) or 0.55
    local y = tonumber(stand.Y) or -1.25
    local groundZ = wheelPos.z + (tonumber(stand.Z) or 0.0)
    local target = GetOffsetFromEntityInWorldCoords(base, x, y, groundZ-basePos.z)
    local timeout = math.max(1500, math.min(12000, tonumber(approachCfg.TimeoutMs) or 6500))
    local closeEnough = math.max(0.20, tonumber(approachCfg.Tolerance) or 0.45)
    local function valid()
        return not (IsPedInAnyVehicle(ped, false) or IsEntityDead(ped))
    end
    local function waitForArrival(ms)
        local deadline = GetGameTimer() + ms
        while GetGameTimer() < deadline do
            if not valid() then ClearPedTasks(ped) return false end
            if #(GetEntityCoords(ped) - target) <= closeEnough then return true end
            Wait(50)
        end
        return #(GetEntityCoords(ped) - target) <= closeEnough + 0.20
    end
    if #(GetEntityCoords(ped) - target) > closeEnough then
        local face = GetEntityCoords(disc)
        local wanted = GetHeadingFromVector_2d(face.x-target.x, face.y-target.y)
        local navTimeout = math.floor(timeout * 0.65)
        local arrived = false
        -- GTA's navmesh task can steer around ordinary obstacles. Some custom
        -- YMAPs have no navmesh, so keep the direct-walk fallback.
        if type(TaskFollowNavMeshToCoord) == 'function' then
            TaskFollowNavMeshToCoord(ped, target.x, target.y, target.z,
                1.0, navTimeout, closeEnough, 0, wanted)
            arrived = waitForArrival(navTimeout)
        end
        if not arrived and valid() then
            ClearPedTasks(ped)
            local straightTimeout = type(TaskFollowNavMeshToCoord) == 'function'
                and (timeout - navTimeout) or timeout
            TaskGoStraightToCoord(ped, target.x, target.y, target.z,
                1.0, straightTimeout, wanted, 0.05)
            arrived = waitForArrival(straightTimeout)
        end
        if not arrived then
            ClearPedTasks(ped)
            if valid() then
                notify('Cannot reach the spin position. Stand at a clear spot beside the wheel and use /wfwheelstand apply to calibrate.', false)
                print(('[HSC Winterfest Wheel] Unreachable target: %.3f, %.3f, %.3f. SpinPosition X %.2f Y %.2f Z %.2f.')
                    :format(target.x, target.y, target.z, x, y, tonumber(stand.Z) or 0.0))
            end
            return false
        end
        ClearPedTasks(ped)
    end
    -- Casino animation must start with the character facing the wheel.
    local face = GetEntityCoords(disc)
    TaskTurnPedToFaceCoord(ped, face.x, face.y, face.z, 450)
    Wait(500)
    return valid()
end

-- Perform the GTA casino reach/raise stages BEFORE asking the server for
-- a winning segment. The previous implementation started the physical disc
-- immediately on the server broadcast and only THEN began this animation.
-- Keeping the animation dictionary loaded avoids an unpredictable delay at release.
local preparedSpin = nil
local function cancelSpinPreparation()
    if not preparedSpin then return end
    local ped, dict = preparedSpin.ped, preparedSpin.dict
    if ped and DoesEntityExist(ped) and not IsEntityDead(ped) then
        ClearPedTasks(ped)
    end
    if dict then RemoveAnimDict(dict) end
    preparedSpin = nil
end

local function prepareSpinAnimation()
    if preparedSpin then cancelSpinPreparation() end
    local ped = PlayerPedId()
    if IsPedInAnyVehicle(ped, false) or IsEntityDead(ped) then return false end

    local dict = IsPedMale(ped) and 'anim_casino_a@amb@casino@games@lucky7wheel@male'
        or 'anim_casino_a@amb@casino@games@lucky7wheel@female'
    RequestAnimDict(dict)
    local deadline = GetGameTimer() + 4000
    while not HasAnimDictLoaded(dict) and GetGameTimer() < deadline do Wait(25) end
    if not HasAnimDictLoaded(dict) then
        notify('Wheel animation could not load. Your spin was not used.', false)
        return false
    end

    local function valid()
        return not (IsPedInAnyVehicle(ped, false) or IsEntityDead(ped))
    end
    if disc and DoesEntityExist(disc) then
        TaskTurnPedToFaceEntity(ped, disc, 500)
        Wait(550)
    end
    if not valid() then RemoveAnimDict(dict) return false end
    for _, part in ipairs({
        { 'enter_right_to_baseidle', 1000 },
        { 'enter_to_armraisedidle', 1150 },
    }) do
        TaskPlayAnim(ped, dict, part[1], 8.0, -8.0, part[2], 0, 0.0, false, false, false)
        Wait(part[2])
        if not valid() then
            ClearPedTasks(ped)
            RemoveAnimDict(dict)
            return false
        end
    end
    preparedSpin = { ped = ped, dict = dict }
    return true
end

-- The server broadcast is now the go-ahead for the actual push. Nearby
-- clients receive the same event and wait the same release offset, so the
-- wheel doesn't start rolling before the hand reaches it.
local function releaseSpinAnimation()
    if not preparedSpin then
        print('[HSC Winterfest Wheel] Received spin event without a prepared local animation.')
        return
    end
    local prep = preparedSpin
    preparedSpin = nil
    TaskPlayAnim(prep.ped, prep.dict, 'armraisedidle_to_spinningidle_high',
        8.0, -8.0, 1850, 0, 0.0, false, false, false)
    CreateThread(function()
        Wait(1850)
        if DoesEntityExist(prep.ped) and not IsEntityDead(prep.ped) and
            IsEntityPlayingAnim(prep.ped, prep.dict, 'armraisedidle_to_spinningidle_high', 3) then
            ClearPedTasks(prep.ped)
        end
        RemoveAnimDict(prep.dict)
    end)
end

local function easedSpinProgress(t)
    -- Ease in and out; the old cubic ease-out started instantly at full speed.
    -- This preserves a gradual slowdown without changing the server's result.
    return t * t * (3.0 - 2.0 * t)
end

local function animateWheel(data)
    if isSpinning then return end
    if not createWheel() then return end
    isSpinning = true
    local duration = math.max(4000, math.min(14000, tonumber(data.duration) or 9500))
    local segment = math.max(1, math.min(20, math.floor(tonumber(data.segment) or 1)))
    local target = (-(segment - 1) * 18.0 - (tonumber(data.pointerOffset) or 0.0)) % 360.0
    local startingAngle = discAngle
    -- Rotate forward through six full revolutions and settle on the selected sector,
    -- starting at the current orientation to avoid a jump between consecutive spins.
    local distanceToTarget = (startingAngle - target) % 360.0
    local fullDegrees = 360.0 * 6.0 + distanceToTarget
    local owner = data.player == GetPlayerServerId(PlayerId())
    if owner then releaseSpinAnimation() end
    -- Release happens inside the push clip. Configurable for minor animation
    -- differences between GTA player peds. Does not affect the selected prize.
    local releaseDelay = math.max(150, math.min(600, tonumber(cfg.ReleaseDelayMs) or 500))
    CreateThread(function()
        Wait(releaseDelay)
        local started = GetGameTimer()
        while disc and DoesEntityExist(disc) do
            local t = math.min(1.0, (GetGameTimer() - started) / duration)
            discAngle = (startingAngle - fullDegrees * easedSpinProgress(t)) % 360.0
            -- Rotation order 2 is important. Order 1 produces an obvious tilted
            -- / half-visible wheel at custom headings, as reported by players.
            SetEntityRotation(disc, 0.0, discAngle, heading(), 2, true)
            if t >= 1.0 then break end
            Wait(0)
        end
        discAngle = target
        if disc and DoesEntityExist(disc) then
            SetEntityRotation(disc, 0.0, discAngle, heading(), 2, true)
        end
        isSpinning = false
        if data.player == GetPlayerServerId(PlayerId()) then
            local message = 'You won: ' .. tostring(data.label or 'a prize')
            if data.claimRef then
                message = message .. '\nClaim #' .. tostring(data.code or '?') ..
                    '\nReference: ' .. tostring(data.claimRef) ..
                    '\nOpen a Hotspot Creations support ticket to verify your prize.'
                lib.alertDialog({ header = 'HSC Winterfest Mystery Prize', content = message,
                    centered = true })
            else
                notify(message, true)
            end
        end
    end)
end

local function spinRequest()
    if requesting or isSpinning then return end
    local pos = pos3()
    if not pos or #(GetEntityCoords(PlayerPedId()) - pos) > (tonumber(cfg.InteractionDistance) or 2.7) then
        return notify('Move closer to the Lucky Wheel.', false)
    end
    if IsPedInAnyVehicle(PlayerPedId(), false) or IsEntityDead(PlayerPedId()) then
        return notify('Exit your vehicle and stand beside the wheel.', false)
    end
    requesting = true
    if not approachWheel() then
        requesting = false
        return
    end
    if not prepareSpinAnimation() then
        requesting = false
        return
    end
    local ok, result = pcall(lib.callback.await, 'hsc_winterfest:fair:wheel:spin', false)
    requesting = false
    if not ok or not result or not result.ok then
        cancelSpinPreparation()
        notify(result and result.message or 'Could not start a spin.', false)
        return
    end
    -- Guard against a lost event leaving the player in the raised-arm pose.
    CreateThread(function()
        Wait(3000)
        if preparedSpin and not isSpinning then cancelSpinPreparation() end
    end)
    -- Server broadcasts the same outcome to everyone. The prize was committed server-side.
    notify('Spinning! Good luck...', true)
end

RegisterNetEvent('hsc_winterfest:fair:wheel:requestSpin', spinRequest)

RegisterNetEvent('hsc_winterfest:fair:wheel:animate', function(data)
    if type(data) ~= 'table' or type(data.sequence) ~= 'number' then return end
    if data.sequence <= lastSequence then return end
    lastSequence = data.sequence
    local pos = pos3()
    if not pos or #(GetEntityCoords(PlayerPedId()) - pos) > 90.0 then return end
    animateWheel(data)
end)

-- Visual-only preview on development servers: no server call, spin or rewards.
-- Use /wfwheelpreview 7 to check the spin without using the daily cooldown.
RegisterCommand('wfwheelpreview', function(_, args)
    if not (Config.Testing and Config.Testing.Enabled) then
        return notify('Visual previews require Config.Testing.Enabled on a test server.', false)
    end
    if isSpinning or requesting then return notify('Finish the current spin first.', false) end
    local pos = pos3()
    if not pos or #(GetEntityCoords(PlayerPedId()) - pos) > 15.0 then
        return notify('Stand near the Lucky Wheel to preview the animation.', false)
    end
    requesting = true
    local reached = approachWheel()
    requesting = false
    if not reached then return end
    if not prepareSpinAnimation() then return end
    local sector = math.max(1, math.min(20, math.floor(tonumber(args[1]) or 1)))
    animateWheel({ segment = sector, duration = cfg.SpinDurationMs or 9500,
        player = GetPlayerServerId(PlayerId()), label = 'Visual preview — no reward' })
end, false)

local worldPrompts = not (Config.Diagnostics and Config.Diagnostics.Enabled and Config.Diagnostics.WorldPrompts == false)
if worldPrompts then
    CreateThread(function()
        while true do
            local pos = pos3()
            local ped = PlayerPedId()
            local distance = pos and #(GetEntityCoords(ped) - pos) or 999999.0
            if distance < 80.0 then
                if not disc or not DoesEntityExist(disc) then createWheel() end
                if distance < 35.0 then drawWheelPointer() end
                if distance <= (tonumber(cfg.InteractionDistance) or 2.7) and not isSpinning then
                    if not textVisible then
                        lib.showTextUI('[E] Spin Winterfest Lucky Wheel')
                        textVisible = true
                    end
                    if IsControlJustReleased(0, 38) and not requesting then spinRequest() end
                    Wait(0)
                else
                    if textVisible then lib.hideTextUI() textVisible = false end
                    Wait(distance < 35.0 and 0 or 150)
                end
            else
                if not isSpinning and (base or disc) then removeWheel() end
                Wait(1200)
            end
        end
    end)
end

RegisterCommand('wfwheel', function() spinRequest() end, false)
-- Test walking into the GTA Online spin stance without using a spin or rewards.
RegisterCommand('wfwheelapproach', function()
    if not (Config.Testing and Config.Testing.Enabled) then
        return notify('Approach preview requires Config.Testing.Enabled.', false)
    end
    if requesting or isSpinning then return notify('Wheel is busy.', false) end
    requesting = true
    local reached = approachWheel()
    requesting = false
    if reached then notify('Spin position reached. Adjust SpinPosition X/Y if needed.', true) end
end, false)

-- Stand at the preferred position on your custom map; print a config-ready
-- wheel-relative standing point, without repositioning or consuming a spin.
RegisterCommand('wfwheelstand', function(_, args)
    if not (Config.Testing and Config.Testing.Enabled) then
        return notify('Stand calibration requires Config.Testing.Enabled.', false)
    end
    if args[1] == 'clear' then
        runtimeStand = nil
        return notify('Temporary spin position cleared. Using shared/config.lua settings.', true)
    end
    if isSpinning or requesting then return notify('Wait until the wheel is idle.', false) end
    if not createWheel() then return notify('Wheel is unavailable.', false) end
    local player = GetEntityCoords(PlayerPedId())
    local relative = GetOffsetFromEntityGivenWorldCoords(base, player.x, player.y, player.z)
    local p = pos3()
    local coordinates = { X = relative.x, Y = relative.y, Z = player.z - p.z }
    if args[1] == 'apply' then
        runtimeStand = coordinates
        notify('Temporary spin position applied. Walk away and use /wfwheelapproach to test.', true)
    else
        notify('Spin standing position printed to F8. Use /wfwheelstand apply to test immediately.', true)
    end
    local line = ('SpinPosition = { Enabled = true, X = %.3f, Y = %.3f, Z = %.3f, TimeoutMs = 6500, Tolerance = 0.45 },')
        :format(coordinates.X, coordinates.Y, coordinates.Z)
    print('[HSC Winterfest Wheel] Add inside Wheel config: ' .. line)
end, false)

RegisterCommand('wfwheelpointer', function(_, args)
    if not (Config.Testing and Config.Testing.Enabled) then
        return notify('Pointer calibration requires Config.Testing.Enabled.', false)
    end
    if args[1] == 'reset' then
        pointerX = tonumber(pointerCfg.OffsetX) or 0.0
        pointerY = tonumber(pointerCfg.OffsetY) or -0.22
        pointerZ = tonumber(pointerCfg.OffsetZ) or 0.0
    else
        local axis, change = args[1], tonumber(args[2])
        if (axis ~= 'x' and axis ~= 'y' and axis ~= 'z') or not change or math.abs(change) > 0.5 then
            return notify('Use /wfwheelpointer x|y|z 0.05 or /wfwheelpointer reset', false)
        end
        if axis == 'x' then pointerX = pointerX + change end
        if axis == 'y' then pointerY = pointerY + change end
        if axis == 'z' then pointerZ = pointerZ + change end
    end
    local msg = ('Pointer = { Enabled = true, OffsetX = %.2f, OffsetY = %.2f, OffsetZ = %.2f },')
        :format(pointerX, pointerY, pointerZ)
    print('[HSC Winterfest Wheel] Add inside Wheel config: ' .. msg)
    notify('Pointer coordinates printed to F8.', true)
end, false)

RegisterCommand('wfwheelstatus', function()
    CreateThread(function()
        local ok, data = pcall(lib.callback.await, 'hsc_winterfest:fair:wheel:state', false)
        if not ok or not data or not data.ok then
            return notify(data and data.message or 'Wheel status unavailable.', false)
        end
        local message = ('Free spins remaining: %s'):format(data.remaining)
        if data.nextSpin then message = message .. '\nNext: ' .. os.date('%Y-%m-%d %H:%M', data.nextSpin) end
        if data.last and data.last.label then message = message .. '\nLast prize: ' .. data.last.label end
        notify(message, true)
    end)
end, false)
-- Use while standing at the fair. Moves ONLY the spinning disc for immediate
-- calibration; does not consume a spin or alter player progress.
-- Examples: /wfwheelheight 0.25   /wfwheelheight -0.10   /wfwheelheight reset
RegisterCommand('wfwheelheight', function(_, args)
    if isSpinning then return notify('Adjust the wheel after the spin finishes.', false) end
    local input = args[1]
    if not input then
        return notify(('Current disc adjustment: %.2fm. Use /wfwheelheight 0.25 or -0.25.'):format(wheelHeightAdjustment), true)
    end
    if input == 'reset' then
        wheelHeightAdjustment = tonumber(cfg.WheelZOffset) or 0.0
    else
        local delta = tonumber(input)
        if not delta or math.abs(delta) > 2.0 then
            return notify('Use a height step between -2.0 and 2.0 metres.', false)
        end
        wheelHeightAdjustment = math.max(-5.0, math.min(5.0, wheelHeightAdjustment + delta))
    end
    setDiscTransform()
    local line = ('WheelZOffset = %.2f,'):format(wheelHeightAdjustment)
    print('[HSC Winterfest Wheel] Copy to Config.Activities.Fair.Wheel: ' .. line)
    notify(('Disc height adjusted to %.2fm. Copy %s from F8 into your config to keep it.'):format(wheelHeightAdjustment, line), true)
end, false)

-- Adjust the disc relative to the illuminated frame in the wheel's LOCAL axes.
-- /wfwheeloffset x 0.10   /wfwheeloffset y -0.10
-- /wfwheeloffset reset
RegisterCommand('wfwheeloffset', function(_, args)
    if isSpinning then return notify('Adjust the wheel after the spin finishes.', false) end
    if args[1] == 'reset' then
        discOffsetX = tonumber(cfg.DiscOffsetX) or 0.0
        discOffsetY = tonumber(cfg.DiscOffsetY) or 0.0
    else
        local axis = args[1]
        local value = tonumber(args[2])
        if (axis ~= 'x' and axis ~= 'y') or not value or math.abs(value) > 1.0 then
            return notify('Use /wfwheeloffset x 0.10 or /wfwheeloffset y -0.10', false)
        end
        if axis == 'x' then discOffsetX = math.max(-3.0, math.min(3.0, discOffsetX + value)) end
        if axis == 'y' then discOffsetY = math.max(-3.0, math.min(3.0, discOffsetY + value)) end
    end
    setDiscTransform()
    print(('[HSC Winterfest Wheel] Save inside Wheel config: DiscOffsetX = %.2f, DiscOffsetY = %.2f, WheelZOffset = %.2f,')
        :format(discOffsetX, discOffsetY, wheelHeightAdjustment))
    notify(('Disc offset: X %.2f / Y %.2f. Values printed to F8.'):format(discOffsetX, discOffsetY), true)
end, false)

RegisterCommand('wfwheeldebug', function()
    local pos = pos3()
    if not pos then return notify('No configured wheel location.', false) end
    if not disc or not DoesEntityExist(disc) then createWheel() end
    local bz = base and DoesEntityExist(base) and GetEntityCoords(base).z or nil
    local dz = disc and DoesEntityExist(disc) and GetEntityCoords(disc).z or nil
    print(('[HSC Winterfest Wheel] Ground %.3f | Base origin %s | Disc origin %s | X %.2f Y %.2f Z %.2f | Roll %.1f | Heading %.1f | Rotation order 2'):format(
        pos.z, tostring(bz), tostring(dz), discOffsetX, discOffsetY,
        wheelHeightAdjustment, discAngle, heading()))
    notify('Wheel positioning information printed to F8.', true)
end, false)

RegisterCommand('wfwheelplace', function()
    local c = GetEntityCoords(PlayerPedId())
    local h = GetEntityHeading(PlayerPedId())
    local setting = ('vec4(%.3f, %.3f, %.3f, %.1f)'):format(c.x,c.y,c.z,h)
    print('[HSC Winterfest Wheel] Suggested placement: ' .. setting)
    notify('Wheel placement coordinates printed to F8.', true)
end, false)
RegisterCommand('wfwheelgps', function()
    local p = pos3()
    if p then
        SetNewWaypoint(p.x + 0.0, p.y + 0.0)
        notify('GPS set to Winterfest Lucky Wheel.', true)
    end
end, false)
AddEventHandler('onResourceStop', function(name)
    if name == GetCurrentResourceName() then
        cancelSpinPreparation()
        removeWheel()
    end
end)
