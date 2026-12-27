-- A fixed fishing spot, shared by reading and writing practice.
local Blitbuffer = require("ffi/blitbuffer")
local Screen = require("device").screen
local Font = require("ui/font")
local Geom = require("ui/geometry")
local ImageWidget = require("ui/widget/imagewidget")
local TextWidget = require("ui/widget/textwidget")
local Widget = require("ui/widget/widget")
local Cat = require("shizi_cat")

local FishingProgress = Widget:extend{
    width = 600,
    height = 110,
    done = 0,  -- Correct answers, including successful retries
    total = 1, -- Number of cards at the start, before any retries
    finished = false,
    plugin_path = "plugins/shizi.koplugin",
}

function FishingProgress:getCaption()
    if self.done == self.total then
        return string.format("钓到 %d 条鱼！", Cat.FISH_PER_ROUND)
            .. (self.level_notice or string.format("小猫经验 +%d", self.done))
    elseif self.level_notice then
        return self.level_notice
    elseif self.finished then
        return string.format("小猫经验 +%d · 和它一起再练练吧！", self.done)
    elseif self.done == 0 then
        return string.format("答对一字走一步 · 共 %d 步 · 全对奖 %d 条鱼", self.total, Cat.FISH_PER_ROUND)
    end
    return string.format("答对 %d / %d 字 · 经验 +%d · 还差 %d 步", self.done, self.total, self.done, self.total - self.done)
end

function FishingProgress:init()
    self.dimen = Geom:new{ w = self.width, h = self.height }
    self.total = math.max(1, self.total)
    self.done = math.max(0, math.min(self.done, self.total))
    local compact = self.height < Screen:scaleBySize(56)
    self.caption_widget = TextWidget:new{
        text = self:getCaption(),
        face = Font:getFace("xx_smallinfofont", compact and 14 or 16),
        bold = self.done == self.total,
        fgcolor = Blitbuffer.COLOR_BLACK,
        max_width = self.width,
        padding = 0,
    }
    self.caption_size = self.caption_widget:getSize()
    -- Reserve a fixed caption band so text metrics can't shift the fishing spot.
    self.stage_h = self.height - Screen:scaleBySize(compact and 23 or 28)
    self.track_h = math.max(2, Screen:scaleBySize(3))
    self.cat_h = math.min(self.stage_h - self.track_h, Screen:scaleBySize(62))
    self.cat_w = math.floor(self.cat_h * 1.5)
    self.fish_h = math.floor(self.cat_h * 0.64)
    self.fish_w = math.floor(self.fish_h * 1.5)

    local icons = self.plugin_path .. "/icons/"
    self.cat_icon = ImageWidget:new{
        file = icons .. (self.done % 2 == 0 and "shizi_cat_1.svg" or "shizi_cat_2.svg"),
        width = self.cat_w, height = self.cat_h, is_icon = true, alpha = true,
    }
    self.fish_icon = ImageWidget:new{
        file = icons .. "shizi_fish.svg",
        width = self.fish_w, height = self.fish_h, is_icon = true, alpha = true,
    }

    -- The float meets the fish's mouth. Never snap to the end on a failed last retry.
    self.fish_x = self.width - self.fish_w
    local travel = self.fish_x - self.cat_w + math.floor(self.cat_h * 0.16)
    self.cat_x = math.floor(travel * self.done / self.total)
end

function FishingProgress:paintTo(bb, x, y)
    local track_y = y + self.stage_h - self.track_h
    bb:paintRect(x, track_y, self.width, self.track_h, Blitbuffer.COLOR_GRAY_D)
    if self.done > 0 then
        local fill = self.done == self.total and self.width or self.cat_x + math.floor(self.cat_w * 0.4)
        bb:paintRect(x, track_y, fill, self.track_h, Blitbuffer.COLOR_GRAY_5)
    end

    -- A staggered trail of footprints on the bank.
    local step = Screen:scaleBySize(18)
    local dot = math.max(2, Screen:scaleBySize(2))
    for i = 1, math.floor(self.cat_x / step) do
        local px = x + i * step - 4 * dot
        local py = track_y - (3 + i % 2 * 2) * dot
        bb:paintRect(px, py, 2 * dot, 2 * dot, Blitbuffer.COLOR_GRAY_7)
        bb:paintRect(px + 2 * dot, py - dot, dot, dot, Blitbuffer.COLOR_GRAY_7)
        bb:paintRect(px + 3 * dot, py + dot, dot, dot, Blitbuffer.COLOR_GRAY_7)
    end

    self.cat_icon:paintTo(bb, x + self.cat_x, track_y - self.cat_h)
    self.fish_icon:paintTo(bb, x + self.fish_x, track_y - self.fish_h)
    self.caption_widget:paintTo(bb, x + math.floor((self.width - self.caption_size.w) / 2),
        y + self.height - self.caption_size.h)
end

function FishingProgress:free()
    self.cat_icon:free()
    self.fish_icon:free()
    self.caption_widget:free()
end

return FishingProgress
