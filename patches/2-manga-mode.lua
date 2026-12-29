-- Manga mode: for manga/comics/PDFs (paged documents) turn on hardware
-- dithering (smoother screentones and grey shading) and a full e-ink refresh
-- every few pages (clears ghosting). On by default for paged documents,
-- off for novels; can be switched per book (saved in the book's settings).
-- Other patches use it through package.loaded["manga_mode"].
local Notification = require("ui/widget/notification")
local ReaderUI = require("apps/reader/readerui")
local UIManager = require("ui/uimanager")
local Device = require("device")
local logger = require("logger")
local _ = require("gettext")

local MANGA_REFRESH_EVERY = 4 -- pages between full refreshes in manga mode

local M = {}

function M.available(ui)
    return ui and ui.paging ~= nil and ui.document ~= nil
end

function M.isOn(ui)
    if not M.available(ui) then return false end
    return ui.doc_settings:nilOrTrue("manga_mode")
end

local function restoreRefresh()
    -- recompute the normal rate from the saved settings
    UIManager:ToggleNightMode(G_reader_settings:isTrue("night_mode"))
end

function M.apply(ui)
    if not M.available(ui) then return end
    local on = M.isOn(ui)
    local doc = ui.document
    if Device:hasEinkScreen() and Device:canHWDither() then
        doc.hw_dithering = on
        doc.configurable.hw_dithering = on and 1 or 0
    elseif Device:hasEinkScreen() and Device.screen.fb_bpp == 8 then
        doc.sw_dithering = on
        doc.configurable.sw_dithering = on and 1 or 0
    end
    if on then
        UIManager.FULL_REFRESH_COUNT = MANGA_REFRESH_EVERY
    else
        restoreRefresh()
    end
end

function M.toggle(ui)
    if not M.available(ui) then return end
    ui.doc_settings:saveSetting("manga_mode", not M.isOn(ui))
    M.apply(ui)
    UIManager:setDirty(ui.dialog or ui, "full")
    Notification:notify(M.isOn(ui) and _("Manga mode on") or _("Manga mode off"),
        Notification.SOURCE_ALWAYS_SHOW)
end

package.loaded["manga_mode"] = M

local orig_init = ReaderUI.init
function ReaderUI:init(...)
    orig_init(self, ...)
    local ok, err = pcall(M.apply, self)
    if not ok then logger.warn("manga-mode: apply failed:", err) end
end

local orig_closewidget = ReaderUI.onCloseWidget
function ReaderUI:onCloseWidget(...)
    restoreRefresh()
    if orig_closewidget then return orig_closewidget(self, ...) end
end

logger.info("manga-mode patch loaded")
