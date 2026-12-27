-- Full-screen cat companion and the smaller entry on the home screen.
local Blitbuffer = require("ffi/blitbuffer")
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
local TextWidget = require("ui/widget/textwidget")
local TitleBar = require("ui/widget/titlebar")
local UIManager = require("ui/uimanager")
local VerticalGroup = require("ui/widget/verticalgroup")
local VerticalSpan = require("ui/widget/verticalspan")
local Cat = require("shizi_cat")
local Screen = Device.screen

local function text(label, size, bold, width)
    return TextWidget:new{
        text = label,
        face = Font:getFace("cfont", size),
        bold = bold or false,
        max_width = width,
        padding = 0,
    }
end

local function image(path, name, w, h)
    return ImageWidget:new{
        file = (path or "plugins/shizi.koplugin") .. "/icons/shizi_" .. name .. ".svg",
        width = w, height = h, is_icon = true, alpha = true,
    }
end

local function portrait(path, expression, height)
    local width = math.floor(height * 440 / 320)
    return OverlapGroup:new{
        dimen = Geom:new{ w = width, h = height },
        image(path, "kitten", width, height),
        image(path, expression, width, height),
    }
end

local TapTarget = InputContainer:extend{}

function TapTarget:init()
    -- OverlapGroup returns a plain size table, but GestureRange calls Geom:contains.
    local size = self[1]:getSize()
    self.dimen = Geom:new{ w = size.w, h = size.h }
    self.ges_events = {
        TapCatAction = {
            GestureRange:new{ ges = "tap", range = function() return self.dimen end },
        },
    }
end

function TapTarget:onTapCatAction()
    self.callback()
    return true
end

local function button(width, height, content, callback, filled)
    local border = math.max(2, Screen:scaleBySize(2))
    return TapTarget:new{
        callback = callback,
        FrameContainer:new{
            bordersize = border,
            color = Blitbuffer.COLOR_BLACK,
            background = filled and Blitbuffer.COLOR_GRAY_E or Blitbuffer.COLOR_WHITE,
            radius = Screen:scaleBySize(14),
            padding = 0,
            margin = 0,
            CenterContainer:new{
                dimen = Geom:new{ w = width - 2 * border, h = height - 2 * border },
                content,
            },
        },
    }
end

local function fishCount(path, count)
    local h = Screen:scaleBySize(24)
    return HorizontalGroup:new{
        align = "center",
        image(path, "fish", math.floor(h * 1.5), h),
        HorizontalSpan:new{ width = Screen:scaleBySize(7) },
        text(string.format("鱼篓 %d 条", count), 19),
    }
end

local CatScreen = InputContainer:extend{}

function CatScreen.homeButton(path, width, height, callback)
    local row = HorizontalGroup:new{
        align = "center",
        portrait(path, "content", math.floor(height * 0.8)),
        HorizontalSpan:new{ width = Screen:scaleBySize(12) },
        text("我的小猫", 25, true),
        HorizontalSpan:new{ width = math.floor(width * 0.09) },
        fishCount(path, Cat.status().fish),
    }
    return button(width, height, row, callback)
end

function CatScreen:init()
    self.covers_fullscreen = true
    self.stop_events_propagation = true
    if Device:hasKeys() then
        self.key_events = { Close = { { Device.input.group.Back } } }
    end
    self.refresh_hunger = function()
        self.response, self.expression = nil, nil
        self:rebuild()
    end
    self:rebuild(true)
end

local pats = {
    "呼噜呼噜……再摸摸我的头吧！",
    "喵呜！我也喜欢你！",
    "小猫用脑袋蹭了蹭你的手。",
}

function CatScreen:pet()
    self.pat_index = (self.pat_index or 0) % #pats + 1
    self.response = pats[self.pat_index]
    self.expression = self.pat_index == 2 and "content" or "happy"
    self:rebuild()
end

