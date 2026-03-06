-- Precision Dial (정밀 다이얼)
-- A crank-based safe-cracking puzzle game for Playdate
-- Platform: Playdate | Language: Lua | SDK: Playdate SDK

import "CoreLibs/graphics"
import "CoreLibs/ui"

local gfx <const> = playdate.graphics

-- ─────────────────────────────────────────────
-- Constants
-- ─────────────────────────────────────────────
local SCREEN_W <const>      = 400
local SCREEN_H <const>      = 240
local DIAL_CX  <const>      = 200          -- dial center X
local DIAL_CY  <const>      = 118          -- dial center Y (slightly above screen center)
local DIAL_R   <const>      = 88           -- outer dial radius
local INDICATOR_R <const>   = 72           -- indicator (needle) length
local HUB_R    <const>      = 10           -- center hub radius
local HOLD_DURATION <const> = 1.0          -- seconds to hold in zone
local MAX_STAGE <const>     = 15

-- Difficulty table: { pinCount, tolerance(deg), timeLimit(sec) }
local DIFFICULTY <const> = {
    [1]  = { pins=3, tol=15, time=30 },
    [2]  = { pins=3, tol=15, time=30 },
    [3]  = { pins=3, tol=15, time=30 },
    [4]  = { pins=3, tol=15, time=30 },
    [5]  = { pins=3, tol=15, time=30 },
    [6]  = { pins=4, tol=8,  time=25 },
    [7]  = { pins=4, tol=8,  time=25 },
    [8]  = { pins=4, tol=8,  time=25 },
    [9]  = { pins=4, tol=8,  time=25 },
    [10] = { pins=4, tol=8,  time=25 },
    [11] = { pins=5, tol=3,  time=20 },
    [12] = { pins=5, tol=3,  time=20 },
    [13] = { pins=5, tol=3,  time=20 },
    [14] = { pins=5, tol=3,  time=20 },
    [15] = { pins=5, tol=3,  time=20 },
}

-- ─────────────────────────────────────────────
-- Game State
-- ─────────────────────────────────────────────
local state          -- "menu" | "playing" | "stage_clear" | "game_over" | "complete"
local stage
local pins           -- number of pins this stage
local currentPin     -- 1-indexed, which pin we're solving now
local targetAngles   -- array of target angles for this stage
local tolerance      -- ±degrees
local timeLimit      -- seconds
local holdProgress   -- seconds held in tolerance zone (0 ~ HOLD_DURATION)
local timeElapsed    -- seconds elapsed this stage
local clearTimer     -- countdown after stage clear before next stage
local unlockedPins   -- how many pins solved so far

-- Korean bitmap font (loaded at startup)
local koFont

-- ─────────────────────────────────────────────
-- Helpers
-- ─────────────────────────────────────────────

-- Shortest angular distance between two angles, result in [-180, 180]
local function angleDiff(a, b)
    return ((b - a + 180) % 360) - 180
end

-- Convert game angle (0=up, CW+) to math angle (0=right, CCW+) for sin/cos
-- Playdate: 0° = crank up, CW increases. We draw: 0° = top of circle.
local function gameAngleToRad(deg)
    return math.rad(deg - 90)
end

-- Point on circle from center (cx, cy), radius r, at game angle deg
local function angleToPoint(cx, cy, r, deg)
    local rad = gameAngleToRad(deg)
    return cx + r * math.cos(rad), cy + r * math.sin(rad)
end

-- Generate random target angles for this stage (spread them out sensibly)
local function generateTargetAngles(count)
    local angles = {}
    local used   = {}
    math.randomseed(playdate.getSecondsSinceEpoch())
    for i = 1, count do
        local tries = 0
        local angle
        repeat
            angle = math.random(0, 359)
            tries = tries + 1
            -- Make sure angles are at least 40° apart
            local ok = true
            for _, a in ipairs(used) do
                if math.abs(angleDiff(a, angle)) < 40 then
                    ok = false
                    break
                end
            end
            if ok or tries > 100 then break end
        until false
        angles[i] = angle
        used[i]   = angle
    end
    return angles
