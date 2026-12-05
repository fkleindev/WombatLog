local ADDON, ns = ...
_G.WombatLog = ns
local L = ns.L

-- Which game client this is, from its interface number. Picks the matching
-- SpellData_<Flavor>.lua and the combat data source.
local INTERFACE = select(4, GetBuildInfo()) or 0
if INTERFACE >= 100000 then
    ns.FLAVOR = "retail"
elseif INTERFACE >= 50000 and INTERFACE < 60000 then
    ns.FLAVOR = "mists"
elseif INTERFACE >= 20000 and INTERFACE < 30000 then
    ns.FLAVOR = "tbc"
elseif INTERFACE >= 10000 and INTERFACE < 16000 then
    ns.FLAVOR = "vanilla"
else
    ns.FLAVOR = "forever" -- 16xxx, and the closest data for anything unknown
end
ns.isForever = ns.FLAVOR == "forever"
ns.isRetail = ns.FLAVOR == "retail"

-- Classic clients still hand addons the full combat log: exact sources, targets,
-- spell IDs and aura ends. Forever and Retail (Midnight rules) don't, so there the
-- feed is pieced together from UNIT_COMBAT and timing (Sources.lua).
ns.useCombatLog = false
if not ns.isForever and not ns.isRetail and CombatLogGetCurrentEventInfo then
    local probe = CreateFrame("Frame")
    ns.useCombatLog = pcall(probe.RegisterEvent, probe, "COMBAT_LOG_EVENT_UNFILTERED")
    pcall(probe.UnregisterAllEvents, probe)
end

ns.defaults = {
    appearance = {
        width = 270, rowHeight = 24, rowGap = 0,
        amountFont = "Fonts\\ARIALN.TTF", nameFont = "Fonts\\ARIALN.TTF",
        amountSize = 14, nameSize = 13, critSize = 25,
        outline = "",            -- "OUTLINE" | "THICKOUTLINE" | ""
        rowBgOpacity = 1,        -- 0 = rows fully transparent
        showIcons = true,
        showNames = true,        -- false: rows keep only flags and DoT tick counts next to the amount
        mirrorIncoming = true,   -- incoming rows right-aligned
        mirrorOutgoing = false,  -- outgoing rows right-aligned
        newestOnTop = true,
        ageDim = true,
        numberFormat = "short",  -- "full" | "short"
        header = { show = true, dps = true, hps = false, timer = true, totals = true, biggest = true },
        -- optional frame around the whole window; padding = gap to the content, bgOpacity = dark fill inside
        border = { enabled = false, color = { 0.35, 0.35, 0.35 }, size = 1, padding = 4, bgOpacity = 0 },
    },
    crit = {
        pop = true, popScale = 2, shine = true, flash = true,
        glow = true, iconBorder = true, tag = true,
    },
    colors = {
        crit      = { 1.00, 0.82, 0.18 },
        heal      = { 0.35, 1.00, 0.45 },
        healIn    = { 0.55, 1.00, 0.60 },
        taken     = { 1.00, 0.30, 0.25 },
        avoid     = { 0.70, 0.70, 0.70 },
        cast      = { 0.60, 0.80, 1.00 },
        buff      = { 1.00, 0.82, 0.20 },
        debuffIn  = { 0.78, 0.40, 1.00 },
        debuffOut = { 0.78, 0.40, 1.00 },
        fade      = { 0.55, 0.55, 0.55 },
        kill      = { 1.00, 0.55, 0.15 },
        schools = {
            [1] = { 1.00, 0.93, 0.80 }, [2] = { 1.00, 0.90, 0.50 }, [4] = { 1.00, 0.50, 0.00 },
            [8] = { 0.30, 1.00, 0.30 }, [16] = { 0.50, 1.00, 1.00 }, [32] = { 0.62, 0.52, 1.00 },
            [64] = { 1.00, 0.50, 1.00 },
        },
    },
    position = { x = -276, y = -266, scale = 1, alpha = 0.9, strata = "MEDIUM" },
    behaviour = {
        enabled = true,          -- false: the window stays hidden (stats and alerts keep running)
        visibility = "combat",   -- "combat" | "always"
        linger = 5, fadeIn = 0.25, fadeOut = 1.5,
        lines = 7,
        clearOnNewFight = true,  -- start every fight with an empty feed
        pinDots = true,          -- one pinned row per running DoT that counts its ticks up
        strict = true,           -- in groups, drop target hits that can't be matched to your swing/cast
        show = {
            damage = true, heal = true, avoid = true, taken = true, healIn = true, cast = true,
            buff = true, debuffIn = true, debuffOut = true, fade = true, kill = true,
        },
        minAmountOut = 0, minAmountIn = 0,
        hideNormalOut = false, hideNormalIn = false, -- only show crits for hits/heals
    },
}

ns.defaults.alerts = {
    visual = {
        enabled = true, heals = false, minAmount = 0, duration = 2, size = 35, scale = 1,
        showIcon = true, showName = true, glow = true,
        useCritColor = true, color = { 1.00, 0.82, 0.18 },
        font = "", nameFont = "", outline = "OUTLINE", -- "" font = the log window's
        x = -276, y = 1,
    },
    sound = {
        enabled = true, heals = false, minAmount = 0,
        sound = "wl:impact", channel = "Master", throttle = 0.05,
    },
}

ns.defaults.alerts.streak = { enabled = true, min = 2, escalatingSound = true }
ns.defaults.alerts.record = { banner = false, sound = false }

ns.defaults.stats = {
    summary = { enabled = true, duration = 5, scale = 1, x = 289, y = -268 },
    history = { enabled = true, keep = 30, minDuration = 3 },
    records = { enabled = true, minDpsDuration = 10 },
}

ns.defaults.procs = {
    enabled = true, list = {},
    sound = true, soundChoice = "wl:proc", channel = "Master",
    duration = 1.5, size = 30, scale = 1, showIcon = true, showName = true, glow = true,
    color = { 0.45, 0.85, 1.00 }, x = 0, y = 110,
}

-- shown as a lane inside the log window, under the header
ns.defaults.swing = {
    enabled = true, height = 7, offhand = true, ranged = true, showTime = true,
    color = { 0.95, 0.80, 0.30 }, offColor = { 0.60, 0.75, 1.00 }, rangedColor = { 0.50, 1.00, 0.50 },
}

-- personal resource display, under your character by default
ns.defaults.resources = {
    styleVersion = 2,
    enabled = true, visibility = "combatOrNotFull", fadeIn = 0.25, fadeOut = 0.5, alpha = 1,
    x = 0, y = -227, scale = 1, width = 200, spacing = 3,
    order = { "combo", "health", "power", "druidMana", "castbar" }, -- top to bottom
    -- thin border and gloss, with the log rows' dark fade behind each bar
    texture = "flat", gloss = true, bgStyle = "fade", bgOpacity = 0.3, border = true, smooth = true,
    health = { enabled = true, height = 20, classColor = false, color = { 0.00, 0.54, 0.11 },
               textLeft = "valuemax", textRight = "percent", textSize = 14 },
    power = { enabled = true, height = 18, typeColor = true, color = { 0.20, 0.50, 1.00 },
              textLeft = "valuemax", textRight = "percent", textSize = 12, countForVisibility = true,
              costMark = true, costColor = { 1.00, 1.00, 1.00 } }, -- what the spell you cast will take
    druidMana = { enabled = true, height = 3, color = { 0.00, 0.55, 1.00 } },
    combo = { enabled = true, height = 6, onlyWhenActive = false, ticks = true, color = { 1.00, 0.82, 0.18 },
              style = "squares",        -- "bar" | "squares" | "circles" | "diamonds"
              gap = 12,                 -- space between points (not for "bar")
              gradient = true, color2 = { 0.76, 0.24, 0.15 } }, -- last point's color with gradient
    castbar = { enabled = true, height = 18, icon = true, name = true, time = true, textSize = 12,
                color = { 0.94, 0.79, 0.15 }, uninterruptibleColor = { 0.60, 0.60, 0.60 },
                hideBlizzard = true },     -- the game's cast bar, while the display is on
}

