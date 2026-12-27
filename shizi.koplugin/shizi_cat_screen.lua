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
local TextWidget = require("ui/widget/textwidget")
local TitleBar = require("ui/widget/titlebar")
local UIManager = require("ui/uimanager")
local VerticalGroup = require("ui/widget/verticalgroup")
local VerticalSpan = require("ui/widget/verticalspan")
local Widget = require("ui/widget/widget")
local Cat = require("shizi_cat")
local Portrait = require("shizi_cat_portrait")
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

local TapTarget = InputContainer:extend{}

function TapTarget:init()
    -- GestureRange requires a Geom, even if a child returns a plain size table.
    local size = self[1]:getSize()
    self.dimen = Geom:new{ w = size.w, h = size.h }
    self.ges_events = {
        TapCatAction = {
            GestureRange:new{ ges = "tap", range = function() return self.dimen end },
        },
    }
end

function TapTarget:onTapCatAction(arg, ges)
    ges = ges or arg
    self.callback(ges and ges.pos, self.dimen)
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
        Portrait:new{ plugin_path = path, height = math.floor(height * 0.8) },
        HorizontalSpan:new{ width = Screen:scaleBySize(12) },
        text("我的小猫", 25, true),
        HorizontalSpan:new{ width = math.floor(width * 0.09) },
        fishCount(path, Cat.status().fish),
    }
    return button(width, height, row, callback)
end

local Meter = Widget:extend{}

function Meter:paintTo(bb, x, y)
    local w, h = self.dimen.w, self.dimen.h
    local stroke = math.max(1, Screen:scaleBySize(1.5))
    local inset = stroke * 2
    local inner = w - 2 * inset
    bb:paintRect(x, y, w, h, Blitbuffer.COLOR_BLACK)
    bb:paintRect(x + stroke, y + stroke, w - 2 * stroke, h - 2 * stroke, Blitbuffer.COLOR_WHITE)
    local fill = math.floor(inner * self.value / 100 + 0.5)
    if fill > 0 then
        bb:paintRect(x + inset, y + inset, fill, h - 2 * inset, Blitbuffer.COLOR_BLACK)
    end
    for i = 1, 9 do
        local tick = math.floor(inner * i / 10)
        bb:paintRect(x + inset + tick, y + inset, stroke, h - 2 * inset,
            tick < fill and Blitbuffer.COLOR_WHITE or Blitbuffer.COLOR_GRAY_D)
    end
end

local function meterRow(label, value, description, width, compact)
    local size = compact and 16 or 19
    local h = Screen:scaleBySize(size + 12)
    local label_w = Screen:scaleBySize(size * 4)
    local score_w = Screen:scaleBySize(size * 3.5)
    local desc_w = Screen:scaleBySize(size * 4.5)
    local function slot(s, w, bold)
        return CenterContainer:new{
            dimen = Geom:new{ w = w, h = h },
            text(s, size, bold, w),
        }
    end
    return HorizontalGroup:new{
        align = "center",
        slot(label, label_w, true),
        Meter:new{
            dimen = Geom:new{ w = width - label_w - score_w - desc_w, h = Screen:scaleBySize(20) },
            value = value,
        },
        slot(value .. "%", score_w, true),
        slot(description, desc_w),
    }
end

local reactions = {
    head = { "呼噜呼噜……再摸摸我的头吧！", "喵！小脑袋蹭蹭你。" },
    ear = { "耳朵竖起来啦！听见什么了？", "嘘，我听到小鱼吐泡泡了！" },
    nose = { "啊……阿嚏！鼻头好痒！", "小鼻子一碰，又打喷嚏啦！" },
    cheek = { "送你一个眨眼！", "来，贴贴小脸蛋！" },
    chin = { "呼噜噜……舒服得要睡着啦。", "下巴再挠一挠，呼噜……" },
    bell = { "叮铃铃！我的铃铛响啦！", "叮当，叮当，跟我打拍子！" },
    belly = { "哈哈哈！肚皮好怕痒！", "痒痒痒！两只爪爪都举起来啦！" },
    paw = { "啪！和你击个掌！", "小肉垫，碰一碰！" },
    tail = { "咻！尾巴翘起来啦！", "弯一弯，尾巴像个小问号！" },
    yarn = { "接住啦！再把毛球拍给你！", "左一拍，右一拍，别让球跑啦！" },
}

