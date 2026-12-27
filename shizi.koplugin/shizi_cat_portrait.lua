-- Cat artwork and touch zones share one 440 x 320 coordinate system.
local Geom = require("ui/geometry")
local ImageWidget = require("ui/widget/imagewidget")
local Widget = require("ui/widget/widget")

local Portrait = Widget:extend{
    plugin_path = "plugins/shizi.koplugin",
    expression = "content",
}

function Portrait:init()
    self.dimen = Geom:new{ w = math.floor(self.height * 440 / 320), h = self.height }
    self.images = {}
end

-- Coordinates are relative to the painted picture, not the screen orientation.
-- Use forgiving hit boxes around small features such as the nose and bell.
function Portrait:hitTest(rect, pos)
    if not pos or rect.w <= 0 or rect.h <= 0 then return end
    local x = (pos.x - rect.x) * 440 / rect.w
    local y = (pos.y - rect.y) * 320 / rect.h
    local side = x < 217 and -1 or 1
    local pose = self:pose()
    if self.expression == "nap" then return end
    if pose.targets then
        -- A missed guess or a tap between props must not start a new pet action.
        for _, padding in ipairs({ 0, 9 }) do
            for _, t in ipairs(pose.targets) do
                if x >= t.x-padding and x <= t.x+t.w+padding
                    and y >= t.y-padding and y <= t.y+t.h+padding then
                    return "game", t.id
                end
            end
        end
        return
    end
    if pose.ball and (x - pose.ball.x - 52)^2 + (y - pose.ball.y - 52)^2 <= 55^2 then
        return "yarn", pose.wave
    end
    if pose.wave == 0 or pose.wave == side then
        local px = side < 0 and 107 or 237
        if x >= px and x <= px + 92 and y >= pose.paw_y and y <= pose.paw_y + 120 then
            return "paw", side
        end
    end
    if x >= 24 and x < 134 and y >= 238 and y <= 305 then return "bowl" end
    if x >= 309 and x <= 404 and y >= (pose.tail_up and 90 or 157) and y <= 292 then return "tail" end
    local hx, hy = x - pose.dx, y - pose.dy
    if hx >= 103 and hx <= 330 and hy >= 6 and hy < 181 then
        local head_side = hx < 217 and -1 or 1
        if hy < 79 and (hx < 178 or hx > 256) then return "ear", head_side end
        if hy < 91 then return "head" end
        if math.abs(hx - 217) < 30 and hy >= 103 and hy < 151 then return "nose" end
        if hy >= 150 and math.abs(hx - 217) < 54 then return "chin" end
        return "cheek", head_side
    end
    if x >= 125 and x < 309 and y >= 181 and y <= 298 then
        if math.abs(x - 217 - pose.bell) <= 32 and y < 226 then return "bell" end
        if y >= 241 and math.abs(x - 217) >= 15 then return "paw", side end
        return "belly"
    end
end

-- Reuse the parts across frames. Only load a pose when the child triggers it.
function Portrait:part(bb, x, y, name, px, py, w, h)
    local scale = self.height / 320
    -- A collected star and the next star on screen can have different sizes.
    local key = name
    local width, height = math.floor(w * scale + 0.5), math.floor(h * scale + 0.5)
    if self.images[name] and (self.images[name].width ~= width or self.images[name].height ~= height) then
        key = name .. ":" .. w .. "x" .. h
    end
    local image = self.images[key]
    if not image then
        image = ImageWidget:new{
            file = self.plugin_path .. "/icons/shizi_" .. name .. ".svg",
            width = width, height = height,
            is_icon = true, alpha = true,
        }
        self.images[key] = image
    end
    image:paintTo(bb, x + math.floor(px * scale + 0.5), y + math.floor(py * scale + 0.5))
end

