-- Holiday Racing: two independently configured courses, one GPS, in-world gates.
-- No browser UI or weather requirement. Does not spawn vehicles.
local cfg = Config.Activities and Config.Activities.Racing
if not cfg or not cfg.Enabled then return end
local settings = cfg.Race or {}
-- v0.6.37: route initialization fallback. The manifest should still load
-- racing/routes.lua, but a missed manifest update must never disable Racing.
local function winterfestEnsureRoutes(activity)
    if type(activity._Routes) == 'table' and
        type(activity._Routes.short) == 'table' and
        type(activity._Routes.perimeter) == 'table' and
        type(activity._RouteByNode) == 'table' then
        return activity._Routes
    end

    local supplied = type(activity.Routes) == 'table' and activity.Routes or {}
    local shortSettings = type(supplied.short) == 'table' and supplied.short or {}
    local perimeterSettings = type(supplied.perimeter) == 'table' and supplied.perimeter or {}
    local function build(id, settings, fallbackNodes, title, reward, duration)
        local nodes = type(settings.Nodes) == 'table' and settings.Nodes or fallbackNodes
        local route = {
            id = id,
            title = tostring(settings.Title or title),
            enabled = false,
            nodes = {},
            reward = math.max(0, math.floor(tonumber(settings.CompletionReward) or reward)),
            duration = math.max(60, math.floor(tonumber(settings.MaxRaceSeconds) or duration)),
        }
        if settings.Enabled == false then
            print(('[HSC Winterfest Racing] %s explicitly disabled.'):format(id))
            return route
        end
        if type(nodes) ~= 'table' or #nodes < 3 or
            type(nodes[1]) ~= 'table' or nodes[1].id ~= 'start' or
            type(nodes[#nodes]) ~= 'table' or nodes[#nodes].id ~= 'finish' then
            print(('[HSC Winterfest Racing] %s invalid: need start, one or more cp, finish. Found %d nodes; first=%s last=%s.'):format(
                id, type(nodes) == 'table' and #nodes or 0,
                type(nodes) == 'table' and type(nodes[1]) == 'table' and tostring(nodes[1].id) or 'nil',
                type(nodes) == 'table' and type(nodes[#nodes]) == 'table' and tostring(nodes[#nodes].id) or 'nil'))
            return route
        end
        local seen = {}
        for i, node in ipairs(nodes) do
            if type(node) ~= 'table' or type(node.id) ~= 'string' or
                seen[node.id] or node.coords == nil then
                print(('[HSC Winterfest Racing] %s invalid gate #%d'):format(id, i))
                return route
            end
            seen[node.id] = true
            route.nodes[#route.nodes + 1] = {
                id = ('race_%s_%s'):format(id, node.id),
                label = node.label or ('Gate ' .. i),
                coords = node.coords,
                detail = node.detail or 'Holiday race gate',
                _routeId = id,
                _routeIndex = i,
            }
        end
        route.enabled = true
        return route
    end
    local routes = {
        short = build('short', shortSettings, activity.Nodes,
            'Holiday Sprint', tonumber(activity.CompletionReward) or 200,
            tonumber(activity.MaxRaceSeconds) or 2400),
        perimeter = build('perimeter', perimeterSettings, nil,
            'San Andreas Perimeter Rally', 500, 7200),
    }
    local merged, byNode = {}, {}
    for _, id in ipairs({'short', 'perimeter'}) do
        local route = routes[id]
        if route.enabled then
            for _, node in ipairs(route.nodes) do
                merged[#merged + 1] = node
                byNode[node.id] = route
            end
        end
    end
    activity._Routes = routes
    activity._RouteByNode = byNode
    activity.Nodes = merged
    activity._RoutesPrepared = true
    print(('[HSC Winterfest Racing] Recovered routes: short=%s (%d nodes), perimeter=%s (%d nodes).'):format(
        routes.short.enabled and 'ready' or 'invalid/disabled', #routes.short.nodes,
        routes.perimeter.enabled and 'ready' or 'invalid/disabled', #routes.perimeter.nodes))
    return routes
end

local routes = winterfestEnsureRoutes(cfg)
local selected = routes.short and routes.short.enabled and 'short' or 'perimeter'
local running, currentRoute, target = false, nil, nil
local elapsedBase, syncedAt, blip = 0, 0, nil
local lastSync, retryAt, lastAutoAttempt, stopped = -30000, 0, -10000, false
local preRaceGps = false

local function notice(msg, success)
    lib.notify({title='Winterfest Holiday Racing',description=tostring(msg),type=success and 'success' or 'inform',duration=4200})
end
local function fmt(seconds)
    seconds = math.max(0,math.floor(seconds or 0))
    return ('%02d:%02d'):format(math.floor(seconds/60),seconds%60)
end
local function routeFor(id) local r=routes[id]; return r and r.enabled and r or nil end
local function nextNode(id)
    for _, node in ipairs(cfg.Nodes or {}) do if node.id == id then return node end end
end
local function wipeBlip()
    if blip and DoesBlipExist(blip) then RemoveBlip(blip) end
    blip = nil
end
local function mode()
    local v=tostring(settings.GPSMode or 'orange'):lower()
    return (v=='orange' or v=='purple' or v=='off') and v or 'orange'
end
local function setTarget(node,force)
    if not force and target and node and target.id==node.id then return end
    target=node
    wipeBlip()
    if not node then return end
    blip=AddBlipForCoord(node.coords.x,node.coords.y,node.coords.z)
    SetBlipSprite(blip,1)
    SetBlipColour(blip,tonumber(settings.BlipColor) or 47)
    SetBlipScale(blip,0.85)
    if settings.ClearPersonalWaypoint ~= false then SetWaypointOff() end
    if mode()=='orange' then
        SetBlipRoute(blip,true)
        SetBlipRouteColour(blip,tonumber(settings.RouteColor) or 47)
    elseif mode()=='purple' then SetNewWaypoint(node.coords.x,node.coords.y) end
    BeginTextCommandSetBlipName('STRING')
    AddTextComponentString('Winterfest: ' .. (node.label or 'Gate'))
    EndTextCommandSetBlipName(blip)
end
local function navigate(id)
    if running and target then setTarget(target,true); return true end
    if id and routeFor(id) then selected=id end
    local route=routeFor(selected)
    if not route then return false end
    preRaceGps=true
    setTarget(route.nodes[1],true)
    return true
end
WinterfestRacingNavigate = navigate
AddEventHandler('hsc_winterfest:racing:navigate',function(id) navigate(id) end)
local function clearRun(keepStart)
    running,currentRoute=false,nil
    elapsedBase,syncedAt=0,0
    preRaceGps=keepStart==true
    setTarget(nil)
    if WinterfestRacingSetTarget then WinterfestRacingSetTarget(nil) end
end
local function sync(force)
    local now=GetGameTimer()
    if not force and now-lastSync<15000 then return end
    lastSync=now
    local ok,state=pcall(lib.callback.await,'hsc_winterfest:racing:status',false)
    if not ok or not state or not state.ok then retryAt=now+7000; return end
    if state.running and routeFor(state.routeId) then
        running,currentRoute=true,state.routeId
        selected=currentRoute
        preRaceGps=false
        elapsedBase,syncedAt=state.elapsed or 0,now
        local node=nextNode(state.nextNodeId)
        setTarget(node)
        if WinterfestRacingSetTarget then WinterfestRacingSetTarget(node) end
    elseif not preRaceGps then
        clearRun(false)
    end
    retryAt=now+30000
end
AddEventHandler('hsc_winterfest:racing:result',function(response)
    if not response or not response.ok then return end
    if response.raceFinished then
        local finished=routeFor(response.raceRoute)
        clearRun(false)
        notice((finished and finished.title or 'Race') .. ' complete!',true)
        return
    end
    local node=nextNode(response.raceNextId)
    if not node then return end
    running,currentRoute=true,response.raceRoute
    selected=currentRoute or selected
    preRaceGps=false
    elapsedBase,syncedAt=tonumber(response.raceElapsed) or 0,GetGameTimer()
    setTarget(node,true)
    if WinterfestRacingSetTarget then WinterfestRacingSetTarget(node) end
end)
-- The race list is always a *player decision*. Server config defines courses,
-- but never picks a course for somebody at a start gate.
local function startRadius()
    return math.min(29.0, math.max(4.0, tonumber(settings.CheckpointRadius) or 14.0) - 1.0)
end
local function nearCourseStart(route, pos)
    return route and route.nodes and route.nodes[1] and
        #(pos - route.nodes[1].coords) < startRadius()
end
local function nearestCourseStart(pos)
    local nearest, distance = nil, math.huge
    for _, id in ipairs({'short', 'perimeter'}) do
        local route = routeFor(id)
        if route and route.nodes[1] then
            local d = #(pos - route.nodes[1].coords)
            if d < distance then nearest, distance = route.nodes[1], d end
        end
    end
    return nearest, distance
end
local function openMenu()
    local ok,state=pcall(lib.callback.await,'hsc_winterfest:racing:status',false)
    if ok and state and state.ok and state.running then
        notice(('Active: %s (%s). Use /wfracegps to return to your next gate, or /wfracecancel.'):format(
            (routeFor(state.routeId) or {}).title or state.routeId,fmt(state.elapsed)),true)
        navigate()
        return
    end
    local options={}
    for _, id in ipairs({'short','perimeter'}) do
        local route=routeFor(id)
        if route then
            local record=ok and state and state.routes and state.routes[id] or {}
            local here=nearCourseStart(route,GetEntityCoords(PlayerPedId()))
            local desc=('%d gates • %s limit • best %s • %s'):format(
                #route.nodes-2,fmt(route.duration),record.best and fmt(record.best) or 'none',
                here and 'Start here' or 'Navigate to start')
            options[#options+1]={title=route.title,description=desc,icon='flag-checkered',onSelect=function()
                selected=id
                if nearCourseStart(route,GetEntityCoords(PlayerPedId())) then
                    local ped=PlayerPedId()
                    local veh=GetVehiclePedIsIn(ped,false)
                    if veh==0 or GetPedInVehicleSeat(veh,-1)~=ped then
                        notice('Get into the driver seat to start ' .. route.title .. '.',false)
                        return
                    end
                    -- This still uses the existing trusted core action and server checks.
                    if WinterfestPerformActivity then
                        WinterfestPerformActivity('Racing',route.nodes[1].id)
                    else
                        notice('Race interaction is not ready. Please retry.',false)
                    end
                else
                    navigate(id)
                    notice(route.title .. ': drive to the start gate, then press E to choose and start.',true)
                end
            end}
        end
    end
    if #options==0 then
        local a, b = routes.short, routes.perimeter
        print(('[HSC Winterfest Racing] No courses in menu. short=%s perimeter=%s; check shared/config.lua and that racing/routes.lua is in fxmanifest.lua shared_scripts.'):format(
            a and tostring(a.enabled) or 'missing', b and tostring(b.enabled) or 'missing'))
        return notice('No valid courses. Check F8 for the exact route configuration problem.',false)
    end
    lib.registerContext({id='hsc_wf_races',title='Winterfest: Choose Your Race',options=options})
    lib.showContext('hsc_wf_races')
end
WinterfestRacingOpenMenu=openMenu
AddEventHandler('hsc_winterfest:racing:openMenu',openMenu)
RegisterCommand('wfrace',openMenu,false)
RegisterCommand('wfraces',openMenu,false)
RegisterCommand('wfracegps',function(_,args)
    local id=args and args[1] or nil
    if id and not routeFor(id) then return notice('Unknown or disabled route. Use short or perimeter.',false) end
    if not navigate(id) then return notice('No racing route available.',false) end
    notice(running and 'Next gate marked.' or 'Race start marked.',true)
end,false)
RegisterCommand('wfracestatus',function()
    local ok,s=pcall(lib.callback.await,'hsc_winterfest:racing:status',false)
    if not ok or not s or not s.ok then return notice('Race status unavailable.',false) end
    if s.running then
        return notice(('%s • %s • gate %d • max %s'):format(
            (routeFor(s.routeId) or {}).title or s.routeId,fmt(s.elapsed),s.nextIndex,fmt(s.duration)),true)
    end
    local parts={}
    for _,id in ipairs({'short','perimeter'}) do
        local r=routeFor(id)
        local record=s.routes and s.routes[id]
        if r then parts[#parts+1]=r.title .. ': ' .. (record and record.best and fmt(record.best) or 'no best yet') end
    end
    notice(#parts>0 and table.concat(parts,' | ') or 'No active routes.',true)
    sync(true)
end,false)
RegisterCommand('wfracecancel',function()
    local ok,res=pcall(lib.callback.await,'hsc_winterfest:racing:cancel',false)
    if not ok or not res then return notice('Server unavailable.',false) end
    if res.ok then clearRun(false) end
    notice(res.message,res.ok)
end,false)

-- Local gate recorder. Prints only; owners paste results into shared/config.lua.
-- No privileged state changes and no player reward from recording.
local recordings={short={},perimeter={}}
local function canRecord() return Config.Testing and Config.Testing.Enabled==true end
local function selectRecordingRoute(arg)
    return (arg=='short' or arg=='perimeter') and arg or selected
end
RegisterCommand('wfracepoint',function(_,args)
    if not canRecord() then return notice('Enable Config.Testing.Enabled on a staging server.',false) end
    local id,verb
    if args[1]=='short' or args[1]=='perimeter' then id=args[1];verb=args[2] else id=selectRecordingRoute();verb=args[1] end
    if id~='short' and id~='perimeter' then return notice('Select a route with /wfraces first.',false) end
    local list=recordings[id]
    verb=tostring(verb or ''):lower()
    if verb=='clear' then recordings[id]={};return notice(id .. ' recording cleared.',true) end
    if verb=='undo' then if #list>0 then table.remove(list) end;return notice(('Recorded %d gates for %s'):format(#list,id),true) end
    if #list>=80 then return notice('80-gate limit reached.',false) end
    if #list==0 and verb~='start' then return notice('Begin with /wfracepoint ' .. id .. ' start.',false) end
    if #list>0 and verb=='start' then return notice('Clear that recording to set a new start.',false) end
    if verb=='finish' and #list<2 then return notice('Add at least one checkpoint before finishing.',false) end
    if #list>0 and list[#list].id=='finish' then return notice('This route already has a finish gate.',false) end
    local ped=PlayerPedId()
    local veh=GetVehiclePedIsIn(ped,false)
    local entity=veh~=0 and veh or ped
    local pos=GetEntityCoords(entity)
    local name=verb=='start' and 'start' or verb=='finish' and 'finish' or 'cp' .. #list
    local label=verb=='start' and 'Race Start' or verb=='finish' and 'Finish Line' or 'Gate ' .. #list
    list[#list+1]={id=name,label=label,x=pos.x,y=pos.y,z=pos.z,heading=GetEntityHeading(entity)}
    notice(('%s • %s saved (#%d).'):format(id,label,#list),true)
end,false)
RegisterCommand('wfraceexport',function(_,args)
    if not canRecord() then return notice('Testing is disabled.',false) end
    local id=selectRecordingRoute(args[1])
    local list=recordings[id]
    if not list or #list==0 then return notice('No recorded gates for ' .. id .. '.',false) end
    print('---------- HSC WINTERFEST ' .. id:upper() .. ' COURSE ----------')
    print('Config.Activities.Racing.Routes = Config.Activities.Racing.Routes or {}')
    print(('Config.Activities.Racing.Routes.%s = {'):format(id))
    print('  Enabled = true,')
    print(('  Title = %q,'):format(id=='short' and 'Holiday Sprint' or 'San Andreas Perimeter Rally'))
    print(('  CompletionReward = %d,'):format(id=='short' and 200 or 500))
    print(('  MaxRaceSeconds = %d,'):format(id=='short' and 2400 or 7200))
    print('  Nodes = {')
    for _,p in ipairs(list) do
        print(("    { id = '%s', label = %q, coords = vec3(%.2f, %.2f, %.2f), heading = %.1f },"):
            format(p.id,p.label,p.x,p.y,p.z,p.heading))
    end
    print('  },')
    print('}')
    print('---------- END COURSE ----------')
    notice(('Exported %d %s gates to F8; paste into shared/config.lua.'):format(#list,id),true)
end,false)

local function hudText(x,y,scale,str)
    SetTextFont(4);SetTextScale(0.0,scale);SetTextColour(255,255,255,240)
    SetTextCentre(false);SetTextOutline()
    BeginTextCommandDisplayText('STRING');AddTextComponentString(str);EndTextCommandDisplayText(x,y)
end
local function hud(distance)
    if settings.ShowHud==false then return end
    local route=routeFor(currentRoute)
    if not route then return end
    local secs=elapsedBase+(GetGameTimer()-syncedAt)/1000
    local idx=target and target._routeIndex or 1
    DrawRect(0.847,0.135,0.285,0.12,18,29,35,195)
    hudText(0.710,0.084,0.39,route.title:upper())
    hudText(0.710,0.115,0.34,('TIME %s | GATE %d/%d'):format(fmt(secs),math.max(0,idx-2),#route.nodes-1))
    hudText(0.710,0.145,0.30,('NEXT %s • %dm'):format(target.label,math.floor(distance)))
end

-- GTA/FiveM DrawRect and DrawText natives last ONE frame only.
-- Keep the race counter on its own frame loop: the distant-gate marker
-- loop is intentionally throttled and must not control HUD visibility.
CreateThread(function()
    while not stopped do
        if running and target and settings.ShowHud ~= false then
            local ped = PlayerPedId()
            if ped and ped ~= 0 then
                hud(#(GetEntityCoords(ped) - target.coords))
            end
            Wait(0) -- draw every frame while racing, even miles from a gate
        else
            Wait(250) -- no active race: don't spend frames on the HUD
        end
    end
end)

CreateThread(function()
    Wait(3000)
    while not stopped do
        if GetGameTimer()>=retryAt then sync(true) end
        Wait(3000)
    end
end)
-- Only this script draws racing gate markers. Generic world prompts exclude Racing.
if not (Config.Diagnostics and Config.Diagnostics.Enabled and Config.Diagnostics.RaceMarkers==false) then
CreateThread(function()
    while not stopped do
        local ped=PlayerPedId()
        local pos=GetEntityCoords(ped)
        local node, nearestDistance
        if running then node=target
        else node, nearestDistance=nearestCourseStart(pos) end
        if node then
            local d=running and #(pos-node.coords) or nearestDistance
            if d < (tonumber(settings.MarkerDistance) or 220.0) then
                DrawMarker(1,node.coords.x,node.coords.y,node.coords.z-1.0,
                    0.0,0.0,0.0,0.0,0.0,0.0,
                    tonumber(settings.MarkerWidth) or 8.0,tonumber(settings.MarkerWidth) or 8.0,
                    tonumber(settings.MarkerHeight) or 4.0,255,98,69,115,false,true,2,false,nil,nil,false)
            end
            if d<startRadius() and GetGameTimer()-lastAutoAttempt>700 and
                not (WinterfestIsActionPending and WinterfestIsActionPending()) then
                if not running then
                    BeginTextCommandDisplayHelp('STRING')
                    AddTextComponentString('Press ~INPUT_CONTEXT~ to choose a Winterfest race')
                    EndTextCommandDisplayHelp(0,false,false,-1)
                    if IsControlJustReleased(0,38) then
                        lastAutoAttempt=GetGameTimer()
                        openMenu()
                    end
                else
                    local veh=GetVehiclePedIsIn(ped,false)
                    if veh~=0 and GetPedInVehicleSeat(veh,-1)==ped and
                        GetGameTimer()-lastAutoAttempt>3000 then
                        lastAutoAttempt=GetGameTimer()
                        if WinterfestPerformActivity then WinterfestPerformActivity('Racing',node.id) end
                    end
                end
            end
            Wait(d<220 and 0 or 400)
        else Wait(500) end
    end
end)
end
AddEventHandler('onResourceStop',function(name)
    if name==GetCurrentResourceName() then stopped=true;clearRun(false) end
end)

RegisterCommand('wfraceroutes', function()
    local a, b = routes.short, routes.perimeter
    print(('[HSC Winterfest Racing] Prepared=%s | short: %s (%d nodes) | perimeter: %s (%d nodes)'):format(
        tostring(cfg._RoutesPrepared == true),
        a and tostring(a.enabled) or 'not loaded', a and #a.nodes or 0,
        b and tostring(b.enabled) or 'not loaded', b and #b.nodes or 0))
end, false)
