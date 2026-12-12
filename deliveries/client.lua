-- HSC Winterfest: Santa's Delivery Service vehicle controller.
-- No NUI or automatic world threads. Only runs after an authorized parcel
-- pickup or when the player explicitly uses /wfdeliveryvan.
local busy = false
local deliveryBlip = nil

local function show(message, good)
    lib.notify({ title = "Santa's Delivery Service", description = message,
        type = good and 'success' or 'error', duration = 4500 })
end

local function clearBlip()
    if deliveryBlip and DoesBlipExist(deliveryBlip) then RemoveBlip(deliveryBlip) end
    deliveryBlip = nil
end

local function pointToVan(response, setGps)
    if not response or not response.coords then return end
    local p = response.coords
    -- A successful pickup already sets GPS to the delivery address. Never
    -- overwrite that route just because the van was created nearby.
    if setGps then SetNewWaypoint(p.x + 0.0, p.y + 0.0) end
    clearBlip()
    if response.netId and response.netId > 0 then
        -- Network IDs sometimes stream in a little later than the server reply.
        CreateThread(function()
            for _ = 1, 30 do
                local vehicle = NetToVeh(response.netId)
                if vehicle and vehicle ~= 0 and DoesEntityExist(vehicle) then
                    deliveryBlip = AddBlipForEntity(vehicle)
                    SetBlipSprite(deliveryBlip, 67)
                    SetBlipColour(deliveryBlip, 1)
                    SetBlipScale(deliveryBlip, 0.85)
                    BeginTextCommandSetBlipName('STRING')
                    AddTextComponentString('Winterfest Delivery Van')
                    EndTextCommandSetBlipName(deliveryBlip)
                    if not response.reused then
                        -- Standard GTA V red/white palette; no external vehicle assets.
                        if NetworkHasControlOfEntity(vehicle) then
                            if response.plate then SetVehicleNumberPlateText(vehicle, response.plate) end
                            SetVehicleColours(vehicle, 27, 111)
                            SetVehicleDirtLevel(vehicle, 0.0)
                        end
                    end
                    return
                end
                Wait(200)
            end
        end)
    end
end

local function requestVan(action, automatic)
    if busy then return end
    local cfg = Config.Activities and Config.Activities.Deliveries
    if not cfg or not cfg.Enabled or (cfg.Vehicle and cfg.Vehicle.Enabled == false) then return end
    busy = true
    local response = lib.callback.await('hsc_winterfest:deliveries:vehicle', false, action)
    busy = false
    if not response then return show('No response from the Winterfest delivery server.', false) end
    if not response.ok then
        if not automatic then show(response.message, false) end
        return
    end
    if action == 'return' then clearBlip()
    else pointToVan(response, action == 'locate') end
    show(response.message, true)
end

AddEventHandler('hsc_winterfest:deliveries:parcelCollected', function()
    local cfg = Config.Activities and Config.Activities.Deliveries
    if cfg and cfg.Vehicle and cfg.Vehicle.Enabled == false then return end
    if cfg and cfg.Vehicle and cfg.Vehicle.AutoSpawn == false then return end
    requestVan('spawn', true)
end)

RegisterCommand('wfdeliveryvan', function(_, args)
    local action = args and (args[1] or 'spawn'):lower() or 'spawn'
    if action ~= 'spawn' and action ~= 'locate' and action ~= 'return' then
        return show('Use /wfdeliveryvan, /wfdeliveryvan locate, or /wfdeliveryvan return.', false)
    end
    requestVan(action, false)
end, false)

AddEventHandler('onResourceStop', function(name)
    if name == GetCurrentResourceName() then clearBlip() end
end)
