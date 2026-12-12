-- ADDITIVE upgrade. Load AFTER celebration/extras_config.lua.
-- Does NOT replace Config.CelebrationExtras.Sites or your hard-coded coordinates.
Config = Config or {}
local cfg = Config.CelebrationExtras
if type(cfg) ~= 'table' then
    print('^1[HSC Celebration Visuals] extras_config.lua must load before extras_visuals_config.lua^7')
    return
end

cfg.Colors = cfg.Colors or {}
cfg.Colors.purple = cfg.Colors.purple or {0.65, 0.32, 1.0}
cfg.Colors.cyan   = cfg.Colors.cyan   or {0.12, 0.95, 1.0}
cfg.Colors.pink   = cfg.Colors.pink   or {1.0, 0.28, 0.70}
cfg.Colors.orange = cfg.Colors.orange or {1.0, 0.47, 0.12}

cfg.Visuals = cfg.Visuals or {}
local v = cfg.Visuals
-- Performance controls: limits apply to a given client and cue.
v.BurstScaleMultiplier = v.BurstScaleMultiplier or 1.40
v.FountainScaleMultiplier = v.FountainScaleMultiplier or 1.15
v.LogoScaleMultiplier = v.LogoScaleMultiplier or 1.20
v.LayeredBursts = v.LayeredBursts ~= false
v.MaxLaunchersPerCue = v.MaxLaunchersPerCue or 8
v.MaxParticlesPerCue = v.MaxParticlesPerCue or 100
v.MaxParticlesPerSecond = v.MaxParticlesPerSecond or 100

v.Lights = v.Lights or {}
local l = v.Lights
l.Enabled = l.Enabled ~= false
l.PlayerDistance = l.PlayerDistance or 180.0
l.DurationMs = l.DurationMs or 550
l.MaxActive = l.MaxActive or 14
l.LauncherRange = l.LauncherRange or 30.0
l.LauncherIntensity = l.LauncherIntensity or 6.0
l.SkyRange = l.SkyRange or 64.0
l.SkyIntensity = l.SkyIntensity or 5.0

-- Add varied sequences before the original finale; preserve all previously
-- configured sites and original sequence steps. Set to false to opt out.
v.AddNewWaves = v.AddNewWaves ~= false
if v.AddNewWaves then
    cfg.Sequence = cfg.Sequence or {}
    local additions = {
        {Kind='comet', Effect='shotburst', Color='cyan', Duration=2000},
        {Kind='ring', Effect='starburst', Color='purple', Duration=2500},
        {Kind='willow', Effect='trailburst', Color='gold', Duration=2300},
        {Kind='strobe', Effect='shotburst', Color='white', Duration=1800},
        {Kind='chrysanthemum', Effect='starburst', Color='pink', Duration=2600},
        {Kind='rainbow', Effect='trailburst', Color='rainbow', Duration=2600},
    }
    local at = #cfg.Sequence + 1
    if at > 1 and cfg.Sequence[at - 1].Kind == 'finale' then
        at = at - 1
    end
    for _,step in ipairs(additions) do
        table.insert(cfg.Sequence, at, step)
        at = at + 1
    end
end
