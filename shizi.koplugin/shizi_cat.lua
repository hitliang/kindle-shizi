-- Reading and writing share one pet, XP total and fish basket per reader.
local Cat = { FISH_PER_ROUND = 10 }
local KEY = "shizi_cat"
local MEAL_STEP = 6 * 3600 / 100 -- lose one point of satiety every 216 seconds
local MOOD_STEP = 12 * 60          -- five points per hour
local FEED_AT = 50
local TIRED_AT = 80
local NAP_STEP = 30 -- seconds to recover ten points, even outside the plugin

-- The next skill's threshold is also the next level's starting XP.
Cat.skills = {
    { xp = 10, action = "butterfly", label = "追蝴蝶", prompt = "快点蝴蝶，帮我捉住它！", reply = "它停在我的鼻尖上啦！" },
    { xp = 40, action = "hide", label = "躲猫猫", prompt = "我藏好啦！猜猜我在哪儿？", reply = "喵！被你发现啦！" },
    { xp = 100, action = "flower", label = "送花", prompt = "送你一朵花，点花朵收下吧！", reply = "花开啦！谢谢你陪我长大。" },
    { xp = 200, action = "magic", label = "变魔术", prompt = "点一下魔术帽，猜猜里面有谁？", reply = "变！一只小白兔！" },
    { xp = 260, action = "bubbles", label = "戳泡泡", prompt = "来，把三个泡泡都戳破！", reply = "噗噗噗，泡泡变成小星星啦！" },
    { xp = 340, action = "kite", label = "放风筝", prompt = "点点风筝，让它飞起来！", reply = "风筝飞得比云还高！" },
    { xp = 440, action = "drum", label = "敲小鼓", prompt = "跟我一起敲三下小鼓吧！", reply = "咚咚锵！配合得真好！" },
    { xp = 560, action = "garden", label = "种花", prompt = "点花盆，和我一起种颗种子。", reply = "你看，我们的花开啦！" },
    { xp = 700, action = "plane", label = "纸飞机", prompt = "点纸飞机，把它送上天！", reply = "绕了一圈，飞回我的爪子啦！" },
    { xp = 880, action = "stars", label = "摘星星", prompt = "星星躲哪儿了？点亮三颗吧！", reply = "送你一顶星星王冠！" },
    { xp = 1100, action = "rain", label = "变彩虹", prompt = "点点小乌云，下一场雨吧！", reply = "雨停啦，快看彩虹！" },
    { xp = 1350, action = "snow", label = "堆雪人", prompt = "点雪球，一起堆个雪人吧！", reply = "雪人也想和你击掌！" },
    { xp = 1650, action = "treasure", label = "开宝箱", prompt = "找找小钥匙，点一下试试！", reply = "宝箱里藏着一顶王冠！" },
    { xp = 2000, action = "rocket", label = "月球旅行", prompt = "点火箭，带我飞向月亮吧！", reply = "从月亮上给你送个飞吻！" },
}

local function levelAt(xp)
    for level, skill in ipairs(Cat.skills) do
        if xp < skill.xp then return level end
    end
    return #Cat.skills + 1
end

local function cleanName(name)
    if type(name) ~= "string" then return end
    name = name:gsub("　", " "):match("^%s*(.-)%s*$")
    -- LuaJIT strings are bytes. Count UTF-8 leading bytes, not bytes per name.
    local _, count = name:gsub("[^\128-\191]", "")
    if count >= 1 and count <= 6 and not name:find("%c") then return name end
end

local function read()
    local saved = G_reader_settings:readSetting(KEY)
    if type(saved) ~= "table" then saved = {} end
    return {
        fish = math.max(0, math.floor(tonumber(saved.fish) or 1)),
        last_fed = tonumber(saved.last_fed),
        plays_since_meal = math.min(100, math.max(0, math.floor(tonumber(saved.plays_since_meal) or 0))),
        mood = math.min(100, math.max(0, math.floor(tonumber(saved.mood) or 60))),
        mood_time = tonumber(saved.mood_time),
        name = cleanName(saved.name),
        xp = math.max(0, math.floor(tonumber(saved.xp) or 0)),
        fatigue = math.min(100, math.max(0, math.floor(tonumber(saved.fatigue) or 0))),
        sleep_start = tonumber(saved.sleep_start),
        skill_turns = type(saved.skill_turns) == "table" and saved.skill_turns or {},
    }
end

local function save(state)
    G_reader_settings:saveSetting(KEY, state)
end

function Cat.rename(name)
    name = cleanName(name)
    if not name then return false, "请起一个 1～6 个字的名字。" end
    local state = read()
    state.name = name
    save(state)
    return true
end

-- Compare the credited count with the session after grading OR undo.
-- XP and fish are one settings write. A redraw cannot award either twice.
function Cat.practice(previous, correct, total)
    if previous == correct then return end
    local state = read()
    local before = levelAt(state.xp)
    state.xp = math.max(0, state.xp + correct - previous)
    local delta = (correct == total and 1 or 0) - (previous == total and 1 or 0)
    state.fish = math.max(0, state.fish + delta * Cat.FISH_PER_ROUND)
    save(state)
    local after = levelAt(state.xp)
    if after > before then
        return string.format("%s升到 %d 级，学会了%s！", state.name or "小猫", after, Cat.skills[after-1].label)
    end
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

