local _, A = ...
local labels = {}

local function ContinentMap(mapID)
    while mapID and mapID > 0 do
        local info = C_Map.GetMapInfo(mapID)
        if not info then return end
        if info.mapType == Enum.UIMapType.Continent then return mapID end
        mapID = info.parentMapID
    end
end

local function WorldPosition(mapID, unit)
    local point = C_Map.GetPlayerMapPosition(mapID, unit)
    if not point then return end
    local x, y = point:GetXY()
    if x < 0 or x > 1 or y < 0 or y > 1 or (x == 0 and y == 0) then return end
    local worldID, worldPoint = C_Map.GetWorldPosFromMapPos(mapID, point)
    if worldID and worldPoint then return worldID, worldPoint:GetXY() end
end

local function PositionOnContinent(mapID, continent, unit)
    local worldID, x, y = WorldPosition(mapID or continent, unit)
    if not worldID and mapID and mapID ~= continent then
        return WorldPosition(continent, unit)
    end
    return worldID, x, y
end

function A.GetPlayerWorldPosition()
    if IsInInstance() then return end
    local mapID = C_Map.GetBestMapForUnit("player")
    local continent = ContinentMap(mapID)
    if not continent then return end
    local worldID, playerX, playerY = PositionOnContinent(mapID, continent, "player")
    return worldID, playerX, playerY, continent, mapID
end

local function SampleParty()
    if not IsInGroup() or IsInRaid() then return end
    local worldID, playerX, playerY, continent = A.GetPlayerWorldPosition()
    if not worldID then return end

    local offsets = {}
    for index = 1, 4 do
        local unit = "party" .. index
        if UnitIsConnected(unit) then
            local memberMap = C_Map.GetBestMapForUnit(unit)
            if not memberMap or ContinentMap(memberMap) == continent then
                local memberWorld, x, y = PositionOnContinent(memberMap, continent, unit)
                if memberWorld == worldID then
                    offsets[unit] = { north = x - playerX, east = playerY - y }
                end
            end
        end
    end
    return offsets
end

local function CreateDistanceMarker(frame)
    local marker = CreateFrame("Frame", nil, frame)
    marker:SetSize(70, 28)
    marker:SetPoint("LEFT", frame, "RIGHT", 6, 0)
    marker:EnableMouse(false)

    local plaque = marker:CreateTexture(nil, "BACKGROUND")
    plaque:SetAllPoints()
    plaque:SetTexture("Interface\\AddOns\\AesirUI\\Media\\PartyDistancePlaque")

    local text = marker:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    text:SetPoint("CENTER")
    text:SetTextColor(1, 0.93, 0.78)
    marker.text = text
    return marker
end

local function UpdateLabels()
    local offsets = SampleParty()
    A.PartyOffsets = offsets
    for _, label in pairs(labels) do label:Hide() end
    local pool = PartyFrame and PartyFrame.PartyMemberFramePool
    if not offsets or not pool or not PartyFrame:IsVisible() then return end

    for frame in pool:EnumerateActive() do
        local offset = offsets[frame.unit]
        if offset and frame:IsVisible() then
            local label = labels[frame]
            if not label then
                label = CreateDistanceMarker(frame)
                labels[frame] = label
            end
            local north, east = offset.north, offset.east
            label.text:SetFormattedText("%d m", math.floor(math.sqrt(north * north + east * east) + 0.5))
            label:Show()
        end
    end
end

local events = CreateFrame("Frame")
events:RegisterEvent("PLAYER_ENTERING_WORLD")
events:RegisterEvent("GROUP_ROSTER_UPDATE")
events:SetScript("OnEvent", UpdateLabels)

-- Party position changes have no dedicated event.
C_Timer.NewTicker(0.2, UpdateLabels)
