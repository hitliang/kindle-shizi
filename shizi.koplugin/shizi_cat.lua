-- One pet per reader. Both practice modes contribute to the same fish basket.
local Cat = {}
local KEY = "shizi_cat"
local HUNGER_STEP = 6 * 3600 / 100 -- one point every 216 seconds
local MOOD_STEP = 12 * 60          -- five points per hour
local FEED_AT = 50

local function read()
    local saved = G_reader_settings:readSetting(KEY)
    if type(saved) ~= "table" then saved = {} end
    return {
        fish = math.max(0, math.floor(tonumber(saved.fish) or 1)),
        last_fed = tonumber(saved.last_fed),
        mood = math.min(100, math.max(0, math.floor(tonumber(saved.mood) or 60))),
        mood_time = tonumber(saved.mood_time),
    }
end

local function save(state)
    G_reader_settings:saveSetting(KEY, state)
end

-- Anchor the mood clock on first visit, including for pre-existing pets.
function Cat.visit(now)
    local state = read()
    if not state.mood_time then
        state.mood_time = now or os.time()
        save(state)
    end
end

local function moodAt(state, now)
    local elapsed = math.max(0, now - (state.mood_time or now))
    return math.max(0, state.mood - math.floor(elapsed / MOOD_STEP))
end

local function hungerAt(state, now)
    if not state.last_fed then return 100 end
    return math.min(100, math.floor(math.max(0, now - state.last_fed) / HUNGER_STEP))
end

function Cat.status(now)
    now = now or os.time()
    local state = read()
    local hunger = hungerAt(state, now)
    local mood = moodAt(state, now)
    -- Refresh only when a displayed percentage actually changes.
    local next_time
    if hunger < 100 then
        next_time = state.last_fed + (hunger + 1) * HUNGER_STEP
    end
    if mood > 0 and state.mood_time then
        local next_mood = state.mood_time + (state.mood - mood + 1) * MOOD_STEP
        next_time = math.min(next_time or next_mood, next_mood)
    end
    return {
        fish = state.fish,
        hunger = hunger,
        full = hunger < FEED_AT,
        label = hunger == 100 and "肚子饿啦" or hunger >= FEED_AT and "有点饿"
            or hunger >= 20 and "还不饿" or "吃饱啦",
        mood = mood,
        mood_label = mood >= 85 and "超开心" or mood >= 60 and "很开心"
            or mood >= 30 and "想玩啦" or "想你啦",
        refresh_in = next_time and next_time - now,
    }
end

function Cat.changeFish(delta)
    local state = read()
    state.fish = math.max(0, state.fish + delta)
    save(state)
end

local function cheerUp(state, now, points)
    state.mood = math.min(100, moodAt(state, now) + points)
    state.mood_time = now
    save(state)
end

function Cat.play(action, now)
    local state = read()
    cheerUp(state, now or os.time(), action == "yarn" and 10 or 4)
end

function Cat.feed(now)
    now = now or os.time()
    local state = read()
    if hungerAt(state, now) < FEED_AT then
        return false, "我还不饿，留到下次吧！"
    elseif state.fish == 0 then
        return false, "鱼篓空啦，一起去练字钓鱼吧！"
    end
    state.fish = state.fish - 1
    state.last_fed = now
    cheerUp(state, now, 12)
    return true, "啊呜！小鱼真好吃，谢谢你！"
end

return Cat
