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
local T0 = 1765000000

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
assert_eq(sess:undo(), true, "undo succeeds")
assert_eq(#sess.queue, 5, "queue shrunk back to 5")
assert_eq(s_recs[s_items[1].id], nil, "record restored to nil")

sess:answer(false, T0 + 10)
sess:answer(true, T0 + 11)
sess:answer(true, T0 + 12)
sess:answer(true, T0 + 13)
assert_eq(sess:current().item.id, s_items[1].id, "missed char returns after 3 cards")
sess:answer(true, T0 + 14)
assert_eq(s_recs[s_items[1].id].stage, 1, "recalled -> stage 1")
sess:answer(true, T0 + 15)
assert_eq(sess:isFinished(), true, "session finished")
local sum = sess:summary()
assert_eq(sum.total_unique, 5, "unique=5")
assert_eq(sum.first_try_know, 4, "know=4")
assert_eq(sum.first_try_unknow, 1, "unknow=1")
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
package.loaded["ui/widget/overlapgroup"] = BaseWidget
package.loaded["ui/widget/textwidget"] = TextWidget
package.loaded["ui/widget/titlebar"] = TitleBar
package.loaded["ui/widget/imagewidget"] = ImageWidget
package.loaded["ui/widget/menu"] = Menu
package.loaded["ui/widget/buttondialog"] = BaseWidget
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

-- Test landscape resize on home screen
screen_w, screen_h = 1448, 1072
plugin.home_screen:onScreenResize()
plugin.home_screen:paintTo(mock_bb, 0, 0)
screen_w, screen_h = 1072, 1448
plugin.home_screen:onScreenResize()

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
plugin.card_screen:paintTo(mock_bb, 0, 0)

-- Rapid accidental double-tap right after reveal (<300ms) must be debounced!
fake_mono_ms = fake_mono_ms + 80
plugin.card_screen:handleAnswer(true)
assert_eq(plugin.card_screen.session.answered_steps, 0, "rapid post-reveal tap debounced")

-- Grade ✓ 写对了 -> advances to next card & resets revealed=false!
fake_mono_ms = fake_mono_ms + 400
plugin.card_screen:handleAnswer(true)
assert_eq(plugin.card_screen.session.answered_steps, 1, "graded 1st xiezi card")
assert_eq(plugin.card_screen.revealed, false, "next card starts hidden again")

-- Reveal & grade ✕ 没写对 -> schedules retry & persists only to xiezi_progress!
fake_mono_ms = fake_mono_ms + 400
plugin.card_screen:handleReveal()
fake_mono_ms = fake_mono_ms + 400
plugin.card_screen:handleAnswer(false)
assert_eq(plugin.card_screen.session.answered_steps, 2, "graded 2nd xiezi card as missed")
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
assert_eq(plugin.card_screen.revealed, false, "shizi next card starts hidden again")
assert_true(next(plugin.records.shizi) ~= nil, "shizi records saved independently")
-- Undo resets revealed=false
plugin.card_screen:handleUndo()
assert_eq(plugin.card_screen.session.answered_steps, 0, "shizi undo worked")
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

-- 4e. Cat Chasing Mouse Progress Widget verification
local CatMouse = require("shizi_chase")
local cm_start = CatMouse:new{
    width = 976, height = 128, done = 0, total = 20, remaining = 20,
    step = 0, finished = false, plugin_path = PLUGIN_DIR,
}
local cm_mid = CatMouse:new{
    width = 976, height = 128, done = 10, total = 20, remaining = 10,
    step = 1, finished = false, plugin_path = PLUGIN_DIR,
}
local cm_near = CatMouse:new{
    width = 976, height = 128, done = 19, total = 20, remaining = 1,
    step = 2, finished = false, plugin_path = PLUGIN_DIR,
}
local cm_done = CatMouse:new{
    width = 976, height = 128, done = 20, total = 20, remaining = 0,
    step = 3, finished = true, plugin_path = PLUGIN_DIR,
}
assert_eq(cm_start.cat_x, 0, "cat starts at left edge")
assert_true(cm_start.mouse_x > cm_start.cat_x + cm_start.cat_w, "mouse starts ahead of cat")
assert_true(cm_mid.cat_x > cm_start.cat_x, "cat advances with progress")
assert_true(cm_mid.mouse_x > cm_start.mouse_x, "mouse runs forward too")
local gap_start = cm_start.mouse_x - (cm_start.cat_x + cm_start.cat_w)
local gap_mid = cm_mid.mouse_x - (cm_mid.cat_x + cm_mid.cat_w)
local gap_near = cm_near.mouse_x - (cm_near.cat_x + cm_near.cat_w)
assert_true(gap_mid < gap_start, "gap narrows from start to mid")
assert_true(gap_near < gap_mid, "gap narrows further near finish")
assert_true(cm_done.cat_x + cm_done.cat_w >= cm_done.mouse_x, "cat catches mouse at 100%")
assert_true(cm_start.cat_icon.file:find("shizi_cat_1.svg", 1, true) ~= nil, "even step uses cat_1")
assert_true(cm_mid.cat_icon.file:find("shizi_cat_2.svg", 1, true) ~= nil, "odd step uses cat_2")
assert_true(cm_near:getCaption():find("最后 1 个字", 1, true) ~= nil, "last card caption")
assert_true(cm_done:getCaption():find("抓到小老鼠", 1, true) ~= nil, "finished caption")
for _, w in ipairs({ cm_start, cm_mid, cm_near, cm_done }) do
    w:paintTo(mock_bb, 48, 900)
    w:free()
end

-- Cleanup temp files
for _, p in ipairs({
    TOOLS_DIR .. "/shizi_progress.tsv",
    TOOLS_DIR .. "/shizi_progress.tsv.bak",
    TOOLS_DIR .. "/xiezi_progress.tsv",
    TOOLS_DIR .. "/xiezi_progress.tsv.bak",
    TOOLS_DIR .. "/shizi_standalone.flag",
}) do os.remove(p) end

print(string.format("[PASS] 4. Full dual-mode KOReader smoke test verified (%d assertions passed!)", passed))
