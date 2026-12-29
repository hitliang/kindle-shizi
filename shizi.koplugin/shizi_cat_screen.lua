-- Full-screen cat companion and the smaller entry on the home screen.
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
local TextWidget = require("ui/widget/textwidget")
local TitleBar = require("ui/widget/titlebar")
local UIManager = require("ui/uimanager")
local VerticalGroup = require("ui/widget/verticalgroup")
local VerticalSpan = require("ui/widget/verticalspan")
local Widget = require("ui/widget/widget")
local Cat = require("shizi_cat")
local Round = require("shizi_cat_games")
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
    Cat.visit()
    local status = Cat.status()
    local row = HorizontalGroup:new{
        align = "center",
        Portrait:new{
            plugin_path = path, height = math.floor(height * 0.8),
            expression = status.sleeping and "nap" or status.tired and "yawn" or "content",
        },
        HorizontalSpan:new{ width = Screen:scaleBySize(12) },
        VerticalGroup:new{
            align = "left",
            text("我的小猫", 23, true),
            text(string.format("%s · %d 级", status.name, status.level), 16, false, math.floor(width * 0.32)),
        },
        HorizontalSpan:new{ width = math.floor(width * 0.07) },
        fishCount(path, status.fish),
    }
    return button(width, height, row, callback), status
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
    head = { "呼噜呼噜……再摸摸我的头吧！", "喵！小脑袋蹭蹭你。", "今天的毛毛软不软？" },
    ear = { "耳朵竖起来啦！听见什么了？", "嘘，我听到小鱼吐泡泡了！", "听！窗外有只小鸟在唱歌。" },
    nose = { "啊……阿嚏！鼻头好痒！", "小鼻子一碰，又打喷嚏啦！", "咦？我闻到了小鱼干的香味。" },
    cheek = { "送你一个眨眼！", "来，贴贴小脸蛋！", "胡子扫过手心，痒不痒？" },
    chin = { "呼噜噜……舒服得要睡着啦。", "下巴再挠一挠，呼噜……", "眯起眼睛，晒晒太阳。" },
    bell = { "叮铃铃！我的铃铛响啦！", "叮当，叮当，跟我打拍子！", "叮！小猫列车出发啦！" },
    belly = { "哈哈哈！肚皮好怕痒！", "痒痒痒！两只爪爪都举起来啦！", "摸到我的小肚脐了吗？" },
    paw = { "啪！和你击个掌！", "小肉垫，碰一碰！", "拉拉钩，明天还一起玩！" },
    tail = { "咻！尾巴翘起来啦！", "弯一弯，尾巴像个小问号！", "我的尾巴会画圈圈！" },
    yarn = { "接住啦！再把毛球拍给你！", "左一拍，右一拍，别让球跑啦！", "看我的，凌空一拍！" },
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
        local playing = self.game and not self.game.done
        if not playing then self.response = nil end
        self:rebuild(false, nil, nil, playing and self.game or nil)
    end
    self.advance_pose = function()
        local portrait = self.portrait
        if not portrait or not portrait.action then return end
        if not portrait.second then
            portrait.second = true
            -- Keep the toy in reach until the child taps it or chooses another action.
            if not self.game or self.game.done then
                UIManager:scheduleIn(self.game and 2 or 1.2, self.advance_pose)
            end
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
    local ok, message, skill, turn = Cat.play(action)
    if not ok then
        self.response = message
        self:rebuild(false, Cat.status().tired and "yawn" or nil)
        return
    end
    local status = Cat.status()
    if status.sleeping then
        self.response = nil
        self:rebuild()
        return
    end
    if skill then
        self:rebuild(false, nil, nil, Round.new(skill, turn))
        return
    end
    local lines = reactions[action]
    self.turns[action] = (self.turns[action] or 0) % #lines + 1
    self.response = lines[self.turns[action]]
    if action == "yarn" and not side and self.turns[action] == 2 then side = 1 end
    if status.tired then
        self.response = "哈欠……我想睡觉啦！"
    elseif action == "yarn" and status.satiety == 0 then
        self.response = status.fish == 0 and "玩饿啦，一起去钓鱼吧！" or "玩饿啦，喂我一条鱼吧！"
    end
    self:rebuild(false, action, side)
end

function CatScreen:feed()
    local fed, message = Cat.feed()
    self.response = message
    self:rebuild(false, fed and "eat" or nil)
end

function CatScreen:goFishing()
    local dialog
    local function practice(mode)
        UIManager:close(dialog)
        self:onClose()
        self.on_practice(mode)
    end
    dialog = ButtonDialog:new{
        title = string.format("鱼篓空啦！这一轮每个字都答对\n就能钓到 %d 条鱼，补答也算哦！", Cat.FISH_PER_ROUND),
        buttons = {
            {
                { text = "去识字", callback = function() practice("shizi") end },
                { text = "去写字", callback = function() practice("xiezi") end },
            },
            {{ text = "再陪陪小猫", callback = function() UIManager:close(dialog) end }},
        },
    }
    UIManager:show(dialog)
end

