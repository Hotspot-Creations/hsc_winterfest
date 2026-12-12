-- Holiday Racing: independent short sprint and perimeter rally, one active run/player.
-- Core validates configured checkpoint position and serializes KVP progress.
local W = Winterfest
local U = W.Util
local cfg = Config.Activities and Config.Activities.Racing
if not cfg or not cfg.Enabled then return end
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
local function fail(message) return { ok = false, message = message } end
local function options() return cfg.Race or {} end
local function getVehicle(src)
    local ped = GetPlayerPed(src)
    if not ped or ped == 0 then return nil, nil, 'Character unavailable.' end
    local veh = GetVehiclePedIsIn(ped, false)
    if not veh or veh == 0 then return nil, nil, 'You need a vehicle to race.' end
    if options().RequireDriver ~= false and GetPedInVehicleSeat(veh, -1) ~= ped then
        return nil, nil, 'You must be driving.'
    end
    local model = GetEntityModel(veh)
    if not model or model == 0 then return nil, nil, 'Cannot identify the vehicle.' end
    return veh, model
end
local function stats(progress, routeId)
    progress.routes = type(progress.routes) == 'table' and progress.routes or {}
    local record = progress.routes[routeId]
    if type(record) ~= 'table' then
        record = {}
        if routeId == 'short' then
            -- Preserve historical single-race best and reward status.
            record.best = progress.best
            record.lastTime = progress.lastTime
            record.runsTotal = progress.runsTotal
            record.awardedDay = progress.awardedDay
        end
        progress.routes[routeId] = record
    end
    return record
end
local function activeRun(progress)
    local run = progress.run
    if type(run) == 'table' and not run.routeId then run.routeId = 'short' end
    return type(run) == 'table' and run or nil
end
local function race(src, name, activity, progress, state, node)
    local route = cfg._RouteByNode and cfg._RouteByNode[node.id]
    if not route or not route.enabled then return fail('Unknown race gate.') end
    local index = node._routeIndex
    local run = activeRun(progress)
    local now = os.time()
    if index == 1 then
        if run and (now - (tonumber(run.start) or now)) <= (routes[run.routeId] and routes[run.routeId].duration or 2400) then
            return fail('You already have an active race. Finish or use /wfracecancel.')
        end
        local _, model, err = getVehicle(src)
        if not model then return fail(err) end
        progress.run = { routeId = route.id, start = now, last = now, step = 2, vehicleModel = model }
        progress.checkpoint = 0
        return { ok = true, message = route.title .. ' started! Follow the orange route.',
            raceRoute = route.id, raceNextId = route.nodes[2].id,
            waypoint = route.nodes[2].coords, raceElapsed = 0 }
    end
    if not run or run.routeId ~= route.id or run.step ~= index then
        return fail('Wrong race or gate. Follow your active route in order.')
    end
    local elapsed = now - (tonumber(run.start) or now)
    if elapsed > route.duration then
        progress.run = nil
        return fail('Race time expired. Return to the start and try again.')
    end
    local _, model, err = getVehicle(src)
    if not model then return fail(err) end
    if options().RequireSameVehicleModel == true and model ~= run.vehicleModel then
        return fail('You need the same vehicle model you started with.')
    end
    local previous = route.nodes[index-1]
    local distance = #(node.coords - previous.coords)
    local dt = now - (tonumber(run.last) or now)
    local maxSpeed = math.max(15.0, tonumber(cfg.MaxSpeedMetersPerSecond) or 100.0)
    if dt + 2 < distance / maxSpeed then return fail('Checkpoint rejected: impossible travel time.') end
    run.last = now
    if index < #route.nodes then
        run.step = index + 1
        progress.checkpoint = index - 1
        local nextNode = route.nodes[run.step]
        return {ok = true, message = ('%s: gate %d/%d'):format(route.title,index-1,#route.nodes-2),
            raceRoute = route.id, raceNextId = nextNode.id, waypoint = nextNode.coords, raceElapsed = elapsed }
    end
    progress.run = nil
    progress.checkpoint = #route.nodes - 2
    local record = stats(progress, route.id)
    record.lastTime = elapsed
    record.runsTotal = (tonumber(record.runsTotal) or 0) + 1
    local improved = not record.best or elapsed < record.best
    if improved then record.best = elapsed end
    local today = os.date('!%Y-%m-%d', now)
    local eligible = record.awardedDay ~= today
    if eligible then record.awardedDay = today end
    if route.id == 'short' then
        progress.best, progress.lastTime, progress.runsTotal, progress.awardedDay =
            record.best, record.lastTime, record.runsTotal, record.awardedDay
    end
    -- Migrate the old single-route completion flag without resetting players.
    if progress.done.finish then progress.done.short_finish = true end
    progress.done[route.id .. '_finish'] = true
    local allDone = true
    for _, candidate in pairs(routes) do
        if candidate.enabled and not progress.done[candidate.id .. '_finish'] then
            allDone = false
            break
        end
    end
    progress.completed = allDone
    local result = U.AwardResult(state, activity, eligible and route.reward or 0,
        ('%s finished in %d:%02d%s. %s'):format(route.title, math.floor(elapsed/60), elapsed%60,
            improved and ' (personal best!)' or '', eligible and 'Reward granted.' or 'Today\'s reward already claimed.'), 'race')
    result.raceFinished = true
    result.raceRoute = route.id
    result.raceElapsed = elapsed
    return result
end
W.Register('Racing', 'race', race)

lib.callback.register('hsc_winterfest:racing:status', function(src)
    local _, _, state = U.PlayerLoad(src)
    if not state then return fail('Player identity unavailable.') end
    local p = U.ModuleState(state, 'Racing')
    local run = activeRun(p)
    local now = os.time()
    local activeRoute = run and routes[run.routeId] or nil
    local elapsed = run and math.max(0,now-(tonumber(run.start) or now)) or 0
    local valid = run ~= nil and activeRoute ~= nil and activeRoute.enabled and elapsed <= activeRoute.duration
    local summary = {}
    for _, id in ipairs({'short','perimeter'}) do
        local record = stats(p,id)
        summary[id] = { best=record.best, lastTime=record.lastTime,
            runsTotal=record.runsTotal or 0, awardedDay=record.awardedDay }
    end
    return {ok=true, running=valid, expired=run ~= nil and not valid,
        routeId=valid and run.routeId or nil, elapsed=elapsed,
        duration=activeRoute and activeRoute.duration or 0,
        nextIndex=valid and run.step or 1,
        nextNodeId=valid and activeRoute.nodes[run.step] and activeRoute.nodes[run.step].id or nil,
        routes=summary, best=p.best, lastTime=p.lastTime, runsTotal=p.runsTotal or 0}
end)
lib.callback.register('hsc_winterfest:racing:cancel', function(src)
    local key, _, state = U.PlayerLoad(src)
    if not key then return fail('Player identity unavailable.') end
    local p = U.ModuleState(state,'Racing')
    if not p.run then return fail('No active race.') end
    p.run = nil
    p.checkpoint = 0
    U.Save(key,state)
    return {ok=true,message='Race cancelled. Best times and rewards preserved.'}
end)
