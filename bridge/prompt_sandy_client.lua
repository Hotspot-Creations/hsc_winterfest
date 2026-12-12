-- Client display/reporting layer only. Do not trust this for gameplay authorization.
local status={ maps={}, activities={}, sections={}, sites={}, summary={} }
local function update(nextStatus)
    if type(nextStatus)~='table' then return end
    status=nextStatus
    SendNUIMessage({ action='winterfest:mapStatus', payload=status })
    TriggerEvent('hsc_winterfest:bridge:mapStatusUpdated', status)
end
RegisterNetEvent('hsc_winterfest:bridge:promptSandyStatus', update)
CreateThread(function()
    Wait(900)
    update(GlobalState.hscWinterfestMapStatus)
end)

-- Fallback in-game UI even if the custom NUI panel has not yet been wired in.
RegisterCommand('wfmap',function()
    local opts={}
    local function addEntries(group,label)
        for _,item in pairs(group or {}) do
            if not item.available then
                opts[#opts+1]={
                    title=label..' — '..(item.label or item.id),
                    description=item.reason or 'Disabled: required map missing.',
                    icon='triangle-exclamation',
                    disabled=true,
                }
            end
        end
    end
    addEntries(status.activities,'Activity')
    addEntries(status.sections,'Section')
    addEntries(status.sites,'Fireworks')
    if #opts==0 then
        opts[1]={title='No unavailable configured sections',description='Any map-independent activities remain available.', icon='circle-check'}
    end
    table.sort(opts,function(a,b) return a.title<b.title end)
    lib.registerContext({id='hsc_winterfest_map_status',title='Winterfest Map Availability',options=opts})
    lib.showContext('hsc_winterfest_map_status')
end,false)
exports('GetPromptSandyStatus',function() return status end)
