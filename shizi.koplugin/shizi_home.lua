-- Top-level mode selector screen (一级分流页) for shizi.koplugin:
-- Lets the child/parent cleanly choose between:
--   1. 识字练习 (460 chars, no pinyin)
--   2. 写字练习 (250 chars, pinyin + cloze words, paper & pencil flip card)
--   3. 我的小猫 (shared pet)

local Blitbuffer = require("ffi/blitbuffer")
local CenterContainer = require("ui/widget/container/centercontainer")
local ConfirmBox = require("ui/widget/confirmbox")
local Device = require("device")
local Font = require("ui/font")
local FrameContainer = require("ui/widget/container/framecontainer")
local Geom = require("ui/geometry")
local GestureRange = require("ui/gesturerange")
local HorizontalGroup = require("ui/widget/horizontalgroup")
local HorizontalSpan = require("ui/widget/horizontalspan")
local InputContainer = require("ui/widget/container/inputcontainer")
local LeftContainer = require("ui/widget/container/leftcontainer")
local OverlapGroup = require("ui/widget/overlapgroup")
local Size = require("ui/size")
local TextWidget = require("ui/widget/textwidget")
local TitleBar = require("ui/widget/titlebar")
local UIManager = require("ui/uimanager")
local VerticalGroup = require("ui/widget/verticalgroup")
local VerticalSpan = require("ui/widget/verticalspan")
local Widget = require("ui/widget/widget")
local CatScreen = require("shizi_cat_screen")
local Screen = Device.screen

local function getCjkFont(preferred)
    if preferred and preferred ~= "" and Font:getFace(preferred, 24) then
        return preferred
    end
    for _, c in ipairs({ "noto/NotoSansCJKsc-Regular.otf", "NotoSansCJKsc-Regular.otf", "cfont" }) do
        if Font:getFace(c, 24) then
            return c
        end
    end
    return "cfont"
end

local function makeFittedText(text, font_name, desired_px, max_w, max_h, opts)
    opts = opts or {}
    local scale = Screen:scaleBySize(100) / 100
    if scale <= 0 then scale = 1 end
    local sz = math.max(12, math.floor(desired_px / (scale * 1.18)))
    local tw
    for _ = 1, 5 do
        local face = Font:getFace(font_name, sz) or Font:getFace("cfont", sz)
        tw = TextWidget:new{
            text = text,
            face = face,
            bold = opts.bold or false,
            fgcolor = opts.fgcolor or Blitbuffer.COLOR_BLACK,
            padding = 0,
        }
        local size = tw:getSize()
        local rw = (max_w and size.w > max_w and size.w > 0) and (max_w / size.w) or 1
        local rh = (max_h and size.h > max_h and size.h > 0) and (max_h / size.h) or 1
        local r = math.min(rw, rh)
        if r >= 0.99 or sz <= 12 then
            break
        end
        tw:free()
        sz = math.max(12, math.floor(sz * r * 0.95))
    end
    return tw
end

-- Mini decorative 田字格 badge on each mode card
local MiniGridWidget = Widget:extend{ size = 120 }

function MiniGridWidget:init()
    self.dimen = Geom:new{ w = self.size, h = self.size }
end

function MiniGridWidget:paintTo(bb, x, y)
    local s = self.size
    local mid = math.floor(s / 2)
    local dash = math.max(5, math.floor(Screen:scaleBySize(5)))
    local gap = math.max(4, math.floor(Screen:scaleBySize(4)))
    local step = dash + gap
    local inset = math.floor(Screen:scaleBySize(6))
    local color = Blitbuffer.COLOR_GRAY_D
    local dx = inset
    while dx < s - inset do
        bb:paintRect(x + dx, y + mid, math.min(dash, s - inset - dx), 1, color)
        dx = dx + step
    end
    local dy = inset
    while dy < s - inset do
        bb:paintRect(x + mid, y + dy, 1, math.min(dash, s - inset - dy), color)
        dy = dy + step
    end
end

-- Big tappable mode card
local ModeCardButton = InputContainer:extend{
    width = 600,
    height = 240,
    badge_char = "识",
    title = "",
    desc = "",
    stats_line = "",
    due_badge = nil,
    font_name = "cfont",
    background = Blitbuffer.COLOR_WHITE,
    callback = nil,
}

