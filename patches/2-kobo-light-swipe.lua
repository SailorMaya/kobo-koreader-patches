-- Stock-Kobo-style light control while reading:
--   drag up/down anywhere on the LEFT side of the page  -> brightness
--   drag up/down anywhere on the RIGHT side of the page -> warmth
-- The light follows the finger live; a whole-page drag covers the full range.
-- Sideways swipes still turn pages; taps are untouched.
local Device = require("device")
local ReaderUI = require("apps/reader/readerui")
local Notification = require("ui/widget/notification")
local logger = require("logger")
local Screen = Device.screen
local _ = require("gettext")

local Y0, YH = 0.12, 0.76 -- leave the top/bottom strips to the menus
local SIDE_W = 0.40       -- each side zone covers 40% of the width

local function edgeIds(side)
    local ids = {}
    for _, dir in ipairs({ "up", "down" }) do
        local g = "one_finger_swipe_" .. side .. "_edge_" .. dir
        table.insert(ids, g)
        table.insert(ids, g .. "_pan")
        table.insert(ids, g .. "_pan_release")
    end
    return ids
end

local function merge(a, b)
    local t = {}
    for _, v in ipairs(a) do table.insert(t, v) end
    for _, v in ipairs(b) do table.insert(t, v) end
    return t
end

local function install(ui)
    local powerd = Device:getPowerDevice()
    if not (Device:hasFrontlight() and powerd) then return end

    local state = nil -- { kind = "brightness"|"warmth"|"skip", start = n }

    local function busy()
        -- leave vertical drags alone where they already mean something
        if ui.zooming and ui.zooming._mz_zoomed then return true end
        if ui.view and ui.view.page_scroll then return true end
        if ui.rolling and ui.view and ui.view.view_mode == "scroll" then return true end
        return false
    end

    local function current(kind)
        if kind == "warmth" then return powerd:frontlightWarmth() or 0 end
        return powerd:frontlightIntensity() or 0
    end

    local function apply(kind, start, dy)
        local span = Screen:getHeight() * YH
        if kind == "warmth" then
            local v = math.floor(start + (-dy / span) * 100 + 0.5)
            powerd:setWarmth(math.max(0, math.min(100, v)))
        else
            local lo, hi = powerd.fl_min or 0, powerd.fl_max or 100
            local v = math.floor(start + (-dy / span) * (hi - lo) + 0.5)
            powerd:setIntensity(math.max(lo, math.min(hi, v)))
        end
    end

    local function finish()
        if state and state.kind ~= "skip" then
            local kind = state.kind
            local text
            if kind == "warmth" then
                text = string.format(_("Warmth: %d%%"), current("warmth"))
            else
                local lo, hi = powerd.fl_min or 0, powerd.fl_max or 100
                local pct = math.floor((current("brightness") - lo) / math.max(1, hi - lo) * 100 + 0.5)
                text = string.format(_("Brightness: %d%%"), pct)
            end
            state = nil
            Notification:notify(text, Notification.SOURCE_ALWAYS_SHOW)
            return true
        end
        state = nil
    end

    local function onPan(kind, ges)
        if kind == "warmth" and not Device:hasNaturalLight() then return end
        if not state then
            if busy() or not (ges.direction == "north" or ges.direction == "south") then
                state = { kind = "skip" }
                return
            end
            state = { kind = kind, start = current(kind) }
        end
        if state.kind == "skip" then return end
        apply(state.kind, state.start, ges.relative and ges.relative.y or 0)
        return true
    end

    local function onSwipe(kind, ges)
        if state and state.kind ~= "skip" then return finish() end
        state = nil
        if kind == "warmth" and not Device:hasNaturalLight() then return end
        if busy() or not (ges.direction == "north" or ges.direction == "south") then return end
        -- a quick flick without any drag events: adjust by the flick length
        local dy = (ges.direction == "north" and -1 or 1) * (ges.distance or 0)
        apply(kind, current(kind), dy)
        state = { kind = kind }
        return finish()
    end

    local zones = {}
    for _, side in ipairs({ "left", "right" }) do
        local kind = side == "left" and "brightness" or "warmth"
        local zone = { ratio_x = side == "left" and 0 or (1 - SIDE_W), ratio_y = Y0, ratio_w = SIDE_W, ratio_h = YH }
        local edge = edgeIds(side)
        table.insert(zones, {
            id = "kobo_light_" .. side .. "_pan", ges = "pan", screen_zone = zone,
            overrides = merge({ "paging_pan", "rolling_pan" }, edge),
            handler = function(ges) return onPan(kind, ges) end,
        })
        table.insert(zones, {
            id = "kobo_light_" .. side .. "_pan_release", ges = "pan_release", screen_zone = zone,
            overrides = merge({ "paging_pan_release", "rolling_pan_release" }, edge),
            handler = function() return finish() end,
        })
        table.insert(zones, {
            id = "kobo_light_" .. side .. "_swipe", ges = "swipe", screen_zone = zone,
            overrides = merge({ "paging_swipe", "rolling_swipe" }, edge),
            handler = function(ges) return onSwipe(kind, ges) end,
        })
    end
    ui:registerTouchZones(zones)
end

local orig_init = ReaderUI.init
function ReaderUI:init(...)
    orig_init(self, ...)
    local ok, err = pcall(install, self)
    if not ok then logger.warn("kobo-light-swipe: install failed:", err) end
end

logger.info("kobo-light-swipe patch loaded")
