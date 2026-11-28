Config = {}
-- build the database tables automatically on start (set false and import the SQL file for a manual install)
Config.AutoDatabase = true

---------------------------------
-- general
---------------------------------
Config.StillItem      = 'moonshine_still'         -- usable item that places a still
Config.StillProp      = `mp001_p_mp_still02x`     -- still prop model
Config.MaxStills      = 2                         -- max stills per character
Config.MinStillDist   = 10.0                      -- min distance between any two stills
Config.InteractDist   = 3.0                       -- server side max distance for actions
Config.PlaceDist      = 5.0                       -- server side max distance between player and placed still
Config.SpawnDist      = 120.0                     -- stills only spawn as props within this distance of the player
Config.SyncDist       = 200.0                     -- the server only tells a player about stills within this distance (hides far still locations)
Config.MaxBatches     = 10                        -- hopper holds this many batches worth of each ingredient
Config.EmptyJug       = 'moonshine_jug_empty'     -- one empty jug is needed per bottle collected
Config.OutputCap      = 50                        -- max bottles the still can hold before it stops brewing
Config.TickInterval   = 15                        -- seconds between server brewing ticks
Config.ImagePath      = 'nui://rsg-inventory/html/images/'

-- while the still menu is open, block game controls but keep push-to-talk working
Config.AllowPushToTalkWhileOpen = true
Config.PushToTalkControls = {
    0x4BC9DABB, -- INPUT_PUSH_TO_TALK
}

-- fuel for the firebox: burnTime = seconds of brewing one item provides
-- fuel only burns while a batch is cooking; when it runs out the batch pauses
Config.Fuels = {
    { item = 'resource_wood', burnTime = 300 },
    { item = 'resource_coal', burnTime = 900 },
}
Config.MaxFuel        = 7200                      -- max seconds of fuel the firebox can hold

-- particle effects shown on the still while a batch is brewing (offsets are relative to the prop)
Config.BrewFx = {
    enabled = true,
    dict = 'core',
    effects = {
        { name = 'ent_amb_smoke_moon_still', offset = vector3(-0.4, 0.0, 1.6), scale = 1.0 },
        { name = 'ent_amb_fire_moon_still',  offset = vector3(-0.4, 0.0, 0.1), scale = 2.0 }, -- x = sideways, y = forward/back
    },
}

---------------------------------
-- recipes (time in seconds, real time - survives restarts)
---------------------------------
Config.Recipes = {
    {
        key = 'moonshine',
        label = 'Corn Moonshine',
        time = 600,
        ingredients = { 
            { item = 'corn', amount = 5 }, 
            { item = 'sugarcane', amount = 2 }, 
            { item = 'yeast', amount = 1 }, 
            { item = 'water', amount = 2 } },
        output = { item = 'moonshine', amount = 5 },
    },
    {
        key = 'moonshine_apple',
        label = 'Apple Moonshine',
        time = 900,
        ingredients = { 
            { item = 'apple', amount = 5 }, 
            { item = 'sugarcane', amount = 2 },
            { item = 'yeast', amount = 1 }, 
            { item = 'water', amount = 2 } },
        output = { item = 'moonshine_apple', amount = 5 },
    },
    {
        key = 'moonshine_blackberry',
        label = 'Blackberry Moonshine',
        time = 900,
        ingredients = { 
            { item = 'blackberry', amount = 5 }, 
            { item = 'sugarcane', amount = 2 },
            { item = 'yeast', amount = 1 }, 
            { item = 'water', amount = 2 } },
        output = { item = 'moonshine_blackberry', amount = 5 },
    },
    {
        key = 'moonshine_raspberry',
        label = 'Raspberry Moonshine',
        time = 900,
        ingredients = { 
            { item = 'raspberry', amount = 5 }, 
            { item = 'sugarcane', amount = 2 },
            { item = 'yeast', amount = 1 }, 
            { item = 'water', amount = 2 } },
        output = { item = 'moonshine_raspberry', amount = 5 },
    },
    {
        key = 'moonshine_peach',
        label = 'Peach Moonshine',
        time = 900,
        ingredients = { 
            { item = 'peach', amount = 5 }, -- will need to add peaches to farming
            { item = 'sugarcane', amount = 2 },
            { item = 'yeast', amount = 1 }, 
            { item = 'water', amount = 2 } },
        output = { item = 'moonshine_peach', amount = 5 },
    },
    {
        key = 'moonshine_plumb',
        label = 'Plum Moonshine',
        time = 900,
        ingredients = { 
            { item = 'herb_creek_plum', amount = 5 }, 
            { item = 'sugarcane', amount = 2 },
            { item = 'yeast', amount = 1 }, 
            { item = 'water', amount = 2 } },
        output = { item = 'moonshine_plumb', amount = 5 },
    },
    {
        key = 'moonshine_wildcider',
        label = 'Wild Cider Moonshine',
        time = 900,
        ingredients = { 
            { item = 'herb_wild_mint', amount = 2 },
            { item = 'apple', amount = 5 },
            { item = 'sugarcane', amount = 2 },
            { item = 'yeast', amount = 1 }, 
            { item = 'water', amount = 2 } },
        output = { item = 'moonshine_wildcider', amount = 5 },
    },
    {
        key = 'moonshine_currant',
        label = 'Sweet Currant Moonshine',
        time = 900,
        ingredients = { 
            { item = 'herb_black_current', amount = 3 },
            { item = 'herb_golden_currant', amount = 4 },
            { item = 'sugarcane', amount = 2 },
            { item = 'yeast', amount = 1 }, 
            { item = 'water', amount = 2 } },
        output = { item = 'moonshine_currant', amount = 5 },
    },
    {
        key = 'moonshine_applepie',
        label = 'Apple Crumb Moonshine',
        time = 900,
        ingredients = { 
            { item = 'herb_vanilla_orchid', amount = 2 },
            { item = 'apple', amount = 5 },
            { item = 'sugarcane', amount = 2 },
            { item = 'yeast', amount = 1 }, 
            { item = 'water', amount = 2 } },
        output = { item = 'moonshine_applepie', amount = 5 },
    },
    {
        key = 'moonshine_orange',
        label = 'Vanilla Orange Moonshine',
        time = 900,
        ingredients = { 
            { item = 'herb_vanilla_orchid', amount = 2 },
            { item = 'orange', amount = 5 },
            { item = 'sugarcane', amount = 2 },
            { item = 'yeast', amount = 1 }, 
            { item = 'water', amount = 2 } },
        output = { item = 'moonshine_orange', amount = 5 },
    },
    {
        key = 'moonshine_alaskan',
        label = 'Alaskan Moonshine',
        time = 900,
        ingredients = { 
            { item = 'herb_wintergreen_berry', amount = 2 },
            { item = 'lemon', amount = 5 },  -- will need to add lemons to farming
            { item = 'sugarcane', amount = 2 },
            { item = 'yeast', amount = 1 }, 
            { item = 'water', amount = 2 } },
        output = { item = 'moonshine_alaskan', amount = 5 },
    },
    {
        key = 'moonshine_american',
        label = 'American Moonshine',
        time = 900,
        ingredients = { 
            { item = 'herb_wintergreen_berry', amount = 2 },
            { item = 'corn', amount = 5 },
            { item = 'sugarcane', amount = 2 },
            { item = 'yeast', amount = 1 }, 
            { item = 'water', amount = 2 } },
        output = { item = 'moonshine_american', amount = 5 },
    },
}
