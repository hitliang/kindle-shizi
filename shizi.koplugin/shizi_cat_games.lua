-- A skill is paid for once by Cat.play. The rest of the round only changes
-- this short-lived state. Redrawing the same pose never advances the game.
local Round = {}
Round.__index = Round

local scenes = {
    { "room",  { "box", "纸箱" }, { "basket", "竹篮" }, { "pillow", "靠垫" } },
    { "park",  { "bush", "灌木丛" }, { "mushroom", "蘑菇" }, { "stump", "树桩" } },
    { "study", { "books", "书堆" }, { "gift", "礼物盒" }, { "case", "旅行箱" } },
}
local clues = {
    { "ears", "谁的耳朵露出来了？" },
    { "stripe", "找找我的条纹尾巴！" },
    { "wave", "看到小肉垫了吗？" },
}
local friends = {
    { "rabbit", "变！一只小白兔！", "是小白兔！" },
    { "chick", "叽叽！小鸡从帽子里出来啦！", "叽叽，是小鸡！" },
    { "mouse", "吱吱！小老鼠来当小助手！", "吱吱，是小老鼠！" },
}
local prizes = {
    { "crown", "宝箱里藏着一顶王冠！" },
    { "gem", "哇！一颗闪亮的宝石！" },
    { "star", "一颗星星掉进了宝箱！" },
}
local hints = {
    bubbles = { "噗！还剩两个泡泡。", "最后一个，在哪里？" },
    drum = { "咚！再敲两下！", "咚咚！再来一下！" },
    garden = { "发芽啦！点水壶浇浇水。" },
    plane = { "飞到另一边啦！再点它一次。" },
    stars = { "摘到一颗！再找下一颗。", "还差一颗，快找找！" },
    rain = { "下雨啦！点雨伞躲一躲。" },
    snow = { "雪人还缺个鼻子，点胡萝卜吧！" },
    treasure = { "钥匙到手！点宝箱打开它。" },
    rocket = { "飞到太空啦！点月亮降落。" },
}

