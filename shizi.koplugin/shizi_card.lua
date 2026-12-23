-- Full-screen e-ink flashcard practice screen for shizi.koplugin.
-- Two-step flow:
--   Step 1 (Prompt): Left giant character in 田字格 (no pinyin!) + Right 2 pinyin-free words
--                    Bottom: single large [ 查看答案 ] button
--   Step 2 (Reveal): Giant standard tone-marked pinyin appears above the 田字格
--                    Bottom: [ ✓ 认识 ] and [ ✕ 不认识 ]

local Blitbuffer = require("ffi/blitbuffer")
local ButtonDialog = require("ui/widget/buttondialog")
local CenterContainer = require("ui/widget/container/centercontainer")
local Device = require("device")
local Font = require("ui/font")
local FrameContainer = require("ui/widget/container/framecontainer")
local Geom = require("ui/geometry")
local GestureRange = require("ui/gesturerange")
local HorizontalGroup = require("ui/widget/horizontalgroup")
local HorizontalSpan = require("ui/widget/horizontalspan")
local ImageWidget = require("ui/widget/imagewidget")
local InputContainer = require("ui/widget/container/inputcontainer")
local OverlapGroup = require("ui/widget/overlapgroup")
local Size = require("ui/size")
local TextWidget = require("ui/widget/textwidget")
local TitleBar = require("ui/widget/titlebar")
local UIManager = require("ui/uimanager")
local VerticalGroup = require("ui/widget/verticalgroup")
local VerticalSpan = require("ui/widget/verticalspan")
local Widget = require("ui/widget/widget")
local CatMouseProgressWidget = require("shizi_chase")
local time = require("ui/time")
local Screen = Device.screen

local FULL_REFRESH_EVERY = 10
local TAP_DEBOUNCE = time.ms(300)

-- Helper: resolve a reliable Simplified Chinese font face at an exact target pixel height,
-- creating at most 1-2 cached FreeType face entries (no per-pixel brute-force loop).
local function getFontName(preferred)
    if preferred and preferred ~= "" then
        local f = Font:getFace(preferred, 24)
        if f then
            return preferred
        end
    end
    for _, candidate in ipairs({ "noto/NotoSansCJKsc-Regular.otf", "NotoSansCJKsc-Regular.otf", "cfont" }) do
        if Font:getFace(candidate, 24) then
            return candidate
        end
    end
    return "cfont"
end

-- Helper: build a TextWidget guaranteed to fit within max_w and max_h without truncation.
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
        local ratio_w = (max_w and size.w > max_w and size.w > 0) and (max_w / size.w) or 1
        local ratio_h = (max_h and size.h > max_h and size.h > 0) and (max_h / size.h) or 1
        local ratio = math.min(ratio_w, ratio_h)
        if ratio >= 0.99 or sz <= 14 then
            break
        end
        tw:free()
        sz = math.max(14, math.floor(sz * ratio * 0.95))
    end
    return tw
end

-- Subtle dashed 田字格 guide painted behind the giant Chinese character
local TianZiGridWidget = Widget:extend{
    size = 400,
    show_grid = true,
}

function TianZiGridWidget:init()
    self.dimen = Geom:new{ w = self.size, h = self.size }
end

function TianZiGridWidget:paintTo(bb, x, y)
    if not self.show_grid then
        return
    end
    local s = self.size
    local mid = math.floor(s / 2)
    local thickness = math.max(1, math.floor(Screen:scaleBySize(1)))
    local dash = math.max(8, math.floor(Screen:scaleBySize(8)))
    local gap = math.max(6, math.floor(Screen:scaleBySize(6)))
    local step = dash + gap
    local inset = math.floor(Screen:scaleBySize(12))
    local color = Blitbuffer.COLOR_GRAY_D

    -- Horizontal dashed midline
    local dx = inset
    while dx < s - inset do
        local w = math.min(dash, s - inset - dx)
        bb:paintRect(x + dx, y + mid - math.floor(thickness / 2), w, thickness, color)
        dx = dx + step
    end

    -- Vertical dashed midline
    local dy = inset
    while dy < s - inset do
        local h = math.min(dash, s - inset - dy)
        bb:paintRect(x + mid - math.floor(thickness / 2), y + dy, thickness, h, color)
        dy = dy + step
    end
