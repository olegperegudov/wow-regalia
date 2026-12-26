-- Regalia/Options.lua — settings, the game's own window parts (as Hearth and Courier): the two button names, scale,
-- how many sets the list shows, moving the bar (the button unlocks it, the same button or closing the window locks
-- it; "Under the map" puts it back), and three columns: the character's sets | spec 1 | spec 2. Drag a set into a spec;
-- order matters, as in Buff Bot: the top one goes on when switching to that spec. Drag up or down inside a column to
-- reorder, drag back to the left or right-click to take it out. Right-click on the left adds to the active spec.
-- Changes apply at once. Right-click on the bar or /regalia opens it.
local ADDON, NS = ...

local W, COL_L, COL_R, ROW_H, ICON = 526, 168, 155, 30, 26
local TOP = -150
local GOOD = { 0.19, 0.64, 0.23 }
local GOLD_EDGE = { 0.85, 0.69, 0.29 }

local win, cols, carry = nil, {}, nil -- carry: { name, from = column index or nil, idx }

local function Font(parent, template)
    return parent:CreateFontString(nil, "OVERLAY", template or "GameFontHighlight")
end

local function Fill(parent, layer, color)
    local t = parent:CreateTexture(nil, layer)
    t:SetColorTexture(unpack(color))
    return t
end

local Refresh

local function NameBox(parent, x, i)
    local label = Font(parent, "GameFontNormalSmall")
    label:SetPoint("TOPLEFT", x, -40)
    label:SetText("Spec " .. i)
    local e = CreateFrame("EditBox", nil, parent, "InputBoxTemplate")
    e:SetSize(150, 22)
    e:SetPoint("LEFT", label, "RIGHT", 12, 0)
    e:SetAutoFocus(false)
    e:SetMaxLetters(24)
    e:SetScript("OnEnterPressed", e.ClearFocus)
    e:SetScript("OnEscapePressed", e.ClearFocus)
    e:SetScript("OnTextChanged", function(self, user)
        if not user then return end
        NS.DB().names[i] = self:GetText()
        NS.Render()
        Refresh()
    end)
    return e
end

-- a slider like Hearth's (after Panorama's): the value follows while held, the change lands on release
local function Slider(parent, y, text, min, max, step, show, apply)
    local label = Font(parent, "GameFontNormalSmall")
    label:SetPoint("TOPLEFT", 14, y)
    label:SetText(text)
    local s = CreateFrame("Slider", nil, parent)
    s:SetOrientation("HORIZONTAL")
    s:SetSize(180, 16)
    s:SetPoint("LEFT", label, "LEFT", 150, 0)
    s:SetMinMaxValues(min, max)
    s:SetValueStep(step)
    s:SetObeyStepOnDrag(true)
    s:SetThumbTexture("Interface\\Buttons\\UI-SliderBar-Button-Horizontal")
    s:GetThumbTexture():SetSize(32, 32)
    local track = Fill(s, "BACKGROUND", { 0, 0, 0, 0.6 })
    track:SetPoint("LEFT")
    track:SetPoint("RIGHT")
    track:SetHeight(6)
    local value = Font(parent)
    value:SetPoint("LEFT", s, "RIGHT", 12, 0)
    local held = false
    s:SetScript("OnMouseDown", function() held = true end)
    s:SetScript("OnMouseUp", function(self) held = false; apply(self:GetValue()) end)
    s:SetScript("OnValueChanged", function(self, v)
        value:SetText(show(v))
        if not held then apply(v) end
    end)
    return s
end

local ghost = CreateFrame("Frame", nil, UIParent)
ghost:SetSize(ICON, ICON)
ghost:SetFrameStrata("TOOLTIP")
ghost.tex = ghost:CreateTexture(nil, "OVERLAY")
ghost.tex:SetAllPoints()
ghost:Hide()
ghost:SetScript("OnUpdate", function(self)
    local x, y = GetCursorPosition()
    local s = UIParent:GetEffectiveScale()
    self:ClearAllPoints()
    self:SetPoint("CENTER", UIParent, "BOTTOMLEFT", x / s, y / s)
end)