-- pop-up when a mob you fought dies: XP counting up, XP bar, multi-kills, sound
ns.defaults.killAlert = {
    barVersion = 2,                    -- 2: the XP bar moved to the XP tracker, off here
    enabled = true, noXpKills = true,  -- also kills without XP (grey mobs, max level)
    showXP = true, showBar = false, showName = true, multiKill = true, duration = 4,
    sound = false, soundChoice = "wl:kill", channel = "Master", risingPitch = true,
    size = 35, scale = 1, color = { 0.72, 0.52, 1.00 }, x = -5, y = 220,
    font = "", nameFont = "", outline = "OUTLINE", -- "" font = the log window's
    bar = {
        width = 0, height = 8,          -- 0 = follows the text size
        texture = "blizzard", bgOpacity = 0.4, border = false,
        segments = 20,                  -- dividers like the game's XP bar (0 = none)
        useTextColor = true, color = { 0.72, 0.52, 1.00 },
        speed = 2,                      -- how fast the bar fills
        spark = true, gloss = false,
        gainFlash = false,              -- the part just gained lights up and fades
        glow = true,                    -- soft glow behind the bar while it fills
        rested = true,                  -- rested XP as a pale stretch after the fill
        percent = true,                 -- percent text on the bar
    },
}

-- the same pop-up for quests you turn in (size, fonts, position and time from killAlert)
ns.defaults.questAlert = {
    enabled = true, showName = true, color = { 1.00, 0.82, 0.18 },
    sound = false, soundChoice = "wl:xp", channel = "Master",
}

-- a timer while you take a flight path: two pins joined by an arc, your mount flying along it
ns.defaults.flightTimer = {
    enabled = true,
    tooltip = true,                 -- the flight time in the flight map's tooltips
    showArrival = true,             -- the time of day you arrive, under the time left
    mount = "auto",                 -- "auto" (by faction) | "gryphon" | "wyvern" | "bird"
    color = { 1.00, 0.82, 0.30 },   -- the destination, the route flown and the mount
    scale = 1, textSize = 13, font = "", nameFont = "", outline = "OUTLINE",
    x = 0, y = 260,
}

-- small XP bar hanging from the top edge, always shown; grows down when XP comes in
ns.defaults.xpTracker = {
    enabled = true, hideAtMax = true, showLevel = true,
    popScale = 1.5,                 -- size while XP comes in
    popHold = 2,                    -- seconds it stays big after the latest XP
    popText = true,                 -- "+342 XP" under the bar while big
    popSource = true,               -- where it came from after it: "+342 XP · Defias Thug"
    popTotal = true,                -- "12,345 / 20,000 XP" while open
    hoverOpen = true,               -- the mouse over it opens it, too
    scale = 1, width = 220, height = 8, textSize = 14,
    bgOpacity = 0.6,                -- the dark panel behind it
    color = { 0.72, 0.52, 1.00 },
    killColor = { 1.00, 0.25, 0.20 }, -- the fill and the "+XP" text for XP from kills
    x = 0, offset = 0,              -- offset: distance from the top edge
    font = "", outline = "OUTLINE", -- "" font = the log window's
    bar = {
        texture = "blizzard", bgOpacity = 0.5, border = true,
        segments = 20, speed = 3,
        spark = true, gloss = false, gainFlash = true, glow = true, rested = true, percent = true,
    },
    -- animation inside the bar while no XP comes in
    idle = {
        enabled = true, style = "waves", -- waves, stripes, rainbow, sparkle, shine, pulse, liquid
        speed = 1, strength = 0.5,
        wavelength = 60,                 -- px: the waves' length, the shine's width
        useBarColor = true, color = { 1, 1, 1 },
        extend = false,                  -- this animation across the whole bar, not just the fill
        empty = {                        -- the empty part's own animation
            enabled = false, style = "sparkle",
            speed = 1, strength = 0.4, wavelength = 60,
            useBarColor = true, color = { 1, 1, 1 },
        },
    },
}

-- a card when a quest moves on: all its objectives, the changed one lit, bars for counts
ns.defaults.questProgress = {
    enabled = true,
    anchor = "free",                -- "free" | "tracker" (hangs under the XP tracker)
    x = 560, y = 200,               -- free: the stack's top edge, from the screen center
    duration = 5, maxQuests = 3,
    bars = true,                    -- bars for "kill X" / "collect X" objectives
    dimUnchanged = true,            -- the other objectives a little darker
    completeBanner = true,          -- "Quest complete!" when the last objective is done
    delayInCombat = false,          -- hold the cards back until the fight is over
    hideBlizzardText = false,       -- the game's yellow "Kobold Vermin slain: 3/10"
    timedQuests = true,             -- quests with a time limit keep their card up, on top
    focusedQuest = false,           -- the quest you follow keeps its card up
    scale = 1, width = 260, textSize = 13, bgOpacity = 0.6,
    font = "", outline = "OUTLINE", -- "" font = the log window's
    highlightColor = { 1.00, 0.82, 0.18 },
    doneColor = { 0.35, 1.00, 0.45 },
    completeColor = { 1.00, 0.82, 0.18 },
    barColor = { 0.95, 0.65, 0.20 },
    sound = false, soundChoice = "wl:pluck",
    completeSound = false, completeSoundChoice = "kit:IG_QUEST_LIST_COMPLETE",
    channel = "Master",
    bar = {
        height = 6, texture = "blizzard", bgOpacity = 0.5, border = true,
        segments = true,            -- one segment per item, up to 20
        speed = 4, spark = true, gloss = false, gainFlash = true, glow = true,
        hideFull = true, hideDelay = 1.5, -- a full bar folds away after this, to save room
    },
}

-- a modern list of the quests you watch, in place of the game's quest tracker
ns.defaults.questTracker = {
    enabled = false,
    x = 790, y = 250,               -- the tracker's top edge (bottom edge when it grows up), from the screen center
    growUp = false,                 -- header at the bottom, quests stack upward from it
    compact = false,                -- one line per quest: objectives only for the focused one
    collapseInCombat = false,       -- folds up while you fight, opens again after
    bonus = true,                   -- Retail: world quests you watch, bonus objectives nearby
    items = true, itemSide = "left", itemSize = 30, -- buttons for quest items, beside it
    tooltip = true,
    maxHeight = 600,                -- px; quests past it are counted under the list
    scale = 1, width = 250, textSize = 12, bgOpacity = 0.55,
    font = "", outline = "OUTLINE",
    levelColors = true,             -- titles in the color of the quest's difficulty
    showLevel = false,              -- "[12]" in front of the title
    titleColor = { 1.00, 0.82, 0.18 },
    focusColor = { 0.35, 0.75, 1.00 },
    highlightColor = { 1.00, 0.82, 0.18 },
    doneColor = { 0.35, 1.00, 0.45 },
    barColor = { 0.95, 0.65, 0.20 },
    bar = {
        height = 4, texture = "blizzard", bgOpacity = 0.5, border = true, segments = false,
        speed = 4, spark = true, gloss = false, gainFlash = true, glow = false,
    },
}

-- items your quests still need that aren't quest items: marked in the bags
ns.defaults.questItems = {
    enabled = true,
    sellGuard = true,               -- at a merchant, ask before one is sold
    tooltip = true,                 -- the quest in the item's tooltip
    style = "both",                 -- "both" | "border" | "icon"
    color = { 1, 0.82, 0 },         -- the glow around the slot
    pulse = false,                  -- the glow fades in and out
    iconScale = 1.3,                -- the quest icon, against its old size
}