-- Each successful interaction costs one point. Natural digestion stays on the meal clock.
local function satietyAt(state, now)
    if not state.last_fed then return 0 end
    local steps = math.floor(math.max(0, now - state.last_fed) / MEAL_STEP)
    local remaining = 100 - steps - state.plays_since_meal
    if remaining <= 0 then return 0 end
    return remaining, state.last_fed + (steps + 1) * MEAL_STEP
end

-- Keep the original sleep timestamp and starting fatigue until wake-up.
-- Reading status, renaming or earning XP must never apply recovery twice.
local function restAt(state, now)
    if not state.sleep_start then return state.fatigue end
    local steps = math.floor(math.max(0, now - state.sleep_start) / NAP_STEP)
    local needed = math.max(1, math.ceil(state.fatigue / 10))
    if steps >= needed then return 0 end
    return math.max(0, state.fatigue - steps * 10),
        state.sleep_start + (steps + 1) * NAP_STEP, state.sleep_start + needed * NAP_STEP
end

function Cat.sleep(now)
    now = now or os.time()
    local state = read()
    local fatigue, resting = restAt(state, now)
    if resting then return false end
    state.fatigue, state.sleep_start = fatigue, now
    save(state)
    return true
end

function Cat.wake(now)
    local state = read()
    state.fatigue = restAt(state, now or os.time())
    state.sleep_start = nil
    save(state)
end

function Cat.status(now)
    now = now or os.time()
    local state = read()
    local satiety, next_time = satietyAt(state, now)
    local mood = moodAt(state, now)
    local fatigue, next_rest, wake_time = restAt(state, now)
    local level = levelAt(state.xp)
    -- Refresh only when a displayed percentage actually changes.
    if mood > 0 and state.mood_time then
        local next_mood = state.mood_time + (state.mood - mood + 1) * MOOD_STEP
        next_time = math.min(next_time or next_mood, next_mood)
    end
    if next_rest then next_time = math.min(next_time or next_rest, next_rest) end
    return {
        name = state.name or "小猫", named = state.name ~= nil,
        xp = state.xp, level = level, next_skill = Cat.skills[level],
        energy = 100 - fatigue, tired = not next_rest and fatigue >= TIRED_AT,
        sleeping = next_rest ~= nil,
        wake_in = wake_time and wake_time - now,
        energy_label = next_rest and "睡梦中" or fatigue >= TIRED_AT and "好困呀"
            or fatigue >= 50 and "有点累" or "有精神",
        fish = state.fish,
        satiety = satiety, hungry = satiety <= FEED_AT,
        satiety_label = satiety == 0 and "肚子饿啦" or satiety <= FEED_AT and "有点饿"
            or satiety <= 80 and "还不饿" or "吃饱啦",
        mood = mood,
        mood_label = mood >= 85 and "超开心" or mood >= 60 and "很开心"
            or mood >= 30 and "想玩啦" or "想你啦",
        refresh_in = next_time and next_time - now,
    }
end

local function cheerUp(state, now, points)
    state.mood = math.min(100, moodAt(state, now) + points)
    state.mood_time = now
    save(state)
end

function Cat.play(action, now)
    now = now or os.time()
    local state = read()
    local fatigue, resting = restAt(state, now)
    if resting then return false, "嘘，小猫正在睡觉。" end
    local chosen
    for _, skill in ipairs(Cat.skills) do
        if action == skill.action then
            if state.xp < skill.xp then
                return false, string.format("再答对 %d 个字就能学会%s！", skill.xp - state.xp, skill.label)
            end
            chosen = skill
            break
        end
    end
    local active = action == "yarn" or chosen ~= nil
    if fatigue >= TIRED_AT and active then
        return false, "哈欠……让我先睡一觉吧！"
    end
    local satiety = satietyAt(state, now)
    if active and satiety == 0 then
        return false, state.fish > 0 and "肚子咕咕叫，喂我一条鱼吧！" or "鱼篓空啦，点「去钓鱼」吧！"
    end
    if satiety > 0 then state.plays_since_meal = state.plays_since_meal + 1 end
    -- Advance the variation only on a successful start, even across restarts.
    local turn
    if chosen then
        turn = math.max(0, math.floor(tonumber(state.skill_turns[action]) or 0)) + 1
        state.skill_turns[action] = turn
    end
    state.fatigue = math.min(100, fatigue + (active and 6 or 1))
    state.sleep_start = state.fatigue == 100 and now or nil
    cheerUp(state, now, active and 10 or 4)
    return true, nil, chosen, turn
end

function Cat.feed(now)
    now = now or os.time()
    local state = read()
    local _, resting = restAt(state, now)
    if resting then return false, "等我睡醒再吃吧！" end
    if satietyAt(state, now) > FEED_AT then
        return false, "我还不饿，留到下次吧！"
    elseif state.fish == 0 then
        return false, "鱼篓空啦，识字写字都能钓鱼！"
    end
    state.fish = state.fish - 1
    state.last_fed = now
    state.plays_since_meal = 0
    cheerUp(state, now, 12)
    return true, "啊呜！小鱼真好吃，谢谢你！"
end

return Cat
