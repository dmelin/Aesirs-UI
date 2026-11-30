local _, A = ...
local media = "Interface\\AddOns\\AesirUI\\Media\\"

local function PaddedTileSize(size)
    local padded = 16
    while padded < size do padded = padded * 2 end
    return padded
end

local function AppendMapTiles(destination, layer, files, x, y, width, height, sublevel)
    local columns = math.ceil(width / layer.tileWidth)
    for index, file in ipairs(files) do
        local left = ((index - 1) % columns) * layer.tileWidth
        local top = math.floor((index - 1) / columns) * layer.tileHeight
        local tileWidth = math.min(layer.tileWidth, width - left)
        local tileHeight = math.min(layer.tileHeight, height - top)
        if file > 0 and tileWidth > 0 and tileHeight > 0 then
            local fileWidth = sublevel and PaddedTileSize(tileWidth) or layer.tileWidth
            local fileHeight = sublevel and PaddedTileSize(tileHeight) or layer.tileHeight
            destination[#destination + 1] = {
                file = file, left = x + left, top = y + top, width = tileWidth, height = tileHeight,
                u = tileWidth / fileWidth, v = tileHeight / fileHeight, sublevel = sublevel,
            }
        end
    end
end

local function CreateIllustratedTerrain(map)
    if not (C_Minimap.SetDrawGroundTextures and C_Minimap.GetViewRadius and C_Map.GetMapWorldSize) then return end
    -- Match the layer Blizzard uses for its own illustrated hybrid minimap.
    local terrain = CreateFrame("Frame", nil, map)
    terrain:SetAllPoints(map)
    terrain:SetFrameStrata("BACKGROUND")
    terrain:SetFrameLevel(100)
    local mask = terrain:CreateMaskTexture()
    mask:SetAllPoints()
    mask:SetTexture(media .. "MinimapCircleMask", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
    terrain:Hide()

    local tiles, mapTiles = {}, {}
    local activeMap, layer, files, worldWidth, worldHeight
    local explorationDirty = true
    terrain:RegisterEvent("MAP_EXPLORATION_UPDATED")
    terrain:SetScript("OnEvent", function() explorationDirty = true end)
    local illustrated = false
    local originalGround, originalRotation
    local function ShowIllustration(show)
        if illustrated == show then return end
        local nativeHybridShown = HybridMinimap and HybridMinimap:IsShown()
        if show then
            originalGround = C_Minimap.GetDrawGroundTextures()
            originalRotation = C_Minimap.IsRotateMinimapIgnored()
            C_Minimap.SetDrawGroundTextures(false)
            C_Minimap.SetIgnoreRotateMinimap(true)
        elseif not nativeHybridShown then
            C_Minimap.SetDrawGroundTextures(originalGround)
            C_Minimap.SetIgnoreRotateMinimap(originalRotation)
        end
        terrain:SetShown(show)
        illustrated = show
    end
    map:HookScript("OnHide", function() ShowIllustration(false) end)

    return function(mapID, x, y)
        if not mapID or not x or not y or (HybridMinimap and HybridMinimap:IsShown()) then
            ShowIllustration(false)
            return
        end
        if mapID ~= activeMap then
            activeMap = mapID
            local layers = C_Map.GetMapArtLayers(mapID)
            layer = layers and layers[1]
            files = layer and C_Map.GetMapArtLayerTextures(mapID, 1)
            worldWidth, worldHeight = C_Map.GetMapWorldSize(mapID)
            explorationDirty = true
        end
        local radius = C_Minimap.GetViewRadius()
        if not files or #files == 0 or not worldWidth or not worldHeight or issecretvalue(radius)
            or not radius or radius <= 0 or worldWidth <= 0 or worldHeight <= 0 then
            ShowIllustration(false)
            return
        end

        local halfWidth, halfHeight = map:GetWidth() / 2, map:GetHeight() / 2
        local scaleX = worldWidth / (2 * radius) * map:GetWidth() / layer.layerWidth
        local scaleY = worldHeight / (2 * radius) * map:GetHeight() / layer.layerHeight
        if explorationDirty then
            wipe(mapTiles)
            AppendMapTiles(mapTiles, layer, files, 0, 0, layer.layerWidth, layer.layerHeight)
            local explored = C_MapExplorationInfo and C_MapExplorationInfo.GetExploredMapTextures(mapID)
            for _, region in ipairs(explored or {}) do
                if not region.isShownByMouseOver then
                    AppendMapTiles(mapTiles, layer, region.fileDataIDs, region.offsetX, region.offsetY,
                        region.textureWidth, region.textureHeight, region.isDrawOnTopLayer and 1 or 0)
                end
            end
            explorationDirty = false
        end
        local count = 0
        for _, data in ipairs(mapTiles) do
            local dx = (data.left - x * layer.layerWidth) * scaleX
            local dy = (data.top - y * layer.layerHeight) * scaleY
            local width, height = data.width * scaleX, data.height * scaleY
            if dx < halfWidth and dy < halfHeight and dx + width > -halfWidth and dy + height > -halfHeight then
                count = count + 1
                local tile = tiles[count]
                if not tile then
                    tile = terrain:CreateTexture(nil, "BACKGROUND")
                    tile:AddMaskTexture(mask)
                    tiles[count] = tile
                end
                tile:SetDrawLayer(data.sublevel and "ARTWORK" or "BACKGROUND", data.sublevel or 0)
                tile:SetTexture(data.file)
                tile:SetTexCoord(0, data.u, 0, data.v)
                tile:SetSize(width, height)
                tile:SetPoint("TOPLEFT", terrain, "CENTER", dx, -dy)
                tile:Show()
            end
        end
        for index = count + 1, #tiles do tiles[index]:Hide() end
        ShowIllustration(count > 0)
    end
end

local function PlaceOnRim(frame, map, angle)
    local x, y = math.cos(angle), math.sin(angle)
    local halfWidth, halfHeight = map:GetWidth() / 2 + 3, map:GetHeight() / 2 + 3
    frame:ClearAllPoints()
    frame:SetPoint("CENTER", map, "CENTER", x * halfWidth, y * halfHeight)
end

local function AddRoundFrame(frame)
    frame:SetSize(30, 30)
    local background = frame:CreateTexture(nil, "BACKGROUND")
    background:SetSize(44, 44)
    background:SetPoint("CENTER")
    background:SetTexture(media .. "PortraitMask")
    background:SetVertexColor(0.09, 0.06, 0.04)
    local rim = frame:CreateTexture(nil, "BORDER")
    rim:SetAllPoints(background)
    rim:SetTexture(media .. "PortraitBorder")

end

local function MakeRimButtonDraggable(panel, map, frame, button, key, defaultAngle)
    local function Position()
        PlaceOnRim(frame, map, AesirUIPositions[key] or math.rad(defaultAngle))
    end
    local function FollowCursor()
        if InCombatLockdown() or not IsMouseButtonDown("RightButton") then
            panel:SetScript("OnUpdate", nil)
            return
        end
        local x, y = GetCursorPosition()
        local centerX, centerY = map:GetCenter()
        if not centerX then return end
        local scale = map:GetEffectiveScale()
        x, y = x / scale - centerX, y / scale - centerY
        if x ~= 0 or y ~= 0 then
            AesirUIPositions[key] = math.atan2(y / (map:GetHeight() / 2 + 3), x / (map:GetWidth() / 2 + 3))
            Position()
        end
    end
    button:HookScript("OnMouseDown", function(_, mouseButton)
        if mouseButton == "RightButton" and not InCombatLockdown() then
            panel:SetScript("OnUpdate", FollowCursor)
        end
    end)
    button:HookScript("OnMouseUp", function(_, mouseButton)
        if mouseButton == "RightButton" then panel:SetScript("OnUpdate", nil) end
    end)
    map:HookScript("OnSizeChanged", function()
        if not InCombatLockdown() then Position() end
    end)
    return Position
end

local function CreateZoomButton(panel, map, label, step, angle)
    local button = CreateFrame("Button", nil, panel)
    AddRoundFrame(button)
    button:SetFrameLevel(map:GetFrameLevel() + 5)
    local text = button:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    text:SetPoint("CENTER")
    text:SetText(label)
    button:SetScript("OnClick", function()
        map:SetZoom(math.max(0, math.min(map:GetZoomLevels() - 1, map:GetZoom() + step)))
    end)
    return function() PlaceOnRim(button, map, math.rad(angle)) end
end

local function CreateMinimapPanel()
    local cluster, map = MinimapCluster, Minimap
    if not cluster or not map then return end
    AesirUIPositions = AesirUIPositions or {}
    map:SetMaskTexture(media .. "MinimapCircleMask")
    local updateTerrain = CreateIllustratedTerrain(map)
    local panel = CreateFrame("Frame", nil, map:GetParent())
    panel:SetFrameLevel(map:GetFrameLevel() + 1)
    panel:SetAllPoints(map)
    local rim = panel:CreateTexture(nil, "BACKGROUND")
    rim:SetTexture(media .. "MinimapBronzeRim")
    rim:SetPoint("TOPLEFT", -8, 8)
    rim:SetPoint("BOTTOMRIGHT", 8, -8)

    local footer = panel:CreateTexture(nil, "BORDER")
    footer:SetSize(138, 24)
    footer:SetPoint("TOP", panel, "BOTTOM", 0, -25)
    footer:SetTexture(media .. "MinimapReadout")

    local banner = panel:CreateTexture(nil, "ARTWORK")
    banner:SetSize(192, 39)
    banner:SetPoint("TOP", panel, "BOTTOM", 0, 9)

    local zone = panel:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    zone:SetPoint("LEFT", banner, "LEFT", 24, 2)
    zone:SetPoint("RIGHT", banner, "RIGHT", -24, 2)
    zone:SetTextColor(1, 0.91, 0.71)
    zone:SetShadowColor(0, 0, 0, 1)
    zone:SetShadowOffset(1, -1)
    zone:SetWordWrap(false)
    local coordinates = panel:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    coordinates:SetPoint("CENTER", footer, "CENTER", -33, 0)
    local clock = panel:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    clock:SetPoint("CENTER", footer, "CENTER", 33, 0)

    local positionTracking
    local tracking = cluster.Tracking
    if tracking and tracking.Button then
        if tracking.Background then tracking.Background:Hide() end
        AddRoundFrame(tracking)
        tracking:SetFrameLevel(map:GetFrameLevel() + 5)
        tracking.Button:SetFrameLevel(tracking:GetFrameLevel() + 1)
        tracking.Button:SetSize(30, 30)
        if tracking.Button.StateTexture then tracking.Button.StateTexture:SetAlpha(0) end
        local icon = tracking.Button:CreateTexture(nil, "OVERLAY")
        icon:SetSize(18, 18)
        icon:SetPoint("CENTER")
        icon:SetTexture(media .. "MinimapTrackingIcon")
        positionTracking = MakeRimButtonDraggable(panel, map, tracking, tracking.Button, "minimapTrackingAngle", 155)
    end

    local calendar = CreateFrame("Button", nil, panel)
    AddRoundFrame(calendar)
    calendar:SetFrameLevel(map:GetFrameLevel() + 5)
    calendar:RegisterForClicks("LeftButtonUp")
    local calendarIcon = calendar:CreateTexture(nil, "ARTWORK")
    calendarIcon:SetSize(17, 17)
    calendarIcon:SetPoint("CENTER")
    calendarIcon:SetTexture(media .. "MinimapCalendarIcon")
    calendar:SetScript("OnClick", function()
        local handler = GameTimeFrame and GameTimeFrame:GetScript("OnClick")
        if handler then handler(GameTimeFrame, "LeftButton", false) end
    end)
    calendar:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_LEFT")
        GameTooltip:SetText(CALENDAR or "Calendar")
        GameTooltip:Show()
    end)
    calendar:SetScript("OnLeave", function() GameTooltip:Hide() end)
    local positionCalendar = MakeRimButtonDraggable(panel, map, calendar, calendar, "minimapCalendarAngle", 45)
    local positionZoomIn = CreateZoomButton(panel, map, "+", 1, -29)
    local positionZoomOut = CreateZoomButton(panel, map, "-", -1, -49)

    local function ApplyLayout()
        if InCombatLockdown() then return end
        map:ClearAllPoints()
        map:SetPoint("CENTER", map:GetParent(), "CENTER", 0, 28)
        local faction = UnitFactionGroup("player")
        banner:SetTexture(media .. (faction == "Horde" and "MinimapHordeBanner" or "MinimapAllianceBanner"))
        if cluster.ZoneTextButton then
            cluster.ZoneTextButton:SetAlpha(0)
            cluster.ZoneTextButton:EnableMouse(false)
        end
        if GameTimeFrame then
            GameTimeFrame:SetAlpha(0)
            GameTimeFrame:EnableMouse(false)
        end
        calendar:SetShown(GameTimeFrame ~= nil)
        if cluster.DielFrame then
            cluster.DielFrame:SetAlpha(0)
            cluster.DielFrame:EnableMouse(false)
        end
        if map.ZoomIn then
            map.ZoomIn:SetAlpha(0)
            map.ZoomIn:EnableMouse(false)
        end
        if map.ZoomOut then
            map.ZoomOut:SetAlpha(0)
            map.ZoomOut:EnableMouse(false)
        end
        if TimeManagerClockButton then
            TimeManagerClockButton:SetAlpha(0)
            TimeManagerClockButton:EnableMouse(false)
        end
        if positionTracking then positionTracking() end
        positionCalendar()
        positionZoomIn()
        positionZoomOut()
    end

    local function UpdateReadouts()
        zone:SetText(GetMinimapZoneText())
        local hour, minute = GetGameTime()
        clock:SetFormattedText("%02d:%02d", hour, minute)
        local mapID = C_Map.GetBestMapForUnit("player")
        local position = not issecretvalue(mapID) and mapID and C_Map.GetPlayerMapPosition(mapID, "player")
        if not issecretvalue(position) and position then
            local x, y = position:GetXY()
            if not issecretvalue(x) and not issecretvalue(y) then
                coordinates:SetFormattedText("%.1f, %.1f", x * 100, y * 100)
                if updateTerrain and AesirUIPositions.illustratedMinimap ~= false then
                    updateTerrain(mapID, x, y)
                end
                return
            end
        end
        coordinates:SetText("—")
        if updateTerrain then updateTerrain() end
    end

    panel:RegisterEvent("PLAYER_ENTERING_WORLD")
    panel:RegisterEvent("PLAYER_REGEN_ENABLED")
    panel:RegisterEvent("ADDON_LOADED")
    panel:RegisterEvent("NEUTRAL_FACTION_SELECT_RESULT")
    panel:SetScript("OnEvent", function(_, event, addon)
        if event ~= "ADDON_LOADED" or addon == "Blizzard_TimeManager" or addon == "Blizzard_Calendar" then
            ApplyLayout()
        end
    end)
    if cluster.SetHeaderUnderneath then
        hooksecurefunc(cluster, "SetHeaderUnderneath", ApplyLayout)
    end
    map:HookScript("OnShow", function() panel:Show() end)
    map:HookScript("OnHide", function() panel:Hide() end)
    map:HookScript("OnSizeChanged", function()
        if not InCombatLockdown() then
            positionZoomIn()
            positionZoomOut()
        end
    end)
    panel:SetShown(map:IsShown())
    ApplyLayout()
    A.RefreshMinimapArtwork = function()
        if updateTerrain and AesirUIPositions.illustratedMinimap == false then updateTerrain() end
        UpdateReadouts()
    end
    UpdateReadouts()
    C_Timer.NewTicker(0.25, function()
        if panel:IsVisible() then UpdateReadouts() end
    end)
end

local loader = CreateFrame("Frame")
loader:RegisterEvent("PLAYER_LOGIN")
loader:SetScript("OnEvent", function(self)
    self:UnregisterEvent("PLAYER_LOGIN")
    CreateMinimapPanel()
end)