-- Two short poses and a return to rest, without a continuous animation loop.
function Portrait:pose()
    if self.action and self.game then return self.game:pose(self.second) end
    local action, side, second = self.action, self.side or 1, self.second
    local dx, dy, bell = 0, 0, 0
    local face, wave = self.expression, nil
    local tail_up, ball = false, nil

    if action == "head" then
        dy, face = second and -5 or 10, "happy"
        if self.variation == 2 then
            dx, face = second and 13 or -13, "cheer"
        elseif self.variation == 3 then
            wave, face = -1, "wink_right"
        end
    elseif action == "ear" then
        dx, dy = side * (second and 5 or 15), second and 4 or -5
        face = second and "happy" or "content"
        if self.variation == 3 then wave, tail_up = side, true end
    elseif action == "nose" then
        dy, face = second and 10 or -5, second and "sneeze" or "content"
    elseif action == "cheek" then
        dx = side * (second and 13 or 6)
        face = side < 0 and "wink_left" or "wink_right"
    elseif action == "chin" then
        dy, face = second and 2 or -7, "sleepy"
        if self.variation == 2 then dx, face = second and 10 or -10, "cheer" end
    elseif action == "bell" then
        bell, face = second and 13 or -13, "content"
    elseif action == "belly" then
        dy, wave, face = second and -6 or 5, 0, second and "happy" or "sneeze"
    elseif action == "paw" then
        dx, wave, face = -8 * side, side, "happy"
        if self.variation == 3 then face, tail_up = "cheer", true end
    elseif action == "tail" then
        dx, tail_up, face = second and 4 or 12, not second, second and "happy" or "wink_right"
    elseif action == "yarn" then
        wave = (self.side or -1) * (second and -1 or 1)
        dx, tail_up, face = wave * 10, wave > 0, "content"
        ball = wave < 0 and { x = 27, y = 125 } or { x = 294, y = 85 }
    elseif action == "eat" then
        dy, face = second and -4 or 10, second and "lick" or "happy"
    elseif action == "yawn" then
        dy, face = second and -7 or 5, second and "yawn" or "sleepy"
    end

    return {
        dx = dx, dy = dy, face = face, wave = wave, bell = bell,
        tail_up = tail_up, ball = ball, paw_y = second and 155 or 174,
    }
end

function Portrait:paintCat(draw, pose)
    local action, side, second = self.action, self.side or 1, self.second
    local dx, dy, face = pose.dx, pose.dy, pose.face
    if pose.tail_up then draw("tail_up", 275, 80, 135, 214)
    else draw("tail", 275, 140, 135, 154) end
    draw("kitten", 0, 0, 440, 320)
    draw("bell", 194 + pose.bell, 178, 46, 46)
    draw("head", 66 + dx, dy, 300, 195)
    local full_size = face == "hungry" or face == "content" or face == "happy"
    draw(face, dx, dy, 440, full_size and 320 or 180)

    for _, s in ipairs({ -1, 1 }) do
        if pose.wave == 0 or pose.wave == s then
            draw("wave", s < 0 and 107 or 237, pose.paw_y, 92, 120)
        else
            draw("paw", s < 0 and 139 or 226, 216, 74, 78)
        end
    end
    if pose.ball then
        draw("yarn", pose.ball.x, pose.ball.y, 120, 110)
    elseif action == "eat" and not second then
        draw("fish", 171, 135, 90, 60)
    elseif action == "ear" then
        draw("ting", side < 0 and 65 or 329, second and 23 or 5, 55, 50)
    elseif action == "paw" then
        draw("ting", side < 0 and 52 or 333, 148, 55, 50)
    elseif action == "tail" then
        draw("ting", 379, second and 135 or 77, 55, 50)
    elseif action == "bell" then
        draw("ting", second and 257 or 121, 175, 55, 50)
    end
end

function Portrait:paintTo(bb, x, y)
    local function draw(...) self:part(bb, x, y, ...) end
    if self.expression == "nap" then
        draw("nap", 0, 0, 440, 320)
        return
    end
    local pose = self:pose()
    if not pose.solo then self:paintCat(draw, pose) end
    if pose.layers then
        for _, layer in ipairs(pose.layers) do draw(unpack(layer)) end
    end
end

function Portrait:free()
    for _, image in pairs(self.images) do image:free() end
    self.images = {}
end

return Portrait