local function setupHide(g, n)
    -- Visit all nine objects once per cycle. Vary the arrangement and clue
    -- independently, while keeping the location fixed until the child finds it.
    local cycle = math.floor(n / 9)
    local scene = scenes[1 + n % 3]
    local location = math.floor(n / 3) % 3
    g.background = scene[1]
    g.slot = 1 + (n + location + cycle) % 3
    g.places, g.friends = {}, {}
    local direction = (cycle + location) % 2 == 0 and 1 or -1
    for i = 1, 3 do
        g.places[i] = scene[2 + (location + direction * (i - g.slot)) % 3]
        if i ~= g.slot then g.friends[i] = friends[1 + (n + i + cycle) % #friends] end
    end
    g.clue = clues[1 + (location + 2*n + cycle) % 3]
    g.message = "我藏好啦！" .. g.clue[2]
    g.reply = "喵！你在" .. g.places[g.slot][2] .. "后面找到我啦！"
end

function Round.new(skill, turn)
    local n = turn - 1
    local g = setmetatable({
        action = skill.action, message = skill.prompt, reply = skill.reply,
        side = n % 2 == 0 and 1 or -1, step = 0, used = {},
    }, Round)
    if g.action == "hide" then
        setupHide(g, n)
    elseif g.action == "magic" or g.action == "treasure" then
        local choices = g.action == "magic" and friends or prizes
        local item = choices[1 + n % #choices]
        g.surprise, g.reply = item[1], item[2]
    elseif g.action == "butterfly" and g.side < 0 then
        g.reply = "痒痒的，它落在耳朵上啦！"
    elseif g.action == "kite" then
        g.kite = g.side > 0 and "kite" or "fish_kite"
        if g.side < 0 then g.reply = "小鱼风筝在天上游泳啦！" end
    elseif g.action == "flower" or g.action == "garden" then
        g.bloom = g.side > 0 and "flower" or "tulip"
        if g.side < 0 then g.reply = "这次是一朵郁金香！" end
    end
    return g
end

function Round:tap(id)
    if self.done or self.used[id] then return end
    self.used[id] = true
    if self.action == "hide" and id ~= self.slot then
        self.step = self.step + 1
        self.message = self.step == 1 and self.friends[id][3] .. self.clue[2]
            or "喵～看看" .. self.places[self.slot][2] .. "后面！"
        return
    end
    self.step = self.step + 1
    local next_hint = hints[self.action] and hints[self.action][self.step]
    self.done = not next_hint
    self.message = next_hint or self.reply
end

-- A visual prop and its hit area share the same 440 x 320 coordinates.
local function zone(p, x, y, w, h, id)
    p.targets[#p.targets+1] = { x = x, y = y, w = w, h = h, id = id }
end

local function prop(p, icon, x, y, w, h, id)
    p.layers[#p.layers+1] = { icon, x, y, w, h }
    if id then zone(p, x, y, w, h, id) end
end

local function scene(p, icon)
    p.solo = true
    prop(p, icon, 0, 0, 440, 320)
end

local draw = {}

function draw.hide(g, p, second)
    scene(p, g.background)
    for i = 1, 3 do
        local x = 76 + 144 * (i - 1)
        local object = g.places[i][1]
        local h = object == "box" and 74 or 112
        local top = 273 - h
        if i == g.slot then
            if g.done then
                prop(p, "peek", x-64, top-(second and 89 or 70), 128, 108)
                prop(p, "ting", x+31, top-107, 41, 36)
            else
                local clue = g.clue[1]
                local y = top + (second and 0 or 6)
                if clue == "ears" then
                    prop(p, clue, x-39, y-35, 78, 53)
                elseif clue == "stripe" then
                    prop(p, clue, x-21, y-49, 42, 72)
                else
                    prop(p, clue, x-22, y-43, 44, 58)
                end
            end
        elseif g.used[i] then
            local friend = g.friends[i][1]
            if friend == "rabbit" then
                prop(p, friend, x-36, top-76, 72, 89)
            else
                prop(p, friend, x-37, top-52, 74, 74)
            end
        end
        prop(p, object, x-68, top, 136, h)
        if i == g.slot and g.done then
            for _, offset in ipairs({ -32, 8 }) do
                prop(p, "paw", x+offset, top-4, 24, 25)
            end
        elseif not g.done and not g.used[i] then
            zone(p, x-70, top-55, 140, h+62, i)
        end
    end
end

function draw.butterfly(g, p, second)
    local side = second and g.side or -g.side
    if g.done then
        p.dy, p.face, p.tail_up = -5, "happy", true
        prop(p, "butterfly", g.side > 0 and 186 or 107, (g.side > 0 and 69 or 24) - (second and 0 or 20), 62, 57)
    else
        p.dx, p.wave = side * 8, side
        prop(p, "butterfly", side > 0 and 341 or 9, second and 72 or 91, 88, 81, 1)
    end
end

function draw.flower(g, p, second)
    if g.done then
        p.dy, p.face = second and 7 or -4, "happy"
        prop(p, g.bloom, 160, second and 133 or 146, 116, 172)
    else
        p.dx, p.wave, p.face = 6*g.side, -g.side, g.side > 0 and "wink_left" or "wink_right"
        prop(p, g.bloom, g.side > 0 and 23 or 292, second and 64 or 87, 125, 185, 1)
    end
end

function draw.magic(g, p, second)
    if g.done then
        p.dx, p.wave, p.face = -8, -1, "happy"
        local rabbit = g.surprise == "rabbit"
        prop(p, g.surprise, 286, (rabbit and 66 or 95)+(second and 0 or 48), 128, rabbit and 159 or 128)
        prop(p, "hat", 270, 191, 162, 111)
    else
        p.dx, p.wave, p.face = 10, 1, second and "wink_right" or "content"
        prop(p, "hat", 270, second and 191 or 179, 162, 111, 1)
    end
end

local bubble_spots = { {12, 27}, {335, 53}, {24, 154} }
function draw.bubbles(g, p, second)
    p.wave = g.done and 0 or g.side
    p.face = g.done and "happy" or "cheer"
    for i, spot in ipairs(bubble_spots) do
        local x = g.side > 0 and spot[1] or 350-spot[1]
        local y = spot[2] + (second and 0 or 9)
        if g.done then
            prop(p, "star", x+13, y, 64, 64)
        elseif g.used[i] then
            prop(p, "ting", x+21, y+19, 49, 44)
        else
            prop(p, "bubble", x, y, 90, 90, i)
        end
    end
end

function draw.kite(g, p, second)
    scene(p, "field")
    local left = g.side < 0
    local x = g.done and (left and 63 or 204) or (left and 55 or 253)
    local y = g.done and (second and 8 or 40) or (second and 97 or 111)
    local w, h = g.done and 164 or 133, g.done and 206 or 167
    local line_y = y + h * 0.30
    local anchor = x + w * 0.5
    prop(p, left and "line_left" or "line_right", left and anchor or 154, line_y,
        left and 279-anchor or anchor-154, 266-line_y)
    prop(p, g.kite, x, y, w, h, not g.done and 1)
    prop(p, "mini", left and 213 or 41, 113, 181, 181)
end

function draw.drum(g, p, second)
    p.wave = g.done and 0 or (g.step % 2 == 1 and g.side or -g.side)
    p.dy, p.face = second and -4 or 5, g.done and "happy" or "content"
    prop(p, "drum", 136, second and 197 or 201, 166, 109, not g.done and g.step+1)
    if not second or g.done then
        prop(p, "ting", 95, 166, 47, 43)
        prop(p, "ting", 291, 156, 47, 43)
    end
    for i = 1, g.step do
        prop(p, "star", 168+(i-1)*36, 236, 29, 29)
    end
end

function draw.garden(g, p, second)
    local x = g.side > 0 and 15 or 302
    p.wave, p.face = -g.side, g.done and "happy" or "wink_left"
    if g.done then
        prop(p, g.bloom, x+4, second and 69 or 99, 113, 167)
    elseif g.step == 1 then
        prop(p, "sprout", x+18, 147, 90, 91)
        prop(p, "can", g.side > 0 and 281 or 8, second and 115 or 100, 151, 116, 2)
    end
    prop(p, "pot", x, 205, 122, 100, g.step == 0 and 1)
end

function draw.plane(g, p, second)
    local right = (g.side > 0) == (g.step == 0)
    p.wave, p.face = right and 1 or -1, g.done and "happy" or "content"
    local icon = right and "plane_left" or "plane_right"
    if g.done then
        prop(p, icon, right and 249 or 42, second and 142 or 81, 148, 95)
    else
        prop(p, icon, right and 290 or 5, (g.step == 0 and 92 or 17)+(second and 0 or 16), 144, 92, g.step+1)
    end
end

function draw.stars(g, p, second)
    if g.done then
        p.face, p.wave = "happy", 0
        prop(p, "crown", 154, second and 8 or 1, 125, 80)
        return
    end
    local right = (g.side > 0) == (g.step == 1)
    p.wave = right and 1 or -1
    prop(p, "star", right and 329 or 9, (g.step == 2 and 133 or 43)+(second and 0 or 16), 100, 100, g.step+1)
    for i = 1, g.step do
        prop(p, "star", 148+(i-1)*74, 219, 59, 59)
    end
end

function draw.rain(g, p, second)
    scene(p, "field")
    local x = g.side == 1 and 36 or 225
    if g.done then
        prop(p, "rainbow", 41, second and 12 or 29, 358, 174)
        prop(p, "mini", 130, 110, 180, 180)
    elseif g.step == 0 then
        prop(p, "mini", 130, 110, 180, 180)
        prop(p, "cloud", x, second and 5 or 19, 181, 128, 1)
    else
        prop(p, "cloud", x, 4, 164, 116)
        prop(p, "umbrella", 88, second and 36 or 44, 264, 204, 2)
        prop(p, "mini", 143, 145, 159, 159)
    end
end

function draw.snow(g, p, second)
    scene(p, "winter")
    local left = g.side > 0
    local x = left and 234 or 9
    prop(p, "mini", left and 20 or 229, 100, 193, 193)
    if g.step == 0 then
        prop(p, "snowball", x+24, second and 142 or 132, 149, 149, 1)
    else
        local top = second and 38 or 45
        prop(p, "snowman", x, top, 195, 252)
        if g.done then
            prop(p, "carrot", x+92, top+108, 41, 18)
        else
            prop(p, "carrot", left and 34 or 287, second and 31 or 44, 119, 54, 2)
        end
    end
end

function draw.treasure(g, p, second)
    p.wave = g.done and 0 or g.side
    p.face = g.done and "happy" or "wink_left"
    if g.step == 0 then
        prop(p, "key", g.side > 0 and 310 or 8, second and 92 or 75, 121, 102, 1)
    elseif g.done then
        local crown = g.surprise == "crown"
        local w, h = crown and 100 or 78, crown and 64 or 76
        prop(p, g.surprise, 219-w/2, 230-h+(second and 0 or 26), w, h)
    end
    prop(p, g.done and "open_chest" or "chest", 127, 187, 184, 122, g.step == 1 and 2)
end

function draw.rocket(g, p, second)
    scene(p, "space")
    local left = g.side > 0
    if g.done then
        prop(p, "moon", 67, 160, 306, 151)
        prop(p, "astronaut", 116, second and 21 or 39, 207, 217)
    else
        prop(p, "crescent", left and 297 or 15, 14, 122, 122, g.step == 1 and 2)
        prop(p, "rocket", (left and 44 or 237)+(g.step == 1 and g.side*91 or 0),
            (g.step == 1 and 5 or 96)+(second and 0 or 16), 148, 207, g.step == 0 and 1)
    end
end

function Round:pose(second)
    local pose = { dx = 0, dy = 0, bell = 0, paw_y = second and 155 or 174,
        face = "content", layers = {}, targets = {} }
    draw[self.action](self, pose, second)
    return pose
end

return Round
