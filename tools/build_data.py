# -*- coding: utf-8 -*-
"""
Parse 识字表-460个生字-无拼音-A4横向单页.pdf, verify 100% alignment with curated
Grade-2 pinyin-free word pairs (2 words per character), and generate shizi_data.lua.
"""
import os
import re
import fitz

REPO_ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
PDF_PATH = os.path.join(REPO_ROOT, "识字表-460个生字-无拼音-A4横向单页.pdf")
OUT_LUA = os.path.join(REPO_ROOT, "shizi.koplugin", "shizi_data.lua")

UNIT_TITLES = [
    "第一单元",
    "第二单元",
    "第三单元",
    "第四单元",
    "第五单元",
    "第六单元",
    "第七单元",
    "第八单元",
]

# Curated Grade-2 appropriate, pinyin-free words (two words per entry).
# Keyed by (char, is_poly) so the 5 characters that appear both as regular and
# as polyphonic entries in different lessons get distinct, lesson-accurate words!
WORDS = {
    # === 第一单元 ===
    # 阅读 1 《小蝌蚪找妈妈》
    ("蝌", False): ("kē", "蝌蚪", "小蝌蚪"),
    ("蚪", False): ("dǒu", "蝌蚪", "小蝌蚪"),
    ("脑", False): ("nǎo", "脑袋", "大脑"),
    ("袋", False): ("dài", "口袋", "脑袋"),
    ("灰", False): ("huī", "灰色", "灰尘"),
    ("甩", False): ("shuǎi", "甩尾", "甩开"),
    ("活", False): ("huó", "快活", "生活"),
    ("腿", False): ("tuǐ", "后腿", "大腿"),
    ("教", True):  ("jiāo", "教书", "教给"),
    ("迎", False): ("yíng", "迎接", "欢迎"),
    ("嘴", False): ("zuǐ", "嘴巴", "张嘴"),
    ("龟", False): ("guī", "乌龟", "海龟"),
    ("披", False): ("pī", "披风", "披着"),
    ("蹲", False): ("dūn", "蹲下", "蹲着"),
    ("肚", False): ("dù", "肚皮", "肚子"),
    ("鼓", False): ("gǔ", "打鼓", "鼓掌"),
    # 阅读 2 《我是什么》
    ("汽", False): ("qì", "汽车", "水汽"),
    ("越", False): ("yuè", "越过", "越来越"),
    ("温", False): ("wēn", "温和", "温度"),
    ("滴", False): ("dī", "水滴", "雨滴"),
    ("奔", False): ("bēn", "奔跑", "飞奔"),
    ("海", False): ("hǎi", "大海", "海洋"),
    ("洋", False): ("yáng", "海洋", "大洋"),
    ("发", False): ("fā", "发现", "出发"),
    ("坏", False): ("huài", "好坏", "坏事"),
    ("没", True):  ("mò", "淹没", "没过"),
    ("庄", False): ("zhuāng", "庄稼", "村庄"),
    ("稼", False): ("jià", "庄稼", "禾稼"),
    ("屋", False): ("wū", "房屋", "屋子"),
    ("带", False): ("dài", "带来", "皮带"),
    ("灾", False): ("zāi", "灾害", "火灾"),
    ("种", True):  ("zhǒng", "种种", "种子"),
    ("管", False): ("guǎn", "管理", "水管"),
    # 阅读 3 《植物妈妈有办法》
    ("植", False): ("zhí", "植物", "植树"),
    ("如", False): ("rú", "如果", "如同"),
    ("为", True):  ("wéi", "成为", "以为"),
    ("脚", False): ("jiǎo", "脚步", "山脚"),
    ("旅", False): ("lǚ", "旅行", "旅游"),
    ("准", False): ("zhǔn", "准备", "准时"),
    ("备", False): ("bèi", "准备", "备课"),
    ("送", False): ("sòng", "送别", "送给"),
    ("纷", False): ("fēn", "纷纷", "五彩缤纷"),
    ("挂", False): ("guà", "挂念", "挂上"),
    ("挺", False): ("tǐng", "挺立", "笔挺"),
    ("钻", False): ("zuān", "钻出", "钻洞"),
    ("底", False): ("dǐ", "海底", "到底"),
    ("炸", False): ("zhà", "炸开", "爆炸"),
    ("离", False): ("lí", "离开", "分离"),
    ("粗", False): ("cū", "粗心", "粗细"),
    ("得", True):  ("děi", "就得", "总得"),
    # 语文园地一
    ("朗", False): ("lǎng", "晴朗", "朗读"),
    ("雾", False): ("wù", "大雾", "云雾"),
    ("暴", False): ("bào", "暴雨", "风暴"),
    ("雷", False): ("léi", "雷雨", "打雷"),
    ("阵", False): ("zhèn", "阵雨", "一阵风"),
    ("冻", False): ("dòng", "冰冻", "冻住"),
    ("夹", False): ("jiā", "夹子", "雨夹雪"),

    # === 第二单元 ===
    # 识字 1 《场景歌》
    ("帆", False): ("fān", "帆船", "白帆"),
    ("港", False): ("gǎng", "海港", "港口"),
    ("湾", False): ("wān", "港湾", "海湾"),
    ("塘", False): ("táng", "鱼塘", "池塘"),
    ("稻", False): ("dào", "稻田", "水稻"),
    ("行", True):  ("háng", "一行", "银行"),
    ("垂", False): ("chuí", "垂柳", "下垂"),
    ("园", False): ("yuán", "花园", "公园"),
    ("溪", False): ("xī", "小溪", "溪水"),
    ("丛", False): ("cóng", "草丛", "花丛"),
    ("翠", False): ("cuì", "翠竹", "翠绿"),
    ("群", False): ("qún", "一群", "人群"),
    ("队", False): ("duì", "排队", "队伍"),
    ("铜", False): ("tóng", "铜号", "青铜"),
    ("号", False): ("hào", "铜号", "口号"),
    # 识字 2 《树之歌》
    ("榕", False): ("róng", "榕树", "大榕树"),
    ("壮", False): ("zhuàng", "强壮", "壮大"),
    ("梧", False): ("wú", "梧桐", "魁梧"),
    ("桐", False): ("tóng", "梧桐", "泡桐"),
    ("掌", False): ("zhǎng", "手掌", "鼓掌"),
    ("枫", False): ("fēng", "枫叶", "枫树"),
    ("松", False): ("sōng", "松树", "青松"),
    ("柏", False): ("bǎi", "松柏", "柏树"),
    ("桦", False): ("huà", "白桦", "桦树"),
    ("守", False): ("shǒu", "守护", "守卫"),
    ("银", False): ("yín", "银杏", "银色"),
    ("杏", False): ("xìng", "银杏", "杏花"),
    ("杉", False): ("shān", "水杉", "杉树"),
    ("化", False): ("huà", "变化", "化石"),
    ("桂", False): ("guì", "桂花", "桂树"),
    # 识字 3 《拍手歌》
    ("世", False): ("shì", "世界", "世上"),
    ("界", False): ("jiè", "世界", "边界"),
    ("孔", False): ("kǒng", "孔雀", "小孔"),
    ("雀", False): ("què", "孔雀", "麻雀"),
    ("锦", False): ("jǐn", "锦鸡", "织锦"),
    ("雄", False): ("xióng", "雄鹰", "英雄"),
    ("鹰", False): ("yīng", "雄鹰", "老鹰"),
    ("翔", False): ("xiáng", "飞翔", "滑翔"),
    ("雁", False): ("yàn", "大雁", "雁群"),
    ("深", False): ("shēn", "深处", "深浅"),
    ("猛", False): ("měng", "猛虎", "凶猛"),
    ("灵", False): ("líng", "百灵", "机灵"),
    ("休", False): ("xiū", "休息", "午休"),
    ("猫", False): ("māo", "熊猫", "小猫"),
    # 识字 4 《田家四季歌》
    ("季", False): ("jì", "四季", "季节"),
    ("蝴", False): ("hú", "蝴蝶", "花蝴蝶"),
    ("蝶", False): ("dié", "蝴蝶", "彩蝶"),
    ("麦", False): ("mài", "麦苗", "小麦"),
    ("嫩", False): ("nèn", "嫩绿", "鲜嫩"),
    ("肥", False): ("féi", "肥胖", "化肥"),
    ("农", False): ("nóng", "农民", "农忙"),
    ("勤", False): ("qín", "勤劳", "勤快"),
    ("归", False): ("guī", "归来", "回归"),
    ("戴", False): ("dài", "穿戴", "戴帽"),
    ("场", True):  ("cháng", "场院", "一场雨"),
    ("谷", False): ("gǔ", "稻谷", "山谷"),
    ("虽", False): ("suī", "虽然", "虽说"),
    ("辛", False): ("xīn", "辛苦", "辛勤"),
    ("苦", False): ("kǔ", "辛苦", "苦瓜"),
    ("制", False): ("zhì", "制造", "制服"),
    # 语文园地二
    ("丑", False): ("chǒu", "丑小鸭", "美丑"),
    ("恨", False): ("hèn", "悔恨", "痛恨"),
    ("诚", False): ("chéng", "诚实", "真诚"),
    ("虚", False): ("xū", "虚心", "谦虚"),
    ("假", False): ("jiǎ", "真假", "假如"),
    ("漠", False): ("mò", "沙漠", "冷漠"),
    ("助", False): ("zhù", "帮助", "互助"),
    ("贫", False): ("pín", "贫穷", "贫苦"),
    ("富", False): ("fù", "丰富", "富有"),
    ("饥", False): ("jī", "饥饿", "饥寒"),
    ("永", False): ("yǒng", "永远", "永久"),

    # === 第三单元 ===
    # 阅读 4 《彩虹》
    ("虹", False): ("hóng", "彩虹", "长虹"),
    ("浇", False): ("jiāo", "浇花", "浇水"),
    ("壶", False): ("hú", "水壶", "茶壶"),
    ("提", False): ("tí", "提起", "提问"),
    ("洒", False): ("sǎ", "洒水", "飘洒"),
    ("挑", False): ("tiāo", "挑水", "挑选"),
    ("镜", False): ("jìng", "镜子", "眼镜"),
    ("拿", False): ("ná", "拿着", "拿来"),
    ("系", False): ("jì", "系上", "系鞋带"),
    ("荡", False): ("dàng", "荡秋千", "飘荡"),
    ("裙", False): ("qún", "裙子", "花裙"),
    # 阅读 5 《去外婆家》
    ("婆", False): ("pó", "外婆", "婆婆"),
    ("候", False): ("hòu", "时候", "等候"),
    ("趣", False): ("qù", "有趣", "兴趣"),
    ("舅", False): ("jiù", "舅舅", "大舅"),
    ("或", False): ("huò", "或者", "或许"),
    ("留", False): ("liú", "留下", "停留"),
    ("份", False): ("fèn", "一份", "月份"),
    ("喂", False): ("wèi", "喂食", "喂鸡"),
    ("逃", False): ("táo", "逃跑", "逃走"),
    ("曲", False): ("qǔ", "歌曲", "乐曲"),
    ("者", False): ("zhě", "或者", "作者"),
    ("服", False): ("fú", "衣服", "舒服"),
    ("扑", False): ("pū", "扑来", "扑鼻"),
    ("鼻", False): ("bí", "鼻子", "扑鼻"),
    # 阅读 6 《数星星的孩子》
    ("珍", False): ("zhēn", "珍珠", "珍贵"),
    ("碧", False): ("bì", "碧绿", "碧玉"),
    ("靠", False): ("kào", "依靠", "靠近"),
    ("仰", False): ("yǎng", "仰望", "仰头"),
    ("颗", False): ("kē", "一颗星", "颗粒"),
    ("距", False): ("jù", "距离", "相距"),
    ("变", False): ("biàn", "变化", "变成"),
    ("祖", False): ("zǔ", "祖国", "祖父"),
    ("勺", False): ("sháo", "勺子", "铁勺"),
    ("绕", False): ("rào", "围绕", "绕圈"),
    ("转", True):  ("zhuàn", "转动", "转圈"),
    ("楚", False): ("chǔ", "清楚", "楚国"),
    ("汉", False): ("hàn", "汉字", "汉朝"),
    ("刻", False): ("kè", "刻苦", "时刻"),
    ("研", False): ("yán", "研究", "钻研"),
    # 语文园地三
    ("弹", False): ("tán", "弹琴", "弹钢琴"),
    ("钢", False): ("gāng", "钢琴", "钢铁"),
    ("琴", False): ("qín", "钢琴", "弹琴"),
    ("捏", False): ("niē", "捏泥人", "捏住"),
    ("泥", False): ("ní", "泥土", "泥人"),
    ("围", False): ("wéi", "围棋", "周围"),
    ("滚", False): ("gǔn", "滚铁环", "翻滚"),
    ("铁", False): ("tiě", "铁环", "钢铁"),
    ("环", False): ("huán", "铁环", "花环"),
    ("滑", False): ("huá", "滑梯", "滑雪"),
    ("梯", False): ("tī", "滑梯", "楼梯"),

    # === 第四单元 ===
    # 阅读 7 《古诗二首》
    ("登", False): ("dēng", "登山", "登楼"),
    ("唐", False): ("táng", "唐朝", "唐诗"),
    ("依", False): ("yī", "依靠", "依然"),
    ("尽", False): ("jìn", "尽力", "用尽"),
    ("欲", False): ("yù", "欲穷", "食欲"),
    ("穷", False): ("qióng", "无穷", "贫穷"),
    ("层", False): ("céng", "一层楼", "云层"),
    ("瀑", False): ("pù", "瀑布", "飞瀑"),
    ("布", False): ("bù", "瀑布", "布匹"),
    ("炉", False): ("lú", "香炉", "火炉"),
    ("紫", False): ("zǐ", "紫色", "紫烟"),
    ("烟", False): ("yān", "烟火", "青烟"),
    ("遥", False): ("yáo", "遥远", "遥望"),
    # 阅读 8 《黄山奇石》
    ("闻", False): ("wén", "闻名", "新闻"),
    ("景", False): ("jǐng", "风景", "景色"),
    ("区", False): ("qū", "景区", "山区"),
    ("省", False): ("shěng", "节省", "省会"),
    ("秀", False): ("xiù", "秀丽", "优秀"),
    ("神", False): ("shén", "神奇", "精神"),
    ("仙", False): ("xiān", "仙女", "神仙"),
    ("盘", False): ("pán", "盘子", "圆盘"),
    ("指", False): ("zhǐ", "手指", "指向"),
    ("巨", False): ("jù", "巨大", "巨石"),
    ("伸", False): ("shēn", "伸手", "伸展"),
    ("都", True):  ("dū", "首都", "都市"),
    ("著", False): ("zhù", "著名", "著作"),
    ("抢", False): ("qiǎng", "抢先", "抢答"),
    ("状", False): ("zhuàng", "形状", "奖状"),
    ("岩", False): ("yán", "岩石", "山岩"),
    # 阅读 9 《日月潭》
    ("潭", False): ("tán", "日月潭", "潭水"),
    ("茂", False): ("mào", "茂盛", "茂密"),
    ("盛", False): ("shèng", "茂盛", "盛开"),
    ("胜", False): ("shèng", "胜利", "名胜"),
    ("央", False): ("yāng", "中央", "央求"),
    ("岛", False): ("dǎo", "小岛", "海岛"),
    ("隐", False): ("yǐn", "隐约", "隐藏"),
    ("约", False): ("yuē", "隐约", "大约"),
    ("倒", False): ("dào", "倒映", "倒影"),
    ("映", False): ("yìng", "倒映", "放映"),
    ("整", False): ("zhěng", "整齐", "整个"),
    ("童", False): ("tóng", "儿童", "童话"),
    ("吸", False): ("xī", "吸引", "呼吸"),
    ("引", False): ("yǐn", "吸引", "引导"),
    ("客", False): ("kè", "客人", "游客"),
    # 阅读 10 《葡萄沟》
    ("葡", False): ("pú", "葡萄", "葡萄干"),
    ("萄", False): ("táo", "葡萄", "葡萄沟"),
    ("沟", False): ("gōu", "山沟", "水沟"),
    ("坡", False): ("pō", "山坡", "上坡"),
    ("密", False): ("mì", "茂密", "秘密"),
    ("枝", False): ("zhī", "树枝", "枝叶"),
    ("淡", False): ("dàn", "淡绿", "淡水"),
    ("好", True):  ("hào", "好客", "爱好"),
    ("族", False): ("zú", "民族", "家族"),
    ("够", False): ("gòu", "足够", "能够"),
    ("收", False): ("shōu", "丰收", "收获"),
    ("市", False): ("shì", "城市", "市场"),
    ("干", True):  ("gān", "葡萄干", "干净"),
    ("钉", False): ("dìng", "钉扣子", "钉牢"),
    ("分", True):  ("fèn", "水分", "养分"),
    ("颜", False): ("yán", "颜色", "颜料"),
    ("味", False): ("wèi", "味道", "香味"),
    # 语文园地四
    ("订", False): ("dìng", "订票", "预订"),
    ("效", False): ("xiào", "有效", "效果"),
    ("丰", False): ("fēng", "丰收", "丰富"),
    ("昌", False): ("chāng", "南昌", "昌盛"),
    ("付", False): ("fù", "付款", "付出"),
    ("卧", False): ("wò", "卧铺", "卧室"),
    ("铺", False): ("pù", "卧铺", "店铺"),
    ("改", False): ("gǎi", "改签", "改正"),
    ("签", False): ("qiān", "签字", "改签"),
    ("退", False): ("tuì", "退票", "后退"),
    ("更", True):  ("gēng", "更改", "更换"),
    ("维", False): ("wéi", "维护", "二维码"),
    ("码", False): ("mǎ", "号码", "密码"),

    # === 第五单元 ===
    # 阅读 11 《坐井观天》
    ("观", False): ("guān", "观看", "坐井观天"),
    ("沿", False): ("yán", "井沿", "沿着"),
    ("渴", False): ("kě", "口渴", "解渴"),
    ("话", False): ("huà", "说话", "童话"),
    ("弄", False): ("nòng", "弄错", "摆弄"),
    ("错", False): ("cuò", "对错", "错误"),
    ("际", False): ("jì", "无边无际", "天际"),
    ("抬", False): ("tái", "抬头", "抬起"),
    ("信", False): ("xìn", "相信", "写信"),
    # 阅读 12 《寒号鸟》
    ("号", True):  ("háo", "寒号鸟", "哀号"),
    ("当", True):  ("dàng", "当作", "上当"),
    ("鹊", False): ("què", "喜鹊", "鹊桥"),
    ("寻", False): ("xún", "寻找", "寻人"),
    ("枯", False): ("kū", "枯草", "干枯"),
    ("却", False): ("què", "冷却", "退却"),
    ("劝", False): ("quàn", "劝告", "劝说"),
    ("刮", False): ("guā", "刮风", "刮开"),
    ("死", False): ("sǐ", "冻死", "生死"),
    ("将", False): ("jiāng", "将来", "将要"),
    ("且", False): ("qiě", "而且", "并且"),
    ("狂", False): ("kuáng", "狂风", "疯狂"),
    ("冷", False): ("lěng", "寒冷", "冷水"),
    ("重", False): ("chóng", "重复", "重新"),
    ("复", False): ("fù", "复习", "重复"),
    ("哀", False): ("āi", "哀号", "悲哀"),
    ("唤", False): ("huàn", "呼唤", "叫唤"),
    # 阅读 13 《我要的是葫芦》
    ("葫", False): ("hú", "葫芦", "小葫芦"),
    ("芦", False): ("lú", "葫芦", "芦苇"),
    ("谢", False): ("xiè", "谢谢", "感谢"),
    ("以", False): ("yǐ", "以后", "可以"),
    ("盯", False): ("dīng", "盯着", "紧盯"),
    ("赛", False): ("sài", "比赛", "赛跑"),
    ("怪", False): ("guài", "奇怪", "怪事"),
    ("慢", False): ("màn", "慢慢", "快慢"),
    # 语文园地五
    ("轿", False): ("jiào", "轿车", "花轿"),
    ("救", False): ("jiù", "救命", "救护车"),
    ("摩", False): ("mó", "摩托车", "按摩"),
    ("托", False): ("tuō", "托起", "摩托车"),
    ("防", False): ("fáng", "消防车", "预防"),
    ("渔", False): ("yú", "渔船", "渔民"),
    ("货", False): ("huò", "货车", "货物"),
    ("科", False): ("kē", "科学", "科技"),
    ("考", False): ("kǎo", "考试", "思考"),
    ("察", False): ("chá", "观察", "考察"),

    # === 第六单元 ===
    # 阅读 14 《八角楼上》
    ("楼", False): ("lóu", "大楼", "高楼"),
    ("艰", False): ("jiān", "艰苦", "艰难"),
    ("斗", True):  ("dòu", "斗争", "战斗"),
    ("代", False): ("dài", "年代", "代表"),
    ("临", False): ("lín", "降临", "临时"),
    ("腊", False): ("là", "腊月", "腊梅"),
    ("军", False): ("jūn", "军人", "海军"),
    ("薄", False): ("báo", "薄毯子", "薄纸"),
    ("章", False): ("zhāng", "文章", "奖章"),
    ("握", False): ("wò", "握手", "握紧"),
    ("凝", False): ("níng", "凝视", "凝固"),
    ("觉", True):  ("jué", "察觉", "觉得"),
    ("油", False): ("yóu", "油灯", "加油"),
    ("辉", False): ("huī", "光辉", "辉煌"),
    ("革", False): ("gé", "革命", "改革"),
    ("命", False): ("mìng", "生命", "命令"),
    ("利", False): ("lì", "胜利", "利用"),
    # 阅读 15 《朱德的扁担》
    ("朱", False): ("zhū", "朱红", "朱德"),
    ("德", False): ("dé", "品德", "美德"),
    ("扁", False): ("biǎn", "扁担", "扁豆"),
    ("担", False): ("dàn", "扁担", "重担"),
    ("同", False): ("tóng", "同学", "相同"),
    ("志", False): ("zhì", "同志", "志气"),
    ("伍", False): ("wǔ", "队伍", "落伍"),
    ("敌", False): ("dí", "敌人", "敌军"),
    ("根", False): ("gēn", "树根", "根据"),
    ("据", False): ("jù", "根据", "证据"),
    ("抽", False): ("chōu", "抽水", "抽出"),
    ("陡", False): ("dǒu", "陡峭", "山陡"),
    ("鞋", False): ("xié", "草鞋", "皮鞋"),
    ("疼", False): ("téng", "心疼", "疼痛"),
    ("敬", False): ("jìng", "敬爱", "尊敬"),
    # 阅读 16 《难忘的泼水节》
    ("泼", False): ("pō", "泼水", "活泼"),
    ("民", False): ("mín", "人民", "民族"),
    ("度", False): ("dù", "欢度", "温度"),
    ("特", False): ("tè", "特别", "特点"),
    ("周", False): ("zhōu", "周围", "周末"),
    ("恩", False): ("ēn", "感恩", "恩情"),
    ("敲", False): ("qiāo", "敲门", "敲鼓"),
    ("铺", True):  ("pū", "铺路", "铺满"),
    ("龙", False): ("lóng", "龙船", "恐龙"),
    ("串", False): ("chuàn", "一串", "串门"),
    ("容", False): ("róng", "笑容", "容易"),
    ("踩", False): ("cǎi", "踩水", "踩踏"),
    ("始", False): ("shǐ", "开始", "始终"),
    ("盛", True):  ("chéng", "盛满", "盛饭"),
    ("碗", False): ("wǎn", "饭碗", "大碗"),
    ("祝", False): ("zhù", "祝福", "祝愿"),
    ("寿", False): ("shòu", "长寿", "寿星"),
    # 阅读 17 《刘胡兰》
    ("刘", False): ("liú", "姓刘", "刘胡兰"),
    ("兰", False): ("lán", "兰花", "玉兰"),
    ("派", False): ("pài", "派出", "气派"),
    ("由", False): ("yóu", "由于", "自由"),
    ("于", False): ("yú", "于是", "由于"),
    ("卖", False): ("mài", "买卖", "卖出"),
    ("员", False): ("yuán", "队员", "成员"),
    ("捕", False): ("bǔ", "捕捉", "捕鱼"),
    ("买", False): ("mǎi", "买菜", "买卖"),
    ("似", False): ("shì", "似的", "铁似的"),
    ("踏", False): ("tà", "踏步", "踩踏"),
    ("烈", False): ("liè", "热烈", "烈士"),
    ("荣", False): ("róng", "光荣", "荣誉"),
    ("岁", False): ("suì", "岁月", "几岁"),
    ("题", False): ("tí", "题目", "问题"),
    # 语文园地六
    ("锋", False): ("fēng", "锋利", "先锋"),
    ("蜜", False): ("mì", "蜂蜜", "蜜蜂"),
    ("峰", False): ("fēng", "山峰", "顶峰"),
    ("蜂", False): ("fēng", "蜜蜂", "蜂巢"),
    ("爆", False): ("bào", "爆炸", "爆竹"),
    ("争", False): ("zhēng", "争气", "争取"),
    ("抄", False): ("chāo", "抄写", "摘抄"),
    ("炒", False): ("chǎo", "炒菜", "炒饭"),
    ("幕", False): ("mù", "开幕", "银幕"),
    ("墓", False): ("mù", "扫墓", "墓地"),
    ("慕", False): ("mù", "羡慕", "爱慕"),

    # === 第七单元 ===
    # 阅读 18 《古诗二首》
    ("绝", False): ("jué", "绝句", "绝对"),
    ("径", False): ("jìng", "小径", "路径"),
    ("踪", False): ("zōng", "踪影", "跟踪"),
    ("灭", False): ("miè", "灭火", "消灭"),
    ("舟", False): ("zhōu", "小舟", "龙舟"),
    ("钓", False): ("diào", "钓鱼", "垂钓"),
    ("似", True):  ("sì", "似乎", "相似"),
    ("庐", False): ("lú", "庐山", "茅庐"),
    ("笼", False): ("lǒng", "笼盖", "笼罩"),
    ("盖", False): ("gài", "盖子", "覆盖"),
    ("苍", False): ("cāng", "苍茫", "苍白"),
    ("茫", False): ("máng", "苍茫", "茫茫"),
    # 阅读 19 《雾在哪里》
    ("论", False): ("lùn", "无论", "讨论"),
    ("暗", False): ("àn", "黑暗", "暗处"),
    ("岸", False): ("àn", "海岸", "河岸"),
    ("街", False): ("jiē", "街道", "大街"),
    ("梁", False): ("liáng", "桥梁", "房梁"),
    ("甚", False): ("shèn", "甚至", "甚好"),
    ("至", False): ("zhì", "甚至", "至少"),
    ("切", False): ("qiè", "一切", "亲切"),
    ("躲", False): ("duǒ", "躲藏", "躲开"),
    ("该", False): ("gāi", "应该", "本该"),
    ("悠", False): ("yōu", "悠闲", "悠久"),
    ("闲", False): ("xián", "悠闲", "空闲"),
    ("散", False): ("sàn", "散步", "分散"),
    ("失", False): ("shī", "消失", "失去"),
    # 阅读 20 《雪孩子》
    ("堆", False): ("duī", "雪堆", "土堆"),
    ("累", False): ("lèi", "劳累", "累了"),
    ("添", False): ("tiān", "添加", "添柴"),
    ("柴", False): ("chái", "柴火", "木柴"),
    ("烧", False): ("shāo", "烧火", "燃烧"),
    ("旺", False): ("wàng", "旺盛", "兴旺"),
    ("闭", False): ("bì", "闭眼", "关闭"),
    ("哎", False): ("āi", "哎呀", "哎哟"),
    ("旁", False): ("páng", "旁边", "两旁"),
    ("冲", False): ("chōng", "冲进", "冲洗"),
    ("哇", False): ("wa", "好哇", "来哇"),
    ("终", False): ("zhōng", "终于", "始终"),
    ("浑", False): ("hún", "浑身", "浑浊"),
    ("淋", False): ("lín", "淋雨", "淋湿"),
    ("晒", False): ("shài", "晒太阳", "晾晒"),
    # 语文园地七
    ("漱", False): ("shù", "漱口", "洗漱"),
    ("饿", False): ("è", "饥饿", "饿了"),
    ("沼", False): ("zhǎo", "沼泽", "泥沼"),
    ("泽", False): ("zé", "沼泽", "光泽"),
    ("宁", False): ("níng", "安宁", "宁静"),
    ("杠", False): ("gàng", "杠杆", "单杠"),
    ("杆", False): ("gǎn", "杠杆", "笔杆"),
    ("栋", False): ("dòng", "一栋楼", "栋梁"),
    ("库", False): ("kù", "水库", "车库"),
    ("闸", False): ("zhá", "水闸", "闸门"),
    ("羔", False): ("gāo", "羊羔", "小羊羔"),
    ("蝗", False): ("huáng", "蝗虫", "飞蝗"),

    # === 第八单元 ===
    # 阅读 21 《称赞》
    ("称", False): ("chēng", "称赞", "名称"),
    ("赞", False): ("zàn", "称赞", "赞美"),
    ("刺", False): ("cì", "刺猬", "鱼刺"),
    ("猬", False): ("wèi", "刺猬", "小刺猬"),
    ("板", False): ("bǎn", "木板", "黑板"),
    ("凳", False): ("dèng", "板凳", "凳子"),
    ("但", False): ("dàn", "但是", "不但"),
    ("极", False): ("jí", "极好", "北极"),
    ("傍", False): ("bàng", "傍晚", "依傍"),
    ("苹", False): ("píng", "苹果", "青苹果"),
    ("泄", False): ("xiè", "泄气", "发泄"),
    ("接", False): ("jiē", "接受", "接着"),
    ("除", False): ("chú", "消除", "除法"),
    ("疲", False): ("pí", "疲劳", "疲倦"),
    ("劳", False): ("láo", "劳动", "疲劳"),
    # 阅读 22 《纸船和风筝》
    ("筝", False): ("zhēng", "风筝", "古筝"),
    ("鼠", False): ("shǔ", "松鼠", "老鼠"),
    ("折", False): ("zhé", "折纸", "对折"),
    ("漂", False): ("piāo", "漂流", "漂浮"),
    ("扎", False): ("zā", "扎风筝", "扎辫子"),
    ("乘", False): ("chéng", "乘风", "乘车"),
    ("抓", False): ("zhuā", "抓住", "抓紧"),
    ("线", False): ("xiàn", "风筝线", "毛线"),
    ("莓", False): ("méi", "草莓", "蓝莓"),
    ("俩", False): ("liǎ", "咱俩", "哥俩"),
    ("架", False): ("jià", "书架", "吵架"),
    ("受", False): ("shòu", "接受", "感受"),
    ("愿", False): ("yuàn", "愿意", "心愿"),
    ("朝", True):  ("cháo", "朝着", "朝向"),
    ("取", False): ("qǔ", "取得", "取出"),
    # 阅读 23 《快乐的小河》/《风娃娃》
    ("撞", False): ("zhuàng", "撞倒", "碰撞"),
    ("怨", False): ("yuàn", "抱怨", "埋怨"),
    ("软", False): ("ruǎn", "柔软", "软和"),
    ("呜", False): ("wū", "呜呜", "呜咽"),
    ("慈", False): ("cí", "慈祥", "慈爱"),
    ("祥", False): ("xiáng", "慈祥", "吉祥"),
    ("量", False): ("liàng", "力量", "重量"),
    ("跌", False): ("diē", "跌倒", "跌落"),
    ("摔", False): ("shuāi", "摔倒", "摔跤"),
    ("擦", False): ("cā", "擦干", "擦汗"),
    ("咱", False): ("zán", "咱们", "咱俩"),
    ("推", False): ("tuī", "推开", "推动"),
    ("驶", False): ("shǐ", "行驶", "驾驶"),
    ("坚", False): ("jiān", "坚硬", "坚持"),
    ("硬", False): ("yìng", "坚硬", "硬币"),
    ("冲", True):  ("chòng", "冲着", "冲劲"),
    # 语文园地八
    ("狼", False): ("láng", "大灰狼", "野狼"),
    ("猩", False): ("xīng", "猩猩", "大猩猩"),
    ("鹤", False): ("hè", "白鹤", "仙鹤"),
    ("蛇", False): ("shé", "小蛇", "毒蛇"),
    ("鸽", False): ("gē", "鸽子", "白鸽"),
    ("蚕", False): ("cán", "春蚕", "蚕丝"),
    ("蚯", False): ("qiū", "蚯蚓", "小蚯蚓"),
    ("蚓", False): ("yǐn", "蚯蚓", "大蚯蚓"),
    ("骆", False): ("luò", "骆驼", "小骆驼"),
    ("驼", False): ("tuó", "骆驼", "驼背"),
    ("狮", False): ("shī", "狮子", "雄狮"),
}


