-- HSC Winterfest | All user-editable configuration in ONE file.
-- Public release v1.0.1. Do not store passwords, API tokens,
-- real coupon codes or other secrets here: shared scripts reach clients.
Config = {}

-- v0.6.6 retains the proven v0.6.3 diagnostics switches.
-- All seven flags can be enabled (as confirmed during v0.6.3 testing).
-- If you encounter another startup issue, disable ONE flag at a time.
Config.Diagnostics = {
    Enabled = true,
    WorldPrompts = true,
    RaceMarkers = true,
    DecorationGlow = true,
    SantaNPC = true,
    RescueNPCs = true,
    AdventKiosks = true,
    CharityStations = true,
}

-- GLOBAL SETTINGS -----------------------------------------------------------
Config.SnowEnabled = true -- Does not change GTA / FiveM weather.
Config.Command = 'winterfest'

-- Optional Winterfest keyboard shortcut. This is only the DEFAULT key;
-- players can change it in Settings > Key Bindings > FiveM.
-- Leave F1 free for Qbox's radial menu.
Config.Keybinds = {
    Enabled = true,
    OpenUI = 'F10', -- Examples: 'F10', 'F7', 'HOME'. Set Enabled = false to disable.
}

-- NUI: a transparent page stays hidden. UI initializes on /winterfest.
-- Turn off to use the
-- original ox_lib menus, with no browser focus or custom background.
Config.UI = {
    Enabled = true, -- NUI opens ONLY on user request; /wfui fallback uses ox_lib
    Title = 'WINTERFEST',
    Subtitle = 'A San Andreas Christmas',
    Tabs = { overview=true, activities=true, advent=true, passport=true, santa=true, events=true },
    Featured = { 'Fair', 'Deliveries', 'Racing' },
    ShowAdvent = true,
    ShowCharity = true,
    OpenAckTimeoutMs = 13000, -- Releases focus if browser does not show.
}

-- COMPATIBILITY BRIDGE ------------------------------------------------------
-- Set to 'auto' for detection. Manual options for Framework:
--   'qbox', 'qbcore', 'esx', 'standalone'
-- Inventory: 'ox_inventory', 'qb-inventory', 'esx', 'none'
-- Prefer explicit values when your server runs compatibility/shim resources.
-- Housing support is reserved for a future module; none of today's activities
-- require housing integration.
Config.Bridge = {
    Framework = 'auto',
    Inventory = 'auto',
}

-- MODULE SWITCHES: change Enabled below to true / false individually.
-- The disabled module's code is loaded by the manifest but exits immediately;
-- no commands, callbacks, or interactive stations are registered for it.

-- ACTIVITY #10: ADVENT CALENDAR ---------------------------------------------
Config.Advent = { Enabled = true } -- Toggle Activity #10

-- Winterfest Advent runs December 1-24. UTC-6 is Central Standard Time in December.
-- Adjust this for the time zone in which your server wants daily resets.
Config.Advent.Year = 2026
Config.Advent.UtcOffsetHours = -6
Config.Advent.StartDay = 1
Config.Advent.EndDay = 24
Config.Advent.AllowCatchUp = true -- false = only today's door; true = any earlier unclaimed door

-- IMPORTANT: Development-only override. Set to e.g. 1 to test in November.
-- Leave nil on public servers. While set, the specified door is treated as today.
Config.Advent.DebugDay = nil

Config.Advent.Command = 'advent'
Config.Advent.DefaultTickets = 25
Config.Advent.BonusTickets = {
    [5] = 40,
    [10] = 50,
    [15] = 60,
    [20] = 75,
    [24] = 150
}

-- Optional direct daily cash awards. Off by default. Supported economy needed when enabled.
Config.Advent.EnableDailyCash = false
Config.Advent.DailyCashAccount = 'bank'
Config.Advent.DailyCashAmount = 100

-- Tickets persist in FiveM server resource KVP (no SQL). Shop uses the economy bridge.
Config.Advent.Shop = {
    { id = 'cash500', label = 'Holiday Cash: $500', tickets = 100, money = 500 },
    { id = 'cash1500', label = 'Holiday Cash: $1,500', tickets = 250, money = 1500 }
}

-- Optional physical interaction points. Commands work from anywhere.
-- Add locations matching Dark/Prompt's actual Christmas setup when known.
Config.Advent.Kiosks = {
    -- { label = 'Sandy Christmas Tree', coords = vec3(1850.0, 3680.0, 34.0) },
}
Config.Advent.KioskInteractDistance = 2.5

Config.Advent.Text = {
    title = 'Winterfest Advent Calendar',
    intro = 'Open one holiday surprise each day, December 1-24.',
    notOpen = 'The Advent Calendar is closed for the season.',
    claimed = 'This door has already been opened.',
    locked = 'This door is not available today.',
    noMoney = 'A supported framework economy is needed for cash rewards.'
}

-- ACTIVITY #9: CHRISTMAS CHARITY DRIVE -------------------------------------
Config.Charity = { Enabled = true } -- Toggle Activity #9

Config.Charity.SeasonKey = '2026' -- Change annually to start a fresh charity campaign.
Config.Charity.Command = 'charity'
Config.Charity.Title = 'Winterfest Charity Drive'

