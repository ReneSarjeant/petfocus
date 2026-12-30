local anchor = CreateFrame("Frame", nil, UIParent)
anchor:SetSize(210, 20)
anchor:SetFrameStrata("MEDIUM")
anchor:SetMovable(true)
anchor:SetClampedToScreen(true)
anchor:EnableMouse(true)
anchor:RegisterForDrag("LeftButton")
anchor:Hide()

local bar = CreateFrame("StatusBar", nil, anchor)
bar:SetAllPoints()
bar:SetStatusBarTexture("Interface\\TargetingFrame\\UI-StatusBar")
bar:SetStatusBarColor(1, 0.53, 0.25)

local background = bar:CreateTexture(nil, "BACKGROUND")
background:SetAllPoints()
background:SetColorTexture(0.08, 0.08, 0.08, 0.9)

local label = bar:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
label:SetPoint("CENTER")

local function SavePosition(self)
    self:StopMovingOrSizing()
    local x, y = self:GetCenter()
    local centerX, centerY = UIParent:GetCenter()
    PetFocusBarPosition = { x = x - centerX, y = y - centerY }
end

anchor:SetScript("OnDragStart", function(self)
    if IsShiftKeyDown() then
        self:StartMoving()
    end
end)
anchor:SetScript("OnDragStop", SavePosition)
anchor:SetScript("OnHide", function(self)
    self:StopMovingOrSizing()
end)

-- Track Blizzard's combat transition events explicitly; combat lockdown
-- can begin just after PLAYER_REGEN_DISABLED is delivered.
local inCombat = InCombatLockdown() and true or false

local function UpdateBar()
    if not UnitExists("pet") or (not inCombat and not PetFocusBarAlways) then
        anchor:Hide()
        return
    end

    local focus = UnitPower("pet", Enum.PowerType.Focus)
    local maxFocus = UnitPowerMax("pet", Enum.PowerType.Focus)
    bar:SetMinMaxValues(0, maxFocus)
    bar:SetValue(focus)
    label:SetFormattedText("Pet Focus  %d / %d", focus, maxFocus)
    anchor:Show()
end

local events = CreateFrame("Frame")
events:RegisterEvent("PLAYER_ENTERING_WORLD")
events:RegisterEvent("PLAYER_REGEN_DISABLED")
events:RegisterEvent("PLAYER_REGEN_ENABLED")
events:RegisterUnitEvent("UNIT_PET", "player")
events:RegisterUnitEvent("UNIT_POWER_UPDATE", "pet")
events:RegisterUnitEvent("UNIT_MAXPOWER", "pet")
events:SetScript("OnEvent", function(self, event)
    if event == "PLAYER_ENTERING_WORLD" then
        inCombat = InCombatLockdown() and true or false
        if not anchor:GetPoint() then
            local position = PetFocusBarPosition or { x = 0, y = -160 }
            anchor:SetPoint("CENTER", UIParent, "CENTER", position.x, position.y)
        end
    elseif event == "PLAYER_REGEN_DISABLED" then
        inCombat = true
    elseif event == "PLAYER_REGEN_ENABLED" then
        inCombat = false
    end
    UpdateBar()
end)

-- Detect the active rank outside the per-frame Focus update.
local rank, source, regen = nil, "Waiting for talents", 5
local function valid(n) return n == 0 or n == 1 or n == 2 end
local function detect()
    local id = C_ClassTalents.GetActiveConfigID()
    if not id then return end
    local config = C_Traits.GetConfigInfo(id)
    local spellName = C_Spell and C_Spell.GetSpellName and C_Spell.GetSpellName(19590)
    for _,tree in ipairs(config.treeIDs) do
        for _,nodeID in ipairs(C_Traits.GetTreeNodes(tree)) do
            local node = C_Traits.GetNodeInfo(id, nodeID)
            for _,entryID in ipairs(node and node.entryIDs or {}) do
                local info = C_Traits.GetEntryInfo(id, entryID)
                local def = info and info.definitionID and C_Traits.GetDefinitionInfo(info.definitionID)
                local spell = def and def.spellID
                if spell and (spell == 19589 or spell == 19590 or
                    (spellName and C_Spell.GetSpellName(spell) == spellName)) then
                    local active = node.activeEntry
                    if active and active.entryID ~= entryID then return 0 end
                    if active and valid(active.rank) then return active.rank end
                    if valid(node.currentRank) then return node.currentRank end
                    if valid(node.ranksPurchased) then return node.ranksPurchased end
                end
            end
        end
    end
