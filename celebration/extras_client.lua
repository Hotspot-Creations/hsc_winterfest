-- HSC Winterfest: Celebration Extras v0.2 visual upgrade.
-- Compatible with existing extras_config.lua Sites and Prompt Sandy map bridge.
-- All effects are local client visuals triggered by server-authorized cues.
local cfg = Config and Config.CelebrationExtras
if type(cfg) ~= 'table' or not cfg.Enabled then return end

local fxAsset = 'scr_indep_fireworks'
local fxNames = {
    starburst = 'scr_indep_firework_starburst',
    trailburst = 'scr_indep_firework_trailburst',
    shotburst = 'scr_indep_firework_shotburst',
    fountain = 'scr_indep_firework_fountain',
}
local rainbow = {'red','orange','gold','green','cyan','blue','purple','pink','white'}
local loaded, token, stopped = false, -1, true
local activeLights, lightWorker = {}, false
local rateStart, rateCount = -1, 0
local v = cfg.Visuals or {}
local lightCfg = v.Lights or {}

local function clamp(n, a, b)
    n = tonumber(n) or a
    return math.max(a, math.min(b, n))
end

local function runningFor(expected)
    return expected == 0 or (not stopped and expected == token)
end

local function ensureFxAsset()
    if loaded and HasNamedPtfxAssetLoaded(fxAsset) then return true end
    RequestNamedPtfxAsset(fxAsset)
    local deadline = GetGameTimer() + 5000
    while not HasNamedPtfxAssetLoaded(fxAsset) do
        if GetGameTimer() >= deadline then
            print('^1[HSC Celebration Extras] Could not load scr_indep_fireworks^7')
            return false
        end
        Wait(0)
    end
    loaded = true
    return true
end

local function closeEnough(pos, distance)
    local ped = PlayerPedId()
    if not ped or ped == 0 then return false end
    local p = GetEntityCoords(ped)
    local dx,dy,dz = p.x-pos.x,p.y-pos.y,p.z-pos.z
    return dx*dx+dy*dy+dz*dz <= distance*distance
end

