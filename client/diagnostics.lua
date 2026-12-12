-- Winterfest v0.6.4 diagnostics: this script does not fade screens, take focus, or alter cameras.
local d = Config.Diagnostics or {}
local testing = Config.Testing and Config.Testing.Enabled == true
if testing then
    print(('[HSC Winterfest QA v0.6.4] client loaded; safe mode=%s; resource=%s'):format(tostring(d.Enabled), GetCurrentResourceName()))
for _, name in ipairs({'WorldPrompts','RaceMarkers','DecorationGlow','SantaNPC','RescueNPCs','AdventKiosks','CharityStations'}) do
    print(('[HSC Winterfest QA] %-18s %s'):format(name, tostring(d[name])))
    end
end
if testing then
    RegisterCommand('wfdiag', function()
    local ped = PlayerPedId()
    local coords = GetEntityCoords(ped)
    local faded = IsScreenFadedOut()
    local fadingOut = IsScreenFadingOut()
    local fadingIn = IsScreenFadingIn()
    print(('[HSC Winterfest QA] ped=%s coords=%.1f,%.1f,%.1f screen faded=%s fadingOut=%s fadingIn=%s'):format(
        tostring(ped), coords.x, coords.y, coords.z, tostring(faded), tostring(fadingOut), tostring(fadingIn)))
    if lib and lib.notify then
        lib.notify({title='Winterfest Diagnostics', description=('Black/faded screen native: %s. Details in F8.'):format(tostring(faded)), type='inform'})
    end
    end, false)
end -- developer-only diagnostics
