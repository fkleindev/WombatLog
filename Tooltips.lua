local ADDON, ns = ...
local Tooltips = {}
ns.Tooltips = Tooltips
local L = ns.L
local Safe, isSecret = ns.Safe, ns.IsSecret

-- The game's tooltips in WombatLog's look: a rounded panel with border and shadow
-- in place of their frame, the border in the color of what they show (a player's
-- class, a mob's reaction, an item's quality), and fonts of your choice. A unit's
-- tooltip also gets its name in class color, a health bar in our look inside the
-- panel, the unit's target, its guild with the rank and the unit frames' ornament
-- for elite, rare and boss mobs. Item and spell IDs can be added, and the tooltip
-- can sit at an anchor of its own (or at the cursor over the world).
--
-- The tooltips stay the game's (what they say, when they show, comparisons):
-- only their look changes, and switching off gives it back.

local MEDIA = "Interface\\AddOns\\WombatLog\\Media\\"
local GLOW = MEDIA .. "Glow"
local SHADOW = 10           -- px the shadow reaches past the panel
local BAR_INSET = 9         -- px between the panel's sides and the health bar
local BAR_INTO = 3          -- px the bar reaches up into the tooltip's bottom padding
local BAR_BELOW = 7         -- px of panel under the bar
local POLL = 0.2            -- s between looks at the unit's target

-- the ornament styles of the unit frames, the left-pointing pictures
local ORNAMENTS = {
    wings = "Wings", dragon = "OrnamentDragon", laurel = "OrnamentLaurel",
    crown = "OrnamentCrown", flames = "OrnamentFlames", rays = "OrnamentRays",
}
local HEADS = { dragon = "OrnamentDragonHead" }
local STYLE_KEYS = { elite = "eliteStyle", rare = "rareStyle", rareelite = "rareEliteStyle", boss = "bossStyle" }
local COLOR_KEYS = { elite = "eliteColor", rare = "rareColor", rareelite = "rareEliteColor", boss = "bossColor" }
local OUTLINE_KEYS = { elite = "eliteOutlineColor", rare = "rareOutlineColor", rareelite = "rareEliteOutlineColor", boss = "bossOutlineColor" }

-- the tooltips that get our look (missing ones are skipped)
local TIPS = { "GameTooltip", "ItemRefTooltip", "ShoppingTooltip1", "ShoppingTooltip2",
    "ItemRefShoppingTooltip1", "ItemRefShoppingTooltip2", "WorldMapTooltip" }
-- the fonts they use: font object, the size step from "Text size"
local FONTS = { { "GameTooltipHeaderText", 2 }, { "GameTooltipText", 0 }, { "GameTooltipTextSmall", -2 } }

local GREY = { 0.5, 0.5, 0.5 }
local ID_COLOR = { 0.55, 0.55, 0.55 }
local OWN_GUILD = { 0.40, 1.00, 0.40 }
local OTHER_GUILD = { 0.85, 0.75, 1.00 }

local function cfg() return ns.db.tooltips end
local function tint(t, c, a) t:SetVertexColor(c[1], c[2], c[3], a or 1) end
local function tintAll(list, c, a) for _, t in ipairs(list) do tint(t, c, a) end end
local function hex(c)
    return ("%02x%02x%02x"):format(math.floor(c[1] * 255 + 0.5), math.floor(c[2] * 255 + 0.5), math.floor(c[3] * 255 + 0.5))
end

local function call(fn, ...)
    if not fn then return nil end
    local r = { pcall(fn, ...) }
    if not r[1] then return nil end
    return select(2, unpack(r))
end

local skins = {}            -- tooltip -> its skin (our textures and what it shows)

---------------------------------------------------------------------------
-- Units: colors and kinds
---------------------------------------------------------------------------

local function dead(unit)
    return Safe(UnitIsDeadOrGhost(unit)) or (UnitIsConnected and Safe(UnitIsConnected(unit)) == false)
end