def parse_pdf(pdf_path):
    doc = fitz.open(pdf_path)
    page = doc[0]
    d = page.get_text("dict")
    spans = []
    for b in d["blocks"]:
        if b["type"] == 0:
            for line in b["lines"]:
                for s in line["spans"]:
                    t = s["text"].strip()
                    if not t:
                        continue
                    x0, y0, x1, y1 = s["bbox"]
                    if y0 < 50:
                        continue
                    if x0 >= 420 and y0 >= 550:
                        continue
                    col = 0 if x0 < 420 else 1
                    spans.append((col, y0, x0, t, s["color"], s["size"]))
    rows = []
    for s in sorted(spans, key=lambda r: (r[0], r[1], r[2])):
        if rows and rows[-1][0][0] == s[0] and abs(rows[-1][0][1] - s[1]) < 8:
            rows[-1].append(s)
        else:
            rows.append([s])

    units = []
    cur_unit = []
    for r in rows:
        r.sort(key=lambda s: s[2])
        label = " ".join(s[3] for s in r if s[5] < 15)
        chars = []
        for s in r:
            if s[5] >= 15:
                is_poly = (s[4] != 0)
                for ch in s[3]:
                    if "\u4e00" <= ch <= "\u9fff":
                        chars.append((ch, is_poly))
        cur_unit.append((label, chars))
        if label.startswith("语文园地"):
            units.append(cur_unit)
            cur_unit = []

    assert not cur_unit, f"Unexpected trailing rows: {cur_unit}"
    assert len(units) == 8, f"Expected 8 units, got {len(units)}"
    return units