function CatScreen:tapPicture(pos, rect)
    local action, side = self.portrait:hitTest(rect, pos)
    if action == "game" and self.game then
        self.game:tap(side)
        self:rebuild(false, nil, nil, self.game)
    elseif action == "bowl" then
        self:feed()
    elseif action then
        self:pet(action, side)
    end
end

function CatScreen:toggleSleep()
    if self.portrait.expression == "nap" then
        Cat.wake()
        local status = Cat.status()
        self.response = status.night and "起来陪你一分钟，等会儿再睡！"
            or status.tired and "哈欠……我还想再睡一会儿。" or "睡醒啦，伸个懒腰！"
    else
        Cat.sleep()
        self.response = nil
    end
    self:rebuild()
end

function CatScreen:rename(name, dialog)
    local ok, message = Cat.rename(name)
    if not ok then
        local InfoMessage = require("ui/widget/infomessage")
        UIManager:show(InfoMessage:new{ text = message, timeout = 2 })
        return
    end
    UIManager:close(dialog)
    self.response = "以后就叫我「" .. Cat.status().name .. "」吧！"
    self:rebuild()
end

function CatScreen:enterName()
    local InputDialog = require("ui/widget/inputdialog")
    local status = Cat.status()
    local dialog
    dialog = InputDialog:new{
        title = "给小猫起名字（1～6 个字）",
        input = status.named and status.name or "",
        buttons = {{
            { text = "取消", callback = function() UIManager:close(dialog) end },
            { text = "保存", is_enter_default = true,
                callback = function() self:rename(dialog:getInputText(), dialog) end },
        }},
    }
    UIManager:show(dialog)
    dialog:onShowKeyboard()
end

function CatScreen:showNames()
    local dialog
    local function preset(name)
        return { text = name, callback = function() self:rename(name, dialog) end }
    end
    dialog = ButtonDialog:new{
        title = "给小猫起名字",
        buttons = {
            { preset("团团"), preset("小鱼干"), preset("奶糖") },
            { preset("糯米"), preset("花卷"), preset("芝麻") },
            {{ text = "自己输入", callback = function()
                UIManager:close(dialog)
                self:enterName()
            end }},
            {{ text = "取消", callback = function() UIManager:close(dialog) end }},
        },
    }
    UIManager:show(dialog)
end

