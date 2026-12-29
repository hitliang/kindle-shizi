-- Comprehensive offline test suite for shizi.koplugin (v2.0: 识字 + 写字)
-- Covers: shizi_data (460+22), xiezi_data (250 + pinyin + cloze), Ebbinghaus SRS,
-- session queue & undo, atomic dual-mode storage, and full KOReader mock tests
-- for ShiziHomeScreen, ShiziCardScreen, XieziCardScreen, and main.lua.

local REPO_ROOT = REPO_ROOT or "."
local PLUGIN_DIR = REPO_ROOT .. "/shizi.koplugin"
local TOOLS_DIR = REPO_ROOT .. "/tools"
package.path = PLUGIN_DIR .. "/?.lua;" .. package.path

local passed = 0
local function assert_eq(actual, expected, msg)
    if actual ~= expected then
        error(string.format("ASSERTION FAILED (%s): expected %s, got %s",
            msg or "", tostring(expected), tostring(actual)), 2)
    end
    passed = passed + 1
end

local function assert_true(cond, msg)
    if not cond then
        error("ASSERTION FAILED: " .. tostring(msg or "expected true"), 2)
    end
    passed = passed + 1
end

-- ============================================================
-- 1. Metadata & Datasets (识字 460+22 & 写字 250)
-- ============================================================
local meta = dofile(PLUGIN_DIR .. "/_meta.lua")
assert_true(type(meta.fullname) == "string" and #meta.fullname > 0, "_meta.fullname")
assert_true(meta.name == nil, "_meta.name should not be set")

local ShiziData = require("shizi_data")
assert_eq(#ShiziData.units, 8, "shizi 8 units")
local reg_items = ShiziData.getItems(nil, false)
local all_shizi = ShiziData.getItems(nil, true)
assert_eq(#reg_items, 460, "460 regular shizi chars")
assert_eq(#all_shizi, 482, "482 total shizi chars with poly")

local seen_ids = {}
for _, it in ipairs(all_shizi) do
    assert_true(not seen_ids[it.id], "unique shizi id " .. tostring(it.id))
    seen_ids[it.id] = true
    assert_true(type(it.pinyin) == "string" and #it.pinyin > 0, "shizi has pinyin for " .. it.char)
    assert_eq(#it.words, 2, "shizi 2 words")
    assert_true(it.words[1]:find(it.char, 1, true) ~= nil, "shizi w1 contains char")
    assert_true(it.words[2]:find(it.char, 1, true) ~= nil, "shizi w2 contains char")
    assert_true(it.words[1] ~= it.words[2], "shizi distinct words")
    assert_true(not it.words[1]:find("[%a%d]"), "shizi no pinyin in w1")
    assert_true(not it.words[2]:find("[%a%d]"), "shizi no pinyin in w2")
end

local XieziData = require("xiezi_data")
assert_eq(#XieziData.units, 8, "xiezi 8 units")
local all_xiezi = XieziData.getItems(nil)
assert_eq(#all_xiezi, 250, "250 xiezi chars")

local seen_xids = {}
for _, it in ipairs(all_xiezi) do
    assert_true(not seen_xids[it.id], "unique xiezi id " .. tostring(it.id))
    seen_xids[it.id] = true
    assert_true(type(it.pinyin) == "string" and #it.pinyin > 0, "xiezi has pinyin")
    assert_eq(#it.words, 2, "xiezi 2 words")
    assert_eq(#it.cloze, 2, "xiezi 2 cloze words")
    assert_true(it.words[1]:find(it.char, 1, true) ~= nil, "xiezi w1 contains char")
    assert_true(it.words[2]:find(it.char, 1, true) ~= nil, "xiezi w2 contains char")
    assert_true(it.words[1] ~= it.words[2], "xiezi distinct words")
    assert_true(it.cloze[1]:find(it.char, 1, true) == nil, "xiezi cloze1 hides target char")
    assert_true(it.cloze[2]:find(it.char, 1, true) == nil, "xiezi cloze2 hides target char")
    assert_true(it.cloze[1]:find("□", 1, true) ~= nil, "xiezi cloze1 has □")
    assert_true(it.cloze[2]:find("□", 1, true) ~= nil, "xiezi cloze2 has □")
end
print("[PASS] 1. Metadata, 460+22 shizi dataset & 250 xiezi dataset verified")

-- ============================================================
-- 2. Spaced Repetition (Ebbinghaus Memory Curve) Tests
-- ============================================================
local ShiziSRS = require("shizi_srs")
local T0 = os.time{year=2025, month=12, day=6, hour=8, min=0, sec=0}

local recs = {}
local r1 = ShiziSRS.recordAnswer(recs, "c_蝌", true, T0, false)
assert_eq(r1.stage, 2, "new char known -> stage 2")
assert_eq(r1.due_time, T0 + ShiziSRS.INTERVALS[2], "due in 2d")

local r2 = ShiziSRS.recordAnswer(recs, "c_蚪", false, T0, false)
assert_eq(r2.stage, 0, "unknown -> stage 0")
assert_eq(r2.lapsed, true, "lapsed=true")
assert_eq(ShiziSRS.classify(r2, T0), "due_hard", "classified due_hard")

local r2_ok = ShiziSRS.recordAnswer(recs, "c_蚪", true, T0 + 60, true)
assert_eq(r2_ok.stage, 1, "recalled after session miss -> stage 1")

local t = T0 + 60
for expected_stage = 2, 7 do
    t = t + ShiziSRS.INTERVALS[expected_stage - 1]
    local r = ShiziSRS.recordAnswer(recs, "c_蚪", true, t, false)
    assert_eq(r.stage, expected_stage, "advance to stage " .. expected_stage)
end
assert_eq(ShiziSRS.classify(recs["c_蚪"], t + 10), "mastered", "stage 7 mastered")

local r2_lapse = ShiziSRS.recordAnswer(recs, "c_蚪", false, t + 100, false)
assert_eq(r2_lapse.stage, 0, "lapsed mastered resets to 0")

-- Session reinforcement + undo + summary
local u1_x = XieziData.getItems(1)
local s_items = { u1_x[1], u1_x[2], u1_x[3], u1_x[4], u1_x[5] }
local s_recs = {}
local sess = ShiziSRS.Session.new{ title = "写字测试", items = s_items, records = s_recs, mode = "unit", now = T0 }
local res1 = sess:answer(false, T0 + 1)
assert_eq(res1.scheduled_retry, true, "retry scheduled")
assert_eq(#sess.queue, 6, "queue grew to 6")
assert_eq(sess:progress().initial_total, 5, "retries don't move the goal")
assert_eq(sess:progress().correct_count, 0, "miss scores no steps")
assert_eq(sess:undo(), true, "undo succeeds")
assert_eq(#sess.queue, 5, "queue shrunk back to 5")
assert_eq(s_recs[s_items[1].id], nil, "record restored to nil")

sess:answer(false, T0 + 10)
sess:answer(true, T0 + 11)
sess:answer(true, T0 + 12)
sess:answer(true, T0 + 13)
assert_eq(sess:current().item.id, s_items[1].id, "missed char returns after 3 cards")
sess:answer(true, T0 + 14)
assert_eq(sess:progress().correct_count, 4, "retry success scores one step")
assert_eq(s_recs[s_items[1].id].stage, 1, "recalled -> stage 1")
sess:answer(true, T0 + 15)
assert_eq(sess:isFinished(), true, "session finished")
local sum = sess:summary()
assert_eq(sum.total_unique, 5, "unique=5")
assert_eq(sum.first_try_know, 4, "know=4")
assert_eq(sum.first_try_unknow, 1, "unknow=1")
assert_eq(sess:progress().correct_count, 5, "perfect after recovery")
sess:undo()
sess:undo()
assert_eq(sess:progress().correct_count, 3, "undo restores step count across a retry")
sess:answer(true, T0 + 14)
sess:answer(true, T0 + 15)
print("[PASS] 2. Ebbinghaus SRS, retry queue, undo & summary verified")

-- ============================================================
-- 3. Independent Dual-Mode Storage & Recovery Tests
-- ============================================================
local ShiziStorage = require("shizi_storage")
local p_shizi = TOOLS_DIR .. "/_test_shizi.tsv"
local p_xiezi = TOOLS_DIR .. "/_test_xiezi.tsv"
for _, p in ipairs({ p_shizi, p_shizi .. ".bak", p_xiezi, p_xiezi .. ".bak" }) do os.remove(p) end

local st_s = ShiziStorage.new(p_shizi)
local st_x = ShiziStorage.new(p_xiezi)
local ls0 = st_s:load("shizi")
local lx0 = st_x:load("xiezi")
assert_true(next(ls0) == nil and next(lx0) == nil, "fresh stores empty")

assert_true(st_s:save(recs, "shizi"), "save shizi ok")
assert_true(st_x:save(s_recs, "xiezi"), "save xiezi ok")
-- Update xiezi so .bak exists
s_recs["x_两"].stage = 5
assert_true(st_x:save(s_recs, "xiezi"), "save xiezi #2 ok")

-- Corrupt xiezi primary -> recovers from .bak without touching shizi
local cf = io.open(p_xiezi, "wb")
cf:write("CORRUPT!\n")
cf:close()

local lx_rec, was_rec = ShiziStorage.new(p_xiezi):load("xiezi")
assert_eq(was_rec, true, "xiezi recovered from .bak")
assert_eq(lx_rec["x_两"].stage, 1, "xiezi .bak holds prior stage=1")

local ls_reload, s_rec = ShiziStorage.new(p_shizi):load("shizi")
assert_eq(s_rec, false, "shizi unaffected")
assert_true(ls_reload["c_蝌"] ~= nil, "shizi data intact")

for _, p in ipairs({ p_shizi, p_shizi .. ".bak", p_xiezi, p_xiezi .. ".bak" }) do os.remove(p) end
print("[PASS] 3. Independent dual-mode storage & .bak recovery verified")

-- ============================================================
-- 4. Full KOReader Mock Smoke Test (Home + Shizi + Xiezi)
-- ============================================================
local shown_widgets = {}
local dirty_calls = {}
local screen_w, screen_h = 1072, 1448
local fake_mono_ms = 1000

local function makeClass(base)
    local cls = {}
    cls.__index = cls
    if base then setmetatable(cls, { __index = base }) end
    function cls:extend(props)
        local sub = props or {}
        sub.__index = sub
        setmetatable(sub, { __index = self })
        return sub
    end
    function cls:new(o)
        o = o or {}
        setmetatable(o, self)
        if o.init then o:init() end
        return o
    end
    function cls:getSize()
        if self.dimen then return self.dimen end
        if self[1] and self[1].getSize then return self[1]:getSize() end
        return { x = 0, y = 0, w = self.width or 100, h = self.height or 50 }
    end
    function cls:paintTo(bb, x, y)
        for i = 1, #self do
            if type(self[i]) == "table" and self[i].paintTo then
                self[i]:paintTo(bb, x, y)
            end
        end
    end
    function cls:free() end
    return cls
end

local BaseWidget = makeClass()
local Geom = makeClass()
function Geom:new(o)
    o = o or {}
    o.x = o.x or 0; o.y = o.y or 0; o.w = o.w or 0; o.h = o.h or 0
    return setmetatable(o, self)
end

local Screen = {
    getWidth = function() return screen_w end,
    getHeight = function() return screen_h end,
    scaleBySize = function(_, px) return math.floor(px * (math.min(screen_w, screen_h) / 600) + 0.5) end,
}

local reader_settings = {}
G_reader_settings = {
    readSetting = function(_, k, d) return reader_settings[k] ~= nil and reader_settings[k] or d end,
    saveSetting = function(_, k, v) reader_settings[k] = v end,
}

package.loaded["ffi/blitbuffer"] = {
    COLOR_WHITE = 255, COLOR_BLACK = 0, COLOR_DARK_GRAY = 136,
    COLOR_GRAY_3 = 51, COLOR_GRAY_5 = 85, COLOR_GRAY_7 = 119,
    COLOR_GRAY_9 = 153, COLOR_GRAY_D = 221, COLOR_GRAY_E = 238,
}
local light_dialog_opened = 0
local fake_fl_level = 10
package.loaded["device"] = {
    screen = Screen,
    hasKeys = function() return true end,
    hasFrontlight = function() return true end,
    getPowerDevice = function()
        return {
            fl_max = 24,
            frontlightIntensity = function() return fake_fl_level end,
        }
    end,
    showLightDialog = function()
        light_dialog_opened = light_dialog_opened + 1
    end,
    input = { group = { Back = { "Back" } } },
}
package.loaded["datastorage"] = { getSettingsDir = function() return TOOLS_DIR end }
package.loaded["dispatcher"] = { registerAction = function() end }
package.loaded["ui/event"] = { new = function(_, name, ...) return { name = name, args = { ... } } end }
package.loaded["ffi/util"] = { fsyncOpenedFile = function() end, fsyncDirectory = function() end }
package.loaded["util"] = {
    splitFilePathName = function(p)
        local dir, name = p:match("^(.*)/([^/]+)$")
        return dir or "", name or p
    end,
}
package.loaded["fontlist"] = {
    getFontList = function() return { "./fonts/noto/NotoSansCJKsc-Regular.otf", "/mnt/us/fonts/LXGWWenKai-Regular.ttf" } end,
}
package.loaded["ui/font"] = {
    getFace = function(_, name, sz)
        return { orig_font = name, orig_size = sz or 24, size = Screen:scaleBySize(sz or 24) }
    end,
}
package.loaded["ui/size"] = {
    border = { default = 1, thick = 2, window = 2 },
    padding = { default = 5, large = 10 },
    radius = { default = 2, window = 7, button = 7 },
}
package.loaded["ui/geometry"] = Geom
package.loaded["ui/gesturerange"] = makeClass()
package.loaded["ui/time"] = {
    now = function() return fake_mono_ms end,
    since = function(t0) return fake_mono_ms - t0 end,
    ms = function(v) return v end,
}
local next_ticks = {}
local scheduled = {}
local broadcasted_events = {}
package.loaded["ui/uimanager"] = {
    show = function(_, w, refreshtype)
        shown_widgets[#shown_widgets + 1] = w
        if refreshtype then dirty_calls[#dirty_calls + 1] = { widget = w, mode = refreshtype } end
        if w.onShow then w:onShow() end
    end,
    close = function(_, w)
        if w.onCloseWidget then w:onCloseWidget() end
        for i = #shown_widgets, 1, -1 do
            if shown_widgets[i] == w then table.remove(shown_widgets, i); break end
        end
    end,
    setDirty = function(_, w, refreshtype)
        local mode = type(refreshtype) == "function" and select(1, refreshtype()) or refreshtype
        dirty_calls[#dirty_calls + 1] = { widget = w, mode = mode }
    end,
    nextTick = function(_, fn)
        next_ticks[#next_ticks + 1] = fn
    end,
    scheduleIn = function(_, seconds, fn) scheduled[fn] = seconds end,
    unschedule = function(_, fn) scheduled[fn] = nil end,
    broadcastEvent = function(_, ev)
        broadcasted_events[#broadcasted_events + 1] = ev
    end,
}
local function flushNextTicks()
    while #next_ticks > 0 do
        local fn = table.remove(next_ticks, 1)
        fn()
    end
end

local TextWidget = BaseWidget:extend{}
function TextWidget:getSize()
    local px = (self.face and self.face.size) or 24
    local nchars = math.max(1, math.floor(#(self.text or "") / 3))
    return Geom:new{ w = nchars * px, h = math.floor(px * 1.15) }
end

local TitleBar = BaseWidget:extend{}
function TitleBar:getHeight() return 120 end

local ImageWidget = BaseWidget:extend{}
function ImageWidget:init()
    local f = io.open(self.file, "rb")
    assert_true(f ~= nil, "icon file exists: " .. tostring(self.file))
    f:close()
    self.dimen = Geom:new{ w = self.width, h = self.height }
end

local Menu = BaseWidget:extend{}
function Menu:switchItemTable(title, items, _, _, subtitle)
    self.title = title; self.item_table = items; self.subtitle = subtitle
end
function Menu:onClose()
    package.loaded["ui/uimanager"]:close(self)
    if self.close_callback then self.close_callback() end
end

package.loaded["ui/widget/widget"] = BaseWidget
package.loaded["ui/widget/container/widgetcontainer"] = BaseWidget
package.loaded["ui/widget/container/inputcontainer"] = BaseWidget
package.loaded["ui/widget/container/framecontainer"] = BaseWidget
package.loaded["ui/widget/container/centercontainer"] = BaseWidget
package.loaded["ui/widget/container/leftcontainer"] = BaseWidget
package.loaded["ui/widget/horizontalgroup"] = BaseWidget
package.loaded["ui/widget/verticalgroup"] = BaseWidget
package.loaded["ui/widget/horizontalspan"] = BaseWidget
package.loaded["ui/widget/verticalspan"] = BaseWidget
local OverlapGroup = BaseWidget:extend{}
function OverlapGroup:getSize()
    local size = BaseWidget.getSize(self)
    return { w = size.w, h = size.h }
end
package.loaded["ui/widget/overlapgroup"] = OverlapGroup
package.loaded["ui/widget/textwidget"] = TextWidget
package.loaded["ui/widget/titlebar"] = TitleBar
package.loaded["ui/widget/imagewidget"] = ImageWidget
package.loaded["ui/widget/menu"] = Menu
package.loaded["ui/widget/buttondialog"] = BaseWidget
local InputDialog = BaseWidget:extend{}
function InputDialog:getInputText() return self.input end
function InputDialog:onShowKeyboard() self.keyboard_shown = true end
package.loaded["ui/widget/inputdialog"] = InputDialog
package.loaded["ui/widget/confirmbox"] = BaseWidget
package.loaded["ui/widget/infomessage"] = BaseWidget

-- Clean temp files
for _, p in ipairs({
    TOOLS_DIR .. "/shizi_progress.tsv",
    TOOLS_DIR .. "/shizi_progress.tsv.bak",
    TOOLS_DIR .. "/xiezi_progress.tsv",
    TOOLS_DIR .. "/xiezi_progress.tsv.bak",
    TOOLS_DIR .. "/shizi_standalone.flag",
}) do os.remove(p) end

local ShiziPlugin = dofile(PLUGIN_DIR .. "/main.lua")
ShiziPlugin.path = PLUGIN_DIR
local Cat = require("shizi_cat")
local FishingProgress = require("shizi_chase")

local function findWidget(root, matches)
    if matches(root) then return root end
    for _, child in ipairs(root) do
        local found = findWidget(child, matches)
        if found then return found end
    end
end

local function fishing(screen)
    return assert(findWidget(screen, function(w) return getmetatable(w) == FishingProgress end))
end

local function tapCatButton(screen, label)
    local button = findWidget(screen, function(w)
        return w.onTapCatAction and findWidget(w, function(child) return child.text == label end)
    end)
    assert_true(button ~= nil, "visible cat button " .. label)
    button:onTapCatAction()
end

local registered_menu = {}
local plugin = ShiziPlugin:new{
    ui = { menu = { registerToMainMenu = function() end } },
}
plugin:addToMainMenu(registered_menu)
assert_eq(registered_menu.shizi_practice.text, "二年级生字", "main menu title updated")

-- 4a. Top-level mode selector (一级分流页)
local before_d = #dirty_calls
plugin:showHome()
assert_true(plugin.home_screen ~= nil, "top-level mode selector opened")
assert_true(#dirty_calls > before_d and dirty_calls[#dirty_calls].mode == "flashui", "home screen triggers flashui")

local rect_count = 0
local mock_bb = { paintRect = function() rect_count = rect_count + 1 end }
plugin.home_screen:paintTo(mock_bb, 0, 0)
assert_true(rect_count > 10, "home screen painted decorative mini-grids")

-- Pet state, gesture coordinates and short e-ink animations.
local clock = os.time
local now = T0
local function testClock(t) return t and clock(t) or now end
os.time = testClock
do
    -- Older saves have no mood data. A visit must preserve both the last meal and stock.
    reader_settings.shizi_cat = { fish = 4, last_fed = T0 - 5400 }
    Cat.visit()
    assert_eq(Cat.status().satiety, 75, "old meal timestamp retained")
    assert_eq(Cat.status().fish, 4, "old basket retained")
    assert_eq(Cat.status().mood, 60, "default mood")
    assert_eq(Cat.status(T0 + 3600).mood, 55, "mood declines by five points an hour")
    assert_eq(Cat.status(T0 - 10000).satiety, 100, "clock rollback clamps satiety")
    assert_eq(Cat.status().level, 1, "existing pets start at level one")
    assert_eq(Cat.status().xp, 0, "no XP inferred from old fish balance")
    assert_eq(Cat.status().energy, 100, "existing pets start rested")
    assert_eq(Cat.status().name, "小猫", "default pet name")
    Cat.practice(0, 1, 1)
    assert_eq(Cat.status().xp, 1, "earn XP with the fish")
    assert_eq(Cat.status().fish, 14, "a one-card round also earns ten fish")
    assert_eq(Cat.status(T0 + 3600).mood, 55, "winning fish preserves mood and clock")
    assert_eq(Cat.status(T0 + 5399).hungry, false, "not hungry just before 3h")
    assert_true(Cat.feed(T0 + 5400), "can feed at 50%")
    assert_eq(Cat.status(T0 + 5400).satiety, 75, "partial meal adds 25 points")
    assert_eq(Cat.status(T0 + 5400).fish, 13, "one meal uses one fish")
    assert_eq(Cat.status(T0 + 5400).mood, 65, "meal boosts current mood by 12")
    for _, start in ipairs({ 0, 1, 24, 25, 50, 60, 74, 75, 76, 90, 99, 100 }) do
        reader_settings.shizi_cat = { fish = 4, last_fed = T0, plays_since_meal = 100-start }
        assert_eq(Cat.feed(), start < 100, "only full belly blocks feeding")
        local after = math.min(100, start+25)
        assert_eq(Cat.status().satiety, after, "feed at " .. start .. "%")
        assert_eq(Cat.status().fish, start < 100 and 3 or 4, "no wasted fish at 100%")
        assert_eq(Cat.status(T0 + 216).satiety, after-1, "digestion from partial meal")
    end
    reader_settings.shizi_cat = { fish = 5 }
    for i = 1, 4 do
        assert_true(Cat.feed(), "consecutive meals")
        assert_eq(Cat.status().satiety, i*25, "quarter increments from empty")
    end
    assert_eq(Cat.feed(), false, "already full")
    assert_eq(Cat.status().fish, 1, "no extra fish consumed")

    -- Do not treat the old variable cost as a count of one-point interactions.
    reader_settings.shizi_cat = { fish = 2, last_fed = T0, xp = 9, fatigue = 30, play_cost = 65 }
    assert_eq(Cat.status().satiety, 100, "ignore legacy play cost")
    assert_eq(Cat.play("butterfly"), false, "locked activity unavailable")
    assert_eq(Cat.status().energy, 70, "failed play costs nothing")
    assert_eq(Cat.status().satiety, 100, "locked skill does not spend satiety")
    for i = 1, 5 do
        assert_true(Cat.play("yarn"), "play before the next meal")
        assert_eq(Cat.status().satiety, 100 - i, "each yarn game costs one satiety point")
        assert_eq(Cat.status().energy, 70 - i * 6, "yarn costs six energy")
    end
    assert_eq(reader_settings.shizi_cat.play_cost, nil, "retired cost omitted on save")
    assert_eq(Cat.status(T0+215).refresh_in, 1, "play preserves original hunger clock")
    assert_eq(Cat.status(T0+216).satiety, 94, "digestion and play costs add up")
    Cat.rename("阿米")
    Cat.practice(0, 1, 2)
    assert_eq(Cat.status().satiety, 95, "renaming and earning XP preserve play count")
    now = T0 + 44 * 216
    assert_eq(Cat.status().satiety, 51, "still above the hunger threshold")
    assert_true(Cat.play("head"), "pat cat to reach the hunger threshold")
    assert_eq(Cat.status().satiety, 50, "one touch spends one satiety point")
    assert_eq(Cat.status().energy, 39, "petting spends one energy")
    assert_true(Cat.feed(), "can feed after playing")
    assert_eq(Cat.status().satiety, 75, "meal restores 25 after playing")
    assert_eq(Cat.status().energy, 39, "eating does not reset energy")
    assert_eq(Cat.status().fish, 1, "one meal spends exactly one fish")
    assert_eq(Cat.status(now+216).satiety, 74, "next meal has a fresh clock")
    Cat.sleep()
    assert_eq(Cat.play("head"), false, "no interaction while sleeping")
    assert_eq(Cat.status(now+210).satiety, 75, "sleep leaves satiety on its own clock")
    assert_eq(Cat.status(now+210).energy, 100, "sleep restores energy")
    now = T0
    reader_settings.shizi_cat = nil

    tapCatButton(plugin.home_screen, "我的小猫")
    local cat = plugin.cat_screen
    assert_true(cat and shown_widgets[#shown_widgets] == cat, "cat has its own full screen")
    assert_eq(Cat.status().fish, 1, "starter fish")
    assert_eq(Cat.status().satiety, 0, "hungry at first visit")
    local function hasText(label)
        return findWidget(cat, function(w) return w.text == label end) ~= nil
    end
    local function checkMeter(label, value)
        local row = findWidget(cat, function(w)
            return w[2] and w[2].value and findWidget(w[1], function(child) return child.text == label end)
        end)
        assert_true(row, label .. " meter visible")
        assert_eq(row[2].value, value, label .. " fill")
        assert_true(findWidget(row[3], function(w) return w.text == value .. "%" end), label .. " percentage")
    end
    checkMeter("饱食度", 0)
    checkMeter("心情", 60)
    checkMeter("体力", 100)
    tapCatButton(cat, "玩毛球")
    assert_true(cat.response:find("喂我", 1, true), "hungry kitten asks for its starter fish")
    assert_eq(Cat.status().energy, 100, "no energy spent when hungry")
    tapCatButton(cat, "喂小鱼")
    checkMeter("饱食度", 25)
    assert_true(hasText("去钓鱼"), "practice shortcut replaces empty basket feeding")
    -- Simulate an existing basket with exactly one fish left.
    reader_settings.shizi_cat.fish = 1
    reader_settings.shizi_cat.meal_satiety = 100
    cat.refresh_status()
    local function dialog() return shown_widgets[#shown_widgets] end
    tapCatButton(cat, "起名字")
    dialog().buttons[1][1].callback()
    assert_eq(Cat.status().name, "团团", "select a preset without a keyboard")
    tapCatButton(cat, "改名字")
    dialog().buttons[3][1].callback()
    local editor = dialog()
    assert_true(editor.keyboard_shown, "name editor opens keyboard")
    assert_eq(editor.input, "团团", "prefilled with current name")
    for _, invalid in ipairs({ " 　  ", "一二三四五六七", "小\n猫" }) do
        editor.input = invalid
        editor.buttons[1][2].callback()
        assert_eq(Cat.status().name, "团团", "invalid input keeps old name")
        assert_true(dialog().text:find("1～6", 1, true), "name error shown")
        package.loaded["ui/uimanager"]:close(dialog())
        assert_eq(dialog(), editor, "can correct invalid input")
    end
    editor.input = "　奶油芝士小猫  "
    editor.buttons[1][2].callback()
    assert_eq(Cat.status().name, "奶油芝士小猫", "six Chinese characters with trimmed spaces")
    assert_eq(dialog(), cat, "name editor closes on success")
    local function advance()
        local delay = scheduled[cat.advance_pose]
        assert_true(delay and delay > 0, "next pose scheduled")
        scheduled[cat.advance_pose] = nil
        cat.advance_pose()
        cat:paintTo(mock_bb, 0, 0)
    end
    local function tapAt(x, y)
        local picture = cat.picture
        local rect = picture.ges_events.TapCatAction[1].range()
        assert_eq(getmetatable(rect), Geom, "picture tap needs a Geom hitbox")
        rect.x, rect.y = 71, 168 -- simulate InputContainer:paintTo at nonzero origin
        picture:onTapCatAction(nil, { ges = "tap", pos = Geom:new{
            x = rect.x + math.floor(x * rect.w / 440),
            y = rect.y + math.floor(y * rect.h / 320),
        } })
    end

    tapCatButton(cat, "摸摸头")
    assert_eq(cat.portrait.action, "head", "head button starts a nod")
    checkMeter("体力", 99)
    checkMeter("饱食度", 99)
    assert_eq(Cat.status().mood, 76, "petting improves mood")
    local pat = cat.response
    tapAt(217, 56)
    assert_true(cat.response ~= pat, "repeat pats have varied responses")
    tapCatButton(cat, "玩毛球")
    checkMeter("饱食度", 97)
    checkMeter("心情", 90)
    checkMeter("体力", 92)
    cat:paintTo(mock_bb, 0, 0)
    assert_true(cat.portrait.images.yarn ~= nil, "yarn drawn")
    advance()
    assert_true(cat.portrait.second, "yarn moves across the screen")
    assert_eq(cat.portrait:pose().wave, 1, "first ball flies right")
    advance()
    assert_eq(cat.portrait.action, nil, "movement settles")
    assert_eq(scheduled[cat.advance_pose], nil, "no perpetual animation")
    tapAt(14, 16)
    assert_eq(cat.portrait.action, nil, "tapping blank space does nothing")
    assert_eq(Cat.status().mood, 90, "blank tap does not earn mood")
    assert_eq(Cat.status().energy, 92, "empty taps and animation frames have no cost")
    checkMeter("饱食度", 97)
    local zones = {
        {145, 44, "ear", -1}, {283, 44, "ear", 1}, {215, 64, "head"},
        {164, 110, "cheek", -1}, {277, 126, "cheek", 1}, {218, 131, "nose"},
        {217, 161, "chin"}, {217, 201, "bell"}, {218, 241, "belly"},
        {165, 266, "paw", -1}, {268, 270, "paw", 1}, {348, 226, "tail"},
    }
    for _, dimensions in ipairs({ { 1072,1448 }, { 800,600 } }) do
        screen_w, screen_h = unpack(dimensions)
        cat:onScreenResize()
        for _, zone in ipairs(zones) do
            tapAt(zone[1], zone[2])
            assert_eq(cat.portrait.action, zone[3], "tap zone " .. zone[3])
            assert_eq(cat.portrait.side, zone[4], "tap side " .. zone[3])
            cat:paintTo(mock_bb, 0, 0)
            advance()
            advance()
            assert_eq(scheduled[cat.advance_pose], nil, "returns to idle")
        end
    end
    assert_eq(Cat.status().mood, 100, "mood caps at 100")
    assert_eq(Cat.status().fish, 1, "petting never consumes fish")
    checkMeter("体力", 68)
    checkMeter("饱食度", 73)
    tapAt(172, 267)
    advance()
    tapAt(150, 193)
    assert_eq(cat.portrait.action, "paw", "raised paw follows the animation")
    assert_eq(cat.portrait.side, -1, "high five on the same side")
    tapCatButton(cat, "玩毛球")
    advance()
    assert_eq(cat.portrait:pose().wave, -1, "second ball flies left")
    tapAt(79, 177)
    assert_eq(cat.portrait.action, "yarn", "tap the flying ball to continue")
    checkMeter("饱食度", 69)
    checkMeter("体力", 54)
    assert_eq(cat.portrait:pose().wave, -1, "catch the ball on the left")
    advance()
    assert_eq(cat.portrait:pose().wave, 1, "bat it back to the right")
    advance()
    local meal_time = T0 + 3 * 3600
    now = meal_time
    cat.refresh_status()
    checkMeter("饱食度", 19)
    tapAt(90, 270)
    cat:paintTo(mock_bb, 0, 0)
    assert_eq(cat.portrait.action, "eat", "tap bowl to feed")
    assert_true(cat.portrait.images.fish ~= nil, "eating shows fish")
    advance()
    assert_true(cat.portrait.images.lick ~= nil, "licking after meal")
    assert_eq(Cat.status().fish, 0, "feeding uses one fish")
    assert_eq(Cat.status().satiety_label, "有点饿", "one fish adds 25 to 19")
    checkMeter("饱食度", 44)
    assert_eq(scheduled[cat.refresh_status], 216, "time to next percentage point")
    cat:onSuspend()
    assert_eq(next(scheduled), nil, "suspend cancels both timers")
    now = meal_time + 216
    cat:onResume()
    checkMeter("饱食度", 43)
    assert_eq(cat.portrait.action, nil, "resume stops animation")
    screen_w, screen_h = 1072, 1448
    cat:onClose()
    assert_eq(plugin.cat_screen, nil, "close returns to home")
    assert_eq(scheduled[cat.refresh_status], nil, "cat screen timer stops on close")
    tapCatButton(plugin.home_screen, "我的小猫")
    cat = plugin.cat_screen
    assert_eq(Cat.status().fish, 0, "reopening doesn't grant another starter fish")
    assert_eq(Cat.status().name, "奶油芝士小猫", "name persists")
    assert_eq(Cat.status().mood, 97, "mood persists")
    assert_eq(Cat.status().energy, 54, "energy cost persists after closing the screen")
    now = meal_time + 3 * 3600
    assert_true(scheduled[cat.refresh_status] ~= nil, "reopening restores scheduled refresh")
    cat.refresh_status()
    assert_true(hasText("0%") and hasText("肚子饿啦"), "partial meal digested after three hours")
    checkMeter("心情", 82)
    now = meal_time + 6 * 3600
    cat:onResume()
    assert_eq(Cat.status().satiety_label, "肚子饿啦", "hungry after six hours")
    checkMeter("饱食度", 0)
    assert_eq(scheduled[cat.refresh_status], 720, "only mood changes remain")
    now = T0 + 24 * 3600
    cat:onResume()
    assert_eq(Cat.status().mood, 0, "mood cannot go negative")
    assert_eq(scheduled[cat.refresh_status], 13*3600, "bedtime still scheduled with gauges at limits")
    tapAt(90, 270)
    assert_eq(Cat.status().fish, 0, "empty basket cannot go negative")
    assert_true(cat.response:find("鱼篓空", 1, true) ~= nil, "empty basket feedback")
    assert_eq(Cat.status().mood, 0, "failed feeding gives no bonus")
    tapCatButton(cat, "去钓鱼")
    assert_true(dialog().title:find("10 条鱼", 1, true), "practice shortcut explains ten-fish reward")
    dialog().buttons[2][1].callback()
    assert_eq(dialog(), cat, "can stay with cat instead of practicing")
    tapCatButton(cat, "摸摸头")
    assert_eq(cat.portrait.action, "head", "gentle contact still works on an empty stomach")
    checkMeter("饱食度", 0)

    local function tapTarget(id)
        for _, target in ipairs(cat.portrait:pose().targets) do
            if not id or id == target.id then
                tapAt(target.x + target.w / 2, target.y + target.h / 2)
                return
            end
        end
        error("Missing game target " .. tostring(id))
    end
    local function navigation()
        local rows = dialog().buttons
        return rows[#rows]
    end
    -- Legacy XP unlocks all eligible new games. Test both sides of every threshold.
    local saved_pet = reader_settings.shizi_cat
    local thresholds = { 10, 40, 100, 200, 260, 340, 440, 560, 700, 880, 1100, 1350, 1650, 2000,
        2350, 2700, 3050, 3400, 3750, 4150, 4550, 4950, 5350, 5750, 6200, 6650, 7100, 7550, 8000 }
    local steps = { 1, 1, 1, 1, 3, 1, 3, 2, 2, 3, 2, 2, 2, 2, 3, 3, 3, 2, 2, 3, 2, 2, 2, 3, 3, 2, 2, 3, 3 }
    assert_eq(#Cat.skills, #thresholds, "one new game per level")
    for i, threshold in ipairs(thresholds) do
        local skill = Cat.skills[i]
        local page, row = math.ceil(i / 4), (i-1) % 4 + 1
        reader_settings.shizi_cat = { name = "小雪", xp = threshold - 1, fish = 4, last_fed = now }
        assert_eq(Cat.status().level, i, "before threshold")
        assert_eq(Cat.status().next_skill, skill, "next unlock")
        assert_eq(Cat.play(skill.action), false, "locked skill rejected")
        tapCatButton(cat, "新本领")
        if row == 1 and page > 1 then navigation()[3].callback() end
        assert_eq(navigation()[1].enabled, page > 1, "previous page availability")
        assert_eq(navigation()[3].enabled, page < 8, "next page availability")
        assert_eq(dialog().buttons[row][1].enabled, false, "locked button")
        assert_true(dialog().buttons[row][1].text:find("再答对 1 字", 1, true), "distance to unlock")
        navigation()[2].callback()
        local notice = Cat.practice(0, 1, 2)
        assert_true(notice:find("小雪", 1, true) and notice:find(skill.label, 1, true), "named unlock notice")
        assert_eq(Cat.status().level, i+1, "at threshold")
        assert_eq(Cat.status().next_skill, Cat.skills[i+1], "next skill or nil at max level")
        tapCatButton(cat, "新本领")
        assert_true(dialog().title:find(page .. "/8 页", 1, true), "opens on newest unlock")
        if page > 1 then
            navigation()[1].callback()
            assert_true(dialog().title:find((page-1) .. "/8 页", 1, true), "navigate back to older games")
            navigation()[3].callback()
        end
        local button = dialog().buttons[row][1]
        assert_true(button.enabled, "unlocked button")
        button.callback()
        local game = cat.game
        assert_eq(game.action, skill.action, "correct skill from menu")
        assert_eq(cat.response, game.message, "skill instructions")
        cat:paintTo(mock_bb, 0, 0)
        advance()
        assert_eq(scheduled[cat.advance_pose], nil, "toy stays until tapped")
        cat:onScreenResize()
        advance()
        assert_eq(cat.game, game, "resize preserves the same game")
        for step = 1, steps[i] do
            tapTarget(game.slot)
            assert_eq(game.step, step, "target advances exactly one step")
            assert_eq(game.done, step == steps[i], "game length for " .. skill.action)
            if not game.done then advance() end
        end
        assert_eq(cat.portrait.action, skill.action .. "_done", "toy reacts to tap")
        assert_eq(cat.response, game.reply, "skill result")
        assert_eq(#cat.portrait:pose().targets, 0, "no active game targets after success")
        cat:paintTo(mock_bb, 0, 0)
        advance()
        advance()
        checkMeter("体力", 94)
        checkMeter("饱食度", 99)
        assert_eq(Cat.status().mood, 70, "one mood reward per round")
        assert_eq(Cat.status().fish, 4, "skills cost no fish")
        Cat.practice(1, 0, 2)
        assert_eq(Cat.status().level, i, "undo reverses level")
        assert_eq(Cat.play(skill.action), false, "undo locks skill again")
    end

    -- One full cycle of hide-and-seek, including misses and a trip out of the cat screen.
    reader_settings.shizi_cat = { name = "小雪", xp = 2000, fish = 4, last_fed = now }
    local places, backgrounds, clues = {}, {}, {}
    for turn = 1, 9 do
        screen_w, screen_h = unpack(turn % 2 == 0 and {800,600} or {1072,1448})
        if turn == 5 then
            cat:onClose()
            tapCatButton(plugin.home_screen, "我的小猫")
            cat = plugin.cat_screen
        end
        if turn == 1 or turn == 5 then cat:pet("hide") else tapCatButton(cat, "再玩一次") end
        local game = cat.game
        local place = game.places[game.slot]
        assert_true(not places[place[1]], "nine distinct hiding places")
        places[place[1]], backgrounds[game.background], clues[game.clue[1]] = true, true, true
        advance()
        assert_true(cat.portrait.images[game.clue[1]], "peek clue visible")
        tapAt(212, 32)
        assert_eq(game.step, 0, "ignore taps outside hiding places")
        local wrong = game.slot % 3 + 1
        tapTarget(wrong)
        advance()
        assert_true(cat.portrait.images[game.friends[wrong][1]], "wrong guess reveals a friend")
        tapAt(76 + 144 * (wrong - 1), 230)
        assert_eq(game.step, 1, "repeated miss ignored")
        cat:onSuspend()
        cat:onResume()
        advance()
        assert_eq(cat.game, game, "resume preserves the hiding place")
        tapTarget((game.slot+1) % 3 + 1)
        assert_true(cat.response:find(place[2], 1, true), "last hint names hiding place")
        tapTarget(game.slot)
        advance()
        assert_true(game.done and cat.portrait.images.peek, "kitten appears at the correct spot")
        advance()
        checkMeter("饱食度", 100-turn)
        checkMeter("体力", 100-6*turn)
    end
    assert_true(backgrounds.room and backgrounds.park and backgrounds.study, "three scenes")
    assert_true(clues.ears and clues.stripe and clues.wave, "three kinds of clue")
    tapCatButton(cat, "再玩一次")
    tapCatButton(cat, "结束游戏")
    assert_eq(cat.game, nil, "can leave without finishing")
    assert_eq(scheduled[cat.advance_pose], nil, "no animation left after exit")
    assert_eq(reader_settings.shizi_cat.skill_turns.hide, 10, "one turn per start")
    checkMeter("饱食度", 90)

    -- Taking turns with different toys must not skip any of their surprises.
    reader_settings.shizi_cat = { xp = 1720, fish = 7, last_fed = now }
    for turn, animal in ipairs({ "rabbit", "chick", "mouse" }) do
        cat:pet("magic")
        tapTarget()
        advance()
        assert_true(cat.portrait.images[animal], "different animal in the hat")
        cat:pet("treasure")
        tapTarget()
        tapTarget()
        advance()
        local prize = ({ "crown", "gem", "star" })[turn]
        assert_true(cat.portrait.images[prize], "different treasure in the chest")
    end
    assert_eq(Cat.status().xp, 1720, "old XP above the previous cap is preserved")
    assert_eq(Cat.status().level, 14, "previously banked XP counts toward the new levels")
    assert_eq(Cat.status().fish, 7, "treasure never changes the fish basket")
    cat:pet("kite")
    advance()
    assert_true(cat.portrait.images.kite, "first kite")
    tapTarget()
    tapCatButton(cat, "再玩一次")
    advance()
    assert_true(cat.portrait.images.fish_kite, "fish kite on replay")
    checkMeter("饱食度", 92)
    checkMeter("体力", 52)

    reader_settings.shizi_cat = { name = "小雪", xp = 8000, fish = 5, last_fed = now }
    for turn, tree in ipairs({ "apple_tree", "blossom_tree" }) do
        cat:pet("tree")
        for i, icon in ipairs({ "spade", "sapling", "can" }) do
            advance()
            assert_true(cat.portrait.images[icon], "tree tool visible: " .. icon)
            tapTarget(i)
        end
        advance()
        assert_true(cat.portrait.images[tree], "different trees on replay")
        checkMeter("饱食度", 100-turn)
        checkMeter("体力", 100-6*turn)
    end
    for i, image in ipairs({ "fish", "star", "tulip" }) do
        cat:pet("paint")
        tapTarget(1)
        tapTarget(i+1)
        advance()
        assert_true(cat.portrait.images[image], "painting follows child's choice")
    end
    for _, word in ipairs({ "forest", "bright", "rest" }) do
        cat:pet("word")
        tapTarget(2)
        tapTarget(1)
        advance()
        assert_true(cat.portrait.images["word_" .. word], "word cards can be tapped in either order")
    end

    -- A round that spends the last point of satiety can still be completed in any order.
    reader_settings.shizi_cat = { xp = 260, last_fed = now, plays_since_meal = 99 }
    cat:pet("bubbles")
    tapTarget(3)
    tapTarget(1)
    cat.refresh_status()
    assert_eq(#cat.portrait:pose().targets, 1, "popped bubbles stay gone after refresh")
    tapTarget(2)
    assert_true(cat.game.done, "can finish while hungry")
    assert_eq(Cat.play("bubbles"), false, "no new game while hungry")
    assert_eq(reader_settings.shizi_cat.skill_turns.bubbles, 1, "blocked play keeps the next variation")
    checkMeter("饱食度", 0)
    checkMeter("体力", 94)

    -- Fatigue, sleep and wake use wall time, including while the plugin is closed.
    reader_settings.shizi_cat = { xp = 8005, fish = 3, fatigue = 79, last_fed = now }
    tapCatButton(cat, "摸摸头")
    assert_true(Cat.status().tired, "tired at 20 energy")
    checkMeter("体力", 20)
    advance()
    advance()
    assert_true(cat.portrait.images.yawn ~= nil, "tired pet yawns")
    tapCatButton(cat, "玩毛球")
    assert_eq(cat.portrait.action, "yawn", "tired pet needs a nap before playing")
    assert_eq(Cat.play("magic"), false, "tired pet cannot perform")
    checkMeter("饱食度", 99)
    assert_eq(Cat.status().satiety, 99, "blocked play costs no satiety")
    checkMeter("体力", 20)
    tapCatButton(cat, "睡觉")
    cat:paintTo(mock_bb, 0, 0)
    assert_true(cat.portrait.images.nap and hasText("叫醒"), "sleeping illustration with wake button")
    assert_eq(scheduled[cat.refresh_status], 30, "timer until recovery step")
    tapAt(210, 120)
    assert_true(Cat.status().sleeping, "touching sleeping pet does not wake it")
    assert_eq(Cat.feed(), false, "no meals while asleep")
    assert_eq(Cat.play("head"), false, "no petting while asleep")
    assert_eq(Cat.sleep(), false, "cannot reset sleep by tapping twice")
    assert_eq(Cat.status(now-1).energy, 20, "clock rollback never decreases energy")
    assert_eq(Cat.status(now+29).energy, 20, "full interval required")
    now = now + 30
    cat.refresh_status()
    checkMeter("体力", 30)
    Cat.practice(0, 1, 1)
    assert_eq(Cat.status().xp, 8006, "XP still grows when sleeping at max level")
    assert_eq(Cat.status().fish, 13, "catch ten fish while sleeping")
    assert_eq(Cat.status().energy, 30, "saving XP cannot double recovery")
    now = now + 30
    tapCatButton(cat, "叫醒")
    assert_eq(Cat.status().sleeping, false, "wake early")
    assert_eq(Cat.status(now+600).energy, 40, "waking keeps partial recovery and stops timer")
    reader_settings.shizi_cat.fatigue = 99
    tapCatButton(cat, "摸摸头")
    assert_true(Cat.status().sleeping and hasText("叫醒"), "zero energy starts a nap")
    assert_eq(cat.portrait.expression, "nap", "automatic nap shows sleeping kitten")
    assert_eq(Cat.status().wake_in, 300, "five minute nap at zero energy")
    cat:onClose()
    local home = plugin.home_screen
    assert_eq(scheduled[home.refresh_after_nap], 300, "home needs one wake-up refresh only")
    home:onSuspend()
    assert_eq(next(scheduled), nil, "suspend clears home timer")
    assert_true(Cat.status(now+299).sleeping, "still asleep just before completion")
    now = now + 300
    home:onResume()
    assert_eq(home.showing_nap, false, "home updates after sleeping while suspended")
    assert_eq(scheduled[home.refresh_after_nap], Cat.status().change_in, "next bedtime scheduled")
    tapCatButton(plugin.home_screen, "我的小猫")
    cat = plugin.cat_screen
    assert_eq(Cat.status().energy, 100, "fully rested while closed")
    assert_true(not Cat.status().sleeping and hasText("睡觉"), "automatically awake")
    tapCatButton(cat, "玩毛球")
    assert_eq(Cat.status().energy, 94, "play uses restored energy after sleep")
    -- Use local civil time and cross both midnight and the end of the year.
    local daytime = now
    local bedtime = clock{year=2025, month=12, day=31, hour=21, min=0, sec=0}
    local morning = clock{year=2026, month=1, day=1, hour=7, min=0, sec=0}
    now = bedtime-1
    reader_settings.shizi_cat = { xp=2400, fish=5, fatigue=34, last_fed=now, name="团团" }
    cat:onClose()
    assert_eq(scheduled[home.refresh_after_nap], 1, "home refreshes at 21:00")
    tapCatButton(home, "我的小猫")
    cat = plugin.cat_screen
    cat:pet("tree")
    assert_true(cat.game and not Cat.status().night, "before 21:00 can play")
    assert_eq(scheduled[cat.refresh_status], 1, "bedtime preempts normal refresh")
    now = bedtime
    cat.refresh_status()
    assert_eq(cat.game, nil, "bedtime ends active round")
    assert_true(hasText("起床") and not hasText("叫醒"), "night wake button")
    assert_true(Cat.status().sleeping and Cat.status().night, "night begins at 21:00")
    assert_eq(Cat.status().wake_in, morning-bedtime, "next wake at 07:00")
    assert_eq(Cat.status().energy, 60, "no immediate energy bonus")
    assert_eq(Cat.status(now+30).energy, 70, "recovery during scheduled sleep")
    assert_eq(Cat.play("head"), false, "asleep at night")
    assert_eq(Cat.feed(), false, "no meals during sleep")
    assert_eq(Cat.status().fish, 5, "sleep does not waste food")
    now = bedtime+120
    cat.refresh_status()
    assert_eq(Cat.status().energy, 100, "energy is full")
    assert_true(Cat.status().sleeping, "full energy does not end night")
    Cat.practice(0, 1, 1)
    assert_eq(Cat.status().xp, 2401, "nighttime practice still earns XP")
    assert_eq(Cat.status().fish, 15, "nighttime practice still earns fish")
    now = clock{year=2025, month=12, day=31, hour=23, min=59, sec=32}
    local visit = now
    tapCatButton(cat, "起床")
    assert_true(hasText("睡觉") and not Cat.status().sleeping, "awake during night visit")
    assert_eq(Cat.status().change_in, 60, "one minute visit")
    assert_true(Cat.feed(), "can feed during night visit")
    cat:pet("tree")
    tapTarget(1)
    now = visit+20
    cat:onSuspend()
    now = visit+32
    cat:onResume()
    assert_eq(Cat.status().change_in, 28, "midnight and resume do not extend visit")
    assert_true(cat.game and cat.game.step == 1, "stay in round during temporary visit")
    assert_eq(Cat.wake(), false, "cannot extend active visit")
    cat:onClose()
    assert_eq(scheduled[home.refresh_after_nap], 28, "home tracks remaining visit")
    now = visit+59
    tapCatButton(home, "我的小猫")
    cat = plugin.cat_screen
    assert_eq(scheduled[cat.refresh_status], 1, "last awake second on reopening")
    now = visit+60
    cat.refresh_status()
    assert_true(Cat.status().sleeping and hasText("起床"), "back asleep at exactly one minute")
    assert_eq(Cat.status().energy, 94, "awake minute gives no energy")
    assert_eq(Cat.status(now+29).energy, 94, "night rest resumes after visit")
    assert_eq(Cat.status(now+30).energy, 100, "recovers after 30 seconds asleep")
    tapCatButton(cat, "起床")
    assert_eq(Cat.status().change_in, 60, "new visit has its own full minute")
    now = now+60
    cat.refresh_status()
    assert_true(Cat.status().sleeping, "repeat visit also ends")
    now = morning-1
    cat.refresh_status()
    assert_eq(scheduled[cat.refresh_status], 1, "last sleeping second")
    now = morning
    cat.refresh_status()
    assert_true(hasText("睡觉") and not Cat.status().sleeping and not Cat.status().night, "07:00 wake-up")
    assert_eq(Cat.status().energy, 100, "fully rested by morning")
    -- A visit or a deliberate return to bed shortly before dawn never extends bedtime.
    now = morning-20
    cat.refresh_status()
    tapCatButton(cat, "起床")
    assert_eq(Cat.status().change_in, 20, "07:00 overrides visit deadline")
    tapCatButton(cat, "喂小鱼")
    tapCatButton(cat, "玩毛球")
    assert_eq(Cat.status().energy, 94, "last-minute play costs energy")
    now = morning+42
    cat.refresh_status()
    assert_true(not Cat.status().sleeping, "no return to sleep after 07:00")
    assert_eq(Cat.status().energy, 94, "no sleep credit while awake at dawn")
    assert_eq(Cat.status(morning+86400).energy, 100, "recovers next night even with plugin closed")
    now = bedtime-5
    reader_settings.shizi_cat = { xp=2350, fatigue=90, last_fed=now }
    Cat.sleep()
    now = bedtime+290
    cat.refresh_status()
    assert_true(Cat.status().sleeping and hasText("起床"), "day nap becomes full night")
    tapCatButton(cat, "起床")
    tapCatButton(cat, "睡觉")
    assert_true(Cat.status().sleeping and hasText("起床"), "can end a visit early")
    now = daytime
    reader_settings.shizi_cat = saved_pet
    cat.refresh_status()
    tapCatButton(cat, "摸摸头")
    cat:onClose()
    assert_eq(scheduled[cat.advance_pose], nil, "closing during play cancels pose timer")
    assert_eq(scheduled[cat.refresh_status], nil, "closing during play cancels status timer")
end
os.time = clock

-- 4b. Enter 写字练习 -> Unit 1 -> Paper & Pencil Flip Flow!
plugin:showUnitMenu("xiezi")
assert_true(plugin.unit_menu ~= nil and plugin.active_mode == "xiezi", "xiezi unit menu opened")
assert_eq(#plugin.unit_menu.item_table, 11, "11 items on xiezi unit menu")
assert_eq(plugin.unit_menu.items_per_page, 6, "wider unit rows (6 per page)")
assert_eq(plugin.unit_menu.items_font_size, 24, "larger unit row font")

before_d = #dirty_calls
plugin:onUnitTap("xiezi", 1)
assert_true(plugin.card_screen ~= nil, "xiezi card screen opened")
assert_eq(plugin.card_screen.revealed, false, "starts in prompt (unrevealed) state")
assert_eq(dirty_calls[#dirty_calls].mode, "flashui", "xiezi card triggers flashui onShow")

-- Paint prompt stage
plugin.card_screen:paintTo(mock_bb, 0, 0)

-- Attempting to grade before revealing must be ignored!
fake_mono_ms = fake_mono_ms + 400
plugin.card_screen:handleAnswer(true)
assert_eq(plugin.card_screen.session.answered_steps, 0, "cannot grade before reveal")

-- Reveal answer!
fake_mono_ms = fake_mono_ms + 400
plugin.card_screen:handleReveal()
assert_eq(plugin.card_screen.revealed, true, "revealed after tapping 查看答案")
assert_eq(fishing(plugin.card_screen).cat_x, 0, "reveal does not advance the cat")
plugin.card_screen:paintTo(mock_bb, 0, 0)

-- Rapid accidental double-tap right after reveal (<300ms) must be debounced!
fake_mono_ms = fake_mono_ms + 80
plugin.card_screen:handleAnswer(true)
assert_eq(plugin.card_screen.session.answered_steps, 0, "rapid post-reveal tap debounced")

-- Grade ✓ 写对了 -> advances to next card & resets revealed=false!
fake_mono_ms = fake_mono_ms + 400
plugin.card_screen:handleAnswer(true)
assert_eq(plugin.card_screen.session.answered_steps, 1, "graded 1st xiezi card")
local after_correct = fishing(plugin.card_screen)
assert_true(after_correct.cat_x > 0, "writing success moves the cat")
assert_eq(plugin.card_screen.revealed, false, "next card starts hidden again")

-- Reveal & grade ✕ 没写对 -> schedules retry & persists only to xiezi_progress!
fake_mono_ms = fake_mono_ms + 400
plugin.card_screen:handleReveal()
fake_mono_ms = fake_mono_ms + 400
plugin.card_screen:handleAnswer(false)
assert_eq(plugin.card_screen.session.answered_steps, 2, "graded 2nd xiezi card as missed")
local after_miss = fishing(plugin.card_screen)
assert_eq(after_miss.cat_x, after_correct.cat_x, "miss plus retry keeps the cat in place")
assert_eq(after_miss.cat_icon.file, after_correct.cat_icon.file, "no walking pose on miss")
assert_eq(after_miss.fish_x, after_correct.fish_x, "fish stays put on miss")
assert_eq(next(plugin.records.shizi), nil, "shizi records untouched by xiezi practice")
assert_true(next(plugin.records.xiezi) ~= nil, "xiezi records updated")

-- Undo in xiezi resets back to hidden prompt of previous card
plugin.card_screen:handleUndo()
assert_eq(plugin.card_screen.session.answered_steps, 1, "xiezi undo worked")
assert_eq(plugin.card_screen.revealed, false, "xiezi undo returns to prompt state")

-- Test landscape resize, menus, word list, stats, close
screen_w, screen_h = 1448, 1072
plugin.card_screen:onScreenResize()
plugin.card_screen:paintTo(mock_bb, 0, 0)
screen_w, screen_h = 1072, 1448

plugin.card_screen:showSessionMenu()
plugin:showWordList("xiezi", "写字 · 第一单元字表", XieziData.getItems(1))
plugin:showStats("xiezi")
plugin:showStats(nil)
plugin:showSettingsDialog("xiezi")
plugin:showSettingsDialog(nil)
plugin:showFontPicker()

before_d = #dirty_calls
plugin.card_screen:closeScreen()
assert_eq(plugin.card_screen, nil, "xiezi card screen closed")
assert_true(#dirty_calls > before_d, "close triggered refresh")
plugin.unit_menu:onClose()
assert_eq(plugin.unit_menu, nil, "returned from xiezi unit menu to home screen")

-- 4c. Enter 识字练习 -> Unit 1 -> verify two-step reveal-pinyin flow & isolation!
plugin:showUnitMenu("shizi")
assert_eq(plugin.active_mode, "shizi", "switched to shizi unit menu")
plugin:onUnitTap("shizi", 1)
assert_true(plugin.card_screen ~= nil, "shizi card screen opened")
assert_eq(plugin.card_screen.revealed, false, "shizi starts unrevealed (no pinyin)")
plugin.card_screen:paintTo(mock_bb, 0, 0)
-- Grading before revealing must be ignored
fake_mono_ms = fake_mono_ms + 400
plugin.card_screen:handleAnswer(true)
assert_eq(plugin.card_screen.session.answered_steps, 0, "shizi cannot grade before reveal")
-- Reveal answer (shows correct pinyin)
fake_mono_ms = fake_mono_ms + 400
plugin.card_screen:handleReveal()
assert_eq(plugin.card_screen.revealed, true, "shizi revealed after tapping 查看答案")
plugin.card_screen:paintTo(mock_bb, 0, 0)
-- Rapid post-reveal tap (<300ms) debounced
fake_mono_ms = fake_mono_ms + 80
plugin.card_screen:handleAnswer(true)
assert_eq(plugin.card_screen.session.answered_steps, 0, "shizi rapid post-reveal tap debounced")
-- Grade ✓ 认识 -> advances and resets revealed=false
fake_mono_ms = fake_mono_ms + 400
plugin.card_screen:handleAnswer(true)
assert_eq(plugin.card_screen.session.answered_steps, 1, "shizi graded 1st card")
assert_true(fishing(plugin.card_screen).cat_x > 0, "reading success moves the cat")
assert_eq(plugin.card_screen.revealed, false, "shizi next card starts hidden again")
assert_true(next(plugin.records.shizi) ~= nil, "shizi records saved independently")
-- Undo resets revealed=false
plugin.card_screen:handleUndo()
assert_eq(plugin.card_screen.session.answered_steps, 0, "shizi undo worked")
assert_eq(fishing(plugin.card_screen).cat_x, 0, "undo takes back the step")
assert_eq(plugin.card_screen.revealed, false, "shizi undo resets revealed=false")
-- Re-grade cleanly
fake_mono_ms = fake_mono_ms + 400
plugin.card_screen:handleReveal()
fake_mono_ms = fake_mono_ms + 400
plugin.card_screen:handleAnswer(true)
plugin.card_screen:closeScreen()
plugin.unit_menu:onClose()
-- Test frontlight control in settings
assert_eq(plugin:getFrontlightLabel(), "调节背光亮度（当前 10 / 24）", "frontlight label shows current level")
plugin:openFrontlightDialog()
assert_eq(light_dialog_opened, 1, "Device:showLightDialog called")
fake_fl_level = 0
assert_eq(plugin:getFrontlightLabel(), "调节背光亮度（已关闭）", "frontlight label when off")
fake_fl_level = 10

-- Closing home screen via confirmClose pops up ConfirmBox and waits for confirmation
local before_shown = #shown_widgets
plugin.home_screen:confirmClose()
assert_true(plugin.home_screen ~= nil, "home screen stays open before confirm")
assert_eq(#shown_widgets, before_shown + 1, "ConfirmBox shown on exit")
local confirm_box = shown_widgets[#shown_widgets]
assert_true(confirm_box.text:find("确定要退出", 1, true) ~= nil, "confirm box asks exit confirmation")
confirm_box.ok_callback()
assert_eq(plugin.home_screen, nil, "home screen closed cleanly after confirm")
assert_eq(#broadcasted_events, 0, "normal mode closing does NOT exit KOReader")

-- 4d. Standalone Launch Mode (via ShengZi.sh flag file)
local flag_file = TOOLS_DIR .. "/shizi_standalone.flag"
local ff = io.open(flag_file, "wb")
ff:write("1\n")
ff:close()

local sa_plugin = ShiziPlugin:new{
    ui = { menu = { registerToMainMenu = function() end } },
}
assert_eq(sa_plugin.standalone_mode, true, "standalone flag detected")
assert_eq(io.open(flag_file, "rb"), nil, "standalone flag consumed immediately")
assert_eq(#next_ticks, 1, "auto-launch scheduled via nextTick")
flushNextTicks()
assert_true(sa_plugin.home_screen ~= nil, "standalone auto-opened home screen")
assert_eq(sa_plugin.home_screen.standalone_mode, true, "home screen knows standalone mode")
-- Settings menu in standalone mode works cleanly
sa_plugin:showSettingsDialog(nil)
-- Tapping close in standalone mode shows confirmation first, then exits on confirm
sa_plugin.home_screen:confirmClose()
assert_true(sa_plugin.home_screen ~= nil, "standalone stays open until confirmed")
local sa_confirm = shown_widgets[#shown_widgets]
assert_true(sa_confirm.text:find("Kindle 主页", 1, true) ~= nil, "standalone confirm mentions Kindle home")
local dirty_before_exit = #dirty_calls
sa_confirm.ok_callback()
assert_eq(#dirty_calls, dirty_before_exit, "standalone exit suppresses FM flash refresh")
flushNextTicks()
assert_eq(#broadcasted_events, 1, "standalone exit broadcasts Exit event")
assert_eq(broadcasted_events[1].name, "Exit", "broadcasted event is Exit")
assert_eq(sa_plugin.standalone_mode, false, "standalone_mode cleared")

-- 4e. End-to-end fishing, with a fixed goal and an undoable shared reward.
now = T0 + 24 * 3600
os.time = testClock
plugin:showHome()
local function grade(screen, known)
    fake_mono_ms = fake_mono_ms + 400
    screen:handleReveal()
    fake_mono_ms = fake_mono_ms + 400
    screen:handleAnswer(known)
    return fishing(screen)
end

reader_settings.shizi_cat.xp = 6
for _, mode in ipairs({ "shizi", "xiezi" }) do
    local items = plugin:getAllItems(mode)
    local stock = Cat.status().fish
    local xp = Cat.status().xp
    plugin:launchSession(mode, "钓鱼", { items[1], items[2] }, "all_unit")
    local screen = plugin.card_screen
    local start = fishing(screen)
    assert_eq(start.cat_x, 0, "cat starts at left")
    assert_true(start:getCaption():find("10 条鱼", 1, true), "starting caption offers ten fish")
    assert_eq(start.fish_x + start.fish_w, start.width, "fish at right edge")
    local halfway = grade(screen, true)
    assert_eq(Cat.status().xp, xp + 1, mode .. " correct contributes XP")
    assert_true(halfway.cat_x > 0, "one correct answer advances the cat")
    assert_true(halfway.cat_icon.file ~= start.cat_icon.file, "correct changes walking pose")
    for i = 1, 2 do
        local miss = grade(screen, false)
        assert_eq(miss.cat_x, halfway.cat_x, "miss cannot move cat forward or backward")
        assert_eq(miss.total, 2, "retries do not change fishing target")
        assert_eq(miss.fish_x, start.fish_x, "fish stays at same x")
        assert_eq(miss.fish_icon.file, start.fish_icon.file, "fish image is fixed")
    end
    local failed = grade(screen, false)
    assert_eq(Cat.status().xp, xp + 1, "misses award no XP")
    assert_true(failed.finished, "retry limit reached")
    assert_eq(failed.cat_x, halfway.cat_x, "no automatic catch at summary")
    assert_true(not failed:getCaption():find("钓到", 1, true), "no false success caption")
    assert_eq(Cat.status().fish, stock, "no reward on unfinished catch")
    screen:handleUndo()
    local caught = grade(screen, true)
    assert_eq(caught.done, 2, "retry success advances exactly once")
    assert_eq(caught.fish_x, start.fish_x, "fish never moves, even after catch")
    assert_true(caught.cat_x + caught.cat_w >= caught.fish_x, "rod reaches fish")
    assert_true(caught:getCaption():find("钓到 10 条鱼", 1, true), "ten-fish catch caption")
    if mode == "xiezi" then
        assert_true(caught:getCaption():find("追蝴蝶", 1, true), "level up on a shared catch")
    end
    screen:paintTo(mock_bb, 0, 0)
    screen:onScreenResize()
    assert_eq(Cat.status().fish, stock + 10, "ten fish after catch and repaint")
    assert_eq(Cat.status().xp, xp + 2, "retry awards XP only once across redraw")
    screen:handleUndo()
    assert_eq(fishing(screen).cat_x, halfway.cat_x, "undo retry restores cat")
    assert_eq(Cat.status().fish, stock, "undo reverses reward")
    assert_eq(Cat.status().xp, xp + 1, "undo reverses XP")
    assert_eq(screen.level_notice, nil, "undo clears upgrade message")
    grade(screen, true)
    screen:closeScreen()
    assert_eq(Cat.status().fish, stock + 10, "no duplicate reward after regrade")
    assert_eq(Cat.status().xp, xp + 2, "no duplicate XP after regrade")
end

tapCatButton(plugin.home_screen, "我的小猫")
assert_eq(Cat.status().fish, 20, "reading and writing each add ten to the shared basket")
assert_eq(Cat.status().xp, 10, "reading and writing share XP")
assert_eq(Cat.status().level, 2, "level unlocked by combined practice")
tapCatButton(plugin.cat_screen, "喂小鱼")
now = now + 3600
tapCatButton(plugin.cat_screen, "喂小鱼")
assert_eq(Cat.status().fish, 18, "one fish per feeding")
assert_eq(Cat.status().satiety, 34, "two fish less one hour of digestion")
plugin.cat_screen:onClose()

-- 4f. Play, reach zero satiety, earn ten fish via each shortcut, then feed one.
for i, mode in ipairs({ "shizi", "xiezi" }) do
    reader_settings.shizi_cat = { name = "奶糖", xp = 10, fish = 0, last_fed = now - 216 }
    tapCatButton(plugin.home_screen, "我的小猫")
    local pet = plugin.cat_screen
    for _ = 1, 10 do tapCatButton(pet, "玩毛球") end
    assert_eq(Cat.status().satiety, 89, "ten games reduce partial satiety by ten")
    assert_eq(Cat.status().energy, 40, "ten games spend sixty energy")
    now = now + 88 * 216
    pet.refresh_status()
    assert_eq(Cat.status().satiety, 1, "one point left before playing")
    tapCatButton(pet, "玩毛球")
    assert_eq(Cat.status().satiety, 0, "last game uses the final point")
    assert_true(pet.response:find("钓鱼", 1, true), "last game suggests fishing")
    tapCatButton(pet, "玩毛球")
    assert_true(pet.response:find("钓鱼", 1, true), "hungry pet suggests fishing")
    assert_eq(Cat.status().energy, 34, "blocked play spends no energy")
    tapCatButton(pet, "新本领")
    local skills = shown_widgets[#shown_widgets]
    assert_eq(skills.buttons[1][1].enabled, false, "even unlocked games wait for food")
    skills.buttons[#skills.buttons][2].callback()
    tapCatButton(pet, "去钓鱼")
    shown_widgets[#shown_widgets].buttons[1][i].callback()
    assert_eq(plugin.active_mode, mode, "practice mode chosen")
    assert_eq(plugin.cat_screen, nil, "practice closes the pet page")
    assert_eq(next(scheduled), nil, "no pet timers in unit menu")
    plugin.unit_menu:onMenuSelect(plugin.unit_menu.item_table[4])
    local screen = plugin.card_screen
    for _ = 1, screen.session.initial_total do grade(screen, true) end
    assert_true(screen.session:isFinished(), "complete an actual unit")
    screen:closeScreen()
    plugin.unit_menu:onClose()
    tapCatButton(plugin.home_screen, "我的小猫")
    assert_eq(Cat.status().fish, 10, "earn ten fish on the selected route")
    assert_eq(Cat.status().satiety, 0, "practicing does not feed the cat")
    tapCatButton(plugin.cat_screen, "喂小鱼")
    assert_eq(Cat.status().satiety, 25, "earned fish adds a quarter")
    assert_eq(Cat.status().fish, 9, "feeding uses one of the ten earned fish")
    tapCatButton(plugin.cat_screen, "玩毛球")
    assert_eq(Cat.status().satiety, 24, "play count resets after feeding")
    assert_eq(Cat.status().energy, 28, "play resumes after feeding")
    plugin.cat_screen:onClose()
end
plugin.home_screen:closeScreen()
assert_eq(next(scheduled), nil, "all pet callbacks removed")
os.time = clock

-- Cleanup temp files
for _, p in ipairs({
    TOOLS_DIR .. "/shizi_progress.tsv",
    TOOLS_DIR .. "/shizi_progress.tsv.bak",
    TOOLS_DIR .. "/xiezi_progress.tsv",
    TOOLS_DIR .. "/xiezi_progress.tsv.bak",
    TOOLS_DIR .. "/shizi_standalone.flag",
}) do os.remove(p) end

print(string.format("[PASS] 4. Full dual-mode KOReader smoke test verified (%d assertions passed!)", passed))