function CatScreen:feed()
    local fed, message = Cat.feed()
    self.response = message
    self.expression = fed and "happy" or nil
    self:rebuild()
end

function CatScreen:rebuild(skip_dirty)
    UIManager:unschedule(self.refresh_hunger)
    if self[1] then self[1]:free() end
    local status = Cat.status()
    if status.refresh_in then
        UIManager:scheduleIn(status.refresh_in, self.refresh_hunger)
    end
    local width, height = Screen:getWidth(), Screen:getHeight()
    self.dimen = Geom:new{ x = 0, y = 0, w = width, h = height }
    local title = TitleBar:new{
        width = width,
        title = "我的小猫",
        fullscreen = true,
        align = "center",
        with_bottom_line = true,
        show_parent = self,
        left_icon = "chevron.left",
        left_icon_tap_callback = function() self:onClose() end,
    }

    local landscape = width > height
    local body_h = height - title:getHeight()
    local gap = math.min(Screen:scaleBySize(24), math.floor(body_h * 0.035))
    local panel_w = math.floor(width * (landscape and 0.47 or 0.88))
    local picture_h = math.min(math.floor(body_h * (landscape and 0.78 or 0.49)),
        math.floor(width * (landscape and 0.32 or 0.60)))
    local picture = TapTarget:new{
        callback = function() self:pet() end,
        portrait(self.plugin_path, self.expression or (status.full and "content" or "hungry"), picture_h),
    }
    local hunger = HorizontalGroup:new{
        align = "center",
        text(status.label, landscape and 24 or 28, true),
        HorizontalSpan:new{ width = gap * 2 },
        fishCount(self.plugin_path, status.fish),
    }
    local greeting = status.full and "喵～来摸摸我的头吧！" or "喵～我想吃小鱼！"
    local btn_w = math.floor((panel_w - gap) / 2)
    local btn_h = math.min(Screen:scaleBySize(88), math.floor(body_h * (landscape and 0.19 or 0.12)))
    local actions = HorizontalGroup:new{
        align = "center",
        button(btn_w, btn_h, text("摸摸头", 25, true), function() self:pet() end),
        HorizontalSpan:new{ width = gap },
        button(btn_w, btn_h, text("喂小鱼", 25, true), function() self:feed() end, true),
    }
    local panel = VerticalGroup:new{
        align = "center",
        hunger,
        VerticalSpan:new{ width = gap },
        text(self.response or greeting, landscape and 18 or 21, false, panel_w),
        VerticalSpan:new{ width = gap * 2 },
        actions,
        VerticalSpan:new{ width = gap },
        text("每轮的字都答对，就能钓到一条鱼", 16, false, panel_w),
    }
    local body
    if landscape then
        body = HorizontalGroup:new{ align = "center", picture, HorizontalSpan:new{ width = gap }, panel }
    else
        body = VerticalGroup:new{ align = "center", picture, VerticalSpan:new{ width = gap }, panel }
    end
    self[1] = FrameContainer:new{
        bordersize = 0, padding = 0, margin = 0,
        background = Blitbuffer.COLOR_WHITE,
        VerticalGroup:new{
            align = "center",
            title,
            CenterContainer:new{ dimen = Geom:new{ w = width, h = body_h }, body },
        },
    }
    if not skip_dirty then
        UIManager:setDirty(self, "ui", self.dimen)
    end
end

function CatScreen:onShow()
    UIManager:setDirty(self, "flashui", self.dimen)
    return true
end

function CatScreen:onScreenResize()
    self:rebuild()
    return true
end

function CatScreen:onResume()
    self.refresh_hunger()
end

function CatScreen:onClose()
    UIManager:close(self)
    return true
end

function CatScreen:onCloseWidget()
    UIManager:unschedule(self.refresh_hunger)
    if self[1] then
        self[1]:free()
        self[1] = nil
    end
    if self.on_close then self.on_close() end
end

return CatScreen
