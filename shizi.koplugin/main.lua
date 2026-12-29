-- 二年级生字练习插件（KOReader）：识字表（460字）+ 写字表（250字，纸笔翻面核对）
-- 一级分流页 -> 识字练习 / 写字练习 -> 按单元练习 & 独立艾宾浩斯记忆曲线强化

local ButtonDialog = require("ui/widget/buttondialog")
local ConfirmBox = require("ui/widget/confirmbox")
local DataStorage = require("datastorage")
local Device = require("device")
local Dispatcher = require("dispatcher")
local Event = require("ui/event")
local FontList = require("fontlist")
local InfoMessage = require("ui/widget/infomessage")
local Menu = require("ui/widget/menu")
local UIManager = require("ui/uimanager")
local WidgetContainer = require("ui/widget/container/widgetcontainer")
local ffiUtil = require("ffi/util")
local util = require("util")

local ShiziData = require("shizi_data")
local XieziData = require("xiezi_data")
local ShiziSRS = require("shizi_srs")
local ShiziStorage = require("shizi_storage")
local ShiziHomeScreen = require("shizi_home")
local Cat = require("shizi_cat")
local CatScreen = require("shizi_cat_screen")
local ShiziCardScreen = require("shizi_card")
local XieziCardScreen = require("xiezi_card")

local PREFS_KEY = "shizi_plugin_prefs"

local MODE_META = {
    shizi = {
        label = "识字练习",
        short = "识字",
        data = ShiziData,
        storage_file = "/shizi_progress.tsv",
        card_screen = ShiziCardScreen,
    },
    xiezi = {
        label = "写字练习",
        short = "写字",
        data = XieziData,
        storage_file = "/xiezi_progress.tsv",
        card_screen = XieziCardScreen,
    },
}

local ShiziPlugin = WidgetContainer:extend{
    name = "shizi",
    is_doc_only = false,
}

local function loadPrefs()
    local saved = G_reader_settings:readSetting(PREFS_KEY) or {}
    return {
        shuffle_new = saved.shuffle_new == true,
        include_poly = saved.include_poly == true,
        show_grid = saved.show_grid ~= false,
        font_name = saved.font_name or nil,
    }
end

local function savePrefs(prefs)
    G_reader_settings:saveSetting(PREFS_KEY, {
        shuffle_new = prefs.shuffle_new == true,
        include_poly = prefs.include_poly == true,
        show_grid = prefs.show_grid ~= false,
        font_name = prefs.font_name,
    })
end

function ShiziPlugin:init()
    self.prefs = loadPrefs()
    local settings_dir = DataStorage:getSettingsDir()
    self.stores = {
        shizi = ShiziStorage.new(
            settings_dir .. MODE_META.shizi.storage_file,
            ffiUtil.fsyncOpenedFile,
            ffiUtil.fsyncDirectory
        ),
        xiezi = ShiziStorage.new(
            settings_dir .. MODE_META.xiezi.storage_file,
            ffiUtil.fsyncOpenedFile,
            ffiUtil.fsyncDirectory
        ),
    }
    self.records = { shizi = nil, xiezi = nil }
    self.home_screen = nil
    self.cat_screen = nil
    self.unit_menu = nil
    self.active_mode = nil
    self.card_screen = nil
    self.standalone_mode = false
    self.standalone_flag_path = settings_dir .. "/shizi_standalone.flag"
    self.ui.menu:registerToMainMenu(self)
    self:onDispatcherRegisterActions()

    if self:consumeStandaloneFlag() then
        self.standalone_mode = true
        UIManager:nextTick(function()
            self:showHome()
        end)
    end
end

function ShiziPlugin:consumeStandaloneFlag()
    local f = io.open(self.standalone_flag_path, "rb")
    if not f then
        return false
    end
    f:close()
    os.remove(self.standalone_flag_path)
    return true
end

function ShiziPlugin:onDispatcherRegisterActions()
    Dispatcher:registerAction("shizi_open", {
        category = "none",
        event = "ShiziOpen",
        title = "打开二年级生字",
        general = true,
    })