end

-- Initialize / reset a stage
local function initStage(s)
    local diff   = DIFFICULTY[s]
    stage        = s
    pins         = diff.pins
    tolerance    = diff.tol
    timeLimit    = diff.time
    currentPin   = 1
    holdProgress = 0
    timeElapsed  = 0
    clearTimer   = 0
    unlockedPins = 0
    targetAngles = generateTargetAngles(pins)
    playdate.resetElapsedTime()
end

-- ─────────────────────────────────────────────
-- Drawing
-- ─────────────────────────────────────────────

-- Draw Korean text centered horizontally at given y using koFont
local function drawKo(text, y)
    if not koFont then return end
    gfx.setFont(koFont)
    local tw, _ = gfx.getTextSize(text)
    gfx.drawText(text, math.floor((SCREEN_W - tw) / 2), y)
    gfx.setFont(gfx.getSystemFont())
end

-- Draw "(A) [Korean text]" centered, mixing system font + koFont
local function drawKoWithBtn(text, y)
    if not koFont then return end
    local btnText = "(A) "
    gfx.setFont(gfx.getSystemFont())
    local bw, _  = gfx.getTextSize(btnText)
    gfx.setFont(koFont)
    local tw, _  = gfx.getTextSize(text)
    local startX = math.floor((SCREEN_W - bw - tw) / 2)
    gfx.setFont(gfx.getSystemFont())
    gfx.drawText(btnText, startX, y)
    gfx.setFont(koFont)
    gfx.drawText(text, startX + bw, y)
    gfx.setFont(gfx.getSystemFont())
end

-- Draw tick marks on the outer dial ring
local function drawTicks()
    for deg = 0, 350, 10 do
        local isMajor = (deg % 30 == 0)
        local inner   = isMajor and (DIAL_R - 14) or (DIAL_R - 8)
        local outer   = DIAL_R
        local x1, y1 = angleToPoint(DIAL_CX, DIAL_CY, inner, deg)
        local x2, y2 = angleToPoint(DIAL_CX, DIAL_CY, outer, deg)
        gfx.setLineWidth(isMajor and 2 or 1)
        gfx.drawLine(x1, y1, x2, y2)
    end
    gfx.setLineWidth(1)
end

