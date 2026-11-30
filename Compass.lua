local _, A = ...
local directions = { "N", "NE", "E", "SE", "S", "SW", "W", "NW" }
local halfSpan = 90
local pixelsPerDegree = 1.8
local red, green, blue = 1, 0.87, 0.61
local media = "Interface\\AddOns\\AesirUI\\Media\\"

local compass = CreateFrame("Frame", nil, UIParent)
compass:SetSize(2 * halfSpan * pixelsPerDegree, 34)
compass:SetPoint("TOP", UIParent, "TOP", 0, -24)
compass:SetAlpha(0)

local wheel = compass:CreateTexture(nil, "BACKGROUND")
wheel:SetTexture(media .. "CompassWheel", "REPEAT", "CLAMP")
wheel:SetAllPoints(compass)

local bezel = compass:CreateTexture(nil, "ARTWORK", nil, 1)
bezel:SetTexture(media .. "CompassBezel")
bezel:SetPoint("TOPLEFT", compass, "TOPLEFT", -24, 2)
bezel:SetPoint("BOTTOMRIGHT", compass, "BOTTOMRIGHT", 24, -7)

local function Line(width, height, alpha)
    local texture = compass:CreateTexture(nil, "ARTWORK")
    texture:SetSize(width, height)
    texture:SetColorTexture(red, green, blue, alpha)
    return texture
end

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
local partyMarkerWidth, partyMarkerHeight = 40, 49
for index = 1, 4 do
    local badge = compass:CreateTexture(nil, "ARTWORK")
    badge:SetSize(partyMarkerWidth, partyMarkerHeight)
    badge:SetTexture(media .. "CompassPartyBadge")
    badge:Hide()
    local label = compass:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    label:SetPoint("CENTER", badge, "CENTER", 0, -4.5)
    label:SetWordWrap(false)
    label:Hide()
    partyMarks[index] = { unit = "party" .. index, badge = badge, label = label }
end

local function Initials(name, surname)
    local firstCharacter = "[%z\1-\127\194-\244][\128-\191]*"
    local first, rest = name:match("^(" .. firstCharacter .. ")(.*)$")
    if not first then return end
    local second = surname and surname:match("^%s*(" .. firstCharacter .. ")")
    second = second or rest:match("[%s_-]+(" .. firstCharacter .. ")")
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
    -- One full turn spans one repeat of the engraved drum.
    local left = (heading - halfSpan) / 360
    wheel:SetTexCoord(left, left + 2 * halfSpan / 360, 0, 1)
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

local function SamplePartyMarks(offsets)
    for _, mark in ipairs(partyMarks) do
        local position = offsets and offsets[mark.unit]
        local name, surname
        if position then
            name, surname = UnitName(mark.unit)
            if issecretvalue(name) then name = nil end
            if issecretvalue(surname) then surname = nil end
        end
        if name ~= mark.name or surname ~= mark.surname then
            mark.bearing = nil
            mark.x = nil
            mark.name = name
            mark.surname = surname
            mark.initials = name and Initials(name, surname)
            mark.label:SetText(mark.initials or "")
        end
        if mark.initials then
            local _, class = UnitClass(mark.unit)
            local color = RAID_CLASS_COLORS[class]
            if color ~= mark.color or not mark.hasColor then
                local r, g, b = 1, 0.82, 0.43
                if color then r, g, b = color.r, color.g, color.b end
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
        mark.badge:SetShown(mark.initials ~= nil)
        mark.label:SetShown(mark.initials ~= nil)
    end
end

local orderedPartyMarks = {}
local partyBadgeGroups = { {}, {}, {}, {} }
local function OrderPartyBadges(left, right)
    if left.x == right.x then return left.unit < right.unit end
    return left.x < right.x
end

local function PlacePartyBadges(marks)
    local spacing = partyMarkerWidth + 2
    local edge = halfSpan * pixelsPerDegree - partyMarkerWidth / 2
    local maxStart = edge - (#marks - 1) * spacing
    local groupCount = 0
    for index, mark in ipairs(marks) do
        groupCount = groupCount + 1
        local group = partyBadgeGroups[groupCount]
        group.first, group.last = index, index
        group.sum = mark.x - (index - 1) * spacing
        group.start = group.sum

        -- Merge neighboring groups if their badges would overlap.
        while groupCount > 1 do
            local previous = partyBadgeGroups[groupCount - 1]
            if previous.start <= group.start then break end
            previous.last = group.last
            previous.sum = previous.sum + group.sum
            previous.start = previous.sum / (previous.last - previous.first + 1)
            groupCount = groupCount - 1
            group = previous
        end
    end
    for index = 1, groupCount do
        local group = partyBadgeGroups[index]
        local start = math.max(-edge, math.min(maxStart, group.start))
        for badgeIndex = group.first, group.last do
            local x = start + (badgeIndex - 1) * spacing
            marks[badgeIndex].badge:SetPoint("TOP", compass, "BOTTOM", x, -7)
        end
    end
end

local function UpdatePartyMarks(heading, blend)
    wipe(orderedPartyMarks)
    for _, mark in ipairs(partyMarks) do
        if mark.initials then
            if mark.target then mark.bearing = SmoothBearing(mark.bearing, mark.target, blend) end
            local offset = mark.bearing and RelativeBearing(mark.bearing, heading) or 0
            -- Hold the current edge near the rear seam so small changes don't flip sides.
            if math.abs(offset) < 176 or not mark.x then
                mark.x = math.max(-halfSpan, math.min(halfSpan, offset)) * pixelsPerDegree
            end
            orderedPartyMarks[#orderedPartyMarks + 1] = mark
        end
    end

    table.sort(orderedPartyMarks, OrderPartyBadges)
    PlacePartyBadges(orderedPartyMarks)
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

local questPinWidth, questPinSpacing = 13, 14
local questPinEdge = halfSpan * pixelsPerDegree - questPinWidth / 2
local maxQuestPins = math.floor(2 * questPinEdge / questPinSpacing) + 1
local questPinPositions = {}

local function UpdateQuestMarks(heading)
    wipe(questPinPositions)
    local count = math.min(#questBearings, maxQuestPins)
    for index = 1, count do
        local offset = RelativeBearing(questBearings[index], heading) * pixelsPerDegree
        questPinPositions[index] = math.max(-questPinEdge, math.min(questPinEdge, offset))
    end
    table.sort(questPinPositions)

    -- Reserve room for the remaining pins before placing each one.
    local nextX = -questPinEdge
    for index, desiredX in ipairs(questPinPositions) do
        local rightLimit = questPinEdge - (count - index) * questPinSpacing
        local x = math.max(nextX, math.min(desiredX, rightLimit))
        nextX = x + questPinSpacing
        local mark = questMarks[index]
        if not mark then
            mark = CreateFrame("Frame", nil, compass)
            mark:SetSize(questPinWidth, 15)
            local pin = mark:CreateTexture(nil, "OVERLAY")
            pin:SetAllPoints()
            pin:SetTexture(media .. "CompassQuestPin")
            questMarks[index] = mark
        end
        mark:SetPoint("TOP", compass, "TOP", x, 7)
        mark:Show()
    end
    for index = count + 1, #questMarks do questMarks[index]:Hide() end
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
    if not previousHeading then compass:SetAlpha(1) end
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
