-- Regalia/Regalia.lua — the bar under the minimap, or wherever the player dragged it (settings: Move the bar):
-- [spec 1 | spec 2] as folder tabs; the active one is pressed and joined to the panel under it. The panel holds one
-- row: the active spec's chosen gear set, with a mark: green check = worn in full, yellow ! = the rest is in the bags,
-- red cross = a piece is in neither. Pressing the row drops the list of the spec's other sets (at most db.maxList,
-- in the player's order), each with its mark; a pick is equipped and takes the panel. A click anywhere else closes the
-- list. Switching spec, by these tabs or by the talent window, equips the top set of that spec's list.
-- Sets are the game's own Equipment Manager sets (C_EquipmentSet). The bar is a child of MinimapCluster, so whatever
-- hides the map hides it too, wherever it stands.
local ADDON, NS = ...

local WHITE = "Interface\\Buttons\\WHITE8x8"
local TAB_H, ROW_H, PAD, GAP = 24, 22, 5, 3
local DIP = 5 -- the active tab runs this far into the panel, over its metal edge
-- looks (mock 11.12.2026, the character window's own parts): a spec tab is GREEN when active (pressed, joined to the
-- panel like a folder tab) and GREY otherwise; a set's mark is GREEN (check), YELLOW (!) or RED (cross)
local GREEN, GREY, YELLOW, RED = { "green" }, { "grey" }, { "yellow" }, { "red" }
local MARK = {
    [GREEN] = "Interface\\RaidFrame\\ReadyCheck-Ready",
    [YELLOW] = "Interface\\GossipFrame\\AvailableQuestIcon",
    [RED] = "Interface\\RaidFrame\\ReadyCheck-NotReady",
}
local GOLD, DIM_GOLD = { 1, 0.82, 0 }, { 0.85, 0.69, 0 }
-- the game's gold metal edge (its dialog boxes), the nearest to the bronze rim of the character window (player report 11.12)
local METAL = { edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Gold-Border", edgeSize = 8 }
local EDGE_PIECES = { "BottomEdge", "BottomLeftCorner", "BottomRightCorner" }
local PRESSED = { { 0.11, 0.10, 0.08 }, { 0.08, 0.07, 0.06 } } -- bottom, top: the active tab and the panel under it
local RAISED = { { 0.11, 0.11, 0.11 }, { 0.29, 0.29, 0.29 } }

local function DB()
    RegaliaDB = RegaliaDB or {}
    local db = RegaliaDB
    db.names = db.names or { "Spec 1", "Spec 2" }
    db.specs = db.specs or { {}, {} } -- set names, top first
    db.maxList = db.maxList or 5
    db.scale = db.scale or 1
    db.chosen = db.chosen or {} -- [spec] = the set last put on in that spec
    -- db.at = { x, y }: the bar's top left corner in UIParent units, once the player moved it; nil = under the minimap
    return db
end
NS.DB = DB

local function Active()
    local c = C_SpecializationInfo
    return (c and c.GetActiveSpecGroup and c.GetActiveSpecGroup()) or (GetActiveTalentGroup and GetActiveTalentGroup()) or 1
end
NS.Active = Active

-- the character's Equipment Manager sets: { name, icon, equipped }, in the game's order
local function Sets()
    local out = {}
    for _, id in ipairs(C_EquipmentSet.GetEquipmentSetIDs() or {}) do
        local name, icon, _, equipped, _, _, _, lost = C_EquipmentSet.GetEquipmentSetInfo(id)
        if name then out[#out + 1] = { name = name, icon = icon, equipped = equipped, lost = lost or 0 } end
    end
    return out
end
NS.Sets = Sets

-- the sets of one spec that still exist, in the player's order
local function SpecSets(i)
    local byName, out = {}, {}
    for _, s in ipairs(Sets()) do byName[s.name] = s end
    for _, name in ipairs(DB().specs[i]) do
        if byName[name] then out[#out + 1] = byName[name] end
    end
    return out
end
NS.SpecSets = SpecSets

local function Equip(name)
    local id = C_EquipmentSet.GetEquipmentSetID(name)
    if id and not InCombatLockdown() then
        DB().chosen[Active()] = name
        C_EquipmentSet.UseEquipmentSet(id)
    end
end

-- a set's colour: green = worn in full; yellow = not all on, the rest is in the bags;
-- red = a piece is in neither (bank, sold, mailed): picking it cannot put it all on.
-- A set in the list is not worn by design, so it gets no yellow (bug 11.12.2026): only green or red, else no mark
local function Look(s, listed)
    if s.equipped then return GREEN end
    if s.lost > 0 then return RED end
    return not listed and YELLOW or nil
end

local pending, pendingAt -- the spec being switched to, while the game casts the switch; when it was pressed

local function Switch(i)
    if i == Active() or pending or InCombatLockdown() then return end
    pending, pendingAt = i, GetTime()
    C_SpecializationInfo.SetActiveSpecGroup(i)
end

-- ── the bar ─────────────────────────────────────────────────────────

local bar = CreateFrame("Frame", "RegaliaBar", MinimapCluster)
bar:SetHeight(TAB_H)
bar:SetMovable(true)
bar:SetDontSavePosition(true) -- the place lives in db.at, not in the game's layout cache

local dragging = false

-- under the minimap and as wide as it, or at the player's place with the same width
local function Place()
    if dragging then return end
    local at = DB().at
    bar:SetClampedToScreen(at ~= nil)
    bar:ClearAllPoints()
    if not at then
        bar:SetPoint("TOPLEFT", Minimap, "BOTTOMLEFT", 0, -GAP)
        bar:SetPoint("TOPRIGHT", Minimap, "BOTTOMRIGHT", 0, -GAP)
        return
    end
    local scale = bar:GetEffectiveScale()
    local k = UIParent:GetEffectiveScale() / scale
    bar:SetWidth(Minimap:GetWidth() * Minimap:GetEffectiveScale() / scale)
    bar:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", at.x * k, at.y * k)
end

-- a box like the game's dark buttons: black edge, a grey line inside it, a shaded face
-- a box in the game's metal edge (f made with BackdropTemplate), a shaded face inside it
local function Metal(f)
    f:SetBackdrop(METAL)
    f.face = f:CreateTexture(nil, "BACKGROUND")
    f.face:SetPoint("TOPLEFT", 2, -2)
    f.face:SetPoint("BOTTOMRIGHT", -2, 2)
    f.face:SetTexture(WHITE)
end

local function Shade(tex, look)
    tex:SetGradient("VERTICAL", CreateColor(unpack(look[1])), CreateColor(unpack(look[2])))
end

local OnClick -- below: every button of the bar shares it

local function Clicks(b)
    b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    b:SetScript("OnClick", function(self, button) OnClick(self, button) end)
end

-- the spec tabs: grey buttons like the character window's Equip / Save; the active one is pressed and runs 3 px down
-- into the panel, its face over the panel's top edge, so the two read as one folder
local specBtn = {}
for i = 1, 2 do
    local b = CreateFrame("Button", nil, bar, "BackdropTemplate")
    Metal(b)
    b.label = b:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    b.label:SetPoint("LEFT", 6, 0)
    b.label:SetPoint("RIGHT", -6, 0)
    b.label:SetWordWrap(false)
    b.progress = b:CreateTexture(nil, "OVERLAY") -- the switch cast, filling along the bottom edge
    b.progress:SetPoint("BOTTOMLEFT", 3, 3)
    b.progress:SetHeight(3)
    b.progress:SetColorTexture(unpack(GOLD))
    b:SetHighlightTexture(WHITE, "ADD")
    b:GetHighlightTexture():SetVertexColor(1, 1, 1, 0.06)
    b.role, b.spec = "spec", i
    Clicks(b)
    specBtn[i] = b
end
specBtn[1]:SetPoint("TOPLEFT", 2, 0)
specBtn[1]:SetPoint("RIGHT", bar, "CENTER", -1, 0)
specBtn[2]:SetPoint("TOPRIGHT", -2, 0)
specBtn[2]:SetPoint("LEFT", bar, "CENTER", 1, 0)

-- a gear-set row like the character window's: the icon, then a dark plate with the name and the mark at the right
local function Row(parent)
    local b = CreateFrame("Button", nil, parent)
    b:SetHeight(ROW_H)
    b.icon = b:CreateTexture(nil, "ARTWORK")
    b.icon:SetSize(ROW_H, ROW_H)
    b.icon:SetPoint("LEFT")
    b.plate = CreateFrame("Frame", nil, b)
    b.plate:SetPoint("TOPLEFT", b.icon, "TOPRIGHT", 3, -1)
    b.plate:SetPoint("BOTTOMRIGHT", 0, 1)
    b.plate.rim = b.plate:CreateTexture(nil, "BACKGROUND", nil, 0) -- the dark plate of the game's gear-set rows
    b.plate.rim:SetAllPoints()
    b.plate.rim:SetColorTexture(0.17, 0.15, 0.13, 1)
    b.plate.face = b.plate:CreateTexture(nil, "BACKGROUND", nil, 1)
    b.plate.face:SetPoint("TOPLEFT", 1, -1)
    b.plate.face:SetPoint("BOTTOMRIGHT", -1, 1)
    b.plate.face:SetColorTexture(0.06, 0.05, 0.04, 1)
    b.mark = b.plate:CreateTexture(nil, "OVERLAY")
    b.mark:SetSize(14, 14)
    b.mark:SetPoint("RIGHT", -4, 0)
    b.label = b.plate:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    b.label:SetPoint("LEFT", 7, 0)
    b.label:SetPoint("RIGHT", b.mark, "LEFT", -4, 0)
    b.label:SetJustifyH("LEFT")
    b.label:SetWordWrap(false)
    b:SetHighlightTexture(WHITE, "ADD")
    b:GetHighlightTexture():SetVertexColor(1, 1, 1, 0.06)
    b.role = "set"
    Clicks(b)
    return b
end

local function Paint(b, look)
    b.look = look
    if b.role == "spec" then
        local on = look == GREEN
        Shade(b.face, on and PRESSED or RAISED)
        b.label:SetTextColor(unpack(on and GOLD or DIM_GOLD))
        b:SetHeight(on and TAB_H + DIP or TAB_H)
        b.face:SetPoint("BOTTOMRIGHT", -2, on and 0 or 2)
        for _, k in ipairs(EDGE_PIECES) do -- open at the bottom, into the panel
            if type(b[k]) == "table" then b[k]:SetShown(not on) end
        end
        b:SetFrameLevel(bar:GetFrameLevel() + (on and 3 or 1))
    else
        b.mark:SetTexture(MARK[look])
    end
end

-- the panel under the tabs holds one row: the chosen set of the active spec
local panel = CreateFrame("Frame", nil, bar, "BackdropTemplate")
panel:SetPoint("TOPLEFT", 2, -TAB_H)
panel:SetPoint("TOPRIGHT", -2, -TAB_H)
panel:SetHeight(ROW_H + 2 * PAD)
panel:SetFrameLevel(bar:GetFrameLevel() + 2)
Metal(panel)
Shade(panel.face, PRESSED)

local top = Row(panel)
top:SetPoint("TOPLEFT", PAD, -PAD)
top:SetPoint("TOPRIGHT", -PAD, -PAD)
top.role = "top" -- no arrow: the row itself opens the list

-- the list of the spec's other sets drops under the panel, each with its mark
local list = CreateFrame("Frame", nil, bar, "BackdropTemplate")
list:SetFrameStrata("DIALOG")
Metal(list)
list.face:SetColorTexture(0.04, 0.035, 0.03, 0.95)
list:Hide()
local rows = {}

-- under the panel; a moved bar with no room below opens it upwards
local function PlaceList()
    list:ClearAllPoints()
    if DB().at and (panel:GetBottom() or math.huge) < list:GetHeight() + 2 then
        list:SetPoint("BOTTOMLEFT", bar, "TOPLEFT", 2, 2)
        list:SetPoint("BOTTOMRIGHT", bar, "TOPRIGHT", -2, 2)
    else
        list:SetPoint("TOPLEFT", panel, "BOTTOMLEFT", 0, -2)
        list:SetPoint("TOPRIGHT", panel, "BOTTOMRIGHT", 0, -2)
    end
end

local function Render()
    local db, active = DB(), Active()
    bar:SetScale(db.scale)
    Place()
    for i, b in ipairs(specBtn) do
        b.label:SetText(db.names[i])
        Paint(b, i == active and GREEN or GREY)
        b.progress:SetShown(pending == i)
    end
    local sets = SpecSets(active)
    local shown
    for _, s in ipairs(sets) do
        if s.equipped then db.chosen[active] = s.name end -- put on by the game's own window counts too
    end
    for _, s in ipairs(sets) do
        if s.name == db.chosen[active] then shown = s end
    end
    shown = shown or sets[1]
    panel:SetShown(shown ~= nil)
    if shown then
        top.icon:SetTexture(shown.icon)
        top.label:SetText(shown.name)
        Paint(top, Look(shown))
    else
        list:Hide()
    end
    local others = {} -- the set on the button is not offered again
    for _, s in ipairs(sets) do
        if s ~= shown and #others < db.maxList then others[#others + 1] = s end
    end
    local n = #others
    if n == 0 then list:Hide() end
    for k = 1, n do
        local s, b = others[k], rows[k]
        if not b then
            b = Row(list)
            b:SetPoint("TOPLEFT", PAD, -PAD - (k - 1) * (ROW_H + GAP))
            b:SetPoint("TOPRIGHT", -PAD, -PAD - (k - 1) * (ROW_H + GAP))
            rows[k] = b
        end
        b.set = s.name
        b.icon:SetTexture(s.icon)
        b.label:SetText(s.name)
        Paint(b, Look(s, true))
        b:Show()
    end
    for k = n + 1, #rows do rows[k]:Hide() end
    list:SetHeight(2 * PAD + n * ROW_H + math.max(0, n - 1) * GAP)
    bar:SetHeight(TAB_H + (shown and (ROW_H + 2 * PAD) or 0))
    PlaceList()
    bar:SetAlpha(InCombatLockdown() and 0.45 or 1) -- the game takes no spec or gear switch in combat
end
NS.Render = Render

-- moving: a sheet over the bar takes the mouse, so a drag never presses a tab or a set
local mover = CreateFrame("Frame", nil, bar)
mover:SetAllPoints()
mover:SetFrameLevel(bar:GetFrameLevel() + 20)
mover:EnableMouse(true)
mover:RegisterForDrag("LeftButton")
mover.tint = mover:CreateTexture(nil, "BACKGROUND")
mover.tint:SetAllPoints()
mover.tint:SetColorTexture(0.05, 0.3, 0.1, 0.85)
mover.label = mover:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
mover.label:SetPoint("CENTER")
mover.label:SetText("Drag me")
mover:Hide()

local function SavePlace()
    local k = bar:GetEffectiveScale() / UIParent:GetEffectiveScale()
    DB().at = { x = bar:GetLeft() * k, y = bar:GetTop() * k }
    Place()
end

local function EndDrag()
    if not dragging then return end
    bar:StopMovingOrSizing()
    dragging = false
    SavePlace()
    Render()
    NS.RefreshOptions()
end
mover:SetScript("OnDragStart", function()
    SavePlace() -- lets go of the minimap first: its width came from the two anchors there
    dragging = true
    bar:StartMoving()
end)
mover:SetScript("OnDragStop", EndDrag)
mover:SetScript("OnHide", EndDrag) -- the map hidden in the middle of a drag

function NS.Moving() return mover:IsShown() end
function NS.SetMoving(on)
    list:Hide()
    mover:SetShown(on)
end
function NS.Home()
    DB().at = nil
    Render()
end

OnClick = function(self, button)
    if button == "RightButton" then
        list:Hide()
        if NS.ToggleOptions then NS.ToggleOptions() end
    elseif self.role == "spec" then
        list:Hide()
        Switch(self.spec)
    elseif self.role == "top" then
        list:SetShown(not list:IsShown() and rows[1] ~= nil and rows[1]:IsShown())
    else
        list:Hide()
        Equip(self.set)
    end
    Render()
end

-- the switch is a cast: its bar follows the game's own cast timing
bar:SetScript("OnUpdate", function()
    if not pending then return end
    local _, _, _, startMs, endMs = UnitCastingInfo("player")
    local b = specBtn[pending]
    local w = b:GetWidth() - 2
    if startMs and endMs > startMs then
        b.progress:SetWidth(math.max(1, w * math.min(1, (GetTime() * 1000 - startMs) / (endMs - startMs))))
    elseif GetTime() - pendingAt > 1 then -- the game refused without a cast (no second spec yet)
        pending = nil
        Render()
    else
        b.progress:SetWidth(1)
    end
end)

-- ── events ──────────────────────────────────────────────────────────

local known -- the spec at login: the game also fires the change event while loading in, that must not swap gear
bar:RegisterEvent("PLAYER_ENTERING_WORLD")
bar:RegisterEvent("ACTIVE_TALENT_GROUP_CHANGED")
bar:RegisterEvent("EQUIPMENT_SETS_CHANGED")
bar:RegisterEvent("EQUIPMENT_SWAP_FINISHED")
bar:RegisterEvent("PLAYER_EQUIPMENT_CHANGED")
bar:RegisterEvent("PLAYER_REGEN_DISABLED")
bar:RegisterEvent("PLAYER_REGEN_ENABLED")
bar:RegisterEvent("GLOBAL_MOUSE_DOWN")
bar:RegisterUnitEvent("UNIT_SPELLCAST_INTERRUPTED", "player")
bar:RegisterUnitEvent("UNIT_SPELLCAST_FAILED", "player")
bar:SetScript("OnEvent", function(_, event)
    if event == "GLOBAL_MOUSE_DOWN" then -- a click outside closes the list, nothing has to be picked
        if list:IsShown() and not list:IsMouseOver() and not top:IsMouseOver() then list:Hide() end
        return
    elseif event == "PLAYER_ENTERING_WORLD" then
        known = Active()
    elseif event == "ACTIVE_TALENT_GROUP_CHANGED" then
        pending = nil
        local now = Active()
        if known and now ~= known then
            local first = SpecSets(now)[1]
            if first then Equip(first.name) end
        end
        known = now
    elseif event == "UNIT_SPELLCAST_INTERRUPTED" or event == "UNIT_SPELLCAST_FAILED" then
        pending = nil
    elseif event == "PLAYER_REGEN_DISABLED" then
        list:Hide()
    end
    Render()
end)