end

-- Large child-friendly touch button with bold SVG icon + Chinese text
local BigActionButton = InputContainer:extend{
    width = 300,
    height = 160,
    icon_file = nil,
    label = "",
    font_name = "cfont",
    background = Blitbuffer.COLOR_WHITE,
    border_color = Blitbuffer.COLOR_BLACK,
    callback = nil,
}

function BigActionButton:init()
    local border = math.max(2, Screen:scaleBySize(2.5))
    local radius = Screen:scaleBySize(14)
    local inner_w = self.width - border * 2
    local inner_h = self.height - border * 2

    local content
    if self.icon_file then
        local icon_size = math.min(math.floor(inner_h * 0.44), math.floor(inner_w * 0.24))
        local icon_widget = ImageWidget:new{
            file = self.icon_file,
            width = icon_size,
            height = icon_size,
            is_icon = true,
            alpha = true,
        }

        local label_px = math.min(math.floor(inner_h * 0.36), math.floor(inner_w * 0.22))
        local label_widget = makeFittedText(
            self.label,
            self.font_name,
            label_px,
            math.floor(inner_w * 0.56),
            math.floor(inner_h * 0.65),
            { bold = true, fgcolor = Blitbuffer.COLOR_BLACK }
        )

        content = HorizontalGroup:new{
            align = "center",
            icon_widget,
            HorizontalSpan:new{ width = Screen:scaleBySize(14) },
            label_widget,
        }
    else
        local label_px = math.min(math.floor(inner_h * 0.38), math.floor(inner_w * 0.16))
        content = makeFittedText(
            self.label,
            self.font_name,
            label_px,
            math.floor(inner_w * 0.84),
            math.floor(inner_h * 0.65),
            { bold = true, fgcolor = Blitbuffer.COLOR_BLACK }
        )
    end

    self.frame = FrameContainer:new{
        bordersize = border,
        color = self.border_color,
        background = self.background,
        radius = radius,
        padding = 0,
        margin = 0,
        CenterContainer:new{
            dimen = Geom:new{ w = inner_w, h = inner_h },
            content,
        },
    }

    self.dimen = self.frame:getSize()
    self[1] = self.frame
    self.ges_events = {
        TapAction = {
            GestureRange:new{
                ges = "tap",
                range = function() return self.dimen end,
            },
        },
    }
end

function BigActionButton:onTapAction()
    if self.callback then
        self.callback()
    end
    return true
end

-- Main Flashcard Screen
local ShiziCardScreen = InputContainer:extend{
    session = nil,
    plugin_path = nil,
    prefs = nil,
    on_save = nil,
    on_finish = nil,
    on_close = nil,
    on_show_wordlist = nil,
    on_open_frontlight = nil,
    on_retry_missed = nil,
}

function ShiziCardScreen:init()
    self.font_name = getFontName(self.prefs and self.prefs.font_name)
    self.show_grid = not (self.prefs and self.prefs.show_grid == false)
    self.revealed = false
    self.cards_shown = 0
    self.last_tap_ts = 0
    self.screen_w = Screen:getWidth()
    self.screen_h = Screen:getHeight()
    self.dimen = Geom:new{ x = 0, y = 0, w = self.screen_w, h = self.screen_h }
    self.covers_fullscreen = true
    self.stop_events_propagation = true

    if Device:hasKeys() then
        self.key_events = {
            Close = { { Device.input.group.Back } },
        }
    end

    self:rebuild("full", true)
end

function ShiziCardScreen:onScreenResize()
    self:rebuild("full")
    return true
end

function ShiziCardScreen:iconPath(name)
    local base = self.plugin_path or "plugins/shizi.koplugin"
    return base .. "/icons/" .. name
end

