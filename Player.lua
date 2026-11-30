local media = "Interface\\AddOns\\AesirUI\\Media\\"
local size = 104
local healthRed, healthGreen, healthBlue = 0.29, 0.83, 0.47

local arcRows, arcColumns = 16, 8
local arcCell = C_CurveUtil.CreateCurve()
arcCell:SetType(Enum.LuaCurveType.Step)
for percent = 0, 100 do
    arcCell:AddPoint(percent / 100, percent + 1)
end

local function CreateMeter(frame, lower)
    local arc = media .. (lower and "LowerArc" or "UpperArc")
    local track = frame:CreateTexture(nil, "BACKGROUND")
    track:SetSize(size, size / 2)
    track:SetPoint(lower and "TOP" or "BOTTOM", frame, "CENTER")
    track:SetTexture(arc)
    track:SetVertexColor(0.18, 0.19, 0.22)

    local fill = frame:CreateTexture(nil, "ARTWORK")
    fill:SetAllPoints(track)
    fill:SetTexture(arc .. "Fill")
    fill:SetSpriteSheetCell(1, arcRows, arcColumns)
    local border = frame:CreateTexture(nil, "OVERLAY")
    border:SetAllPoints(track)
    border:SetTexture(arc .. "Border")
    return fill
end

local function OpenPlayerMenu(frame)
    if UnitPopup_OpenMenu then
        UnitPopup_OpenMenu("SELF", { unit = "player", fromPlayerFrame = true })
    elseif PlayerFrameDropDown and ToggleDropDownMenu then
        ToggleDropDownMenu(1, nil, PlayerFrameDropDown, frame, 0, 0)
    end
end

local function OpenTargetMenu(frame, ...)
    if UnitExists("target") and not issecretvalue(UnitGUID("target")) then
        TargetFrame_OpenMenu(frame, ...)
    end
end

local function CreateTargetMarkerMenu(target)
    target:SetAttribute("*type2", nil)
    local menu = CreateFrame("Frame", nil, target, "SecureHandlerBaseTemplate,BackdropTemplate")
    menu:SetFrameStrata("DIALOG")
    menu:SetSize(250, 76)
    menu:SetPoint("TOP", target, "BOTTOM", 0, -4)
    menu:SetBackdrop({
        bgFile = "Interface\\Buttons\\WHITE8X8",
        edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
        edgeSize = 12,
    })
    menu:SetBackdropColor(0.10, 0.07, 0.06, 0.98)
    menu:SetBackdropBorderColor(0.77, 0.53, 0.30)
    menu:Hide()

    local heading = menu:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    heading:SetPoint("TOP", 0, -8)
    heading:SetText(RAID_TARGET_ICON or "Raid Target Icon")

    local closeMenu = [[ control:Hide() ]]
    local allowAndClose = [[ return nil, true ]]
    for index = 1, 9 do
        local marker = CreateFrame("Button", nil, menu, "SecureActionButtonTemplate")
        marker:SetSize(23, 23)
        marker:SetPoint("TOPLEFT", 10 + (index - 1) * 26, -23)
        marker:RegisterForClicks("LeftButtonUp")
        marker:SetAttribute("*type1", "raidtarget")
        marker:SetAttribute("useOnKeyDown", false)
        marker:SetAttribute("unit", "target")
        marker:SetAttribute("marker", index)
        marker:SetAttribute("action", index == 9 and "clear" or "set")
        if index < 9 then
            marker:SetNormalTexture("Interface\\TargetingFrame\\UI-RaidTargetingIcon_" .. index)
        else
            local clear = marker:CreateFontString(nil, "OVERLAY", "GameFontNormal")
            clear:SetPoint("CENTER")
            clear:SetText("X")
        end
        marker:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square")
        SecureHandlerWrapScript(marker, "OnClick", menu, allowAndClose, closeMenu)
    end

    local unitMenu = CreateFrame("Button", nil, menu, "UIPanelButtonTemplate,SecureHandlerBaseTemplate")
    unitMenu:SetSize(112, 21)
    unitMenu:SetPoint("BOTTOM", 0, 6)
    unitMenu:SetText("Unit Menu")
    unitMenu:SetScript("OnClick", function() OpenTargetMenu(target, "target") end)
    SecureHandlerWrapScript(unitMenu, "OnClick", menu, allowAndClose, closeMenu)

    SecureHandlerWrapScript(target, "OnClick", menu, [[
        if button == "RightButton" and not down then
            if control:IsShown() then control:Hide() else control:Show() end
        elseif button == "LeftButton" then
            control:Hide()
        end
    ]])
    SecureHandlerWrapScript(target, "OnHide", menu, closeMenu)