function ModeCardButton:init()
    local border = math.max(2, Screen:scaleBySize(2.5))
    local radius = Screen:scaleBySize(16)
    local pad_h = math.floor(Screen:scaleBySize(20))
    local inner_w = self.width - border * 2
    local inner_h = self.height - border * 2

    local badge_size = math.min(math.floor(inner_h * 0.68), math.floor(inner_w * 0.28))
    local badge_border = math.max(2, Screen:scaleBySize(2))
    local badge_inner = badge_size - badge_border * 2

    local badge_glyph = makeFittedText(
        self.badge_char,
        self.font_name,
        math.floor(badge_inner * 0.72),
        math.floor(badge_inner * 0.84),
        math.floor(badge_inner * 0.84),
        { bold = false, fgcolor = Blitbuffer.COLOR_BLACK }
    )
    local badge = FrameContainer:new{
        bordersize = badge_border,
        color = Blitbuffer.COLOR_BLACK,
        background = Blitbuffer.COLOR_WHITE,
        radius = Screen:scaleBySize(10),
        padding = 0,
        margin = 0,
        OverlapGroup:new{
            dimen = Geom:new{ w = badge_inner, h = badge_inner },
            MiniGridWidget:new{ size = badge_inner },
            CenterContainer:new{
                dimen = Geom:new{ w = badge_inner, h = badge_inner },
                badge_glyph,
            },
        },
    }

    local gap_w = math.floor(Screen:scaleBySize(20))
    local text_w = math.max(120, inner_w - pad_h * 2 - badge_size - gap_w)

    local title_w = makeFittedText(
        self.title,
        self.font_name,
        math.floor(Screen:scaleBySize(32)),
        text_w,
        math.floor(inner_h * 0.30),
        { bold = true, fgcolor = Blitbuffer.COLOR_BLACK }
    )
    local desc_w = makeFittedText(
        self.desc,
        "cfont",
        math.floor(Screen:scaleBySize(18)),
        text_w,
        math.floor(inner_h * 0.22),
        { fgcolor = Blitbuffer.COLOR_GRAY_3 }
    )
    local stats_w = makeFittedText(
        self.stats_line,
        "cfont",
        math.floor(Screen:scaleBySize(17)),
        text_w,
        math.floor(inner_h * 0.22),
        { bold = (self.due_badge ~= nil), fgcolor = Blitbuffer.COLOR_BLACK }
    )

    local text_col = VerticalGroup:new{
        align = "left",
        title_w,
        VerticalSpan:new{ width = Screen:scaleBySize(8) },
        desc_w,
        VerticalSpan:new{ width = Screen:scaleBySize(10) },
        stats_w,
    }

    local row = HorizontalGroup:new{
        align = "center",
        badge,
        HorizontalSpan:new{ width = gap_w },
        LeftContainer:new{
            dimen = Geom:new{ w = text_w, h = badge_size },
            text_col,
        },
    }

    self.frame = FrameContainer:new{
        bordersize = border,
        color = Blitbuffer.COLOR_BLACK,
        background = self.background,
        radius = radius,
        padding = 0,
        margin = 0,
        CenterContainer:new{
            dimen = Geom:new{ w = inner_w, h = inner_h },
            row,
        },
    }

    self.dimen = self.frame:getSize()
    self[1] = self.frame
    self.ges_events = {
        TapModeCard = {
            GestureRange:new{
                ges = "tap",
                range = function() return self.dimen end,
            },
        },
    }
end

function ModeCardButton:onTapModeCard()
    if self.callback then
        self.callback()
    end
    return true
end

-- Top-level Home Screen (一级分流页)
local ShiziHomeScreen = InputContainer:extend{
    prefs = nil,
    standalone_mode = false,
    suppress_close_refresh = false,
    get_summary = nil,       -- function() -> { shizi = stats, xiezi = stats }
    on_select_shizi = nil,
    on_select_xiezi = nil,
    on_open_cat = nil,
    on_open_settings = nil,
    on_close = nil,
}

function ShiziHomeScreen:init()
    self.covers_fullscreen = true
    self.stop_events_propagation = true
    self.refresh_after_nap = function() self:refresh() end
    if Device:hasKeys() then
        self.key_events = {
            Close = { { Device.input.group.Back } },
        }
    end
    self:rebuild(true)
end

function ShiziHomeScreen:onShow()
    UIManager:setDirty(self, function()
        return "flashui", self.dimen
    end)
    return true
end

function ShiziHomeScreen:onScreenResize()
    self:rebuild(false)
    return true
end

function ShiziHomeScreen:refresh()
    self:rebuild(false)
end

function ShiziHomeScreen:stopPetTimer()
    UIManager:unschedule(self.refresh_after_nap)
