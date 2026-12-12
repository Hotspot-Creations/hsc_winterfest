RegisterKeyMapping=function() end
vec4 = function(x,y,z,w) return {x=x,y=y,z=z,w=w} end
vector4 = vec4
-- QA smoke test: turning diagnostics flags off suppresses automatic client activity.
local root = arg[0]:match('^(.*)/tests/') or '.'
local threads, points, commands, events = 0,0,0,0
vec3=function(x,y,z) return {x=x,y=y,z=z} end
lib={ points={new=function() points=points+1; return {} end} }
CreateThread=function(_) threads=threads+1 end
RegisterCommand=function(_,_) commands=commands+1 end
RegisterNetEvent=function(_,_) events=events+1 end
AddEventHandler=function(_,_) events=events+1 end
GetCurrentResourceName=function() return 'HSC_Winterfest' end
local ok,err=pcall(dofile,root..'/shared/config.lua');assert(ok,err)
assert(Config.Diagnostics.Enabled==true)
for k in pairs(Config.Diagnostics) do
    if k ~= 'Enabled' then Config.Diagnostics[k] = false end
end
for _, file in ipairs({'client/diagnostics.lua','core/client.lua','santa/client.lua','rescues/client.lua','client/main.lua','advent/client.lua','charity/client.lua'}) do
  local okay, message=pcall(dofile,root..'/'..file)
  assert(okay, file..' startup: '..tostring(message))
end
assert(threads==0, 'Safe start unexpectedly created '..threads..' client threads')
assert(points==0, 'Safe start unexpectedly registered '..points..' proximity points')
assert(commands>2, 'Expected manual commands to remain available')
print(('PASS disabled automatic client features: %d world threads, %d points, %d manual commands'):format(threads,points,commands))