local function pickColor(key, ordinal)
    if key == 'rainbow' or key == 'mixed' then
        key = rainbow[((ordinal or 1) - 1) % #rainbow + 1]
    end
    local c = (cfg.Colors or {})[key or 'white'] or {1.0,1.0,1.0}
    return {
        clamp(c[1],0,1), clamp(c[2],0,1), clamp(c[3],0,1)
    }
end

local function budgetAvailable()
    local now = GetGameTimer()
    if rateStart < 0 or now-rateStart >= 1000 then
        rateStart = now
        rateCount = 0
    end
    if rateCount >= clamp(v.MaxParticlesPerSecond or 100, 5, 250) then return false end
    rateCount = rateCount + 1
    return true
end

local function playParticle(effect, x,y,z, scale, c, budget)
    if budget.used >= budget.max or not budgetAvailable() then return false end
    budget.used = budget.used + 1
    UseParticleFxAssetNextCall(fxAsset)
    SetParticleFxNonLoopedColour(c[1],c[2],c[3])
    StartParticleFxNonLoopedAtCoord(fxNames[effect] or fxNames.starburst,
        x,y,z,0.0,0.0,0.0,scale,false,false,false)
    return true
end

-- DrawLightWithRange must be redrawn each frame. It is not a persistent map light.
local function startLightWorker()
    if lightWorker then return end
    lightWorker = true
    CreateThread(function()
        while #activeLights > 0 do
            Wait(0)
            local now = GetGameTimer()
            for i = #activeLights, 1, -1 do
                local l = activeLights[i]
                if now >= l.finish then
                    table.remove(activeLights,i)
                else
                    local remaining = (l.finish-now)/(l.finish-l.start)
                    local intensity = l.intensity * remaining * remaining
                    DrawLightWithRange(l.x,l.y,l.z,l.r,l.g,l.b,l.range,intensity)
                end
            end
        end
        lightWorker = false
    end)
end

local function pushLight(x,y,z,c, range, intensity)
    if lightCfg.Enabled == false then return end
    if not closeEnough(vector3(x,y,z), clamp(lightCfg.PlayerDistance or 180, 25, 400)) then return end
    local maxCount = math.floor(clamp(lightCfg.MaxActive or 14, 1, 40))
    while #activeLights >= maxCount do
        table.remove(activeLights,1)
    end
    local now = GetGameTimer()
    local duration = math.floor(clamp(lightCfg.DurationMs or 550, 80, 2000))
    activeLights[#activeLights + 1] = {
        x=x,y=y,z=z,
        r=math.floor(c[1]*255+0.5),g=math.floor(c[2]*255+0.5),b=math.floor(c[3]*255+0.5),
        range=range,intensity=intensity,start=now,finish=now+duration
    }
    startLightWorker()
end

local function lightBurst(launchPos,x,y,z,c)
    if lightCfg.Enabled == false then return end
    -- Nearby players see color wash at ground level, while the burst itself
    -- also casts a brief overhead light onto the environment.
    pushLight(launchPos.x,launchPos.y,launchPos.z+2.0,c,
        clamp(lightCfg.LauncherRange or 30, 4, 80),
        clamp(lightCfg.LauncherIntensity or 6, 0.1, 15))
    pushLight(x,y,z,c,
        clamp(lightCfg.SkyRange or 64, 8, 120),
        clamp(lightCfg.SkyIntensity or 5, 0.1, 15))
end

local function chosenLaunchers(site)
    local nearby = {}
    local distance = clamp(cfg.MaxViewDistance or 850, 100, 1500)
    for _,pos in ipairs(site.Launchers or {}) do
        if closeEnough(pos,distance) then nearby[#nearby+1]=pos end
    end
    local cap = math.floor(clamp(v.MaxLaunchersPerCue or 8,1,40))
    if #nearby <= cap then return nearby end
    -- Evenly sample large launcher groups instead of flooding the scene.
    local sample={}
    for i=1,cap do
        sample[i]=nearby[math.floor((i-1)*#nearby/cap)+1]
    end
    return sample
end

local function renderEffect(site,cue,expected)
    local list=chosenLaunchers(site)
    if #list == 0 then return end
    local height = cfg.ParticleHeight or 32.0
    local scale = (cfg.ParticleScale or 0.85)*clamp(v.BurstScaleMultiplier or 1.4,0.5,3.0)
    local kind = cue.kind or 'wave'
    local effect = fxNames[cue.effect] and cue.effect or 'starburst'
    local budget={used=0,max=math.floor(clamp(v.MaxParticlesPerCue or 100,5,250))}
    local function shot(name,x,y,z,size,color)
        return playParticle(name,x,y,z,size or scale,color,budget)
    end
    for i,pos in ipairs(list) do
        if not runningFor(expected) then return end
        local x,y,z = pos.x,pos.y,pos.z+height+(i%3)*2.0
        local c = pickColor(cue.color,i)
        local first = true
        local function burst(name,ox,oy,oz,size,overrideColor)
            local bx,by,bz = x+(ox or 0),y+(oy or 0),z+(oz or 0)
            local col=overrideColor or c
            if shot(name,bx,by,bz,size or scale,col) then
                if first then
                    lightBurst(pos,bx,by,bz,col)
                    first=false
                end
            end
        end
        if kind == 'fountains' then
            local fscale=(cfg.ParticleScale or 0.85)*clamp(v.FountainScaleMultiplier or 1.15,0.5,3.0)
            if shot('fountain',pos.x,pos.y,pos.z+0.4,fscale,c) then
                lightBurst(pos,pos.x,pos.y,pos.z+1.0,c)
            end
        elseif kind == 'fan' then
            burst('trailburst',-5,0,-6)
            burst(effect,0,0,0)
            burst('shotburst',5,0,6,scale*0.85)
        elseif kind == 'cross' then
            for j=1,4 do
                local s=(j%2==0) and 1 or -1
                burst(effect,s*7,0,(j<=2 and -6 or 6),scale*0.72)
            end
        elseif kind == 'spiral' then
            for j=1,4 do
                local a=(i+j)*1.55
                burst(effect,math.cos(a)*7,math.sin(a)*3,(j-2)*3,scale*0.8)
            end
        elseif kind == 'ring' then
            burst('starburst',0,0,0,scale*1.05)
            for j=1,8 do
                local a=(j-1)*math.pi/4
                burst('shotburst',math.cos(a)*8.5,0,math.sin(a)*8.5,scale*0.42)
            end
        elseif kind == 'comet' then
            for j=1,3 do
                burst('shotburst',(i%2)*3,j*0.7,-17+j*6,scale*0.68)
                if not runningFor(expected) then return end
                Wait(60)
            end
            burst('starburst',0,0,4,scale*1.1)
        elseif kind == 'willow' then
            burst('trailburst',0,0,8,scale*1.14)
            Wait(80)
            if not runningFor(expected) then return end
            burst('trailburst',-4,0,0,scale*0.85)
            burst('trailburst',4,0,-3,scale*0.85)
        elseif kind == 'chrysanthemum' then
            burst('starburst',0,0,0,scale*1.15)
            for j=1,8 do
                local a=(j-1)*math.pi/4
                burst('trailburst',math.cos(a)*8,0,math.sin(a)*8,scale*0.52)
            end
        elseif kind == 'strobe' then
            for j=1,3 do
                local color=pickColor(j%2==0 and 'white' or (cue.color or 'gold'),i+j)
                burst('shotburst',(j-2)*2,0,j*2,scale*0.90,color)
                Wait(70)
                if not runningFor(expected) then return end
            end
        elseif kind == 'rainbow' then
            burst('starburst',0,0,0,scale*1.2)
            burst('trailburst',5,0,3,scale*0.85,pickColor('rainbow',i+3))
        elseif kind == 'finale' then
            burst('trailburst',0,0,-4,scale*1.1)
            burst('starburst',-5,0,7,scale*1.15,pickColor('rainbow',i+2))
            burst('shotburst',5,0,10,scale,pickColor('rainbow',i+4))
        else
            burst(effect,0,0,0)
            if v.LayeredBursts ~= false then
                burst('shotburst',3,0,4,scale*0.65,pickColor('rainbow',i+2))
            end
        end
        if i%2 == 0 then Wait(0) end
    end
end

local function renderPattern(site,cue,expected)
    local rows = WinterfestCelebrationPatterns and WinterfestCelebrationPatterns[cue.pattern or 'HSC']
    if type(rows) ~= 'table' or #rows == 0 then return end
    local launchers = chosenLaunchers(site)
    if #launchers == 0 then return end
    local origin = launchers[math.ceil(#launchers/2)]
    local width=#rows[1]
    local spacing=cfg.PatternSpacing or 2.1
    local size=(cfg.PatternScale or 0.18)*clamp(v.LogoScaleMultiplier or 1.2,0.5,3)
    local maxPts=math.floor(clamp(cfg.MaxPatternPoints or 65,1,120))
    local budget={used=0,max=math.floor(clamp(v.MaxParticlesPerCue or 100,5,250))}
    local c=pickColor(cue.color,1)
    local drawn=0
    for rowIndex,row in ipairs(rows) do
        if not runningFor(expected) then return end
        if type(row)=='string' then
            for col=1,#row do
                if row:sub(col,col)=='1' then
                    local x=origin.x+(col-(width+1)/2)*spacing
                    local z=origin.z+(cfg.ParticleHeight or 32)+(#rows-rowIndex)*spacing
                    if playParticle('starburst',x,origin.y,z,size,c,budget) then
                        drawn=drawn+1
                        if drawn == 1 then lightBurst(origin,x,origin.y,z,c) end
                        if drawn >= maxPts then return end
                        if drawn%7 == 0 then Wait(0) end
                    end
                end
            end
        end
    end
end

RegisterNetEvent('hsc_winterfest:celebration:extras:begin',function(newToken)
    token = newToken
    stopped = false
end)
RegisterNetEvent('hsc_winterfest:celebration:extras:stop',function()
    stopped = true
end)
RegisterNetEvent('hsc_winterfest:celebration:extras:cue',function(cue)
    if type(cue) ~= 'table' then return end
    local expected=tonumber(cue.token) or -1
    if not runningFor(expected) then return end
    local sites={}
    for _,site in ipairs(cfg.Sites or {}) do
        if site.Enabled and (cue.site=='all' or cue.site==site.Id) then
            sites[#sites+1]=site
        end
    end
    if #sites == 0 then return end
    CreateThread(function()
        if not ensureFxAsset() then return end
        if not runningFor(expected) then return end
        for _,site in ipairs(sites) do
            if not runningFor(expected) then return end
            if cue.kind == 'logo' then
                renderPattern(site,cue,expected)
            else
                renderEffect(site,cue,expected)
            end
        end
    end)
end)
AddEventHandler('onResourceStop',function(resource)
    if resource ~= GetCurrentResourceName() then return end
    stopped = true
    activeLights={}
    if loaded then RemoveNamedPtfxAsset(fxAsset) end
end)
