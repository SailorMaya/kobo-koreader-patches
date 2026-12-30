-- Chapter titles: manga chapters downloaded by Rakuyomi (and other sources)
-- are titled just "Ch.7" / "Chapter 12". When the file also knows its series,
-- show "<Series> – Ch.7" instead, everywhere KOReader and SimpleUI show a title.
local Document = require("document/document")
local logger = require("logger")

local CHAPTERISH = {
    "^[Cc]h%.?%s*%d", "^[Cc]hapter", "^[Cc]hap%.", "^[Ee]p%.?%s*%d", "^[Ee]pisode",
    "^#%s*%d", "^%d+[%.%d]*$", "^[Oo]neshot", "^[Ee]xtra",
    -- any single word + number, e.g. "Night 2", "Act 3", "Lesson 12.5", "Vol.1"
    "^%a+%.?%s*%d+[%.%d]*%s*$", "^%a+%.?%s*%d+[%.%d]*%s*[:%-]",
    -- the en dash is 3 bytes: inside [...] it would match each byte alone (also “ ” …)
    "^%a+%.?%s*%d+[%.%d]*%s*–",
}

local function chapterish(title)
    for _, pat in ipairs(CHAPTERISH) do
        if title:match(pat) then return true end
    end
    return false
end

-- fix a props/bookinfo table in place; returns it
local function fix(t)
    if type(t) ~= "table" then return t end
    local title, series = t.title, t.series
    if type(title) == "string" and type(series) == "string" and series ~= ""
            and chapterish(title)
            and not title:lower():find(series:lower(), 1, true) then
        t.title = series .. " – " .. title
        if t.display_title == title then t.display_title = t.title end
    end
    return t
end

local orig_getProps = Document.getProps
function Document:getProps(...)
    return fix(orig_getProps(self, ...))
end

-- CoverBrowser's book-info cache (used by the library, history and SimpleUI).
-- SimpleUI wraps it at start-up too, so re-wrap whenever someone replaced ours.
local our_get, our_set
local function wrapBIM()
    local ok, BIM = pcall(require, "bookinfomanager")
    if not ok or type(BIM) ~= "table" then return end
    if BIM.getBookInfo and BIM.getBookInfo ~= our_get then
        local inner = BIM.getBookInfo
        our_get = function(self, ...)
            return fix(inner(self, ...))
        end
        BIM.getBookInfo = our_get
    end
    if BIM.setBookInfoProperties and BIM.setBookInfoProperties ~= our_set then
        local inner = BIM.setBookInfoProperties
        our_set = function(self, filepath, props, ...)
            if type(props) == "table" and props.title and not props.series then
                -- the patch may only carry the title: look up the stored series
                local okb, cur = pcall(BIM.getBookInfo, self, filepath)
                if okb and type(cur) == "table" and cur.series then
                    local probe = fix({ title = props.title, series = cur.series })
                    props.title = probe.title
                end
            else
                fix(props)
            end
            return inner(self, filepath, props, ...)
        end
        BIM.setBookInfoProperties = our_set
    end
end

local FileManager = require("apps/filemanager/filemanager")
local ReaderUI = require("apps/reader/readerui")
for _, cls in ipairs({ FileManager, ReaderUI }) do
    local orig_init = cls.init
    cls.init = function(self, ...)
        orig_init(self, ...)
        local ok, err = pcall(wrapBIM)
        if not ok then logger.warn("chapter-titles:", err) end
    end
end

logger.info("chapter-titles patch loaded")
