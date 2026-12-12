-- Build both courses on BOTH client and server before core/client.lua and core/server.lua.
-- Do not replace the owner's existing config: defaults preserve Racing.Nodes as the short route.
local cfg = Config.Activities and Config.Activities.Racing
if not cfg or not cfg.Enabled then
    print('[HSC Winterfest Racing] Disabled or missing Config.Activities.Racing')
    return
end
if cfg._RoutesPrepared == true then return end

local supplied = cfg.Routes or {}
local short = supplied.short or {}
local perimeter = supplied.perimeter or {}

local function prepare(id, route, originalNodes, fallbackName, fallbackReward, fallbackLimit)
    local nodes = route.Nodes or originalNodes or {}
    local valid = type(nodes) == 'table' and #nodes >= 3 and
        nodes[1].id == 'start' and nodes[#nodes].id == 'finish'
    local enabled = route.Enabled ~= false and valid
    if route.Enabled == false then
        print(('[HSC Winterfest Racing] %s is disabled by config.'):format(id))
    elseif not valid then
        print(('[HSC Winterfest Racing] INVALID %s: need Nodes = {start, cp1, ..., finish} (minimum 3 entries). Got %s node(s); first=%s last=%s.'):format(
            id, type(nodes) == 'table' and #nodes or 0,
            type(nodes) == 'table' and type(nodes[1]) == 'table' and tostring(nodes[1].id) or 'nil',
            type(nodes) == 'table' and #nodes > 0 and type(nodes[#nodes]) == 'table' and tostring(nodes[#nodes].id) or 'nil'))
    end
    local prepared = {
        id = id,
        title = tostring(route.Title or fallbackName),
        enabled = enabled,
        nodes = {},
        reward = math.max(0, math.floor(tonumber(route.CompletionReward) or fallbackReward)),
        duration = math.max(60, math.floor(tonumber(route.MaxRaceSeconds) or fallbackLimit)),
    }
    if not enabled then return prepared end
    local seen = {}
    for i, node in ipairs(nodes) do
        if type(node) ~= 'table' or type(node.id) ~= 'string' or seen[node.id] or not node.coords then
            print(('[HSC Winterfest Racing] %s route is invalid at checkpoint %s'):format(id, i))
            prepared.enabled = false
            prepared.nodes = {}
            return prepared
        end
        seen[node.id] = true
        -- Each route receives its own node IDs, so the shared core can validate
        -- positions without confusing short/long checkpoints with matching names.
        prepared.nodes[i] = {
            id = ('race_%s_%s'):format(id, node.id), label = node.label or ('Gate ' .. i),
            coords = node.coords, detail = node.detail or 'Holiday race gate',
            _routeId = id, _routeIndex = i,
        }
    end
    return prepared
end

local prepared = {
    short = prepare('short', short, cfg.Nodes, 'Holiday Sprint',
        tonumber(cfg.CompletionReward) or 200, tonumber(cfg.MaxRaceSeconds) or 2400),
    perimeter = prepare('perimeter', perimeter, {}, 'San Andreas Perimeter Rally',
        500, 7200),
}
local flattened, byId = {}, {}
for _, id in ipairs({'short', 'perimeter'}) do
    local route = prepared[id]
    if route.enabled then
        for _, node in ipairs(route.nodes) do
            flattened[#flattened + 1] = node
            byId[node.id] = route
        end
    end
end
cfg._Routes = prepared
cfg._RouteByNode = byId
cfg.Nodes = flattened

cfg._RoutesPrepared = true
local a, b = cfg._Routes.short, cfg._Routes.perimeter
print(('[HSC Winterfest Racing] Courses loaded: Holiday Sprint=%s (%d gates), Perimeter Rally=%s (%d gates).'):format(
    a.enabled and 'ready' or 'invalid/disabled', #a.nodes,
    b.enabled and 'ready' or 'invalid/disabled', #b.nodes))
