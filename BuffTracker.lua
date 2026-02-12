----------------------------------------------------------------------
-- BuffTracker - Tracks a buff's duration and stacks with an icon display
----------------------------------------------------------------------
-- CONFIGURATION: Change these to track the buff you want
----------------------------------------------------------------------
local TRACKED_BUFF_NAME = "Arcane Intellect" -- Name of the buff to track
local TRACKED_UNIT = "player"                -- Unit to monitor
local ICON_SIZE = 64                         -- Icon size in pixels
local FRAME_X = 0                            -- Horizontal offset from center
local FRAME_Y = -200                         -- Vertical offset from center
local LOCKED = false                         -- Set true to lock the frame
----------------------------------------------------------------------

local addon = CreateFrame("Frame", "BuffTrackerFrame", UIParent)
addon:SetSize(ICON_SIZE, ICON_SIZE)
addon:SetPoint("CENTER", UIParent, "CENTER", FRAME_X, FRAME_Y)
addon:SetMovable(true)
addon:SetClampedToScreen(true)
addon:EnableMouse(not LOCKED)
addon:RegisterForDrag("LeftButton")
addon:SetScript("OnDragStart", function(self) self:StartMoving() end)
addon:SetScript("OnDragStop", function(self) self:StopMovingOrSizing() end)

-- Background: the buff icon texture
local icon = addon:CreateTexture(nil, "BACKGROUND")
icon:SetAllPoints(addon)
icon:SetTexCoord(0.08, 0.92, 0.08, 0.92) -- trim default icon borders

-- Border around the icon
local border = addon:CreateTexture(nil, "OVERLAY")
border:SetPoint("TOPLEFT", addon, "TOPLEFT", -1, 1)
border:SetPoint("BOTTOMRIGHT", addon, "BOTTOMRIGHT", 1, -1)
border:SetColorTexture(0, 0, 0, 0.8)
border:SetDrawLayer("OVERLAY", -1)

-- Duration text in the center of the icon
local durationText = addon:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
durationText:SetPoint("CENTER", addon, "CENTER", 0, 0)
durationText:SetFont(STANDARD_TEXT_FONT, 18, "OUTLINE")
durationText:SetTextColor(1, 1, 1, 1)
durationText:SetShadowOffset(1, -1)

-- Stack count text in the top-right corner of the icon
local stackText = addon:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
stackText:SetPoint("TOPRIGHT", addon, "TOPRIGHT", -2, -2)
stackText:SetFont(STANDARD_TEXT_FONT, 16, "OUTLINE")
stackText:SetTextColor(1, 0.84, 0, 1) -- gold color
stackText:SetShadowOffset(1, -1)

-- Cooldown swipe overlay for visual timer
local cooldown = CreateFrame("Cooldown", nil, addon, "CooldownFrameTemplate")
cooldown:SetAllPoints(addon)
cooldown:SetDrawSwipe(true)
cooldown:SetDrawEdge(true)
cooldown:SetSwipeColor(0, 0, 0, 0.6)
cooldown:SetHideCountdownNumbers(true) -- we show our own text

-- Tooltip on hover
addon:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_BOTTOMLEFT")
    GameTooltip:SetUnitBuff(TRACKED_UNIT, TRACKED_BUFF_NAME)
    GameTooltip:Show()
end)
addon:SetScript("OnLeave", function()
    GameTooltip:Hide()
end)

----------------------------------------------------------------------
-- Helper: format seconds into a readable string
----------------------------------------------------------------------
local function FormatDuration(seconds)
    if seconds >= 3600 then
        return string.format("%dh", math.floor(seconds / 3600))
    elseif seconds >= 60 then
        return string.format("%dm", math.floor(seconds / 60))
    elseif seconds >= 10 then
        return string.format("%d", math.floor(seconds))
    else
        return string.format("%.1f", seconds)
    end
end

----------------------------------------------------------------------
-- Helper: color the duration text based on remaining time
----------------------------------------------------------------------
local function ColorForDuration(seconds)
    if seconds <= 5 then
        return 1, 0.2, 0.2 -- red when expiring
    elseif seconds <= 15 then
        return 1, 0.8, 0   -- yellow when getting low
    else
        return 1, 1, 1     -- white otherwise
    end
end

----------------------------------------------------------------------
-- Core: find the buff and update the display
----------------------------------------------------------------------
local buffActive = false
local buffExpiration = 0
local buffDuration = 0

