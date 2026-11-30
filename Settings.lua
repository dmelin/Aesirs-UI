local _, A = ...
local media = "Interface\\AddOns\\AesirUI\\Media\\"

local function AddText(parent, template, text, x, y)
    local label = parent:CreateFontString(nil, "OVERLAY", template)
    label:SetPoint("TOPLEFT", x, y)
    label:SetText(text)
    return label
end

local function CreateSettings()
    local panel = CreateFrame("Frame", "AesirUISettingsPanel", UIParent)
    panel:SetSize(600, 276)
    panel:SetPoint("CENTER")
    panel:SetFrameStrata("DIALOG")
    panel:EnableMouse(true)
    tinsert(UISpecialFrames, panel:GetName())

    local frameArt = panel:CreateTexture(nil, "BACKGROUND")
    frameArt:SetAllPoints()
    frameArt:SetTexture(media .. "SettingsBronzeFrame")
    AddText(panel, "GameFontNormalLarge", "Aesir UI", 29, -22)

    local close = CreateFrame("Button", nil, panel, "UIPanelCloseButton")
    close:SetPoint("TOPRIGHT", -11, -10)
    close:SetScript("OnClick", function() panel:Hide() end)

    local category = AddText(panel, "GameFontNormal", "Minimap", 30, -81)
    category:SetTextColor(1, 0.88, 0.64)
    AddText(panel, "GameFontNormalLarge", "Map artwork", 182, -78)

    local option = CreateFrame("CheckButton", nil, panel, "UICheckButtonTemplate")
    option:SetSize(25, 25)
    option:SetPoint("TOPLEFT", 177, -113)
    local name = AddText(panel, "GameFontHighlight", "Use illustrated world-map artwork", 209, -119)
    name:SetTextColor(1, 0.93, 0.80)
    local detail = AddText(panel, "GameFontHighlightSmall",
        "Shows the world map’s artwork and explored areas. Turn it off to use the standard minimap terrain.",
        209, -144)
    detail:SetWidth(344)
    detail:SetJustifyH("LEFT")
    detail:SetTextColor(0.77, 0.70, 0.62)

    panel:SetScript("OnShow", function()
        option:SetChecked(AesirUIPositions.illustratedMinimap ~= false)
    end)
    option:SetScript("OnClick", function(self)
        AesirUIPositions.illustratedMinimap = not not self:GetChecked()
        if A.RefreshMinimapArtwork then A.RefreshMinimapArtwork() end
    end)
    panel:Hide()
    return panel
end

local settings
SLASH_AESIRUI1 = "/aui"
SLASH_AESIRUI2 = "/aesirui"
SlashCmdList.AESIRUI = function()
    AesirUIPositions = AesirUIPositions or {}
    settings = settings or CreateSettings()
    settings:SetShown(not settings:IsShown())
end
