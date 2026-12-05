local ADDON, ns = ...
local Config = {}
ns.Config = Config
local L = ns.L

local WHITE = "Interface\\Buttons\\WHITE8X8"
local PAGE_WIDTH = 500
local COL2_X = 260
local WIDGET_W = 230
local SIDEBAR_W = 124
local PAGE_TOP = -50     -- pages of features without sub-tabs
local SUBTAB_TOP = -50   -- the sub-tab bar
local SUBPAGE_TOP = -84  -- pages under a sub-tab bar
local SUBTAB_ROW = 27    -- a second row of sub-tabs, when they don't fit in one
local WINDOW_W, WINDOW_H = 720, 700 -- the settings window (lower on small screens)
local SIDEBAR_STEP = 44  -- how far one turn of the mouse wheel scrolls the sidebar

local widgets = {}
local refreshing = false

---------------------------------------------------------------------------
-- Value bindings: "appearance.width" -> ns.db.appearance.width
---------------------------------------------------------------------------

local function resolve(path)
    local keys = {}
    for k in path:gmatch("[^%.]+") do keys[#keys + 1] = tonumber(k) or k end
    local t = ns.db
    for i = 1, #keys - 1 do t = t[keys[i]] end
    return t, keys[#keys]
end

local function Bind(path)
    return {
        get = function()
            local t, k = resolve(path)
            return t[k]
        end,
        set = function(v)
            local t, k = resolve(path)
            t[k] = v
            ns.ApplyAll()
        end,
    }
end

local function asBind(b)
    if type(b) == "string" then return Bind(b) end
    return b
end

---------------------------------------------------------------------------
-- Formatters and option lists
---------------------------------------------------------------------------

local function pct(v) return math.floor(v * 100 + 0.5) .. "%" end
local function px(v) return v .. " px" end
local function secs(v) return string.format("%.2fs", v) end
local function wholeSecs(v) return v .. "s" end
local function times(v) return string.format("%.2fx", v) end

local BUILTIN_FONTS = {
    { text = "Friz Quadrata", value = "Fonts\\FRIZQT__.TTF", raw = true },
    { text = "Arial Narrow", value = "Fonts\\ARIALN.TTF", raw = true },
    { text = "Morpheus", value = "Fonts\\MORPHEUS.TTF", raw = true },
    { text = "Skurri", value = "Fonts\\SKURRI.TTF", raw = true },
}

-- Built-in fonts plus any registered with LibSharedMedia by other addons.
local function fontOptions()
    local list, seen = {}, {}
    for _, f in ipairs(BUILTIN_FONTS) do
        list[#list + 1] = f
        seen[f.value] = true
    end
    local LSM = LibStub and LibStub("LibSharedMedia-3.0", true)
    if LSM then
        for _, name in ipairs(LSM:List("font")) do
            local path = LSM:Fetch("font", name)
            if path and not seen[path] then
                seen[path] = true
                list[#list + 1] = { text = name, value = path, raw = true }
            end
        end
    end
    return list
end

-- For the pop-up alerts: their own font or the log window's.
local function alertFontOptions()
    local list = { { text = "Same as log window", value = "" } }
    for _, f in ipairs(fontOptions()) do list[#list + 1] = f end
    return list
end

local OUTLINE_OPTIONS = {
    { text = "None", value = "" },
    { text = "Outline", value = "OUTLINE" },
    { text = "Thick outline", value = "THICKOUTLINE" },
    { text = "Monochrome", value = "OUTLINE, MONOCHROME" },
}

local function autoPx(v) return v == 0 and L["Auto"] or v .. " px" end

local KINDS = {
    { "damage", "Your damage" }, { "heal", "Your heals" }, { "avoid", "Misses & avoids" },
    { "taken", "Damage taken" }, { "healIn", "Heals received" }, { "cast", "Casts" },
    { "buff", "Buffs gained" }, { "debuffIn", "Debuffs on you" }, { "debuffOut", "Debuffs you apply" },
    { "fade", "Aura fades" }, { "kill", "Kills" },
}

StaticPopupDialogs.WOMBATLOG_CONFIRM = {
    text = "%s",
    button1 = YES or "Yes",
    button2 = NO or "No",
    OnAccept = function(_, fn) fn() end,
    timeout = 0, whileDead = true, hideOnEscape = true, preferredIndex = 3,
}

local function Confirm(text, fn)
    StaticPopup_Show("WOMBATLOG_CONFIRM", text, nil, fn)
end

---------------------------------------------------------------------------
-- Pages: a scrolling column of widgets, two columns per row
---------------------------------------------------------------------------

local Page = {}
Page.__index = Page

-- left, right, bottom: insets from parent's edges (default: the settings panel's)
local function NewPage(parent, top, left, right, bottom)
    local ok, scroll = pcall(CreateFrame, "ScrollFrame", nil, parent, "ScrollFrameTemplate")
    if not ok or not scroll.ScrollBar then
        scroll = CreateFrame("ScrollFrame", nil, parent, "UIPanelScrollFrameTemplate")
    end
    scroll:SetPoint("TOPLEFT", parent, "TOPLEFT", left or SIDEBAR_W + 26, top or PAGE_TOP)
    scroll:SetPoint("BOTTOMRIGHT", parent, "BOTTOMRIGHT", -(right or 28), bottom or 8)
    local child = CreateFrame("Frame", nil, scroll)
    child:SetSize(PAGE_WIDTH, 1)
    scroll:SetScrollChild(child)
    scroll:Hide()
    return setmetatable({ scroll = scroll, child = child, y = -4, rowY = -4 }, Page)
end

-- col 2 places w beside the previous widget; dy nudges it down within that row.
-- The widget remembers where it sits on the page, for the search to scroll to it.
function Page:Add(w, h, col, dy)
    if col == 2 then
        w.pageY = self.rowY + (dy or 0)
        w:SetPoint("TOPLEFT", self.child, "TOPLEFT", COL2_X, w.pageY)
        self.y = math.min(self.y, self.rowY - h)
    else
        self.rowY = self.y
        w.pageY = self.y
        w:SetPoint("TOPLEFT", self.child, "TOPLEFT", 16, self.y)
        self.y = self.y - h
    end
    w.pageX = col == 2 and COL2_X or 16
    w.pageH = h
    self.child:SetHeight(-self.y + 20)
end

local function register(w)
    widgets[#widgets + 1] = w
    return w
end

---------------------------------------------------------------------------
-- Search index: every labeled widget of the panel's pages, with where it is
---------------------------------------------------------------------------

local searchIndex = {}
local indexing -- { tab, sub, where, page } while the panel's pages are built

local function index(w, label)
    if not indexing or type(label) ~= "string" then return end
    searchIndex[#searchIndex + 1] = {
        text = L[label], tab = indexing.tab, sub = indexing.sub, where = indexing.where,
        page = indexing.page, widget = w,
    }
end

function Page:Header(text)
    self.y = self.y - 10
    local fs = self.child:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    fs:SetText(L[text])
    local line = self.child:CreateTexture(nil, "ARTWORK")
    line:SetColorTexture(1, 0.82, 0, 0.25)
    line:SetHeight(1)
    line:SetPoint("LEFT", fs, "RIGHT", 8, 0)
    line:SetPoint("RIGHT", self.child, "RIGHT", -16, 0)
    self:Add(fs, 28)
    index(fs, text)
end

function Page:Note(text)
    local fs = self.child:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    fs:SetWidth(PAGE_WIDTH - 40)
    fs:SetJustifyH("LEFT")
    fs:SetText(L[text])
    self:Add(fs, math.max(fs:GetStringHeight(), 12) + 8)
end

function Page:Checkbox(label, bind, col)
    bind = asBind(bind)
    local cb = CreateFrame("CheckButton", nil, self.child, "UICheckButtonTemplate")
    cb:SetSize(26, 26)
    if cb.Text then cb.Text:SetText("") end
    local text = cb:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    text:SetPoint("LEFT", cb, "RIGHT", 2, 1)
    text:SetText(L[label])
    cb:SetHitRectInsets(0, -(text:GetStringWidth() + 6), 0, 0) -- label is clickable too
    cb:SetScript("OnClick", function(self)
        if not refreshing then bind.set(self:GetChecked() and true or false) end
    end)
    cb.Refresh = function() cb:SetChecked(bind.get() and true or false) end
    register(cb)
    self:Add(cb, 28, col)
    index(cb, label)
    return cb
end

function Page:Slider(label, bind, minV, maxV, step, fmt, col)
    bind = asBind(bind)
    local holder = CreateFrame("Frame", nil, self.child)
    holder:SetSize(WIDGET_W, 44)

    local title = holder:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    title:SetPoint("TOPLEFT")
    title:SetText(L[label])
    local valueText = holder:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    valueText:SetPoint("TOPRIGHT")

    local s = CreateFrame("Slider", nil, holder)
    s:SetPoint("TOPLEFT", 0, -18)
    s:SetPoint("TOPRIGHT", 0, -18)
    s:SetHeight(18)
    s:SetOrientation("HORIZONTAL")
    s:SetMinMaxValues(minV, maxV)
    s:SetValueStep(step)
    s:SetObeyStepOnDrag(true)
    s:SetHitRectInsets(0, 0, -4, -4)

    local track = s:CreateTexture(nil, "BACKGROUND")
    track:SetColorTexture(0, 0, 0, 0.6)
    track:SetPoint("LEFT")
    track:SetPoint("RIGHT")
    track:SetHeight(6)
    s:SetThumbTexture("Interface\\Buttons\\UI-SliderBar-Button-Horizontal")
    local thumb = s:GetThumbTexture()
    thumb:SetSize(32, 32)
    local fill = s:CreateTexture(nil, "BORDER")
    fill:SetColorTexture(1, 0.82, 0, 0.55)
    fill:SetPoint("LEFT", track, "LEFT")
    fill:SetPoint("RIGHT", thumb, "CENTER")
    fill:SetHeight(6)

    local function snap(v)
        v = minV + math.floor((v - minV) / step + 0.5) * step
        return tonumber(string.format("%.2f", v))
    end
    local function show(v)
        valueText:SetText(fmt and fmt(v) or tostring(v))
    end

    s:SetScript("OnValueChanged", function(_, v)
        v = snap(v)
        show(v)
        if refreshing then return end
        if v ~= bind.get() then bind.set(v) end
    end)

    holder.Refresh = function()
        local v = bind.get() or minV
        s:SetValue(v)
        show(v)
    end
    register(holder)
    self:Add(holder, 50, col)
    index(holder, label)
    return holder
end

local function optionText(o)
    return o.raw and o.text or L[o.text]
end

-- options: list of { text, value } or a function returning one; text is translated
-- unless the option has raw = true (font, profile and spell names)
function Page:Dropdown(label, bind, options, col)
    bind = asBind(bind)
    local function opts()
        return type(options) == "function" and options() or options
    end
    local holder = CreateFrame("Frame", nil, self.child)
    holder:SetSize(WIDGET_W, 48)
    local title = holder:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    title:SetPoint("TOPLEFT")
    title:SetText(L[label])

    local ok, dd = pcall(CreateFrame, "DropdownButton", nil, holder, "WowStyle1DropdownTemplate")
    if ok and dd and dd.SetupMenu then
        dd:SetPoint("TOPLEFT", 0, -18)
        dd:SetWidth(WIDGET_W - 20)
        if dd.SetDefaultText then dd:SetDefaultText(L["Choose..."]) end
        dd:SetupMenu(function(_, root)
            for _, o in ipairs(opts()) do
                root:CreateRadio(optionText(o),
                    function() return bind.get() == o.value end,
                    function()
                        bind.set(o.value)
                        C_Timer.After(0, function() dd:GenerateMenu() end)
                    end)
            end
        end)
        holder.Refresh = function() dd:GenerateMenu() end
    else
        -- fallback for clients without the modern dropdown: click cycles the options
        local b = CreateFrame("Button", nil, holder, "UIPanelButtonTemplate")
        b:SetSize(WIDGET_W - 20, 22)
        b:SetPoint("TOPLEFT", 0, -18)
        local function current()
            for _, o in ipairs(opts()) do
                if o.value == bind.get() then return optionText(o) end
            end
            return L["Choose..."]
        end
        b:SetScript("OnClick", function()
            local list, index = opts(), 0
            for i, o in ipairs(list) do
                if o.value == bind.get() then index = i end
            end
            local nextOpt = list[index % #list + 1]
            if nextOpt then bind.set(nextOpt.value) end
            b:SetText(current())
        end)
        holder.Refresh = function() b:SetText(current()) end
    end
    register(holder)
    self:Add(holder, 52, col)
    index(holder, label)
    return holder
end

function Page:Color(label, path, col, dy)
    local bind = Bind(path)
    local b = CreateFrame("Button", nil, self.child)
    b:SetSize(WIDGET_W, 24)

    local border = b:CreateTexture(nil, "BACKGROUND")
    border:SetSize(20, 20)
    border:SetPoint("LEFT")
    border:SetColorTexture(0.85, 0.85, 0.85, 1)
    local swatch = b:CreateTexture(nil, "ARTWORK")
    swatch:SetSize(18, 18)
    swatch:SetPoint("CENTER", border)
    local text = b:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    text:SetPoint("LEFT", border, "RIGHT", 8, 0)
    text:SetText(L[label])
    local hl = b:CreateTexture(nil, "HIGHLIGHT")
    hl:SetAllPoints()
    hl:SetColorTexture(1, 1, 1, 0.06)

    b.Refresh = function()
        local c = bind.get()
        swatch:SetColorTexture(c[1], c[2], c[3], 1)
    end
    local function apply(r, g, bl)
        local c = bind.get()
        c[1], c[2], c[3] = r, g, bl
        b.Refresh()
        ns.ApplyAll()
    end

    b:SetScript("OnClick", function()
        local c = bind.get()
        local r, g, bl = c[1], c[2], c[3]
        local info = {
            r = r, g = g, b = bl, hasOpacity = false,
            swatchFunc = function() apply(ColorPickerFrame:GetColorRGB()) end,
            cancelFunc = function() apply(r, g, bl) end,
        }
        if ColorPickerFrame.SetupColorPickerAndShow then
            ColorPickerFrame:SetupColorPickerAndShow(info)
        else
            ColorPickerFrame.func = info.swatchFunc
            ColorPickerFrame.cancelFunc = info.cancelFunc
            ColorPickerFrame.hasOpacity = false
            ColorPickerFrame.previousValues = { r, g, bl }
            ColorPickerFrame:SetColorRGB(r, g, bl)
            ShowUIPanel(ColorPickerFrame)
        end
    end)
    register(b)
    self:Add(b, 28 - math.min(0, dy or 0), col, dy) -- nudged down, the row grows with it
    index(b, label)
    return b
end

function Page:Button(text, onClick, col, dy, width)
    local b = CreateFrame("Button", nil, self.child, "UIPanelButtonTemplate")
    b:SetSize(width or 170, 24)
    b:SetText(L[text])
    b:SetScript("OnClick", onClick)
    self:Add(b, 32, col, dy)
    if text ~= "Test" then index(b, text) end -- every feature has one
    return b
end

function Page:EditBox(label, col)
    local holder = CreateFrame("Frame", nil, self.child)
    holder:SetSize(WIDGET_W, 48)
    local title = holder:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    title:SetPoint("TOPLEFT")
    title:SetText(L[label])
    local e = CreateFrame("EditBox", nil, holder, "InputBoxTemplate")
    e:SetSize(WIDGET_W - 30, 22)
    e:SetPoint("TOPLEFT", 6, -18)
    e:SetAutoFocus(false)
    e:SetMaxLetters(32)
    e:SetScript("OnEscapePressed", e.ClearFocus)
    e:SetScript("OnEnterPressed", e.ClearFocus)
    self:Add(holder, 50, col)
    return e
end

-- Two lists side by side: the proc list (with Remove) and recently gained buffs (with Add).
local LIST_ROWS = 12

function Page:ProcLists()
    local holder = CreateFrame("Frame", nil, self.child)
    holder:SetSize(PAGE_WIDTH - 32, 24 + LIST_ROWS * 22)
    local left = holder:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    left:SetPoint("TOPLEFT")
    left:SetText(L["Your proc list"])
    local right = holder:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    right:SetPoint("TOPLEFT", COL2_X - 16, 0)
    right:SetText(L["Recently gained buffs"])

    local function makeRow(x, i)
        local r = CreateFrame("Frame", nil, holder)
        r:SetSize(WIDGET_W, 20)
        r:SetPoint("TOPLEFT", x, -20 - (i - 1) * 22)
        r.icon = r:CreateTexture(nil, "ARTWORK")
        r.icon:SetSize(16, 16)
        r.icon:SetPoint("LEFT")
        r.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        r.text = r:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        r.text:SetPoint("LEFT", 20, 0)
        r.text:SetWidth(WIDGET_W - 86)
        r.text:SetJustifyH("LEFT")
        r.text:SetWordWrap(false)
        r.btn = CreateFrame("Button", nil, r, "UIPanelButtonTemplate")
        r.btn:SetSize(60, 18)
        r.btn:SetPoint("RIGHT")
        return r
    end
    local mine, recent = {}, {}
    for i = 1, LIST_ROWS do
        mine[i] = makeRow(0, i)
        recent[i] = makeRow(COL2_X - 16, i)
    end
    local emptyMine = holder:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    emptyMine:SetPoint("TOPLEFT", 0, -22)
    emptyMine:SetWidth(WIDGET_W)
    emptyMine:SetJustifyH("LEFT")
    emptyMine:SetText(L["Empty. Add a buff by name or spell ID above, or pick one on the right."])
    local emptyRecent = holder:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    emptyRecent:SetPoint("TOPLEFT", COL2_X - 16, -22)
    emptyRecent:SetWidth(WIDGET_W)
    emptyRecent:SetJustifyH("LEFT")
    emptyRecent:SetText(L["Buffs you gain while proc alerts are on show up here."])

    holder.Refresh = function()
        local list = ns.db.procs.list
        for i, r in ipairs(mine) do
            local entry = list[i]
            if entry then
                r.icon:SetTexture(nil)
                r.text:SetText(entry)
                r.btn:SetText(L["Remove"])
                r.btn:SetScript("OnClick", function()
                    ns.Alerts:RemoveProc(i)
                    holder.Refresh()
                end)
                r:Show()
            else
                r:Hide()
            end
        end
        emptyMine:SetShown(#list == 0)
        local auras = ns.Alerts.recentAuras or {}
        for i, r in ipairs(recent) do
            local a = auras[i]
            if a then
                r.icon:SetTexture(a.icon or 134400)
                r.text:SetText(a.name)
                r.btn:SetText(L["Add"])
                r.btn:SetEnabled(not ns.Alerts:HasProc(a.name))
                r.btn:SetScript("OnClick", function()
                    ns.Alerts:AddProc(a.name)
                    holder.Refresh()
                end)
                r:Show()
            else
                r:Hide()
            end
        end
        emptyRecent:SetShown(#auras == 0)
    end
    register(holder)
    self:Add(holder, 30 + LIST_ROWS * 22)
    return holder
end

-- A list of spell names or IDs at path (an array in ns.db), each with Remove.
local NAME_ROWS = 8

function Page:NameList(label, path, col)
    local bind = Bind(path)
    local holder = CreateFrame("Frame", nil, self.child)
    holder:SetSize(WIDGET_W, 22 + NAME_ROWS * 22)
    local title = holder:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    title:SetPoint("TOPLEFT")
    title:SetText(L[label])
    local rows = {}
    for i = 1, NAME_ROWS do
        local r = CreateFrame("Frame", nil, holder)
        r:SetSize(WIDGET_W, 20)
        r:SetPoint("TOPLEFT", 0, -20 - (i - 1) * 22)
        r.text = r:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        r.text:SetPoint("LEFT")
        r.text:SetWidth(WIDGET_W - 70)
        r.text:SetJustifyH("LEFT")
        r.text:SetWordWrap(false)
        r.btn = CreateFrame("Button", nil, r, "UIPanelButtonTemplate")
        r.btn:SetSize(64, 18)
        r.btn:SetPoint("RIGHT")
        rows[i] = r
    end
    local empty = holder:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    empty:SetPoint("TOPLEFT", 0, -22)
    empty:SetText(L["Empty"])
    holder.Refresh = function()
        local list = bind.get()
        for i, r in ipairs(rows) do
            local e = list[i]
            if e then
                local id = tonumber(e)
                local info = id and ns.SpellInfo(id)
                r.text:SetText(info and info.name and (info.name .. " (" .. id .. ")") or e)
                r.btn:SetText(L["Remove"])
                r.btn:SetScript("OnClick", function()
                    table.remove(list, i)
                    holder.Refresh()
                    ns.ApplyAll()
                end)
                r:Show()
            else
                r:Hide()
            end
        end
        empty:SetShown(#list == 0)
    end
    register(holder)
    self:Add(holder, 26 + NAME_ROWS * 22, col)
    return holder
end

-- A fixed set of entries the user can move up and down. getList returns the keys
-- in order, setList saves a new order, labels maps keys to names.
function Page:OrderList(label, getList, setList, labels)
    local count = #getList()
    local holder = CreateFrame("Frame", nil, self.child)
    holder:SetSize(WIDGET_W + 60, 20 + count * 22)
    local title = holder:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    title:SetPoint("TOPLEFT")
    title:SetText(L[label])

    local function move(i, delta)
        local list = getList()
        local j = i + delta
        if not list[j] then return end
        list[i], list[j] = list[j], list[i]
        setList(list)
        ns.ApplyAll()
        holder.Refresh()
    end

    local rows = {}
    for i = 1, count do
        local r = CreateFrame("Frame", nil, holder)
        r:SetSize(WIDGET_W + 60, 20)
        r:SetPoint("TOPLEFT", 0, -20 - (i - 1) * 22)
        r.text = r:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        r.text:SetPoint("LEFT", 4, 0)
        r.up = CreateFrame("Button", nil, r, "UIPanelButtonTemplate")
        r.up:SetSize(56, 18)
        r.up:SetPoint("RIGHT", -60, 0)
        r.up:SetText(L["Up"])
        r.up:SetScript("OnClick", function() move(i, -1) end)
        r.down = CreateFrame("Button", nil, r, "UIPanelButtonTemplate")
        r.down:SetSize(56, 18)
        r.down:SetPoint("RIGHT")
        r.down:SetText(L["Down"])
        r.down:SetScript("OnClick", function() move(i, 1) end)
        local stripe = r:CreateTexture(nil, "BACKGROUND")
        stripe:SetAllPoints()
        stripe:SetColorTexture(1, 1, 1, i % 2 == 0 and 0.03 or 0.06)
        rows[i] = r
    end

    holder.Refresh = function()
        local list = getList()
        for i, r in ipairs(rows) do
            r.text:SetText(i .. ".  " .. (labels[list[i]] and L[labels[list[i]]] or list[i] or ""))
            r.up:SetEnabled(i > 1)
            r.down:SetEnabled(i < #list)
        end
    end
    register(holder)
    self:Add(holder, 26 + count * 22)
    return holder
end

-- Two lists side by side: your reminders (type toggle, remove) and class suggestions (add).
local MODE_TEXT = { usable = "Usable", buff = "Buff", debuff = "Debuff", interrupt = "Interrupt" }

function Page:ReminderLists()
    local holder = CreateFrame("Frame", nil, self.child)
    holder:SetSize(PAGE_WIDTH - 32, 24 + LIST_ROWS * 22)
    local left = holder:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    left:SetPoint("TOPLEFT")
    left:SetText(L["Your reminders"])
    local right = holder:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    right:SetPoint("TOPLEFT", COL2_X - 16, 0)
    right:SetText(L["Suggestions for your class"])

    local function makeRow(x, i, twoButtons)
        local r = CreateFrame("Frame", nil, holder)
        r:SetSize(WIDGET_W, 20)
        r:SetPoint("TOPLEFT", x, -20 - (i - 1) * 22)
        r.icon = r:CreateTexture(nil, "ARTWORK")
        r.icon:SetSize(16, 16)
        r.icon:SetPoint("LEFT")
        r.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        r.text = r:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        r.text:SetPoint("LEFT", 20, 0)
        r.text:SetWidth(WIDGET_W - (twoButtons and 150 or 86))
        r.text:SetJustifyH("LEFT")
        r.text:SetWordWrap(false)
        r.btn = CreateFrame("Button", nil, r, "UIPanelButtonTemplate")
        r.btn:SetPoint("RIGHT")
        if twoButtons then
            r.btn:SetSize(24, 18)
            r.btn:SetText("X")
            r.mode = CreateFrame("Button", nil, r, "UIPanelButtonTemplate")
            r.mode:SetSize(58, 18)
            r.mode:SetPoint("RIGHT", r.btn, "LEFT", -2, 0)
            -- the key shown on the icon; saved on Enter or when the box loses focus
            r.keyBox = CreateFrame("EditBox", nil, r, "InputBoxTemplate")
            r.keyBox:SetSize(36, 18)
            r.keyBox:SetPoint("RIGHT", r.mode, "LEFT", -4, 0)
            r.keyBox:SetAutoFocus(false)
            r.keyBox:SetMaxLetters(8)
            r.keyBox:SetScript("OnEscapePressed", r.keyBox.ClearFocus)
            r.keyBox:SetScript("OnEnterPressed", r.keyBox.ClearFocus)
            r.keyBox:SetScript("OnEditFocusLost", function(box)
                if r.index then ns.Reminders:SetKey(r.index, box:GetText()) end
            end)
        else
            r.btn:SetSize(60, 18)
            r.btn:SetText(L["Add"])
        end
        return r
    end
    local mine, suggested = {}, {}
    for i = 1, LIST_ROWS do
        mine[i] = makeRow(0, i, true)
        suggested[i] = makeRow(COL2_X - 16, i, false)
    end
    local emptyMine = holder:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    emptyMine:SetPoint("TOPLEFT", 0, -22)
    emptyMine:SetWidth(WIDGET_W)
    emptyMine:SetJustifyH("LEFT")
    emptyMine:SetText(L["Empty. Add a spell by name or spell ID above, or pick a suggestion on the right."])
    local emptySuggested = holder:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    emptySuggested:SetPoint("TOPLEFT", COL2_X - 16, -22)
    emptySuggested:SetWidth(WIDGET_W)
    emptySuggested:SetJustifyH("LEFT")
    emptySuggested:SetText(L["No more suggestions for your class and level."])

    holder.Refresh = function()
        -- only this class's reminders; i is the index into the whole list
        local list, visible = ns.db.reminders.list, ns.Reminders:Visible()
        for row, r in ipairs(mine) do
            local i = visible[row]
            local entry = i and list[i]
            if entry then
                local name, icon = ns.Reminders.Describe(entry.spell)
                r.icon:SetTexture(icon)
                r.text:SetText(name)
                r.mode:SetText(MODE_TEXT[entry.mode] and L[MODE_TEXT[entry.mode]] or entry.mode)
                r.index = i
                if not r.keyBox:HasFocus() then r.keyBox:SetText(entry.key or "") end
                r.mode:SetScript("OnClick", function()
                    ns.Reminders:ToggleMode(i)
                    holder.Refresh()
                end)
                r.btn:SetScript("OnClick", function()
                    ns.Reminders:Remove(i)
                    holder.Refresh()
                end)
                r:Show()
            else
                r.index = nil
                r:Hide()
            end
        end
        emptyMine:SetShown(#visible == 0)
        local sugg = ns.Reminders:Suggestions()
        for i, r in ipairs(suggested) do
            local sg = sugg[i]
            if sg then
                r.icon:SetTexture(sg.icon or 134400)
                r.text:SetText(sg.name .. " |cff999999(" .. L[MODE_TEXT[sg.mode]] .. ")|r")
                r.btn:SetScript("OnClick", function()
                    ns.Reminders:Add(sg.text, sg.mode)
                    holder.Refresh()
                end)
                r:Show()
            else
                r:Hide()
            end
        end
        emptySuggested:SetShown(#sugg == 0)
    end
    register(holder)
    self:Add(holder, 30 + LIST_ROWS * 22)
    return holder
end

---------------------------------------------------------------------------
-- The same "Position" block for everything that can be moved: unlock, reset, and
-- whatever else places it (extra). module: returns the object with .unlocked and
-- :SetLocked; reset: puts the saved position back to the default.
---------------------------------------------------------------------------

local function PositionBlock(p, unlockLabel, module, reset, extra)
    p:Header("Position")
    p:Checkbox(unlockLabel, {
        get = function() return module().unlocked and true or false end,
        set = function(v) module():SetLocked(not v) end,
    })
    p:Button("Reset position", function()
        reset()
        ns.ApplyAll(true)
    end, 2)
    if extra then extra() end
end

local function resetXY(key)
    return function()
        local S, D = ns.db[key], ns.defaults[key]
        S.x, S.y = D.x, D.y
    end
end

---------------------------------------------------------------------------
-- Combat log
---------------------------------------------------------------------------

local function BuildLogLayout(p)
    p:Header("Layout")
    p:Slider("Window width", "appearance.width", 200, 600, 10, px)
    p:Slider("Max rows", "behaviour.lines", 3, 30, 1, nil, 2)
    p:Slider("Row height", "appearance.rowHeight", 14, 40, 1, px)
    p:Slider("Row spacing", "appearance.rowGap", 0, 10, 1, px, 2)
    p:Slider("Row background opacity", "appearance.rowBgOpacity", 0, 1, 0.05, pct)
    p:Checkbox("Show spell icons", "appearance.showIcons")
    p:Checkbox("Show spell names", "appearance.showNames", 2)
    p:Checkbox("Incoming events on the right", "appearance.mirrorIncoming")
    p:Checkbox("Outgoing events on the right", "appearance.mirrorOutgoing", 2)
    p:Checkbox("Newest row on top", "appearance.newestOnTop")
    p:Checkbox("Dim older rows", "appearance.ageDim", 2)

    p:Header("Window border")
    p:Checkbox("Show a border around the window", "appearance.border.enabled")
    p:Color("Border color", "appearance.border.color", 2)
    p:Slider("Border thickness", "appearance.border.size", 1, 6, 1, px)
    p:Slider("Space to the border", "appearance.border.padding", 0, 20, 1, px, 2)
    p:Slider("Background inside the border", "appearance.border.bgOpacity", 0, 1, 0.05, pct)

    p:Header("Text")
    p:Dropdown("Number font", "appearance.amountFont", fontOptions)
    p:Dropdown("Name font", "appearance.nameFont", fontOptions, 2)
    p:Slider("Number size", "appearance.amountSize", 8, 28, 1)
    p:Slider("Name size", "appearance.nameSize", 8, 24, 1, nil, 2)
    p:Dropdown("Outline", "appearance.outline", OUTLINE_OPTIONS)
    p:Dropdown("Number format", "appearance.numberFormat", {
        { text = "Full (12,345)", value = "full" },
        { text = "Short (12.3k)", value = "short" },
    }, 2)
end

local function BuildLogHeader(p)
    p:Header("Header")
    p:Note("The line above the rows with live numbers for the current fight.")
    p:Checkbox("Show header", "appearance.header.show")
    p:Checkbox("DPS", "appearance.header.dps")
    p:Checkbox("HPS", "appearance.header.hps", 2)
    p:Checkbox("Fight timer", "appearance.header.timer")
    p:Checkbox("Damage / taken totals", "appearance.header.totals", 2)
    p:Checkbox("Biggest hit", "appearance.header.biggest")
end

local function BuildLogCrits(p)
    p:Header("Crit rows")
    p:Note("Crit rows always get a bigger number and a thicker accent bar. These add the extras on top.")
    p:Checkbox("Pop-in animation", "crit.pop")
    p:Slider("Pop size", "crit.popScale", 1.1, 2.5, 0.1, times, 2)
    p:Checkbox("Shine sweep", "crit.shine")
    p:Checkbox("Flash", "crit.flash", 2)
    p:Checkbox("Row tint", "crit.glow")
    p:Checkbox("Icon border", "crit.iconBorder", 2)
    p:Checkbox("CRIT tag", "crit.tag")
    p:Slider("Crit number size", "appearance.critSize", 10, 40, 1)
    p:Color("Crit highlight color", "colors.crit", 2)
    p:Button("Replay crit animation", function() ns.Display:ReplayCrits() end)
end

local function BuildLogColors(p)
    p:Header("Row types")
    local kinds = {}
    for _, k in ipairs(KINDS) do
        if k[1] ~= "damage" then kinds[#kinds + 1] = k end
    end
    for i, k in ipairs(kinds) do
        p:Color(k[2], "colors." .. k[1], (i % 2 == 0) and 2 or nil)
    end

    p:Header("Damage schools")
    p:Note("Your damage rows use the color of the spell's school. The crit color is on the Crits tab.")
    local i = 0
    for _, mask in ipairs({ 1, 2, 4, 8, 16, 32, 64 }) do
        i = i + 1
        p:Color(ns.SCHOOL_NAMES[mask], "colors.schools." .. mask, (i % 2 == 0) and 2 or nil)
    end

    p.y = p.y - 8
    p:Button("Reset all colors", function()
        Confirm(L["Reset all colors to their defaults?"], function()
            ns.db.colors = ns.CopyTable(ns.defaults.colors)
            ns.ApplyAll(true)
        end)
    end)
end

local function BuildLogEvents(p)
    p:Header("Events to show")
    for i, k in ipairs(KINDS) do
        p:Checkbox(k[2], "behaviour.show." .. k[1], (i % 2 == 0) and 2 or nil)
    end

    p:Header("Damage over time")
    p:Checkbox("Pin running DoTs", "behaviour.pinDots")
    p:Note("One row per DoT on your target that counts up its damage, ticks and crit ticks, with the time left. When the DoT runs out, the row scrolls away like any other.")

    p:Header("Filters")
    p:Slider("Min amount: your hits & heals", "behaviour.minAmountOut", 0, 5000, 10)
    p:Slider("Min amount: incoming", "behaviour.minAmountIn", 0, 5000, 10, nil, 2)
    p:Checkbox("Only crits: your hits & heals", "behaviour.hideNormalOut")
    p:Checkbox("Only crits: incoming", "behaviour.hideNormalIn", 2)
    p:Note("Incoming covers damage taken and heals on you. Hidden rows still count toward DPS, HPS and totals.")
    p:Checkbox("Strict group filter", "behaviour.strict")
    p:Note("In a group, hits on your target that can't be matched to your own swing or cast are dropped. Turn this off to show them dimmed instead. They never count toward your DPS. (Not needed on Classic clients: there every hit comes with its source.)")
end

local function BuildLogWindow(p)
    local P = function() return ns.db.position end
    local sw, sh = math.ceil(GetScreenWidth()), math.ceil(GetScreenHeight())

    p:Header("Visibility")
    p:Checkbox("Show the combat log window", "behaviour.enabled")
    p:Note("Turned off, the window and its swing timer stay hidden. Stats, the journal and the alerts keep running.")
    p:Dropdown("Show the window", "behaviour.visibility", {
        { text = "Only in combat", value = "combat" },
        { text = "Always", value = "always" },
    })
    p:Slider("Stay after combat", "behaviour.linger", 0, 30, 1, wholeSecs, 2)
    p:Slider("Fade-in time", "behaviour.fadeIn", 0, 2, 0.05, secs)
    p:Slider("Fade-out time", "behaviour.fadeOut", 0, 3, 0.05, secs, 2)
    p:Checkbox("Clear the log when a new fight starts", "behaviour.clearOnNewFight")

    p:Header("Position")
    p:Checkbox("Unlock (drag the window to move it)", {
        get = function() return not ns.locked end,
        set = function(v) ns.Display:SetLocked(not v) end,
    })
    p:Slider("Horizontal position", "position.x", -sw, sw, 1)
    p:Slider("Vertical position", "position.y", -sh, sh, 1, nil, 2)
    p:Slider("Scale", {
        get = function() return P().scale end,
        set = function(v)
            -- keep the window's center where it is on screen
            local pos = P()
            local ratio = pos.scale / v
            pos.x = math.floor(pos.x * ratio + 0.5)
            pos.y = math.floor(pos.y * ratio + 0.5)
            pos.scale = v
            ns.ApplyAll(true)
        end,
    }, 0.5, 3, 0.05, times)
    p:Slider("Window opacity", "position.alpha", 0.1, 1, 0.05, pct, 2)
    p:Dropdown("Frame layer", "position.strata", {
        { text = "Background", value = "BACKGROUND" },
        { text = "Low", value = "LOW" },
        { text = "Medium", value = "MEDIUM" },
        { text = "High", value = "HIGH" },
        { text = "Dialog", value = "DIALOG" },
    })
    p:Note("The layer only matters when other windows overlap. While this panel is open, the window is drawn on top so you can see it.")
    p:Button("Center on screen", function()
        P().x, P().y = 0, 0
        ns.ApplyAll(true)
    end)
    p:Button("Reset position", function()
        local D = ns.defaults.position
        P().x, P().y, P().scale = D.x, D.y, D.scale
        ns.ApplyAll(true)
    end, 2)
end

---------------------------------------------------------------------------
-- Crit alerts
---------------------------------------------------------------------------

local SOUND_CHANNELS = {
    { text = "Master", value = "Master" },
    { text = "Sound effects", value = "SFX" },
    { text = "Dialog", value = "Dialog" },
    { text = "Ambience", value = "Ambience" },
}

local function BuildAlertVisual(p)
    p:Header("Visual crit alert")
    p:Note("A separate pop-up over your character whenever you land a crit. It works independently of the log window and its filters.")
    p:Checkbox("Show visual alert", "alerts.visual.enabled")
    p:Checkbox("Include heal crits", "alerts.visual.heals", 2)
    p:Slider("Min amount", "alerts.visual.minAmount", 0, 5000, 10)
    p:Slider("Display time", "alerts.visual.duration", 0.5, 3, 0.1, secs, 2)

    PositionBlock(p, "Unlock (drag the alert to move it)", function() return ns.Alerts.crit end, function()
        local V, D = ns.db.alerts.visual, ns.defaults.alerts.visual
        V.x, V.y = D.x, D.y
    end)

    p:Header("Look")
    p:Slider("Number size", "alerts.visual.size", 20, 80, 1)
    p:Slider("Scale", "alerts.visual.scale", 0.5, 2, 0.05, times, 2)
    p:Checkbox("Spell icon", "alerts.visual.showIcon")
    p:Checkbox("Spell name", "alerts.visual.showName", 2)
    p:Checkbox("Glow burst", "alerts.visual.glow")
    p:Checkbox("Use crit highlight color", "alerts.visual.useCritColor", 2)
    p:Color("Custom alert color", "alerts.visual.color")

    p:Header("Text")
    p:Dropdown("Number font", "alerts.visual.font", alertFontOptions)
    p:Dropdown("Name font", "alerts.visual.nameFont", alertFontOptions, 2)
    p:Dropdown("Outline", "alerts.visual.outline", OUTLINE_OPTIONS)

    p:Button("Test", function() ns.Alerts:Test() end)
end

local function BuildAlertSound(p)
    p:Header("Sound crit alert")
    p:Checkbox("Play sound", "alerts.sound.enabled")
    p:Checkbox("Include heal crits", "alerts.sound.heals", 2)
    p:Dropdown("Sound", {
        get = function() return ns.db.alerts.sound.sound end,
        set = function(v)
            ns.db.alerts.sound.sound = v
            ns.Alerts:PlayConfigured() -- preview on pick
        end,
    }, ns.Alerts.SoundOptions)
    p:Dropdown("Sound channel", "alerts.sound.channel", SOUND_CHANNELS, 2)
    p:Slider("Min amount", "alerts.sound.minAmount", 0, 5000, 10)
    p:Slider("Min time between sounds", "alerts.sound.throttle", 0, 1, 0.05, secs, 2)
    p:Button("Play sound", function() ns.Alerts:PlayConfigured() end)
end

local function BuildAlertStreaks(p)
    p:Header("Crit streaks")
    p:Note("Crits in a row add a growing \"x3 CRIT STREAK\" banner to the crit alert. Any normal hit or miss ends the streak.")
    p:Checkbox("Show crit streaks", "alerts.streak.enabled")
    p:Checkbox("Rising sound with the streak", "alerts.streak.escalatingSound", 2)
    p:Note("The rising sound is your crit sound (Sound tab), raised a little more with every crit. Only the WombatUI sounds can be raised; others play unchanged.")
    p:Slider("Show from streak", "alerts.streak.min", 2, 5, 1, function(v) return "x" .. v end)
    p:Button("Test x3", function() ns.Alerts:TestStreak(3) end, 2, -12, 100)

    p:Header("Record alert")
    p:Note("When a hit beats one of your personal records, the crit alert shows \"NEW RECORD!\". Which records are tracked is set under Fight summary.")
    p:Checkbox("Record banner", "alerts.record.banner")
    p:Checkbox("Record fanfare sound", "alerts.record.sound", 2)
    p:Button("Test record", function() ns.Alerts:TestRecord() end)
end

---------------------------------------------------------------------------
-- Proc alerts
---------------------------------------------------------------------------

local function BuildProcGeneral(p)
    p:Header("Proc & buff alerts")
    p:Note("Shows a separate alert, with an optional sound, whenever you gain a buff from your list (Buffs tab). Useful for procs like Clearcasting or Overpower windows.")
    p:Checkbox("Enable proc alerts", "procs.enabled")
    p:Checkbox("Play sound", "procs.sound", 2)
    p:Dropdown("Sound", {
        get = function() return ns.db.procs.soundChoice end,
        set = function(v)
            ns.db.procs.soundChoice = v
            ns.Alerts:PlayProcSound()
        end,
    }, ns.Alerts.SoundOptions)
    p:Dropdown("Sound channel", "procs.channel", SOUND_CHANNELS, 2)
    p:Button("Test", function() ns.Alerts:TestProc() end)

    PositionBlock(p, "Unlock (drag the alert to move it)", function() return ns.Alerts.proc end, resetXY("procs"))
end

local function BuildProcBuffs(p)
    p:Header("Buffs to watch")
    local box = p:EditBox("Buff name or spell ID")
    local lists
    p:Button("Add", function()
        if ns.Alerts:AddProc(box:GetText()) then
            box:SetText("")
            box:ClearFocus()
            lists.Refresh()
        end
    end, 2, -18, 100)
    lists = p:ProcLists()
end

local function BuildProcLook(p)
    p:Header("Look")
    p:Slider("Display time", "procs.duration", 0.5, 4, 0.1, secs)
    p:Slider("Text size", "procs.size", 16, 60, 1, nil, 2)
    p:Slider("Scale", "procs.scale", 0.5, 2, 0.05, times)
    p:Color("Proc color", "procs.color", 2)
    p:Checkbox("Buff icon", "procs.showIcon")
    p:Checkbox("Buff name", "procs.showName", 2)
    p:Checkbox("Glow burst", "procs.glow")
    p:Button("Test", function() ns.Alerts:TestProc() end, 2, -2, 100)
end

---------------------------------------------------------------------------
-- Swing timer
---------------------------------------------------------------------------

local function BuildSwing(p)
    p:Header("Swing timer")
    p:Note("A thin lane in the log window, right under the header, that restarts with every auto-attack. When main hand, off hand or ranged run at the same time, they share the lane. It moves, scales and fades with the log window.")
    p:Checkbox("Show swing timer", "swing.enabled")
    p:Checkbox("Time left", "swing.showTime", 2)
    p:Checkbox("Off-hand bar", "swing.offhand")
    p:Checkbox("Ranged bar (Auto Shot, wands)", "swing.ranged", 2)

    p:Header("Look")
    p:Slider("Lane height", "swing.height", 3, 20, 1, px)
    p:Button("Test", function() ns.Swing:Test() end, 2, -12, 100)
    p:Color("Main hand", "swing.color")
    p:Color("Off hand", "swing.offColor", 2)
    p:Color("Ranged", "swing.rangedColor")
    p:Note("Time left is only drawn when a bar is at least 7 px high.")
end

---------------------------------------------------------------------------
-- Global cooldown
---------------------------------------------------------------------------

local function BuildGCD(p)
    p:Header("Global cooldown")
    p:Note("A ring at your mouse cursor that runs down while the global cooldown keeps you from casting, and only shows then. In its last moments the game already takes your next spell (the spell queue window): the ring changes color, so press the next key now.")
    p:Checkbox("Show global cooldown ring", "gcd.enabled")
    p:Button("Test", function() ns.GCD:Test() end, 2, -2, 100)
    p:Checkbox("Only in combat", "gcd.combatOnly")
    p:Checkbox("Color in the spell queue window", "gcd.queue", 2)

    p:Header("Look")
    p:Slider("Size", "gcd.size", 16, 128, 1, px)
    p:Slider("Opacity", "gcd.alpha", 0.1, 1, 0.05, pct, 2)
    p:Dropdown("Thickness", "gcd.thickness", {
        { text = "Thin", value = "thin" },
        { text = "Normal", value = "normal" },
        { text = "Thick", value = "thick" },
    })
    p:Dropdown("Direction", "gcd.fill", {
        { text = "Runs empty", value = false },
        { text = "Fills up", value = true },
    }, 2)
    p:Checkbox("Faint full ring behind it", "gcd.background")
    p:Color("Ring", "gcd.color")
    p:Color("Spell queue window", "gcd.queueColor", 2)

    p:Header("Position")
    p:Slider("Horizontal offset", "gcd.dx", -100, 100, 1, px)
    p:Slider("Vertical offset", "gcd.dy", -100, 100, 1, px, 2)
    p:Note("The spell queue window is the game's setting (SpellQueueWindow, 400 ms unless changed). Forever and Retail may keep the global cooldown secret in combat; then your casts start the ring with its last known length, and spells without a global cooldown can start it too. /wl debug shows what the game says right now.")
end

---------------------------------------------------------------------------
-- Resource display
---------------------------------------------------------------------------

local TEXT_MODES = {
    { text = "None", value = "none" },
    { text = "Value (12.3k)", value = "value" },
    { text = "Value / max", value = "valuemax" },
    { text = "Percent", value = "percent" },
    { text = "Missing (-1.2k)", value = "deficit" },
}

local function BuildResGeneral(p)
    p:Header("Personal resource display")
    p:Note("Health, power, druid mana, combo points and a cast bar under your character. On Forever and Retail the game keeps your health and power secret from addons in combat: the bars still fill correctly, but numbers in the text may disappear while you fight.")
    p:Checkbox("Show resource display", "resources.enabled")
    p:Button("Test", function() ns.Resources:Test() end, 2, -2, 100)

    PositionBlock(p, "Unlock (drag the display to move it)", function() return ns.Resources end,
        resetXY("resources"), function()
        local sw, sh = math.ceil(GetScreenWidth()), math.ceil(GetScreenHeight())
        p:Slider("Horizontal position", "resources.x", -sw, sw, 1)
        p:Slider("Vertical position", "resources.y", -sh, sh, 1, nil, 2)
    end)

    p:Header("Visibility")
    p:Dropdown("Show when", "resources.visibility", {
        { text = "In combat or not full", value = "combatOrNotFull" },
        { text = "Only in combat", value = "combat" },
        { text = "Always", value = "always" },
    })
    p:Slider("Opacity", "resources.alpha", 0.1, 1, 0.05, pct, 2)
    p:Slider("Fade-in time", "resources.fadeIn", 0, 2, 0.05, secs)
    p:Slider("Fade-out time", "resources.fadeOut", 0, 3, 0.05, secs, 2)
    p:Checkbox("Power counts for \"not full\"", "resources.power.countForVisibility")
    p:Note("Rage counts while it is above 0; mana, energy and focus count while they are below full.")
end

local function BuildResLook(p)
    p:Header("Look")
    p:Slider("Width", "resources.width", 80, 500, 5, px)
    p:Slider("Scale", "resources.scale", 0.5, 2.5, 0.05, times, 2)
    p:Slider("Spacing", "resources.spacing", 0, 10, 1, px)
    p:Slider("Background opacity", "resources.bgOpacity", 0, 1, 0.05, pct, 2)
    p:Dropdown("Bar texture", "resources.texture", ns.Resources.TextureOptions)
    p:Dropdown("Background", "resources.bgStyle", {
        { text = "Fade (like the log rows)", value = "fade" },
        { text = "Solid", value = "solid" },
    }, 2)
    p:Checkbox("Gloss", "resources.gloss")
    p:Checkbox("Thin border", "resources.border", 2)
    p:Checkbox("Smooth bar movement", "resources.smooth")

    p:Header("Bar order")
    p:Note("Top to bottom. The cast bar comes and goes: at the top it appears over the display, at the bottom under it, and in between it keeps its place free so nothing jumps.")
    p:OrderList("Bars", ns.Resources.Order, function(list) ns.db.resources.order = list end, {
        health = "Health", power = "Power", druidMana = "Druid mana",
        combo = "Combo points", castbar = "Cast bar",
    })
    p:Button("Reset order", function()
        ns.db.resources.order = ns.CopyTable(ns.defaults.resources.order)
        ns.ApplyAll(true)
    end)
end

local function BuildResHealth(p)
    p:Header("Health")
    p:Checkbox("Health bar", "resources.health.enabled")
    p:Checkbox("Class color", "resources.health.classColor", 2)
    p:Slider("Height", "resources.health.height", 4, 40, 1, px)
    p:Color("Custom color", "resources.health.color", 2)
    p:Dropdown("Left text", "resources.health.textLeft", TEXT_MODES)
    p:Dropdown("Right text", "resources.health.textRight", TEXT_MODES, 2)
    p:Slider("Text size", "resources.health.textSize", 7, 20, 1)
end

local function BuildResPower(p)
    p:Header("Power")
    p:Checkbox("Power bar (mana, rage, energy)", "resources.power.enabled")
    p:Checkbox("Power type color", "resources.power.typeColor", 2)
    p:Slider("Height", "resources.power.height", 2, 30, 1, px)
    p:Color("Custom color", "resources.power.color", 2)
    p:Dropdown("Left text", "resources.power.textLeft", TEXT_MODES)
    p:Dropdown("Right text", "resources.power.textRight", TEXT_MODES, 2)
    p:Slider("Text size", "resources.power.textSize", 7, 20, 1)
    p:Checkbox("Mark the cost of the spell you cast", "resources.power.costMark")
    p:Color("Cost color", "resources.power.costColor", 2)

    p:Header("Druid mana")
    p:Checkbox("Mana bar in bear and cat form", "resources.druidMana.enabled")
    p:Color("Color", "resources.druidMana.color", 2)
    p:Slider("Height", "resources.druidMana.height", 2, 20, 1, px)
end

local function BuildResCombo(p)
    p:Header("Combo points")
    p:Checkbox("Combo point bar", "resources.combo.enabled")
    p:Checkbox("Only when you have combo points", "resources.combo.onlyWhenActive", 2)
    p:Dropdown("Style", "resources.combo.style", {
        { text = "Bar", value = "bar" },
        { text = "Squares", value = "squares" },
        { text = "Circles", value = "circles" },
        { text = "Diamonds", value = "diamonds" },
    })
    p:Slider("Height / size", "resources.combo.height", 2, 32, 1, px, 2)
    p:Slider("Gap", "resources.combo.gap", 0, 12, 1, px)
    p:Checkbox("Segment lines", "resources.combo.ticks", 2)
    p:Note("Squares share the display's width. Circles and diamonds are as wide as they are high and sit centered. Gap and segment lines: gap for squares, circles and diamonds, segment lines for the bar.")

    p:Header("Color")
    p:Color("Color", "resources.combo.color")
    p:Checkbox("Color gradient", "resources.combo.gradient", 2)
    p:Color("Last point color", "resources.combo.color2")
    p:Note("With a gradient, the first point gets the first color, the last point the second and the points between blend from one to the other.")
end

local function BuildResCast(p)
    p:Header("Cast bar")
    p:Checkbox("Cast bar", "resources.castbar.enabled")
    p:Checkbox("Spell icon", "resources.castbar.icon", 2)
    p:Checkbox("Spell name", "resources.castbar.name")
    p:Checkbox("Time left", "resources.castbar.time", 2)
    p:Slider("Height", "resources.castbar.height", 6, 30, 1, px)
    p:Slider("Text size", "resources.castbar.textSize", 7, 20, 1, nil, 2)
    p:Color("Color", "resources.castbar.color")
    p:Color("Uninterruptible", "resources.castbar.uninterruptibleColor", 2)
    p:Checkbox("Hide the game's cast bar", "resources.castbar.hideBlizzard")
    p:Note("Hides the game's own cast bar while the resource display is on. With the display off, it is always back.")
end

---------------------------------------------------------------------------
-- Spell reminders
---------------------------------------------------------------------------

local function BuildRemGeneral(p)
    p:Header("Spell reminders")
    p:Note("Icons that light up while a spell from your list (Spells tab) wants attention. \"Usable\": the spell is usable right now and off cooldown, such as Riposte after a parry or Overpower after a dodge. \"Buff\": your buff of that name is missing or about to run out, such as Battle Shout or Arcane Intellect. \"Debuff\": your debuff of that name on your hostile target is missing or about to run out, such as a DoT, Sunder Armor or Hunter's Mark. \"Interrupt\": the spell is usable while your hostile target casts something you can interrupt, such as Kick or Counterspell.")
    p:Checkbox("Enable spell reminders", "reminders.enabled")
    p:Checkbox("Only in combat (default for each reminder)", "reminders.combatOnly", 2)
    p:Slider("Refresh buffs with less than", "reminders.refreshAt", 0, 60, 1, function(v)
        return v == 0 and L["only when missing"] or L["%ss left"]:format(v)
    end)
    p:Button("Test", function() ns.Reminders:Test() end, 2, -12, 100)
    p:Slider("Refresh debuffs with less than", "reminders.debuffRefreshAt", 0, 15, 0.5, function(v)
        return v == 0 and L["only when missing"] or L["%ss left"]:format(v)
    end)
    p:Note("Buff and debuff reminders are dimmed while you can't cast the spell (no mana, on cooldown, target out of range).")

    PositionBlock(p, "Unlock (drag the icons to move them)", function() return ns.Reminders end, resetXY("reminders"))

    p:Header("Hidden in combat")
    p:Note("On Forever and Retail the game hides auras from addons during combat. Reminders then go on from what they last saw and from your own casts: a debuff you cast counts as on the target for its normal duration, even if it was resisted or dispelled. Classic clients always see the real auras.")
    p:Note("Cooldowns can be hidden there in combat, too: a \"Usable\" reminder then disappears when you cast the spell and comes back when its normal cooldown (from the game data, without talents) is over. Whether you have enough mana, rage or energy can only be checked while the game shows it. /wl debug lists what is readable right now.")

    p:Header("Default sound")
    p:Checkbox("Play a sound when a reminder comes up", "reminders.sound")
    p:Dropdown("Sound", {
        get = function() return ns.db.reminders.soundChoice end,
        set = function(v)
            local R = ns.db.reminders
            R.soundChoice = v
            ns.Alerts.PlaySound(v, R.channel)
        end,
    }, ns.Alerts.SoundOptions)
    p:Dropdown("Sound channel", "reminders.channel", SOUND_CHANNELS, 2)
end

local function BuildRemSpells(p)
    p:Header("Spells to watch")
    local box = p:EditBox("Spell name or spell ID")
    local addMode = "usable"
    p:Dropdown("Remind when", {
        get = function() return addMode end,
        set = function(v) addMode = v end,
    }, {
        { text = "Usable (Riposte, Overpower)", value = "usable" },
        { text = "Buff missing (Battle Shout)", value = "buff" },
        { text = "Debuff missing on target (Sunder, DoTs)", value = "debuff" },
        { text = "Interrupt (target is casting)", value = "interrupt" },
    }, 2)
    local keyBox = p:EditBox("Key to show (optional, e.g. Q or S-2)")
    keyBox:SetMaxLetters(8)
    local lists
    p:Button("Add", function()
        if ns.Reminders:Add(box:GetText(), addMode, keyBox:GetText()) then
            box:SetText("")
            keyBox:SetText("")
            box:ClearFocus()
            keyBox:ClearFocus()
            lists.Refresh()
        end
    end, 2, -18, 100)
    p:Note("The key appears in the icon's corner, like on an action button. Edit it in the list (Enter saves). Click a reminder's type to switch between Usable, Buff, Debuff and Interrupt. Spells you don't know (yet) stay in the list but never show.")
    lists = p:ReminderLists()

    p:Header("Reminder details")
    p:Note("Pick a reminder to give it its own sound and to choose when it shows. \"Default\" follows the General tab; a sound of \"None\" keeps the reminder silent.")
    local selected -- the spell text of the reminder being edited
    local function entryIndex()
        if selected then return ns.Reminders:Find(selected) end
    end
    local function soundChoices()
        local list = { { text = "Default", value = "default" }, { text = "None", value = "none" } }
        for _, o in ipairs(ns.Alerts.SoundOptions()) do list[#list + 1] = o end
        return list
    end
    local soundDropdown, whenDropdown
    p:Dropdown("Reminder", {
        get = function()
            if not entryIndex() then selected = nil end
            return selected
        end,
        set = function(v)
            selected = v
            soundDropdown.Refresh()
            whenDropdown.Refresh()
        end,
    }, function()
        local list = {}
        for _, i in ipairs(ns.Reminders:Visible()) do
            local entry = ns.db.reminders.list[i]
            list[#list + 1] = { text = (ns.Reminders.Describe(entry.spell)), value = entry.spell, raw = true }
        end
        return list
    end)
    soundDropdown = p:Dropdown("Sound", {
        get = function()
            local i = entryIndex()
            if not i then return nil end
            return ns.db.reminders.list[i].sound or "default"
        end,
        set = function(v)
            local i = entryIndex()
            if not i then return end
            ns.Reminders:SetSound(i, v ~= "default" and v or nil)
            local play = ns.Reminders.SoundFor(ns.db.reminders.list[i].sound)
            if play then ns.Alerts.PlaySound(play, ns.db.reminders.channel) end -- preview on pick
        end,
    }, soundChoices, 2)
    whenDropdown = p:Dropdown("Show", {
        get = function()
            local i = entryIndex()
            if not i then return nil end
            return ns.db.reminders.list[i].when or "default"
        end,
        set = function(v)
            local i = entryIndex()
            if i then ns.Reminders:SetWhen(i, v ~= "default" and v or nil) end
        end,
    }, {
        { text = "Default (General tab)", value = "default" },
        { text = "Only in combat", value = "combat" },
        { text = "Always", value = "always" },
    })
end

local function BuildRemLook(p)
    p:Header("Look")
    p:Slider("Icon size", "reminders.size", 20, 80, 1, px)
    p:Slider("Scale", "reminders.scale", 0.5, 2, 0.05, times, 2)
    p:Slider("Spacing", "reminders.spacing", 0, 20, 1, px)
    p:Color("Highlight color", "reminders.color", 2)
    p:Checkbox("Spell name", "reminders.showName")
    p:Checkbox("Pulsing glow", "reminders.glow", 2)
    p:Checkbox("Animations (pop in with a flash, shrink away)", "reminders.animate")
    p:Button("Test", function() ns.Reminders:Test() end, 2, -2, 100)
end

---------------------------------------------------------------------------
-- Range indicator
---------------------------------------------------------------------------

local function BuildRangeGeneral(p)
    p:Header("Range indicator")
    p:Note("A small mark on nameplates shows whether they are in range of your spell: green in range, red out of range. Enemies and allies each have their own spell (Spells tab), so a priest can check Smite on mobs and Flash Heal on the group.")
    p:Checkbox("Enable range indicator", "rangeIndicator.enabled")
    p:Button("Test", function() ns.RangeIndicator:Test() end, 2, -2, 100)
    p:Checkbox("Enemies", "rangeIndicator.hostile")
    p:Checkbox("Allies", "rangeIndicator.friendly", 2)
    p:Checkbox("Allies: only players", "rangeIndicator.friendlyPlayersOnly")
    p:Checkbox("Only in combat", "rangeIndicator.combatOnly", 2)
    p:Dropdown("Show", "rangeIndicator.show", {
        { text = "In and out of range", value = "both" },
        { text = "Only out of range", value = "out" },
        { text = "Only in range", value = "in" },
    })
    p:Note("Allies only have nameplates while the game shows friendly nameplates (Shift+V, or Options > Nameplates). In dungeons and raids the game doesn't hand friendly nameplates to addons, so allies get no mark there. When the game won't tell the range (some clients keep it secret in combat), the plate gets no mark rather than a wrong one. /wl debug shows what the game says about your target right now.")
end

local function BuildRangeSpells(p)
    p:Header("Spells")
    p:Note("\"Automatic\" takes the first spell of your class you know, such as Smite for enemies and Flash Heal for allies. Pick another one here, or type any spell you know below. The choice is saved per class.")
    local enemyDropdown, allyDropdown
    local function choices(side)
        return function()
            local R = ns.RangeIndicator
            local auto = R.AutoSpell(side)
            local list = {
                { text = L["Automatic: %s"]:format(auto or L["none"]), value = "auto", raw = true },
                { text = "Off", value = "none" },
            }
            local pick, seen = R.Pick(side), false
            for _, c in ipairs(R.Choices()) do
                list[#list + 1] = { text = c.name, value = c.value, raw = true }
                if c.value == pick then seen = true end
            end
            if pick and pick ~= "none" and not seen then
                list[#list + 1] = { text = R.Describe(pick), value = pick, raw = true }
            end
            return list
        end
    end
    local function bind(side)
        return {
            get = function() return ns.RangeIndicator.Pick(side) or "auto" end,
            set = function(v) ns.RangeIndicator.SetPick(side, v) end,
        }
    end
    enemyDropdown = p:Dropdown("Spell for enemies", bind("hostile"), choices("hostile"))
    allyDropdown = p:Dropdown("Spell for allies", bind("friendly"), choices("friendly"), 2)

    p:Header("Other spell")
    local box = p:EditBox("Spell name or spell ID")
    local function use(side)
        local text = strtrim(box:GetText() or "")
        if text == "" then return end
        ns.RangeIndicator.SetPick(side, text)
        box:SetText("")
        box:ClearFocus()
        enemyDropdown.Refresh()
        allyDropdown.Refresh()
    end
    p:Button("Use for enemies", function() use("hostile") end, nil, nil, 150)
    p:Button("Use for allies", function() use("friendly") end, 2, nil, 150)
    p:Note("By name, only spells in your spellbook are found. A spell without a range (one that only works on yourself) gives no mark.")
end

local RANGE_SIDES = {
    { text = "Left of the health bar", value = "left" },
    { text = "Right of the health bar", value = "right" },
    { text = "Above the health bar", value = "top" },
    { text = "Below the health bar", value = "bottom" },
}

local function BuildRangeLook(p)
    p:Header("Look")
    p:Dropdown("Style", "rangeIndicator.style", {
        { text = "Dot", value = "dot" },
        { text = "Spell icon", value = "icon" },
    })
    p:Button("Test", function() ns.RangeIndicator:Test() end, 2, -12, 100)
    p:Slider("Size", "rangeIndicator.size", 4, 32, 1, px)
    p:Slider("Opacity", "rangeIndicator.alpha", 0.1, 1, 0.05, pct, 2)
    p:Checkbox("Glow", "rangeIndicator.glow")
    p:Color("In range", "rangeIndicator.inColor")
    p:Color("Out of range", "rangeIndicator.outColor", 2)

    p:Header("Position")
    p:Dropdown("Where", "rangeIndicator.side", RANGE_SIDES)
    p:Slider("Horizontal offset", "rangeIndicator.dx", -60, 60, 1, px)
    p:Slider("Vertical offset", "rangeIndicator.dy", -40, 40, 1, px, 2)
    p:Note("With other nameplate addons the mark sits on the nameplate's frame instead of the health bar; move it with the offsets.")
end

---------------------------------------------------------------------------
-- Kill alerts
---------------------------------------------------------------------------

local function BuildKillGeneral(p)
    p:Header("Kill alert")
    p:Note("A pop-up when a mob you fought dies: the XP you got counting up, the mob's name and, for kills in quick succession, a multi-kill counter. Your XP bar can fill under it, too (the XP tracker shows it all the time).")
    p:Checkbox("Show kill alerts", "killAlert.enabled")
    p:Button("Test", function() ns.KillAlert:Test() end, 2, -2, 100)
    p:Checkbox("Also kills without XP (grey mobs, max level)", "killAlert.noXpKills")
    p:Slider("Display time", "killAlert.duration", 1, 6, 0.5, secs, 2)
    p:Checkbox("XP gained", "killAlert.showXP")
    p:Checkbox("XP bar", "killAlert.showBar", 2)
    p:Checkbox("Mob name", "killAlert.showName")
    p:Checkbox("Multi-kill counter", "killAlert.multiKill", 2)
    p:Note("Kills come from the XP message on every client. On Classic clients the combat log also reports kills without XP. On Forever and Retail there is no such event: a kill without XP is noticed when your target dies after you hit it, so it has to be targeted.")

    PositionBlock(p, "Unlock (drag the alert to move it)", function() return ns.KillAlert end, resetXY("killAlert"))
end

local function BuildKillSound(p)
    p:Header("Sound")
    p:Checkbox("Play a sound", "killAlert.sound")
    p:Checkbox("Rising pitch for multi-kills", "killAlert.risingPitch", 2)
    p:Dropdown("Sound", {
        get = function() return ns.db.killAlert.soundChoice end,
        set = function(v)
            local K = ns.db.killAlert
            K.soundChoice = v
            ns.Alerts.PlaySound(v, K.channel)
        end,
    }, ns.Alerts.SoundOptions)
    p:Dropdown("Sound channel", "killAlert.channel", SOUND_CHANNELS, 2)
    p:Note("Rising pitch works with the WombatUI sounds; sounds from WoW or SharedMedia play unchanged.")
end

local function BuildKillLook(p)
    p:Header("Look")
    p:Slider("Text size", "killAlert.size", 16, 60, 1)
    p:Slider("Scale", "killAlert.scale", 0.5, 2, 0.05, times, 2)
    p:Color("XP color", "killAlert.color")

    p:Header("Text")
    p:Dropdown("Number font", "killAlert.font", alertFontOptions)
    p:Dropdown("Name font", "killAlert.nameFont", alertFontOptions, 2)
    p:Dropdown("Outline", "killAlert.outline", OUTLINE_OPTIONS)
end

-- The XP bar's look and effects, shared by the kill alert and the XP tracker.
local function BuildXPBarLook(p, path)
    p:Dropdown("Bar texture", path .. ".texture", ns.Resources.TextureOptions)
    p:Slider("Background opacity", path .. ".bgOpacity", 0, 1, 0.05, pct, 2)
    p:Slider("Segments", path .. ".segments", 0, 20, 1, function(v) return v < 2 and L["None"] or tostring(v) end)
    p:Checkbox("Thin border", path .. ".border", 2)
    p:Slider("Fill speed", path .. ".speed", 1, 20, 1)
end

local function BuildXPBarEffects(p, path, test)
    p:Header("Effects")
    p:Checkbox("Spark at the fill's edge", path .. ".spark")
    p:Checkbox("Gloss", path .. ".gloss", 2)
    p:Checkbox("Light up the XP just gained", path .. ".gainFlash")
    p:Checkbox("Glow behind the bar", path .. ".glow", 2)
    p:Checkbox("Show rested XP", path .. ".rested")
    p:Checkbox("Percent text", path .. ".percent", 2)
    p:Button("Test", test)
end

local function BuildKillBar(p)
    p:Header("XP bar")
    p:Note("Your XP bar under the kill alert. Turn it on or off under General. Unlock it there, too, to see changes live.")
    p:Slider("Length", "killAlert.bar.width", 0, 500, 10, autoPx)
    p:Slider("Thickness", "killAlert.bar.height", 0, 30, 1, autoPx, 2)
    BuildXPBarLook(p, "killAlert.bar")
    p:Checkbox("Same color as the XP text", "killAlert.bar.useTextColor")
    p:Color("Custom bar color", "killAlert.bar.color", 2)
    BuildXPBarEffects(p, "killAlert.bar", function() ns.KillAlert:Test() end)
end

local function BuildKillQuest(p)
    p:Header("Quest alert")
    p:Note("The same pop-up when you turn in a quest: the XP counting up and the quest's name. Size, fonts, position and display time are the kill alert's.")
    p:Checkbox("Show quest alerts", "questAlert.enabled")
    p:Button("Test", function() ns.KillAlert:TestQuest() end, 2, -2, 100)
    p:Checkbox("Quest name", "questAlert.showName")
    p:Color("XP color", "questAlert.color", 2)

    p:Header("Sound")
    p:Checkbox("Play a sound", "questAlert.sound")
    p:Dropdown("Sound", {
        get = function() return ns.db.questAlert.soundChoice end,
        set = function(v)
            local Q = ns.db.questAlert
            Q.soundChoice = v
            ns.Alerts.PlaySound(v, Q.channel)
        end,
    }, ns.Alerts.SoundOptions)
    p:Dropdown("Sound channel", "questAlert.channel", SOUND_CHANNELS, 2)
end

---------------------------------------------------------------------------
-- XP tracker
---------------------------------------------------------------------------

local function BuildTrackerGeneral(p)
    p:Header("XP tracker")
    p:Note("A small XP bar hanging from the top edge of the screen. When you get XP it grows downward, fills with a glow and shows the XP you got, then settles back.")
    p:Checkbox("Show the XP tracker", "xpTracker.enabled")
    p:Button("Test", function() ns.XPTracker:Test() end, 2, -2, 100)
    p:Checkbox("Hide at max level", "xpTracker.hideAtMax")
    p:Checkbox("Level", "xpTracker.showLevel", 2)
    p:Checkbox("XP gained under the bar", "xpTracker.popText")
    p:Checkbox("XP source after it", "xpTracker.popSource", 2)
    p:Checkbox("Exact XP when opened", "xpTracker.popTotal")
    p:Checkbox("Open on mouse over", "xpTracker.hoverOpen", 2)
    p:Checkbox("Hide Blizzard's XP bar", "blizzard.hideXPBar")
    p:Note("While you level. Where Blizzard shows your reputation in the same spot at max level, it stays.")

    p:Header("Growing")
    p:Slider("Size when XP comes in", "xpTracker.popScale", 1, 2.5, 0.05, times)
    p:Slider("Stays big for", "xpTracker.popHold", 0.5, 5, 0.5, secs, 2)

    PositionBlock(p, "Unlock (drag the tracker sideways to move it)", function() return ns.XPTracker end, function()
        local T, D = ns.db.xpTracker, ns.defaults.xpTracker
        T.x, T.offset = D.x, D.offset
    end, function()
        p:Slider("Distance from top edge", "xpTracker.offset", 0, 100, 1, px)
    end)
end

local function BuildTrackerLook(p)
    p:Header("Look")
    p:Slider("Length", "xpTracker.width", 80, 500, 10, px)
    p:Slider("Thickness", "xpTracker.height", 4, 30, 1, px, 2)
    p:Slider("Scale", "xpTracker.scale", 0.5, 2, 0.05, times)
    p:Color("Bar color", "xpTracker.color", 2)
    p:Slider("Background opacity", "xpTracker.bgOpacity", 0, 1, 0.05, pct)
    p:Color("Kill XP color", "xpTracker.killColor", 2)

    p:Header("Text")
    p:Slider("Text size", "xpTracker.textSize", 8, 30, 1)
    p:Dropdown("Font", "xpTracker.font", alertFontOptions, 2)
    p:Dropdown("Outline", "xpTracker.outline", OUTLINE_OPTIONS)
end

local function BuildTrackerBar(p)
    p:Header("XP bar")
    BuildXPBarLook(p, "xpTracker.bar")
    BuildXPBarEffects(p, "xpTracker.bar", function() ns.XPTracker:Test() end)
end

-- the empty part has no surface: no liquid there
local IDLE_STYLES_EMPTY = {
    { text = "Waves", value = "waves" },
    { text = "Stripes", value = "stripes" },
    { text = "Rainbow", value = "rainbow" },
    { text = "Sparkle", value = "sparkle" },
    { text = "Shine", value = "shine" },
    { text = "Pulse", value = "pulse" },
}
local IDLE_STYLES = {}
for i, o in ipairs(IDLE_STYLES_EMPTY) do IDLE_STYLES[i] = o end
table.insert(IDLE_STYLES, { text = "Liquid", value = "liquid" })

-- Style, speed, strength, wavelength and color of one part's animation.
local function BuildIdleLayer(p, path, styles)
    p:Dropdown("Style", path .. ".style", styles)
    p:Slider("Speed", path .. ".speed", 0.25, 3, 0.25, times, 2)
    p:Slider("Strength", path .. ".strength", 0.1, 1, 0.05, pct)
    p:Slider("Wavelength", path .. ".wavelength", 20, 200, 5, px, 2)
    p:Checkbox("Same color as the bar", path .. ".useBarColor")
    p:Color("Custom color", path .. ".color", 2)
end

local function BuildTrackerIdle(p)
    p:Header("Animation")
    p:Note("Keeps the bar moving, also while the tracker is open. It steps aside while XP comes in.")
    p:Checkbox("Animate the bar", "xpTracker.idle.enabled")

    p:Header("Filled part")
    BuildIdleLayer(p, "xpTracker.idle", IDLE_STYLES)
    p:Checkbox("Extend to the whole bar", "xpTracker.idle.extend")

    p:Header("Empty part")
    p:Note("Not used while the filled part's animation covers the whole bar.")
    p:Checkbox("Animate the empty part", "xpTracker.idle.empty.enabled")
    BuildIdleLayer(p, "xpTracker.idle.empty", IDLE_STYLES_EMPTY)
end

---------------------------------------------------------------------------
-- Quest progress
---------------------------------------------------------------------------

local function BuildQuestGeneral(p)
    p:Header("Quest progress")
    p:Note("A card when one of your quests moves on: all its objectives, the one that just changed lit up, and a bar that fills for every \"kill X\" or \"collect X\" objective. Press Test twice to see a quest getting done.")
    p:Checkbox("Show quest progress", "questProgress.enabled")
    p:Button("Test", function() ns.QuestProgress:Test() end, 2, -2, 100)
    p:Slider("Display time", "questProgress.duration", 2, 15, 0.5, secs)
    p:Slider("Quests at once", "questProgress.maxQuests", 1, 5, 1, nil, 2)
    p:Checkbox("Bars for kill and collect objectives", "questProgress.bars")
    p:Checkbox("Dim the other objectives", "questProgress.dimUnchanged", 2)
    p:Checkbox("\"Quest complete!\" banner", "questProgress.completeBanner")
    p:Checkbox("Wait until the fight is over", "questProgress.delayInCombat", 2)
    p:Checkbox("Hide the game's quest progress text", "questProgress.hideBlizzardText")
    p:Checkbox("Always show quests with a time limit", "questProgress.timedQuests", 2)
    p:Button("Test timer", function() ns.QuestProgress:TestTimer() end)
    p:Checkbox("Always show the focused quest", "questProgress.focusedQuest", 2)
    p:Note("The progress is read from your quest log on every client, so it works in every language. Bonus objectives that fill a bar show their percent (Retail). The game's text is the yellow \"Kobold Vermin slain: 3/10\" in the middle of the screen; its other messages still show. A quest with a time limit keeps its card on top until it is done, with the time left and a bar that runs empty.")
    p:Note("The focused quest is the one you follow, with the arrow and waypoint: its card stays up, under the ones with a time limit. Clients without a focused quest take the first quest in the quest tracker.")

    p:Header("Quest tracker")
    p:Checkbox("Hide Blizzard's quest tracker", "blizzard.hideQuestTracker")
    p:Note("The game's list of watched quests, e.g. when the quest progress cards show you enough. Quests stay watched; turn it back on and the list is there again.")

    PositionBlock(p, "Unlock (drag the card to move it)", function() return ns.QuestProgress end,
        resetXY("questProgress"), function()
        p:Dropdown("Position", "questProgress.anchor", {
            { text = "Free pop-up", value = "free" },
            { text = "Under the XP tracker", value = "tracker" },
        })
        p:Note("Under the XP tracker, the card follows the tracker; move the tracker instead.")
    end)
end

local function BuildQuestLook(p)
    p:Header("Look")
    p:Slider("Width", "questProgress.width", 180, 450, 10, px)
    p:Slider("Scale", "questProgress.scale", 0.5, 2, 0.05, times, 2)
    p:Slider("Background opacity", "questProgress.bgOpacity", 0, 1, 0.05, pct)
    p:Color("Changed objective", "questProgress.highlightColor", 2)
    p:Color("Done objective", "questProgress.doneColor")
    p:Color("\"Quest complete!\" color", "questProgress.completeColor", 2)

    p:Header("Text")
    p:Slider("Text size", "questProgress.textSize", 8, 24, 1)
    p:Dropdown("Font", "questProgress.font", alertFontOptions, 2)
    p:Dropdown("Outline", "questProgress.outline", OUTLINE_OPTIONS)
end

local function BuildQuestBars(p)
    p:Header("Bars")
    p:Slider("Thickness", "questProgress.bar.height", 3, 20, 1, px)
    p:Color("Bar color", "questProgress.barColor", 2)
    p:Dropdown("Bar texture", "questProgress.bar.texture", ns.Resources.TextureOptions)
    p:Slider("Background opacity", "questProgress.bar.bgOpacity", 0, 1, 0.05, pct, 2)
    p:Checkbox("One segment per item (up to 20)", "questProgress.bar.segments")
    p:Checkbox("Thin border", "questProgress.bar.border", 2)
    p:Slider("Fill speed", "questProgress.bar.speed", 1, 20, 1)
    p:Checkbox("Hide a bar once it's full", "questProgress.bar.hideFull")
    p:Slider("Hide after", "questProgress.bar.hideDelay", 0.5, 5, 0.5, secs, 2)

    p:Header("Effects")
    p:Checkbox("Spark at the fill's edge", "questProgress.bar.spark")
    p:Checkbox("Gloss", "questProgress.bar.gloss", 2)
    p:Checkbox("Light up the progress just made", "questProgress.bar.gainFlash")
    p:Checkbox("Glow behind the bar", "questProgress.bar.glow", 2)
    p:Button("Test", function() ns.QuestProgress:Test() end)
end

local function BuildQuestSound(p)
    p:Header("Sound")
    p:Checkbox("Sound on progress", "questProgress.sound")
    p:Dropdown("Sound", {
        get = function() return ns.db.questProgress.soundChoice end,
        set = function(v)
            local Q = ns.db.questProgress
            Q.soundChoice = v
            ns.Alerts.PlaySound(v, Q.channel)
        end,
    }, ns.Alerts.SoundOptions, 2)
    p:Checkbox("Sound when a quest is complete", "questProgress.completeSound")
    p:Dropdown("Completion sound", {
        get = function() return ns.db.questProgress.completeSoundChoice end,
        set = function(v)
            local Q = ns.db.questProgress
            Q.completeSoundChoice = v
            ns.Alerts.PlaySound(v, Q.channel)
        end,
    }, ns.Alerts.SoundOptions, 2)
    p:Dropdown("Sound channel", "questProgress.channel", SOUND_CHANNELS)
    p:Note("When a quest gets complete, only the completion sound plays.")
end

local function BuildTrackerQuests(p)
    local path = "questTracker."
    p:Header("Quest tracker")
    p:Note("A modern list of the quests you watch, in place of the game's quest tracker, which is hidden while this is on. Click a quest to follow it, shift-click to open it in the quest log, right-click for more. The arrow beside a quest folds it; the header folds the whole list.")
    p:Checkbox("Show the quest tracker", path .. "enabled")
    p:Button("Test", function() ns.QuestTracker:Test() end, 2, -2, 100)
    p:Checkbox("Compact view", path .. "compact")
    p:Checkbox("Fold up in combat", path .. "collapseInCombat", 2)
    p:Note("The compact view puts each quest on one line with one bar for all of it; only the quest you follow shows its objectives. The lines icon in the header switches it too. Folded up in combat, the list opens again after the fight.")
    p:Checkbox("World quests and bonus objectives", path .. "bonus")
    p:Checkbox("Tooltip with the objectives", path .. "tooltip", 2)
    p:Note("Retail: the world quests you watch and the bonus objectives where you are, under your quests. The quest you follow is the one with the arrow and waypoint. Clients without those keep WombatUI's own, per character, and the quest progress cards follow it too. Test shows a sample quest moving on, one step per press.")

    p:Header("Quest items")
    p:Checkbox("Buttons for quest items", path .. "items")
    p:Dropdown("Side", path .. "itemSide", {
        { text = "Left", value = "left" },
        { text = "Right", value = "right" },
    }, 2)
    p:Slider("Button size", path .. "itemSize", 20, 48, 1, px)
    p:Note("Items a watched quest lets you use, beside the list. The game won't let these buttons change in combat: they stay where they are and keep working, and catch up after the fight.")

    PositionBlock(p, "Unlock (drag the header to move it)", function() return ns.QuestTracker end,
        function()
            resetXY("questTracker")()
            -- growing up, the saved edge is the bottom one: low on the right, above the bars
            if ns.db.questTracker.growUp then ns.db.questTracker.y = -250 end
        end, function()
        p:Checkbox("Grow upward", path .. "growUp")
        p:Slider("Highest list", path .. "maxHeight", 150, 1000, 10, px, 2)
        p:Note("Growing upward, the header sits at the bottom and stays put; the quests stack up from it, the one you follow next to the header. Handy for a tracker low on the screen. Quests that don't fit are counted at the far end of the list.")
    end)
end

local function BuildTrackerLook(p)
    local path = "questTracker."
    p:Header("Look")
    p:Slider("Width", path .. "width", 180, 400, 10, px)
    p:Slider("Scale", path .. "scale", 0.5, 2, 0.05, times, 2)
    p:Slider("Background opacity", path .. "bgOpacity", 0, 1, 0.05, pct)
    p:Color("Quest you follow", path .. "focusColor", 2)
    p:Color("Changed objective", path .. "highlightColor")
    p:Color("Done objective", path .. "doneColor", 2)

    p:Header("Titles")
    p:Checkbox("Color by difficulty", path .. "levelColors")
    p:Color("Title color", path .. "titleColor", 2)
    p:Checkbox("Quest level in front", path .. "showLevel")

    p:Header("Text")
    p:Slider("Text size", path .. "textSize", 8, 20, 1)
    p:Dropdown("Font", path .. "font", alertFontOptions, 2)
    p:Dropdown("Outline", path .. "outline", OUTLINE_OPTIONS)

    p:Header("Bars")
    p:Slider("Thickness", path .. "bar.height", 2, 12, 1, px)
    p:Color("Bar color", path .. "barColor", 2)
    p:Dropdown("Bar texture", path .. "bar.texture", ns.Resources.TextureOptions)
    p:Slider("Background opacity", path .. "bar.bgOpacity", 0, 1, 0.05, pct, 2)
    p:Checkbox("One segment per item (up to 20)", path .. "bar.segments")
    p:Checkbox("Thin border", path .. "bar.border", 2)
    p:Slider("Fill speed", path .. "bar.speed", 1, 20, 1)
    p:Checkbox("Spark at the fill's edge", path .. "bar.spark")
    p:Checkbox("Gloss", path .. "bar.gloss", 2)
    p:Checkbox("Light up the progress just made", path .. "bar.gainFlash")
    p:Checkbox("Glow behind the bar", path .. "bar.glow", 2)
end

local function BuildQuestItems(p)
    p:Header("Quest items")
    p:Note("Items a quest in your log still asks for but that aren't quest items themselves (cloth, ore, meat for a turn-in) get a small quest mark in your bags, so you don't sell them by accident.")
    p:Checkbox("Mark items needed for quests", "questItems.enabled")
    p:Checkbox("Ask before selling them", "questItems.sellGuard", 2)
    p:Checkbox("Show the quest in the item's tooltip", "questItems.tooltip")
    p:Dropdown("Mark", "questItems.style", {
        { text = "Glow and quest icon", value = "both" },
        { text = "Glow around the slot", value = "border" },
        { text = "Quest icon only", value = "icon" },
    })
    p:Color("Glow color", "questItems.color", 2)
    p:Slider("Icon size", "questItems.iconScale", 0.6, 2, 0.1, times)
    p:Checkbox("Let the glow pulse", "questItems.pulse", 2)
    p:Note("At a merchant, a right-click on a marked item asks first. If one is sold anyway, e.g. dragged onto the merchant, you're offered to buy it back. Items stay marked until the quest is turned in or abandoned. Works in the game's bags, Bagnon, AdiBags and Baganator; the tooltip and the buy-back offer work with any bag addon.")
end

local function BuildFlightTimer(p)
    p:Header("Flight path timer")
    p:Note("Shows up by itself when you take a flight path: where you come from and where you are going as two pins, your mount flying along the route between them, the time left and when you arrive.")
    p:Checkbox("Show the flight path timer", "flightTimer.enabled")
    p:Button("Test", function() ns.FlightTimer:Test() end, 2, -2, 100)
    p:Checkbox("Flight time in the flight map's tooltips", "flightTimer.tooltip")
    p:Checkbox("Time of arrival", "flightTimer.showArrival", 2)

    p:Header("Look")
    p:Dropdown("Mount", "flightTimer.mount", {
        { text = "By faction", value = "auto" },
        { text = "Gryphon", value = "gryphon" },
        { text = "Wind rider", value = "wyvern" },
        { text = "Bird", value = "bird" },
    })
    p:Color("Color", "flightTimer.color", 2, -20)
    p:Slider("Scale", "flightTimer.scale", 0.5, 2, 0.05, times)
    p:Slider("Text size", "flightTimer.textSize", 9, 24, 1, nil, 2)
    p:Dropdown("Number font", "flightTimer.font", alertFontOptions)
    p:Dropdown("Name font", "flightTimer.nameFont", alertFontOptions, 2)
    p:Dropdown("Outline", "flightTimer.outline", OUTLINE_OPTIONS)

    p:Header("Flight times")
    p:Note("At first the times come from the game's flight routes (marked with ~). Every flight you take is measured: that route then shows its real time, and the other estimates adjust to how fast flights really are. Learned times are kept for all your characters.")
    p:Button("Forget learned times", function()
        ns.FlightTimer:Forget()
        ns.Print(L["Learned flight times forgotten."])
    end)

    PositionBlock(p, "Unlock (drag the timer to move it)", function() return ns.FlightTimer end, resetXY("flightTimer"))
end

local function BuildBagSlots(p)
    p:Header("Bag slots")
    p:Note("Bags show on their icon how many slots they have, and special bags (herbs, soul shards, leather, quivers, ...) a small icon of what they take. In the bags, and if you like on the bag bar and the bank's bag slots.")
    p:Checkbox("Show bag slots on bags", "bagSlots.enabled")
    p:Checkbox("Also on the bag bar and the bank", "bagSlots.bagBar", 2)
    p:Checkbox("Number of slots", "bagSlots.count")
    p:Checkbox("Icon for special bags", "bagSlots.typeIcon", 2)
    p:Checkbox("Number in the bag type's color", "bagSlots.colorByType")
    p:Slider("Size", "bagSlots.size", 0.6, 1.6, 0.1, times, 2)
    p:Note("Works in the game's bags, Bagnon, AdiBags and Baganator. In Baganator the number and the icon are corner widgets you can move in its settings.")
end

local SPARKLE_STYLES = {
    { text = "Sparks", value = "sparkle" },
    { text = "Glow", value = "glow" },
    { text = "Icon and arrow", value = "icon" },
    { text = "Beam of light", value = "beam" },
}

local function BuildSparkleGeneral(p)
    p:Header("Sparkles")
    p:Note("Things to click for a quest glittered in Classic; on Forever they don't any more. Two ways to get it back: the game's own sparkle, and an effect of WombatUI's that you can adjust.")
    p:Checkbox("The game's own sparkle", "sparkle.native")
    p:Note("Marks quest objects and quest loot at any distance, like in Classic, but only knows on and off. Graphics presets switch it off; WombatUI switches it back on. Switching it off only takes effect after restarting the game. On clients that have the sparkle anyway this changes nothing.")

    p:Header("Own effect")
    p:Checkbox("Effect on the object in front of you", "sparkle.enabled")
    p:Button("Test", function() ns.Sparkle:Test() end, 2, -2, 100)
    p:Checkbox("Quest objects", "sparkle.quest")
    p:Checkbox("Corpses with loot", "sparkle.loot", 2)
    p:Checkbox("Herbs", "sparkle.herb")
    p:Checkbox("Ore veins", "sparkle.ore", 2)
    p:Checkbox("Only out of combat", "sparkle.hideInCombat")
    p:Note("Uses the game's interaction target: the one object nearest in front of you, up to about 15 yards. It is dim until you can reach it, and grey when the game refuses it (skill too low). Switching the effect on also turns on the game's \"Enable Interact Key\" and its icons on objects; their old values come back when the effect is off. Whether a corpse holds a quest item can't be known before you open it: the game's own sparkle shows that. Settings can't change in combat, so new objects only light up after the fight.")
end

local SPARKLE_PRESETS = {
    { text = "Subtle", value = "subtle" },
    { text = "Normal", value = "normal" },
    { text = "Strong", value = "strong" },
    { text = "Custom", value = "custom" },
}

local function BuildSparkleLook(p)
    p:Header("Look")
    p:Dropdown("Style", "sparkle.style", SPARKLE_STYLES)
    p:Button("Test", function() ns.Sparkle:Test() end, 2, -12, 100)
    p:Dropdown("Intensity", {
        get = function()
            local S = ns.db.sparkle
            local function same(x, y) return math.abs(x - y) < 0.001 end
            for key, v in pairs(ns.Sparkle.PRESETS) do
                if same(S.size, v[1]) and same(S.alpha, v[2]) and same(S.speed, v[3]) and same(S.count, v[4]) then
                    return key
                end
            end
            return "custom"
        end,
        set = function(key)
            local v = ns.Sparkle.PRESETS[key]
            if not v then return end
            local S = ns.db.sparkle
            S.size, S.alpha, S.speed, S.count = v[1], v[2], v[3], v[4]
            ns.ApplyAll(true)
        end,
    }, SPARKLE_PRESETS)
    p:Slider("Size", "sparkle.size", 0.5, 2, 0.05, times)
    p:Slider("Opacity", "sparkle.alpha", 0.1, 1, 0.05, pct, 2)
    p:Slider("Speed", "sparkle.speed", 0.3, 2.5, 0.1, times)
    p:Slider("Sparks", "sparkle.count", 3, 16, 1, nil, 2)
    p:Slider("Height above the object", "sparkle.offset", -100, 40, 1, px)

    p:Header("Colors")
    p:Color("Quest objects", "sparkle.colors.quest")
    p:Color("Corpses with loot", "sparkle.colors.loot", 2)
    p:Color("Herbs", "sparkle.colors.herb")
    p:Color("Ore veins", "sparkle.colors.ore", 2)
    p:Note("Each press of Test shows the next kind of object in the middle of the screen. \"Sparks\" only applies to the sparks style.")
end

---------------------------------------------------------------------------
-- Fight summary, session, minimap
---------------------------------------------------------------------------

local function BuildStatsSummary(p)
    p:Header("Fight summary")
    p:Note("A card after each fight: DPS, HPS, crit rate, biggest hit, longest streak, top spells and new records. Click it to open the journal, right-click to close, drag to move.")
    p:Checkbox("Show summary after combat", "stats.summary.enabled")
    p:Slider("Display time", "stats.summary.duration", 0, 30, 1, function(v)
        return v == 0 and L["until clicked"] or (v .. "s")
    end, 2)
    p:Slider("Scale", "stats.summary.scale", 0.5, 2, 0.05, times)
    p:Button("Show last fight", function() ns.Report:TestSummary() end, 2, -12)

    PositionBlock(p, "Unlock (drag the card to move it)", function() return ns.Report end, function()
        local S, D = ns.db.stats.summary, ns.defaults.stats.summary
        S.x, S.y = D.x, D.y
    end)
end

local function BuildStatsHistory(p)
    p:Header("Fight history")
    p:Checkbox("Record fight history", "stats.history.enabled")
    p:Slider("Fights to keep", "stats.history.keep", 5, 100, 5)
    p:Slider("Ignore fights shorter than", "stats.history.minDuration", 0, 30, 1, wholeSecs, 2)

    p:Header("Personal records")
    p:Note("Your best normal hit and best crit per spell, best DPS and longest crit streak, per character. A spell's first hit is saved silently; only beating a record counts as new.")
    p:Checkbox("Track records", "stats.records.enabled")
    p:Slider("Best DPS: min fight length", "stats.records.minDpsDuration", 0, 60, 1, wholeSecs)
    p:Note("The record banner and sound are under Crit alerts, Streaks & records.")
    p:Button("Open journal", function() ns.Report:OpenJournal("fights") end)
    p:Button("Records", function() ns.Report:OpenJournal("records") end, 2)
end

local function BuildSession(p)
    p:Header("Session tracker")
    p:Note("Tracks this play session: kills, XP per hour, time and kills to the next level, rested XP, deaths and money. A /reload continues the session; logging in again starts a new one.")
    p:Checkbox("Track session", "session.enabled")
    p:Checkbox("Session line above the log window", "session.headerLine", 2)
    p:Button("Open session", function() ns.Report:OpenJournal("session") end)
    p:Button("Reset session", function()
        ns.Stats:ResetSession()
        ns.Print(L["session reset."])
    end, 2)
end

local function BuildActionBars(p)
    -- the modern look can't be taken back without a reload
    local function modernBind(key)
        return {
            get = function() return ns.db.blizzard.actionBars[key] end,
            set = function(v)
                ns.db.blizzard.actionBars[key] = v
                ns.ApplyAll()
                if not v and ns.BlizzardUI.skinned then
                    Confirm(L["The original action buttons come back after reloading the interface. Reload now?"], ReloadUI)
                end
            end,
        }
    end

    p:Header("Action bars")
    p:Checkbox("Modern action buttons", modernBind("enabled"))
    p:Note("Flat buttons with a thin border, trimmed icons and outlined text. Turning it off needs a reload.")
    p:Checkbox("Modern bag bar", modernBind("bags"))
    p:Checkbox("Modern micro menu", modernBind("micro"), 2)
    p:Note("The bags and the buttons for your spellbook, talents and so on, with the look from the Buttons, Bars and Animations tabs. They need the modern action buttons, and turning one off needs a reload.")
    p:Checkbox("Hide the bar art", "blizzard.actionBars.hideArt")
    p:Note("The gryphons and the background of the main action bar.")
    p:Checkbox("Show key bindings", "blizzard.actionBars.hotkeys")
    p:Checkbox("Show macro names", "blizzard.actionBars.macroNames", 2)
    p:Note("On some clients the key binding also shows the out-of-range dot, which goes away with it.")
end

local function percentOf(v) return v .. "%" end

local function BuildBlizzardButtons(p)
    local path = "blizzard.actionBars.button."
    p:Note("These options need \"Modern action buttons\" on the General tab.")
    p:Header("Shape")
    p:Slider("Corner radius", path .. "radius", 0, 50, 5, percentOf)
    p:Slider("Icon zoom", path .. "zoom", 0, 0.2, 0.01, pct, 2)

    p:Header("Border")
    p:Checkbox("Border", path .. "border")
    p:Slider("Thickness", path .. "borderSize", 1, 4, 1, px, 2)
    p:Color("Color", path .. "borderColor")
    p:Slider("Opacity", path .. "borderOpacity", 0, 1, 0.05, pct, 2)

    p:Header("Background")
    p:Color("Color", path .. "bgColor")
    p:Slider("Opacity", path .. "bgOpacity", 0, 1, 0.05, pct, 2)
    p:Checkbox("Shadow", path .. "shadow")
    p:Slider("Shadow opacity", path .. "shadowOpacity", 0, 1, 0.05, pct, 2)

    p:Header("States")
    p:Color("Mouse over", path .. "hoverColor")
    p:Slider("Opacity", path .. "hoverOpacity", 0, 1, 0.05, pct, 2)
    p:Color("Pressed", path .. "pushedColor")
    p:Slider("Opacity", path .. "pushedOpacity", 0, 1, 0.05, pct, 2)
    p:Color("Active", path .. "checkedColor")
    p:Slider("Opacity", path .. "checkedOpacity", 0, 1, 0.05, pct, 2)
end

local function BuildBlizzardBars(p)
    local path = "blizzard.actionBars.bar."
    p:Note("These options need \"Modern action buttons\" on the General tab.")
    p:Header("Background")
    p:Checkbox("Panel behind each bar", path .. "enabled")
    p:Slider("Padding", path .. "padding", 0, 12, 1, px)
    p:Slider("Corner radius", path .. "radius", 0, 16, 1, px, 2)
    p:Color("Color", path .. "bgColor")
    p:Slider("Opacity", path .. "bgOpacity", 0, 1, 0.05, pct, 2)
    p:Checkbox("Shadow", path .. "shadow")
    p:Slider("Shadow opacity", path .. "shadowOpacity", 0, 1, 0.05, pct, 2)

    p:Header("Border")
    p:Checkbox("Border", path .. "border")
    p:Slider("Thickness", path .. "borderSize", 1, 4, 1, px, 2)
    p:Color("Color", path .. "borderColor")
    p:Slider("Opacity", path .. "borderOpacity", 0, 1, 0.05, pct, 2)
end

local function BuildBlizzardAnimations(p)
    local path = "blizzard.actionBars.anim."
    p:Note("These options need \"Modern action buttons\" on the General tab.")
    p:Header("Animations")
    p:Checkbox("Fade the mouse-over light", path .. "hover")
    p:Note("The light on the button under the mouse fades in and out instead of switching.")
    p:Checkbox("Press", path .. "press")
    p:Note("The icon dips in and springs back when you use the button, by click or key.")
    p:Checkbox("Flash when ready", path .. "cooldown")
    p:Note("A short flash when a cooldown ends. The global cooldown doesn't count.")
end

local function BuildUnitFrames(p)
    local path = "blizzard.unitFrames."
    p:Header("Unit frames")
    p:Note("A modern look for your own frame, your pet's, your target's and your party's. Blizzard's frames keep working underneath: clicks, the right-click menu, auras, the target's cast bar and their place (Edit Mode on Retail) stay.")
    p:Checkbox("Modern unit frames", path .. "enabled")
    p:Dropdown("Portrait", path .. "portrait", {
        { text = "Round", value = "round" },
        { text = "Square", value = "square" },
        { text = "None", value = "none" },
    })
    p:Slider("Square corner radius", path .. "portraitRadius", 0, 45, 5, percentOf, 2)

    p:Header("Texts")
    p:Checkbox("Names", path .. "names")
    p:Slider("Text size", path .. "textSize", 7, 18, 1, nil, 2)
    p:Dropdown("Health text", path .. "healthText", TEXT_MODES)
    p:Dropdown("Power text", path .. "powerText", TEXT_MODES, 2)
    p:Note("The power text needs a power bar at least 7 px high.")
end

-- One frame's page: whether it shows, its size and where it sits in Blizzard's frame.
local function UnitFramePage(key, name)
    return function(p)
        local path = "blizzard.unitFrames." .. key .. "."
        p:Note("These options need \"Modern unit frames\" on the General tab.")
        p:Header(name)
        p:Checkbox("Show", path .. "enabled")
        if key == "focus" then p:Note("Classic Era has no focus frame.") end
        p:Slider("Bar width", path .. "width", 50, 260, 2, px)
        p:Slider("Portrait size", path .. "portraitSize", 16, 90, 1, px, 2)
        p:Slider("Health height", path .. "healthHeight", 4, 40, 1, px)
        p:Slider("Power height", path .. "powerHeight", 0, 24, 1, px, 2)
        p:Slider("Horizontal offset", path .. "x", -150, 150, 1, px)
        p:Slider("Vertical offset", path .. "y", -100, 100, 1, px, 2)
        p:Note("The offsets move the new look within Blizzard's frame; move the frame itself the way you always do (Edit Mode on Retail). A power height of 0 leaves the power bar out.")
    end
end

-- The party: like the game, smaller than your own frame unless it takes its size;
-- spacing, fading out of range and a preview to set it up without a group.
local function BuildPartyFrames(p)
    local path = "blizzard.unitFrames.party."
    p:Note("These options need \"Modern unit frames\" on the General tab.")
    p:Header("Party")
    p:Checkbox("Show", path .. "enabled")
    local same = p:Checkbox("Same size as your own frame", path .. "sameAsPlayer", 2)
    p:Note("Like the game's, party members' frames are smaller than yours. \"Same size as your own frame\" gives them its bar width, heights and portrait size, and they follow when you change them on the Player tab; the size sliders here then rest.")
    local sizes = {
        p:Slider("Bar width", path .. "width", 50, 260, 2, px),
        p:Slider("Portrait size", path .. "portraitSize", 16, 90, 1, px, 2),
        p:Slider("Health height", path .. "healthHeight", 4, 40, 1, px),
        p:Slider("Power height", path .. "powerHeight", 0, 24, 1, px, 2),
    }
    -- resting sliders are dimmed
    local function dim()
        local on = ns.db.blizzard.unitFrames.party.sameAsPlayer
        for _, h in ipairs(sizes) do h:SetAlpha(on and 0.4 or 1) end
    end
    for _, h in ipairs(sizes) do
        local refresh = h.Refresh
        h.Refresh = function() refresh(); dim() end
    end
    same:HookScript("OnClick", dim)
    p:Slider("Spacing", path .. "spacing", 0, 40, 1, px)
    p:Slider("Horizontal offset", path .. "x", -150, 150, 1, px)
    p:Slider("Vertical offset", path .. "y", -100, 100, 1, px, 2)
    p:Note("The spacing is the room between the members' frames (and their pets'): WombatUI stacks Blizzard's party frames by it, out of combat. Move the party as a whole the way you always do.")

    p:Header("Range")
    p:Checkbox("Fade out of range", path .. "fade")
    p:Slider("Opacity out of range", path .. "fadeAlpha", 0.1, 1, 0.05, pct, 2)

    p:Header("Pets")
    local pet = "blizzard.unitFrames.partypet."
    p:Checkbox("Show", pet .. "enabled")
    p:Slider("Bar width", pet .. "width", 30, 200, 2, px)
    p:Slider("Portrait size", pet .. "portraitSize", 12, 60, 1, px, 2)
    p:Slider("Health height", pet .. "healthHeight", 4, 30, 1, px)
    p:Slider("Power height", pet .. "powerHeight", 0, 16, 1, px, 2)
    p:Note("Party pets show when the game shows them (the \"Show party pets\" option in the interface settings).")

    p:Header("Preview")
    p:Checkbox("Preview without a group", path .. "preview")
    p:Note("Shows four made-up party members where your party will be, to set size and spacing. It ends when you join a group or close the settings. On Retail, raid-style party frames (Edit Mode) stay as they are and show no preview.")
end

local function BuildUnitFrameLook(p)
    local path = "blizzard.unitFrames."
    p:Note("These options need \"Modern unit frames\" on the General tab.")
    p:Header("Bars")
    p:Dropdown("Bar texture", path .. "texture", ns.Resources.TextureOptions)
    p:Dropdown("Health color", path .. "healthColor", {
        { text = "Class (players), reaction (others)", value = "class" },
        { text = "Reaction", value = "reaction" },
        { text = "Green", value = "green" },
        { text = "Custom color", value = "custom" },
    }, 2)
    p:Color("Custom color", path .. "customColor")

    p:Header("Panel")
    p:Slider("Corner radius", path .. "radius", 0, 12, 1, px)
    p:Color("Color", path .. "bgColor", 2)
    p:Slider("Opacity", path .. "bgOpacity", 0, 1, 0.05, pct)
    p:Checkbox("Shadow", path .. "shadow", 2)
    p:Slider("Shadow opacity", path .. "shadowOpacity", 0, 1, 0.05, pct)

    p:Header("Border")
    p:Checkbox("Border", path .. "border")
    p:Slider("Thickness", path .. "borderSize", 1, 4, 1, px, 2)
    p:Color("Color", path .. "borderColor")
    p:Slider("Opacity", path .. "borderOpacity", 0, 1, 0.05, pct, 2)
end

local function BuildUnitFrameEffects(p)
    local path = "blizzard.unitFrames."
    p:Note("These options need \"Modern unit frames\" on the General tab.")
    p:Header("Elite and rare")
    p:Checkbox("Ornament", path .. "elite.enabled")
    p:Checkbox("Glint running over it", path .. "elite.shine", 2)
    p:Slider("Glint speed", path .. "elite.shineSpeed", 0.25, 3, 0.05, times)
    p:Slider("Glint strength", path .. "elite.shineStrength", 0.1, 2, 0.05, pct, 2)
    p:Checkbox("Glow behind rare and boss ornaments", path .. "elite.glow")
    p:Checkbox("Outline", path .. "elite.outline", 2)
    p:Note("Elite, rare and boss units get an ornament around their portrait in their kind's style and color, and the portrait's border takes the color too. Rare elites get the rare color with an elite border. The outline sets every ornament apart from a busy background, in each kind's outline color.")
    -- each kind: its style, its color beside it
    local styles = {
        { text = "Blades", value = "wings" },
        { text = "Classic dragon", value = "dragon" },
        { text = "Laurel wreath", value = "laurel" },
        { text = "Crown", value = "crown" },
        { text = "Flames", value = "flames" },
        { text = "Halo of rays", value = "rays" },
    }
    p:Dropdown("Elite", path .. "elite.eliteStyle", styles)
    p:Color("Color", path .. "elite.eliteColor", 2, -20)
    p:Color("Outline color", path .. "elite.eliteOutlineColor", 2, -46)
    p:Dropdown("Rare", path .. "elite.rareStyle", styles)
    p:Color("Color", path .. "elite.rareColor", 2, -20)
    p:Color("Outline color", path .. "elite.rareOutlineColor", 2, -46)
    p:Dropdown("Rare elite", path .. "elite.rareEliteStyle", styles)
    p:Color("Color", path .. "elite.rareEliteColor", 2, -20)
    p:Color("Outline color", path .. "elite.rareEliteOutlineColor", 2, -46)
    p:Dropdown("Boss", path .. "elite.bossStyle", styles)
    p:Color("Color", path .. "elite.bossColor", 2, -20)
    p:Color("Outline color", path .. "elite.bossOutlineColor", 2, -46)
    p:Note("The classic dragon rests its head on the portrait, its wing and tail around it.")

    p:Header("Your ornament")
    local own = { { text = "None", value = "none" } }
    for _, s in ipairs(styles) do own[#own + 1] = s end
    p:Dropdown("Style", path .. "elite.selfStyle", own)
    p:Color("Color", path .. "elite.selfColor", 2, -20)
    p:Color("Outline color", path .. "elite.selfOutlineColor", 2, -46)
    p:Checkbox("Glow behind it", path .. "elite.selfGlow")
    p:Note("Your own frame can wear an ornament of its own, apart from the kinds above and even with the ornament for others turned off. The glint and whether it has an outline follow the settings above.")

    p:Header("Animations")
    p:Checkbox("Damage trail", path .. "anim.damage")
    p:Checkbox("Heal flash", path .. "anim.heal", 2)
    p:Note("Lost health stays a moment as a bright piece, then runs after the bar; health gained flashes green.")
    p:Checkbox("Low health", path .. "anim.lowHealth")
    p:Slider("Below", path .. "anim.lowAt", 0.1, 0.6, 0.05, pct, 2)
    p:Note("The border and a glow pulse red while health is below this.")
    p:Checkbox("New target slides in", path .. "anim.targetChange")
    p:Checkbox("Glow in combat", path .. "anim.combat", 2)
    p:Checkbox("Shake when hit", path .. "anim.hit")
    p:Checkbox("Smooth bar movement", path .. "anim.smooth", 2)
    p:Checkbox("Mark the cost of the spell you cast", path .. "anim.costMark")
    p:Color("Cost color", path .. "anim.costColor", 2)
    p:Note("Your own power bar shows what the spell you cast will take, as on the resource display: the part shimmers while you cast and flashes when an instant spell takes it.")
    p:Note("In combat Forever and Retail may keep health secret: the bars stay right, the damage trail and the heal flash wait until it's readable again, and low health is worked out by the game where it can.")
end

---------------------------------------------------------------------------
-- Nameplates
---------------------------------------------------------------------------


local function BuildNameplates(p)
    local path = "nameplates."
    p:Header("Nameplates")
    p:Note("Nameplates in WombatUI's look in place of the game's: name, level, health, a cast bar, your auras on the unit and more. The game's plates keep working underneath (clicks, stacking, fading with distance). In dungeons and raids the game keeps friendly nameplates from addons: those stay the game's.")
    p:Checkbox("Our nameplates", path .. "enabled")
    p:Checkbox("Enemies", path .. "hostile")
    p:Checkbox("Allies", path .. "friendly", 2)
    p:Checkbox("Allies: only the name", path .. "friendlyNameOnly")
    p:Dropdown("Overlapping plates", path .. "motion", {
        { text = "As set in the game", value = "game" },
        { text = "Stack them", value = "stack" },
        { text = "Let them overlap", value = "overlap" },
    }, 2)

    p:Header("Size")
    p:Slider("Width", path .. "width", 60, 220, 2, px)
    p:Slider("Health height", path .. "healthHeight", 4, 30, 1, px, 2)
    p:Slider("Cast bar height", path .. "castHeight", 4, 20, 1, px)
    p:Slider("Text size", path .. "textSize", 7, 16, 1, nil, 2)
    p:Note("The game's plates take the size too (the area you click, and the room they get when stacked). Sizes and stacking change out of combat.")
end

local function BuildNameplateLook(p)
    local path = "nameplates."
    p:Note("These options need \"Our nameplates\" on the General tab.")
    p:Header("Bars")
    p:Dropdown("Bar texture", path .. "texture", ns.Resources.TextureOptions)
    p:Dropdown("Health color", path .. "healthColor", {
        { text = "Reaction", value = "reaction" },
        { text = "Class (players), reaction (others)", value = "class" },
        { text = "Custom color", value = "custom" },
    }, 2)
    p:Color("Custom color", path .. "customColor")
    p:Color("Allied players", path .. "friendlyPlayerColor")
    p:Color("Your party", path .. "partyColor", 2)
    p:Note("By reaction, allied players are blue and only your party (or raid) green, as on the game's plates; the name color \"Reaction\" follows the same.")

    p:Header("Panel")
    p:Slider("Corner radius", path .. "radius", 0, 8, 1, px)
    p:Color("Color", path .. "bgColor", 2)
    p:Slider("Opacity", path .. "bgOpacity", 0, 1, 0.05, pct)
    p:Checkbox("Shadow", path .. "shadow", 2)
    p:Slider("Shadow opacity", path .. "shadowOpacity", 0, 1, 0.05, pct)

    p:Header("Border")
    p:Checkbox("Border", path .. "border")
    p:Slider("Thickness", path .. "borderSize", 1, 4, 1, px, 2)
    p:Color("Color", path .. "borderColor")
    p:Slider("Opacity", path .. "borderOpacity", 0, 1, 0.05, pct, 2)
end

local function BuildNameplateTexts(p)
    local path = "nameplates."
    p:Note("These options need \"Our nameplates\" on the General tab.")
    p:Header("Name")
    p:Checkbox("Names", path .. "name")
    p:Checkbox("Name in the health bar", path .. "nameInBar", 2)
    p:Dropdown("Name color", path .. "nameColor", {
        { text = "White", value = "white" },
        { text = "Reaction", value = "reaction" },
        { text = "Class (players), reaction (others)", value = "class" },
    })
    p:Header("Health and level")
    p:Dropdown("Health text", path .. "healthText", TEXT_MODES)
    p:Checkbox("Level", path .. "level", 2)
    p:Checkbox("Elite and rare ornament", path .. "ornament")
    p:Checkbox("Raid target icon", path .. "raidIcon", 2)
    p:Note("The ornament takes each kind's style and color from the unit frames' Effects tab.")
end

local function BuildNameplateCast(p)
    local path = "nameplates."
    p:Note("These options need \"Our nameplates\" on the General tab.")
    p:Header("Cast bar")
    p:Checkbox("Cast bar", path .. "castbar")
    p:Checkbox("Spell icon", path .. "castIcon", 2)
    p:Checkbox("Spell name", path .. "castName")
    p:Checkbox("Time left", path .. "castTime", 2)
    p:Color("Color", path .. "castColor")
    p:Color("Can't be interrupted", path .. "castLockedColor", 2)
    p:Note("An interrupted cast shows red for a moment.")
end

local function BuildNameplateAuras(p)
    local path = "nameplates."
    p:Note("These options need \"Our nameplates\" on the General tab.")
    p:Header("Auras")
    p:Checkbox("Auras", path .. "auras")
    p:Checkbox("Time left", path .. "auraTimer", 2)
    p:Slider("Icon size", path .. "auraSize", 12, 36, 1, px)
    p:Slider("At most", path .. "maxAuras", 1, 12, 1, nil, 2)
    p:Dropdown("Drawn by", path .. "auraSource", {
        { text = "Automatic", value = "auto" },
        { text = "WombatUI (with the lists)", value = "ours" },
        { text = "The game", value = "game" },
    })
    p:Checkbox("Enemies: all debuffs", path .. "auraAllHostile")
    p:Checkbox("Allies: all buffs", path .. "auraAllFriendly", 2)
    p:Note("Enemies show the debuffs you put on them, allies the buffs you gave them. Auras on the left list show from anyone too; auras on the right list never show.")
    p:Note("Forever and Retail keep other units' auras from addons in combat. Automatic lets the game draw them there: its own aura row moves onto our plate, with the game's look and choice of auras (size, count, \"all\" and the lists then don't apply). WombatUI draws them on the other clients.")

    local box = p:EditBox("Spell name or spell ID")
    local always, never
    local function add(key, list)
        local t = strtrim(box:GetText() or "")
        if t == "" then return end
        local entries = ns.db.nameplates[key]
        for _, e in ipairs(entries) do
            if tostring(e):lower() == t:lower() then return end
        end
        entries[#entries + 1] = tonumber(t) and tostring(tonumber(t)) or t
        box:SetText("")
        box:ClearFocus()
        list.Refresh()
        ns.ApplyAll()
    end
    p:Button("Always show", function() add("auraAlways", always) end, nil, nil, 150)
    p:Button("Never show", function() add("auraNever", never) end, 2, nil, 150)
    always = p:NameList("Always show", path .. "auraAlways")
    never = p:NameList("Never show", path .. "auraNever", 2)
end

local function BuildNameplateExtras(p)
    local path = "nameplates."
    p:Note("These options need \"Our nameplates\" on the General tab.")
    p:Header("Target")
    p:Checkbox("Glow around the target", path .. "targetGlow")
    p:Color("Glow color", path .. "targetGlowColor", 2)
    p:Slider("Target size", path .. "targetScale", 1, 1.5, 0.05, pct)

    p:Header("Threat")
    p:Checkbox("Threat colors", path .. "threat")
    p:Dropdown("Your role", path .. "threatRole", {
        { text = "Automatic", value = "auto" },
        { text = "Tank", value = "tank" },
        { text = "Damage or healer", value = "dps" },
    }, 2)
    p:Color("Safe", path .. "threatSafe")
    p:Color("Warning", path .. "threatWarn", 2)
    p:Color("Danger", path .. "threatDanger")
    p:Note("Enemies fighting you color the health bar by threat. As damage or healer: danger once they attack you, a warning when you're close to pulling them, normal colors otherwise. As tank it turns around: safe while you hold them, a warning when you're about to lose them, danger when they're on someone else. Automatic takes your role in the group, or your specialization.")

    p:Header("Execute range")
    p:Checkbox("Execute mark", path .. "execute")
    p:Slider("Below", path .. "executeAt", 0.05, 0.5, 0.05, pct, 2)
    p:Color("Color below", path .. "executeColor")
    p:Note("A line on enemies' health bars where the execute range begins (Execute, Kill Shot and the like); below it the bar takes the color. It waits while health is secret.")

    p:Header("Quests")
    p:Checkbox("Mark mobs your quests need", path .. "quest")

    p:Header("Animations")
    p:Checkbox("Damage trail", path .. "anim.damage")
    p:Checkbox("Heal flash", path .. "anim.heal", 2)
    p:Checkbox("Smooth bar movement", path .. "anim.smooth")
    p:Checkbox("Low health", path .. "anim.lowHealth", 2)
    p:Slider("Below", path .. "anim.lowAt", 0.1, 0.6, 0.05, pct)
end

local function BuildChatGeneral(p)
    local path = "chat."
    p:Header("Chat")
    p:Note("The game's chat windows in WombatUI's look: a rounded panel behind each window, flat tabs with a mark under the active one and the input box below it. The windows stay the game's: tabs, channels, their settings and the combat log work as always.")
    p:Checkbox("Our chat look", path .. "enabled")
    p:Checkbox("Modern tabs", path .. "tabs")
    p:Checkbox("Input box in our look", path .. "editBox", 2)
    p:Checkbox("Hide the game's chat buttons", path .. "hideButtons")
    p:Checkbox("Arrow keys without Alt", path .. "historyKeys", 2)
    p:Note("Without the game's buttons the mouse wheel scrolls, an arrow in the corner jumps to the newest line, and the menu button in the top right corner copies the chat and opens the social and channel windows. The input box takes the color of the channel you type in. The arrow keys page through what you sent.")

    p:Header("Fading")
    p:Checkbox("Fade when idle", path .. "fade")
    p:Slider("After", path .. "fadeTime", 5, 180, 5, function(v) return v .. " s" end, 2)
    p:Slider("Panel when faded", path .. "fadeAlpha", 0, 1, 0.05, pct)
    p:Note("Lines fade out that long after they came in, and the panel with them; the mouse over the chat, a new message or typing brings the panel back. Lines that faded come back when you scroll.")
end

local function BuildChatLook(p)
    local path = "chat."
    p:Note("These options need \"Our chat look\" on the General tab.")
    p:Header("Panel")
    p:Color("Color", path .. "bgColor")
    p:Slider("Opacity", path .. "bgOpacity", 0, 1, 0.05, pct, 2)
    p:Slider("Corner radius", path .. "radius", 0, 12, 1, px)
    p:Slider("Padding", path .. "padding", 0, 16, 1, px, 2)
    p:Checkbox("Shadow", path .. "shadow")
    p:Slider("Shadow opacity", path .. "shadowOpacity", 0, 1, 0.05, pct, 2)

    p:Header("Border")
    p:Checkbox("Border", path .. "border")
    p:Slider("Thickness", path .. "borderSize", 1, 4, 1, px, 2)
    p:Color("Color", path .. "borderColor")
    p:Slider("Opacity", path .. "borderOpacity", 0, 1, 0.05, pct, 2)

    p:Header("Tabs")
    p:Color("Accent color", path .. "accentColor")
    p:Note("The mark under the active tab, and a tab's glow when a message comes in while it's in the background.")
end

local function BuildChatMessages(p)
    local path = "chat."
    p:Note("These options need \"Our chat look\" on the General tab.")
    p:Header("Messages")
    p:Checkbox("Short channel names", path .. "shortChannels")
    p:Checkbox("Timestamps", path .. "timestamps", 2)
    p:Dropdown("Time format", path .. "timeFormat", {
        { text = "14:32", value = "%H:%M" },
        { text = "14:32:05", value = "%H:%M:%S" },
        { text = "02:32 PM", value = "%I:%M %p" },
    })
    p:Note("[2. Trade - City] becomes [T], [Party] [P], [Guild] [Gu] and so on. Timestamps stay away while the game's own are on (Options > Social).")
    p:Checkbox("Names in class colors", path .. "classColors")
    p:Checkbox("Level after the name", path .. "level", 2)
    p:Note("Levels are known for your group, guild and friends and for players you targeted or hovered.")
    p:Checkbox("Clickable web links", path .. "urls")
    p:Note("Click a link in the chat to get a box to copy it from. The menu button copies the whole window.")

    p:Header("Your name")
    p:Checkbox("Highlight your name", path .. "mention")
    p:Color("Color", path .. "mentionColor", 2)
end

local function BuildChatSounds(p)
    local path = "chat."
    p:Note("These options need \"Our chat look\" on the General tab.")
    p:Header("Whispers")
    p:Checkbox("Sound on whispers", path .. "whisperSound")
    p:Dropdown("Sound", {
        get = function() return ns.db.chat.whisperSoundChoice end,
        set = function(v)
            ns.db.chat.whisperSoundChoice = v
            ns.Alerts.PlaySound(v, "Master")
        end,
    }, ns.Alerts.SoundOptions, 2)
    p:Header("Your name")
    p:Checkbox("Sound when someone names you", path .. "mentionSound")
    p:Dropdown("Sound", {
        get = function() return ns.db.chat.mentionSoundChoice end,
        set = function(v)
            ns.db.chat.mentionSoundChoice = v
            ns.Alerts.PlaySound(v, "Master")
        end,
    }, ns.Alerts.SoundOptions, 2)
    p:Note("Whispers from players and Battle.net friends. Your name counts when it stands on its own in a message, not inside a longer word.")
end

local function BuildTooltipGeneral(p)
    local path = "tooltips."
    p:Header("Tooltips")
    p:Note("The game's tooltips in WombatUI's look: a rounded panel with border and shadow, the border in the color of a player's class, a mob's reaction or an item's quality. Units also get a health bar in our look, their target, their guild rank and the unit frames' ornament. What the tooltips say and when they show stays the game's.")
    p:Checkbox("Our tooltips", path .. "enabled")
    p:Checkbox("Item and spell IDs", path .. "ids", 2)
    p:Note("The ID in a small grey line at the bottom of items, spells and auras.")

    p:Header("Where")
    p:Dropdown("Tooltip spot", path .. "anchor", {
        { text = "Our anchor", value = "fixed" },
        { text = "The game's spot", value = "game" },
    })
    p:Checkbox("At the cursor over the world", path .. "cursorWorld", 2)
    p:Note("This is where tooltips go that the game puts in its corner: units and objects in the world, many buttons. Tooltips of action buttons, bags and windows keep their place next to them. The tooltip grows from the anchor's corner nearest the screen's edge (marked while unlocked).")

    PositionBlock(p, "Unlock (drag the anchor to move it)", function() return ns.Tooltips end, resetXY("tooltips"), function()
        p:Button("Test", function() ns.Tooltips:Test() end)
    end)

    p.y = p.y - 8
    p:Button("Reset tooltip settings", function()
        Confirm(L["Reset all tooltip settings to their defaults?"], function()
            ns.db.tooltips = ns.CopyTable(ns.defaults.tooltips)
            ns.ApplyAll(true)
        end)
    end, nil, nil, 180)
end

local function tooltipFontOptions()
    local list = { { text = "The game's font", value = "" } }
    for _, f in ipairs(fontOptions()) do list[#list + 1] = f end
    return list
end

local function BuildTooltipLook(p)
    local path = "tooltips."
    p:Note("These options need \"Our tooltips\" on the General tab.")
    p:Header("Panel")
    p:Color("Color", path .. "bgColor")
    p:Slider("Opacity", path .. "bgOpacity", 0, 1, 0.05, pct, 2)
    p:Slider("Corner radius", path .. "radius", 0, 12, 1, px)
    p:Checkbox("Shadow", path .. "shadow")
    p:Slider("Shadow opacity", path .. "shadowOpacity", 0, 1, 0.05, pct, 2)

    p:Header("Border")
    p:Checkbox("Border", path .. "border")
    p:Slider("Thickness", path .. "borderSize", 1, 4, 1, px, 2)
    p:Color("Color", path .. "borderColor")
    p:Slider("Opacity", path .. "borderOpacity", 0, 1, 0.05, pct, 2)
    p:Checkbox("Border in item quality color", path .. "qualityBorder")
    p:Note("Uncommon items and better get a border in their quality's color: green, blue, purple, orange. The border of units is on the Units tab.")

    p:Header("Text")
    p:Dropdown("Font", path .. "font", tooltipFontOptions)
    p:Slider("Text size", path .. "textSize", 8, 20, 1, px, 2)
    p:Note("The title line is 2 px bigger, small print 2 px smaller. The fonts go for every tooltip in the game, also other addons'.")
end

local function BuildTooltipUnits(p)
    local path = "tooltips."
    p:Note("These options need \"Our tooltips\" on the General tab.")
    p:Header("Colors")
    p:Checkbox("Names in class colors", path .. "classNames")
    p:Checkbox("Border in class color", path .. "classBorder", 2)
    p:Note("Players in their class's color, everyone else in the color of how they stand to you (hostile red, neutral yellow, friendly green), grey when dead or tapped by others.")

    p:Header("Health bar")
    p:Checkbox("Health bar in our look", path .. "healthBar")
    p:Dropdown("Bar texture", path .. "texture", ns.Resources.TextureOptions, 2)
    p:Slider("Height", path .. "barHeight", 4, 20, 1, px)
    p:Dropdown("Health text", path .. "healthText", TEXT_MODES, 2)
    p:Note("Inside the panel, in the unit's color. Off, the game's bar stays under the tooltip.")

    p:Header("Lines")
    p:Checkbox("Target of the unit", path .. "target")
    p:Checkbox("Guild with rank", path .. "guildRank", 2)
    p:Checkbox("Ornament for elite, rare and boss", path .. "ornament")
    p:Note("The target line follows when the unit changes its target, and says \">> YOU <<\" when it's you. Your own guild shows in green. The ornament takes its style and colors from the unit frames' settings (Unit frames > Look).")
end

local function BuildMapGeneral(p)
    local path = "map."
    p:Header("Minimap")
    p:Note("A minimap in WombatUI's look in place of the game's: square with rounded corners or round, with a border and shadow, the zone name above it, the clock below and your coordinates, status icons and zoom buttons on it. The other addons' minimap buttons gather in a drawer beside it. The map itself stays the game's (clicks, pings, tracking, the mouse wheel zooms).")
    p:Checkbox("Our minimap", path .. "enabled")
    p:Dropdown("Shape", path .. "shape", {
        { text = "Square", value = "square" },
        { text = "Round", value = "round" },
    }, 2)
    p:Slider("Size", path .. "size", 120, 320, 2, px)
    p:Slider("Scale", path .. "scale", 0.5, 2, 0.05, pct, 2)
    p:Note("Switched off, the game's minimap comes back; a /reload brings back every detail of it.")

    p:Header("Zoom")
    p:Checkbox("Zoom buttons", path .. "zoomButtons")
    p:Checkbox("Zoom back out", path .. "autoZoom", 2)
    p:Slider("After", path .. "autoZoomDelay", 3, 60, 1, function(v) return v .. " s" end)
    p:Note("The mouse wheel over the map zooms too.")

    PositionBlock(p, "Unlock (drag the minimap to move it)", function() return ns.MinimapFrame end, resetXY("map"))

    p.y = p.y - 8
    p:Button("Reset minimap settings", function()
        Confirm(L["Reset all minimap settings to their defaults?"], function()
            ns.db.map = ns.CopyTable(ns.defaults.map)
            ns.db.map.placeVersion = 2
            ns.ApplyAll(true)
        end)
    end, nil, nil, 180)
end

local function BuildMapLook(p)
    local path = "map."
    p:Note("These options need \"Our minimap\" on the General tab.")
    p:Header("Border")
    p:Checkbox("Border", path .. "border")
    p:Slider("Thickness", path .. "borderSize", 1, 6, 1, px, 2)
    p:Color("Color", path .. "borderColor")
    p:Slider("Opacity", path .. "borderOpacity", 0, 1, 0.05, pct, 2)
    p:Slider("Corner radius", path .. "radius", 0, 40, 1, px)
    p:Note("The corner radius goes in steps of 5 percent of the map's side; the round map has none.")

    p:Header("Shadow")
    p:Checkbox("Shadow", path .. "shadow")
    p:Slider("Shadow opacity", path .. "shadowOpacity", 0, 1, 0.05, pct, 2)

    p:Header("Labels and buttons")
    p:Color("Background", path .. "pillColor")
    p:Slider("Opacity", path .. "pillOpacity", 0, 1, 0.05, pct, 2)
    p:Slider("Text size", path .. "textSize", 8, 18, 1)
    p:Slider("Icon size", path .. "iconSize", 14, 32, 1, px, 2)
end

local function BuildMapInfo(p)
    local path = "map."
    p:Note("These options need \"Our minimap\" on the General tab.")
    p:Header("Zone")
    p:Checkbox("Zone name above the map", path .. "zone")
    p:Dropdown("Color", path .. "zoneColor", {
        { text = "By PvP status", value = "pvp" },
        { text = "White", value = "white" },
    }, 2)
    p:Note("Click the zone name for the world map. By PvP status it's colored like the game's: green friendly, red hostile, orange contested, blue sanctuary.")

    p:Header("Coordinates")
    p:Checkbox("Coordinates on the map", path .. "coords")
    p:Slider("Decimals", path .. "coordsDecimals", 0, 1, 1, nil, 2)
    p:Note("Where the game won't tell your position (in dungeons, for example), they're hidden.")

    p:Header("Clock")
    p:Checkbox("Clock below the map", path .. "clock")
    p:Checkbox("Server time", path .. "clockServer", 2)
    p:Checkbox("24-hour clock", path .. "clock24")
    p:Checkbox("Calendar invitations", path .. "calendar", 2)
    p:Note("Click the clock for the calendar (where the game has one), right-click for the stopwatch; its tooltip shows both times. A mark beside it says invitations are waiting.")
end

local function BuildMapButtons(p)
    local path = "map."
    p:Note("These options need \"Our minimap\" on the General tab.")
    p:Header("Status icons")
    p:Checkbox("New mail", path .. "mail")
    p:Checkbox("Tracking", path .. "tracking", 2)
    p:Checkbox("Queues (dungeon finder, battlegrounds)", path .. "queue")
    p:Checkbox("Dungeon difficulty", path .. "difficulty", 2)
    p:Note("Mail and queues sit in the top left corner, tracking and the difficulty in the top right one. Tracking and queues are the game's own buttons, moved there; switching them on or off takes a /reload.")

    p:Header("Addon buttons")
    p:Checkbox("Gather them in a drawer", path .. "collect")
    p:Checkbox("In our look", path .. "buttonLook", 2)
    p:Dropdown("Drawer", path .. "drawer", {
        { text = "Opens on a click", value = "toggle" },
        { text = "Always there", value = "bar" },
    })
    p:Dropdown("Side", path .. "drawerSide", {
        { text = "Left", value = "left" },
        { text = "Right", value = "right" },
        { text = "Below", value = "bottom" },
    }, 2)
    p:Slider("Columns", path .. "columns", 1, 12, 1)
    p:Slider("Button size", path .. "buttonSize", 18, 40, 1, px, 2)
    p:Note("The other addons' minimap buttons (and the game's own extras, such as the expansion summary on Retail) leave the map's edge for a drawer. The button in the bottom left corner opens it; it closes again a moment after the mouse leaves. Buttons an addon hides stay hidden. Their old look comes back after a /reload.")

    p:Header("Minimap button")
    p:Checkbox("Show minimap button", "minimap.enabled")
    p:Note("Click: journal. Right-click: settings. Shift-click: test fight. Ctrl-click: macro builder. Drag it along the minimap edge. WombatUI is also listed in the addon compartment.")
end

local function BuildMapAnimations(p)
    local path = "map."
    p:Note("These options need \"Our minimap\" on the General tab.")
    p:Header("Animations")
    p:Checkbox("Fade in", path .. "anim.fadeIn")
    p:Checkbox("Pulse on new mail", path .. "anim.mailPulse", 2)
    p:Checkbox("Glow in combat", path .. "anim.combatGlow")
    p:Color("Glow color", path .. "combatGlowColor", 2)
end

local function BuildMacroBuilder(p)
    p:Header("Macro builder")
    p:Note("Build macros from blocks instead of typing them: pick a command, add conditions such as Shift, @mouseover or in combat as chips, and drag spells from your spellbook or items from your bags into the slots. Existing macros open as blocks, too.")
    p:Note("While you build, the character count, a check of spells and conditions and a live view of what each line would do right now (hold Shift, change your target) stay in sight. Save writes the macro straight into the game's macros, general or for this character.")
    p:Button("Open macro builder", function()
        Config.panel:Hide()
        ns.MacroBuilder:Open()
    end)
    p:Note("Also with /wl macro, Ctrl-click on the minimap button or the \"Builder\" button in the game's macro window.")
end

local function BuildCustomSounds(p)
    local A = ns.Alerts
    p:Header("Custom sounds")
    p:Note("Put .ogg or .mp3 files into Interface\\AddOns\\WombatLog\\Media\\Custom\\ and restart the game: it only sees new files after a restart, /reload is not enough. Then add each file by name below. Added sounds show up in every sound list as \"Custom: ...\".")
    p:Note("Updating WombatUI can replace the addon folder, so keep a copy of your sounds.")

    local selected, added
    local function try(file)
        if not A.TryCustomSound(file, "Master") then
            ns.Print(L["%s not found. Check the folder and file name, then restart the game."]:format(file))
        end
    end
    local box = p:EditBox("File name")
    box:SetMaxLetters(64)
    p:Button("Add", function()
        local file = A.AddCustomSound(box:GetText())
        if not file then return end
        box:SetText("")
        box:ClearFocus()
        selected = file
        added.Refresh()
        try(file)
    end, 2, -18, 100)

    added = p:Dropdown("Added sounds", {
        get = function()
            for _, f in ipairs(A.CustomSounds()) do
                if f == selected then return selected end
            end
            selected = nil
            return nil
        end,
        set = function(v)
            selected = v
            try(v)
        end,
    }, function()
        local list = {}
        for _, f in ipairs(A.CustomSounds()) do list[#list + 1] = { text = f, value = f, raw = true } end
        return list
    end)
    p:Button("Play", function()
        if selected then try(selected) end
    end)
    p:Button("Remove", function()
        if not selected then return end
        A.RemoveCustomSound(selected)
        selected = nil
        added.Refresh()
    end, 2)
end

---------------------------------------------------------------------------
-- Language
---------------------------------------------------------------------------

-- The language choice; a new one asks to reload. beforeReload runs right before it.
function Config.LanguageBind(beforeReload)
    return {
        get = function() return WombatLogDB.locale or "auto" end,
        set = function(v)
            if v == (WombatLogDB.locale or "auto") then return end
            WombatLogDB.locale = v
            Confirm(L["The new language is used after reloading the interface. Reload now?"], function()
                if beforeReload then beforeReload() end
                ReloadUI()
            end)
        end,
    }
end

local function BuildLanguage(p)
    p:Header("Language")
    p:Dropdown("Language", Config.LanguageBind(), ns.LocaleOptions)
    p:Note("Applies to all characters. \"Automatic\" follows the language of your game client and falls back to English.")
    p:Note("Missing your language? Copy Locales/deDE.lua in the addon folder, translate it and add it to WombatLog.toc. It then shows up here by itself. Translations are welcome on GitHub.")
end

---------------------------------------------------------------------------
-- Profiles
---------------------------------------------------------------------------

local function BuildProfiles(p)
    local Profiles = ns.Profiles
    local function profileOptions(exclude)
        local list = {}
        for _, name in ipairs(Profiles.List()) do
            if name ~= exclude then list[#list + 1] = { text = name, value = name, raw = true } end
        end
        return list
    end

    p:Header("Active profile")
    p:Note("Profiles are shared by all your characters. Each character remembers which one it uses.")
    p:Dropdown("Profile for this character", {
        get = Profiles.Current,
        set = Profiles.Set,
    }, function() return profileOptions() end)

    p:Header("New profile")
    local nameBox = p:EditBox("Name")
    local function create(copy)
        local name = strtrim(nameBox:GetText() or "")
        if Profiles.New(name, copy and Profiles.Current() or nil) then
            nameBox:SetText("")
            nameBox:ClearFocus()
            ns.Print(L["now using profile '%s'."]:format(name))
        else
            ns.Print(L["enter a profile name that isn't taken yet."])
        end
    end
    p:Button("Create with defaults", function() create(false) end)
    p:Button("Copy current profile", function() create(true) end, 2)

    p:Header("Manage")
    local deleteTarget
    p:Dropdown("Profile to delete", {
        get = function() return deleteTarget end,
        set = function(v) deleteTarget = v end,
    }, function() return profileOptions(Profiles.Current()) end)
    p:Button("Delete", function()
        local target = deleteTarget
        if not target then return end
        Confirm(L["Delete profile '%s'?"]:format(target), function()
            Profiles.Delete(target)
            deleteTarget = nil
            Config:RefreshAll()
        end)
    end, 2, -18, 120)
    p:Button("Reset current profile", function()
        Confirm(L["Reset profile '%s' to defaults?"]:format(Profiles.Current()), Profiles.Reset)
    end)
end

---------------------------------------------------------------------------
-- Overview: every feature with its switch, a test and a way to its settings
---------------------------------------------------------------------------

-- Everything that can be unlocked and dragged, as objects with .unlocked and :SetLocked.
local function movables()
    return {
        { unlocked = not ns.locked, SetLocked = function(_, l) ns.Display:SetLocked(l) end },
        ns.Alerts.crit, ns.Alerts.proc, ns.Reminders, ns.Report,
        ns.KillAlert, ns.XPTracker, ns.QuestProgress, ns.QuestTracker, ns.Resources, ns.FlightTimer,
        ns.MinimapFrame, ns.Tooltips,
    }
end

-- { feature, its switch, its test (or nil) }; the feature's name is its sidebar tab's.
local OVERVIEW = {
    { "Combat log", "behaviour.enabled", function() ns.RunTest() end },
    { "Crit alerts", "alerts.visual.enabled", function() ns.Alerts:Test() end },
    { "Proc alerts", "procs.enabled", function() ns.Alerts:TestProc() end },
    { "Spell reminders", "reminders.enabled", function() ns.Reminders:Test() end },
    { "Range indicator", "rangeIndicator.enabled", function() ns.RangeIndicator:Test() end },
    { "Swing timer", "swing.enabled", function() ns.Swing:Test() end },
    { "Global cooldown", "gcd.enabled", function() ns.GCD:Test() end },
    { "Fight summary", "stats.summary.enabled", function() ns.Report:TestSummary() end },
    { "Kill alerts", "killAlert.enabled", function() ns.KillAlert:Test() end },
    { "XP tracker", "xpTracker.enabled", function() ns.XPTracker:Test() end },
    { "Quest progress", "questProgress.enabled", function() ns.QuestProgress:Test() end },
    { "Quest tracker", "questTracker.enabled", function() ns.QuestTracker:Test() end },
    { "Quest items", "questItems.enabled" },
    { "Flight timer", "flightTimer.enabled", function() ns.FlightTimer:Test() end },
    { "Sparkles", "sparkle.enabled", function() ns.Sparkle:Test() end },
    { "Session", "session.enabled" },
    { "Resource display", "resources.enabled", function() ns.Resources:Test() end },
    { "Bag slots", "bagSlots.enabled" },
    { "Minimap", "map.enabled" },
    { "Chat", "chat.enabled" },
    { "Tooltips", "tooltips.enabled", function() ns.Tooltips:Test() end },
}

local function BuildOverview(p)
    p:Header("Overview")
    p:Note("Turn features on or off, try them out, or jump to their settings. Use the search at the top right to find any setting by name.")
    for _, f in ipairs(OVERVIEW) do
        p:Checkbox(f[1], f[2])
        local open = p:Button("Settings", function() Config:SelectTabByName(f[1]) end, 2, -1, 110)
        if f[3] then
            local test = CreateFrame("Button", nil, p.child, "UIPanelButtonTemplate")
            test:SetSize(80, 24)
            test:SetText(L["Test"])
            test:SetPoint("LEFT", open, "RIGHT", 6, 0)
            test:SetScript("OnClick", f[3])
        end
    end

    p:Header("Position")
    p:Checkbox("Unlock everything (drag to move)", {
        get = function()
            for _, m in ipairs(movables()) do
                if m.unlocked then return true end
            end
            return false
        end,
        set = function(v)
            for _, m in ipairs(movables()) do
                if (m.unlocked and true or false) ~= v then m:SetLocked(not v) end
            end
        end,
    })
    p:Note("Shows everything that can be moved, each with a blue area to drag. Each feature's first page has its own Unlock and Reset position.")
end

-- The sidebar: an overview, then one tab per feature under group headings. Bigger
-- features split into sub-tabs along the top; their first one holds the switch and
-- the position. An entry is { "Name", builder }, { "Name", { { "Sub-tab", builder },
-- ... } } or { group = "Heading" }.
local TABS = {
    { "Overview", BuildOverview },
    { group = "Combat" },
    { "Combat log", {
        { "General", BuildLogWindow },
        { "Layout", BuildLogLayout },
        { "Header", BuildLogHeader },
        { "Crits", BuildLogCrits },
        { "Colors", BuildLogColors },
        { "Events", BuildLogEvents },
    } },
    { "Crit alerts", {
        { "Visual", BuildAlertVisual },
        { "Sound", BuildAlertSound },
        { "Streaks & records", BuildAlertStreaks },
    } },
    { "Proc alerts", {
        { "General", BuildProcGeneral },
        { "Buffs", BuildProcBuffs },
        { "Look", BuildProcLook },
    } },
    { "Spell reminders", {
        { "General", BuildRemGeneral },
        { "Spells", BuildRemSpells },
        { "Look", BuildRemLook },
    } },
    { "Range indicator", {
        { "General", BuildRangeGeneral },
        { "Spells", BuildRangeSpells },
        { "Look", BuildRangeLook },
    } },
    { "Swing timer", BuildSwing },
    { "Global cooldown", BuildGCD },
    { "Fight summary", {
        { "Summary", BuildStatsSummary },
        { "History & records", BuildStatsHistory },
    } },
    { group = "Leveling & quests" },
    { "Kill alerts", {
        { "General", BuildKillGeneral },
        { "Sound", BuildKillSound },
        { "Look", BuildKillLook },
        { "XP bar", BuildKillBar },
        { "Quest alert", BuildKillQuest },
    } },
    { "XP tracker", {
        { "General", BuildTrackerGeneral },
        { "Look", BuildTrackerLook },
        { "XP bar", BuildTrackerBar },
        { "Animation", BuildTrackerIdle },
    } },
    { "Quest progress", {
        { "General", BuildQuestGeneral },
        { "Look", BuildQuestLook },
        { "Bars", BuildQuestBars },
        { "Sound", BuildQuestSound },
    } },
    { "Quest tracker", {
        { "General", BuildTrackerQuests },
        { "Look", BuildTrackerLook },
    } },
    { "Quest items", BuildQuestItems },
    { "Flight timer", BuildFlightTimer },
    { "Sparkles", {
        { "General", BuildSparkleGeneral },
        { "Look", BuildSparkleLook },
    } },
    { "Session", BuildSession },
    { group = "Interface" },
    { "Resource display", {
        { "General", BuildResGeneral },
        { "Look", BuildResLook },
        { "Health", BuildResHealth },
        { "Power", BuildResPower },
        { "Combo points", BuildResCombo },
        { "Cast bar", BuildResCast },
    } },
    { "Action bars", {
        { "General", BuildActionBars },
        { "Buttons", BuildBlizzardButtons },
        { "Bars", BuildBlizzardBars },
        { "Animations", BuildBlizzardAnimations },
    } },
    { "Unit frames", {
        { "General", BuildUnitFrames },
        { "Player", UnitFramePage("player", "Player") },
        { "Target", UnitFramePage("target", "Target") },
        { "Target of target", UnitFramePage("targettarget", "Target of target") },
        { "Focus", UnitFramePage("focus", "Focus") },
        { "Pet", UnitFramePage("pet", "Pet") },
        { "Party", BuildPartyFrames },
        { "Look", BuildUnitFrameLook },
        { "Effects", BuildUnitFrameEffects },
    } },
    { "Nameplates", {
        { "General", BuildNameplates },
        { "Look", BuildNameplateLook },
        { "Texts", BuildNameplateTexts },
        { "Cast bar", BuildNameplateCast },
        { "Auras", BuildNameplateAuras },
        { "Extras", BuildNameplateExtras },
    } },
    { "Bag slots", BuildBagSlots },
    { "Chat", {
        { "General", BuildChatGeneral },
        { "Look", BuildChatLook },
        { "Messages", BuildChatMessages },
        { "Sounds", BuildChatSounds },
    } },
    { "Tooltips", {
        { "General", BuildTooltipGeneral },
        { "Look", BuildTooltipLook },
        { "Units", BuildTooltipUnits },
    } },
    { "Minimap", {
        { "General", BuildMapGeneral },
        { "Look", BuildMapLook },
        { "Info", BuildMapInfo },
        { "Buttons", BuildMapButtons },
        { "Animations", BuildMapAnimations },
    } },
    { "Macro builder", BuildMacroBuilder },
    { group = "General" },
    { "Custom sounds", BuildCustomSounds },
    { "Language", BuildLanguage },
    { "Profiles", BuildProfiles },
}

---------------------------------------------------------------------------
-- Panel
---------------------------------------------------------------------------

-- Sidebar tabs mark the active one on the left edge, sub-tabs along the bottom.
local function TabButton(parent, label, mark)
    local b = CreateFrame("Button", nil, parent)
    local bg = b:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints()
    bg:SetColorTexture(1, 1, 1, 0.05)
    local hl = b:CreateTexture(nil, "HIGHLIGHT")
    hl:SetAllPoints()
    hl:SetColorTexture(1, 1, 1, 0.08)
    b.underline = b:CreateTexture(nil, "ARTWORK")
    b.underline:SetColorTexture(1, 0.82, 0, 0.9)
    b.text = b:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    b.text:SetText(L[label])
    if mark == "bottom" then
        b.underline:SetHeight(2)
        b.underline:SetPoint("BOTTOMLEFT")
        b.underline:SetPoint("BOTTOMRIGHT")
        b.text:SetPoint("CENTER", 0, 1)
    else
        b.underline:SetWidth(3)
        b.underline:SetPoint("TOPLEFT")
        b.underline:SetPoint("BOTTOMLEFT")
        b.text:SetPoint("LEFT", 10, 0)
    end
    return b
end

local function Highlight(b, on)
    b.underline:SetShown(on)
    b.text:SetTextColor(on and 1 or 0.7, on and 0.82 or 0.7, on and 0 or 0.7)
end

-- sub: which sub-tab to show; each feature remembers its last one.
function Config:SelectTab(index, sub)
    if self.results then self.results:Hide() end
    self:ScrollSidebarTo(self.tabs[index])
    for i, tab in ipairs(self.tabs) do
        local on = i == index
        Highlight(tab, on)
        if tab.page then tab.page.scroll:SetShown(on) end
        if tab.subs then
            if on and sub then tab.sub = sub end
            tab.bar:SetShown(on)
            for j, s in ipairs(tab.subs) do
                Highlight(s, j == tab.sub)
                s.page.scroll:SetShown(on and j == tab.sub)
            end
        end
    end
end

function Config:SelectTabByName(name)
    for i, tab in ipairs(self.tabs) do
        if tab.name == name then return self:SelectTab(i) end
    end
end

---------------------------------------------------------------------------
-- Search: a box at the top right; typing lists the matching settings as
-- "Feature » Sub-tab » Setting", and a click goes there and lights the setting up
---------------------------------------------------------------------------

local MAX_RESULTS = 16
local RESULT_H = 24
local FLASH_TIME = 1.6

-- Lowercase and without color codes, for matching.
local function plain(s)
    return (s:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):lower())
end

function Config:Search(text)
    local q = plain(strtrim(text or ""))
    local box = self.results
    if q == "" then
        box:Hide()
        return
    end
    -- settings whose name starts with the text first, then the ones containing it
    local first, rest, seen = {}, {}, {}
    for _, e in ipairs(searchIndex) do
        local t = plain(e.text)
        local key = e.where .. "\1" .. t
        local at = not seen[key] and t:find(q, 1, true)
        if at then
            seen[key] = true
            local list = at == 1 and first or rest
            list[#list + 1] = e
        end
    end
    for _, e in ipairs(rest) do first[#first + 1] = e end
    box.found = first
    for i = 1, MAX_RESULTS do
        local row, e = box.rows[i], first[i]
        row:SetShown(e and true or false)
        if e then
            row.entry = e
            if e.widget then
                row.text:SetText("|cff999999" .. e.where .. " »|r " .. e.text)
            else
                row.text:SetText(e.where) -- a feature or sub-tab itself
            end
        end
    end
    if #first == 0 then
        box.footer:SetText(L["No settings found."])
    elseif #first > MAX_RESULTS then
        box.footer:SetText(L["%d more - type more to narrow it down."]:format(#first - MAX_RESULTS))
    else
        box.footer:SetText("")
    end
    box:Show()
end

-- Goes to a search result: its tab and sub-tab, scrolled so the setting is in sight,
-- and lights it up for a moment.
function Config:Jump(e)
    self.searchBox:ClearFocus()
    self.results:Hide()
    self:SelectTab(e.tab, e.sub)
    local scroll, w = e.page.scroll, e.widget
    if not w then
        scroll:SetVerticalScroll(0)
        return
    end
    C_Timer.After(0, function()
        local range = scroll:GetVerticalScrollRange() or 0
        scroll:SetVerticalScroll(math.max(0, math.min(range, -w.pageY - 40)))
        local page = e.page
        if not page.flash then
            page.flash = page.child:CreateTexture(nil, "BACKGROUND")
            page.flash:SetColorTexture(1, 0.82, 0, 1)
        end
        local f = page.flash
        f:ClearAllPoints()
        f:SetPoint("TOPLEFT", page.child, "TOPLEFT", w.pageX - 6, w.pageY + 3)
        f:SetSize(WIDGET_W + 12, w.pageH)
        f:SetAlpha(0)
        f:Show()
        local t = 0
        self.flashDriver:SetScript("OnUpdate", function(driver, dt)
            t = t + dt
            -- two soft pulses, then gone
            local a = math.max(0, 1 - t / FLASH_TIME) * (0.15 - 0.15 * math.cos(t * math.pi * 2.5))
            f:SetAlpha(a)
            if t >= FLASH_TIME then
                f:Hide()
                driver:SetScript("OnUpdate", nil)
            end
        end)
    end)
end

local function CreateSearch(panel)
    local ok, box = pcall(CreateFrame, "EditBox", nil, panel, "SearchBoxTemplate")
    if not ok or not box then
        box = CreateFrame("EditBox", nil, panel, "InputBoxTemplate")
    end
    box:SetSize(200, 20)
    box:SetPoint("TOPRIGHT", panel, "TOPRIGHT", -30, -20)
    box:SetAutoFocus(false)
    box:SetMaxLetters(40)
    -- the hint while empty: the template's own, or one of ours
    local hint = box.Instructions
    if not hint then
        hint = box:CreateFontString(nil, "ARTWORK", "GameFontDisable")
        hint:SetPoint("LEFT", 4, 0)
    end
    hint:SetText(L["Search settings"])
    local function updateHint()
        hint:SetShown(box:GetText() == "" and not box:HasFocus())
    end
    box:HookScript("OnTextChanged", function(self)
        updateHint()
        Config:Search(self:GetText())
    end)
    box:HookScript("OnEditFocusGained", function(self)
        updateHint()
        Config:Search(self:GetText())
    end)
    box:HookScript("OnEditFocusLost", updateHint)
    box:SetScript("OnEscapePressed", function(self)
        self:SetText("")
        self:ClearFocus()
        Config.results:Hide()
    end)
    box:SetScript("OnEnterPressed", function(self)
        local found = Config.results.found
        if Config.results:IsShown() and found and found[1] then
            Config:Jump(found[1])
        else
            self:ClearFocus()
        end
    end)

    -- the result list covers the page area
    local r = CreateFrame("Frame", nil, panel)
    r:SetPoint("TOPLEFT", panel, "TOPLEFT", SIDEBAR_W + 26, -50)
    r:SetPoint("BOTTOMRIGHT", panel, "BOTTOMRIGHT", -20, 8)
    r:SetFrameLevel(panel:GetFrameLevel() + 30)
    r:EnableMouse(true)
    local bg = r:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints()
    bg:SetColorTexture(0.05, 0.05, 0.07, 0.97)
    r.rows = {}
    for i = 1, MAX_RESULTS do
        local row = CreateFrame("Button", nil, r)
        row:SetHeight(RESULT_H)
        row:SetPoint("TOPLEFT", 8, -6 - (i - 1) * (RESULT_H + 2))
        row:SetPoint("RIGHT", r, "RIGHT", -8, 0)
        local hl = row:CreateTexture(nil, "HIGHLIGHT")
        hl:SetAllPoints()
        hl:SetColorTexture(1, 0.82, 0, 0.12)
        row.text = row:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        row.text:SetPoint("LEFT", 8, 0)
        row.text:SetPoint("RIGHT", -8, 0)
        row.text:SetJustifyH("LEFT")
        row.text:SetWordWrap(false)
        row:SetScript("OnClick", function(self) Config:Jump(self.entry) end)
        r.rows[i] = row
    end
    r.footer = r:CreateFontString(nil, "OVERLAY", "GameFontDisable")
    r.footer:SetPoint("TOPLEFT", 16, -10 - MAX_RESULTS * (RESULT_H + 2))
    r:Hide()
    Config.results = r
    Config.searchBox = box
    Config.flashDriver = CreateFrame("Frame", nil, panel)
end

-- A page of settings widgets in another window (the welcome screen), already shown.
function Config:EmbedPage(parent, left, top, right, bottom)
    local p = NewPage(parent, top, left, right, bottom)
    p.scroll:Show()
    return p
end

function Config:RefreshAll()
    if not self.panel then return end
    refreshing = true
    for _, w in ipairs(widgets) do w.Refresh() end
    refreshing = false
    self.profileText:SetText(L["Profile:"] .. " |cffffffff" .. (ns.Profiles.Current() or "") .. "|r")
end

-- A thin line around a frame.
local function Border(f, r, g, b, a)
    for _, side in ipairs({ { "TOPLEFT", "TOPRIGHT", nil, 1 }, { "BOTTOMLEFT", "BOTTOMRIGHT", nil, 1 },
                            { "TOPLEFT", "BOTTOMLEFT", 1, nil }, { "TOPRIGHT", "BOTTOMRIGHT", 1, nil } }) do
        local t = f:CreateTexture(nil, "BORDER")
        t:SetColorTexture(r, g, b, a)
        t:SetPoint(side[1])
        t:SetPoint(side[2])
        if side[3] then t:SetWidth(side[3]) else t:SetHeight(side[4]) end
    end
end

-- The settings are a window of their own, not a page in the game's settings: there
-- they'd have to fit the game's frame, and the sidebar outgrew it.
local function CreateWindow()
    local f = CreateFrame("Frame", "WombatLogConfig", UIParent)
    f:Hide()
    local screenH = UIParent:GetHeight() or WINDOW_H
    f:SetSize(WINDOW_W, math.max(480, math.min(WINDOW_H, screenH - 60)))
    f:SetPoint("CENTER")
    f:SetFrameStrata("HIGH")
    f:SetToplevel(true)
    f:SetClampedToScreen(true)
    f:SetMovable(true)
    f:EnableMouse(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", f.StartMoving)
    f:SetScript("OnDragStop", f.StopMovingOrSizing)
    local bg = f:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints()
    bg:SetColorTexture(0.05, 0.05, 0.07, 0.96)
    Border(f, 1, 0.82, 0, 0.35)
    local close = CreateFrame("Button", nil, f, "UIPanelCloseButton")
    close:SetPoint("TOPRIGHT", -2, -2)
    tinsert(UISpecialFrames, "WombatLogConfig") -- Escape closes it
    return f
end

-- The sidebar scrolls with the mouse wheel when its tabs are taller than the window;
-- a slim bar on its right shows where you are.
local function CreateSidebar(panel)
    local side = CreateFrame("ScrollFrame", nil, panel)
    side:SetPoint("TOPLEFT", panel, "TOPLEFT", 12, -50)
    side:SetPoint("BOTTOMLEFT", panel, "BOTTOMLEFT", 12, 10)
    side:SetWidth(SIDEBAR_W + 8)
    local child = CreateFrame("Frame", nil, side)
    child:SetSize(SIDEBAR_W + 8, 1)
    side:SetScrollChild(child)
    local thumb = side:CreateTexture(nil, "OVERLAY")
    thumb:SetColorTexture(1, 0.82, 0, 0.35)
    thumb:SetWidth(2)
    local function update()
        local range = side:GetVerticalScrollRange() or 0
        local h = side:GetHeight() or 0
        if range <= 0.5 or h <= 0 then
            thumb:Hide()
            return
        end
        local th = math.max(24, h * h / (h + range))
        thumb:ClearAllPoints()
        thumb:SetPoint("TOPRIGHT", side, "TOPRIGHT", 0, -(h - th) * side:GetVerticalScroll() / range)
        thumb:SetHeight(th)
        thumb:Show()
    end
    side:EnableMouseWheel(true)
    side:SetScript("OnMouseWheel", function(self, delta)
        local range = self:GetVerticalScrollRange() or 0
        self:SetVerticalScroll(math.max(0, math.min(range, self:GetVerticalScroll() - delta * SIDEBAR_STEP)))
    end)
    side:SetScript("OnVerticalScroll", update)
    side:SetScript("OnScrollRangeChanged", update)
    side:SetScript("OnSizeChanged", update)
    side.child = child
    return side
end

-- Scrolls the sidebar just enough to show this tab.
function Config:ScrollSidebarTo(tab)
    local side = self.sidebar
    if not (side and tab and tab.sideY) then return end
    local top, h = -tab.sideY, side:GetHeight() or 0
    if h <= 0 then return end -- not laid out yet
    local cur = side:GetVerticalScroll()
    local range = side:GetVerticalScrollRange() or 0
    if top < cur then
        side:SetVerticalScroll(math.max(0, top - 8))
    elseif top + 20 > cur + h then
        side:SetVerticalScroll(math.max(0, math.min(range, top + 28 - h)))
    end
end

-- A page in the game's AddOns settings that only leads to the window.
local function RegisterInGameSettings()
    local stub = CreateFrame("Frame")
    local title = stub:CreateFontString(nil, "ARTWORK", "GameFontHighlightHuge")
    title:SetPoint("TOPLEFT", 16, -16)
    title:SetText(L["WombatUI (formerly WombatLog)"])
    local note = stub:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
    note:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -12)
    note:SetText(L["WombatUI's settings open in a window of their own."])
    local open = CreateFrame("Button", nil, stub, "UIPanelButtonTemplate")
    open:SetSize(180, 26)
    open:SetPoint("TOPLEFT", note, "BOTTOMLEFT", 0, -12)
    open:SetText(L["Open settings"])
    local function go()
        if SettingsPanel and SettingsPanel:IsShown() then HideUIPanel(SettingsPanel) end
        if InterfaceOptionsFrame and InterfaceOptionsFrame:IsShown() then HideUIPanel(InterfaceOptionsFrame) end
        Config.panel:Show()
    end
    open:SetScript("OnClick", go)
    -- picking WombatLog in the list goes straight to the window
    stub:SetScript("OnShow", function() C_Timer.After(0, go) end)
    if Settings and Settings.RegisterCanvasLayoutCategory then
        local category = Settings.RegisterCanvasLayoutCategory(stub, L["WombatUI (formerly WombatLog)"])
        Settings.RegisterAddOnCategory(category)
    elseif InterfaceOptions_AddCategory then
        stub.name = L["WombatUI (formerly WombatLog)"]
        InterfaceOptions_AddCategory(stub)
    end
end

function Config:Init()
    local panel = CreateWindow()
    self.panel = panel
    local side = CreateSidebar(panel)
    self.sidebar = side

    local title = panel:CreateFontString(nil, "ARTWORK", "GameFontHighlightHuge")
    title:SetPoint("TOPLEFT", 16, -16)
    title:SetText("WombatUI")
    local former = panel:CreateFontString(nil, "ARTWORK", "GameFontDisable")
    former:SetPoint("BOTTOMLEFT", title, "BOTTOMRIGHT", 8, 2)
    former:SetText(L["(formerly WombatLog)"])
    self.profileText = panel:CreateFontString(nil, "ARTWORK", "GameFontNormal")
    self.profileText:SetPoint("BOTTOMLEFT", former, "BOTTOMRIGHT", 14, 0)

    self.tabs = {}
    local y, i = -50, 0
    for _, def in ipairs(TABS) do
        if def.group then
            -- a small heading over the tabs that belong together
            y = y - 6
            local h = side.child:CreateFontString(nil, "ARTWORK", "GameFontNormalSmall")
            h:SetPoint("TOPLEFT", side.child, "TOPLEFT", 8, y + 50 - 2)
            h:SetText(L[def.group])
            h:SetTextColor(0.8, 0.68, 0.3)
            y = y - 16
        else
            i = i + 1
            local tabIndex = i
            local tab = TabButton(side.child, def[1])
            tab.name = def[1]
            tab:SetSize(SIDEBAR_W, 20)
            tab.sideY = y + 50
            tab:SetPoint("TOPLEFT", side.child, "TOPLEFT", 4, tab.sideY)
            y = y - 22
            if type(def[2]) == "function" then
                tab.page = NewPage(panel)
                -- the overview only repeats the features: not searched
                if def[2] ~= BuildOverview then
                    indexing = { tab = tabIndex, where = L[def[1]], page = tab.page }
                    index(nil, def[1])
                end
                def[2](tab.page)
            else
                tab.sub = 1
                tab.subs = {}
                tab.bar = CreateFrame("Frame", nil, panel)
                tab.bar:SetPoint("TOPLEFT", panel, "TOPLEFT", SIDEBAR_W + 26, SUBTAB_TOP)
                -- the sub-tabs wrap to a second row when they don't fit, the pages
                -- start under the last one
                local x, row = 0, 0
                for j, sub in ipairs(def[2]) do
                    local s = TabButton(tab.bar, sub[1], "bottom")
                    local w = math.ceil(s.text:GetStringWidth()) + 22
                    if x > 0 and x + w > PAGE_WIDTH then x, row = 0, row + 1 end
                    s:SetSize(w, 24)
                    s:SetPoint("TOPLEFT", x, -row * SUBTAB_ROW)
                    x = x + w + 3
                    tab.subs[j] = s
                end
                tab.bar:SetSize(PAGE_WIDTH, 24 + row * SUBTAB_ROW)
                for j, sub in ipairs(def[2]) do
                    local s = tab.subs[j]
                    s.page = NewPage(panel, SUBPAGE_TOP - row * SUBTAB_ROW)
                    if j == 1 then
                        -- the feature's own name finds its first page
                        indexing = { tab = tabIndex, sub = 1, where = L[def[1]], page = s.page }
                        index(nil, def[1])
                    end
                    indexing = { tab = tabIndex, sub = j, where = L[def[1]] .. " » " .. L[sub[1]], page = s.page }
                    sub[2](s.page)
                    s:SetScript("OnClick", function() Config:SelectTab(tabIndex, j) end)
                end
            end
            indexing = nil
            tab:SetScript("OnClick", function() Config:SelectTab(tabIndex) end)
            self.tabs[tabIndex] = tab
        end
    end
    side.child:SetHeight(-(y + 50) + 8)
    CreateSearch(panel)
    self:SelectTab(1)

    panel:SetScript("OnShow", function()
        Config:RefreshAll()
        ns.Display:SetPreview(true)
        ns.Resources:SetPreview(true)
    end)
    panel:SetScript("OnHide", function()
        ns.Display:SetPreview(false)
        ns.Resources:SetPreview(false)
        if ns.Resources.unlocked then ns.Resources:SetLocked(true) end
        if not ns.locked then ns.Display:SetLocked(true) end
        if ns.Alerts.crit.unlocked then ns.Alerts.crit:SetLocked(true) end
        if ns.Alerts.proc.unlocked then ns.Alerts.proc:SetLocked(true) end
        if ns.Reminders.unlocked then ns.Reminders:SetLocked(true) end
        if ns.KillAlert.unlocked then ns.KillAlert:SetLocked(true) end
        if ns.XPTracker.unlocked then ns.XPTracker:SetLocked(true) end
        if ns.QuestProgress.unlocked then ns.QuestProgress:SetLocked(true) end
        if ns.Report.unlocked then ns.Report:SetLocked(true) end
        if ns.FlightTimer.unlocked then ns.FlightTimer:SetLocked(true) end
        if ns.Tooltips.unlocked then ns.Tooltips:SetLocked(true) end
        ns.UnitFrames:EndPreview()
        if Config.results then Config.results:Hide() end
    end)

    RegisterInGameSettings()
end

function Config:Open()
    if not self.panel then return end
    self.panel:SetShown(not self.panel:IsShown())
end