end

function ShiziPlugin:addToMainMenu(menu_items)
    menu_items.shizi_practice = {
        text = "二年级生字",
        sorting_hint = "more_tools",
        callback = function()
            self:showHome()
        end,
    }
end

function ShiziPlugin:onShiziOpen()
    self:showHome()
    return true
end

function ShiziPlugin:message(text)
    UIManager:show(InfoMessage:new{ text = text })
end

function ShiziPlugin:ensureLoaded(mode)
    if mode then
        local recs, recovered = self.stores[mode]:load(mode)
        if not recs then
            self:message(recovered)
            return false
        end
        self.records[mode] = recs
        if recovered then
            self:message(string.format("已从备份恢复%s学习进度。", MODE_META[mode].short))
        end
        return true
    end
    return self:ensureLoaded("shizi") and self:ensureLoaded("xiezi")
end

function ShiziPlugin:saveProgress(mode)
    if not self.records[mode] then
        return false
    end
    local ok, err = self.stores[mode]:save(self.records[mode], mode)
    if not ok then
        self:message(string.format("保存%s进度失败：\n%s",
            MODE_META[mode].short, tostring(err or "请检查剩余空间")))
        return false
    end
    return true
end

function ShiziPlugin:getAllItems(mode)
    if mode == "xiezi" then
        return XieziData.getItems(nil)
    end
    return ShiziData.getItems(nil, self.prefs.include_poly)
end

function ShiziPlugin:getUnitItems(mode, unit_id)
    if mode == "xiezi" then
        return XieziData.getItems(unit_id)
    end
    return ShiziData.getItems(unit_id, self.prefs.include_poly)
end

function ShiziPlugin:getUnit(mode, unit_id)
    return MODE_META[mode].data.getUnit(unit_id)
end

function ShiziPlugin:getUnits(mode)
    return MODE_META[mode].data.units
end

-- ============================================================
-- Level 1: Top-level Mode Selector Screen (一级分流页)
-- ============================================================
function ShiziPlugin:showHome()
    if self.home_screen then
        return
    end
    if not self:ensureLoaded() then
        return
    end

    local home
    home = ShiziHomeScreen:new{
        is_covered = function() return self.cat_screen or self.unit_menu end,
        prefs = self.prefs,
        plugin_path = self.path,
        standalone_mode = self.standalone_mode,
        get_summary = function()
            local now = os.time()
            return {
                shizi = ShiziSRS.computeStats(self:getAllItems("shizi"), self.records.shizi, now),
                xiezi = ShiziSRS.computeStats(self:getAllItems("xiezi"), self.records.xiezi, now),
            }
        end,
        on_select_shizi = function()
            self:showUnitMenu("shizi")
        end,
        on_select_xiezi = function()
            self:showUnitMenu("xiezi")
        end,
        on_open_cat = function()
            self:showCat()
        end,
        on_open_settings = function()
            self:showSettingsDialog(nil)
        end,
        on_close = function()
            if self.home_screen == home then
                self.home_screen = nil
            end
            if self.standalone_mode then
                self.standalone_mode = false
                UIManager:nextTick(function()
                    UIManager:broadcastEvent(Event:new("Exit"))
                end)
            end
        end,
    }
    self.home_screen = home
    UIManager:show(home)
end

function ShiziPlugin:refreshHomeScreen()
    if self.home_screen then
        self.home_screen:refresh()
    end
end

function ShiziPlugin:showCat()
    if self.cat_screen then return end
    if self.home_screen then self.home_screen:stopPetTimer() end
    self.cat_screen = CatScreen:new{
        plugin_path = self.path,
        on_practice = function(mode) self:showUnitMenu(mode) end,
        on_close = function()
            self.cat_screen = nil
            self:refreshHomeScreen()
        end,
    }
    UIManager:show(self.cat_screen)
end

