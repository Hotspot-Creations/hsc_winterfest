-- HSC Winterfest / Operation Santa: Chapter 1 and Chapter 2
-- Add to the existing hsc_winterfest resource; do NOT create a second resource.
Config = Config or {}
Config.OperationSanta = {
    Enabled = true,
    SeasonKey = 'winterfest_2026', -- change only when intentionally resetting a season
    Command = 'wfos',
    AdminAce = 'winterfest.admin',
    AllowAdminSkip = false, -- temporarily true for staged QA only

    InteractionDistance = 2.6,
    ServerMaxDistance = 4.5,
    MarkerDistance = 28.0,
    NPCSpawnDistance = 85.0,
    NPCDespawnDistance = 120.0,
    ShowObjectiveBlip = false, -- Optional automatic mission marker; off for a clean map.
    AutoRoute = false, -- /wfosgps remains available for player-requested navigation.

    -- All positions are editable STARTER coordinates, not verified against your Prompt Sandy maps.
    -- Reposition in-game before releasing publicly. NPC positions include a heading (w).
    NPCs = {
        elara = {
            Label = 'Elara - Winterfest Coordinator',
            Model = 'a_f_y_hipster_02', -- vanilla stand-in, not a custom elf model
            Position = vec4(2059.88, 3941.42, 32.60, 125.0),
            Scenario = 'WORLD_HUMAN_CLIPBOARD',
        },
        wade = {
            Label = 'Wade - Route Witness',
            Model = 'a_m_y_hipster_02',
            Position = vec4(1847.62, 3691.02, 33.75, 95.0),
            Scenario = 'WORLD_HUMAN_STAND_MOBILE',
        },
    },
    Locations = {
        sleigh = vec3(2066.00, 3937.70, 32.65),
        ribbon = vec3(2077.60, 3934.10, 32.65),
        ledger = vec3(2060.30, 3950.20, 32.65),
        crate = vec3(1865.30, 3690.25, 33.80),
        radio = vec3(1902.15, 3751.60, 32.70),
        terminal = vec3(1908.20, 3764.90, 32.70),
        stash = vec3(2000.75, 3783.10, 32.60),
    },

    -- Map gating is OPTIONAL PER OBJECTIVE. Example in chapters.lua:
    -- RequiresMaps = {'market'}  -- disables just that step if Prompt Sandy Market is missing.
    -- No default objective requires a Prompt Sandy map, so the story works on vanilla Sandy.
    -- When enabled, the Prompt Sandy bridge export IsMapAvailable is checked on the SERVER.
}