-- Draw the target zone arc on the outer ring
local function drawTargetZone(targetAngle, tol)
    -- Playdate drawArc convention: 0=top (12 o'clock), clockwise
    -- getCrankPosition() also uses 0=top, clockwise → same system, no conversion needed
    gfx.setLineWidth(5)
    gfx.drawArc(DIAL_CX, DIAL_CY, DIAL_R - 4, targetAngle - tol, targetAngle + tol)
    gfx.setLineWidth(1)
end

-- Draw the indicator needle
local function drawNeedle(crankAngle)
    local nx, ny = angleToPoint(DIAL_CX, DIAL_CY, INDICATOR_R, crankAngle)
    gfx.setLineWidth(3)
    gfx.drawLine(DIAL_CX, DIAL_CY, nx, ny)
    gfx.setLineWidth(1)
    -- Small dot at tip
    gfx.fillCircleAtPoint(nx, ny, 3)
end

-- Draw the hold progress as a filling arc inside the hub
local function drawHoldProgress(progress)
    if progress <= 0 then return end
    local sweepDeg = 360 * (progress / HOLD_DURATION)
    if sweepDeg <= 0 then return end

    -- Build a filled pie-sector polygon: center + arc edge points
    -- Game angle convention: 0 = top, clockwise positive
    -- Screen coords: px = cx + r*sin(a),  py = cy - r*cos(a)
    local r = HUB_R + 4
    local steps = math.max(4, math.floor(sweepDeg))
    local pts = { DIAL_CX, DIAL_CY }
    for i = 0, steps do
        local a  = math.rad(i * sweepDeg / steps)
        pts[#pts + 1] = DIAL_CX + r * math.sin(a)
        pts[#pts + 1] = DIAL_CY - r * math.cos(a)
    end
    gfx.fillPolygon(table.unpack(pts))
end

-- Draw pin indicators at the bottom of the screen
local function drawPinIndicators()
    local spacing  = 20
    local totalW   = pins * spacing
    local startX   = DIAL_CX - totalW / 2 + spacing / 2
    local y        = SCREEN_H - 18

    for i = 1, pins do
        local cx = startX + (i - 1) * spacing
        if i <= unlockedPins then
            -- Solved pin: filled circle
            gfx.fillCircleAtPoint(cx, y, 7)
        elseif i == currentPin then
            -- Current target pin: circle with inner dot
            gfx.drawCircleAtPoint(cx, y, 7)
            gfx.fillCircleAtPoint(cx, y, 2)
        else
            -- Future pin: empty circle
            gfx.drawCircleAtPoint(cx, y, 7)
        end
    end
end

-- Draw HUD (stage, timer)
local function drawHUD(remainingTime)
    gfx.setFont(gfx.getSystemFont())
    -- Stage
    gfx.drawText("STAGE " .. stage, 6, 6)
    -- Timer
    local timeStr = string.format("%.1f", math.max(0, remainingTime))
    local tw, _ = gfx.getTextSize(timeStr)
    gfx.drawText(timeStr, SCREEN_W - tw - 6, 6)
end

-- Draw main dial
local function drawDial(crankAngle, targetAngle, tol, hold)
    -- Outer ring
    gfx.setLineWidth(2)
    gfx.drawCircleAtPoint(DIAL_CX, DIAL_CY, DIAL_R)
    gfx.setLineWidth(1)

    -- Tick marks
    drawTicks()

    -- Target zone (thick arc on outer ring)
    drawTargetZone(targetAngle, tol)

    -- Needle
    drawNeedle(crankAngle)

    -- Hub circle
    gfx.setColor(gfx.kColorWhite)
    gfx.fillCircleAtPoint(DIAL_CX, DIAL_CY, HUB_R + 4)
    gfx.setColor(gfx.kColorBlack)
    gfx.drawCircleAtPoint(DIAL_CX, DIAL_CY, HUB_R + 4)

    -- Hold progress inside hub
    drawHoldProgress(hold)

    -- Center dot
    gfx.fillCircleAtPoint(DIAL_CX, DIAL_CY, 3)
end

-- ─────────────────────────────────────────────
-- Screen Drawing Functions
-- ─────────────────────────────────────────────

local function drawMenu()
    gfx.clear()

    -- Title (English)
    gfx.setFont(gfx.getSystemFont("bold"))
    local title = "PRECISION DIAL"
    local tw, _ = gfx.getTextSize(title)
    gfx.drawText(title, (SCREEN_W - tw) / 2, 58)

    -- Subtitle (Korean)
    drawKo("정밀 다이얼", 82)

    -- Instructions (Korean)
    drawKo("크랭크를 돌려 목표 각도를 맞추세요.", 112)
    drawKo("1초간 유지하면 핀이 해제됩니다.", 130)

    -- Button prompt
    drawKoWithBtn("버튼으로 시작", 158)

    -- Decorative small dial sketch
    gfx.drawCircleAtPoint(200, 202, 18)
    gfx.drawLine(200, 202, 200, 186)
    gfx.fillCircleAtPoint(200, 202, 3)
end

local function drawPlaying()
    gfx.clear()

    local crankAngle  = playdate.getCrankPosition()
    local targetAngle = targetAngles[currentPin]
    local remaining   = timeLimit - timeElapsed

    drawDial(crankAngle, targetAngle, tolerance, holdProgress)
    drawPinIndicators()
    drawHUD(remaining)

    -- Show current angle / target angle hint (debug-friendly for prototype)
    local diff = angleDiff(crankAngle, targetAngle)
    local inZone = math.abs(diff) <= tolerance
    if inZone then
        -- "HOLD" feedback text
        local hw, _ = gfx.getTextSize("HOLD")
        gfx.drawText("HOLD", (SCREEN_W - hw) / 2, DIAL_CY + DIAL_R + 14)
    end
end

local function drawStageClear()
    gfx.clear()
    gfx.setFont(gfx.getSystemFont("bold"))
    local msg = "STAGE " .. stage .. " CLEAR!"
    local mw, _ = gfx.getTextSize(msg)
    gfx.drawText(msg, (SCREEN_W - mw) / 2, 100)

    drawKo("잘 하셨습니다!", 126)
end

local function drawGameOver()
    gfx.clear()
    gfx.setFont(gfx.getSystemFont("bold"))
    local msg = "TIME UP!"
    local mw, _ = gfx.getTextSize(msg)
    gfx.drawText(msg, (SCREEN_W - mw) / 2, 90)

    gfx.setFont(gfx.getSystemFont())
    local sub1 = "STAGE " .. stage
    local s1w, _ = gfx.getTextSize(sub1)
    gfx.drawText(sub1, (SCREEN_W - s1w) / 2, 116)

    drawKoWithBtn("버튼으로 재시작", 148)
end

local function drawComplete()
    gfx.clear()
    gfx.setFont(gfx.getSystemFont("bold"))
    local msg = "COMPLETE!"
    local mw, _ = gfx.getTextSize(msg)
    gfx.drawText(msg, (SCREEN_W - mw) / 2, 80)

    drawKo("모든 금고를 해제했습니다!", 112)
    drawKo("스테이지 15 완주!", 132)
    drawKoWithBtn("버튼으로 처음으로", 166)
end

-- ─────────────────────────────────────────────
-- State Transitions
-- ─────────────────────────────────────────────

local function startGame()
    initStage(1)
    state = "playing"
end

local function toNextStage()
    if stage >= MAX_STAGE then
        state = "complete"
    else
        initStage(stage + 1)
        state = "playing"
    end
end

local function unlockPin()
    unlockedPins = unlockedPins + 1
    holdProgress = 0

    if unlockedPins >= pins then
        -- All pins solved
        state     = "stage_clear"
        clearTimer = 0
        playdate.resetElapsedTime()
    else
        currentPin   = currentPin + 1
    end
end

-- ─────────────────────────────────────────────
-- Update
-- ─────────────────────────────────────────────

function playdate.update()
    local dt = playdate.getElapsedTime()
    playdate.resetElapsedTime()

    -- ── Menu ──────────────────────────────────
    if state == "menu" then
        drawMenu()
        if playdate.buttonJustPressed(playdate.kButtonA) then
            startGame()
        end

    -- ── Playing ───────────────────────────────
    elseif state == "playing" then
        timeElapsed = timeElapsed + dt

        -- Countdown expired → game over
        if timeElapsed >= timeLimit then
            state = "game_over"
            return
        end

        local crankAngle  = playdate.getCrankPosition()
        local targetAngle = targetAngles[currentPin]
        local diff        = angleDiff(crankAngle, targetAngle)
        local inZone      = math.abs(diff) <= tolerance

        if inZone then
            holdProgress = holdProgress + dt
            if holdProgress >= HOLD_DURATION then
                unlockPin()
            end
        else
            holdProgress = 0
        end

        drawPlaying()

    -- ── Stage Clear ───────────────────────────
    elseif state == "stage_clear" then
        clearTimer = clearTimer + dt
        drawStageClear()
        if clearTimer >= 1.8 then
            toNextStage()
        end

    -- ── Game Over ─────────────────────────────
    elseif state == "game_over" then
        drawGameOver()
        if playdate.buttonJustPressed(playdate.kButtonA) then
            state = "menu"
        end

    -- ── Complete ──────────────────────────────
    elseif state == "complete" then
        drawComplete()
        if playdate.buttonJustPressed(playdate.kButtonA) then
            state = "menu"
        end
    end
end

-- ─────────────────────────────────────────────
-- Init
-- ─────────────────────────────────────────────

-- Load Korean bitmap font
local font, err = gfx.font.new("fonts/Galmuri11")
if font then
    koFont = font
else
    print("Warning: could not load Korean font — " .. tostring(err))
end
state = "menu"