-- ============================================================
-- Level 2: Unit Selection Menu for a Mode (识字 / 写字)
-- ============================================================
function ShiziPlugin:modeSubtitle(mode)
    local now = os.time()
    local s = ShiziSRS.computeStats(self:getAllItems(mode), self.records[mode], now)
    return string.format("已学 %d / %d 字  ·  今日待复习 %d  ·  已掌握 %d",
        s.seen_count, s.total, s.due_count, s.mastered_count)
end

local function formatUnitMandatory(stats)
    if stats.due_count > 0 and stats.new_count > 0 then
        return string.format("待复习 %d · 未学 %d / %d字", stats.due_count, stats.new_count, stats.total)
    elseif stats.due_count > 0 then
        return string.format("待复习 %d / %d字", stats.due_count, stats.total)
    elseif stats.new_count > 0 then
        if stats.seen_count == 0 then
            return string.format("未学 %d字", stats.total)
        end
        return string.format("未学 %d / %d字", stats.new_count, stats.total)
    else
        return string.format("今日已完成 ✓ (%d字)", stats.total)
    end
end

function ShiziPlugin:buildUnitMenuItems(mode)
    local now = os.time()
    local recs = self.records[mode]
    local all_items = self:getAllItems(mode)
    local all_stats = ShiziSRS.computeStats(all_items, recs, now)
    local short = MODE_META[mode].short

    local items = {
        {
            text = string.format("今日%s强化复习（记忆曲线）", short),
            mandatory = all_stats.due_count > 0
                and string.format("待复习 %d 字", all_stats.due_count)
                or "今日已完成 ✓",
            bold = all_stats.due_count > 0,
            callback = function()
                self:startReviewAll(mode)
            end,
        },
        {
            text = short .. "错字强化本",
            mandatory = all_stats.weak_count > 0
                and string.format("重点 %d 字", all_stats.weak_count)
                or "暂无错字",
            callback = function()
                self:startMistakes(mode, nil, short .. "错字强化本")
            end,
        },
    }

    for _, unit in ipairs(self:getUnits(mode)) do
        local u_id = unit.id
        local u_title = unit.title
        local u_items = self:getUnitItems(mode, u_id)
        local u_stats = ShiziSRS.computeStats(u_items, recs, now)
        items[#items + 1] = {
            text = u_title,
            mandatory = formatUnitMandatory(u_stats),
            unit_id = u_id,
            callback = function()
                self:onUnitTap(mode, u_id)
            end,
            hold_callback = function()
                self:showUnitActionsDialog(mode, u_id)
            end,
        }
    end

    items[#items + 1] = {
        text = string.format("全部单元%s综合练习", short),
        mandatory = formatUnitMandatory(all_stats),
        callback = function()
            self:startAllUnits(mode)
        end,
    }

    return items
end

function ShiziPlugin:showUnitMenu(mode)
    if self.unit_menu then
        return
    end
    if not self.records[mode] and not self:ensureLoaded(mode) then
        return
    end

    if self.home_screen then self.home_screen:stopPetTimer() end
    local meta = MODE_META[mode]
    local menu
    menu = Menu:new{
        title = meta.label,
        subtitle = self:modeSubtitle(mode),
        item_table = self:buildUnitMenuItems(mode),
        width = Device.screen:getWidth(),
        height = Device.screen:getHeight(),
        items_per_page = 6,
        items_font_size = 24,
        items_max_lines = 1,
        is_borderless = true,
        title_bar_left_icon = "appbar.menu",
        close_callback = function()
            if self.unit_menu == menu then
                self.unit_menu = nil
                self.active_mode = nil
            end
            self:refreshHomeScreen()
        end,
    }
    menu.onMenuSelect = function(_, item)
        if item.select_enabled ~= false and item.callback then
            item.callback()
        end
        return true
    end
    menu.onMenuHold = function(_, item)
        if item.hold_callback then
            item.hold_callback()
        end
        return true
    end
    menu.onLeftButtonTap = function()
        self:showSettingsDialog(mode)
    end

    self.active_mode = mode
    self.unit_menu = menu
    UIManager:show(menu)
end

