-- Operation Santa finale actor. Local-only; not an actual synchronized NPC or custom outfit.
if not Config.Activities.Santa.Enabled then return end
WinterfestClientPrompts.Santa = { airfield = 'Who did the sleigh tag say to visit next?' }
local finale = Config.Activities.Santa.Nodes[#Config.Activities.Santa.Nodes]
local santaPed = nil
local function clear()
    if santaPed and DoesEntityExist(santaPed) then DeletePed(santaPed) end
    santaPed = nil
end
local function loadModel(name)
    local hash = GetHashKey(name)
    if not IsModelInCdimage(hash) or not IsModelValid(hash) then return nil end
    RequestModel(hash)
    local timeout = GetGameTimer() + 3000
    while not HasModelLoaded(hash) and GetGameTimer() < timeout do Wait(50) end
    if HasModelLoaded(hash) then return hash end
    return nil
end
if not (Config.Diagnostics and Config.Diagnostics.Enabled and Config.Diagnostics.SantaNPC == false) then
CreateThread(function()
    while true do
        Wait(3200)
        local here = GetEntityCoords(PlayerPedId())
        if #(here - finale.coords) < 70 then
            if not santaPed then
                local status = lib.callback.await('hsc_winterfest:core:getActivity', false, 'Santa')
                if status and status.ok and status.progress.step == #Config.Activities.Santa.Nodes and
                    not status.progress.completed then
                    local hash = loadModel('u_m_y_santa_01') or loadModel('a_m_m_business_01')
                    if hash then
                        local c = finale.coords
                        santaPed = CreatePed(4, hash, c.x + 1.5, c.y + 1.0, c.z - 1.0, 160.0, false, false)
                        SetEntityAsMissionEntity(santaPed, true, true)
                        SetEntityInvincible(santaPed, true)
                        FreezeEntityPosition(santaPed, true)
                        SetBlockingOfNonTemporaryEvents(santaPed, true)
                        SetModelAsNoLongerNeeded(hash)
                    end
                end
            end
        else clear() end
    end
end)
end
AddEventHandler('onResourceStop', function(resource)
    if resource == GetCurrentResourceName() then clear() end
end)


-- Local teleport only for staff whose server has explicitly enabled QA mode.
-- The server chooses the destination from configured Santa nodes; the client
-- cannot supply arbitrary coordinates through the QA command.
RegisterNetEvent('hsc_winterfest:qa:teleportToSanta', function(nodeId)
    if not (Config.Testing and Config.Testing.Enabled) then return end
    local target
    for _, node in ipairs(Config.Activities.Santa.Nodes) do
        if node.id == nodeId then target = node break end
    end
    if not target then return end
    local ped = PlayerPedId()
    local entity = IsPedInAnyVehicle(ped, false) and GetVehiclePedIsIn(ped, false) or ped
    RequestCollisionAtCoord(target.coords.x, target.coords.y, target.coords.z)
    -- Do NOT fade the screen or take NUI focus; teleport should never trap UI.
    SetEntityCoords(entity, target.coords.x, target.coords.y, target.coords.z + 0.6,
        false, false, false, false)
    SetNewWaypoint(target.coords.x, target.coords.y)
    lib.notify({ title = 'Winterfest QA', description = 'Arrived at ' .. target.label,
        type = 'inform', duration = 6000 })
end)
