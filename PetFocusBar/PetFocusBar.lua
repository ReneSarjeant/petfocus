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

local function UpdateBar()
    if not UnitExists("pet") then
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
events:RegisterUnitEvent("UNIT_PET", "player")
events:RegisterUnitEvent("UNIT_POWER_UPDATE", "pet")
events:RegisterUnitEvent("UNIT_MAXPOWER", "pet")
events:SetScript("OnEvent", function(self, event)
    if event == "PLAYER_ENTERING_WORLD" then
        local position = PetFocusBarPosition or { x = 0, y = -160 }
        anchor:SetPoint("CENTER", UIParent, "CENTER", position.x, position.y)
        self:UnregisterEvent(event)
    end
    UpdateBar()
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

    -- Claw costs 25, Bite costs 35. With 2/2 Bestial Discipline,
    -- estimate 6 focus/sec; leave a quarter-second safety buffer.
    -- At readiness or during the final GCD, require the full 60 focus.
    -- Otherwise credit estimated regeneration before Bite becomes ready.
    local required = left <= 1.5 and 60 or math.max(25, math.ceil(60 - 6 * math.max(0, left - 0.25)))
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
local threatBar = CreateFrame("StatusBar", nil, anchor)
threatBar:SetSize(210, 20)
threatBar:SetPoint("TOP", biteBar, "BOTTOM", 0, -3)
threatBar:SetStatusBarTexture("Interface\\TargetingFrame\\UI-StatusBar")
threatBar:SetMinMaxValues(0, 100)
local threatBackground = threatBar:CreateTexture(nil, "BACKGROUND")
threatBackground:SetAllPoints()
threatBackground:SetColorTexture(0.08, 0.08, 0.08, 0.9)
local threatLabel = threatBar:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
threatLabel:SetPoint("CENTER")

local SAFE = {0.12, 0.72, 0.25}
local NEAR = {1, 0.82, 0.15}
local AGGRO = {0.85, 0.12, 0.12}
local UNKNOWN = {0.55, 0.55, 0.55}
local WARNING_PERCENT = 80

local function Readable(value)
    if type(issecretvalue) == "function" and issecretvalue(value) then return nil end
    return value
end

local function SameUnit(first, second)
    if type(UnitIsUnit) ~= "function" then return false end
    local ok, same = pcall(UnitIsUnit, first, second)
    return ok and Readable(same) == true
end

local function ReadPetThreat(enemy)
    local percent
    local highThreat, hasStatus
    if type(UnitDetailedThreatSituation) == "function" then
        local ok, tanking, status, scaledPercent = pcall(UnitDetailedThreatSituation, "pet", enemy)
        if ok then
            status = Readable(status)
            if Readable(tanking) == true or status == 2 or status == 3 then
                return AGGRO, 100, "Pet Threat  |  AGGRO"
            end
            highThreat = status == 1
            hasStatus = status == 0
            percent = Readable(scaledPercent)
        end
    end

    -- The client can expose the threat state while restricting exact values.
    if type(UnitThreatSituation) == "function" then
        local ok, status = pcall(UnitThreatSituation, "pet", enemy)
        if ok then
            status = Readable(status)
            if status == 2 or status == 3 then return AGGRO, 100, "Pet Threat  |  AGGRO" end
            highThreat = highThreat or status == 1
            hasStatus = hasStatus or status == 0
        end
    end

    if type(percent) == "number" then
        local color = (highThreat or percent >= WARNING_PERCENT) and NEAR or SAFE
        return color, math.max(0, math.min(100, percent)), ("Pet Threat  |  %.0f%%"):format(percent)
    end
    if highThreat then return NEAR, 100, "Pet Threat  |  High" end

    if hasStatus then return UNKNOWN, 0, "Pet Threat  |  No aggro" end
end

local nameplateUnits = {}
for index = 1, 40 do
    nameplateUnits[index] = "nameplate" .. index
end

local function GetPetThreat()
    local enemy = "pettarget"
    local targetingToken = "pettargettarget"
    if Readable(UnitCanAttack("player", "target"))
        and (SameUnit("target", enemy) or not Readable(UnitCanAttack("player", enemy))) then
        enemy, targetingToken = "target", "targettarget"
    end
    if not Readable(UnitCanAttack("player", enemy)) then
        return UNKNOWN, 0, "Pet Threat  |  No hostile target"
    end

    local color, value, label = ReadPetThreat(enemy)
    if color and color ~= UNKNOWN then return color, value, label end

    -- Threat readability can depend on the unit token used for the same enemy.
    for _, plate in ipairs(nameplateUnits) do
        if SameUnit(plate, enemy) then
            local plateColor, plateValue, plateLabel = ReadPetThreat(plate)
            if plateColor and (plateColor ~= UNKNOWN or not color) then
                return plateColor, plateValue, plateLabel
            end
            break
        end
    end

    if color then return color, value, label end
    -- Target-of-target is an observation, separate from confirmed threat.
    if SameUnit(targetingToken, "pet") then
        return AGGRO, 100, "Pet Threat  |  Targeting pet"
    end
    return UNKNOWN, 0, "Pet Threat  |  Unavailable"
end

local function UpdateThreatBar()
    local ok, color, value, text = pcall(GetPetThreat)
    if not ok then
        color, value, text = UNKNOWN, 0, "Pet Threat  |  Unavailable"
    end
    threatBar:SetStatusBarColor(unpack(color))
    threatBar:SetValue(value)
    threatLabel:SetText(text)
end

UpdateThreatBar()

local ticker = CreateFrame("Frame", nil, anchor)
local elapsed = 0
ticker:SetScript("OnUpdate", function(_, dt)
    elapsed = elapsed + dt
    if elapsed >= 0.1 then
        elapsed = 0
        pcall(UpdateWarning)
        UpdateThreatBar()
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
    if msg == "test" then expires = GetTime() + 10
    elseif msg == "debug" then debugMode = not debugMode; print("PetFocusBar debug:", debugMode)
    else print("PetFocusBar: /pfb test or /pfb debug") end
end
