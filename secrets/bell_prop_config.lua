-- HSC Winterfest | Easter Egg bell prop configuration
-- Spawn visuals only. Does not add blips, rewards, or interactions.
Config = Config or {}

Config.WinterfestBellProp = {
    Enabled = true,
    Model = 'bell',

    -- EXAMPLE location only. Replace with your Easter egg's actual coordinates.
    -- Stand at the intended location and run /wfbellpos to read your vector4 in F8.
    Coords = vector3(1424.06, 3637.40, 35.28),

    -- If the object is partly underground, change this to true and test again.
    PlaceOnGround = false,
    Collision = false,
    SpawnDistance = 125.0,
    DespawnDistance = 155.0,
    LoadTimeoutMs = 7000,
    RetryAfterMs = 30000,

    -- TEMPORARILY ON while diagnosing. Turn off for a public release.
    -- /wfbellstatus, /wfbellpos, /wfbelltest, /wfbelltest cone, /wfbellretry
    DebugCommands = false,
    DebugLogs = false,
}