-- Released over a spec column: insert before the row under the cursor (or at the end), once per column.
-- Released over the left column: taken out of the spec it came from.
local function Drop()
    local specs = NS.DB().specs
    local from = carry.from and specs[carry.from]
    for c = 2, 3 do
        local col = cols[c]
        if col:IsMouseOver() then
            local list = specs[c - 1]
            local at = #list + 1
            for k, row in ipairs(col.rows) do
                if row:IsShown() and row:IsMouseOver() then at = k end
            end
            if from then
                table.remove(from, carry.idx)
                if from == list and carry.idx < at then at = at - 1 end
            end
            for k, name in ipairs(list) do
                if name == carry.name then
                    table.remove(list, k)
                    if k < at then at = at - 1 end
                    break
                end
            end
            table.insert(list, math.min(at, #list + 1), carry.name)
            return
        end
    end
    if from and cols[1]:IsMouseOver() then table.remove(from, carry.idx) end
end

local function Row(col, k)
    local r = CreateFrame("Button", nil, col)
    r:SetSize(col.w - 12, ROW_H - 2)
    r:SetPoint("TOPLEFT", 6, -26 - (k - 1) * ROW_H)
    r.bg = Fill(r, "BACKGROUND", { 0.12, 0.105, 0.086, 1 })
    r.bg:SetAllPoints()
    r.rule = Fill(r, "BORDER", GOLD_EDGE) -- the gold rule on list rows (green on the one that goes on first)
    r.rule:SetPoint("TOPLEFT")
    r.rule:SetPoint("BOTTOMLEFT")
    r.rule:SetWidth(2)
    r.icon = r:CreateTexture(nil, "ARTWORK")
    r.icon:SetSize(ICON - 2, ICON - 2)
    r.icon:SetPoint("LEFT", 6, 0)
    r.name = Font(r)
    r.name:SetPoint("LEFT", r.icon, "RIGHT", 6, 0)
    r.name:SetPoint("RIGHT", -4, 0)
    r.name:SetJustifyH("LEFT")
    r.name:SetWordWrap(false)
    r.note = Font(r, "GameFontNormalSmall")
    r.note:SetPoint("BOTTOMRIGHT", -4, 2)
    r.note:SetTextColor(0.5, 0.85, 0.54)
    r:SetHighlightTexture("Interface\\Buttons\\UI-Listbox-Highlight2", "ADD")
    r:RegisterForDrag("LeftButton")
    r:RegisterForClicks("RightButtonUp")
    r:SetScript("OnDragStart", function(self)
        carry = { name = self.set, from = col.spec, idx = self.idx }
        ghost.tex:SetTexture(self.icon:GetTexture())
        ghost:Show()
    end)
    r:SetScript("OnDragStop", function()
        ghost:Hide()
        if carry then Drop() end
        carry = nil
        NS.Render()
        Refresh()
    end)
    r:SetScript("OnClick", function(self)
        local specs = NS.DB().specs
        if col.spec then
            table.remove(specs[col.spec], self.idx)
        elseif not tContains(specs[NS.Active()], self.set) then
            table.insert(specs[NS.Active()], self.set)
        end
        NS.Render()
        Refresh()
    end)
    col.rows[k] = r
    return r
end

local function Column(x, w, spec)
    local col = CreateFrame("Frame", nil, win, "BackdropTemplate")
    col:SetWidth(w)
    col.w = w
    col:SetPoint("TOPLEFT", x, TOP)
    col:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8x8", edgeFile = "Interface\\Buttons\\WHITE8x8", edgeSize = 1 })
    col:SetBackdropColor(0.047, 0.04, 0.031, 0.95)
    col:SetBackdropBorderColor(0.17, 0.15, 0.12, 1)
    col.head = Font(col, "GameFontNormal")
    col.head:SetPoint("TOPLEFT", 8, -6)
    col.head:SetPoint("RIGHT", -50, 0)
    col.head:SetJustifyH("LEFT")
    col.head:SetWordWrap(false)
    col.sub = Font(col, "GameFontDisableSmall")
    col.sub:SetPoint("TOPRIGHT", -8, -8)
    col.empty = Font(col, "GameFontDisableSmall")
    col.empty:SetPoint("TOP", 0, -34)
    col.empty:SetText("drag sets here")
    col.spec, col.rows = spec, {}
    return col
end

Refresh = function()
    if not (win and win:IsShown()) then return end
    local db, all = NS.DB(), NS.Sets()
    win.move:SetText(NS.Moving() and "Lock the bar" or "Move the bar")
    win.home:SetShown(db.at ~= nil)
    local icons = {}
    for _, s in ipairs(all) do icons[s.name] = s.icon end
    local lists = { {}, NS.SpecSets(1), NS.SpecSets(2) }
    for _, s in ipairs(all) do table.insert(lists[1], s) end
    local most = 0
    for c, col in ipairs(cols) do
        local list = lists[c]
        for k, s in ipairs(list) do
            local r = col.rows[k] or Row(col, k)
            r.set, r.idx = s.name, k
            if col.spec then -- deleted sets are skipped in the column: the index is the one in the saved list
                for i, name in ipairs(db.specs[col.spec]) do if name == s.name then r.idx = i end end
            end
            r.icon:SetTexture(icons[s.name])
            r.name:SetText(s.name)
            local first = col.spec and k == 1
            r.rule:SetColorTexture(unpack(first and GOOD or GOLD_EDGE))
            r.note:SetText(first and "on switch" or "")
            r:Show()
        end
        for k = #list + 1, #col.rows do col.rows[k]:Hide() end
        col.empty:SetShown(col.spec and #list == 0 or false)
        most = math.max(most, #list)
    end
    cols[1].head:SetText("Your sets")
    cols[1].sub:SetText(#all)
    for i = 1, 2 do
        cols[i + 1].head:SetText(db.names[i])
        cols[i + 1].sub:SetText("spec " .. i)
    end
    local h = 32 + math.max(3, most + 1) * ROW_H
    for _, col in ipairs(cols) do col:SetHeight(h) end
    win:SetHeight(-TOP + h + 40)
end
NS.RefreshOptions = Refresh

local function Button(parent, y, text, onClick)
    local b = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
    b:SetSize(110, 22)
    b:SetPoint("TOPRIGHT", -14, y)
    b:SetText(text)
    b:SetScript("OnClick", function() onClick(); Refresh() end)
    return b
end

local function Build()
    local db = NS.DB()
    win = CreateFrame("Frame", "RegaliaOptions", UIParent, "BasicFrameTemplate")
    win:SetSize(W, 400)
    win:SetPoint("CENTER")
    win:SetFrameStrata("DIALOG")
    win:SetMovable(true)
    win:EnableMouse(true)
    win:RegisterForDrag("LeftButton")
    win:SetScript("OnDragStart", win.StartMoving)
    win:SetScript("OnDragStop", win.StopMovingOrSizing)
    win:SetScript("OnShow", function() Refresh() end)
    win:Hide() -- a new frame is shown: the first toggle would close it straight away
    win.TitleText:SetText("Regalia")
    tinsert(UISpecialFrames, "RegaliaOptions") -- Esc closes it
    win.name1 = NameBox(win, 14, 1)
    win.name2 = NameBox(win, 262, 2)
    win.scale = Slider(win, -78, "Scale", 0.8, 2, 0.1, function(v) return math.floor(v * 100 + 0.5) .. "%" end,
        function(v) db.scale = v; NS.Render() end)
    win.maxList = Slider(win, -104, "Sets in the list", 1, 10, 1, function(v) return tostring(math.floor(v + 0.5)) end,
        function(v) db.maxList = math.floor(v + 0.5); NS.Render() end)
    win.move = Button(win, -73, "Move the bar", function() NS.SetMoving(not NS.Moving()) end)
    win.home = Button(win, -99, "Under the map", NS.Home)
    win:SetScript("OnHide", function() NS.SetMoving(false) end)
    local head = Font(win, "GameFontNormal")
    head:SetPoint("TOPLEFT", 14, -128)
    head:SetText("Gear sets")
    local hint = Font(win, "GameFontDisableSmall")
    hint:SetPoint("TOPRIGHT", -14, -130)
    hint:SetText("Drag a set into a spec. Top goes on first. Right-click removes.")
    cols[1] = Column(14, COL_L, false) -- false, not nil: no spec
    cols[2] = Column(14 + COL_L + 10, COL_R, 1)
    cols[3] = Column(14 + COL_L + 10 + COL_R + 10, COL_R, 2)
end

function NS.ToggleOptions()
    if not win then Build() end
    if win:IsShown() then win:Hide() return end
    local db = NS.DB()
    win.name1:SetText(db.names[1])
    win.name2:SetText(db.names[2])
    win.scale:SetValue(db.scale)
    win.maxList:SetValue(db.maxList)
    win:Show()
end

-- the minimap button opens these settings. LibDBIcon when some addon brought it (DeckTweaks, GrindMeter do),
-- so EnhanceQoL's button bin collects it with the others. Donor: Courier/Bot.lua Minimap().
local function MinimapButton()
    local ldb = LibStub and LibStub("LibDataBroker-1.1", true)
    local icon = LibStub and LibStub("LibDBIcon-1.0", true)
    if not (ldb and icon) then return end
    local db = NS.DB()
    db.minimap = db.minimap or {}
    local obj = ldb:NewDataObject("Regalia", {
        type = "launcher", icon = "Interface\\Icons\\INV_Chest_Plate04", label = "Regalia",
        OnClick = function() NS.ToggleOptions() end,
        OnTooltipShow = function(tip) tip:AddLine("Regalia"); tip:AddLine("Click: settings", 1, 1, 1) end,
    })
    icon:Register("Regalia", obj, db.minimap)
end

local watch = CreateFrame("Frame")
watch:RegisterEvent("EQUIPMENT_SETS_CHANGED")
watch:RegisterEvent("PLAYER_LOGIN")
watch:SetScript("OnEvent", function(_, event)
    if event == "PLAYER_LOGIN" then return MinimapButton() end
    Refresh()
end)

SLASH_REGALIA1 = "/regalia"
SlashCmdList.REGALIA = NS.ToggleOptions