end

local auraSize = 24
local auraTimerFont = CreateFont("AesirUIAuraTimerFont")
auraTimerFont:SetFont(STANDARD_TEXT_FONT, 11, "")
auraTimerFont:SetTextColor(1, 1, 1)
auraTimerFont:SetShadowColor(0, 0, 0, 1)
auraTimerFont:SetShadowOffset(1, -1)

local minute = 60
local wholeUnits = Enum.NumericRuleFormatRounding.Down
local auraTimerFormatter = C_StringUtil.CreateNumericRuleFormatter()
auraTimerFormatter:SetBreakpoints({
    { threshold = minute, format = "%d", components = { { div = minute, step = 1, rounding = wholeUnits } } },
    { threshold = 0, format = "%d", step = 1, rounding = wholeUnits },
})

local expirationPulseSeconds = 10
local auraTimerColors = C_CurveUtil.CreateColorCurve()
auraTimerColors:SetType(Enum.LuaCurveType.Linear)
for step = 0, expirationPulseSeconds * 2 do
    local alpha = step % 2 == 0 and 1 or 0.45
    auraTimerColors:AddPoint(step / 2, CreateColor(1, 0.83, 0.12, alpha))
end
auraTimerColors:AddPoint(minute - 0.001, CreateColor(1, 0.83, 0.12, 1))
auraTimerColors:AddPoint(minute, CreateColor(1, 1, 1, 1))

local auraTimerBinding = C_DurationUtil.CreateDurationTextBinding()
auraTimerBinding:SetUpdateInterval(0.12)
local auraTimerOptions = {
    binding = auraTimerBinding,
    textFormatter = auraTimerFormatter,
    textColor = {
        curve = auraTimerColors,
        property = Enum.DurationTextBindingProperty.RemainingDuration,
    },
}

local auraRimSize = auraSize * 128 / 88

