-- Playful "Cat Chasing Mouse" (猫捉老鼠) progress bar widget for shizi.koplugin.
-- Shared by both 识字 (shizi_card.lua) and 写字 (xiezi_card.lua).

local Blitbuffer = require("ffi/blitbuffer")
local Device = require("device")
local Font = require("ui/font")
local Geom = require("ui/geometry")
local ImageWidget = require("ui/widget/imagewidget")
local TextWidget = require("ui/widget/textwidget")
local Widget = require("ui/widget/widget")
local Screen = Device.screen

local CatMouseProgressWidget = Widget:extend{
    width = 600,
    height = 110,
    done = 0,
    total = 1,
    remaining = 1,
    step = 0,
    finished = false,
    plugin_path = "plugins/shizi.koplugin",
}

function CatMouseProgressWidget:iconPath(name)
    local base = self.plugin_path or "plugins/shizi.koplugin"
    return base .. "/icons/" .. name
end

function CatMouseProgressWidget:getCaption()
    local done = math.max(0, self.done or 0)
    local total = math.max(1, self.total or 1)
    local rem = math.max(0, self.remaining or (total - done))
    if self.finished then
        return "抓到小老鼠啦！本轮大功告成！"
    elseif done == 0 then
        return string.format("小猫出发啦！共 %d 个字，追上小老鼠！", total)
    elseif rem <= 1 then
        return "就在眼前！最后 1 个字就抓到啦！"
    elseif rem <= 5 then
        return string.format("快追上啦！还差 %d 个字！", rem)
    else
        return string.format("进度 %d / %d  ·  还差 %d 个字追上小老鼠", done, total, rem)
    end
end

function CatMouseProgressWidget:init()
    self.dimen = Geom:new{ w = self.width, h = self.height }

    local caption_text = self:getCaption()
    local is_compact = self.height < Screen:scaleBySize(56)
    local caption_font_sz = is_compact and 14 or 16
    self.caption_widget = TextWidget:new{
        text = caption_text,
        face = Font:getFace("xx_smallinfofont", caption_font_sz),
        bold = self.finished or (not self.finished and (self.remaining or 99) <= 5 and (self.done or 0) > 0),
        fgcolor = self.finished and Blitbuffer.COLOR_BLACK or Blitbuffer.COLOR_GRAY_3,
        max_width = self.width,
        padding = 0,
    }
    local cap_sz = self.caption_widget:getSize()
    self.caption_h = cap_sz.h
    self.caption_gap = math.max(4, math.floor(Screen:scaleBySize(is_compact and 4 or 7)))
    self.stage_h = math.max(32, self.height - self.caption_h - self.caption_gap)

    self.track_h = math.max(4, math.floor(Screen:scaleBySize(3.5)))
    local sprite_avail_h = math.max(24, self.stage_h - self.track_h - math.floor(Screen:scaleBySize(2)))

    self.cat_h = math.min(sprite_avail_h, math.floor(Screen:scaleBySize(62)))
    self.cat_w = math.floor(self.cat_h * 1.5)
    self.mouse_h = math.max(22, math.floor(self.cat_h * 0.74))
    self.mouse_w = math.floor(self.mouse_h * 1.5)

    local pose = ((self.step or self.done or 0) % 2 == 0) and 1 or 2
    local cat_file = self:iconPath(pose == 1 and "shizi_cat_1.svg" or "shizi_cat_2.svg")
    local mouse_file = self:iconPath(pose == 1 and "shizi_mouse_1.svg" or "shizi_mouse_2.svg")

    self.cat_icon = ImageWidget:new{
        file = cat_file,
        width = self.cat_w,
        height = self.cat_h,
        is_icon = true,
        alpha = true,
    }
    self.mouse_icon = ImageWidget:new{
        file = mouse_file,
        width = self.mouse_w,
        height = self.mouse_h,
        is_icon = true,
        alpha = true,
    }

    -- Compute chase coordinates (cat runs 0 -> 100%, mouse flees ahead and gets caught at 100%)
    local ratio
    if self.finished then
        ratio = 1
    elseif (self.total or 0) > 0 then
        ratio = math.max(0, math.min(1, (self.done or 0) / self.total))
    else
        ratio = 0
    end
    self.ratio = ratio

    local cat_max_x = math.max(0, self.width - self.cat_w - math.floor(self.mouse_w * 0.78))
    local mouse_max_x = math.max(0, self.width - self.mouse_w)
    local mouse_start_x = math.min(
        mouse_max_x,
        math.max(self.cat_w + math.floor(self.width * 0.16), math.floor(self.width * 0.34))
    )

    self.cat_x = math.floor(cat_max_x * ratio)
    self.mouse_x = math.floor(mouse_start_x + (mouse_max_x - mouse_start_x) * ratio)