-- class color for players, reaction for the rest, grey when dead or tapped
local function unitColor(unit)
    if dead(unit) then return GREY end
    if Safe(UnitIsPlayer(unit)) then
        local _, class = UnitClass(unit)
        class = Safe(class)
        local c = class and RAID_CLASS_COLORS and RAID_CLASS_COLORS[class]
        if c then return { c.r, c.g, c.b } end
    end
    if UnitIsTapDenied and Safe(UnitIsTapDenied(unit)) then return GREY end
    local reaction = Safe(UnitReaction(unit, "player"))
    local c = reaction and FACTION_BAR_COLORS and FACTION_BAR_COLORS[reaction]
    if c then return { c.r, c.g, c.b } end
    return { 1, 0.82, 0 }
end

-- elite, rare, rareelite, boss or nil
local function classification(unit)
    if UnitIsBossMob and Safe(UnitIsBossMob(unit)) then return "boss" end
    local c = Safe(UnitClassification(unit))
    if c == "worldboss" then return "boss" end
    if c == "elite" or c == "rare" or c == "rareelite" then return c end
end

-- The unit a tooltip shows: its own token, or the mouseover when the token is secret.
local function unitOf(tt)
    local _, unit = call(tt.GetUnit, tt)
    unit = Safe(unit)
    if type(unit) == "string" and Safe(UnitExists(unit)) then return unit end
    if Safe(UnitExists("mouseover")) then return "mouseover" end
end

---------------------------------------------------------------------------
-- The panel
---------------------------------------------------------------------------

-- The game's frame around a tooltip: see-through while ours is on. Its art is
-- set again whenever the tooltip changes style, so its alpha stays at 0.
local function hideFrame(tt, s)
    local n = tt.NineSlice
    if n then
        if not s.nineHook then
            s.nineHook = true
            hooksecurefunc(n, "SetAlpha", function(self, a)
                if Tooltips.active and a ~= 0 then self:SetAlpha(0) end
            end)
        end
        n:SetAlpha(Tooltips.active and 0 or 1)
    elseif tt.SetBackdropColor then
        -- older tooltips draw their frame as a backdrop
        if not s.backdropHook then
            s.backdropHook = true
            local busy
            local function clear(self)
                if busy or not Tooltips.active then return end
                busy = true
                self:SetBackdropColor(0, 0, 0, 0)
                self:SetBackdropBorderColor(0, 0, 0, 0)
                busy = false
            end
            hooksecurefunc(tt, "SetBackdropColor", clear)
            hooksecurefunc(tt, "SetBackdropBorderColor", clear)
        end
        if Tooltips.active then
            tt:SetBackdropColor(0, 0, 0, 0)
            tt:SetBackdropBorderColor(0, 0, 0, 0)
        else
            -- the game's colors come back with the next tooltip; until then these
            local bg = TOOLTIP_DEFAULT_BACKGROUND_COLOR
            local edge = TOOLTIP_DEFAULT_COLOR
            if bg then tt:SetBackdropColor(bg.r, bg.g, bg.b) end
            if edge then tt:SetBackdropBorderColor(edge.r, edge.g, edge.b) end
        end
    end
end

local function newSkin(tt)
    local B = ns.BlizzardUI
    local s = { tt = tt }
    -- the box the panel fills: the tooltip, and the health bar under it
    s.box = CreateFrame("Frame", nil, tt)
    s.box:SetPoint("TOPLEFT", tt, "TOPLEFT")
    s.box:SetPoint("BOTTOMRIGHT", tt, "BOTTOMRIGHT")
    s.ext = 0
    s.shadow = tt:CreateTexture(nil, "BACKGROUND", nil, -8)
    s.shadow:SetTexture(GLOW)
    s.strips = B.NewStrips(tt, "BACKGROUND", -7)
    s.edge = B.NewRoundRect(tt, "BACKGROUND", -7)
    s.bg = B.NewRoundRect(tt, "BACKGROUND", -6)
    -- the ornament of elite, rare and boss mobs, beside the name
    s.wingLine = tt:CreateTexture(nil, "BORDER", nil, -2)
    s.wings = tt:CreateTexture(nil, "BORDER", nil, -1)
    s.wingHeadLine = tt:CreateTexture(nil, "BORDER", nil, 0)
    s.wingHead = tt:CreateTexture(nil, "BORDER", nil, 1)
    s.wingLine:SetAllPoints(s.wings)
    s.wingHeadLine:SetAllPoints(s.wings)
    s.wingHead:SetAllPoints(s.wings)
    for _, t in ipairs({ s.wings, s.wingLine, s.wingHead, s.wingHeadLine }) do t:Hide() end
    skins[tt] = s
    return s