function CatScreen:showSkills(page)
    local status = Cat.status()
    local page_size = 4
    local pages = math.ceil(#Cat.skills / page_size)
    page = page or math.max(1, math.ceil((status.level - 1) / page_size))
    local dialog
    local buttons = {}
    local function close() UIManager:close(dialog) end
    for index = (page-1)*page_size + 1, math.min(#Cat.skills, page*page_size) do
        local skill = Cat.skills[index]
        local left = skill.xp - status.xp
        local label = left > 0 and string.format("再答对 %d 字", left)
            or status.sleeping and "睡梦中" or status.tired and "先睡觉"
            or status.satiety == 0 and "先吃鱼" or "一起玩"
        buttons[#buttons+1] = {{
            text = string.format("%d 级 · %s　%s", index+1, skill.label, label),
            enabled = left <= 0 and not status.tired and not status.sleeping and status.satiety > 0,
            callback = function()
                close()
                self:pet(skill.action)
            end,
        }}
    end
    local function turnPage(label, destination)
        return { text = label, enabled = destination >= 1 and destination <= pages,
            callback = function()
                close()
                self:showSkills(destination)
            end }
    end
    buttons[#buttons+1] = {
        turnPage("上一页", page-1), { text = "返回", callback = close }, turnPage("下一页", page+1),
    }
    dialog = ButtonDialog:new{
        title = string.format("%s的本领 · %d 级 · %d/%d 页\n识字、写字每答对一字，经验 +1",
            status.name, status.level, page, pages),
        buttons = buttons,
    }
    UIManager:show(dialog)
end

function CatScreen:stopTimers()
    UIManager:unschedule(self.refresh_status)
    UIManager:unschedule(self.advance_pose)
end

function CatScreen:rebuild(skip_dirty, action, side, game)
    self:stopTimers()
    if self[1] then self[1]:free() end
    local status = Cat.status()
    if status.sleeping then
        action, game, self.response = nil, nil, nil
    elseif game then
        action = game.action .. (game.done and "_done" or "")
        self.response = game.message
    end
    self.game = game
    if status.refresh_in then
        UIManager:scheduleIn(math.max(1, status.refresh_in), self.refresh_status)
    end
    local width, height = Screen:getWidth(), Screen:getHeight()
    self.dimen = Geom:new{ x = 0, y = 0, w = width, h = height }
    local title = TitleBar:new{
        width = width,
        title = string.format("%s · %d 级", status.name, status.level),
        subtitle = status.next_skill and string.format("经验 %d / %d · 下一级学会%s",
            status.xp, status.next_skill.xp, status.next_skill.label)
            or string.format("经验 %d · 已学会全部本领", status.xp),
        fullscreen = true,
        align = "center",
        with_bottom_line = true,
        show_parent = self,
        left_icon = "chevron.left",
        left_icon_tap_callback = function() self:onClose() end,
    }

    local landscape = width > height
    local body_h = height - title:getHeight()
    local gap = math.min(Screen:scaleBySize(14), math.floor(body_h * 0.018))
    local panel_w = math.floor(width * (landscape and 0.48 or 0.90))
    local btn_h = math.min(Screen:scaleBySize(68), math.floor(body_h * (landscape and 0.13 or 0.085)))
    local portrait_space = body_h - 7 * gap - 2 * btn_h - Screen:scaleBySize(158)
    local picture_h = math.min(landscape and math.floor(body_h * 0.75) or portrait_space,
        math.floor(width * (landscape and 0.33 or 0.64)))
    local idle = status.sleeping and "nap" or status.tired and "yawn"
        or status.hungry and "hungry" or status.mood < 30 and "sleepy"
        or status.mood >= 85 and "happy" or "content"
    self.portrait = Portrait:new{
        plugin_path = self.plugin_path, height = picture_h,
        action = action, side = side, expression = idle, game = game, variation = self.turns[action],
    }
    self.picture = TapTarget:new{
        callback = function(pos, rect) self:tapPicture(pos, rect) end,
        self.portrait,
    }
    if action then UIManager:scheduleIn(0.48, self.advance_pose) end
    local empty_basket = status.fish == 0
    local greeting = status.sleeping and status.night and "晚安，早上 7 点见！"
        or status.sleeping and string.format("呼噜噜……约 %d 分钟后睡醒", math.ceil(status.wake_in / 60))
        or status.night and "我起来陪你一会儿！"
        or status.tired and "哈欠……点「睡觉」让我休息吧！"
        or status.hungry and empty_basket and "喵～一起去钓小鱼吧！"
        or status.hungry and "喵～我想吃小鱼！"
        or status.mood < 30 and "好想你，陪我玩一会儿吧！" or "喵～来陪我玩毛球吧！"
    local btn_w = math.floor((panel_w - gap * 2) / 3)
    local function actionButton(label, callback, filled)
        return button(btn_w, btn_h, text(label, landscape and 19 or 22, true), callback, filled)
    end
    local first_button
    if game and not game.done then
        first_button = actionButton("结束游戏", function()
            self.response = nil
            self:rebuild()
        end)
    elseif game and status.satiety > 0 and not status.tired then
        first_button = actionButton("再玩一次", function() self:pet(game.action) end, true)
    else
        first_button = actionButton("摸摸头", function() self:pet("head") end)
    end
    local actions = HorizontalGroup:new{
        align = "center",
        first_button,
        HorizontalSpan:new{ width = gap },
        actionButton("玩毛球", function() self:pet("yarn") end),
        HorizontalSpan:new{ width = gap },
        empty_basket and actionButton("去钓鱼", function() self:goFishing() end, true)
            or actionButton("喂小鱼", function() self:feed() end, status.hungry),
    }
    local care = HorizontalGroup:new{
        align = "center",
        actionButton(status.named and "改名字" or "起名字", function() self:showNames() end),
        HorizontalSpan:new{ width = gap },
        actionButton("新本领", function() self:showSkills() end),
        HorizontalSpan:new{ width = gap },
        actionButton(status.sleeping and (status.night and "起床" or "叫醒") or "睡觉", function() self:toggleSleep() end,
            status.tired or status.sleeping),
    }
    local panel = VerticalGroup:new{
        align = "center",
        text(self.response or greeting, landscape and 17 or 21, true, panel_w),
        VerticalSpan:new{ width = gap },
        meterRow("饱食度", status.satiety, status.satiety_label, panel_w, landscape),
        VerticalSpan:new{ width = math.floor(gap * 0.6) },
        meterRow("心情", status.mood, status.mood_label, panel_w, landscape),
        VerticalSpan:new{ width = math.floor(gap * 0.6) },
        meterRow("体力", status.energy, status.energy_label, panel_w, landscape),
        VerticalSpan:new{ width = gap },
        status.sleeping and CenterContainer:new{
            dimen = Geom:new{ w = panel_w, h = btn_h },
            text("睡觉中，照样能答题攒经验", 17, false, panel_w),
        } or actions,
        VerticalSpan:new{ width = gap },
        care,
        VerticalSpan:new{ width = gap },
        HorizontalGroup:new{
            align = "center",
            fishCount(self.plugin_path, status.fish),
            HorizontalSpan:new{ width = gap },
            text(status.night and status.sleeping and "点起床，陪你一分钟"
                or status.night and "夜里只醒一分钟"
                or status.sleeping and "让它安静睡一会儿"
                or game and not game.done and "点画面里的道具继续"
                or empty_basket and "识字写字都能钓鱼"
                or status.satiety < 100 and (status.satiety >= 75 and "再喂一条就吃饱啦" or "一条鱼加 25 点饱食度")
                or landscape and "点点耳朵或爪子吧"
                or "试试点耳朵、爪子、尾巴或小碗", 16),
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
    self:rebuild(false, nil, nil, self.game)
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
