-- Kobo-style pinch zoom for manga, comics and PDFs (paged documents).
--
--   spread / pinch  zoom in / out by how far the fingers moved, centred on the fingers
--   drag or swipe   while zoomed: move around the page (instead of turning it)
--   tap a side      while zoomed: back to the full page and turn the page
--   pinch back to (about) full size: snaps to the normal fit again
--
-- Reflowable books (EPUB) are untouched: there pinch/spread still change the font size.
local Event = require("ui/event")
local Screen = require("device").screen
local ReaderZooming = require("apps/reader/modules/readerzooming")
local ReaderPaging = require("apps/reader/modules/readerpaging")
local logger = require("logger")

local MAX_FACTOR = 6     -- at most 6x the fitted page
local SNAP_BACK = 1.08   -- closer than this to the fitted page: snap back to fit

local function usable(zooming)
    local view = zooming.view
    return view and not view.page_scroll
        and not (zooming.ui.paging and zooming.ui.paging.page_flipping_mode)
end

local function reset(zooming)
    if not zooming._mz_zoomed then return end
    zooming._mz_zoomed = false
    zooming.ui:handleEvent(Event:new("SetZoomMode", zooming._mz_prev_mode or "page"))
    zooming:setZoom()
    if zooming.view then zooming.view:PanningStop() end
end

local function pinchZoom(zooming, ges)
    if not usable(zooming) then return end
    if not (ges.span and ges.start_span and ges.start_span > 0) then return true end
    local factor = ges.span / ges.start_span
    if not zooming._mz_zoomed then
        zooming._mz_prev_mode = zooming.zoom_mode
        zooming._mz_fit = zooming.zoom
    end
    local fit = zooming._mz_fit or zooming.zoom
    local new = math.min(zooming.zoom * factor, fit * MAX_FACTOR)
    if new <= fit * SNAP_BACK then
        reset(zooming)
        return true
    end
    local view = zooming.view
    local p = view:getSinglePagePosition(ges.pos) -- point under the fingers, in page units
    zooming._mz_zoomed = true
    zooming.zoom = new
    zooming.ui:handleEvent(Event:new("SetZoomMode", "free"))
    zooming:setZoom()
    view:SetZoomCenter(p.x * new, p.y * new)
    return true
end

local orig_init = ReaderZooming.init
function ReaderZooming:init(...)
    if orig_init then orig_init(self, ...) end
    if not (self.ui and self.ui.registerTouchZones) then return end
    local full = { ratio_x = 0, ratio_y = 0, ratio_w = 1, ratio_h = 1 }
    self.ui:registerTouchZones({
        {
            id = "manga_pinch_zoom_spread", ges = "spread", screen_zone = full,
            overrides = { "spread_gesture" },
            handler = function(ges) return pinchZoom(self, ges) end,
        },
        {
            id = "manga_pinch_zoom_pinch", ges = "pinch", screen_zone = full,
            overrides = { "pinch_gesture" },
            handler = function(ges) return pinchZoom(self, ges) end,
        },
    })
end

local orig_save = ReaderZooming.onSaveSettings
function ReaderZooming:onSaveSettings(...)
    local ret = orig_save(self, ...)
    if self._mz_zoomed and self._mz_prev_mode then
        -- never leave a book stuck in the temporary zoom
        self.ui.doc_settings:saveSetting("zoom_mode", self._mz_prev_mode)
    end
    return ret
end

local function zoomed(paging)
    local z = paging.ui and paging.ui.zooming
    return z and z._mz_zoomed and z
end

-- Turning the page while zoomed: back to the full page first, then turn.
local orig_viewrel = ReaderPaging.onGotoViewRel
function ReaderPaging:onGotoViewRel(...)
    local z = zoomed(self)
    if z then reset(z) end
    return orig_viewrel(self, ...)
end

-- Dragging while zoomed moves around the page.
local orig_pan = ReaderPaging.onPan
function ReaderPaging:onPan(arg, ges)
    if zoomed(self) and ges and ges.relative and not ges.mousewheel_direction then
        self._mz_panning = true
        self.view:PanningStart(-ges.relative.x, -ges.relative.y)
        return true
    end
    return orig_pan(self, arg, ges)
end

local orig_pan_release = ReaderPaging.onPanRelease
function ReaderPaging:onPanRelease(arg, ges)
    if self._mz_panning then
        self._mz_panning = false
        self.view:PanningStop()
        return true
    end
    return orig_pan_release(self, arg, ges)
end

local VEC = {
    north = { 0, -1 }, south = { 0, 1 }, east = { 1, 0 }, west = { -1, 0 },
    northeast = { 0.7, -0.7 }, northwest = { -0.7, -0.7 },
    southeast = { 0.7, 0.7 }, southwest = { -0.7, 0.7 },
}

-- A swipe while zoomed also moves around the page instead of turning it.
local orig_swipe = ReaderPaging.onSwipe
function ReaderPaging:onSwipe(arg, ges)
    if zoomed(self) then
        if self._mz_panning then
            -- the drag already moved the view
            self._mz_panning = false
            self.view:PanningStop()
            return true
        end
        local v = ges and VEC[ges.direction]
        if v then
            local d = ges.distance or Screen:scaleBySize(200)
            self.view:PanningUpdate(-v[1] * d, -v[2] * d)
            return true
        end
    end
    return orig_swipe(self, arg, ges)
end

logger.info("manga-pinch-zoom patch loaded")
