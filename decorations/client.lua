-- Local decoration light effects (no map changes).
local function wfAutoEnabled(key)
    return not (Config.Diagnostics and Config.Diagnostics.Enabled and Config.Diagnostics[key] == false)
end
-- A local glow pulse provides a visible reaction without editing Prompt's
-- custom map props or trying to take over the server's weather/timecycle.
local glows = {}
RegisterNetEvent('hsc_winterfest:core:lightGlow', function(coords)
    glows[#glows+1] = { coords = coords, endsAt = GetGameTimer() + 9500 }
end)
if wfAutoEnabled('DecorationGlow') then
CreateThread(function()
    while true do
        if #glows == 0 then Wait(1000)
        else
            local now = GetGameTimer()
            for i = #glows, 1, -1 do
                local g = glows[i]
                if now > g.endsAt then table.remove(glows, i)
                else DrawLightWithRange(g.coords.x, g.coords.y, g.coords.z + 1.9, 255, 170, 45, 5.5, 2.1) end
            end
            Wait(0)
        end
    end
end)
end