end
local function status()
    return ("Bestial Discipline  %s  (%s)   |   %.1f Focus/sec estimated"):format(
        rank and rank.."/2" or "unknown", source, regen)
end
local function tooltip(self)
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:SetText("Pet Focus Bar")
    GameTooltip:AddLine(status(), 1, 1, 1)
    GameTooltip:AddLine("Shift + left drag to move", .8, .8, .8)
    GameTooltip:AddLine("/pfb bd auto, 0, 1 or 2", .8, .8, .8)
    GameTooltip:AddLine("/pfb combat or /pfb always", .8, .8, .8)
    GameTooltip:Show()
end
anchor:SetScript("OnEnter", tooltip)
anchor:SetScript("OnLeave", function(self)
    if GameTooltip:IsOwned(self) then GameTooltip:Hide() end
end)
local function refresh()
    if valid(PetFocusBarBD) then
        rank, source = PetFocusBarBD, "Manual"
    else
        local ok, value = pcall(detect)
        rank = ok and valid(value) and value or nil
        source = rank and "Automatic" or "Fallback"
    end
    regen = 5 + (rank or 0) * 0.5
    if GameTooltip:IsOwned(anchor) then tooltip(anchor) end
end
local talents = CreateFrame("Frame")
local pending
local function schedule()
    if pending then return end
    pending = true
    C_Timer.After(0.5, function()
        pending = false
        refresh()
        if not rank then C_Timer.After(3, refresh) end
    end)
end
for _,event in ipairs({"PLAYER_ENTERING_WORLD", "PLAYER_TALENT_UPDATE",
    "ACTIVE_TALENT_GROUP_CHANGED", "PLAYER_SPECIALIZATION_CHANGED",
    "TRAIT_CONFIG_UPDATED", "TRAIT_CONFIG_LIST_UPDATED", "PLAYER_REGEN_ENABLED"}) do
    pcall(talents.RegisterEvent, talents, event)
end
talents:SetScript("OnEvent", function(_, event, unit)
    if event == "PLAYER_SPECIALIZATION_CHANGED" and unit and unit ~= "player" then return end
    schedule()
end)

-- Independent Bite timer. The original focus bar above is unchanged.
local biteBar = CreateFrame("StatusBar", nil, anchor)
biteBar:SetSize(210, 20)
biteBar:SetPoint("TOP", bar, "BOTTOM", 0, -3)
biteBar:SetStatusBarTexture("Interface\\TargetingFrame\\UI-StatusBar")
biteBar:SetMinMaxValues(0, 10)
local bg = biteBar:CreateTexture(nil, "BACKGROUND")
bg:SetAllPoints()
bg:SetColorTexture(0.08, 0.08, 0.08, 0.9)
local warning = biteBar:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
warning:SetPoint("CENTER")
local expires, lastStart, debugMode = 0, nil, false
local biteIDs = {[17253]=true,[17255]=true,[17256]=true,[17257]=true,[17258]=true,[17259]=true,[17260]=true,[17261]=true,[27050]=true,[3107]=true}
local function IsBite(id, name)
    if type(issecretvalue) == "function" and (issecretvalue(id) or issecretvalue(name)) then return false end
    return biteIDs[id] or (type(name) == "string" and (name == "Bite" or name:match("^Bite%s*%(")))
end
local function StartBite()
    if GetTime() - (expires - 10) > 0.5 then expires = GetTime() + 10 end
end
local function PollCooldown()
    for i = 1, (NUM_PET_ACTION_SLOTS or 10) do
        local name = GetPetActionInfo(i)
        if IsBite(nil, name) then
            local start, duration = GetPetActionCooldown(i)
            if start and duration and duration > 2 and start > 0 and start ~= lastStart then
                lastStart = start
                expires = math.max(expires, start + duration)
            end
            return
        end
    end