def lua_str(s):
    return '"' + s.replace("\\", "\\\\").replace('"', '\\"') + '"'


def main():
    units = parse_pdf(PDF_PATH)

    used_keys = set()
    regular_count = 0
    poly_count = 0
    seen_ids = set()

    lua_units = []
    for u_idx, lessons in enumerate(units, 1):
        entries = []
        for lesson_label, chars in lessons:
            for ch, is_poly in chars:
                key = (ch, is_poly)
                assert key in WORDS, f"Missing words for {key} in Unit {u_idx} {lesson_label}"
                py, w1, w2 = WORDS[key]
                assert isinstance(py, str) and len(py) > 0, f"Missing pinyin for {ch}"
                assert ch in w1, f"Word1 {w1} does not contain {ch}"
                assert ch in w2, f"Word2 {w2} does not contain {ch}"
                assert w1 != w2, f"Duplicate words for {ch}: {w1}"
                for w in (w1, w2):
                    assert 2 <= len(w) <= 4, f"Word length out of 2..4 for {ch}: {w}"
                    assert all("\u4e00" <= c <= "\u9fff" for c in w), f"Non-CJK char in word {w}"
                used_keys.add(key)

                # Stable unique ID across versions
                entry_id = f"p_{ch}" if is_poly else f"c_{ch}"
                assert entry_id not in seen_ids, f"Duplicate ID {entry_id}"
                seen_ids.add(entry_id)

                if is_poly:
                    poly_count += 1
                else:
                    regular_count += 1

                entries.append({
                    "id": entry_id,
                    "char": ch,
                    "pinyin": py,
                    "words": (w1, w2),
                    "lesson": lesson_label,
                    "poly": is_poly,
                    "unit": u_idx,
                })
        lua_units.append((u_idx, UNIT_TITLES[u_idx - 1], entries))

    assert regular_count == 460, f"Expected 460 regular chars, got {regular_count}"
    assert poly_count == 22, f"Expected 22 poly chars, got {poly_count}"
    unused = set(WORDS.keys()) - used_keys
    assert not unused, f"Unused keys in WORDS: {unused}"

    os.makedirs(os.path.dirname(OUT_LUA), exist_ok=True)
    lines = [
        "-- Auto-generated from 识字表-460个生字-无拼音-A4横向单页.pdf",
        "-- 二年级识字表：共 8 个单元，460 个生字 + 22 个已学多音字（无拼音）",
        "local ShiziData = {",
        '    version = "2026.1",',
        '    mode = "shizi",',
        "    total_regular = 460,",
        "    total_poly = 22,",
        "    units = {",
    ]
    for u_idx, u_title, entries in lua_units:
        u_reg = sum(1 for e in entries if not e["poly"])
        u_poly = sum(1 for e in entries if e["poly"])
        lines.append("        {")
        lines.append(f"            id = {u_idx},")
        lines.append(f"            title = {lua_str(u_title)},")
        lines.append(f"            regular_count = {u_reg},")
        lines.append(f"            poly_count = {u_poly},")
        lines.append("            items = {")
        for e in entries:
            poly_str = ", poly = true" if e["poly"] else ""
            lines.append(
                f"                {{ id = {lua_str(e['id'])}, char = {lua_str(e['char'])}, "
                f"pinyin = {lua_str(e['pinyin'])}, "
                f"words = {{ {lua_str(e['words'][0])}, {lua_str(e['words'][1])} }}, "
                f"lesson = {lua_str(e['lesson'])}, unit = {e['unit']}{poly_str} }},"
            )
        lines.append("            },")
        lines.append("        },")
    lines.append("    },")
    lines.append("}")
    lines.append("")
    lines.append("-- Build flat lookup helpers on load")
    lines.append("function ShiziData.getItems(unit_id, include_poly)")
    lines.append("    local out = {}")
    lines.append("    for _, unit in ipairs(ShiziData.units) do")
    lines.append("        if not unit_id or unit.id == unit_id then")
    lines.append("            for _, item in ipairs(unit.items) do")
    lines.append("                if include_poly or not item.poly then")
    lines.append("                    out[#out + 1] = item")
    lines.append("                end")
    lines.append("            end")
    lines.append("        end")
    lines.append("    end")
    lines.append("    return out")
    lines.append("end")
    lines.append("")
    lines.append("function ShiziData.getUnit(unit_id)")
    lines.append("    return ShiziData.units[unit_id]")
    lines.append("end")
    lines.append("")
    lines.append("return ShiziData")
    lines.append("")

    with open(OUT_LUA, "w", encoding="utf-8", newline="\n") as f:
        f.write("\n".join(lines))

    print(f"SUCCESS: Wrote {OUT_LUA}")
    print(f"Verified {len(lua_units)} units: {regular_count} regular + {poly_count} poly = {regular_count + poly_count} entries.")
    for u_idx, u_title, entries in lua_units:
        r = sum(1 for e in entries if not e["poly"])
        p = sum(1 for e in entries if e["poly"])
        print(f"  {u_title}: {r} 生字 (+ {p} 多音字)")


if __name__ == "__main__":
    main()