local function FindBuff()
    for i = 1, 40 do
        local name, iconTexture, count, _, duration, expirationTime =
            UnitBuff(TRACKED_UNIT, i)
        if not name then break end
        if name == TRACKED_BUFF_NAME then
            return true, iconTexture, count, duration, expirationTime
        end
    end
    return false
end

local function UpdateDisplay()
    local found, buffIcon, stacks, duration, expirationTime = FindBuff()

    if found then
        icon:SetTexture(buffIcon)

        -- Stacks display (top-right, only if > 1)
        if stacks and stacks > 1 then
            stackText:SetText(stacks)
            stackText:Show()
        else
            stackText:Hide()
        end

        -- Duration display (center of icon)
        if expirationTime and expirationTime > 0 then
            local remaining = expirationTime - GetTime()
            if remaining > 0 then
                durationText:SetText(FormatDuration(remaining))
                local r, g, b = ColorForDuration(remaining)
                durationText:SetTextColor(r, g, b, 1)

                -- Update cooldown swipe on first detection or refresh
                if not buffActive or expirationTime ~= buffExpiration then
                    cooldown:SetCooldown(expirationTime - duration, duration)
                    buffExpiration = expirationTime
                    buffDuration = duration
                end
            else
                durationText:SetText("0")
                durationText:SetTextColor(1, 0.2, 0.2, 1)
            end
        else
            -- No duration (permanent buff)
            durationText:SetText("")
            cooldown:Clear()
        end

        buffActive = true
        addon:SetAlpha(1)
        addon:Show()
    else
        -- Buff not found - hide the frame
        buffActive = false
        buffExpiration = 0
        buffDuration = 0
        addon:SetAlpha(0)
    end
end

----------------------------------------------------------------------
-- Event handling
----------------------------------------------------------------------
addon:RegisterEvent("UNIT_AURA")
addon:RegisterEvent("PLAYER_ENTERING_WORLD")

addon:SetScript("OnEvent", function(self, event, unit)
    if event == "UNIT_AURA" and unit ~= TRACKED_UNIT then return end
    UpdateDisplay()
end)

-- OnUpdate throttle for smooth countdown display
local elapsed = 0
local UPDATE_INTERVAL = 0.05 -- 20 fps for the timer text

addon:SetScript("OnUpdate", function(self, dt)
    if not buffActive then return end
    elapsed = elapsed + dt
    if elapsed >= UPDATE_INTERVAL then
        elapsed = 0
        if buffExpiration > 0 then
            local remaining = buffExpiration - GetTime()
            if remaining > 0 then
                durationText:SetText(FormatDuration(remaining))
                local r, g, b = ColorForDuration(remaining)
                durationText:SetTextColor(r, g, b, 1)
            else
                UpdateDisplay()
            end
        end
    end
end)

----------------------------------------------------------------------
-- Slash commands
----------------------------------------------------------------------
SLASH_BUFFTRACKER1 = "/bt"
SLASH_BUFFTRACKER2 = "/bufftracker"

SlashCmdList["BUFFTRACKER"] = function(msg)
    local cmd, arg = strsplit(" ", msg, 2)
    cmd = strlower(cmd or "")

    if cmd == "track" and arg then
        TRACKED_BUFF_NAME = arg
        print("|cff00ccff[BuffTracker]|r Now tracking: " .. arg)
        UpdateDisplay()
    elseif cmd == "lock" then
        LOCKED = true
        addon:EnableMouse(false)
        print("|cff00ccff[BuffTracker]|r Frame locked.")
    elseif cmd == "unlock" then
        LOCKED = false
        addon:EnableMouse(true)
        print("|cff00ccff[BuffTracker]|r Frame unlocked. Drag to reposition.")
    elseif cmd == "size" and arg then
        local newSize = tonumber(arg)
        if newSize and newSize >= 16 and newSize <= 256 then
            ICON_SIZE = newSize
            addon:SetSize(ICON_SIZE, ICON_SIZE)
            print("|cff00ccff[BuffTracker]|r Icon size set to " .. newSize)
        else
            print("|cff00ccff[BuffTracker]|r Size must be between 16 and 256.")
        end
    else
        print("|cff00ccff[BuffTracker]|r Commands:")
        print("  /bt track <Buff Name> - Track a specific buff")
        print("  /bt lock              - Lock the frame position")
        print("  /bt unlock            - Unlock for repositioning")
        print("  /bt size <16-256>     - Change icon size")
    end
end

print("|cff00ccff[BuffTracker]|r Loaded. Tracking: " .. TRACKED_BUFF_NAME)
print("|cff00ccff[BuffTracker]|r Type /bt for commands.")