end

function CatMouseProgressWidget:paintTo(bb, x, y)
    local track_y = y + self.stage_h - self.track_h

    -- Base track
    bb:paintRect(x, track_y, self.width, self.track_h, Blitbuffer.COLOR_GRAY_E)

    -- Filled progress behind cat
    local fill_w = math.min(self.width, math.max(0, self.cat_x + math.floor(self.cat_w * 0.48)))
    if fill_w > 0 then
        bb:paintRect(x, track_y, fill_w, self.track_h, Blitbuffer.COLOR_GRAY_5)
    end

    -- Cute paw-print dots along the chased path behind the cat
    local paw_step = math.max(16, math.floor(Screen:scaleBySize(16)))
    local paw_dot = math.max(3, math.floor(Screen:scaleBySize(2.5)))
    local paw_limit = self.cat_x - paw_dot * 3
    local px = math.floor(paw_step * 0.4)
    local alt = 0
    while px < paw_limit do
        local py = track_y - paw_dot - math.floor(Screen:scaleBySize(3)) - (alt * math.floor(Screen:scaleBySize(3)))
        bb:paintRect(x + px, py, paw_dot, paw_dot, Blitbuffer.COLOR_GRAY_7)
        bb:paintRect(x + px + paw_dot + 2, py - 2, math.max(2, paw_dot - 1), math.max(2, paw_dot - 1), Blitbuffer.COLOR_GRAY_9)
        px = px + paw_step
        alt = 1 - alt
    end

    -- Dashed chase trail between cat nose and mouse tail
    local trail_start = self.cat_x + self.cat_w + math.floor(Screen:scaleBySize(4))
    local trail_end = self.mouse_x - math.floor(Screen:scaleBySize(4))
    local dash = math.max(8, math.floor(Screen:scaleBySize(7)))
    local gap = math.max(6, math.floor(Screen:scaleBySize(6)))
    local dx = trail_start
    local trail_y = track_y - math.floor(Screen:scaleBySize(6))
    local trail_h = math.max(2, math.floor(Screen:scaleBySize(1.5)))
    while dx < trail_end do
        local dw = math.min(dash, trail_end - dx)
        bb:paintRect(x + dx, trail_y, dw, trail_h, Blitbuffer.COLOR_GRAY_9)
        dx = dx + dash + gap
    end

    -- Small end marker on right edge of track
    local end_h = self.track_h + math.floor(Screen:scaleBySize(6))
    bb:paintRect(x + self.width - math.max(2, math.floor(Screen:scaleBySize(2))),
        track_y - math.floor(Screen:scaleBySize(4)),
        math.max(2, math.floor(Screen:scaleBySize(2))),
        end_h,
        Blitbuffer.COLOR_GRAY_5)

    -- Paint mouse first, then cat (so when caught at 100% the cat sits cleanly over the mouse edge)
    local mouse_y = track_y - self.mouse_h + math.floor(Screen:scaleBySize(2))
    local cat_y = track_y - self.cat_h + math.floor(Screen:scaleBySize(2))
    self.mouse_icon:paintTo(bb, x + self.mouse_x, mouse_y)
    self.cat_icon:paintTo(bb, x + self.cat_x, cat_y)

    -- Centered caption below track
    local cap_sz = self.caption_widget:getSize()
    local cap_x = x + math.floor((self.width - cap_sz.w) / 2)
    local cap_y = y + self.stage_h + self.caption_gap
    self.caption_widget:paintTo(bb, cap_x, cap_y)
end

function CatMouseProgressWidget:free()
    if self.cat_icon then
        self.cat_icon:free()
    end
    if self.mouse_icon then
        self.mouse_icon:free()
    end
    if self.caption_widget then
        self.caption_widget:free()
    end
end

return CatMouseProgressWidget
