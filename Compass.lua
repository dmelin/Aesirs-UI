local _, A = ...
local directions = { "N", "NE", "E", "SE", "S", "SW", "W", "NW" }
local halfSpan = 90
local pixelsPerDegree = 1.8
local red, green, blue = 0.64, 0.94, 0.74

local compass = CreateFrame("Frame", nil, UIParent)
compass:SetSize(2 * halfSpan * pixelsPerDegree, 34)
compass:SetPoint("TOP", UIParent, "TOP", 0, -24)
compass:SetAlpha(0)

local function Line(width, height, alpha)
    local texture = compass:CreateTexture(nil, "ARTWORK")
    texture:SetSize(width, height)
    texture:SetColorTexture(red, green, blue, alpha)
    return texture
end

local baseline = Line(compass:GetWidth(), 1, 0.28)
baseline:SetPoint("BOTTOM", compass, "BOTTOM", 0, 3)
local pointer = Line(2, 11, 1)
pointer:SetDrawLayer("OVERLAY")
pointer:SetPoint("TOP", compass, "BOTTOM", 0, 5)

local marks = {}
for bearing = 0, 345, 15 do
    local major = bearing % 45 == 0
    local tick = Line(1, major and 9 or 5, major and 0.85 or 0.55)
    local label
    if major then
        label = compass:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        label:SetText(directions[bearing / 45 + 1])
        label:SetTextColor(red, green, blue)
        label:SetPoint("BOTTOM", tick, "TOP", 0, 3)
    end
    marks[#marks + 1] = { bearing = bearing, tick = tick, label = label }
end

local partyMarks = {}
for index = 1, 4 do
    local tick = Line(2, 5, 1)
    local label = compass:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    label:SetPoint("TOP", tick, "BOTTOM", 0, -2)
    partyMarks[index] = { unit = "party" .. index, tick = tick, label = label }
end

local function Initials(name)
    local firstCharacter = "[%z\1-\127\194-\244][\128-\191]*"
    local first, rest = name:match("^(" .. firstCharacter .. ")(.*)$")
    if not first then return end
    local second = rest:match("[%s_-]+(" .. firstCharacter .. ")")
        or rest:match("%u") or rest:match("^" .. firstCharacter) or ""
    return (first .. second):upper()
end

local function RelativeBearing(bearing, heading)
    return (bearing - heading + 180) % 360 - 180
end

local function SmoothBearing(current, target, blend)
    if not current then return target end
    local delta = RelativeBearing(target, current)
    if math.abs(delta) <= 0.05 then return target end
    return (current + delta * blend) % 360
end

local function UpdateTicks(heading)
    for _, mark in ipairs(marks) do
        local offset = RelativeBearing(mark.bearing, heading)
        local opacity = math.min(1, (halfSpan - math.abs(offset)) / 20)
        local visible = opacity > 0
        mark.tick:SetShown(visible)
        if mark.label then mark.label:SetShown(visible) end
        if visible then
            mark.tick:SetPoint("BOTTOM", compass, "BOTTOM", offset * pixelsPerDegree, 4)
            mark.tick:SetAlpha(opacity)
            if mark.label then mark.label:SetAlpha(opacity) end
        end
    end
end

local occupied = {}
local function SamplePartyMarks(offsets)
    for _, mark in ipairs(partyMarks) do
        local position = offsets and offsets[mark.unit]
        local name = position and UnitName(mark.unit)
        if name ~= mark.name then
            mark.bearing = nil
            mark.x = nil
            mark.name = name
            mark.initials = name and Initials(name)
            mark.label:SetText(mark.initials or "")
        end
        if mark.initials then
            local _, class = UnitClass(mark.unit)
            local color = RAID_CLASS_COLORS[class]
            if color ~= mark.color or not mark.hasColor then
                local r, g, b = 1, 0.82, 0.43
                if color then r, g, b = color.r, color.g, color.b end
                mark.tick:SetColorTexture(r, g, b, 1)
                mark.label:SetTextColor(r, g, b)
                mark.color, mark.hasColor = color, true
            end
        end
        if mark.initials and (position.east ~= 0 or position.north ~= 0) then
            mark.target = math.deg(math.atan2(position.east, position.north)) % 360
        else
            mark.target = nil
            mark.bearing = nil
        end
        mark.tick:SetShown(mark.initials ~= nil)
        mark.label:SetShown(mark.initials ~= nil)
    end
end

local function UpdatePartyMarks(heading, blend)
    for row = 0, 3 do occupied[row] = nil end
    for _, mark in ipairs(partyMarks) do
        if mark.initials then
            if mark.target then mark.bearing = SmoothBearing(mark.bearing, mark.target, blend) end
            local offset = mark.bearing and RelativeBearing(mark.bearing, heading) or 0
            -- Hold the current edge near the rear seam so small changes don't flip sides.
            if math.abs(offset) < 176 or not mark.x then
                mark.x = math.max(-halfSpan, math.min(halfSpan, offset)) * pixelsPerDegree
            end
        end
    end

    -- Keep labels readable when members share a bearing or are pinned to one edge.
    for index, mark in ipairs(partyMarks) do
        if mark.initials then
            local row = 0
            for previous = 1, index - 1 do
                local other = partyMarks[previous]
                if other.initials and math.abs(mark.x - other.x) < 23 then
                    occupied[other.row] = index
                end
            end
            while occupied[row] == index do row = row + 1 end
            mark.row = row
            mark.tick:SetPoint("TOP", compass, "BOTTOM", mark.x, -9 - row * 20)
        end
    end
end

local questMarks, questBearings = {}, {}
local zoneNamesByContinent = {}
local center = CreateVector2D(0.5, 0.5)

local function ZoneMap(mapID)
    while mapID and mapID > 0 do
        local info = C_Map.GetMapInfo(mapID)
        if not info or info.mapType <= Enum.UIMapType.Continent then return end
        if info.mapType == Enum.UIMapType.Zone then return mapID end
        mapID = info.parentMapID
    end
end

local function QuestZone(questID, continent, waypointMap)
    local zone = ZoneMap(waypointMap)
    if zone then return zone end

    local index = C_QuestLog.GetHeaderIndexForQuest(questID)
    local header = index and C_QuestLog.GetInfo(index)
    if not header or not header.isHeader then return end
    local names = zoneNamesByContinent[continent]
    if not names then
        names = {}
        for _, zone in ipairs(C_Map.GetMapChildrenInfo(continent, Enum.UIMapType.Zone, true)) do
            if names[zone.name] == nil then names[zone.name] = zone.mapID
            else names[zone.name] = false end
        end
        zoneNamesByContinent[continent] = names
    end
    return names[header.title]
end

local function QuestDestination(questID, zone, waypointMap, x, y)
    if waypointMap and waypointMap > 0 and x and y then
        return waypointMap, CreateVector2D(x, y)
    end
    for _, poi in ipairs(C_QuestLog.GetQuestsOnMap(zone) or {}) do
        if poi.questID == questID and poi.x and poi.y then
            return zone, CreateVector2D(poi.x, poi.y)
        end
    end
    return zone, center
end

local questAreaProbe
local function PlayerIsAtQuest(questID, zone, zonePosition)
    if zonePosition then
        if not questAreaProbe then
            questAreaProbe = CreateFrame("QuestPOIFrame", nil, compass)
            questAreaProbe:SetSize(1000, 1000)
            questAreaProbe:SetPoint("BOTTOMLEFT", UIParent, "TOPRIGHT", 10, 10)
            questAreaProbe:EnableMouse(false)
        end
        -- Use the same normalized hit test Blizzard uses for map quest-area tooltips.
        questAreaProbe:SetMapID(zone)
        questAreaProbe:DrawNone()
        questAreaProbe:DrawBlob(questID, true)
        local hitQuest = questAreaProbe:UpdateMouseOverTooltip(zonePosition:GetXY())
        if hitQuest == questID then return true end
    end

    local distanceSquared, onContinent = C_QuestLog.GetDistanceSqToQuest(questID)
    return onContinent and distanceSquared and distanceSquared >= 0 and distanceSquared <= 100
end

local function SampleQuestBearings()
    wipe(questBearings)
    local activeQuest = C_SuperTrack.GetSuperTrackedQuestID()
    local hasActiveQuest = activeQuest and activeQuest > 0
    local count = hasActiveQuest and 1 or C_QuestLog.GetNumQuestWatches()
    if count == 0 then return end
    local worldID, playerX, playerY, continent, playerMap = A.GetPlayerWorldPosition()
    if not worldID then return end
    local currentZone = ZoneMap(playerMap)
    local zonePosition = currentZone and C_Map.GetPlayerMapPosition(currentZone, "player")

    local seen = {}
    for index = 1, count do
        local questID = hasActiveQuest and activeQuest or C_QuestLog.GetQuestIDForQuestWatchIndex(index)
        if questID then
            local waypointMap, waypointX, waypointY = C_QuestLog.GetNextWaypoint(questID)
            local zone = QuestZone(questID, continent, waypointMap)
            if zone and not seen[zone]
                and not PlayerIsAtQuest(questID, zone, zone == currentZone and zonePosition) then
                local map, destination = zone, center
                if hasActiveQuest then
                    map, destination = QuestDestination(questID, zone, waypointMap, waypointX, waypointY)
                end
                local zoneWorld, point = C_Map.GetWorldPosFromMapPos(map, destination)
                if zoneWorld == worldID and point then
                    seen[zone] = true
                    local x, y = point:GetXY()
                    questBearings[#questBearings + 1] = math.deg(math.atan2(playerY - y, x - playerX))
                end
            end
        end
    end
end

local function UpdateQuestMarks(heading)
    for index, bearing in ipairs(questBearings) do
        local mark = questMarks[index]
        if not mark then
            mark = CreateFrame("Frame", nil, compass)
            mark:SetSize(11, 6)
            for row = 0, 5 do
                local pixelRow = mark:CreateTexture(nil, "OVERLAY")
                pixelRow:SetSize(2 * row + 1, 1)
                pixelRow:SetColorTexture(0.34, 1, 0.32)
                pixelRow:SetPoint("TOP", mark, "TOP", 0, -row)
            end
            questMarks[index] = mark
        end
        local offset = RelativeBearing(bearing, heading)
        local x = math.max(-halfSpan, math.min(halfSpan, offset)) * pixelsPerDegree
        local y = 2
        for previous = 1, index - 1 do
            local other = questMarks[previous]
            if math.abs(x - other.x) < 12 then y = math.max(y, other.y + 8) end
        end
        mark.x, mark.y = x, y
        mark:SetPoint("BOTTOM", compass, "TOP", x, y)
        mark:Show()
    end
    for index = #questBearings + 1, #questMarks do questMarks[index]:Hide() end
end

local heading, lastOffsets
local questElapsed = 0.5
compass:SetScript("OnUpdate", function(_, elapsed)
    local facing = GetPlayerFacing()
    if issecretvalue and issecretvalue(facing) then facing = nil end
    local offsets = A.PartyOffsets
    if not facing then
        if heading then compass:SetAlpha(0) end
        heading = nil
        return
    end

    -- WoW facing increases counterclockwise from north.
    local blend = 1 - math.exp(-elapsed * 18)
    local previousHeading = heading
    heading = SmoothBearing(heading, -math.deg(facing) % 360, blend)
    local turned = heading ~= previousHeading
    if not previousHeading then compass:SetAlpha(0.78) end
    if turned then UpdateTicks(heading) end
    if offsets ~= lastOffsets then
        SamplePartyMarks(offsets)
        lastOffsets = offsets
    end
    if offsets then UpdatePartyMarks(heading, blend) end

    questElapsed = questElapsed + elapsed
    local refreshQuests = questElapsed >= 0.5
    if refreshQuests then
        questElapsed = 0
        SampleQuestBearings()
    end
    if turned or refreshQuests then UpdateQuestMarks(heading) end
end)