-- bags as items: their number of slots and what kind of bag on their icon
ns.defaults.bagSlots = {
    enabled = true,
    count = true,                   -- the number of slots
    typeIcon = true,                -- special bags: an icon of what they take
    colorByType = true,             -- the number in the kind's colour
    bagBar = true,                  -- also on the bag bar and the bank's bag slots
    size = 1,
}

-- quest objects glitter again (Forever): the game's own sparkle and an effect of ours
ns.defaults.sparkle = {
    native = true,                  -- the game's hidden loot sparkle
    enabled = true,                 -- our effect on the interaction target
    quest = true, loot = true, herb = true, ore = true,
    hideInCombat = true,
    style = "sparkle",              -- "sparkle" | "glow" | "icon" | "beam"
    size = 1, alpha = 0.9, speed = 1, count = 8, -- the "normal" preset
    offset = -45,                   -- px from the nameplate down to the object
    colors = {
        quest = { 1.00, 0.86, 0.45 },
        loot = { 0.85, 0.92, 1.00 },
        herb = { 0.45, 1.00, 0.45 },
        ore = { 1.00, 0.62, 0.30 },
    },
}

-- nameplates of our own in place of the game's
ns.defaults.nameplates = {
    enabled = false,
    hostile = true, friendly = true,
    friendlyNameOnly = false,       -- allies: just the name
    motion = "game",                -- "game" (leave it) | "stack" | "overlap"
    width = 120, healthHeight = 10, castHeight = 8, textSize = 9,
    -- look
    texture = "flat", radius = 3,
    border = true, borderSize = 1, borderColor = { 0, 0, 0 }, borderOpacity = 1,
    bgColor = { 0, 0, 0 }, bgOpacity = 0.55, shadow = true, shadowOpacity = 0.4,
    healthColor = "reaction",       -- "reaction" | "class" (players; others by reaction) | "custom"
    customColor = { 0.20, 0.80, 0.30 },
    -- by reaction, allied players aren't green: blue, and only your party green
    friendlyPlayerColor = { 0.25, 0.50, 1.00 }, partyColor = { 0.20, 0.80, 0.30 },
    -- texts and icons
    name = true, nameInBar = false, nameColor = "white", -- "white" | "reaction" | "class"
    healthText = "percent", level = true, ornament = true, raidIcon = true,
    -- cast bar
    castbar = true, castIcon = true, castName = true, castTime = true,
    castColor = { 1.00, 0.70, 0.20 }, castLockedColor = { 0.60, 0.60, 0.65 },
    -- auras: yours on the unit, plus others listed; listed ones can be left out too
    auras = true, auraSize = 20, maxAuras = 6, auraTimer = true,
    auraSource = "auto",            -- "auto" | "ours" | "game" (the game's own aura row)
    auraAllHostile = false, auraAllFriendly = false, -- everyone's, not only yours
    auraAlways = {}, auraNever = {}, -- spell names or IDs
    -- the target
    targetGlow = true, targetGlowColor = { 1.00, 1.00, 1.00 }, targetScale = 1.15,
    -- threat: safe / warning / danger, turned around for tanks
    threat = true, threatRole = "auto", -- "auto" | "tank" | "dps"
    threatSafe = { 0.25, 0.75, 0.35 }, threatWarn = { 1.00, 0.65, 0.10 }, threatDanger = { 1.00, 0.20, 0.15 },
    -- a mark where the execute range begins, and its color below it
    execute = false, executeAt = 0.2, executeColor = { 1.00, 0.85, 0.20 },
    quest = true,                   -- a mark on mobs your quests need
    anim = { damage = true, heal = true, smooth = true, lowHealth = false, lowAt = 0.3 },
}

-- a mark on nameplates: in range of your spell or not; enemies and allies each have their own
ns.defaults.rangeIndicator = {
    enabled = false,
    hostile = true, friendly = true,
    friendlyPlayersOnly = true,     -- allies: only players, not friendly NPCs
    combatOnly = false,
    show = "both",                  -- "both" | "out" (only out of range) | "in" (only in range)
    spells = {},                    -- [class] = { hostile = "585" | "Smite" | "none", friendly = ... }; nil = automatic
    style = "dot",                  -- "dot" | "icon" (the spell's icon, grey out of range)
    size = 10, alpha = 1, glow = false,
    side = "left", dx = -4, dy = 0, -- where on the plate's health bar
    inColor = { 0.30, 1.00, 0.35 }, outColor = { 1.00, 0.25, 0.20 },
}

-- a ring at the mouse cursor that runs down during the global cooldown
ns.defaults.gcd = {
    enabled = false,
    combatOnly = false,
    size = 40, thickness = "normal", alpha = 1,  -- thickness: "thin" | "normal" | "thick"
    fill = false,                   -- false: the ring runs empty; true: it fills up
    background = true,              -- the full ring, faint, behind it
    color = { 1, 1, 1 },
    queue = true,                   -- other color in the spell queue window
    queueColor = { 0.30, 1.00, 0.35 },
    dx = 0, dy = 0,                 -- offset from the cursor
}

ns.defaults.session = { enabled = true, headerLine = true }
ns.defaults.minimap = { enabled = true, angle = 200 }

-- the game's chat windows in our look
ns.defaults.chat = {
    enabled = false,
    -- look
    radius = 6, padding = 6, border = true, borderSize = 1, borderColor = { 0, 0, 0 }, borderOpacity = 1,
    bgColor = { 0, 0, 0 }, bgOpacity = 0.45, shadow = true, shadowOpacity = 0.4,
    tabs = true, accentColor = { 1.00, 0.82, 0.20 }, -- the mark under the active tab, new message glow
    editBox = true,                 -- the input box in our look, below the window
    hideButtons = true,             -- the game's buttons go; a menu button and a jump to the newest line
    -- fading
    fade = true, fadeTime = 30, fadeAlpha = 0, -- text and panel fade after that many seconds
    -- messages
    shortChannels = true, timestamps = true, timeFormat = "%H:%M",
    classColors = true, level = true, urls = true,
    mention = true, mentionColor = { 1.00, 0.55, 0.20 }, mentionSound = false, mentionSoundChoice = "wl:bell",
    whisperSound = true, whisperSoundChoice = "wl:doubleping",
    historyKeys = true,             -- arrow keys page through what you sent, no Alt needed
}

-- the game's tooltips in our look
ns.defaults.tooltips = {
    enabled = false,
    -- look
    radius = 6, border = true, borderSize = 1, borderColor = { 0, 0, 0 }, borderOpacity = 1,
    bgColor = { 0, 0, 0 }, bgOpacity = 0.8, shadow = true, shadowOpacity = 0.5,
    font = "", textSize = 12,       -- "" font = the game's; textSize: the lines' (title +2, small -2)
    qualityBorder = true,           -- items: the border in their quality's color (uncommon and up)
    ids = false,                    -- item and spell IDs at the bottom
    -- units
    classNames = true,              -- the name in class color (players) or reaction color
    classBorder = true,             -- the border in that color, too
    healthBar = true, texture = "flat", barHeight = 10, healthText = "percent",
    target = true,                  -- "Target: name", ">> YOU <<" when it's you
    guildRank = true,               -- "<Guild> Rank", your own guild in green
    ornament = true,                -- the unit frames' ornament for elite, rare and boss mobs
    -- where: "fixed" (our anchor, x, y from the screen center) | "game" (the game's spot)
    anchor = "fixed", x = 860, y = -400,
    cursorWorld = false,            -- at the cursor for what's in the world (units, objects)
}

-- a minimap of our own in place of the game's
ns.defaults.map = {
    enabled = false,
    shape = "square",               -- "square" (rounded corners) | "round"
    size = 190, scale = 1,           -- x, y: the frame's center from the screen center once moved;
                                     -- until then it sits in the top right corner like the game's
    -- look
    radius = 8, border = true, borderSize = 2, borderColor = { 0, 0, 0 }, borderOpacity = 1,
    shadow = true, shadowOpacity = 0.5,
    pillColor = { 0, 0, 0 }, pillOpacity = 0.55, -- behind the zone name, clock, coordinates and buttons
    textSize = 12,
    -- info
    zone = true, zoneColor = "pvp", -- "pvp" (like the game's) | "white"
    coords = true, coordsDecimals = 1,
    clock = true, clockServer = false, clock24 = true,
    -- status and zoom
    iconSize = 20, mail = true, tracking = true, queue = true, difficulty = true, calendar = true,
    zoomButtons = true, autoZoom = true, autoZoomDelay = 10,
    -- the other addons' buttons
    collect = true, buttonLook = true,
    drawer = "toggle",              -- "toggle" (opens on a click) | "bar" (always there)
    drawerSide = "left",            -- "left" | "right" | "bottom"
    columns = 5, buttonSize = 26,
    anim = { fadeIn = true, mailPulse = true, combatGlow = true },
    combatGlowColor = { 1.00, 0.25, 0.20 },
}

-- changes to Blizzard's own UI; the defaults leave it as it is
ns.defaults.blizzard = {
    hideXPBar = false,          -- while you level, where the spot also holds the reputation
    hideQuestTracker = false,   -- the game's list of watched quests
    actionBars = {
        enabled = false,        -- flat buttons with a thin border
        hideArt = false,        -- the gryphons and the bar's background
        hotkeys = true, macroNames = true,
        bags = false, micro = false,  -- the bag bar and the micro menu, too (need enabled)
        -- the look of each button (needs enabled)
        button = {
            radius = 0,                   -- % of the button, 0..50 (50 = round)
            zoom = 0.08,                  -- icon edge trimmed off
            border = true, borderSize = 1, borderColor = { 0, 0, 0 }, borderOpacity = 1,
            bgColor = { 0, 0, 0 }, bgOpacity = 0.45,
            hoverColor = { 1, 1, 1 }, hoverOpacity = 0.15,
            pushedColor = { 0, 0, 0 }, pushedOpacity = 0.4,
            checkedColor = { 1, 0.82, 0 }, checkedOpacity = 0.35,
            shadow = false, shadowOpacity = 0.6,
        },
        -- a panel behind each bar (needs enabled)
        bar = {
            enabled = false,
            padding = 4, radius = 6,      -- px
            bgColor = { 0, 0, 0 }, bgOpacity = 0.5,
            border = true, borderSize = 1, borderColor = { 0, 0, 0 }, borderOpacity = 1,
            shadow = false, shadowOpacity = 0.6,
        },
        anim = {
            hover = false,                -- the hover light fades in and out
            press = false,                -- the icon dips in when the button is used (click or key)
            cooldown = false,             -- a flash when a cooldown longer than the global one ends
        },
    },
    -- modern player, pet and target frames drawn over Blizzard's (which keep working)
    unitFrames = {
        enabled = false,
        portrait = "round",               -- "round" | "square" | "none"
        portraitRadius = 20,              -- % of the side, for "square"
        texture = "flat",
        radius = 4,                       -- px, the panel behind the bars
        border = true, borderSize = 1, borderColor = { 0, 0, 0 }, borderOpacity = 1,
        bgColor = { 0, 0, 0 }, bgOpacity = 0.55,
        shadow = true, shadowOpacity = 0.5,
        healthColor = "class",            -- "class" | "reaction" | "green" | "custom"
        customColor = { 0.20, 0.80, 0.30 },
        names = true, healthText = "percent", powerText = "none", textSize = 11,
        player = { enabled = true, width = 140, healthHeight = 20, powerHeight = 8, portraitSize = 52, x = 0, y = 0 },
        pet = { enabled = true, width = 72, healthHeight = 11, powerHeight = 5, portraitSize = 32, x = 0, y = 0 },
        target = { enabled = true, width = 140, healthHeight = 20, powerHeight = 8, portraitSize = 52, x = 0, y = 0 },
        targettarget = { enabled = true, width = 66, healthHeight = 10, powerHeight = 4, portraitSize = 28, x = 0, y = 0 },
        focus = { enabled = true, width = 120, healthHeight = 18, powerHeight = 7, portraitSize = 46, x = 0, y = 0 },
        -- the party: smaller than your own frame, like the game's, unless sameAsPlayer
        -- (then your frame's bars and portrait); spacing: px between the members' frames
        party = { enabled = true, width = 100, healthHeight = 14, powerHeight = 6, portraitSize = 38, x = 0, y = 0,
            sameAsPlayer = false, spacing = 12, fade = true, fadeAlpha = 0.5, preview = false },
        partypet = { enabled = true, width = 60, healthHeight = 9, powerHeight = 4, portraitSize = 24, x = 0, y = 0 },
        -- an ornament around the portrait of elite, rare and boss units
        elite = {
            enabled = true, shine = true, glow = true,
            shineSpeed = 1, shineStrength = 1, -- the glint: how fast it runs, how bright it is
            outline = false, -- a thin rim around every ornament, in each kind's outline color
            eliteOutlineColor = { 0.04, 0.03, 0.02 }, rareOutlineColor = { 0.04, 0.03, 0.02 },
            rareEliteOutlineColor = { 0.04, 0.03, 0.02 }, bossOutlineColor = { 0.04, 0.03, 0.02 },
            selfOutlineColor = { 0.04, 0.03, 0.02 },
            -- each kind's style: "wings" | "dragon" | "laurel" | "crown" | "flames" | "rays"
            eliteStyle = "wings", rareStyle = "wings", rareEliteStyle = "wings", bossStyle = "wings",
            eliteColor = { 1.00, 0.78, 0.25 }, rareColor = { 0.78, 0.85, 1.00 },
            rareEliteColor = { 0.60, 0.80, 1.00 }, bossColor = { 1.00, 0.30, 0.20 },
            -- your own frame's ornament, set apart from the kinds: "none" or a style
            selfStyle = "none", selfColor = { 1.00, 0.78, 0.25 }, selfGlow = false,
        },
        anim = {
            damage = true,                -- lost health stays a moment, then runs after the bar
            heal = true,                  -- the part healed flashes
            lowHealth = true, lowAt = 0.3, -- the border pulses red below this
            targetChange = true,          -- a new target slides and fades in
            combat = true,                -- a soft glow while the unit is in combat
            hit = true,                   -- the portrait shakes and flashes red when hit
            smooth = true,                -- the bars glide to new values
            -- your power bar marks what the spell you cast will take
            costMark = true, costColor = { 1.00, 1.00, 1.00 },
        },
    },
}

-- icons for spells that want attention: usable now (Riposte) or a buff to refresh
ns.defaults.reminders = {
    enabled = true, combatOnly = true,
    refreshAt = 1,              -- buff reminders also show when less than this is left (0 = only when missing)
    debuffRefreshAt = 1,        -- the same for debuffs on your target
    list = {},                  -- { spell = "Riposte" or "14251", mode = "usable" | "buff" | "debuff" }
    sound = false, soundChoice = "wl:woodblock", channel = "Master", -- each reminder can pick its own, too
    size = 40, scale = 1, spacing = 12, showName = false, glow = true,
    animate = true,             -- pop in with flash, sweep and burst; shrink away; glide into place
    color = { 1.00, 0.82, 0.18 }, x = -3, y = -159,
}

ns.fight = { active = false, start = 0, stop = nil, damage = 0, healing = 0, taken = 0 }
ns.locked = true

-- School bitmask -> display name
ns.SCHOOL_NAMES = {
    [1] = "Physical", [2] = "Holy", [4] = "Fire", [8] = "Nature",
    [16] = "Frost", [32] = "Shadow", [64] = "Arcane",
}

-- Shared by both combat sources (Sources.lua, CombatLog.lua)
local ICONS = "Interface\\Icons\\"
ns.ICONS = {
    melee = ICONS .. "INV_Sword_04", taken = ICONS .. "Ability_Warrior_DefensiveStance",
    heal = ICONS .. "Spell_Holy_Heal", pet = ICONS .. "Ability_Hunter_BeastTaming",
    spell = ICONS .. "Spell_Nature_StarFall", kill = ICONS .. "Ability_Rogue_Eviscerate",
}
-- miss type -> row tag, for your attacks and for attacks on you
ns.AVOID_OUT = {
    MISS = "MISS", DODGE = "DODGE", PARRY = "PARRY", BLOCK = "BLOCK", RESIST = "RESIST",
    IMMUNE = "IMMUNE", EVADE = "EVADE", DEFLECT = "DEFLECT", REFLECT = "REFLECT", ABSORB = "ABSORB",
}
ns.AVOID_IN = {
    MISS = "MISSED", DODGE = "DODGED", PARRY = "PARRIED", BLOCK = "BLOCKED", RESIST = "RESISTED",
    IMMUNE = "IMMUNE", EVADE = "EVADED", DEFLECT = "DEFLECTED", REFLECT = "REFLECTED", ABSORB = "ABSORBED",
}

---------------------------------------------------------------------------
-- Helpers
---------------------------------------------------------------------------

-- Forever (Midnight rules) hands out "secret" values that error on compare/math.
function ns.Safe(v)
    if v == nil then return nil end
    if issecretvalue and issecretvalue(v) then return nil end
    return v
end

function ns.SafeTable(t)
    if type(t) ~= "table" then return nil end
    if issecrettable and issecrettable(t) then return nil end
    return t
end

-- A game format string ("%s dies, you gain %d experience.") as a Lua pattern that
-- captures its placeholders, anchored at the start.
function ns.FormatToPattern(fmt)
    fmt = fmt:gsub("%.$", "")
    -- mark the placeholders (also numbered ones like %1$s), escape the rest, then
    -- turn the marks into captures
    fmt = fmt:gsub("%%%d%$s", "\001"):gsub("%%%d%$d", "\002")
    fmt = fmt:gsub("%%s", "\001"):gsub("%%d", "\002")
    fmt = fmt:gsub("([%%%(%)%.%+%-%*%?%[%]%^%$])", "%%%1")
    fmt = fmt:gsub("\001", "(.-)"):gsub("\002", "(%%d+)")
    return "^" .. fmt
end

function ns.Print(msg)
    DEFAULT_CHAT_FRAME:AddMessage("|cff7fd1ffWombatUI|r: " .. msg)
end

function ns.Short(n)
    if n >= 1e6 then return string.format("%.2fm", n / 1e6) end
    if n >= 1e4 then return string.format("%.1fk", n / 1e3) end
    return tostring(math.floor(n + 0.5))
end

function ns.Full(n)
    n = math.floor(n + 0.5)
    if BreakUpLargeNumbers then return BreakUpLargeNumbers(n) end
    return tostring(n)
end

function ns.IsSecret(v)
    return issecretvalue ~= nil and issecretvalue(v) == true
end

-- The name a unit's frame shows. On Forever players have a surname, which
-- UnitName hands back where other clients put the realm; it's added there. A
-- secret name goes back as it is (straight to SetText).
function ns.UnitDisplayName(unit)
    local name, second = UnitName(unit)
    if ns.isForever and not ns.IsSecret(name) and type(name) == "string" then
        second = ns.Safe(second)
        if type(second) == "string" and second ~= "" then return name .. " " .. second end
    end
    return name
end

-- ns.Short's steps for the client's AbbreviateNumbers, which (unlike Lua) may round
-- a secret number: 8.333 -> "8", 12345 -> "12.3k", 1234567 -> "1.23m". Without the
-- last step it hands small values back unrounded (8,3333333 for a secret DPS).
-- Value shown = floor(v / significandDivisor) / fractionDivisor.
local ABBREV_OPTIONS = {
    breakpointData = {
        { breakpoint = 1e6, abbreviation = "m", significandDivisor = 1e4, fractionDivisor = 100, abbreviationIsGlobal = false },
        { breakpoint = 1e4, abbreviation = "k", significandDivisor = 100, fractionDivisor = 10, abbreviationIsGlobal = false },
        { breakpoint = 0, abbreviation = "", significandDivisor = 1, fractionDivisor = 1, abbreviationIsGlobal = false },
    },
}

-- A secret number as a short string (secret in, secret out), or nil.
local function secretShort(v)
    if AbbreviateNumbers then
        local ok, s = pcall(AbbreviateNumbers, v, ABBREV_OPTIONS)
        if ok then return s end
    end
    -- no options support: a rounded integer
    if C_StringUtil and C_StringUtil.RoundToNearestString then
        local ok, s = pcall(C_StringUtil.RoundToNearestString, v)
        if ok then return s end
    end
end

-- Puts prefix .. amount on a font string. Since the Forever release UNIT_COMBAT
-- amounts are secret: no math, compares or truth tests, but the client's formatters
-- and SetFormattedText still draw them. full: thousands separators instead of "12.3k".
function ns.SetAmountText(fs, prefix, v, full)
    prefix = prefix or ""
    if not ns.IsSecret(v) then
        if type(v) ~= "number" then v = 0 end
        fs:SetText(prefix .. (full and ns.Full(v) or ns.Short(v)))
        return
    end
    local s
    if full and BreakUpLargeNumbers then
        local ok, r = pcall(BreakUpLargeNumbers, v)
        if ok then s = r end
    else
        s = secretShort(v)
    end
    -- a nil result makes SetFormattedText fail, which falls through to "%d"
    if pcall(fs.SetFormattedText, fs, "%s%s", prefix, s) then return end
    if not pcall(fs.SetFormattedText, fs, "%s%d", prefix, v) then fs:SetText(prefix .. "?") end
end

-- The same as a string for a longer line (secret in, secret out), "-" when missing.
function ns.AmountString(v)
    if not ns.IsSecret(v) then
        return type(v) == "number" and ns.Short(v) or "-"
    end
    return secretShort(v) or "?"
end

function ns.CopyTable(t)
    if type(t) ~= "table" then return t end
    local c = {}
    for k, v in pairs(t) do c[k] = ns.CopyTable(v) end
    return c
end

-- Adds every key of src that dst lacks, recursing into nested tables.
local function fillDefaults(dst, src)
    for k, v in pairs(src) do
        if dst[k] == nil then
            dst[k] = ns.CopyTable(v)
        elseif type(v) == "table" and type(dst[k]) == "table" then
            fillDefaults(dst[k], v)
        end
    end
end

local spellCache = {}

-- Cached { name, icon } for a spell ID, or nil while the client is still loading it.
function ns.SpellInfo(id)
    id = ns.Safe(id)
    if not id then return nil end
    local cached = spellCache[id]
    if cached then return cached end
    local info = C_Spell and C_Spell.GetSpellInfo and C_Spell.GetSpellInfo(id)
    info = ns.SafeTable(info)
    local name = info and ns.Safe(info.name)
    if name then
        cached = { name = name, icon = ns.Safe(info.iconID) or ns.Safe(info.originalIconID) or 134400 }
        spellCache[id] = cached
        return cached
    end
    if not (C_Spell and C_Spell.GetSpellInfo) and GetSpellInfo then
        -- older API (some Classic clients)
        local n, _, icon = GetSpellInfo(id)
        if n then
            cached = { name = n, icon = icon or 134400 }
            spellCache[id] = cached
            return cached
        end
    end
    if C_Spell and C_Spell.RequestLoadSpellData then
        C_Spell.RequestLoadSpellData(id)
    end
    return nil
end

---------------------------------------------------------------------------
-- Events: every registration gets its own frame, so several modules can listen
-- to the same event (also unit events with different units)
---------------------------------------------------------------------------

-- Registers fn for event; extra args make it a unit event. Returns false if the
-- client refuses the event (some are restricted or missing on Forever).
function ns.Listen(event, fn, ...)
    local f = CreateFrame("Frame")
    f:SetScript("OnEvent", function(_, _, ...) fn(...) end)
    local ok
    if select("#", ...) > 0 then
        ok = pcall(f.RegisterUnitEvent, f, event, ...)
    else
        ok = pcall(f.RegisterEvent, f, event)
    end
    return ok
end

---------------------------------------------------------------------------
-- Profiles
---------------------------------------------------------------------------

local Profiles = {}
ns.Profiles = Profiles
local charKey

-- Pushes the active settings to the window, and to the panel when refreshPanel is set.
function ns.ApplyAll(refreshPanel)
    ns.Display:ApplySettings()
    ns.Alerts:Apply()
    ns.Report:Apply()
    ns.Resources:Apply()
    ns.Minimap:Apply()
    ns.Reminders:Apply()
    ns.KillAlert:Apply()
    ns.XPTracker:Apply()
    ns.QuestProgress:Apply()
    ns.QuestTracker:Apply()
    ns.QuestItems:Apply()
    ns.BagSlots:Apply()
    ns.Sparkle:Apply()
    ns.RangeIndicator:Apply()
    ns.GCD:Apply()
    ns.FlightTimer:Apply()
    ns.BlizzardUI:Apply()
    ns.UnitFrames:Apply()
    ns.Nameplates:Apply()
    ns.MinimapFrame:Apply()
    ns.Chat:Apply()
    ns.Tooltips:Apply()
    if refreshPanel and ns.Config then ns.Config:RefreshAll() end
end

local function activate()
    local name = WombatLogDB.chars[charKey]
    if not WombatLogDB.profiles[name] then
        name = "Default"
        WombatLogDB.profiles.Default = WombatLogDB.profiles.Default or {}
        WombatLogDB.chars[charKey] = name
    end
    ns.db = WombatLogDB.profiles[name]
    -- profiles saved with the first resource display look get the new default look once
    local r = ns.db.resources
    local oldLook = r and r.styleVersion == nil
    -- profiles from before the XP tracker: the kill alert's bar goes off once
    local k = ns.db.killAlert
    if k and k.barVersion == nil then
        k.showBar, k.barVersion = false, 2
    end
    -- your own ornament used to borrow a kind's style and color: it keeps them
    local uf = ns.db.blizzard and ns.db.blizzard.unitFrames
    local E = uf and uf.elite
    if E and E.self ~= nil then
        local kinds = { elite = "elite", rare = "rare", rareelite = "rareElite", boss = "boss" }
        local kind = kinds[E.self]
        if kind and E.selfStyle == nil then
            E.selfStyle = E[kind .. "Style"] or "wings"
            E.selfColor = E[kind .. "Color"] and ns.CopyTable(E[kind .. "Color"]) or nil
            E.selfGlow = E.glow ~= false and E.self ~= "elite" or nil
        end
        E.self = nil
    end
    -- one outline color for every ornament became one per kind: each keeps it
    if E and E.outlineColor then
        for _, kind in ipairs({ "elite", "rare", "rareElite", "boss", "self" }) do
            if E[kind .. "OutlineColor"] == nil then
                E[kind .. "OutlineColor"] = ns.CopyTable(E.outlineColor)
            end
        end
        E.outlineColor = nil
    end
    fillDefaults(ns.db, ns.defaults)
    if oldLook then
        local D = ns.defaults.resources
        for _, k in ipairs({ "width", "spacing", "texture", "gloss", "bgStyle", "bgOpacity", "border" }) do
            r[k] = D[k]
        end
        for _, bar in ipairs({ "health", "power", "druidMana", "combo", "castbar" }) do
            r[bar].height = D[bar].height
            r[bar].textSize = D[bar].textSize
        end
        r.power.textRight = D.power.textRight
    end
end

-- Turns the pre-profile flat save into the Default profile.
local function migrate(old)
    local p = {}
    if old.point == "CENTER" or old.point == nil then
        p.position = { x = old.x, y = old.y, scale = old.scale }
    else
        p.position = { scale = old.scale }
    end
    p.behaviour = { lines = old.lines, strict = old.strict, linger = old.linger }
    if old.auras == false then
        p.behaviour.show = { buff = false, debuffIn = false, debuffOut = false, fade = false }
    end
    return { profiles = { Default = p }, chars = {} }
end

function Profiles.List()
    local list = {}
    for name in pairs(WombatLogDB.profiles) do list[#list + 1] = name end
    table.sort(list)
    return list
end

function Profiles.Current()
    return WombatLogDB.chars[charKey]
end

function Profiles.Set(name)
    if not WombatLogDB.profiles[name] then return false end
    WombatLogDB.chars[charKey] = name
    activate()
    ns.ApplyAll(true)
    return true
end

function Profiles.New(name, copyFrom)
    name = name and strtrim(name) or ""
    if name == "" or WombatLogDB.profiles[name] then return false end
    local source = copyFrom and WombatLogDB.profiles[copyFrom]
    WombatLogDB.profiles[name] = source and ns.CopyTable(source) or {}
    return Profiles.Set(name)
end

function Profiles.Delete(name)
    if name == Profiles.Current() or not WombatLogDB.profiles[name] then return false end
    WombatLogDB.profiles[name] = nil
    -- other characters on this profile fall back to Default on their next login
    return true
end

function Profiles.Reset()
    wipe(ns.db)
    activate()
    ns.ApplyAll(true)
end

---------------------------------------------------------------------------
-- Fight lifecycle
---------------------------------------------------------------------------

function ns.Elapsed()
    local f = ns.fight
    if f.start == 0 then return 0 end
    return (f.stop or GetTime()) - f.start
end

function ns.AddStat(key, amount)
    if ns.fight.active and amount and amount > 0 then
        ns.fight[key] = ns.fight[key] + amount
    end
end

-- The first hits of a pull can arrive before the game flags you as in combat.
-- They wait here for a moment and join the fight if one starts.
local PREFIGHT = 2
local preFight = {}

local function rememberPreFight(e)
    if ns.testing then return end
    local now = GetTime()
    if not e.preAt then
        while preFight[1] and now - preFight[1].preAt > PREFIGHT do table.remove(preFight, 1) end
        e.preAt = now
        preFight[#preFight + 1] = e
    end
end

-- Puts an entry into the feed, through the behaviour filters.
local function pushRow(entry)
    local b = ns.db.behaviour
    if entry.tick and not entry.dim and b.pinDots then
        -- every tick goes into its DoT's row, so the amount filters would falsify the counts
        if b.show[entry.kind] then ns.Display:Push(entry) end
    elseif ns.ShouldShow(entry) then
        ns.Display:Push(entry)
    end
end

-- Counts and shows the buffered opener in the fight that just started.
local function replayPreFight(cleared)
    local f, now = ns.fight, GetTime()
    for _, e in ipairs(preFight) do
        if not ns.testing and now - e.preAt <= PREFIGHT then
            f.start = math.min(f.start, e.preAt)
            if e.preOut then ns.Stats:Outgoing(e) end
            if e.kind == "taken" then ns.AddStat("taken", e.amount) end
            if e.preRow and (cleared or not e.preShown) then pushRow(e) end
        end
        e.preAt, e.preOut, e.preRow, e.preShown = nil, nil, nil, nil
    end
    wipe(preFight)
end

function ns.StartFight()
    local f = ns.fight
    if f.active then return end
    if ns.lingerTimer then ns.lingerTimer:Cancel(); ns.lingerTimer = nil end
    ns.Display:EndPreviewRows() -- the fight goes into the log, not between the settings' sample rows
    f.active, f.start, f.stop = true, GetTime(), nil
    f.damage, f.healing, f.taken = 0, 0, 0
    f.top = nil
    ns.Stats:StartFight()
    ns.Report:HideSummary()
    local cleared = ns.db.behaviour.clearOnNewFight
    if cleared then ns.Display:Clear() end
    ns.lingering = false
    replayPreFight(cleared)
    ns.Display:UpdateVisibility()
end

function ns.EndFight()
    local f = ns.fight
    if not f.active then return end
    f.active, f.stop = false, GetTime()
    ns.Stats:FinishFight()
    ns.lingering = true
    ns.Display:UpdateHeader()
    if ns.lingerTimer then ns.lingerTimer:Cancel() end
    ns.lingerTimer = C_Timer.NewTimer(ns.db.behaviour.linger, function()
        ns.lingerTimer = nil
        ns.lingering = false
        ns.Display:UpdateVisibility()
    end)
end

local HIT_KINDS = { damage = true, heal = true, taken = true, healIn = true }

-- Applies the behaviour filters. Stats are counted before this, so hidden rows still add to DPS/HPS.
function ns.ShouldShow(e)
    local b = ns.db.behaviour
    if not b.show[e.kind] then return false end
    if (e.amount or e.secret) and HIT_KINDS[e.kind] then
        local minAmount, hideNormal
        if e.dir == "in" then
            minAmount, hideNormal = b.minAmountIn, b.hideNormalIn
        else
            minAmount, hideNormal = b.minAmountOut, b.hideNormalOut
        end
        -- a secret amount (Forever) can't be compared: only the crit filter applies
        if e.amount and e.amount < minAmount then return false end
        if hideNormal and not e.crit then return false end
    end
    return true
end

-- Starts the fight if the first event arrives before PLAYER_REGEN_DISABLED,
-- also while the last fight is still lingering.
local function ensureFight()
    if ns.fight.active then return true end
    if ns.Safe(UnitAffectingCombat("player")) then
        ns.StartFight()
        return true
    end
    return false
end

-- Every outgoing damage/heal/avoid entry that is yours, before any log filters:
-- stats, streaks and records first, then the crit/record alerts.
function ns.OnOutgoing(e)
    if not ensureFight() then
        e.preOut = true
        rememberPreFight(e)
    end
    ns.Stats:Outgoing(e)
    if e.crit or e.record then ns.Alerts:OnHit(e) end
end

-- Entry point for everything that wants a row in the feed.
function ns.Emit(entry)
    if not ensureFight() then
        entry.preRow = true
        rememberPreFight(entry)
        -- after a fight the feed stays open for late rows; otherwise wait for the fight
        if not ns.lingering then return end
        entry.preShown = true
    end
    pushRow(entry)
end

---------------------------------------------------------------------------
-- Sample data: /wl test and the settings preview
---------------------------------------------------------------------------

local I = "Interface\\Icons\\"
local TEST_ENTRIES = {
    { kind = "damage", dir = "out", name = "Fireball", icon = I .. "Spell_Fire_Fireball02", school = 4, min = 300, max = 520 },
    { kind = "damage", dir = "out", name = "Frostbolt", icon = I .. "Spell_Frost_FrostBolt02", school = 16, min = 250, max = 420 },
    { kind = "damage", dir = "out", name = "Shadow Bolt", icon = I .. "Spell_Shadow_ShadowBolt", school = 32, min = 280, max = 460 },
    { kind = "damage", dir = "out", name = "Melee", icon = I .. "INV_Sword_04", school = 1, min = 80, max = 160 },
    { kind = "heal", dir = "out", name = "Flash Heal", icon = I .. "Spell_Holy_FlashHeal", school = 2, min = 400, max = 650 },
    { kind = "taken", dir = "in", name = "Melee hit", icon = I .. "Ability_Warrior_DefensiveStance", school = 1, min = 40, max = 130 },
    { kind = "avoid", dir = "out", name = "Melee", icon = I .. "INV_Sword_04", tag = "DODGE" },
    { kind = "debuffOut", dir = "out", name = "Corruption", icon = I .. "Spell_Shadow_AbominationExplosion" },
    { kind = "buff", dir = "in", name = "Power Word: Shield", icon = I .. "Spell_Holy_PowerWordShield" },
}

-- Fixed set for the settings preview, oldest first: every row kind, both sides, two crits.
ns.PREVIEW_ENTRIES = {
    { kind = "fade", dir = "in", name = "Inner Fire", icon = I .. "Spell_Holy_InnerFire" },
    { kind = "cast", dir = "out", name = "Frost Armor", icon = I .. "Spell_Frost_FrostArmor02" },
    { kind = "debuffIn", dir = "in", name = "Curse of Weakness", icon = I .. "Spell_Shadow_CurseOfMannoroth" },
    { kind = "debuffOut", dir = "out", name = "Corruption", icon = I .. "Spell_Shadow_AbominationExplosion" },
    { kind = "buff", dir = "in", name = "Power Word: Shield", icon = I .. "Spell_Holy_PowerWordShield" },
    { kind = "damage", dir = "out", name = "Melee", icon = I .. "INV_Sword_04", school = 1, amount = 142 },
    { kind = "healIn", dir = "in", name = "Healed", icon = I .. "Spell_Holy_Heal", amount = 420 },
    { kind = "avoid", dir = "out", name = "Melee", icon = I .. "INV_Sword_04", tag = "DODGE" },
    { kind = "damage", dir = "out", name = "Frostbolt", icon = I .. "Spell_Frost_FrostBolt02", school = 16, amount = 386 },
    { kind = "taken", dir = "in", name = "Melee hit", icon = I .. "Ability_Warrior_DefensiveStance", school = 1, amount = 96 },
    { kind = "heal", dir = "out", name = "Flash Heal", icon = I .. "Spell_Holy_FlashHeal", school = 2, amount = 1310, crit = true },
    { kind = "damage", dir = "out", name = "Shadow Bolt", icon = I .. "Spell_Shadow_ShadowBolt", school = 32, amount = 512 },
    { kind = "kill", dir = "out", name = "Defias Thug", icon = I .. "Ability_Rogue_Eviscerate" },
    { kind = "damage", dir = "out", name = "Fireball", icon = I .. "Spell_Fire_Fireball02", school = 4, amount = 1248, crit = true },
    -- shown as a pinned DoT row while that option is on
    { kind = "damage", dir = "out", name = "Corruption", icon = I .. "Spell_Shadow_AbominationExplosion", school = 32,
      amount = 1374, previewPin = { ticks = 6, crits = 1, remaining = 9, duration = 18 } },
}

function ns.StopTest()
    if ns.testTicker then ns.testTicker:Cancel(); ns.testTicker = nil end
    ns.testing = false
end

function ns.RunTest()
    if ns.Safe(UnitAffectingCombat("player")) then
        ns.Print(L["can't run the test while in combat."])
        return
    end
    ns.StopTest()
    ns.fight.active = false
    ns.testing = true -- before StartFight: test fights never touch history, records or session
    ns.StartFight()
    local runs, dotEnd = 0, nil
    ns.testTicker = C_Timer.NewTicker(0.45, function()
        runs = runs + 1
        local t = TEST_ENTRIES[math.random(#TEST_ENTRIES)]
        -- runs 10-13: a guaranteed crit streak; run 20: a sample "new record"
        local forced = (runs >= 10 and runs <= 13) or runs == 20
        if forced then t = TEST_ENTRIES[math.random(3)] end
        local e = { kind = t.kind, dir = t.dir, name = t.name, icon = t.icon, school = t.school, tag = t.tag }
        if t.min then
            e.crit = forced or math.random() < 0.2
            e.amount = math.random(t.min, t.max) * (e.crit and 2 or 1)
            e.forceRecord = runs == 20
            if t.kind == "taken" then ns.AddStat("taken", e.amount) end
        end
        if t.kind == "damage" or t.kind == "heal" or (t.kind == "avoid" and t.dir == "out") then
            ns.OnOutgoing(e)
        end
        if runs == 6 then ns.Alerts:TestProc(true) end
        if ns.ShouldShow(e) then ns.Display:Push(e) end
        -- a sample DoT: ticks on runs 5, 10, 15 and 20, then runs out
        if runs % 5 == 0 and runs <= 20 then
            dotEnd = dotEnd or GetTime() + 0.45 * 15 + 0.2
            local d = { kind = "damage", dir = "out", name = "Corruption", school = 32,
                icon = I .. "Spell_Shadow_AbominationExplosion", tick = true, tickPeriod = 2.25, dotEnd = dotEnd }
            d.crit = math.random() < 0.25
            d.amount = math.random(90, 120) * (d.crit and 2 or 1)
            ns.OnOutgoing(d)
            ns.Emit(d)
        end
        if runs >= 24 then
            ns.EndFight()
            ns.StopTest()
        end
    end, 24)
end

---------------------------------------------------------------------------
-- Init, combat state, slash commands
---------------------------------------------------------------------------

-- The default positions (x, y from the screen center) were set on a screen this big,
-- in UIParent units. Elsewhere they're scaled, so everything starts at the same spot
-- relative to the screen whatever its resolution, aspect ratio or UI scale.
local DEFAULT_SCREEN = { w = 1950.5, h = 1097.1 } -- 3840x2160 (16:9) at UI scale 0.7

local function scaleDefaultPositions()
    local w, h = UIParent:GetWidth(), UIParent:GetHeight()
    if DEFAULT_SCREEN.w <= 0 or not w or w <= 0 or not h or h <= 0 then return end
    local sx, sy = w / DEFAULT_SCREEN.w, h / DEFAULT_SCREEN.h
    local function walk(t)
        for _, v in pairs(t) do
            if type(v) == "table" then
                if type(v.x) == "number" and type(v.y) == "number" then
                    v.x = math.floor(v.x * sx + 0.5)
                    v.y = math.floor(v.y * sy + 0.5)
                end
                walk(v)
            end
        end
    end
    walk(ns.defaults)
end

-- Starts one part; a part that fails says so in the chat instead of stopping the
-- parts after it (the settings among them).
local function init(label, module)
    local ok, err = pcall(module.Init, module)
    if not ok then
        DEFAULT_CHAT_FRAME:AddMessage("|cff7fd1ffWombatUI|r: " .. label:gsub("^ns%.", "") .. " failed to start: " .. tostring(err))
    end
end

ns.Listen("ADDON_LOADED", function(name)
    if name ~= ADDON then return end
    scaleDefaultPositions()
    if not WombatLogDB then
        WombatLogDB = { profiles = {}, chars = {} }
    elseif not WombatLogDB.profiles then
        WombatLogDB = migrate(WombatLogDB)
    end
    WombatLogDB.chars = WombatLogDB.chars or {}
    WombatLogDB.charData = WombatLogDB.charData or {}
    WombatLogDB.locale = WombatLogDB.locale or "auto"
    WombatLogDB.customSounds = WombatLogDB.customSounds or {} -- file names in Media\Custom, for every profile
    ns.SetLocale(WombatLogDB.locale)
    WombatLogDB.spellProfiles = WombatLogDB.spellProfiles or {} -- learned per-spell hit patterns
    if (WombatLogDB.spellProfilesVersion or 1) < 2 then
        -- tick schools learned by earlier versions could be wrong (a mark "ticking" nature)
        for _, p in pairs(WombatLogDB.spellProfiles) do
            p.tickSchool, p.tickVotes, p.lastVote = nil, nil, nil
        end
        WombatLogDB.spellProfilesVersion = 2
    end
    charKey = (UnitName("player") or "?") .. "-" .. (GetRealmName() or "?")
    ns.charKey = charKey
    activate()
    init("ns.Stats", ns.Stats)
    init("ns.Display", ns.Display)
    init("ns.Alerts", ns.Alerts)
    init("ns.Report", ns.Report)
    init("ns.Resources", ns.Resources)
    init("ns.Minimap", ns.Minimap)
    init("ns.Reminders", ns.Reminders)
    init("ns.KillAlert", ns.KillAlert)
    init("ns.XPTracker", ns.XPTracker)
    init("ns.QuestProgress", ns.QuestProgress)
    init("ns.QuestTracker", ns.QuestTracker)
    init("ns.BagButtons", ns.BagButtons)
    init("ns.QuestItems", ns.QuestItems)
    init("ns.BagSlots", ns.BagSlots)
    init("ns.RangeIndicator", ns.RangeIndicator)
    init("ns.GCD", ns.GCD)
    init("ns.FlightTimer", ns.FlightTimer)
    init("ns.BlizzardUI", ns.BlizzardUI)
    init("ns.UnitFrames", ns.UnitFrames)
    init("ns.Nameplates", ns.Nameplates)
    init("ns.MinimapFrame", ns.MinimapFrame)
    init("ns.Chat", ns.Chat)
    init("ns.Tooltips", ns.Tooltips)
    init("ns.MacroBuilder", ns.MacroBuilder)
    if ns.Config then init("ns.Config", ns.Config) end
    if ns.Welcome then init("ns.Welcome", ns.Welcome) end
end)

ns.Listen("PLAYER_ENTERING_WORLD", function()
    if ns.Safe(UnitAffectingCombat("player")) then ns.StartFight() end
end)

ns.Listen("PLAYER_REGEN_DISABLED", function()
    if ns.testing then
        ns.StopTest()
        ns.fight.active = false
    end
    ns.StartFight()
end)

ns.Listen("PLAYER_REGEN_ENABLED", function()
    ns.EndFight()
end)

SLASH_WOMBATLOG1 = "/wl"
SLASH_WOMBATLOG2 = "/wombatlog"
SLASH_WOMBATLOG3 = "/wombatui"
SlashCmdList.WOMBATLOG = function(msg)
    local cmd = ((msg or ""):match("^(%S*)") or ""):lower()

    if cmd == "" or cmd == "config" or cmd == "options" then
        ns.Config:Open()
    elseif cmd == "unlock" then
        ns.Display:SetLocked(false)
        ns.Print(L["unlocked - drag the window, then /wl lock."])
    elseif cmd == "lock" then
        ns.Display:SetLocked(true)
        ns.Print(L["locked."])
    elseif cmd == "welcome" then
        ns.Welcome:Toggle()
    elseif cmd == "test" then
        ns.RunTest()
    elseif cmd == "debug" then
        ns.Print("client: " .. ns.FLAVOR .. " (" .. INTERFACE .. "), hits from "
            .. (ns.useCombatLog and "the combat log (exact)" or "UNIT_COMBAT (estimated)"))
        local missing, count = ns.MissingTranslations()
        ns.Print("language: " .. ns.localeCode .. ", " .. count .. " untranslated texts looked up"
            .. (count > 0 and (": " .. table.concat(missing, " | ", 1, math.min(count, 5))) or ""))
        ns.Resources:Debug()
        ns.Reminders:Debug()
        ns.RangeIndicator:Debug()
        ns.GCD:Debug()
        ns.UnitFrames:Debug()
        ns.Nameplates:Debug()
        ns.MinimapFrame:Debug()
        ns.Chat:Debug()
        ns.Tooltips:Debug()
    elseif cmd == "trace" then
        ns.trace = not ns.trace
        ns.Print("event trace " .. (ns.trace and "on - hits, casts and swings print to chat" or "off"))
    elseif cmd == "macro" or cmd == "macros" then
        ns.MacroBuilder:Toggle()
    elseif cmd == "journal" or cmd == "history" then
        ns.Report:ToggleJournal()
    elseif cmd == "session" then
        if (msg or ""):lower():find("reset") then
            ns.Stats:ResetSession()
            ns.Print(L["session reset."])
        else
            ns.Report:ToggleJournal("session")
        end
    elseif cmd == "reset" then
        ns.Profiles.Reset()
        ns.Print(L["profile '%s' reset to defaults."]:format(ns.Profiles.Current()))
    else
        ns.Print(L["/wl - settings, /wl welcome - welcome screen, /wl test - preview fight, /wl journal - fights & records, /wl macro - macro builder, /wl session [reset], /wl unlock | lock - move, /wl reset - reset profile"])
    end
end