end

local function panelTextures(s)
    local list = { s.shadow }
    for _, l in ipairs({ s.strips, s.edge, s.bg }) do
        for _, t in ipairs(l) do list[#list + 1] = t end
    end
    return list
end

-- The border: the color of what the tooltip shows, else the one set.
local function paintBorder(s)
    local C = cfg()
    local c, a = C.borderColor, C.borderOpacity
    if s.color then c, a = s.color, 1 end
    tintAll(s.strips, c, a)
    for i = 4, 7 do tint(s.edge[i], c, a) end
end

local function layoutSkin(s)
    local C, B = cfg(), ns.BlizzardUI
    local on = Tooltips.active
    if not on then
        for _, t in ipairs(panelTextures(s)) do t:Hide() end
        return
    end
    local box = s.box
    local b = C.border and C.borderSize or 0
    local r = C.radius > 0 and math.max(C.radius, b) or 0
    s.shadow:ClearAllPoints()
    s.shadow:SetPoint("TOPLEFT", box, "TOPLEFT", -SHADOW * 2, SHADOW * 2)
    s.shadow:SetPoint("BOTTOMRIGHT", box, "BOTTOMRIGHT", SHADOW * 2, -SHADOW * 2)
    s.shadow:SetShown(C.shadow)
    tint(s.shadow, { 0, 0, 0 }, C.shadowOpacity)
    B.LayoutStrips(s.strips, box, b, r)
    for _, t in ipairs(s.strips) do t:SetShown(b > 0) end
    -- only the corner discs of the border's shape are used
    B.LayoutRoundRect(s.edge, box, 0, r)
    for i = 1, 3 do s.edge[i]:Hide() end
    for i = 4, 7 do s.edge[i]:SetShown(b > 0 and r > 0) end
    B.LayoutRoundRect(s.bg, box, b, math.max(0, r - b))
    s.bg[1]:Show()
    tintAll(s.bg, C.bgColor, C.bgOpacity)
    paintBorder(s)
end

---------------------------------------------------------------------------
-- The anchor
---------------------------------------------------------------------------

-- The corner the tooltip grows from: the one nearest the screen's edge, so it grows
-- toward the middle.
local function growPoint(C)
    return (C.y < 0 and "BOTTOM" or "TOP") .. (C.x > 0 and "RIGHT" or "LEFT")
end

local function newMover()
    local m = CreateFrame("Frame", "WombatLogTooltipAnchor", UIParent)
    m:SetSize(200, 80)
    m:SetMovable(true)
    m:SetClampedToScreen(true)
    m:SetFrameStrata("DIALOG")
    -- moving: a tinted cover that takes the mouse while unlocked
    local o = CreateFrame("Frame", nil, m)
    o:SetAllPoints()
    o.tex = o:CreateTexture(nil, "BACKGROUND")
    o.tex:SetAllPoints()
    o.tex:SetColorTexture(0.2, 0.6, 1, 0.2)
    o.corner = o:CreateTexture(nil, "ARTWORK")
    o.corner:SetSize(10, 10)
    o.corner:SetColorTexture(1, 0.82, 0.2, 0.9)
    o.text = o:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    o.text:SetPoint("CENTER")
    o.text:SetWidth(180)
    o.text:SetText(L["WombatUI tooltip - drag to move"])
    o:EnableMouse(true)
    o:RegisterForDrag("LeftButton")
    o:SetScript("OnDragStart", function() m:StartMoving() end)
    o:SetScript("OnDragStop", function()
        m:StopMovingOrSizing()
        local C = cfg()
        local s = UIParent:GetEffectiveScale() / m:GetEffectiveScale()
        local x, y = m:GetCenter()
        C.x = math.floor(x - UIParent:GetWidth() * s / 2 + 0.5)
        C.y = math.floor(y - UIParent:GetHeight() * s / 2 + 0.5)
        Tooltips:PlaceMover()
    end)
    o:Hide()
    m.cover = o
    return m
end

function Tooltips:PlaceMover()
    local m, C = self.mover, cfg()
    m:ClearAllPoints()
    m:SetPoint("CENTER", UIParent, "CENTER", C.x, C.y)
    -- the corner the tooltip grows from, marked
    local p = growPoint(C)
    m.cover.corner:ClearAllPoints()
    m.cover.corner:SetPoint(p, m, p)
end

-- The tooltip at our anchor; a health bar under it moves it up by its height.
local function anchor(tt, s)
    local p = growPoint(cfg())
    local y = p:find("^BOTTOM") and s.ext or 0
    tt:ClearAllPoints()
    tt:SetPoint(p, Tooltips.mover, p, 0, y)
    s.anchored = true
end

-- After the game picked the default spot: ours, or at the cursor over the world.
local function onDefaultAnchor(tt, parent)
    local s = skins[tt]
    if not (Tooltips.active and s) then return end
    local C = cfg()
    s.anchored = nil
    if C.cursorWorld and parent == UIParent then
        tt:SetOwner(parent, "ANCHOR_CURSOR")
    elseif C.anchor == "fixed" then
        anchor(tt, s)
    end
end

---------------------------------------------------------------------------
-- The health bar
---------------------------------------------------------------------------

local bar = {}              -- the game's bar: what it had before, our parts

local function barOn()
    return Tooltips.active and cfg().healthBar
end

local function setExtension(s, ext)
    if s.ext == ext then return end
    s.ext = ext
    local tt = s.tt
    s.box:SetPoint("BOTTOMRIGHT", tt, "BOTTOMRIGHT", 0, -ext)
    -- the panel under the tooltip stays on screen, too
    call(tt.SetClampRectInsets, tt, 0, 0, 0, -ext)
    if s.anchored then anchor(tt, s) end
end

-- The panel reaches down around the bar while it shows.
local function updateExtension()
    local s = skins[GameTooltip]
    local sb = GameTooltipStatusBar
    if not (s and sb) then return end
    local ext = 0
    if barOn() and sb:IsShown() then ext = cfg().barHeight - BAR_INTO + BAR_BELOW end
    setExtension(s, ext)
end

local function barText(value)
    local sb, fs = GameTooltipStatusBar, bar.text
    if not fs then return end
    local mode = cfg().healthText
    local s = skins[GameTooltip]
    local unit = s and s.unit
    if unit and Safe(UnitExists(unit)) then
        ns.Resources.SetText(fs, mode, UnitHealth(unit), UnitHealthMax(unit), true, unit)
        return
    end
    local _, max = sb:GetMinMaxValues()
    ns.Resources.SetText(fs, mode, value or sb:GetValue(), max, true, nil)
end

local function paintBar()
    local s = skins[GameTooltip]
    if not (barOn() and s and s.color) then return end
    GameTooltipStatusBar:SetStatusBarColor(s.color[1], s.color[2], s.color[3])
end

local function styleBar()
    local sb = GameTooltipStatusBar
    if not sb then return end
    if not bar.saved then
        bar.saved = true
        bar.points = {}
        for i = 1, sb:GetNumPoints() do bar.points[i] = { sb:GetPoint(i) } end
        bar.height = sb:GetHeight()
        local t = sb:GetStatusBarTexture()
        bar.texture = t and t:GetTexture()
        bar.bg = sb:CreateTexture(nil, "BACKGROUND", nil, -1)
        bar.bg:SetAllPoints()
        bar.bg:SetColorTexture(0, 0, 0, 0.5)
        bar.text = sb:CreateFontString(nil, "OVERLAY")
        bar.text:SetPoint("CENTER", sb, "CENTER", 0, 0)
        sb:HookScript("OnValueChanged", function(_, v)
            if not barOn() then return end
            paintBar()
            barText(v)
        end)
        sb:HookScript("OnShow", updateExtension)
        sb:HookScript("OnHide", updateExtension)
    end
    if barOn() then
        local C = cfg()
        sb:ClearAllPoints()
        sb:SetPoint("TOPLEFT", GameTooltip, "BOTTOMLEFT", BAR_INSET, BAR_INTO)
        sb:SetPoint("TOPRIGHT", GameTooltip, "BOTTOMRIGHT", -BAR_INSET, BAR_INTO)
        sb:SetHeight(C.barHeight)
        sb:SetStatusBarTexture(ns.BarTexture(C.texture))
        bar.bg:Show()
        bar.text:Show()
        local file = C.font ~= "" and C.font or STANDARD_TEXT_FONT
        ns.SetFont(bar.text, file, math.max(8, math.min(C.barHeight, C.textSize - 2)), "OUTLINE")
        bar.text:SetShown(C.healthText ~= "none" and C.barHeight >= 8)
        paintBar()
        barText()
    else
        sb:ClearAllPoints()
        for _, p in ipairs(bar.points) do sb:SetPoint(unpack(p)) end
        if bar.height and bar.height > 0 then sb:SetHeight(bar.height) end
        if bar.texture then sb:SetStatusBarTexture(bar.texture) end
        bar.bg:Hide()
        bar.text:Hide()
    end
    updateExtension()
end

---------------------------------------------------------------------------
-- What a tooltip shows
---------------------------------------------------------------------------

local function lineOf(tt, i, side)
    local name = tt:GetName()
    return name and _G[name .. "Text" .. (side or "Left") .. i]
end

-- After the tooltip changed its lines: the new size.
local function relayout(tt)
    if tt:IsShown() then tt:Show() end
end

local function addID(tt, label, id)
    local s = skins[tt]
    id = Safe(id)
    if not (s and Tooltips.active and cfg().ids and type(id) == "number") then return end
    if s.idShown == id then return end
    s.idShown = id
    tt:AddLine(label .. " " .. id, ID_COLOR[1], ID_COLOR[2], ID_COLOR[3])
    relayout(tt)
end

local function itemQualityColor(link)
    local q
    if C_Item and C_Item.GetItemQualityByID then q = call(C_Item.GetItemQualityByID, link) end
    if q == nil and GetItemInfo then q = select(3, call(GetItemInfo, link)) end
    q = Safe(q)
    if type(q) ~= "number" or q < 2 then return nil end
    local c = ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[q]
    if c and c.r then return { c.r, c.g, c.b } end
    if C_Item and C_Item.GetItemQualityColor then
        local r, g, b = call(C_Item.GetItemQualityColor, q)
        if r then return { r, g, b } end
    end
end

local function onItem(tt, itemID)
    local s = skins[tt]
    if not (s and Tooltips.active) then return end
    local _, link = call(tt.GetItem, tt)
    link = Safe(link)
    if type(link) == "string" then
        if cfg().qualityBorder then
            s.color = itemQualityColor(link)
            paintBorder(s)
        end
        itemID = itemID or tonumber(link:match("item:(%d+)"))
    end
    addID(tt, L["Item ID:"], itemID)
end

local function onSpell(tt, spellID)
    if not spellID then
        local _, b, c = call(tt.GetSpell, tt)
        spellID = Safe(c) or Safe(b)
        if type(spellID) ~= "number" then spellID = nil end
    end
    addID(tt, L["Spell ID:"], spellID)
end

-- classic clients: the aura's spell from the slot the tooltip was set to
local function onAura(tt, unit, index, filter)
    if not (Tooltips.active and cfg().ids) then return end
    local id
    if C_UnitAuras and C_UnitAuras.GetAuraDataByIndex then
        local a = call(C_UnitAuras.GetAuraDataByIndex, unit, index, filter)
        id = a and Safe(a.spellId)
    elseif UnitAura then
        id = Safe(select(10, call(UnitAura, unit, index, filter)))
    end
    addID(tt, L["Spell ID:"], id)
end

-- "Target: name" for the unit's target, ">> YOU <<" for you; nil without one.
local function targetText(unit)
    local t = unit .. "target"
    if not Safe(UnitExists(t)) then return nil end
    if Safe(UnitIsUnit(t, "player")) then return "|cffff4040" .. L[">> YOU <<"] .. "|r" end
    local name = Safe(ns.UnitDisplayName(t))
    if type(name) ~= "string" or name == "" then return nil end
    return "|cff" .. hex(unitColor(t)) .. name .. "|r"
end

local function setTargetLine(tt, s)
    local text = targetText(s.unit)
    local key = text or ""
    if key == s.targetKey then return end
    s.targetKey = key
    local label = "|cff999999" .. L["Target:"] .. "|r "
    if s.targetLine then
        local fs = lineOf(tt, s.targetLine)
        if fs then fs:SetText(label .. (text or "|cff808080-|r")) end
    elseif text then
        tt:AddLine(label .. text)
        s.targetLine = tt:NumLines()
    end
    relayout(tt)
end

-- the guild line: "<Guild> Rank", own guild in green
local function setGuild(tt, unit)
    local guild, rank = call(GetGuildInfo, unit)
    guild, rank = Safe(guild), Safe(rank)
    if type(guild) ~= "string" or guild == "" then return end
    for i = 2, tt:NumLines() do
        local fs = lineOf(tt, i)
        local text = fs and Safe(fs:GetText())
        if text == guild or text == "<" .. guild .. ">" then
            local mine = UnitIsInMyGuild and Safe(UnitIsInMyGuild(unit))
            local c = mine and OWN_GUILD or OTHER_GUILD
            local line = "<" .. guild .. ">"
            if type(rank) == "string" and rank ~= "" then line = line .. " |cffa0a0a0" .. rank .. "|r" end
            fs:SetText(line)
            fs:SetTextColor(c[1], c[2], c[3])
            return
        end
    end
end

-- the unit frames' ornament beside the name, as set there
local function setOrnament(tt, s, unit)
    for _, t in ipairs({ s.wings, s.wingLine, s.wingHead, s.wingHeadLine }) do t:Hide() end
    local cls = cfg().ornament and classification(unit)
    local first = lineOf(tt, 1)
    if not (cls and first) then return end
    local E = ns.db.blizzard.unitFrames.elite
    local key = E[STYLE_KEYS[cls]]
    local style = ORNAMENTS[key] or ORNAMENTS.wings
    local color = E[COLOR_KEYS[cls]] or E.eliteColor
    local line = E[OUTLINE_KEYS[cls]] or E.eliteOutlineColor
    local _, size = first:GetFont()
    local side = math.floor((size or 14) * 2.4 + 0.5)
    s.wings:ClearAllPoints()
    s.wings:SetSize(side, side)
    -- its middle (where the unit frames' portrait sits) on the panel's left edge
    local left = first:GetLeft() and tt:GetLeft() and (first:GetLeft() - tt:GetLeft()) or 10
    s.wings:SetPoint("CENTER", first, "LEFT", -left, 0)
    s.wings:SetTexture(MEDIA .. style .. "Left")
    tint(s.wings, color, 1)
    s.wings:Show()
    if E.outline and line then
        s.wingLine:SetTexture(MEDIA .. style .. "OutlineLeft")
        tint(s.wingLine, line, 1)
        s.wingLine:Show()
    end
    if HEADS[key] then
        s.wingHead:SetTexture(MEDIA .. HEADS[key] .. "Left")
        tint(s.wingHead, color, 1)
        s.wingHead:Show()
        if E.outline and line then
            s.wingHeadLine:SetTexture(MEDIA .. HEADS[key] .. "OutlineLeft")
            tint(s.wingHeadLine, line, 1)
            s.wingHeadLine:Show()
        end
    end
end

local function onUnit(tt)
    local s = skins[tt]
    if not (s and Tooltips.active) then return end
    local unit = unitOf(tt)
    if not unit then return end
    local C = cfg()
    s.unit = unit
    local color = unitColor(unit)
    if C.classBorder then
        s.color = color
        paintBorder(s)
    end
    local first = lineOf(tt, 1)
    if C.classNames and first then first:SetTextColor(color[1], color[2], color[3]) end
    if C.guildRank and Safe(UnitIsPlayer(unit)) then setGuild(tt, unit) end
    s.targetKey, s.targetLine = nil, nil
    if C.target then setTargetLine(tt, s) end
    setOrnament(tt, s, unit)
    if tt == GameTooltip then
        paintBar()
        barText()
        updateExtension()
    end
end

-- A tooltip emptied (for new lines or to hide): back to plain.
local function onCleared(tt)
    local s = skins[tt]
    if not s then return end
    s.color, s.unit, s.idShown, s.targetKey, s.targetLine = nil, nil, nil, nil, nil
    for _, t in ipairs({ s.wings, s.wingLine, s.wingHead, s.wingHeadLine }) do t:Hide() end
    if Tooltips.active then paintBorder(s) end
end

-- the unit's target can change while the tooltip shows
local function onUpdate(tt, dt)
    local s = skins[tt]
    if not (s and s.unit and Tooltips.active and cfg().target) then return end
    s.poll = (s.poll or 0) + dt
    if s.poll < POLL then return end
    s.poll = 0
    if not Safe(UnitExists(s.unit)) then return end
    setTargetLine(tt, s)
end

---------------------------------------------------------------------------
-- Hooks (once, when first switched on; they do nothing while off)
---------------------------------------------------------------------------

local function hookTooltip(tt)
    tt:HookScript("OnTooltipCleared", onCleared)
    tt:HookScript("OnHide", function(self)
        onCleared(self)
        skins[self].anchored = nil
    end)
    -- a new owner places it anew (the default anchor marks it ours right after)
    hooksecurefunc(tt, "SetOwner", function(self) skins[self].anchored = nil end)
    if tt == GameTooltip then tt:HookScript("OnUpdate", onUpdate) end
    -- clients without the tooltip data processor
    if not (TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall) then
        if tt:HasScript("OnTooltipSetUnit") then tt:HookScript("OnTooltipSetUnit", onUnit) end
        if tt:HasScript("OnTooltipSetItem") then tt:HookScript("OnTooltipSetItem", function(self) onItem(self) end) end
        if tt:HasScript("OnTooltipSetSpell") then tt:HookScript("OnTooltipSetSpell", function(self) onSpell(self) end) end
    end
    for _, m in ipairs({ "SetUnitAura", "SetUnitBuff", "SetUnitDebuff" }) do
        if tt[m] then
            local filter = m == "SetUnitBuff" and "HELPFUL" or m == "SetUnitDebuff" and "HARMFUL" or nil
            hooksecurefunc(tt, m, function(self, unit, index, f) onAura(self, unit, index, filter or f) end)
        end
    end
end

function Tooltips:Hook()
    if self.hooked then return end
    self.hooked = true
    for _, name in ipairs(TIPS) do
        local tt = _G[name]
        if tt and not skins[tt] then
            newSkin(tt)
            hookTooltip(tt)
        end
    end
    local P = TooltipDataProcessor
    local T = Enum and Enum.TooltipDataType
    if P and P.AddTooltipPostCall and T then
        local function idOf(data)
            data = ns.SafeTable(data)
            return data and Safe(data.id)
        end
        if T.Unit then P.AddTooltipPostCall(T.Unit, function(tt) onUnit(tt) end) end
        if T.Item then P.AddTooltipPostCall(T.Item, function(tt, data) onItem(tt, idOf(data)) end) end
        if T.Spell then P.AddTooltipPostCall(T.Spell, function(tt, data) onSpell(tt, idOf(data)) end) end
        if T.UnitAura then
            P.AddTooltipPostCall(T.UnitAura, function(tt, data) addID(tt, L["Spell ID:"], idOf(data)) end)
        end
    end
    if GameTooltip_SetDefaultAnchor then hooksecurefunc("GameTooltip_SetDefaultAnchor", onDefaultAnchor) end
end

---------------------------------------------------------------------------
-- Fonts
---------------------------------------------------------------------------

local savedFonts

local function applyFonts()
    if not savedFonts then
        savedFonts = {}
        for _, f in ipairs(FONTS) do
            local obj = _G[f[1]]
            if obj then savedFonts[f[1]] = { obj:GetFont() } end
        end
    end
    local C = cfg()
    for _, f in ipairs(FONTS) do
        local obj, orig = _G[f[1]], savedFonts[f[1]]
        if obj and orig and orig[1] then
            if Tooltips.active then
                local file = C.font ~= "" and C.font or orig[1]
                if not obj:SetFont(file, C.textSize + f[2], orig[3] or "") then
                    obj:SetFont(orig[1], C.textSize + f[2], orig[3] or "")
                end
            else
                obj:SetFont(orig[1], orig[2], orig[3] or "")
            end
        end
    end
end

---------------------------------------------------------------------------
-- Setup
---------------------------------------------------------------------------

function Tooltips:Init()
    self.mover = newMover()
    self.ready = true
    self:Apply()
end

function Tooltips:Apply()
    if not self.ready then return end
    local C = cfg()
    local was = self.active
    self.active = C.enabled and true or false
    if self.active then self:Hook() end
    self:PlaceMover()
    self:ApplyLocked()
    if not self.hooked then return end
    for tt, s in pairs(skins) do
        hideFrame(tt, s)
        layoutSkin(s)
        if not self.active then
            onCleared(tt)
            s.anchored = nil
            setExtension(s, 0)
        end
    end
    -- the fonts are the game's until switched on once
    if self.active or was then applyFonts() end
    styleBar()
end

function Tooltips:SetLocked(locked)
    self.unlocked = not locked or nil
    self:ApplyLocked()
    if ns.Config then ns.Config:RefreshAll() end
end

function Tooltips:ApplyLocked()
    if self.mover then
        self.mover.cover:SetShown(self.unlocked and self.active and cfg().anchor == "fixed" and true or false)
    end
end

-- Your own tooltip at the spot units' tooltips show, for a few seconds.
function Tooltips:Test()
    if not self.active then
        ns.Print(L["Tooltips are off - turn on \"Our tooltips\" first."])
        return
    end
    GameTooltip_SetDefaultAnchor(GameTooltip, UIParent)
    GameTooltip:SetUnit("player")
    GameTooltip:Show()
    local token = {}
    self.testToken = token
    C_Timer.After(6, function()
        if self.testToken == token and GameTooltip:GetOwner() == UIParent then GameTooltip:Hide() end
    end)
end

-- /wl debug
function Tooltips:Debug()
    if not self.active then
        ns.Print("tooltips: off")
        return
    end
    local n = 0
    for _ in pairs(skins) do n = n + 1 end
    ns.Print(("tooltips: %d skinned, data processor %s, anchor %s"):format(n,
        (TooltipDataProcessor and "yes" or "no"), cfg().anchor))
end
