-- One pet per reader, shared by both practice modes. The first meal is a gift.
local Cat = {}
local KEY = "shizi_cat"
local HALF_DAY = 12 * 3600

local function read()
    local saved = G_reader_settings:readSetting(KEY)
    if type(saved) ~= "table" then saved = {} end
    return {
        fish = math.max(0, math.floor(tonumber(saved.fish) or 1)),
        last_fed = tonumber(saved.last_fed),
    }
end

-- Only the two hunger transitions need a screen refresh on e-ink.
function Cat.status(now)
    now = now or os.time()
    local state = read()
    local elapsed = state.last_fed and math.max(0, now - state.last_fed) or 2 * HALF_DAY
    if elapsed < HALF_DAY then
        return { fish = state.fish, label = "吃饱啦", full = true, refresh_in = HALF_DAY - elapsed }
    elseif elapsed < 2 * HALF_DAY then
        return { fish = state.fish, label = "有点饿", refresh_in = 2 * HALF_DAY - elapsed }
    end
    return { fish = state.fish, label = "肚子饿啦" }
end

function Cat.changeFish(delta)
    local state = read()
    state.fish = math.max(0, state.fish + delta)
    G_reader_settings:saveSetting(KEY, state)
end

function Cat.feed(now)
    now = now or os.time()
    local status = Cat.status(now)
    if status.full then
        return false, "吃得饱饱的，留到下次吧！"
    elseif status.fish == 0 then
        return false, "鱼篓空啦，一起去练字钓鱼吧！"
    end
    G_reader_settings:saveSetting(KEY, { fish = status.fish - 1, last_fed = now })
    return true, "啊呜！小鱼真好吃，谢谢你！"
end

return Cat