end
-- Focus is restricted in combat in Forever. Let the native API evaluate
-- the threshold and pass the resulting color straight to the texture.
local GREEN = CreateColor(0.12, 0.72, 0.25, 1)
local RED = CreateColor(0.85, 0.12, 0.12, 1)
local curve, previousThreshold
local function UpdateWarning()
    pcall(PollCooldown)
    local left = math.max(0, math.min(10, expires - GetTime()))
    biteBar:SetValue(left > 0 and left or 10)
    warning:SetFormattedText(left > 0 and "Bite %.1f | Claw" or "Bite %.1f | READY", left)

    -- Claw costs 25, Bite costs 35. Use the selected regeneration rate and leave a quarter-second safety buffer.
    -- At readiness or during the final GCD, require the full 60 focus.
    -- Otherwise credit estimated regeneration before Bite becomes ready.
    local required = left <= 1.5 and 60 or math.max(25, math.ceil(60 - regen * math.max(0, left - 0.25)))
    -- Prefer directly readable focus out of combat; use native curves in combat.
    local readable = pcall(function()
        local focus = UnitPower("pet", Enum.PowerType.Focus)
        if focus >= required then
            biteBar:SetStatusBarColor(0.12, 0.72, 0.25)
        else
            biteBar:SetStatusBarColor(0.85, 0.12, 0.12)
        end
    end)
    if readable then return end
    biteBar:SetStatusBarColor(0.85, 0.12, 0.12)
    local success = pcall(function()
        if not curve then
            curve = C_CurveUtil.CreateColorCurve()
            curve:SetType(Enum.LuaCurveType.Step)
        end
        if previousThreshold ~= required then
            curve:ClearPoints()
            curve:AddPoint(0, RED)
            curve:AddPoint(required / 100, GREEN)
            curve:AddPoint(1, GREEN)
            previousThreshold = required
        end
        local color = UnitPowerPercent("pet", Enum.PowerType.Focus, false, curve)
        biteBar:SetStatusBarColor(color:GetRGBA())
    end)
    if not success then
        -- Older clients may expose plain focus without the curve API.
        pcall(function()
            local focus = UnitPower("pet", Enum.PowerType.Focus)
            if focus >= required then
                biteBar:SetStatusBarColor(0.12, 0.72, 0.25)
            end
        end)
    end
end
local ticker = CreateFrame("Frame", nil, anchor)
local elapsed = 0
ticker:SetScript("OnUpdate", function(_, dt)
    elapsed = elapsed + dt
    if elapsed >= 0.1 then
        elapsed = 0
        pcall(UpdateWarning)
    end
end)
local castEvents = CreateFrame("Frame")
pcall(castEvents.RegisterUnitEvent, castEvents, "UNIT_SPELLCAST_SUCCEEDED", "pet")
-- Forever restricts combat-log event registration; use pet spellcast and cooldown polling.
castEvents:SetScript("OnEvent", function(_, event, ...)
    local unit, _, id = ...
    pcall(function()
        if event == "UNIT_SPELLCAST_SUCCEEDED" then
            if unit == "pet" then
                if debugMode then print("PetFocusBar pet cast:", id) end
                if IsBite(id) then StartBite() end
            end
        end
    end)
end)
SLASH_PETFOCUSBAR1 = "/pfb"
SlashCmdList.PETFOCUSBAR = function(msg)
    msg = msg:lower():match("^%s*(.-)%s*$")
    local choice = msg:match("^bd%s+(%w+)$")
    if msg == "combat" then
        PetFocusBarAlways = nil
        UpdateBar()
        print("PetFocusBar: combat-only visibility")
    elseif msg == "always" then
        PetFocusBarAlways = true
        UpdateBar()
        print("PetFocusBar: always visible with a summoned pet")
    elseif msg == "bd" or choice then
        if choice == "auto" then PetFocusBarBD = nil
        elseif choice == "on" then PetFocusBarBD = 2
        elseif choice == "off" then PetFocusBarBD = 0
        elseif choice and valid(tonumber(choice)) then PetFocusBarBD = tonumber(choice)
        elseif choice then print("/pfb bd auto, off, on, 0, 1 or 2") return end
        refresh()
        print("PetFocusBar: "..status())
    elseif msg == "test" then
        expires = GetTime() + 10
        if not anchor:IsShown() then
            print("PetFocusBar: summon your pet and use /pfb always to see the test out of combat.")
        end
    elseif msg == "debug" then debugMode = not debugMode; print("PetFocusBar debug:", debugMode)
    else print("PetFocusBar: /pfb bd [auto|0|1|2|off|on], /pfb combat, /pfb always, /pfb test, /pfb debug") end
end