local function CreateAuraTexture(frame)
    frame:SetSize(auraSize, auraSize)

    local icon = frame:CreateTexture(nil, "ARTWORK")
    icon:SetSize(auraSize, auraSize)
    icon:SetPoint("CENTER")

    -- The shared portrait artwork has padding around its circular rim.
    local mask = frame:CreateMaskTexture()
    mask:SetSize(auraRimSize, auraRimSize)
    mask:SetPoint("CENTER")
    mask:SetTexture(media .. "PortraitMask", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
    icon:AddMaskTexture(mask)

    local border = frame:CreateTexture(nil, "OVERLAY")
    border:SetSize(auraRimSize, auraRimSize)
    border:SetPoint("CENTER")
    border:SetTexture(media .. "PortraitBorder")

    frame:SetIcon(icon)
end

local function CreateNativeAuras(frame, unit, filter, direction)
    local isBuff = filter == "HELPFUL"
    local container = CreateFrame("AuraContainer", nil, frame, "CustomAuraContainerTemplate")
    local anchor = direction < 0 and "TOPRIGHT" or "TOPLEFT"
    local growth = AnchorUtil.FlowDirection
    container:SetPoint(direction < 0 and "RIGHT" or "LEFT", frame, "CENTER", direction * 58, 0)
    local axis = AnchorUtil.FlowLayoutAxis
    container:SetFlowLayoutAxis(isBuff and axis.Horizontal or axis.Vertical)
    container:SetFlowLayoutAnchorPoint(anchor)
    container:SetFlowLayoutGrowthDirection(direction < 0 and growth.Left or growth.Right, growth.Down)
    local buffCellWidth, buffSpacing, buffsPerRow = 30, 4, 5
    local buffRowWidth = buffsPerRow * (buffCellWidth + buffSpacing)
    container:SetFlowLayoutMaximumLineSize(isBuff and buffRowWidth or 7 * (auraSize + 5))
    container:AddAuraGroup(filter, filter, {
        maxFrameCount = 40,
        sortMethod = AuraContainerSortMethod.ExpirationOnly,
        layout = isBuff and {
            elementWidth = buffCellWidth,
            elementHeight = 35,
            elementSpacing = buffSpacing,
            lineSpacing = 3,
        } or { elementSpacing = 5, lineSpacing = 34 },
        initializeFrame = function(button)
            CreateAuraTexture(button)
            local timer = button:CreateFontString(nil, "OVERLAY", "AesirUIAuraTimerFont")
            if isBuff then
                timer:SetPoint("TOP", button, "BOTTOM", 0, -1)
            else
                timer:SetPoint("CENTER", button, "CENTER", 29 * direction, 0)
            end
            button:SetDurationText(timer, auraTimerOptions)
            button:SetMouseMotionEnabled(true)
            if unit == "player" and isBuff then
                button:SetCancelAuraButtons("RightButtonUp")
            end
        end,
    })
    container:SetUnit(unit)
    container:SetEnabled(true)
    return container
end

local function CreateThreatBadge(parent, unit, offsetY, badgeSize)
    local badge = CreateFrame("Frame", nil, parent)
    badgeSize = badgeSize or 48
    badge:SetSize(badgeSize, badgeSize)
    badge:SetPoint("CENTER", parent, "CENTER", 0, offsetY)

    local background = badge:CreateTexture(nil, "BACKGROUND")
    background:SetAllPoints()
    background:SetTexture(media .. "PortraitMask")
    background:SetVertexColor(0.13, 0.09, 0.07)

    local rim = badge:CreateTexture(nil, "BORDER")
    rim:SetAllPoints()
    rim:SetTexture(media .. "PortraitBorder")

    local font = badgeSize < 48 and "GameFontNormalSmall" or "GameFontNormal"
    local value = badge:CreateFontString(nil, "OVERLAY", font)
    value:SetPoint("CENTER")
    value:SetTextColor(1, 1, 1)
    value:SetShadowColor(0, 0, 0, 1)
    value:SetShadowOffset(1, -1)

    local function UpdateThreat()
        if not InCombatLockdown() or not UnitExists("target") or not UnitExists(unit) then
            badge:Hide()
            return
        end

        local _, _, percent = UnitDetailedThreatSituation(unit, "target")
        -- The scaled percentage is already capped at 100 and may be secret.
        if not (issecretvalue and issecretvalue(percent)) then
            percent = percent or 0
        end
        value:SetFormattedText("%.0f", percent)
        badge:Show()
    end

    badge:RegisterEvent("PLAYER_ENTERING_WORLD")
    badge:RegisterEvent("PLAYER_REGEN_DISABLED")
    badge:RegisterEvent("PLAYER_REGEN_ENABLED")
    badge:RegisterEvent("PLAYER_TARGET_CHANGED")
    badge:RegisterUnitEvent("UNIT_THREAT_LIST_UPDATE", "target")
    badge:RegisterUnitEvent("UNIT_THREAT_SITUATION_UPDATE", unit)
    if unit == "targettarget" then
        badge:RegisterUnitEvent("UNIT_TARGET", "target")
    end
    badge:SetScript("OnEvent", UpdateThreat)
    UpdateThreat()
end

local function GetPowerColor(id, token, red, green, blue)
    local color = PowerBarColor and (PowerBarColor[token] or PowerBarColor[id])
    if color then
        return color.r, color.g, color.b
    elseif red and green and blue then
        return red, green, blue
    end
    return 0.30, 0.58, 0.94
end

local function EnableUnitTooltip(frame, unit)
    local function ShowTooltip(self)
        if UnitExists(unit) and not GameTooltip:IsForbidden() then
            GameTooltip_SetDefaultAnchor(GameTooltip, self)
            GameTooltip:SetUnit(unit)
        end
    end

    local function HideTooltip(self)
        if not GameTooltip:IsForbidden() and GameTooltip:IsOwned(self) then
            GameTooltip:Hide()
        end
    end

    frame:SetMouseMotionEnabled(true)
    frame:HookScript("OnEnter", ShowTooltip)
    frame:HookScript("OnLeave", HideTooltip)
    frame:HookScript("OnHide", HideTooltip)

    if unit ~= "player" then
        frame:HookScript("OnEvent", function(self, event)
            if (event == "PLAYER_TARGET_CHANGED" or event == "UNIT_TARGET")
                and not GameTooltip:IsForbidden() and GameTooltip:IsOwned(self) then
                if UnitExists(unit) then
                    ShowTooltip(self)
                else
                    HideTooltip(self)
                end
            end
        end)
    end
end

-- Each texture is fitted to the outer ring using its measured inner curve.
local eliteCrest = { texture = "EliteCrest", size = 79.5, x = 17.6, y = 30.5 }
local rareCrest = { texture = "RareCrest", size = 79.3, x = 14.4, y = 20 }
local classificationCrests = {
    elite = eliteCrest,
    worldboss = eliteCrest,
    rare = rareCrest,
    rareelite = rareCrest,
}

local classCrests = {
    DRUID = "DruidCrest",
    HUNTER = "HunterCrestFitted",
    MAGE = "MageCrestFitted",
    PALADIN = "PaladinCrestFitted",
    PRIEST = "PriestCrestFitted",
    ROGUE = "RogueCrestFitted",
    SHAMAN = "ShamanCrestFitted",
    WARLOCK = "WarlockCrestFitted",
    WARRIOR = "WarriorCrestFitted",
}

local function CreatePvPMarker(frame)
    local marker = frame:CreateTexture(nil, "OVERLAY", nil, 4)
    marker:SetSize(25, 25)
    marker:SetPoint("CENTER", frame, "CENTER", 35, -35)
    marker:SetTexture(media .. "PvPShield")
    marker:SetAlpha(0)

    return function()
        -- The client can render restricted PvP flags through the texture alpha.
        if UnitIsPVPFreeForAll("target") then
            marker:SetAlpha(1)
        else
            marker:SetAlphaFromBoolean(UnitIsPVP("target"), 1, 0)
        end
    end
end

local function CreateUnitFrame(unit, name, openMenu)
    local frame = CreateFrame("Button", name, UIParent, "SecureUnitButtonTemplate")
    frame:SetSize(size, size)
    SecureUnitButton_OnLoad(frame, unit, openMenu)
    frame:RegisterForClicks("AnyUp")

    local portrait = frame:CreateTexture(nil, "ARTWORK")
    -- Fit the square portrait crop inside the circular border.
    portrait:SetSize(size * 84 / 128, size * 84 / 128)
    portrait:SetPoint("CENTER")

    local mask = frame:CreateMaskTexture()
    mask:SetAllPoints(frame)
    mask:SetTexture(media .. "PortraitMask", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
    portrait:AddMaskTexture(mask)

    local border = frame:CreateTexture(nil, "OVERLAY", nil, 1)
    border:SetAllPoints(frame)
    border:SetTexture(media .. "PortraitBorder")

    local isTarget = unit == "target"
    local targetName
    if isTarget then
        targetName = frame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        local font = GameFontNormal:GetFont()
        targetName:SetFont(font, 14, "OUTLINE")
        targetName:SetWidth(190)
        targetName:SetMaxLines(2)
        targetName:SetWordWrap(true)
        targetName:SetJustifyH("CENTER")
        targetName:SetPoint("BOTTOM", frame, "CENTER", 0, 92)
        targetName:SetTextColor(1, 0.95, 0.83)
        targetName:SetShadowColor(0, 0, 0, 1)
        targetName:SetShadowOffset(1, -1)
    end

    local updatePvP = isTarget and CreatePvPMarker(frame)
    local crest = frame:CreateTexture(nil, "OVERLAY", nil, 2)
    crest:Hide()

    local rankCrest
    if isTarget then
        rankCrest = frame:CreateTexture(nil, "OVERLAY", nil, 3)
        rankCrest:SetTexCoord(1, 0, 0, 1)
        rankCrest:Hide()
    end

    local health = CreateMeter(frame, false)
    health:SetVertexColor(healthRed, healthGreen, healthBlue)
    local power = CreateMeter(frame, true)

    local function UpdateName()
        local firstName, surname = UnitName(unit)
        if UnitIsPlayer(unit) and ((issecretvalue and issecretvalue(surname)) or (surname and surname ~= "")) then
            targetName:SetFormattedText("%s %s", firstName, surname)
        else
            targetName:SetText(firstName)
        end
    end

    local function UpdatePortrait()
        SetPortraitTexture(portrait, unit)
        local style
        if rankCrest then
            local classification = UnitClassification(unit)
            if not (issecretvalue and issecretvalue(classification)) then
                style = classificationCrests[classification]
            end
            if style then
                rankCrest:SetTexture(media .. style.texture)
                rankCrest:SetSize(style.size, style.size)
                rankCrest:SetPoint("CENTER", frame, "CENTER", style.x, style.y)
            end
            rankCrest:SetShown(style ~= nil)
        end

        local _, class = UnitClass(unit)
        local classTexture
        if not (issecretvalue and issecretvalue(class)) then
            classTexture = classCrests[class]
        end
        if classTexture then
            local mirrored = isTarget and not style
            crest:SetTexture(media .. classTexture)
            crest:SetSize(116, 116)
            crest:SetPoint("CENTER", frame, "CENTER", mirrored and 20.9 or -20.9, 30.3)
            crest:SetTexCoord(mirrored and 1 or 0, mirrored and 0 or 1, 0, 1)
        end
        crest:SetShown(classTexture ~= nil)
    end

    local function UpdateHealth()
        health:SetSpriteSheetCell(UnitHealthPercent(unit, true, arcCell), arcRows, arcColumns)
    end

    local function UpdatePower()
        local id, token, red, green, blue = UnitPowerType(unit)
        power:SetVertexColor(GetPowerColor(id, token, red, green, blue))
        power:SetSpriteSheetCell(UnitPowerPercent(unit, id, false, arcCell), arcRows, arcColumns)
    end

    local inward = unit == "player" and 1 or -1
    local buffs = CreateNativeAuras(frame, unit, "HELPFUL", inward)
    local debuffs = CreateNativeAuras(frame, unit, "HARMFUL", -inward)

    local updates = {
        UNIT_HEALTH = UpdateHealth,
        UNIT_MAXHEALTH = UpdateHealth,
        UNIT_POWER_UPDATE = UpdatePower,
        UNIT_MAXPOWER = UpdatePower,
        UNIT_DISPLAYPOWER = UpdatePower,
        UNIT_PORTRAIT_UPDATE = UpdatePortrait,
        UNIT_MODEL_CHANGED = UpdatePortrait,
    }
    if isTarget then
        updates.UNIT_CLASSIFICATION_CHANGED = UpdatePortrait
        updates.UNIT_NAME_UPDATE = UpdateName
        updates.UNIT_FACTION = updatePvP
    end
    for event in pairs(updates) do
        frame:RegisterUnitEvent(event, unit)
    end
    local function UpdateAll()
        if UnitExists(unit) then
            UpdatePortrait()
            UpdateHealth()
            UpdatePower()
            if isTarget then
                updatePvP()
                UpdateName()
            end
            buffs:UpdateAllAuras()
            debuffs:UpdateAllAuras()
        end
    end

    frame:RegisterEvent("PLAYER_ENTERING_WORLD")
    if unit == "target" then
        frame:RegisterEvent("PLAYER_TARGET_CHANGED")
        frame:RegisterEvent("PLAYER_FLAGS_CHANGED")
        frame:SetScript("OnShow", UpdateAll)
        RegisterStateDriver(frame, "visibility", "[@target,exists] show; hide")
    end

    frame:SetScript("OnEvent", function(_, event)
        if not UnitExists(unit) then
            return
        end

        local update = updates[event] or (event == "PLAYER_FLAGS_CHANGED" and updatePvP)
        if update then
            update()
        else
            UpdateAll()
        end
    end)
    EnableUnitTooltip(frame, unit)
    UpdateAll()
    return frame
end

local function CreateTargetOfTarget(target)
    local unit = "targettarget"
    local width = size * 0.7
    local frame = CreateFrame("Button", "AesirUITargetOfTargetFrame", target, "SecureUnitButtonTemplate")
    frame:SetSize(width, width)
    frame:SetPoint("TOP", target, "BOTTOM", 0, 22)
    frame:SetFrameLevel(math.max(0, target:GetFrameLevel() - 1))
    frame:SetAttribute("unit", unit)
    frame:SetAttribute("type1", "target")
    frame:RegisterForClicks("LeftButtonDown", "LeftButtonUp")

    local bannerTail = 14
    local banner = frame:CreateTexture(nil, "BACKGROUND")
    banner:SetPoint("TOPLEFT")
    banner:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", 0, -bannerTail)
    local faction = UnitFactionGroup("player")
    banner:SetTexture(media .. (faction == "Horde" and "HordeTargetBanner" or "AllianceTargetBanner"))

    local medallionSize = width * 1.06
    local portrait = frame:CreateTexture(nil, "ARTWORK")
    portrait:SetSize(medallionSize * 86 / 128, medallionSize * 86 / 128)
    portrait:SetPoint("CENTER", frame, "CENTER", 0, -5)
    local mask = frame:CreateMaskTexture()
    mask:SetSize(medallionSize, medallionSize)
    mask:SetPoint("CENTER", portrait)
    mask:SetTexture(media .. "PortraitMask", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
    portrait:AddMaskTexture(mask)

    local background = frame:CreateTexture(nil, "BORDER")
    background:SetAllPoints(mask)
    background:SetTexture(media .. "PortraitMask")
    background:SetVertexColor(0.08, 0.05, 0.04)

    local rim = frame:CreateTexture(nil, "OVERLAY")
    rim:SetAllPoints(mask)
    rim:SetTexture(media .. "PortraitBorder")

    local function UpdatePortrait()
        if UnitExists(unit) then
            SetPortraitTexture(portrait, unit)
        end
    end

    frame:RegisterEvent("PLAYER_ENTERING_WORLD")
    frame:RegisterEvent("PLAYER_TARGET_CHANGED")
    frame:RegisterUnitEvent("UNIT_TARGET", "target")
    frame:RegisterUnitEvent("UNIT_PORTRAIT_UPDATE", unit)
    frame:RegisterUnitEvent("UNIT_MODEL_CHANGED", unit)
    frame:SetScript("OnShow", UpdatePortrait)
    frame:SetScript("OnEvent", UpdatePortrait)
    RegisterStateDriver(frame, "visibility", "[@targettarget,exists] show; hide")
    EnableUnitTooltip(frame, unit)
    CreateThreatBadge(frame, unit, -(width / 2 + bannerTail + 11), 36)
    UpdatePortrait()
end

local function SetPosition(frame, x, y)
    frame:ClearAllPoints()
    frame:SetPoint("CENTER", UIParent, "CENTER", x, y)
end

local function EnableMovement(frame, key, label, defaultX)
    local saved = AesirUIPositions[key]
    local x, y = defaultX, -200
    if saved then
        x, y = saved.x, saved.y
    end
    SetPosition(frame, x, y)

    -- A separate drag handle also marks the target position with no target selected.
    local handle = CreateFrame("Frame", nil, UIParent, "BackdropTemplate")
    handle:SetSize(size, size)
    handle:SetFrameStrata("DIALOG")
    handle:SetMovable(true)
    handle:SetClampedToScreen(true)
    handle:EnableMouse(true)
    handle:RegisterForDrag("LeftButton")
    handle:SetBackdrop({
        bgFile = "Interface\\Buttons\\WHITE8X8",
        edgeFile = "Interface\\Buttons\\WHITE8X8",
        edgeSize = 2,
    })
    handle:SetBackdropColor(0.12, 0.32, 0.65, 0.25)
    handle:SetBackdropBorderColor(0.34, 0.67, 1, 0.9)
    local title = handle:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    title:SetPoint("CENTER")
    title:SetText(label)
    handle:Hide()

    local dragging = false
    local function FollowHandle()
        if InCombatLockdown() then
            return
        end

        local centerX, centerY = UIParent:GetCenter()
        local handleX, handleY = handle:GetCenter()
        if not (centerX and centerY and handleX and handleY) then
            return
        end

        local newX, newY = handleX - centerX, handleY - centerY
        if newX ~= x or newY ~= y then
            x, y = newX, newY
            SetPosition(frame, x, y)
        end
    end

    local function FinishDrag()
        if not dragging then
            return
        end

        handle:StopMovingOrSizing()
        FollowHandle()
        handle:SetScript("OnUpdate", nil)
        dragging = false
        AesirUIPositions[key] = { x = x, y = y }
        SetPosition(handle, x, y)
    end

    handle:SetScript("OnDragStart", function(self)
        if not InCombatLockdown() then
            dragging = true
            self:StartMoving()
            self:SetScript("OnUpdate", FollowHandle)
        end
    end)
    handle:SetScript("OnDragStop", FinishDrag)
    handle:SetScript("OnHide", FinishDrag)
    handle:RegisterEvent("PLAYER_REGEN_DISABLED")
    handle:RegisterEvent("PLAYER_REGEN_ENABLED")
    handle:SetScript("OnEvent", function(self, event)
        if event == "PLAYER_REGEN_DISABLED" then
            self:Hide()
        elseif EditModeManagerFrame and EditModeManagerFrame:IsEditModeActive() then
            SetPosition(self, x, y)
            self:Show()
        end
    end)
    EventRegistry:RegisterCallback("EditMode.Enter", function()
        if not InCombatLockdown() then
            SetPosition(handle, x, y)
            handle:Show()
        end
    end, handle)
    EventRegistry:RegisterCallback("EditMode.Exit", function()
        handle:Hide()
    end, handle)
end

local function SetEndCapArtwork(cap, texture, mirrored)
    local artwork = cap.Texture
    artwork:SetTexture(texture)
    artwork:SetTexCoord(mirrored and 1 or 0, mirrored and 0 or 1, 0, 1)

    -- Enlarge the texture around the mounting foot, 122 from the left and 5 above the bottom.
    local horizontalGrowth, verticalGrowth = 0.75, 1.15
    local left = (mirrored and -32 or -122) * horizontalGrowth
    local right = (mirrored and 122 or 32) * horizontalGrowth
    artwork:ClearAllPoints()
    artwork:SetPoint("BOTTOMLEFT", cap, "BOTTOMLEFT", left, -5 * verticalGrowth)
    artwork:SetPoint("TOPRIGHT", cap, "TOPRIGHT", right, 90 * verticalGrowth)
end

local function UpdateActionBarEndCaps()
    local endCaps = MainActionBar and MainActionBar.EndCaps
    local left = endCaps and endCaps.LeftEndCap
    local right = endCaps and endCaps.RightEndCap
    local faction = UnitFactionGroup("player")
    if not (left and left.Texture and right and right.Texture) or (faction ~= "Alliance" and faction ~= "Horde") then
        return
    end

    -- Replace only the artwork so the native frames keep their Edit Mode behavior.
    local texture = media .. faction .. "EndCap"
    SetEndCapArtwork(left, texture, false)
    SetEndCapArtwork(right, texture, true)
end

local endCapEvents = CreateFrame("Frame")
endCapEvents:RegisterEvent("PLAYER_ENTERING_WORLD")
endCapEvents:RegisterEvent("NEUTRAL_FACTION_SELECT_RESULT")
endCapEvents:SetScript("OnEvent", UpdateActionBarEndCaps)

local loader = CreateFrame("Frame")
loader:RegisterEvent("PLAYER_LOGIN")
loader:SetScript("OnEvent", function(self)
    self:UnregisterEvent("PLAYER_LOGIN")
    AesirUIPositions = AesirUIPositions or {}
    local player = CreateUnitFrame("player", "AesirUIPlayerFrame", OpenPlayerMenu)
    CreateThreatBadge(player, "player", 65)
    local target = CreateUnitFrame("target", "AesirUITargetFrame")
    CreateTargetMarkerMenu(target)
    CreateTargetOfTarget(target)
    local offset = (400 + size) / 2
    EnableMovement(player, "player", "Aesir Player", -offset)
    EnableMovement(target, "target", "Aesir Target", offset)

    if PlayerFrame then
        RegisterStateDriver(PlayerFrame, "visibility", "hide")
    end
    if TargetFrame then
        -- Blizzard can still call Show on target changes. Hide the parent instead.
        local hiddenParent = CreateFrame("Frame", nil, UIParent)
        hiddenParent:Hide()
        TargetFrame:SetParent(hiddenParent)
    end
end)
