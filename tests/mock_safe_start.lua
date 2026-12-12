vec4 = function(x,y,z,w) return {x=x,y=y,z=z,w=w} end
vector4 = vec4
-- Test v0.6.4 startup feature toggles and their documented baseline.
local root = arg[0]:match('^(.*)/tests/') or '.'
vec3=function(x,y,z) return {x=x,y=y,z=z} end
dofile(root..'/shared/config.lua')
assert(Config.Diagnostics.Enabled == true)
for _,key in ipairs({'WorldPrompts','RaceMarkers','DecorationGlow','SantaNPC','RescueNPCs','AdventKiosks','CharityStations'}) do
    assert(Config.Diagnostics[key]==true,key..' default must match the successfully tested v0.6.3 toggles')
end
assert(Config.UI.Enabled==true)
print('PASS v0.6.4 startup defaults: diagnostics retained and dashboard opt-in by command')