function ShiziCardScreen:getSubtitle()
    local p = self.session:progress()
    if self.session:isFinished() then
        local s = self.session:summary()
        return string.format("共 %d 字 · 一次认识 %d · 需强化 %d", s.total_unique, s.first_try_know, s.first_try_unknow)
    end
    return string.format("第 %d / %d 字 · 认识 %d · 不认识 %d",
        p.current, p.total, p.first_try_know, p.first_try_unknow)
end

function ShiziCardScreen:buildCardStage(card, middle_h, content_w)
    local item = card.item
    local is_landscape = self.screen_w > self.screen_h

    -- Reserve fixed pinyin header slot above 田字格 so revealing pinyin causes zero vertical shift
    local pinyin_h = math.floor(Screen:scaleBySize(is_landscape and 48 or 60))
    local pinyin_gap = math.floor(Screen:scaleBySize(12))
    local meta_h = math.floor(Screen:scaleBySize(36))
    local avail_h = math.max(160, middle_h - pinyin_h - pinyin_gap - meta_h - Screen:scaleBySize(24))

    -- Left giant character tile + right two words column
    local gap_w = math.floor(content_w * 0.045)
    local max_tile_w = math.floor(content_w * (is_landscape and 0.46 or 0.52))
    local max_tile_h = math.floor(avail_h * (is_landscape and 0.88 or 0.78))
    local tile_size = math.max(180, math.min(max_tile_w, max_tile_h))
    local words_col_w = math.max(160, content_w - tile_size - gap_w)

    local tile_border = math.max(2, Screen:scaleBySize(2.5))
    local tile_inner = tile_size - tile_border * 2

    -- Pinyin header: blank before reveal, giant tone-marked pinyin after tapping 「查看答案」
    local pinyin_slot
    if self.revealed and item.pinyin and item.pinyin ~= "" then
        local pinyin_widget = makeFittedText(
            item.pinyin,
            "cfont",
            math.floor(pinyin_h * 0.82),
            tile_size,
            pinyin_h,
            { bold = true, fgcolor = Blitbuffer.COLOR_BLACK }
        )
        pinyin_slot = CenterContainer:new{
            dimen = Geom:new{ w = tile_size, h = pinyin_h },
            pinyin_widget,
        }
    else
        pinyin_slot = VerticalSpan:new{ width = pinyin_h }
    end

    -- Giant character (fills ~74% of the 田字格 box)
    local char_widget = makeFittedText(
        item.char,
        self.font_name,
        math.floor(tile_inner * 0.76),
        math.floor(tile_inner * 0.84),
        math.floor(tile_inner * 0.84),
        { bold = false, fgcolor = Blitbuffer.COLOR_BLACK }
    )

    local tile_body = OverlapGroup:new{
        dimen = Geom:new{ w = tile_inner, h = tile_inner },
        TianZiGridWidget:new{
            size = tile_inner,
            show_grid = self.show_grid,
        },
        CenterContainer:new{
            dimen = Geom:new{ w = tile_inner, h = tile_inner },
            char_widget,
        },
    }

    local char_tile = FrameContainer:new{
        bordersize = tile_border,
        color = Blitbuffer.COLOR_BLACK,
        background = Blitbuffer.COLOR_WHITE,
        radius = Screen:scaleBySize(14),
        padding = 0,
        margin = 0,
        tile_body,
    }

    local left_col = VerticalGroup:new{
        align = "center",
        pinyin_slot,
        VerticalSpan:new{ width = pinyin_gap },
        char_tile,
    }

    -- Two words stacked vertically beside the giant character (always no pinyin)
    local word_gap = math.floor(tile_size * 0.10)
    local word_box_h = math.min(math.floor((tile_size - word_gap) * 0.44), math.floor(tile_size * 0.40))
    local word_border = math.max(1, Screen:scaleBySize(1.5))
    local word_inner_w = words_col_w - word_border * 2 - Screen:scaleBySize(20)
    local word_inner_h = word_box_h - word_border * 2 - Screen:scaleBySize(12)
    local word_desired_px = math.min(math.floor(word_inner_h * 0.62), math.floor(word_inner_w * 0.28))

    local function buildWordPill(word_text)
        local w_text = makeFittedText(
            word_text,
            self.font_name,
            word_desired_px,
            word_inner_w,
            word_inner_h,
            { bold = false, fgcolor = Blitbuffer.COLOR_BLACK }
        )
        return FrameContainer:new{
            bordersize = word_border,
            color = self.revealed and Blitbuffer.COLOR_GRAY_5 or Blitbuffer.COLOR_GRAY_9,
            background = Blitbuffer.COLOR_WHITE,
            radius = Screen:scaleBySize(12),
            padding = 0,
            margin = 0,
            CenterContainer:new{
                dimen = Geom:new{ w = words_col_w - word_border * 2, h = word_box_h - word_border * 2 },
                w_text,
            },
        }
    end

    local right_col = VerticalGroup:new{
        align = "center",
        VerticalSpan:new{ width = pinyin_h + pinyin_gap },
        CenterContainer:new{
            dimen = Geom:new{ w = words_col_w, h = tile_size },
            VerticalGroup:new{
                align = "center",
                buildWordPill(item.words[1]),
                VerticalSpan:new{ width = word_gap },
                buildWordPill(item.words[2]),
            },
        },
    }

    local card_row = HorizontalGroup:new{
        align = "top",
        left_col,
        HorizontalSpan:new{ width = gap_w },
        right_col,
    }

    -- Quiet meta line below the card (lesson name + gentle retry/review badge, no pinyin!)
    local meta_parts = {}
    if card.is_retry then
        meta_parts[#meta_parts + 1] = FrameContainer:new{
            bordersize = Size.border.default,
            color = Blitbuffer.COLOR_GRAY_5,
            background = Blitbuffer.COLOR_GRAY_E,
            radius = Screen:scaleBySize(8),
            padding_top = Screen:scaleBySize(2),
            padding_bottom = Screen:scaleBySize(2),
            padding_left = Screen:scaleBySize(10),
            padding_right = Screen:scaleBySize(10),
            TextWidget:new{
                text = "再认一次",
                face = Font:getFace("xx_smallinfofont", 16),
                bold = true,
                fgcolor = Blitbuffer.COLOR_BLACK,
            },
        }
        meta_parts[#meta_parts + 1] = HorizontalSpan:new{ width = Screen:scaleBySize(12) }
    elseif card.initial_status == "due_hard" then
        meta_parts[#meta_parts + 1] = FrameContainer:new{
            bordersize = Size.border.default,
            color = Blitbuffer.COLOR_GRAY_7,
            background = Blitbuffer.COLOR_WHITE,
            radius = Screen:scaleBySize(8),
            padding_top = Screen:scaleBySize(2),
            padding_bottom = Screen:scaleBySize(2),
            padding_left = Screen:scaleBySize(10),
            padding_right = Screen:scaleBySize(10),
            TextWidget:new{
                text = "记忆强化",
                face = Font:getFace("xx_smallinfofont", 16),
                fgcolor = Blitbuffer.COLOR_GRAY_3,
            },
        }
        meta_parts[#meta_parts + 1] = HorizontalSpan:new{ width = Screen:scaleBySize(12) }
    elseif card.initial_status == "due" then
        meta_parts[#meta_parts + 1] = TextWidget:new{
            text = "复习巩固  ·  ",
            face = Font:getFace("xx_smallinfofont", 16),
            fgcolor = Blitbuffer.COLOR_DARK_GRAY,
        }
    end

    local lesson_text = item.lesson or ""
    if item.poly then
        lesson_text = lesson_text .. "（多音字）"
    end
    if self.revealed then
        lesson_text = (lesson_text ~= "" and (lesson_text .. "  ·  ") or "") .. "请核对拼音后选择认识或不认识"
    else
        lesson_text = (lesson_text ~= "" and (lesson_text .. "  ·  ") or "") .. "先自己读一读，再点「查看答案」"
    end
    meta_parts[#meta_parts + 1] = TextWidget:new{
        text = lesson_text,
        face = Font:getFace("xx_smallinfofont", 17),
        fgcolor = Blitbuffer.COLOR_DARK_GRAY,
    }

    local meta_row = HorizontalGroup:new{ align = "center" }
    for _, part in ipairs(meta_parts) do
        meta_row[#meta_row + 1] = part
    end

    return CenterContainer:new{
        dimen = Geom:new{ w = self.screen_w, h = middle_h },
        VerticalGroup:new{
            align = "center",
            card_row,
            VerticalSpan:new{ width = Screen:scaleBySize(22) },
            meta_row,
        },
    }
end

function ShiziCardScreen:buildSummaryStage(middle_h, content_w)
    local s = self.session:summary()
    local headline = makeFittedText(
        "太棒了！本轮识字完成！",
        self.font_name,
        math.floor(Screen:scaleBySize(34)),
        content_w,
        Screen:scaleBySize(60),
        { bold = true }
    )

    local stat_face = Font:getFace("cfont", 22)
    local sub_face = Font:getFace("smallinfofont", 19)

    local lines = VerticalGroup:new{
        align = "center",
        headline,
        VerticalSpan:new{ width = Screen:scaleBySize(24) },
        TextWidget:new{
            text = string.format("本轮练习生字：%d 个", s.total_unique),
            face = stat_face,
        },
        VerticalSpan:new{ width = Screen:scaleBySize(10) },
        TextWidget:new{
            text = string.format("一次就认识：%d 个", s.first_try_know),
            face = stat_face,
        },
        VerticalSpan:new{ width = Screen:scaleBySize(10) },
        TextWidget:new{
            text = string.format("需记忆曲线强化：%d 个", s.first_try_unknow),
            face = stat_face,
        },
    }

    if s.first_try_unknow > 0 then
        local parts = {}
        local limit = math.min(#s.missed_items, 12)
        for i = 1, limit do
            local it = s.missed_items[i]
            if it.pinyin and it.pinyin ~= "" then
                parts[#parts + 1] = string.format("%s(%s)", it.char, it.pinyin)
            else
                parts[#parts + 1] = it.char
            end
        end
        local missed_str = table.concat(parts, "  ")
        if #s.missed_items > limit then
            missed_str = missed_str .. " ..."
        end
        lines[#lines + 1] = VerticalSpan:new{ width = Screen:scaleBySize(20) }
        lines[#lines + 1] = FrameContainer:new{
            bordersize = Size.border.default,
            color = Blitbuffer.COLOR_GRAY_9,
            background = Blitbuffer.COLOR_GRAY_E,
            radius = Screen:scaleBySize(10),
            padding = Screen:scaleBySize(14),
            VerticalGroup:new{
                align = "center",
                TextWidget:new{
                    text = "这些字已加入记忆曲线，明天继续强化：",
                    face = sub_face,
                    fgcolor = Blitbuffer.COLOR_GRAY_3,
                },
                VerticalSpan:new{ width = Screen:scaleBySize(8) },
                TextWidget:new{
                    text = missed_str,
                    face = Font:getFace("cfont", 22),
                    max_width = math.floor(content_w * 0.88),
                },
            },
        }
    else
        lines[#lines + 1] = VerticalSpan:new{ width = Screen:scaleBySize(18) }
        lines[#lines + 1] = TextWidget:new{
            text = "全部一次认出，真厉害！",
            face = sub_face,
            fgcolor = Blitbuffer.COLOR_GRAY_3,
        }
    end

    return CenterContainer:new{
        dimen = Geom:new{ w = self.screen_w, h = middle_h },
        lines,
    }
end

function ShiziCardScreen:buildBottomBar(content_w, bottom_h)
    local is_finished = self.session:isFinished()
    local btn_gap = math.floor(content_w * 0.045)
    local btn_h = math.min(math.floor(bottom_h * 0.72), math.floor(Screen:scaleBySize(116)))
    local btn_w = math.floor((content_w - btn_gap) / 2)

    local row
    if not is_finished then
        if not self.revealed then
            row = BigActionButton:new{
                width = math.floor(content_w * 0.72),
                height = btn_h,
                icon_file = nil,
                label = "查看答案",
                font_name = self.font_name,
                background = Blitbuffer.COLOR_GRAY_E,
                border_color = Blitbuffer.COLOR_BLACK,
                callback = function() self:handleReveal() end,
            }
        else
            local know_btn = BigActionButton:new{
                width = btn_w,
                height = btn_h,
                icon_file = self:iconPath("shizi_check.svg"),
                label = "认识",
                font_name = self.font_name,
                background = Blitbuffer.COLOR_GRAY_E,
                border_color = Blitbuffer.COLOR_BLACK,
                callback = function() self:handleAnswer(true) end,
            }
            local unknow_btn = BigActionButton:new{
                width = btn_w,
                height = btn_h,
                icon_file = self:iconPath("shizi_cross.svg"),
                label = "不认识",
                font_name = self.font_name,
                background = Blitbuffer.COLOR_WHITE,
                border_color = Blitbuffer.COLOR_BLACK,
                callback = function() self:handleAnswer(false) end,
            }
            row = HorizontalGroup:new{
                align = "center",
                know_btn,
                HorizontalSpan:new{ width = btn_gap },
                unknow_btn,
            }
        end
    else
        local s = self.session:summary()
        local done_btn = BigActionButton:new{
            width = (#s.missed_items > 0) and btn_w or math.floor(content_w * 0.65),
            height = btn_h,
            icon_file = self:iconPath("shizi_check.svg"),
            label = "返回单元",
            font_name = self.font_name,
            background = Blitbuffer.COLOR_GRAY_E,
            border_color = Blitbuffer.COLOR_BLACK,
            callback = function() self:closeScreen() end,
        }
        if #s.missed_items > 0 and self.on_retry_missed then
            local retry_btn = BigActionButton:new{
                width = btn_w,
                height = btn_h,
                icon_file = self:iconPath("shizi_cross.svg"),
                label = "再练错字",
                font_name = self.font_name,
                background = Blitbuffer.COLOR_WHITE,
                border_color = Blitbuffer.COLOR_BLACK,
                callback = function()
                    local items = s.missed_items
                    self:closeScreen()
                    self.on_retry_missed(items)
                end,
            }
            row = HorizontalGroup:new{
                align = "center",
                retry_btn,
                HorizontalSpan:new{ width = btn_gap },
                done_btn,
            }
        else
            row = done_btn
        end
    end

    return CenterContainer:new{
        dimen = Geom:new{ w = self.screen_w, h = bottom_h },
        row,
    }
end

function ShiziCardScreen:rebuild(refresh_mode, skip_dirty)
    if self[1] then
        self[1]:free()
    end

    self.screen_w = Screen:getWidth()
    self.screen_h = Screen:getHeight()
    self.dimen = Geom:new{ x = 0, y = 0, w = self.screen_w, h = self.screen_h }

    local margin_h = math.floor(self.screen_w * 0.045)
    local content_w = self.screen_w - margin_h * 2

    local title_bar = TitleBar:new{
        width = self.screen_w,
        fullscreen = true,
        align = "center",
        with_bottom_line = true,
        show_parent = self,
        title = self.session.title,
        subtitle = self:getSubtitle(),
        left_icon = "chevron.left",
        left_icon_tap_callback = function() self:closeScreen() end,
        right_icon = "appbar.menu",
        right_icon_tap_callback = function() self:showSessionMenu() end,
    }

    local is_landscape = self.screen_w > self.screen_h
    local top_h = title_bar:getHeight()
    local chase_h = math.floor(Screen:scaleBySize(is_landscape and 54 or 92))
    local chase_box_h = chase_h + math.floor(Screen:scaleBySize(is_landscape and 6 or 14))
    local bottom_h = math.floor(self.screen_h * (is_landscape and 0.22 or 0.175))
    local bottom_pad = math.floor(Screen:scaleBySize(12))
    local middle_h = math.max(200, self.screen_h - top_h - chase_box_h - bottom_h - bottom_pad)

    local middle_widget
    if self.session:isFinished() then
        middle_widget = self:buildSummaryStage(middle_h, content_w)
    else
        middle_widget = self:buildCardStage(self.session:current(), middle_h, content_w)
    end

    local p = self.session:progress()
    local is_finished = self.session:isFinished()
    local done_count = is_finished and p.total or math.max(0, p.current - 1)
    local rem_count = is_finished and 0 or p.remaining
    local chase_widget = CenterContainer:new{
        dimen = Geom:new{ w = self.screen_w, h = chase_box_h },
        CatMouseProgressWidget:new{
            width = content_w,
            height = chase_h,
            done = done_count,
            total = p.total,
            remaining = rem_count,
            step = self.cards_shown,
            finished = is_finished,
            plugin_path = self.plugin_path,
        },
    }

    local bottom_widget = self:buildBottomBar(content_w, bottom_h)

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
            middle_widget,
            chase_widget,
            bottom_widget,
            VerticalSpan:new{ width = bottom_pad },
        },
    }

    if not skip_dirty then
        UIManager:setDirty(self, function()
            return refresh_mode or "ui", self.dimen
        end)
    end
end

function ShiziCardScreen:onShow()
    UIManager:setDirty(self, function()
        return "flashui", self.dimen
    end)
    return true
end

function ShiziCardScreen:_checkDebounce()
    local now_mono = time.now()
    if self.last_tap_ts ~= 0 and time.since(self.last_tap_ts) < TAP_DEBOUNCE then
        return false
    end
    self.last_tap_ts = now_mono
    return true
end

function ShiziCardScreen:handleReveal()
    if not self:_checkDebounce() then
        return
    end
    if self.session:isFinished() or self.revealed then
        return
    end
    self.revealed = true
    self:rebuild("ui")
end

function ShiziCardScreen:handleAnswer(is_known)
    if not self:_checkDebounce() then
        return
    end
    if self.session:isFinished() or not self.revealed then
        return
    end

    self.session:answer(is_known, os.time())
    if self.on_save then
        self.on_save()
    end

    self.revealed = false
    self.cards_shown = self.cards_shown + 1
    local refresh_mode = (self.cards_shown % FULL_REFRESH_EVERY == 0 or self.session:isFinished()) and "full" or "ui"
    self:rebuild(refresh_mode)
end

function ShiziCardScreen:handleUndo()
    if not self.session:canUndo() then
        return
    end
    if self.session:undo() then
        if self.on_save then
            self.on_save()
        end
        self.revealed = false
        self:rebuild("ui")
    end
end

function ShiziCardScreen:showSessionMenu()
    local dialog
    local function close()
        UIManager:close(dialog)
    end
    local buttons = {
        {{
            text = "撤销上一字",
            enabled = self.session:canUndo(),
            callback = function()
                close()
                self:handleUndo()
            end,
        }},
    }
    if self.on_open_frontlight then
        buttons[#buttons + 1] = {{
            text = "调节背光亮度",
            callback = function()
                close()
                self.on_open_frontlight()
            end,
        }}
    end
    if self.on_show_wordlist then
        buttons[#buttons + 1] = {{
            text = "查看本组字表与记忆状态",
            callback = function()
                close()
                self.on_show_wordlist()
            end,
        }}
    end
    buttons[#buttons + 1] = {{
        text = "返回单元选择",
        callback = function()
            close()
            self:closeScreen()
        end,
    }}
    buttons[#buttons + 1] = {{
        text = "继续练习",
        callback = close,
    }}
    dialog = ButtonDialog:new{
        title = self.session.title,
        buttons = buttons,
    }
    UIManager:show(dialog)
end

function ShiziCardScreen:closeScreen()
    UIManager:close(self)
    if self.on_close then
        self.on_close()
    end
end

function ShiziCardScreen:onClose()
    self:closeScreen()
    return true
end

function ShiziCardScreen:onCloseWidget()
    if self[1] then
        self[1]:free()
        self[1] = nil
    end
    UIManager:setDirty(nil, "ui")
end

return ShiziCardScreen