-- Supported framework donations deduct real in-game money. Supported inventory
-- donations deduct real items from the player. Both are server-validated.
Config.Charity.MoneyAccount = 'bank' -- 'cash' or 'bank' across supported frameworks
Config.Charity.MinCashDonation = 50
Config.Charity.MaxCashDonation = 5000
Config.Charity.CashPresets = { 100, 500, 1000 }
Config.Charity.DonationCooldownSeconds = 2

-- Only items defined here can be donated. Change for your server's inventory.
Config.Charity.ItemDonations = {
    { id = 'water', label = 'Bottled Water', valuePerItem = 20, maxQuantity = 20 },
    { id = 'bread', label = 'Bread', valuePerItem = 20, maxQuantity = 20 }
}

-- Values indicate total community donation VALUE, not real-world money.
-- First release unlocks celebration announcements and emits milestone events;
-- you can connect prizes/decoration toggles in future Winterfest modules.
Config.Charity.Milestones = {
    { value = 5000, name = 'Holiday Helpers' },
    { value = 20000, name = 'Giving Season' },
    { value = 50000, name = 'Winterfest Champions' },
    { value = 100000, name = 'Christmas Miracle' }
}

-- Replace these starter examples with precisely measured locations next to
-- Dark and Prompt's props. /charity shows progress ANYWHERE; donations only
-- work near an enabled location (checked on the server).
Config.Charity.DonationLocations = {
    -- { label = 'Sandy Shores Sheriff Station', coords = vec3(1830.62, 3664.45, 34.42) },
    { label = 'Sandy Shores Hospital', coords = vec3(1765.80, 3622.78, 34.63) },
    -- { label = 'Sandy Shores Fire Station', coords = vec3(1687.52, 3572.93, 35.52) },
    -- { label = 'La Costa Apartments', coords = vec3(1641.49, 3581.55, 35.65) },
    { label = 'Novas House', coords = vec3(1451.42, 3612.78, 34.80) }, -- Donate to novas house to help him repair what halloween did to him :(
    -- { label = 'Sandy University', coords = vec3(1517.7623, 3699.1858, 34.1762) },
    -- { label = 'Boat House', coords = vec3(1529.8867, 3778.2261, 33.5114) },
    -- { label = 'Sandy Motel', coords = vec3(1595.1200, 3774.8455, 34.3570) },
    -- { label = 'Sandy Mechanic Shop & Gym', coords = vec3(1742.9856, 3713.2822, 33.1739) },
    -- { label = 'Train Station', coords = vec3(1888.1941, 3584.3206, 38.4802) },
    { label = 'City Hall', coords = vec3(1741.9518, 3796.4944, 34.4591) },
    { label = 'Church', coords = vec3(1782.9307, 3900.4502, 34.0454) },
    -- { label = 'Bank', coords = vec3(1854.4646, 3863.1663, 33.9990) },
    -- { label = 'Horny', coords = vec3(1844.5804, 3779.3311, 32.3464) }, -- Sandy Location
    -- { label = 'Dealership', coords = vec3(1912.4547, 3727.3071, 31.5756) },
    -- { label = 'Compound', coords = vec3(2000.2496, 3777.4802, 31.1811) },
    { label = 'Market', coords = vec3(1929.7203, 3824.5898, 31.4472) },
    -- { label = 'Dusty Boot', coords = vec3(1873.3333, 3928.4331, 32.2897) }, -- Sandy "Corner"
    { label = 'Fairgrounds', coords = vec3(2091.0361, 3791.5957, 31.3692) },
    -- { label = 'Flywheels', coords = vec3(1777.7354, 3327.4951, 40.3798) }, -- Darkvanar's
    { label = 'Sandy Airport', coords = vec3(1731.0702, 3323.8508, 40.2236) }
}
Config.Charity.InteractDistance = 2.5
Config.Charity.MaxDonationDistance = 5.0

Config.Charity.ShowLeaderboard = true
Config.Charity.LeaderboardSize = 5

-- HSC WINTERFEST 2026 • ACTIVITIES 1-8, 11-16 ----------------------------
-- All locations below are GTA V starter positions, not coordinates measured
-- from Dark/Prompt's custom maps. Adjust the coords for their actual props.
-- Snow and extra assets are OPTIONAL. Disabled modules register no gameplay.
-- Activity IDs are used in persistence: do NOT rename IDs mid-season.
Config.Season = '2026'
Config.SpiritGoal = 12000 -- Global spirit points required to unlock the celebration.
Config.SpiritTicketsPer = 10 -- Each 10 spirit earned through new activities awards one Advent-shop ticket.
Config.ActivityInteractDistance = 2.8
Config.ActivityServerDistance = 6.0
Config.ActivityActionCooldown = 2 -- seconds. Extra module-specific limits below.
Config.ModuleCommands = true
Config.PassportCommand = 'wfpassport'
-- Activity payouts use Spirit and Advent tickets, not automatic bank/cash grants.
Config.Activities = {}

-- Node fields: id, label, coords, detail, optional game.
-- Puzzle answers are stored in server/answers.lua, NEVER in the shared config. One single shared file keeps setup simple.

-- #1: Operation Santa [NOT COMPLETED LEAVE AS IS]
Config.Activities.Santa = {
    Enabled = false, -- NOT COMPLETED LEAVE AS IS
    Type = 'story',
    Number = 1,
    Title = 'Operation Santa',
    Description = 'Eight clues, one missing Santa. Rescue him before Christmas.',
    Reward = 35,
    CompletionReward = 350,
    Nodes = {
        {
            id = 'airfield',
            label = 'The Empty Sleigh',
            coords = vec3(1740.7, 3275.0, 41.1),
            detail = 'A battered sleigh tag reads: COUNTY PROPERTY • 08. The first witness visited the sheriff.'
        },
        {
            id = 'sheriff',
            label = 'The Missing Report',
            coords = vec3(1854.3, 3687.3, 34.3),
            detail = 'The sheriff has a report. A gift collection was approved at City Hall.'
        },
        {
            id = 'hall',
            label = 'Town Hall Ledger',
            coords = vec3(-545.0, -204.3, 38.2),
            detail = 'The permit lists a suspicious market delivery.'
        },
        {
            id = 'market',
            label = 'Warehouse Receipt',
            coords = vec3(1961.0, 3740.0, 32.3),
            detail = 'The invoice points to the Sandy motel.'
        },
        {
            id = 'motel',
            label = 'The Motel Key',
            coords = vec3(1135.6, 2663.7, 38.0),
            detail = 'A room key hides a radio frequency. Follow it to the fire station.'
        },
        {
            id = 'fire',
            label = 'Emergency Transmission',
            coords = vec3(1693.2, 3592.8, 35.6),
            detail = 'The dispatch log mentions cargo arriving at the LS docks.'
        },
        {
            id = 'docks',
            label = 'Crate Number Eight',
            coords = vec3(-184.7, -2506.5, 6.0),
            detail = 'A crate contains a note: Santa is being held back where his journey began.'
        },
        {
            id = 'rescue',
            label = 'Rescue Santa',
            coords = vec3(1764.6, 3283.6, 41.1),
            detail = 'You find Santa safe, tied up in an abandoned hangar. Free him, and return the stolen gifts.'
        },
    },
    MinStepSeconds = 3,
}

-- #2: Christmas Scavenger Hunt
Config.Activities.Scavenger = {
    Enabled = true,
    Type = 'collect',
    Number = 2,
    Title = 'Christmas Scavenger Hunt',
    Description = 'Find twelve lost ornaments around the Sandy shores.',
    Reward = 22,
    CompletionReward = 140,
    Nodes = {
        {
            id = 'bell',
            label = 'Golden Bell',
            coords = vec3(1692.6442, 3815.2292, 33.9134),
            detail = 'A bell glistens near Sandy town square.'
        },
        {
            id = 'star',
            label = 'Silver Star',
            coords = vec3(1995.4235, 3801.7324, 31.2300),
            detail = 'Lightpole near the fairgrounds. [Hint its a snowflake]'
        },
        {
            id = 'candy',
            label = 'Candy Cane',
            coords = vec3(2097.2917, 3820.5676, 31.2033),
            detail = 'A candy cane rests behind the market.'
        },
        {
            id = 'hat',
            label = 'Elf Hat',
            coords = vec3(1949.2076, 3806.3755, 31.4539),
            detail = 'An old hat is for sale with an axe'
        },
        {
            id = 'ornament',
            label = 'Present',
            coords = vec3(1914.2354, 3730.2725, 31.5765),
            detail = 'Tons of tires here'
        },
        {
            id = 'wreath',
            label = 'Evergreen Wreath',
            coords = vec3(1720.4635, 3680.9197, 33.8720),
            detail = 'A wreath by a hospital...or a gym'
        },
        {
            id = 'sock',
            label = 'Holiday Deer',
            coords = vec3(1451.6279, 3620.2517, 34.0575),
            detail = 'Wait is this novas house again?'
        },
        {
            id = 'snowglobe',
            label = 'Beating Love',
            coords = vec3(1566.2526, 3835.5598, 32.6865),
            detail = 'A heart sits near the pier.'
        },
        {
            id = 'train',
            label = 'Toy Train',
            coords = vec3(1911.3927, 3576.5984, 37.8180),
            detail = 'A small train at the station packed away.'
        },
        {
            id = 'cocoa',
            label = 'Tank you',
            coords = vec3(1904.4453, 3929.1365, 32.0052),
            detail = 'Wait...is that a tank?'
        },
        {
            id = 'ribbon',
            label = 'Santas Sleigh',
            coords = vec3(1690.2772, 3303.1243, 40.5519),
            detail = 'Santa\'s sleigh is here!'
        },
        {
            id = 'lantern',
            label = 'Ice Skates',
            coords = vec3(2161.6785, 3810.5366, 31.2033),
            detail = 'Lets go ice skating!'
        },
    },
}

-- #3: Santa's Delivery Service
Config.Activities.Deliveries = {
    Enabled = true,
    Type = 'delivery',
    Number = 3,
    Title = "Santa's Delivery Service",
    Description = 'Pick up a parcel at Sandy Airfield and deliver it to one of six addresses.',
    Reward = 40,
    CompletionReward = 160,

    -- Batch Delivery Settings
    BatchDelivery = {
        Enabled = true,
        MaxParcels = 6, -- Maximum packages per trip
    },

    -- Christmas Delivery Vehicle
    Vehicle = {
        Enabled = true,
        AutoSpawn = true,
        Model = 'speedo',
        Type = 'automobile',
        Spawn = { x = 1728.2, y = 3288.4, z = 41.1, w = 190.0 },
        DispatchDistance = 35.0,
        ReturnDistance = 12.0,
        ClearRadius = 4.0,
        Keys = 'auto',
    },

    Nodes = {
        {
            id = 'pickup',
            label = 'Parcel Collection',
            coords = vec3(1724.2761, 3315.9099, 40.2236),
            detail = 'Collect a wrapped package from the dispatch desk.'
        },
        {
            id = 'sandy',
            label = 'Sandy Family',
            coords = vec3(1774.420532, 3742.024902, 33.320808),
            detail = 'Deliver presents to a Sandy Shores household.'
        },
        {
            id = 'grapeseed',
            label = 'Grapeseed Family',
            coords = vec3(1661.7173, 4776.1382, 41.9737),
            detail = 'A family is waiting in Grapeseed.'
        },
        {
            id = 'paleto',
            label = 'Paleto Family',
            coords = vec3(-466.504578, 6206.350586, 28.552835),
            detail = 'Deliver to a household in Paleto Bay.'
        },
        {
            id = 'vinewood',
            label = 'Vinewood Family',
            coords = vec3(-6.1382, 409.0502, 119.8275),
            detail = 'Deliver a box to a home in West Vinewood.'
        },
        {
            id = 'vespucci',
            label = 'Vespucci Family',
            coords = vec3(-1021.9690, -998.3467, 1.1502),
            detail = 'Leave a gift at the coastal address.'
        },
        {
            id = 'mirror',
            label = 'Mirror Park Family',
            coords = vec3(1257.5979, -617.3804, 68.3495),
            detail = 'The last house is in Mirror Park.'
        },
    },
    MinimumDeliverySeconds = 25,
}

-- #4: The Christmas Heist
Config.Activities.Heist = {
    Enabled = true,
    Type = 'story',
    Number = 4,
    Title = 'The Christmas Heist',
    Description = 'Track a missing toy shipment and recover it without a shootout.',
    Reward = 35,
    CompletionReward = 180,
    Nodes = {
        {
            id = 'manifest',
            label = 'Stolen Cargo Manifest',
            coords = vec3(1664.2358, 3342.7793, 43.6492),
            detail = 'A shipping crate has the wrong destination stamp.'
        },
        {
            id = 'camera', --MRPD
            label = 'Security Footage',
            coords = vec3(453.6561, -983.5668, 28.1145),
            detail = 'A traffic-camera record reveals a suspicious red truck.'
        },
        {
            id = 'garage',
            label = 'The Hidden Garage',
            coords = vec3(-18.6682, -1673.8499, 29.3913),
            detail = 'The stolen truck is parked behind a garage.'
        },
        {
            id = 'lock',
            label = 'Locked Cargo Door',
            coords = vec3(-194.4, -2518.8, 6.0),
            detail = 'The lock has a 4-digit code. The manifest says 1224.'
        },
        {
            id = 'return',
            label = 'Return the Gifts',
            coords = vec3(1739.2, 3279.0, 41.1),
            detail = 'The recovered toys arrive safely back at Sandy Airfield.'
        },
    },
    MinStepSeconds = 3,
}

-- #5: Winterfest Fair
Config.Activities.Fair = {
    Enabled = true,
    Type = 'fair',
    Number = 5,
    Title = 'Winterfest Fair',
    Description = 'Play three quick carnival games at the seasonal fair.',
    Reward = 18,
    CompletionReward = 0,
    Nodes = {
        {
            id = 'trivia',
            label = 'Holiday Trivia Booth',
            coords = vec3(2101.3103, 3789.0110, 31.3348),
            detail = 'Which month is Christmas in?',
            game = 'trivia'
        },
        {
            id = 'guess',
            label = 'Guess the Gift Booth',
            coords = vec3(2108.6606, 3789.3457, 31.3349),
            detail = 'Guess the secret gift box number, one to five.',
            game = 'guess'
        },
        {
            id = 'wheel',
            label = 'Holiday Prize Wheel',
            coords = vec3(2083.1399, 3788.4561, 31.2033),
            detail = 'Spin the holiday wheel for a surprise.',
            game = 'wheel'
        },
    },
    PlayCooldownSeconds = 0,
    MaxPlaysPerDay = 12,
}

Config.Activities.Fair.Wheel = {
    Enabled = true,
    DiscOffsetX = 0.00,
    DiscOffsetY = -0.35,
    WheelZOffset = 0.00,
    Pointer = {
        Enabled = true,
        OffsetX = 0.00,
        OffsetY = -0.22,
        OffsetZ = 0.00,

        Width = 0.12,
        Length = 0.24
    },

    SpinPosition = {
        Enabled = true,
        X = -1.010,
        Y = -0.974,
        Z = 1.00,
        TimeoutMs = 6500,
        Tolerance = 0.45
    },

    Model = 'vw_prop_vw_luckywheel_02a',

    FreeSpins = 100,
    CooldownHours = 0,

    -- Physical Lucky Wheel
    Spawn = {
        Enabled = true,
        Coords = vec4(2083.107178, 3787.304443, 31.203331, 166.078064),
        InteractionDistance = 2.5,
    },

    -- Normal wheel prizes
    Prizes = {
        { type = 'tickets', amount = 25 },
        { type = 'money', amount = 500 },
        { type = 'item', name = 'christmas_gift', amount = 1 },
        { type = 'tickets', amount = 250 },
        { type = 'money', amount = 5000 },
        { type = 'item', name = 'winter_gift', amount = 1 },
        { type = 'bonus', multiplier = 2 },
        { type = 'vehicle', model = 'blista' },

        -- Special HSC reward slot
        { type = 'hsc_prize' },
    },

    -- Hotspot Creations rewards
    HSC = {
        Enabled = true,
        ClaimMethod = 'discord-ticket',

        PrizeRanges = {
            { min = 1, max = 5, type = 'discount', value = 10 },
            { min = 6, max = 10, type = 'discount', value = 15 },
            { min = 11, max = 15, type = 'discount', value = 25 },
            { min = 50, max = 50, type = 'discount', value = 50 },
            { min = 100, max = 100, type = 'script', value = 'eligible' },
            { min = 500, max = 500, type = 'bot', value = 'basic' },
            { min = 1500, max = 1500, type = 'website', value = 'basic' },
        },
    },
}

-- #6: Christmas Puzzle Trail
Config.Activities.Puzzles = {
    Enabled = true,
    Type = 'story',
    Number = 6,
    Title = 'Christmas Puzzle Trail',
    Description = 'Solve five riddles leading from Sandy to Los Santos.',
    Reward = 28,
    CompletionReward = 120,
    Nodes = {
        {
            id = 'one',
            label = 'First Riddle',
            coords = vec3(1743.1571, 3799.2722, 35.0924),
            detail = 'I shine in the sky at the top of a tree. What am I?'
        },
        {
            id = 'two',
            label = 'Second Riddle',
            coords = vec3(1762.7, 3271.7, 41.1),
            detail = 'Two runners, no feet. Carries presents through the night. What is it?'
        },
        {
            id = 'three',
            label = 'Third Riddle',
            coords = vec3(1659.6960, 3633.7246, 34.5771),
            detail = 'Hangs by the chimney, filled overnight. What is it?'
        },
        {
            id = 'four',
            label = 'Fourth Riddle',
            coords = vec3(949.6497, 3618.6091, 31.5782),
            detail = 'Round, hung on the door, made of evergreens. What is it?'
        },
        {
            id = 'five',
            label = 'Fifth Riddle',
            coords = vec3(2209.7664, 3872.8464, 30.7304),
            detail = 'I ring, but I am not a phone. What am I?'
        },
    },
}

-- #7: Interactive Decorations
Config.Activities.Decorations = {
    Enabled = false,
    Type = 'collect',
    Number = 7,
    Title = 'Interactive Decorations',
    Description = 'Find and activate eight festive street displays.',
    Reward = 16,
    CompletionReward = 90,
    Nodes = {
        {
            id = 'tree',
            label = 'Community Christmas Tree',
            coords = vec3(2160.6606, 3848.8755, 31.7662),
            detail = 'Activate the twinkling tree lights.'
        },
    },
}

-- #8: Missing Reindeer
Config.Activities.Reindeer = {
    Enabled = true,
    Type = 'collect',
    Number = 8,
    Title = 'Missing Reindeer',
    Description = 'Find Santa’s six missing reindeer tokens around San Andreas.',
    Reward = 30,
    CompletionReward = 150,
    Nodes = {
    { id = 'deer_01', label = 'Reindeer 01', coords = vec3(1324.5000, 3645.5000, 33.4987), detail = 'Find the missing reindeer.' },
    { id = 'deer_02', label = 'Reindeer 02', coords = vec3(1415.0000, 3669.5000, 33.8683), detail = 'Find the missing reindeer.' },
    { id = 'deer_03', label = 'Reindeer 03', coords = vec3(1430.9634, 3641.5420, 34.8282), detail = 'Find the missing reindeer.' },
    { id = 'deer_04', label = 'Reindeer 04', coords = vec3(1433.1361, 3589.5452, 35.0802), detail = 'Find the missing reindeer.' },
    { id = 'deer_05', label = 'Reindeer 05', coords = vec3(1436.0447, 3642.3020, 34.7322), detail = 'Find the missing reindeer.' },
    { id = 'deer_06', label = 'Reindeer 06', coords = vec3(1447.5463, 3619.3149, 34.7670), detail = 'Find the missing reindeer.' },
    { id = 'deer_07', label = 'Reindeer 07', coords = vec3(1451.5304, 3620.8455, 34.7670), detail = 'Find the missing reindeer.' },
    { id = 'deer_08', label = 'Reindeer 08', coords = vec3(1549.7887, 3622.3247, 35.6054), detail = 'Find the missing reindeer.' },
    { id = 'deer_09', label = 'Reindeer 09', coords = vec3(1644.2448, 3339.7776, 49.6769), detail = 'Find the missing reindeer.' },
    { id = 'deer_10', label = 'Reindeer 10', coords = vec3(1645.6567, 3338.8096, 49.6769), detail = 'Find the missing reindeer.' },
    { id = 'deer_11', label = 'Reindeer 11', coords = vec3(1646.5873, 3341.4241, 49.6769), detail = 'Find the missing reindeer.' },
    { id = 'deer_12', label = 'Reindeer 12', coords = vec3(1647.9991, 3340.4565, 49.6769), detail = 'Find the missing reindeer.' },
    { id = 'deer_13', label = 'Reindeer 13', coords = vec3(1648.9539, 3343.0881, 49.6769), detail = 'Find the missing reindeer.' },
    { id = 'deer_14', label = 'Reindeer 14', coords = vec3(1650.3660, 3342.1191, 49.6769), detail = 'Find the missing reindeer.' },
    { id = 'deer_15', label = 'Reindeer 15', coords = vec3(1662.7823, 3639.3103, 35.5944), detail = 'Find the missing reindeer.' },
    { id = 'deer_16', label = 'Reindeer 16', coords = vec3(1737.7416, 3811.9802, 35.4291), detail = 'Find the missing reindeer.' },
    { id = 'deer_17', label = 'Reindeer 17', coords = vec3(1752.4117, 3780.4138, 35.3948), detail = 'Find the missing reindeer.' },
    { id = 'deer_18', label = 'Reindeer 18', coords = vec3(1804.0000, 3765.0000, 33.4659), detail = 'Find the missing reindeer.' },
    { id = 'deer_19', label = 'Reindeer 19', coords = vec3(1870.0150, 3810.3835, 32.6513), detail = 'Find the missing reindeer.' },
    { id = 'deer_20', label = 'Reindeer 20', coords = vec3(1883.9539, 3820.4795, 32.6961), detail = 'Find the missing reindeer.' },
    { id = 'deer_21', label = 'Reindeer 21', coords = vec3(1889.7144, 3804.6140, 32.6961), detail = 'Find the missing reindeer.' },
    { id = 'deer_22', label = 'Reindeer 22', coords = vec3(1911.4583, 3775.3452, 32.4296), detail = 'Find the missing reindeer.' },
}
}

-- #11: Holiday Racing
Config.Activities.Racing = {
    Enabled = true,
    Type = 'race',
    Number = 11,
    Title = 'Holiday Racing',
    Description = 'A proper checkpointed time trial from Sandy Shores to Los Santos.',
    Reward = 0,
}

Config.Activities.Racing.Routes = {
    short = {
        Enabled = true,
        Title = 'Holiday Sprint',
        CompletionReward = 100,
        MaxRaceSeconds = 1200,

        Nodes = {
            { id = 'start', label = "Race Start", coords = vec3(1738.77, 3288.32, 40.78), heading = 277.3 },
            { id = 'cp1', label = "Gate 1", coords = vec3(1717.56, 3517.31, 36.07), heading = 297.3 },
            { id = 'cp2', label = "Gate 2", coords = vec3(2053.29, 3743.86, 32.35), heading = 42.0 },
            { id = 'cp3', label = "Gate 3", coords = vec3(1851.72, 3950.03, 32.68), heading = 89.8 },
            { id = 'cp4', label = "Gate 4", coords = vec3(1243.91, 3636.60, 33.09), heading = 103.2 },
            { id = 'cp5', label = "Gate 5", coords = vec3(944.94, 3636.63, 32.11), heading = 106.3 },
            { id = 'cp6', label = "Gate 6", coords = vec3(928.54, 3545.54, 33.69), heading = 192.0 },
            { id = 'cp7', label = "Gate 7", coords = vec3(1675.50, 3493.62, 36.10), heading = 293.9 },
            { id = 'finish', label = "Finish Line", coords = vec3(1781.93, 3339.51, 40.57), heading = 205.2 },
        },
    },

    perimeter = {
        Enabled = true,
        Title = 'The Final Drive',
        CompletionReward = 500,
        MaxRaceSeconds = 7200,

        Nodes = {
            {
                id = 'start',
                label = 'Race Start',
                coords = vec3(2806.89, 4449.42, 47.99),
                detail = 'Perimeter rally checkpoint.'
            },
            {
                id = 'cp1',
                label = 'Checkpoint 1',
                coords = vec3(2644.60, 5115.66, 44.54),
                detail = 'Perimeter rally checkpoint.'
            },
            {
                id = 'cp2',
                label = 'Checkpoint 2',
                coords = vec3(1694.78, 6386.55, 31.57),
                detail = 'Perimeter rally checkpoint.'
            },
            {
                id = 'cp3',
                label = 'Checkpoint 3',
                coords = vec3(154.95, 6534.63, 31.43),
                detail = 'Perimeter rally checkpoint.'
            },
            {
                id = 'cp4',
                label = 'Checkpoint 4',
                coords = vec3(-1436.76, 5067.53, 60.99),
                detail = 'Perimeter rally checkpoint.'
            },
            {
                id = 'cp5',
                label = 'Checkpoint 5',
                coords = vec3(-2568.24, 3374.65, 12.99),
                detail = 'Perimeter rally checkpoint.'
            },
            {
                id = 'cp6',
                label = 'Checkpoint 6',
                coords = vec3(-3143.39, 1001.16, 17.07),
                detail = 'Perimeter rally checkpoint.'
            },
            {
                id = 'cp7',
                label = 'Checkpoint 7',
                coords = vec3(-2183.20, -348.66, 12.86),
                detail = 'Perimeter rally checkpoint.'
            },
            {
                id = 'cp8',
                label = 'Checkpoint 8',
                coords = vec3(-1621.80, -745.81, 11.09),
                detail = 'Perimeter rally checkpoint.'
            },
            {
                id = 'cp9',
                label = 'Checkpoint 9',
                coords = vec3(-420.20, -689.23, 36.78),
                detail = 'Perimeter rally checkpoint.'
            },
            {
                id = 'cp10',
                label = 'Checkpoint 10',
                coords = vec3(-414.94, -1151.86, 36.86),
                detail = 'Perimeter rally checkpoint.'
            },
            {
                id = 'cp11',
                label = 'Checkpoint 11',
                coords = vec3(-655.94, -1720.55, 37.04),
                detail = 'Perimeter rally checkpoint.'
            },
            {
                id = 'cp12',
                label = 'Checkpoint 12',
                coords = vec3(-781.63, -2076.74, 31.53),
                detail = 'Perimeter rally checkpoint.'
            },
            {
                id = 'cp13',
                label = 'Checkpoint 13',
                coords = vec3(231.79, -2671.54, 17.86),
                detail = 'Perimeter rally checkpoint.'
            },
            {
                id = 'cp14',
                label = 'Checkpoint 14',
                coords = vec3(1157.56, -2561.92, 33.89),
                detail = 'Perimeter rally checkpoint.'
            },
            {
                id = 'cp15',
                label = 'Checkpoint 15',
                coords = vec3(1199.71, -1913.00, 35.89),
                detail = 'Perimeter rally checkpoint.'
            },
            {
                id = 'cp16',
                label = 'Checkpoint 16',
                coords = vec3(1092.77, -1306.67, 36.04),
                detail = 'Perimeter rally checkpoint.'
            },
            {
                id = 'cp17',
                label = 'Checkpoint 17',
                coords = vec3(1474.32, -1050.04, 55.55),
                detail = 'Perimeter rally checkpoint.'
            },
            {
                id = 'cp18',
                label = 'Checkpoint 18',
                coords = vec3(2636.44, 429.98, 95.96),
                detail = 'Perimeter rally checkpoint.'
            },
            {
                id = 'cp19',
                label = 'Checkpoint 19',
                coords = vec3(1926.81, 1850.69, 60.70),
                detail = 'Perimeter rally checkpoint.'
            },
            {
                id = 'cp20',
                label = 'Checkpoint 20',
                coords = vec3(2252.86, 2769.11, 43.71),
                detail = 'Perimeter rally checkpoint.'
            },
            {
                id = 'finish',
                label = 'Finish Line',
                coords = vec3(2805.97, 4435.32, 48.29),
                detail = 'Perimeter rally checkpoint.'
            },
        },
    },
}

-- #12: Santa's Toy Workshop
Config.Activities.Workshop = {
    Enabled = true,
    Type = 'workshop',
    Number = 12,
    Title = "Santa's Toy Workshop",
    Description = 'Assemble, wrap, and pack toys in a three-step minigame.',
    Reward = 15,
    CompletionReward = 55,
    Nodes = {
        {
            id = 'assemble',
            label = 'Assemble the Toy',
            coords = vec3(1746.3636, 3724.1877, 33.0940),
            detail = 'Fit the toy parts together.'
        },
        {
            id = 'wrap',
            label = 'Wrap the Toy',
            coords = vec3(1744.6117, 3727.0315, 33.0491),
            detail = 'Choose a wrapping pattern.'
        },
        {
            id = 'pack',
            label = 'Pack for Delivery',
            coords = vec3(1743.0974, 3729.8733, 33.0057),
            detail = 'Place the completed gift in a shipping box.'
        },
    },
    MaxToysPerDay = 5,
    MinStepSeconds = 3,
    Table = {
        Enabled = true,
        Model = 'h4_int_sub_messhalltable',

        Stations = {
            -- Table 1
            {
                Coords = vector4(1743.52, 3728.77, 33.02, 30.0),
                ZOffset = 0.0,
            },

            -- Table 2
            {
                Coords = vec4(1745.60, 3725.089, 33.02, 30.0),
                ZOffset = 0.0,
            },
        },

        SnapToGround = false,
        Collision = true,
        StreamDistance = 85.0,
        RemoveDistance = 110.0,
    },
}

-- #13: Christmas Photo Challenge
Config.Activities.Photos = {
    Enabled = true,
    Type = 'collect',
    Number = 13,
    Title = 'Christmas Photo Challenge',
    Description = 'Visit seven scenic holiday spots for your virtual photo journal.',
    Reward = 20,
    CompletionReward = 110,
    Nodes = {
        {
            id = 'sandy',
            label = 'Sandy Holiday Square',
            coords = vec3(1869.6842, 3847.6240, 31.9966),
            detail = 'Pose at the Christmas tree.'
        },
        {
            id = 'airfield',
            label = 'Sandy Airfield',
            coords = vec3(1727.8424, 3258.7529, 40.4673),
            detail = 'Capture the holiday airfield.'
        },
        {
            id = 'welcome',
            label = 'Sandy Shores Welcome Sign',
            coords = vec3(2079.2788, 3745.3220, 34.7962),
            detail = 'Photograph the Sandy Shores welcome sign.'
        },
        {
            id = 'tree',
            label = 'Sandy Shores Christmas Tree',
            coords = vec3(2135.7422, 3856.8376, 31.2033),
            detail = 'Take a scenic photo with the town Christmas tree.'
        },
        {
            id = 'park',
            label = 'Sandy Shores Park',
            coords = vec3(1896.6123, 3784.6216, 31.8319),
            detail = 'Capture the park view.'
        },
        {
            id = 'beach',
            label = 'Sandy Beach',
            coords = vec3(1508.5476, 3922.2683, 31.7884),
            detail = 'Find the festive oceanfront.'
        },
        {
            id = 'hospital',
            label = 'Sandy Hospital',
            coords = vec3(1765.4519, 3615.5044, 33.6778),
            detail = 'Finish the holiday photo album.'
        },
    },
}

-- #14: Christmas Rescue Missions
Config.Activities.Rescues = {
    Enabled = true,
    Type = 'rescue',
    Number = 14,
    Title = 'Christmas Rescue Missions',
    Description = 'Pick up calls from dispatch, find civilians, then return to dispatch.',
    Reward = 65,
    CompletionReward = 160,
    Nodes = {
        {
            id = 'dispatch',
            label = 'Winter Rescue Dispatch',
            coords = vec3(1689.6, 3593.4, 35.6),
            detail = 'Accept a holiday rescue assignment.'
        },
        {
            id = 'hiker',
            label = 'Lost Hiker',
            coords = vec3(2471.0, 5585.8, 44.3),
            detail = 'A hiker lost their trail.'
        },
        {
            id = 'motorist',
            label = 'Stranded Motorist',
            coords = vec3(1160.0, 2694.2, 38.2),
            detail = 'A motorist needs a ride home.'
        },
        {
            id = 'tourist',
            label = 'Missing Tourist',
            coords = vec3(-1100.2, 2670.8, 18.3),
            detail = 'A tourist is waiting in the desert.'
        },
        {
            id = 'courier',
            label = 'Injured Courier',
            coords = vec3(-473.8, 6046.9, 31.3),
            detail = 'A courier is stranded near Paleto.'
        },
    },
    MinimumRescueSeconds = 25,
}

-- #15: Winterfest Secrets & Easter Eggs
Config.Activities.Secrets = {
    Enabled = true,
    Type = 'story',
    Number = 15,
    Title = 'Winterfest Secrets & Easter Eggs',
    Description = 'Follow four cryptic hints to a private HSC claim reference.',
    Reward = 15,
    CompletionReward = 0,
    Nodes = {
        {
            id = 'paper',
            label = 'The Torn Holiday Card',
            coords = vec3(1960.2, 3739.5, 32.3),
            detail = 'A card says: EIGHT lights returned, but one bell remains.'
        },
        {
            id = 'bell',
            label = 'The Brass Bell',
            coords = vec3(1424.5540, 3637.5269, 35.0454),
            detail = 'A familiar bell from Murder of 8 carries a different, hopeful message.'
        },
        {
            id = 'postcard',
            label = 'The Sealed Postcard',
            coords = vec3(1835.7758, 3933.0767, 31.5259),
            detail = 'A postcard sends you north: where redwoods meet cold ocean air.'
        },
        {
            id = 'claim',
            label = 'The Hidden Gift',
            coords = vec3(1855.9412, 4232.5615, 33.3844),
            detail = 'A sealed HSC gift: open a support ticket with your unique claim reference.'
        },
    },
    Hidden = true, -- Not listed in /winterfest; discover through clues.
}

-- #16: Grand Christmas Celebration
Config.Activities.Celebration = {
    Enabled = true,
    Type = 'celebration',
    Number = 16,
    Title = 'Grand Christmas Celebration',
    Description = 'Spend your spirit toward the server-wide finale and enjoy a fireworks celebration.',
    Reward = 50,
    CompletionReward = 0,
    Nodes = {
        {
            id = 'festival',
            label = 'Winterfest Celebration Square',
            coords = vec3(2104.0518, 3817.5032, 31.2033),
            detail = 'Join the grand celebration after staff activate the finale.'
        },
    },

    FireworkPlatforms = {
        {
            Name = "large",
            Enabled = true,

            Center = vec4(2147.4587, 3987.1143, 30.2985, 76.0),

            Length = 18.0,
            Width = 8.0,
            Rows = 7,
            Columns = 9,
            LaunchesPerWave = 6,
            HeightOffset = 0.5,
            Inset = 0.6,
        },

        {
            Name = "Medium",
            Enabled = true,

            Center = vec4(2166.0491, 3970.8027, 30.2985, 76.0),

            Length = 10.0,
            Width = 5.0,
            Rows = 4,
            Columns = 5,
            LaunchesPerWave = 3,
            HeightOffset = 0.5,
            Inset = 0.6,
        },

        {
            Name = "Small",
            Enabled = true,

            Center = vec4(2180.0803, 3958.3047, 30.2985, 76.0),

            Length = 4.0,
            Width = 3.0,

            Rows = 3,
            Columns = 4,

            LaunchesPerWave = 3,
            HeightOffset = 0.5,
            Inset = 0.5
        },
    },

    Show = {
        Enabled = true,
        AutoStart = true,

        -- Countdown before the show
        CountdownSeconds = 10,

        -- Launch one firework at a time
        LaunchMode = 'single',

        -- 95 fireworks, 1.2 seconds apart
        TotalShots = 95,
        ShotIntervalMs = 1200,

        -- Firework effects
        RenderDistance = 350.0,
        Scale = 1.0,
        Mode = 'builtin',
    },
}

-- Release-safe testing flag (read by optional debug handlers).
Config.Testing = Config.Testing or { Enabled = false }
