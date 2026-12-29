-- Stock-Kobo-style reading overlay: tap the middle of the page and a toolbar
-- appears along the top and a panel with a tappable progress bar along the
-- bottom. Tap the bar to jump there; "Back" returns to where you were.
-- Tap anywhere else on the page to hide it. Side taps still turn pages.
local Blitbuffer = require("ffi/blitbuffer")
local BottomContainer = require("ui/widget/container/bottomcontainer")
local CenterContainer = require("ui/widget/container/centercontainer")
local Event = require("ui/event")
local Font = require("ui/font")
local FrameContainer = require("ui/widget/container/framecontainer")
local Geom = require("ui/geometry")
local GestureRange = require("ui/gesturerange")
local HorizontalGroup = require("ui/widget/horizontalgroup")
local HorizontalSpan = require("ui/widget/horizontalspan")
local IconWidget = require("ui/widget/iconwidget")
local InputContainer = require("ui/widget/container/inputcontainer")
local LineWidget = require("ui/widget/linewidget")
local OverlapGroup = require("ui/widget/overlapgroup")
local ProgressWidget = require("ui/widget/progresswidget")
local ReaderUI = require("apps/reader/readerui")
local Size = require("ui/size")
local TextWidget = require("ui/widget/textwidget")
local UIManager = require("ui/uimanager")
local VerticalGroup = require("ui/widget/verticalgroup")
local VerticalSpan = require("ui/widget/verticalspan")
local Screen = require("device").screen
local logger = require("logger")
local _ = require("gettext")

local ReadingOverlay = InputContainer:extend{
    ui = nil,
    covers_fullscreen = false,
}

local function line(w)
    return LineWidget:new{
        dimen = Geom:new{ w = w, h = Size.line.thick },
        background = Blitbuffer.COLOR_BLACK,
    }
end

