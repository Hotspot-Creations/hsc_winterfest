-- HSC Winterfest #13: Christmas Photo Challenge — scripted camera, no NUI.
-- Captures a passport/journal entry, NOT an uploaded screenshot or saved image file.
local active = false
local camera = nil
local captureToken = nil

local function notify(message, good)
    lib.notify({ title = 'Winterfest Photo Journal', description = message,
        type = good and 'success' or 'inform', duration = 4900 })
end

local function overlay(text, y, scale)
    SetTextFont(4)
    SetTextScale(0.0, scale or 0.34)
    SetTextColour(255, 255, 255, 235)
    SetTextOutline()
    SetTextCentre(true)
    BeginTextCommandDisplayText('STRING')
    AddTextComponentSubstringPlayerName(text)
    EndTextCommandDisplayText(0.5, y)
end

local function clearCamera()
    if camera and DoesCamExist(camera) then
        RenderScriptCams(false, false, 0, true, true)
        SetCamActive(camera, false)
        DestroyCam(camera, false)
    end
    camera = nil
    active = false
end

WinterfestPhotoActive = function() return active end

-- A server-issued session is required for a claim. The server validates distance,
-- eligibility, session age, and persistent progress again at reward time.
WinterfestPhotoCapture = function(node)
    if active or type(node) ~= 'table' or type(node.id) ~= 'string' then return false end
    local cfg = Config.Activities and Config.Activities.Photos
    if not cfg or not cfg.Enabled then return false end
    local ped = PlayerPedId()
    if IsPedInAnyVehicle(ped, false) then
        notify('Step out of your vehicle to take a photo.', false)
        return false
    end
    if IsEntityDead(ped) then return false end
    local reply = lib.callback.await('hsc_winterfest:photos:begin', false, node.id)
    if not reply or not reply.ok then
        notify(reply and reply.message or 'Photo session unavailable.', false)
        return false
    end
    captureToken = reply.token
    local opt = cfg.Camera or {}
    local fov = tonumber(opt.DefaultFov) or 55.0
    local minFov = tonumber(opt.MinFov) or 30.0
    local maxFov = tonumber(opt.MaxFov) or 75.0
    if minFov >= maxFov then minFov, maxFov = 30.0, 75.0 end
    fov = math.max(minFov, math.min(maxFov, fov))
    local minAim = math.max(2400, math.floor(tonumber(opt.MinAimMs) or 2800))
    local timeout = math.max(minAim + 5000, math.floor(tonumber(opt.TimeoutMs) or 90000))
    local speed = math.max(1.0, math.min(18.0, tonumber(opt.LookSensitivity) or 6.0))
    local start = GetGameTimer()
    local yaw = GetEntityHeading(ped)
    local pitch = -4.0
    local taken = false
    local ok, err = pcall(function()
        active = true
        -- No player task or world freeze: controls below prevent walking/shooting.
        camera = CreateCam('DEFAULT_SCRIPTED_CAMERA', true)
        if not camera or camera == 0 or not DoesCamExist(camera) then
            error('Could not create the FiveM photo camera')
        end
        local pos = GetOffsetFromEntityInWorldCoords(ped, 0.0, 0.0, 1.55)
        SetCamCoord(camera, pos.x, pos.y, pos.z)
        SetCamRot(camera, pitch, 0.0, yaw, 2)
        SetCamFov(camera, fov)
        SetCamActive(camera, true)
        RenderScriptCams(true, false, 0, true, true)
        while true do
            Wait(0)
            if IsPauseMenuActive() or IsEntityDead(ped) or
                #(GetEntityCoords(ped) - node.coords) > (Config.ActivityServerDistance or 6.0) then
                break
            end
            if GetGameTimer() - start > timeout then break end
            DisableAllControlActions(0)
            yaw = yaw - GetDisabledControlNormal(0, 1) * speed
            pitch = math.max(-75.0, math.min(65.0, pitch - GetDisabledControlNormal(0, 2) * speed))
            SetCamRot(camera, pitch, 0.0, yaw, 2)
            if IsDisabledControlJustPressed(0, 241) then fov = math.max(minFov, fov - 5.0) end
            if IsDisabledControlJustPressed(0, 242) then fov = math.min(maxFov, fov + 5.0) end
            SetCamFov(camera, fov)
            DrawRect(0.5, 0.057, 0.89, 0.063, 10, 21, 30, 158)
            DrawRect(0.5, 0.937, 0.89, 0.055, 10, 21, 30, 158)
            overlay('WINTERFEST PHOTO JOURNAL  |  ' .. (node.label or 'Holiday Snapshot'), 0.038, 0.36)
            overlay('Mouse: aim    Wheel: zoom    E: capture    Backspace: cancel', 0.919, 0.34)
            DrawRect(0.5, 0.5, 0.002, 0.024, 255, 255, 255, 175)
            DrawRect(0.5, 0.5, 0.016, 0.002, 255, 255, 255, 175)
            if GetGameTimer() - start < minAim then
                overlay('Compose your shot...', 0.85, 0.38)
            else
                overlay('READY TO CAPTURE', 0.85, 0.38)
            end
            if IsDisabledControlJustPressed(0, 177) or IsDisabledControlJustPressed(0, 200) then
                break
            end
            if IsDisabledControlJustPressed(0, 38) and GetGameTimer() - start >= minAim then
                taken = true
                PlaySoundFrontend(-1, 'SELECT', 'HUD_FRONTEND_DEFAULT_SOUNDSET', true)
                break
            end
        end
    end)
    clearCamera() -- Always restore normal gameplay view and controls.
    local token = captureToken
    captureToken = nil
    if not ok then
        print('[HSC Winterfest Photos] Photo camera failed: ' .. tostring(err))
        notify('Camera unavailable. Check F8 for the error.', false)
    elseif taken then
        return true, token
    end
    TriggerServerEvent('hsc_winterfest:photos:cancel', token)
    return false
end

AddEventHandler('onResourceStop', function(resource)
    if resource ~= GetCurrentResourceName() then return end
    clearCamera()
end)
