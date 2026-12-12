-- HSC Winterfest: server-authoritative Prompt Sandy map detection + availability.
local cfg = Config.PromptSandyBridge
if not cfg or not cfg.Enabled then
    print('[HSC Winterfest][Maps] Bridge disabled in configuration.')
    return
end
local prefix = '[HSC Winterfest][Maps] '
local snapshot = { version=1, maps={}, sites={}, sections={}, activities={}, resources={}, summary={} }
local rev = 0
local pending = false
local resName = GetCurrentResourceName()

local function say(message) print(prefix .. message) end
local function nameList(t)
    if type(t) == 'string' then return {t} end
    if type(t) ~= 'table' then return {} end
    return t
end

local function matchMap(name)
    if snapshot.maps[name] then return snapshot.maps[name] end
    -- Permit direct resource name rules for custom Prompt resources.
    if type(name) == 'string' and (name:find('^prompt_sandy_') or name:find('^cfx_prompt_sandy_') or name:find('^cfx_chuz_sandy_shores_')) then
        local state = GetResourceState(name)
        return { label=name, present=(state=='started'), resource=(state=='started' and name or nil), resources={name}, state=state }
    end
    return { label=tostring(name), present=false, state='unregistered', resources={tostring(name)} }
end

local function evaluate(rule)
    if not rule then return true, nil end
    if type(rule) == 'string' then rule = {all={rule}} end
    if type(rule) ~= 'table' then return false, 'Invalid map requirement configuration.' end
    local all = nameList(rule.all or rule.RequiresMaps or rule.requiresMaps or rule.maps)
    local any = nameList(rule.any or rule.RequiresAnyMaps or rule.requiresAnyMaps)
    if cfg.RequireMapdataForMapFeatures and (#all>0 or #any>0) and GetResourceState(cfg.MapdataResource) ~= 'started' then
        return false, 'Missing Sandy MapData ('..cfg.MapdataResource..').' 
    end
    local missing = {}
    for _, mapName in ipairs(all) do
        local entry = matchMap(mapName)
        if not entry.present then missing[#missing+1] = entry.label..' ['..table.concat(entry.resources or {}, ' or ')..']' end
    end
    if #any>0 then
        local satisfied = false
        local alternatives = {}
        for _,mapName in ipairs(any) do
            local entry = matchMap(mapName)
            if entry.present then satisfied = true end
            alternatives[#alternatives+1] = entry.label
        end
        if not satisfied then missing[#missing+1] = 'one of '..table.concat(alternatives, ' / ') end
    end
    if #missing>0 then return false, 'Required map missing or stopped — '..table.concat(missing, ', ') end
    return true, nil
end

local function siteRule(site)
    if site.RequiresMaps or site.RequiresAnyMaps then
        return {all=site.RequiresMaps, any=site.RequiresAnyMaps}
    end
    return cfg.FireworkSites[site.Id]
end

local function siteEntry(site)
    local enabled, reason = evaluate(siteRule(site))
    if not site.Enabled then enabled=false;reason='Disabled by site configuration.' end
    if not site.Launchers or #site.Launchers==0 then enabled=false;reason='No launch coordinates configured.' end
    return { id=site.Id, label=site.Label or site.Id, available=enabled, reason=reason, launchers=#(site.Launchers or {}) }
end

local function isSiteAvailable(id)
    local e = snapshot.sites[tostring(id)]
    if not e then return false, 'Fireworks site not configured: '..tostring(id) end
    return e.available, e.reason
end
local function isActivityAvailable(id)
    if cfg.Activities and cfg.Activities[id] and not snapshot.revision then
        return false, 'Map checks are loading. Try again shortly.'
    end
    local e = snapshot.activities[tostring(id)]
    if not e then return true, nil end -- activity with no requirement stays enabled
    return e.available, e.reason
end
local function isSectionAvailable(id)
    local e = snapshot.sections[tostring(id)]
    if not e then return true, nil end
    return e.available, e.reason
end
local function isMapAvailable(id)
    local e = snapshot.maps[tostring(id)]
    if not e then return false, 'Unknown map alias: '..tostring(id) end
    if e.present then return true, nil end
    return false, 'Map not running: '..(e.label or id)
end

local function scan(showReport)
    rev=rev+1
    local result={version=1,revision=rev,checkedAt=os.time(),maps={},sites={},sections={},activities={},resources={},summary={}}
    local installed={}
    for i=0,GetNumResources()-1 do
        local name=GetResourceByFindIndex(i)
        if name and (name:find('^prompt_sandy_') or name:find('^cfx_prompt_sandy_') or name:find('^cfx_chuz_sandy_shores_')) then
            installed[name]=GetResourceState(name)
        end
    end
    result.resources=installed
    for id, info in pairs(cfg.Maps) do
        local resources=nameList(info.resources)
        local found
        local resourceState='missing'
        for _,res in ipairs(resources) do
            local state=installed[res] or GetResourceState(res)
            if state=='started' then found=res;resourceState='started';break end
            if state~='missing' and state~='unknown' then resourceState=state end
        end
        result.maps[id]={label=info.label or id, present=found~=nil, resource=found, state=resourceState, resources=resources}
    end
    snapshot=result -- evaluate() refers to the NEW map status

    for id,rule in pairs(cfg.Activities or {}) do
        local ok,why=evaluate(rule)
        result.activities[id]={id=id,label=rule.label or id,available=ok,reason=why}
    end
    for id,rule in pairs(cfg.Sections or {}) do
        local ok,why=evaluate(rule)
        result.sections[id]={id=id,label=rule.label or id,available=ok,reason=why}
    end
    local sites=Config.CelebrationExtras and Config.CelebrationExtras.Sites or {}
    for _,site in ipairs(sites) do
        if type(site.Id)=='string' then result.sites[site.Id]=siteEntry(site) end
    end
    local disabled=0
    local enabled=0
    for _,group in ipairs({result.sites,result.sections,result.activities}) do
        for _,entry in pairs(group) do
            if entry.available then enabled=enabled+1 else disabled=disabled+1 end
        end
    end
    local mapsRunning=0
    for _,info in pairs(result.maps) do if info.present then mapsRunning=mapsRunning+1 end end
    result.summary={enabled=enabled,disabled=disabled,mapsRunning=mapsRunning,mapsTracked=0,mapdataRunning=(GetResourceState(cfg.MapdataResource)=='started')}
    for _ in pairs(result.maps) do result.summary.mapsTracked=result.summary.mapsTracked+1 end
    GlobalState.hscWinterfestMapStatus=result
    TriggerClientEvent('hsc_winterfest:bridge:promptSandyStatus', -1, result)
    TriggerEvent('hsc_winterfest:bridge:promptSandyChanged', result)
    if showReport then
        say(('Scan #%d: maps %d/%d active; %d enabled sections, %d disabled.'):format(rev,mapsRunning,result.summary.mapsTracked,enabled,disabled))
        if not result.summary.mapdataRunning and mapsRunning>0 then
            say('WARNING: cfx_prompt_sandy_mapdata not started. This may break interiors; bridge cannot verify MapData compatibility.')
        end
        for groupName,group in pairs({Activities=result.activities, Sections=result.sections, Fireworks=result.sites}) do
            for _,e in pairs(group) do
                if not e.available then say(('%s "%s" DISABLED: %s'):format(groupName,e.label,e.reason or 'Unavailable.')) end
            end
        end
    end
    return result
end

WinterfestPromptSandy = {
    IsMapAvailable=isMapAvailable, IsActivityAvailable=isActivityAvailable,
    IsSectionAvailable=isSectionAvailable, IsFireworkSiteAvailable=isSiteAvailable,
    GetStatus=function() return snapshot end, Rescan=function() return scan(true) end,
}
exports('IsMapAvailable',isMapAvailable)
exports('IsActivityAvailable',isActivityAvailable)
exports('IsSectionAvailable',isSectionAvailable)
exports('IsFireworkSiteAvailable',isSiteAvailable)
exports('GetPromptSandyStatus',function() return snapshot end)

local function allowed(src) return src==0 or IsPlayerAceAllowed(src,cfg.AdminAce or 'winterfest.admin') end
local function reply(src,msg)
    if src==0 then say(msg) else TriggerClientEvent('ox_lib:notify',src,{title='Winterfest Maps',description=msg,type='inform'}) end
end
RegisterCommand('wfmapstatus',function(src,args)
    if not allowed(src) then return end
    local s=snapshot.summary
    reply(src,('Detected %d/%d map groups | %d enabled, %d disabled.'):format(s.mapsRunning or 0,s.mapsTracked or 0,s.enabled or 0,s.disabled or 0))
    if src==0 then
        for id,e in pairs(snapshot.maps) do
            say(('%-16s %s %s'):format(id,e.present and 'RUNNING ' or 'MISSING ',e.resource or table.concat(e.resources,' / ')))
        end
        for groupName,group in pairs({Activities=snapshot.activities, Sections=snapshot.sections, Fireworks=snapshot.sites}) do
            for _,e in pairs(group) do
                say(('%s %-20s %s%s'):format(groupName,e.id,e.available and 'ENABLED' or 'DISABLED',e.reason and ' — '..e.reason or ''))
            end
        end
    end
end,false)
RegisterCommand('wfmaprescan',function(src)
    if not allowed(src) then return end
    scan(true)
    reply(src,'Map availability refreshed.')
end,false)

local function scheduleScan()
    if pending then return end
    pending=true
    SetTimeout(500,function() pending=false;scan(true) end)
end
AddEventHandler('onResourceStart',function(name)
    if name==resName then SetTimeout(1700,function() scan(true) end)
    elseif cfg.MapdataResource==name or (type(name)=='string' and (name:find('^prompt_sandy_') or name:find('^cfx_prompt_sandy_') or name:find('^cfx_chuz_sandy_shores_'))) then scheduleScan() end
end)
AddEventHandler('onResourceStop',function(name)
    if name==resName then GlobalState.hscWinterfestMapStatus=nil
    elseif cfg.MapdataResource==name or (type(name)=='string' and (name:find('^prompt_sandy_') or name:find('^cfx_prompt_sandy_') or name:find('^cfx_chuz_sandy_shores_'))) then scheduleScan() end
end)
scan(false)
