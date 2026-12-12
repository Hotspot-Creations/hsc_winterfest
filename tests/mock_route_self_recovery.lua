local function n(id) return {id=id,label=id,coords={x=1,y=2,z=3}} end
local short={n('start'),n('cp1'),n('cp2'),n('cp3'),n('cp4'),n('finish')}
local long={n('start')}
for i=1,20 do long[#long+1]=n('cp'..i) end
long[#long+1]=n('finish')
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

local a={Nodes=short, CompletionReward=200, Routes={short={Enabled=true},perimeter={Enabled=true,Nodes=long}}}
local r=winterfestEnsureRoutes(a)
assert(r.short.enabled and #r.short.nodes==6)
assert(r.perimeter.enabled and #r.perimeter.nodes==22)
assert(#a.Nodes==28)
assert(a._RouteByNode['race_short_start']==r.short)
assert(a._RouteByNode['race_perimeter_finish']==r.perimeter)
assert(winterfestEnsureRoutes(a)==r and #a.Nodes==28)
local b={Nodes=short}
local v=winterfestEnsureRoutes(b)
assert(v.short.enabled and #v.short.nodes==6 and not v.perimeter.enabled)
local c={Routes={perimeter={Enabled=true,Nodes=long},short={Enabled=false}}}
local rr=winterfestEnsureRoutes(c)
assert(not rr.short.enabled and rr.perimeter.enabled and #c.Nodes==22)
local d={Routes={perimeter={Nodes={n('bad'),n('cp'),n('finish')}}}}
local dr=winterfestEnsureRoutes(d)
assert(not dr.perimeter.enabled and #d.Nodes==0)
print('PASS: fallback produces two courses, preserves preloaded routes, supports legacy short and validates invalid routes')
