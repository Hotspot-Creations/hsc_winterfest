-- HSC Winterfest Prompt Sandy bridge. Loaded as shared_scripts BEFORE map_server.lua.
-- Resource names below follow Prompt's official docs; adjust aliases for your installed build.
Config = Config or {}
Config.PromptSandyBridge = {
    Enabled = true,
    AdminAce = 'winterfest.admin',
    -- When true, missing MapData disables all map-dependent activities/sites.
    -- Leave false unless your server absolutely requires MapData for those areas.
    RequireMapdataForMapFeatures = false,
    MapdataResource = 'cfx_prompt_sandy_mapdata',

    -- A logical map may have multiple versions. ONE running resource is sufficient.
    Maps = {
        bank       = { label='Sandy Bank', resources={'prompt_sandy_bank'} },
        market     = { label='Sandy Market', resources={'prompt_sandy_market'} },
        airfield   = { label='Sandy Airfield', resources={'prompt_sandy_airfield'} },
        motel      = { label='Sandy Motel', resources={'prompt_sandy_motel'} },
        apartments = { label='Sandy Apartments', resources={'prompt_sandy_apts'} },
        cityhall   = { label='Sandy City Hall', resources={'prompt_sandy_cityhall'} },
        mechanic   = { label='Sandy Mechanic', resources={'prompt_sandy_mechanic'} },
        downtown   = { label='Sandy Downtown', resources={'prompt_sandy_downtown','prompt_sandy_downtown_construction'} },
        corner     = { label='Sandy Corner', resources={'prompt_sandy_corner','prompt_sandy_corner_construction'} },
        houses     = { label='Sandy Houses', resources={'prompt_sandy_houses_part1'} },
        sheriff    = { label='Sandy Sheriff', resources={'prompt_sandy_sheriff'} },
        fire       = { label='Sandy Fire Station', resources={'prompt_sandy_fire2','cfx_prompt_sandy_shores_fire_department'} },
        hospital   = { label='Sandy Hospital', resources={'prompt_sandy_hospital2','prompt_sandy_hospital'} },
        roads      = { label='Sandy Roads', resources={'prompt_sandy_roads'} },
        church     = { label='Sandy Church', resources={'prompt_sandy_church'} },
        dealership = { label='Sandy Dealership', resources={'prompt_sandy_classic_car_dealership'} },
        university = { label='Sandy University', resources={'prompt_sandy_university'} },
        train      = { label='Sandy Train Station', resources={'prompt_sandy_train_station'} },
        marina     = { label='Sandy Marina', resources={'cfx_prompt_sandy_marina'} },
        boathouse  = { label='Sandy Boathouse', resources={'cfx_chuz_sandy_shores_boat_house'} },
        garage     = { label='Sandy Illegal Garage', resources={'prompt_sandy_illegal_garage'} },
        christmas  = { label='Sandy Christmas', resources={'prompt_sandy_christmas'} },
        beaches    = { label='Sandy Beaches', resources={'prompt_sandy_beaches'} },
    },

    -- Map IDs for sites used by celebration/extras_config.lua.
    -- These only apply when a site with the exact Id exists.
    -- Sites not listed here (e.g. sandy_test) remain map-independent.
    FireworkSites = {
        sandy_bank       = { all={'bank'} },
        bank             = { all={'bank'} },
        sandy_market     = { all={'market'} },
        sandy_airfield   = { all={'airfield'} },
        sandy_motel      = { all={'motel'} },
        sandy_apartments = { all={'apartments'} },
        sandy_cityhall   = { all={'cityhall'} },
        sandy_mechanic   = { all={'mechanic'} },
        sandy_hospital   = { all={'hospital'} },
        sandy_christmas  = { all={'christmas'} },
        sandy_boathouse  = { all={'boathouse'} },
        sandy_marina     = { all={'marina'} },
        sandy_sheriff    = { all={'sheriff'} },
        sandy_houses     = { all={'houses'} },
        sandy_downtown   = { all={'downtown'} },
        sandy_fire       = { all={'fire'} },
        -- Actual IDs in celebration/extras_config.lua (not legacy sandy_* aliases).
        apts             = { all={'apartments'} },
        city_hall        = { all={'cityhall'} },
        dealership       = { all={'dealership'} },
        cornor           = { all={'corner'} }, -- Historical site ID spelling; do not rename it.
        hospital_v2      = { all={'hospital'} },
        market           = { all={'market'} },
        mechanic         = { all={'mechanic'} },
        sherriff_station = { all={'sheriff'} }, -- Historical site ID spelling; do not rename it.
        beachs           = { all={'beaches'} }, -- Historical site ID spelling; do not rename it.
        -- gym / hornys intentionally ungated: map dependency is unconfirmed.
    },

    -- Other independent sections. Use IsSectionAvailable('...') to enforce.
    Sections = {
        -- bank_vault = { label='Bank vault scene', all={'bank'} },
    },

    -- Activity rules are deliberately opt-in: do NOT disable the entire Heist,
    -- Fair, or other multi-location activity merely because one optional map is gone.
    -- A matching server-side handler MUST call IsActivityAvailable to enforce.
    Activities = {
        -- bank_heist = { label='Bank Heist', all={'bank'} },
        -- christmas_rink = { label='Ice Rink', all={'christmas'} },
        -- market_booth = { label='Market Booth', all={'market'} },
    },
}