end

function ShiziHomeScreen:onSuspend()
    self:stopPetTimer()
end

function ShiziHomeScreen:onResume()
    self:refresh()
end

local function formatModeStats(s, compact)
    if compact then
        return string.format("已学%d · 待复习%d · 掌握%d", s.seen_count, s.due_count, s.mastered_count)
    end
    if s.due_count > 0 then
        return string.format("今日待复习 %d 字 · 已学 %d / %d · 已掌握 %d",
            s.due_count, s.seen_count, s.total, s.mastered_count)
    elseif s.seen_count == 0 then
        return string.format("共 %d 字 · 点击开始学习", s.total)
    else
        return string.format("今日复习已完成 ✓ · 已学 %d / %d · 已掌握 %d",
            s.seen_count, s.total, s.mastered_count)
    end
end

function ShiziHomeScreen:rebuild(skip_dirty)
    if self[1] then
        self[1]:free()
    end

    self.screen_w = Screen:getWidth()
    self.screen_h = Screen:getHeight()
    self.dimen = Geom:new{ x = 0, y = 0, w = self.screen_w, h = self.screen_h }

    local font_name = getCjkFont(self.prefs and self.prefs.font_name)
    local summary = self.get_summary and self.get_summary() or {
        shizi = { total = 460, seen_count = 0, due_count = 0, mastered_count = 0 },
        xiezi = { total = 250, seen_count = 0, due_count = 0, mastered_count = 0 },
    }
    local s_st = summary.shizi
    local x_st = summary.xiezi
    local total_due = (s_st.due_count or 0) + (x_st.due_count or 0)

    local subtitle = total_due > 0
        and string.format("今日待复习共 %d 字（识字 %d · 写字 %d）", total_due, s_st.due_count, x_st.due_count)
        or string.format("识字表 %d 字  ·  写字表 %d 字", s_st.total, x_st.total)

    local title_bar = TitleBar:new{
        width = self.screen_w,
        fullscreen = true,
        align = "center",
        with_bottom_line = true,
        show_parent = self,
        title = "二年级生字",
        subtitle = subtitle,
        left_icon = "appbar.menu",
        left_icon_tap_callback = function()
            if self.on_open_settings then
                self.on_open_settings()
            end
        end,
        close_callback = function()
            self:confirmClose()
        end,
    }

    local top_h = title_bar:getHeight()
    local body_h = math.max(240, self.screen_h - top_h)
    local is_landscape = self.screen_w > self.screen_h
    local margin_h = math.floor(self.screen_w * 0.06)
    local content_w = self.screen_w - margin_h * 2
    local gap = math.min(Screen:scaleBySize(24), math.floor(body_h * 0.04))
    local cat_h = math.min(Screen:scaleBySize(106), math.floor(body_h * 0.18))
    local cards_h = body_h - cat_h - gap * 4 - Screen:scaleBySize(26)

    local shizi_desc = string.format("识字表 %d 字 · 大字 + 无拼音组词", s_st.total)
    local xiezi_desc = string.format("写字表 %d 字 · 看拼音纸笔写字核对", x_st.total)

    local cards_container
    if is_landscape then
        local col_gap = math.floor(content_w * 0.04)
        local card_w = math.floor((content_w - col_gap) / 2)
        local card_h = math.min(cards_h, Screen:scaleBySize(220))
        local shizi_card = ModeCardButton:new{
            width = card_w,
            height = card_h,
            badge_char = "识",
            title = "识字练习",
            desc = "看汉字，读词语",
            stats_line = formatModeStats(s_st, true),
            due_badge = s_st.due_count > 0 and s_st.due_count or nil,
            font_name = font_name,
            background = Blitbuffer.COLOR_WHITE,
            callback = function()
                if self.on_select_shizi then self.on_select_shizi() end
            end,
        }
        local xiezi_card = ModeCardButton:new{
            width = card_w,
            height = card_h,
            badge_char = "写",
            title = "写字练习",
            desc = "看拼音，在纸上写",
            stats_line = formatModeStats(x_st, true),
            due_badge = x_st.due_count > 0 and x_st.due_count or nil,
            font_name = font_name,
            background = Blitbuffer.COLOR_GRAY_E,
            callback = function()
                if self.on_select_xiezi then self.on_select_xiezi() end
            end,
        }
        cards_container = HorizontalGroup:new{
            align = "center",
            shizi_card,
            HorizontalSpan:new{ width = col_gap },
            xiezi_card,
        }
    else
        local card_w = content_w
        local card_h = math.min(math.floor((cards_h - gap) / 2), Screen:scaleBySize(210))
        local shizi_card = ModeCardButton:new{
            width = card_w,
            height = card_h,
            badge_char = "识",
            title = "识字练习",
            desc = shizi_desc,
            stats_line = formatModeStats(s_st),
            due_badge = s_st.due_count > 0 and s_st.due_count or nil,
            font_name = font_name,
            background = Blitbuffer.COLOR_WHITE,
            callback = function()
                if self.on_select_shizi then self.on_select_shizi() end
            end,
        }
        local xiezi_card = ModeCardButton:new{
            width = card_w,
            height = card_h,
            badge_char = "写",
            title = "写字练习",
            desc = xiezi_desc,
            stats_line = formatModeStats(x_st),
            due_badge = x_st.due_count > 0 and x_st.due_count or nil,
            font_name = font_name,
            background = Blitbuffer.COLOR_GRAY_E,
            callback = function()
                if self.on_select_xiezi then self.on_select_xiezi() end
            end,
        }
        cards_container = VerticalGroup:new{
            align = "center",
            shizi_card,
            VerticalSpan:new{ width = gap },
            xiezi_card,
        }
    end

    local cat_button, pet = CatScreen.homeButton(self.plugin_path, content_w, cat_h, self.on_open_cat)
    -- Only refresh the thumbnail at bedtime, wake-up or the end of a night visit.
    self:stopPetTimer()
    self.showing_nap = pet.sleeping
    if not self.is_covered or not self.is_covered() then
        UIManager:scheduleIn(pet.change_in, self.refresh_after_nap)
    end
    local tip = TextWidget:new{
        text = pet.sleeping and pet.night and pet.name .. "睡着啦，早上 7 点起床！"
            or pet.sleeping and pet.name .. "睡着啦，答题还能攒经验！"
            or pet.tired and pet.name .. "打哈欠啦，点「我的小猫」让它睡觉吧！"
            or pet.fish == 0 and pet.hungry and "鱼篓空啦，选识字或写字帮小猫钓鱼吧！"
            or not pet.named and "点「我的小猫」给它起个名字吧！"
            or pet.hungry and "鱼篓里有鱼，点「我的小猫」喂" .. pet.name .. "吧！"
            or pet.next_skill and string.format("再答对 %d 个字，%s就能学会%s！",
                pet.next_skill.xp - pet.xp, pet.name, pet.next_skill.label)
            or "钓到小鱼后，点「我的小猫」喂它吧！",
        face = Font:getFace("xx_smallinfofont", 16),
        fgcolor = Blitbuffer.COLOR_DARK_GRAY,
        max_width = content_w,
    }

    local body = CenterContainer:new{
        dimen = Geom:new{ w = self.screen_w, h = body_h },
        VerticalGroup:new{
            align = "center",
            cards_container,
            VerticalSpan:new{ width = gap },
            cat_button,
            VerticalSpan:new{ width = gap },
            tip,
        },
    }

    self[1] = FrameContainer:new{
        bordersize = 0,
        padding = 0,
        margin = 0,
        background = Blitbuffer.COLOR_WHITE,
        width = self.screen_w,
        height = self.screen_h,
        VerticalGroup:new{
            align = "center",
            title_bar,
            body,
        },
    }

    if not skip_dirty then
        UIManager:setDirty(self, function()
            return "ui", self.dimen
        end)
    end
end

function ShiziHomeScreen:confirmClose()
    local prompt = self.standalone_mode
        and "确定要退出「二年级生字」回到 Kindle 主页吗？"
        or "确定要退出「二年级生字」吗？"
    UIManager:show(ConfirmBox:new{
        text = prompt,
        ok_text = "退出",
        cancel_text = "取消",
        ok_callback = function()
            self:closeScreen()
        end,
    })
end

function ShiziHomeScreen:closeScreen()
    if self.standalone_mode then
        self.suppress_close_refresh = true
    end
    UIManager:close(self)
    if self.on_close then
        self.on_close()
    end
end

function ShiziHomeScreen:onClose()
    self:confirmClose()
    return true
end

function ShiziHomeScreen:onCloseWidget()
    self:stopPetTimer()
    if self[1] then
        self[1]:free()
        self[1] = nil
    end
    if not self.suppress_close_refresh then
        UIManager:setDirty(nil, "ui")
    end
end

return ShiziHomeScreen
