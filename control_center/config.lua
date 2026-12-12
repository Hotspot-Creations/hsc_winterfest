-- HSC Winterfest 0.6.48: optional staff firework control centre.
-- Intentionally separate from shared/config.lua; all your existing coordinates remain intact.
Config.ControlCenter = {
    Enabled = true,
    Center = vec4(2069.3000, 3941.7925, 32.6615, 76.0),
    RequiredAce = 'winterfest.admin',
    InteractionDistance = 2.0,
    SecurityDistance = 6.0,
    SpawnDistance = 90.0,
    DespawnDistance = 110.0,

    -- No event name is assumed for the older fireworks laptop UI. If you know its
    -- local client event, put it here. The built-in menu works via wffireworks commands.
    OriginalFireworksPanelEvent = nil,

    -- Move desks/laptops as a group by changing Centre (and heading), or adjust
    -- individual Offset fields below. X=right, Y=forward, Z=up relative to Centre.
    Stations = {
        { Id = 'custom', Label = 'Custom Fireworks', Offset = vec3(-2.45, -0.85, 0.0) },
        { Id = 'celebration', Label = 'Grand Celebration', Offset = vec3(1.45, -0.85, 0.0) },
    },
    Props = {
        { Model = 'sf_prop_sf_table_studio_01a', Offset = vec3(1.45, 0.0, 0.0), HeadingOffset = 0.0, Collision = true },
        { Model = 'prop_laptop_01a', Offset = vec3(1.45, -0.05, 1.05), HeadingOffset = 0.0, Collision = false },
         { Model = 'sf_prop_sf_table_studio_01a', Offset = vec3(-2.45, 1.0, 0.0), HeadingOffset = 70.0, Collision = true },
        { Model = 'prop_laptop_01a', Offset = vec3(-2.45, 0.90, 1.05), HeadingOffset = 70.0, Collision = false },
    },
}