function CatScreen:init()
    self.covers_fullscreen = true
    self.stop_events_propagation = true
    if Device:hasKeys() then
        self.key_events = { Close = { { Device.input.group.Back } } }
    end
    Cat.visit()
    self.turns = {}
    self.refresh_status = function()
        self.response = nil
        self:rebuild()
    end
    self.advance_pose = function()
        local portrait = self.portrait
        if not portrait or not portrait.action then return end
        if not portrait.second then
            portrait.second = true
            UIManager:scheduleIn(1.2, self.advance_pose)
        else
            portrait.action = nil
        end
        -- Only the illustration changes during the two animation frames.
        UIManager:setDirty(self, "ui", self.picture.dimen)
    end
    self:rebuild(true)
end

function CatScreen:pet(action, side)
    action = action or "head"
    local lines = reactions[action]
    self.turns[action] = (self.turns[action] or 0) % #lines + 1
    self.response = lines[self.turns[action]]
    Cat.play(action)
    self:rebuild(false, action, side)
end

function CatScreen:feed()
    local fed, message = Cat.feed()
    self.response = message
    self:rebuild(false, fed and "eat" or nil)
end

function CatScreen:tapPicture(pos, rect)
    local action, side = self.portrait:hitTest(rect, pos)
    if action == "bowl" then
        self:feed()
    elseif action then
        self:pet(action, side)
    end
end

function CatScreen:stopTimers()
    UIManager:unschedule(self.refresh_status)
    UIManager:unschedule(self.advance_pose)
end

function CatScreen:rebuild(skip_dirty, action, side)
    self:stopTimers()
    if self[1] then self[1]:free() end
    local status = Cat.status()
    if status.refresh_in then
        UIManager:scheduleIn(math.max(2, status.refresh_in), self.refresh_status)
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
    local gap = math.min(Screen:scaleBySize(17), math.floor(body_h * 0.023))
    local panel_w = math.floor(width * (landscape and 0.48 or 0.90))
    local picture_h = math.min(math.floor(body_h * (landscape and 0.75 or 0.49)),
        math.floor(width * (landscape and 0.33 or 0.64)))
    local idle = not status.full and "hungry" or status.mood < 30 and "sleepy"
        or status.mood >= 85 and "happy" or "content"
    self.portrait = Portrait:new{
        plugin_path = self.plugin_path, height = picture_h,
        action = action, side = side, expression = idle,
    }
    self.picture = TapTarget:new{
        callback = function(pos, rect) self:tapPicture(pos, rect) end,
        self.portrait,
    }
    if action then UIManager:scheduleIn(0.48, self.advance_pose) end
    local greeting = not status.full and "喵～我想吃小鱼！" or status.mood < 30
        and "好想你，陪我玩一会儿吧！" or "喵～来陪我玩毛球吧！"
    local btn_w = math.floor((panel_w - gap * 2) / 3)
    local btn_h = math.min(Screen:scaleBySize(80), math.floor(body_h * (landscape and 0.16 or 0.105)))
    local function actionButton(label, callback, filled)
        return button(btn_w, btn_h, text(label, landscape and 20 or 23, true), callback, filled)
    end
    local actions = HorizontalGroup:new{
        align = "center",
        actionButton("摸摸头", function() self:pet("head") end),
        HorizontalSpan:new{ width = gap },
        actionButton("玩毛球", function() self:pet("yarn") end),
        HorizontalSpan:new{ width = gap },
        actionButton("喂小鱼", function() self:feed() end, true),
    }
    local panel = VerticalGroup:new{
        align = "center",
        text(self.response or greeting, landscape and 17 or 21, true, panel_w),
        VerticalSpan:new{ width = gap * 2 },
        meterRow("饥饿度", status.hunger, status.label, panel_w, landscape),
        VerticalSpan:new{ width = math.floor(gap * 0.6) },
        meterRow("心情", status.mood, status.mood_label, panel_w, landscape),
        VerticalSpan:new{ width = gap * 2 },
        actions,
        VerticalSpan:new{ width = gap },
        HorizontalGroup:new{
            align = "center",
            fishCount(self.plugin_path, status.fish),
            HorizontalSpan:new{ width = gap },
            text(landscape and "点点耳朵或爪子吧" or "试试点耳朵、爪子、尾巴或小碗", 16),
        },
    }
    local body
    if landscape then
        body = HorizontalGroup:new{ align = "center", self.picture, HorizontalSpan:new{ width = gap }, panel }
    else
        body = VerticalGroup:new{ align = "center", self.picture, VerticalSpan:new{ width = gap }, panel }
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

function CatScreen:onSuspend()
    self:stopTimers()
end

function CatScreen:onResume()
    self.refresh_status()
end

function CatScreen:onClose()
    UIManager:close(self)
    return true
end

function CatScreen:onCloseWidget()
    self:stopTimers()
    if self[1] then
        self[1]:free()
        self[1] = nil
    end
    self.portrait, self.picture = nil, nil
    if self.on_close then self.on_close() end
end

return CatScreen