function ShiziPlugin:refreshUnitMenu()
    if not self.unit_menu or not self.active_mode then
        return
    end
    local mode = self.active_mode
    self.unit_menu:switchItemTable(
        MODE_META[mode].label,
        self:buildUnitMenuItems(mode),
        -1,
        nil,
        self:modeSubtitle(mode)
    )
end

function ShiziPlugin:refreshVisibleScreens()
    self:refreshUnitMenu()
    self:refreshHomeScreen()
end

-- ============================================================
-- Level 3: Practice Session Launchers (识字卡 / 写字翻面卡)
-- ============================================================
function ShiziPlugin:launchSession(mode, title, items, queue_mode, source_items)
    local now = os.time()
    local recs = self.records[mode]
    local queue = ShiziSRS.buildQueue(items, recs, {
        mode = queue_mode,
        now = now,
        shuffle_new = self.prefs.shuffle_new,
    })
    if #queue == 0 then
        return false
    end

    local session = ShiziSRS.Session.new{
        title = title,
        records = recs,
        queue = queue,
    }

    local CardClass = MODE_META[mode].card_screen
    local credited = 0
    local card_screen
    card_screen = CardClass:new{
        session = session,
        plugin_path = self.path,
        prefs = self.prefs,
        on_save = function()
            self:saveProgress(mode)
            card_screen.level_notice = Cat.practice(credited, session.correct_count, session.initial_total)
            credited = session.correct_count
        end,
        on_close = function()
            if self.card_screen == card_screen then
                self.card_screen = nil
            end
            self:refreshVisibleScreens()
        end,
        on_show_wordlist = function()
            self:showWordList(mode, title .. " · 字表", source_items or items)
        end,
        on_open_frontlight = Device:hasFrontlight() and function()
            self:openFrontlightDialog()
        end or nil,
        on_retry_missed = function(missed_items)
            if missed_items and #missed_items > 0 then
                self:launchSession(mode, title .. "（错字巩固）", missed_items, "all_unit", missed_items)
            end
        end,
    }
    self.card_screen = card_screen
    UIManager:show(card_screen)
    return true
end

function ShiziPlugin:startReviewAll(mode)
    local short = MODE_META[mode].short
    local all_items = self:getAllItems(mode)
    local started = self:launchSession(mode, short .. " · 今日强化复习", all_items, "review", all_items)
    if not started then
        local stats = ShiziSRS.computeStats(all_items, self.records[mode], os.time())
        if stats.seen_count == 0 then
            self:message(string.format("还没有%s练习记录哦。\n请先从下面选择一个单元开始练习！", short))
        else
            self:message(string.format("今日待复习的%s已全部完成！\n可以继续学习新单元，或长按单元提前复习。", short))
        end
    end
end

function ShiziPlugin:startMistakes(mode, unit_id, title)
    local short = MODE_META[mode].short
    local items = unit_id and self:getUnitItems(mode, unit_id) or self:getAllItems(mode)
    local started = self:launchSession(mode, title or (short .. "错字强化本"), items, "mistakes", items)
    if not started then
        self:message(string.format("目前没有需要重点强化的%s错字，真棒！", short))
    end
end

function ShiziPlugin:onUnitTap(mode, unit_id)
    local unit = self:getUnit(mode, unit_id)
    if not unit then return end
    local short = MODE_META[mode].short
    local items = self:getUnitItems(mode, unit_id)
    local started = self:launchSession(mode, short .. " · " .. unit.title, items, "unit", items)
    if not started then
        self:showUnitDoneDialog(mode, unit_id)
    end
end

function ShiziPlugin:startAllUnits(mode)
    local short = MODE_META[mode].short
    local items = self:getAllItems(mode)
    local started = self:launchSession(mode, short .. " · 全部单元", items, "unit", items)
    if not started then
        local dialog
        local function close() UIManager:close(dialog) end
        dialog = ButtonDialog:new{
            title = string.format("全部%s今日任务已完成！", short),
            buttons = {
                {{ text = "提前重练全部字", callback = function()
                    close()
                    self:launchSession(mode, short .. " · 全部巩固", items, "all_unit", items)
                end }},
                {{ text = "返回", callback = close }},
            },
        }
        UIManager:show(dialog)
    end