function ReadingOverlay:init()
    local sw, sh = Screen:getWidth(), Screen:getHeight()
    self.dimen = Geom:new{ x = 0, y = 0, w = sw, h = sh }
    self.ges_events = {
        TapClose = { GestureRange:new{ ges = "tap", range = self.dimen } },
        SwipeClose = { GestureRange:new{ ges = "swipe", range = self.dimen } },
    }

    local ui = self.ui
    local total = ui.document:getPageCount()
    local page = ui:getCurrentPage()
    local pad = Screen:scaleBySize(14)
    local icon_sz = Screen:scaleBySize(30)
    local GRAY = Blitbuffer.COLOR_GRAY_9

    -- icon with a small label underneath; dimmed when not available
    local function iconButton(icon, label, w, cb, dim)
        local col = VerticalGroup:new{
            IconWidget:new{ icon = icon, width = icon_sz, height = icon_sz, dim = dim or nil },
            VerticalSpan:new{ width = Screen:scaleBySize(4) },
            TextWidget:new{
                text = label, max_width = w - Screen:scaleBySize(4),
                face = Font:getFace("cfont", 13),
                fgcolor = dim and GRAY or Blitbuffer.COLOR_BLACK,
            },
        }
        local b = InputContainer:new{
            CenterContainer:new{
                dimen = Geom:new{ w = w, h = col:getSize().h + Screen:scaleBySize(16) },
                col,
            },
        }
        b.ges_events = { Tap = { GestureRange:new{ ges = "tap", range = function() return b.dimen end } } }
        function b:onTap()
            if not dim then cb() end
            return true
        end
        return b
    end
    -- close the overlay, then send an event to the reader
    local function run(event_name)
        return function()
            UIManager:close(self)
            UIManager:nextTick(function() ui:handleEvent(Event:new(event_name)) end)
        end
    end

    -- facts about the current position
    local chapter, ticks, left_in_chapter
    if ui.toc then
        local ok, t = pcall(ui.toc.getTocTitleByPage, ui.toc, page)
        if ok and t and t ~= "" then chapter = t end
        ok, t = pcall(ui.toc.getTocTicksFlattened, ui.toc)
        if ok and type(t) == "table" and #t > 0 and #t < 300 then ticks = t end
        ok, t = pcall(ui.toc.getChapterPagesLeft, ui.toc, page)
        if ok and type(t) == "number" then left_in_chapter = t end
    end
    local has_chapters = ticks ~= nil
    local can_go_back = ui.link and ui.link.location_stack and #ui.link.location_stack > 0
    local bookmarked = false
    if ui.bookmark then
        local ok, b = pcall(ui.bookmark.isPageBookmarked, ui.bookmark)
        bookmarked = ok and b or false
    end

    -- ── top bar: buttons left and right, title in the middle ─────
    local top_bw = Screen:scaleBySize(64)
    local title_w = sw - 2 * pad - 5 * top_bw
    local title = (ui.doc_props and ui.doc_props.display_title) or ""
    local title_group = VerticalGroup:new{
        TextWidget:new{ text = title, max_width = title_w, bold = true, face = Font:getFace("cfont", 17) },
    }
    if chapter then
        table.insert(title_group, VerticalSpan:new{ width = Screen:scaleBySize(3) })
        table.insert(title_group, TextWidget:new{
            text = chapter, max_width = title_w, fgcolor = GRAY, face = Font:getFace("cfont", 14),
        })
    end
    local top_row = HorizontalGroup:new{
        align = "center",
        HorizontalSpan:new{ width = pad },
        iconButton("home", _("Library"), top_bw, run("Home")),
        iconButton("appbar.navigation", _("Contents"), top_bw, run("ShowToc")),
        CenterContainer:new{
            dimen = Geom:new{ w = title_w, h = title_group:getSize().h },
            title_group,
        },
        iconButton(bookmarked and "star.full" or "star.empty",
            bookmarked and _("Marked") or _("Bookmark"), top_bw, function()
                ui:handleEvent(Event:new("ToggleBookmark"))
                self:reopen()
            end),
        iconButton("appbar.typeset", _("Display"), top_bw, run("ShowConfigMenu")),
        iconButton("appbar.menu", _("Menu"), top_bw, run("ShowMenu")),
        HorizontalSpan:new{ width = pad },
    }
    local top = FrameContainer:new{
        background = Blitbuffer.COLOR_WHITE, bordersize = 0, padding = 0,
        VerticalGroup:new{
            VerticalSpan:new{ width = Screen:scaleBySize(6) },
            top_row,
            VerticalSpan:new{ width = Screen:scaleBySize(4) },
            line(sw),
        },
    }

    -- ── bottom panel: progress bar with page numbers, then buttons ─
    local num_w = Screen:scaleBySize(52)
    local gap = Screen:scaleBySize(8)
    local bar_w = sw - 2 * pad - 2 * num_w - 2 * gap
    self.progress = ProgressWidget:new{
        width = bar_w, height = Screen:scaleBySize(18),
        percentage = page / total, ticks = ticks, last = total,
        margin_h = 0, margin_v = 0, radius = Screen:scaleBySize(9),
        bordersize = Screen:scaleBySize(1.5),
        fillcolor = Blitbuffer.COLOR_GRAY_4,
    }
    local overlay = self
    local bar = InputContainer:new{ self.progress }
    local function barRange() return bar.dimen end
    bar.ges_events = {
        TapBar = { GestureRange:new{ ges = "tap", range = barRange } },
        PanBar = { GestureRange:new{ ges = "pan_release", range = barRange } },
        HoldBar = { GestureRange:new{ ges = "hold_release", range = barRange } },
    }
    local function jump(ges)
        local pct = overlay.progress:getPercentageFromPosition(ges.pos)
        if not pct then return true end
        local target = math.max(1, math.min(total, math.floor(pct * (total - 1) + 1.5)))
        if target ~= ui:getCurrentPage() then
            if not overlay.jumped and ui.link then
                ui.link:addCurrentLocationToStack()
            end
            ui:handleEvent(Event:new("GotoPage", target))
        end
        overlay:reopen(true)
        return true
    end
    function bar:onTapBar(_, ges) return jump(ges) end
    function bar:onPanBar(_, ges) return jump(ges) end
    function bar:onHoldBar(_, ges) return jump(ges) end

    local function num(text, bold)
        return CenterContainer:new{
            dimen = Geom:new{ w = num_w, h = Screen:scaleBySize(24) },
            TextWidget:new{ text = text, bold = bold, max_width = num_w, face = Font:getFace("cfont", 16) },
        }
    end
    local progress_row = HorizontalGroup:new{
        align = "center",
        HorizontalSpan:new{ width = pad },
        num(tostring(page), true),
        HorizontalSpan:new{ width = gap },
        bar,
        HorizontalSpan:new{ width = gap },
        num(tostring(total)),
        HorizontalSpan:new{ width = pad },
    }
    local info = string.format(_("%d%% read"), math.floor(page / total * 100 + 0.5))
    if left_in_chapter and has_chapters then
        info = info .. "  ·  " .. (left_in_chapter == 0 and _("last page of chapter")
            or string.format(_("%d pages left in chapter"), left_in_chapter))
    end

    local MM = package.loaded["manga_mode"]
    local manga_on = MM and MM.isOn(ui)
    local bottom_items = {
        { "back.top", _("Back"), function()
            ui.link:onGoBackLink()
            self:reopen()
        end, not can_go_back },
        { "chevron.left", _("Prev chapter"), function()
            ui:handleEvent(Event:new("GotoPrevChapter"))
            self:reopen()
        end, not has_chapters },
        { "chevron.right", _("Next chapter"), function()
            ui:handleEvent(Event:new("GotoNextChapter"))
            self:reopen()
        end, not has_chapters },
        { "appbar.pageview", _("Pages"), run("ShowPageBrowser") },
        { "position.marker", _("Go to page"), run("ShowGotoDialog") },
        { "book.opened", manga_on and _("Manga: on") or _("Manga: off"), function()
            if MM then MM.toggle(ui) end
            self:reopen()
        end, not (MM and MM.available(ui)) },
    }
    local bot_bw = math.floor((sw - 2 * pad) / #bottom_items)
    local bot_row = HorizontalGroup:new{ HorizontalSpan:new{ width = pad } }
    for _, it in ipairs(bottom_items) do
        table.insert(bot_row, iconButton(it[1], it[2], bot_bw, it[3], it[4]))
    end

    local bottom = FrameContainer:new{
        background = Blitbuffer.COLOR_WHITE, bordersize = 0, padding = 0,
        VerticalGroup:new{
            line(sw),
            VerticalSpan:new{ width = Screen:scaleBySize(14) },
            progress_row,
            VerticalSpan:new{ width = Screen:scaleBySize(6) },
            CenterContainer:new{
                dimen = Geom:new{ w = sw, h = Screen:scaleBySize(20) },
                TextWidget:new{ text = info, max_width = sw - 2 * pad, fgcolor = GRAY, face = Font:getFace("cfont", 14) },
            },
            VerticalSpan:new{ width = Screen:scaleBySize(8) },
            bot_row,
            VerticalSpan:new{ width = Screen:scaleBySize(4) },
        },
    }

    self[1] = OverlapGroup:new{
        dimen = self.dimen:copy(),
        top,
        BottomContainer:new{ dimen = self.dimen:copy(), bottom },
    }
end

function ReadingOverlay:reopen(jumped)
    self._reopening = true
    UIManager:close(self)
    local ok, nxt = pcall(ReadingOverlay.new, ReadingOverlay, { ui = self.ui, jumped = self.jumped or jumped })
    if ok then
        UIManager:show(nxt, "ui")
    else
        logger.warn("center-tap-menu: reopen failed:", nxt)
    end
end

function ReadingOverlay:onTapClose()
    UIManager:close(self)
    return true
end
ReadingOverlay.onSwipeClose = ReadingOverlay.onTapClose

function ReadingOverlay:onCloseWidget()
    if self._reopening then
        UIManager:setDirty(nil, "ui")
    else
        -- full e-ink refresh when the bars go away, to clear ghosting
        UIManager:setDirty(nil, "full")
    end
end

function ReadingOverlay:onClose()
    UIManager:close(self)
    return true
end

local orig_init = ReaderUI.init
function ReaderUI:init(...)
    orig_init(self, ...)
    -- the top menu only opens from the middle of the top edge:
    -- swipes down from the top-left/top-right quarters are ignored
    local function blockSouth(ges)
        if ges.direction == "south" then return true end
    end
    self:registerTouchZones({
        {
            id = "top_menu_corner_left", ges = "swipe",
            screen_zone = { ratio_x = 0, ratio_y = 0, ratio_w = 1/4, ratio_h = 1/8 },
            overrides = { "readermenu_swipe", "readermenu_ext_swipe" },
            handler = blockSouth,
        },
        {
            id = "top_menu_corner_right", ges = "swipe",
            screen_zone = { ratio_x = 3/4, ratio_y = 0, ratio_w = 1/4, ratio_h = 1/8 },
            overrides = { "readermenu_swipe", "readermenu_ext_swipe" },
            handler = blockSouth,
        },
        {
            id = "center_tap_menu",
            ges = "tap",
            screen_zone = { ratio_x = 1/3, ratio_y = 1/4, ratio_w = 1/3, ratio_h = 1/2 },
            overrides = { "tap_forward", "tap_backward", "readerfooter_tap" },
            handler = function(ges)
                -- links and existing highlights under the finger still win
                for _, m in ipairs({ self.link, self.highlight }) do
                    if m and m.onTap then
                        local ok, handled = pcall(m.onTap, m, nil, ges)
                        if ok and handled then return true end
                    end
                end
                local ok, w = pcall(ReadingOverlay.new, ReadingOverlay, { ui = self })
                if ok then
                    UIManager:show(w, "ui")
                else
                    logger.warn("center-tap-menu: overlay failed:", w)
                    UIManager:show(require("ui/widget/infomessage"):new{
                        text = "Reading menu error:\n" .. tostring(w),
                    })
                end
                return true
            end,
        },
    })
end

logger.info("center-tap-menu (overlay) patch loaded")