end

function ShiziPlugin:showUnitDoneDialog(mode, unit_id)
    local unit = self:getUnit(mode, unit_id)
    if not unit then return end
    local short = MODE_META[mode].short
    local items = self:getUnitItems(mode, unit_id)
    local stats = ShiziSRS.computeStats(items, self.records[mode], os.time())
    local dialog
    local function close() UIManager:close(dialog) end

    local buttons = {
        {{ text = string.format("提前重练本单元全部字（%d字）", stats.total), callback = function()
            close()
            self:launchSession(mode, short .. " · " .. unit.title .. "（巩固）", items, "all_unit", items)
        end }},
    }
    if stats.weak_count > 0 then
        buttons[#buttons + 1] = {{ text = string.format("只练本单元错字（%d字）", stats.weak_count), callback = function()
            close()
            self:startMistakes(mode, unit_id, short .. " · " .. unit.title .. "错字")
        end }}
    end
    buttons[#buttons + 1] = {{ text = "查看本单元字表", callback = function()
        close()
        self:showWordList(mode, short .. " · " .. unit.title .. "字表", items)
    end }}
    buttons[#buttons + 1] = {{ text = "返回", callback = close }}

    dialog = ButtonDialog:new{
        title = short .. " · " .. unit.title .. "（今日已完成）",
        buttons = buttons,
    }
    UIManager:show(dialog)
end

function ShiziPlugin:showUnitActionsDialog(mode, unit_id)
    local unit = self:getUnit(mode, unit_id)
    if not unit then return end
    local short = MODE_META[mode].short
    local items = self:getUnitItems(mode, unit_id)
    local stats = ShiziSRS.computeStats(items, self.records[mode], os.time())
    local dialog
    local function close() UIManager:close(dialog) end

    dialog = ButtonDialog:new{
        title = string.format("%s · %s（共 %d 字）", short, unit.title, stats.total),
        buttons = {
            {{ text = "开始智能练习（先复习后新字）", callback = function()
                close()
                self:onUnitTap(mode, unit_id)
            end }},
            {{ text = string.format("只练本单元错字（%d字）", stats.weak_count),
                enabled = stats.weak_count > 0,
                callback = function()
                    close()
                    self:startMistakes(mode, unit_id, short .. " · " .. unit.title .. "错字")
                end }},
            {{ text = string.format("重练本单元全部字（%d字）", stats.total), callback = function()
                close()
                self:launchSession(mode, short .. " · " .. unit.title .. "（全练）", items, "all_unit", items)
            end }},
            {{ text = "查看本单元字表与记忆状态", callback = function()
                close()
                self:showWordList(mode, short .. " · " .. unit.title .. "字表", items)
            end }},
            {{ text = "重置本单元进度", callback = function()
                close()
                UIManager:show(ConfirmBox:new{
                    text = string.format("确定要重置「%s · %s」的学习进度吗？\n其他单元和另一模式进度不受影响。", short, unit.title),
                    ok_text = "重置",
                    cancel_text = "取消",
                    ok_callback = function()
                        local recs = self.records[mode]
                        for _, it in ipairs(items) do
                            recs[it.id] = nil
                        end
                        self:saveProgress(mode)
                        self:refreshVisibleScreens()
                    end,
                })
            end }},
            {{ text = "取消", callback = close }},
        },
    }
    UIManager:show(dialog)
end

-- ============================================================
-- Word List Inspector & Parent Controls
-- ============================================================
local function formatRecordStatus(rec, now)
    local st = ShiziSRS.classify(rec, now)
    if st == "new" then
        return "未学"
    elseif st == "due_hard" then
        return string.format("待强化 · 错%d次", rec.unknow or 0)
    elseif st == "due" then
        return "今日待复习"
    elseif st == "mastered" then
        local days = math.max(1, math.ceil((rec.due_time - now) / 86400))
        return string.format("已掌握 · %d天后", days)
    else
        local days = math.max(1, math.ceil((rec.due_time - now) / 86400))
        return (rec.unknow or 0) > 0
            and string.format("巩固中(错%d) · %d天后", rec.unknow, days)
            or string.format("巩固中 · %d天后", days)
    end
end

function ShiziPlugin:showWordList(mode, title, items)
    local recs = self.records[mode]
    local menu
    local function buildEntries()
        local now = os.time()
        local entries = {}
        for _, it in ipairs(items) do
            local rec = recs[it.id]
            local left_text
            if mode == "xiezi" then
                left_text = string.format("%s (%s)   %s · %s", it.char, it.pinyin or "", it.words[1], it.words[2])
            else
                local poly_tag = it.poly and " [多音]" or ""
                left_text = string.format("%s (%s)   %s · %s%s", it.char, it.pinyin or "", it.words[1], it.words[2], poly_tag)
            end
            entries[#entries + 1] = {
                text = left_text,
                mandatory = formatRecordStatus(rec, now),
                item_data = it,
                callback = function()
                    self:showWordActionDialog(mode, it, function()
                        if menu then
                            menu:switchItemTable(title, buildEntries(), -1)
                        end
                        self:refreshVisibleScreens()
                    end)
                end,
            }
        end
        return entries
    end

    menu = Menu:new{
        title = title,
        subtitle = "点按某个字可手动加入强化或重置状态",
        item_table = buildEntries(),
        width = Device.screen:getWidth(),
        height = Device.screen:getHeight(),
        items_per_page = 9,
        items_font_size = 22,
        items_max_lines = 1,
        is_borderless = true,
    }
    menu.onMenuSelect = function(_, item)
        if item.callback then
            item.callback()
        end
        return true
    end
    UIManager:show(menu)
end

function ShiziPlugin:showWordActionDialog(mode, item, on_changed)
    local recs = self.records[mode]
    local rec = recs[item.id]
    local status_str = formatRecordStatus(rec, os.time())
    local head = string.format("%s [%s]（%s / %s）· %s",
        item.char, item.pinyin or "", item.words[1], item.words[2], status_str)

    local dialog
    local function close() UIManager:close(dialog) end

    dialog = ButtonDialog:new{
        title = head,
        buttons = {
            {{ text = "加入重点强化（下次立即复习）", callback = function()
                close()
                ShiziSRS.recordAnswer(recs, item.id, false, os.time(), false)
                self:saveProgress(mode)
                if on_changed then on_changed() end
            end }},
            {{ text = "标记为已掌握（30天后复习）", callback = function()
                close()
                local t = os.time()
                local r = ShiziSRS.cloneRecord(recs[item.id]) or ShiziSRS.newRecord(item.id)
                r.seen = math.max(1, r.seen)
                r.know = math.max(1, r.know)
                r.stage = 6
                r.last_time = t
                r.due_time = t + ShiziSRS.INTERVALS[6]
                recs[item.id] = r
                self:saveProgress(mode)
                if on_changed then on_changed() end
            end }},
            {{ text = "重置为未学", callback = function()
                close()
                recs[item.id] = nil
                self:saveProgress(mode)
                if on_changed then on_changed() end
            end }},
            {{ text = "关闭", callback = close }},
        },
    }
    UIManager:show(dialog)
end

-- ============================================================
-- Stats, Font Picker & Settings
-- ============================================================
function ShiziPlugin:showStats(mode)
    local now = os.time()
    local lines = {}

    if not mode then
        local ss = ShiziSRS.computeStats(self:getAllItems("shizi"), self.records.shizi, now)
        local xs = ShiziSRS.computeStats(self:getAllItems("xiezi"), self.records.xiezi, now)
        lines[#lines + 1] = string.format("【识字表】共 %d 字", ss.total)
        lines[#lines + 1] = string.format("  已学 %d · 未学 %d · 待复习 %d · 错字 %d · 已掌握 %d",
            ss.seen_count, ss.new_count, ss.due_count, ss.weak_count, ss.mastered_count)
        lines[#lines + 1] = ""
        lines[#lines + 1] = string.format("【写字表】共 %d 字", xs.total)
        lines[#lines + 1] = string.format("  已学 %d · 未学 %d · 待复习 %d · 错字 %d · 已掌握 %d",
            xs.seen_count, xs.new_count, xs.due_count, xs.weak_count, xs.mastered_count)
    else
        local short = MODE_META[mode].short
        local recs = self.records[mode]
        local total_s = ShiziSRS.computeStats(self:getAllItems(mode), recs, now)
        lines[#lines + 1] = string.format("【%s总览】共 %d 字（已学 %d · 未学 %d）",
            short, total_s.total, total_s.seen_count, total_s.new_count)
        lines[#lines + 1] = string.format("今日待复习：%d · 重点错字：%d · 已掌握：%d",
            total_s.due_count, total_s.weak_count, total_s.mastered_count)
        lines[#lines + 1] = ""
        for _, unit in ipairs(self:getUnits(mode)) do
            local us = ShiziSRS.computeStats(self:getUnitItems(mode, unit.id), recs, now)
            lines[#lines + 1] = string.format("%s：已学 %d/%d · 待复习 %d · 已掌握 %d",
                unit.title, us.seen_count, us.total, us.due_count, us.mastered_count)
        end
    end
    self:message(table.concat(lines, "\n"))
end

function ShiziPlugin:showFontPicker()
    local candidates = {
        { label = "默认字体（思源黑体 SC）", value = nil },
    }
    local seen = {}
    local fonts = FontList:getFontList() or {}
    for _, path in ipairs(fonts) do
        local _, fname = util.splitFilePathName(path)
        if fname and not seen[fname] then
            local lower = fname:lower()
            if lower:find("cjk") or lower:find("kai") or lower:find("song")
                or lower:find("hei") or lower:find("wenkai") or lower:find("han")
                or lower:find("fang") or lower:find("yuan") or lower:find("sc") then
                seen[fname] = true
                candidates[#candidates + 1] = { label = fname, value = fname }
            end
        end
    end

    local dialog
    local buttons = {}
    for _, c in ipairs(candidates) do
        local is_cur = (self.prefs.font_name == c.value)
        buttons[#buttons + 1] = {{
            text = (is_cur and "✓  " or "") .. c.label,
            callback = function()
                UIManager:close(dialog)
                self.prefs.font_name = c.value
                savePrefs(self.prefs)
                self:refreshHomeScreen()
            end,
        }}
    end
    buttons[#buttons + 1] = {{ text = "关闭", callback = function() UIManager:close(dialog) end }}

    dialog = ButtonDialog:new{
        title = "选择大字字体（写字推荐放楷体到 fonts 目录）",
        buttons = buttons,
    }
    UIManager:show(dialog)
end

function ShiziPlugin:getFrontlightLabel()
    local powerd = Device.getPowerDevice and Device:getPowerDevice()
    if powerd and powerd.frontlightIntensity then
        local cur = powerd:frontlightIntensity() or 0
        local max_fl = powerd.fl_max or 24
        if cur <= 0 then
            return "调节背光亮度（已关闭）"
        end
        return string.format("调节背光亮度（当前 %d / %d）", cur, max_fl)
    end
    return "调节背光亮度"
end

function ShiziPlugin:openFrontlightDialog()
    if Device.hasFrontlight and Device:hasFrontlight() then
        Device:showLightDialog()
    else
        self:message("当前设备不支持背光调节。")
    end
end

function ShiziPlugin:showSettingsDialog(mode)
    local dialog
    local function close() UIManager:close(dialog) end
    local title = mode and (MODE_META[mode].label .. " · 设置与统计") or "二年级生字 · 通用设置"

    local buttons = {}
    if Device.hasFrontlight and Device:hasFrontlight() then
        buttons[#buttons + 1] = {{
            text = self:getFrontlightLabel(),
            callback = function()
                close()
                self:openFrontlightDialog()
            end,
        }}
    end
    buttons[#buttons + 1] = {{ text = mode and ("查看" .. MODE_META[mode].short .. "各单元统计") or "查看学习统计总览（识字 + 写字）",
        callback = function()
            close()
            self:showStats(mode)
        end }}
    buttons[#buttons + 1] = {{ text = "出题顺序：" .. (self.prefs.shuffle_new and "随机乱序" or "按课文顺序"),
        callback = function()
            close()
            self.prefs.shuffle_new = not self.prefs.shuffle_new
            savePrefs(self.prefs)
            self:showSettingsDialog(mode)
        end }}
    buttons[#buttons + 1] = {{ text = "字框样式：" .. (self.prefs.show_grid and "田字格" or "简洁方框"),
        callback = function()
            close()
            self.prefs.show_grid = not self.prefs.show_grid
            savePrefs(self.prefs)
            self:showSettingsDialog(mode)
        end }}

    if mode ~= "xiezi" then
        buttons[#buttons + 1] = {{
            text = "识字包含多音字（+22字）：" .. (self.prefs.include_poly and "已开启（482字）" or "已关闭（460字）"),
            callback = function()
                close()
                self.prefs.include_poly = not self.prefs.include_poly
                savePrefs(self.prefs)
                self:refreshVisibleScreens()
                self:showSettingsDialog(mode)
            end,
        }}
    end

    buttons[#buttons + 1] = {{ text = "切换显示字体", callback = function()
        close()
        self:showFontPicker()
    end }}

    buttons[#buttons + 1] = {{ text = "使用与记忆曲线说明", callback = function()
        close()
        self:message(
            "【识字练习（460字）】\n"
            .. "先显示田字格大字与 2 个无拼音组词，小朋友先读，点「查看答案」核对正确拼音后再点 ✓ 认识 / ✕ 不认识。\n\n"
            .. "【写字练习（250字 · 纸笔配合）】\n"
            .. "先显示拼音与挖空组词，小朋友在纸上写完后点「查看答案」核对笔画，再点 ✓ 写对了 / ✕ 没写对。\n\n"
            .. "【艾宾浩斯记忆曲线】\n"
            .. "• 识字与写字两套进度独立保存，互不干扰。\n"
            .. "• 点 ✓ 按 1/2/4/7/15/30/60 天逐步拉长间隔。\n"
            .. "• 点 ✕ 当次隔几字再练一次，并自次日起按曲线反复强化。\n"
            .. "• 长按任意单元可单练错字、看字表或重置该单元。"
        )
    end }}

    if mode then
        buttons[#buttons + 1] = {{ text = "返回首页（切换识字 / 写字）", callback = function()
            close()
            if self.unit_menu then
                self.unit_menu:onClose()
            end
        end }}
        local short = MODE_META[mode].short
        buttons[#buttons + 1] = {{ text = "重置" .. short .. "全部进度", callback = function()
            close()
            UIManager:show(ConfirmBox:new{
                text = string.format("确定要清空全部「%s」进度吗？\n另一模式的进度不受影响，此操作不可恢复。", short),
                ok_text = "全部重置",
                cancel_text = "取消",
                ok_callback = function()
                    self.records[mode] = {}
                    self:saveProgress(mode)
                    self:refreshVisibleScreens()
                    self:message(short .. "进度已重置。")
                end,
            })
        end }}
    elseif self.standalone_mode then
        buttons[#buttons + 1] = {{ text = "切换到 KOReader 阅读器", callback = function()
            close()
            self.standalone_mode = false
            if self.home_screen then
                self.home_screen.standalone_mode = false
                self.home_screen.suppress_close_refresh = false
                self.home_screen:closeScreen()
            end
        end }}
        buttons[#buttons + 1] = {{ text = "退出回到 Kindle 主页", callback = function()
            close()
            if self.home_screen then
                self.home_screen:confirmClose()
            end
        end }}
    end

    buttons[#buttons + 1] = {{ text = "关闭菜单", callback = close }}

    dialog = ButtonDialog:new{
        title = title,
        buttons = buttons,
    }
    UIManager:show(dialog)
end

return ShiziPlugin
