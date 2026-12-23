# -*- coding: utf-8 -*-
"""
Parse 写字表-250字带拼音-A4横向单页.pdf, verify 100% alignment with curated
Grade-2 unambiguous cloze word pairs (2 words per character), and generate xiezi_data.lua.
"""
import os
import fitz

REPO_ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
PDF_PATH = os.path.join(REPO_ROOT, "写字表-250字带拼音-A4横向单页.pdf")
OUT_LUA = os.path.join(REPO_ROOT, "shizi.koplugin", "xiezi_data.lua")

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

# Curated Grade-2 unambiguous word pairs matching each character's exact pinyin in the PDF.
# Keyed by (char, pinyin) so every reading is verified against the PDF.
WORDS = {
    # === 第一单元 (28) ===
    # 阅读 1
    ("两", "liǎng"): ("两个", "两边"),
    ("条", "tiáo"):  ("一条鱼", "面条"),
    ("哪", "nǎ"):    ("哪里", "哪儿"),
    ("宽", "kuān"):  ("宽大", "宽广"),
    ("那", "nà"):    ("那里", "那边"),
    ("短", "duǎn"):  ("长短", "短小"),
    ("孩", "hái"):   ("孩子", "小孩"),
    ("成", "chéng"): ("成长", "成功"),
    # 阅读 2
    ("升", "shēng"): ("上升", "升旗"),
    ("连", "lián"):  ("连忙", "连接"),
    ("起", "qǐ"):    ("起来", "一起"),
    ("海", "hǎi"):   ("大海", "海洋"),
    ("洋", "yáng"):  ("海洋", "大洋"),
    ("许", "xǔ"):    ("许多", "也许"),
    ("作", "zuò"):   ("作业", "工作"),
    ("法", "fǎ"):    ("办法", "方法"),
    # 阅读 3
    ("如", "rú"):    ("如果", "如同"),
    ("果", "guǒ"):   ("水果", "如果"),
    ("已", "yǐ"):    ("已经", "早已"),
    ("经", "jīng"):  ("已经", "经过"),
    ("别", "bié"):   ("别人", "告别"),
    ("轻", "qīng"):  ("轻轻", "轻重"),
    ("发", "fā"):    ("发现", "出发"),
    ("胆", "dǎn"):   ("大胆", "胆小"),
    ("肚", "dù"):    ("肚皮", "肚子"),
    ("识", "shí"):   ("认识", "识字"),
    # 语文园地一
    ("转", "zhuǎn"): ("转身", "转弯"),
    ("夹", "jiā"):   ("夹子", "夹菜"),

    # === 第二单元 (37) ===
    # 识字 1
    ("处", "chù"):   ("到处", "深处"),
    ("块", "kuài"):  ("一块石", "冰块"),
    ("座", "zuò"):   ("座位", "一座山"),
    ("园", "yuán"):  ("花园", "公园"),
    ("群", "qún"):   ("一群", "人群"),
    ("队", "duì"):   ("排队", "队伍"),
    ("领", "lǐng"):  ("红领巾", "带领"),
    # 识字 2
    ("树", "shù"):   ("大树", "树叶"),
    ("之", "zhī"):   ("之后", "之间"),
    ("杨", "yáng"):  ("杨树", "白杨"),
    ("松", "sōng"):  ("松树", "青松"),
    ("柏", "bǎi"):   ("松柏", "柏树"),
    ("化", "huà"):   ("变化", "化石"),
    ("金", "jīn"):   ("金色", "金黄"),
    ("桂", "guì"):   ("桂花", "桂树"),
    # 识字 3
    ("拍", "pāi"):   ("拍手", "拍球"),
    ("世", "shì"):   ("世界", "世纪"),
    ("界", "jiè"):   ("世界", "边界"),
    ("彩", "cǎi"):   ("彩色", "彩虹"),
    ("丛", "cóng"):  ("草丛", "花丛"),
    ("休", "xiū"):   ("休息", "午休"),
    ("朋", "péng"):  ("朋友", "亲朋"),
    ("友", "yǒu"):   ("朋友", "友好"),
    ("保", "bǎo"):   ("保护", "保卫"),
    ("护", "hù"):    ("保护", "爱护"),
    # 识字 4
    ("季", "jì"):    ("四季", "季节"),
    ("肥", "féi"):   ("肥胖", "化肥"),
    ("农", "nóng"):  ("农民", "农忙"),
    ("事", "shì"):   ("事情", "故事"),
    ("谷", "gǔ"):    ("稻谷", "山谷"),
    ("体", "tǐ"):    ("身体", "体育"),
    ("辛", "xīn"):   ("辛苦", "辛勤"),
    ("苦", "kǔ"):    ("辛苦", "苦瓜"),
    ("初", "chū"):   ("初夏", "当初"),
    ("年", "nián"):  ("过年", "一年"),
    # 语文园地二
    ("丑", "chǒu"):  ("丑小鸭", "美丑"),
    ("诚", "chéng"): ("诚实", "真诚"),

    # === 第三单元 (32) ===
    # 阅读 4
    ("丽", "lì"):    ("美丽", "秀丽"),
    ("提", "tí"):    ("提起", "提问"),
    ("吗", "ma"):    ("好吗", "行吗"),
    ("圆", "yuán"):  ("圆形", "团圆"),
    ("哥", "gē"):    ("哥哥", "大哥"),
    ("秋", "qiū"):   ("秋天", "秋千"),
    ("挂", "guà"):   ("挂念", "挂上"),
    ("啊", "a"):     ("真美啊", "好啊"),
    # 阅读 5
    ("宝", "bǎo"):   ("宝贝", "宝石"),
    ("玩", "wán"):   ("玩具", "玩耍"),
    ("活", "huó"):   ("快活", "生活"),
    ("些", "xiē"):   ("一些", "这些"),
    ("总", "zǒng"):  ("总是", "总共"),
    ("给", "gěi"):   ("送给", "还给"),
    ("诉", "sù"):    ("告诉", "倾诉"),
    ("曲", "qǔ"):    ("歌曲", "乐曲"),
    ("名", "míng"):  ("名字", "有名"),
    ("香", "xiāng"): ("香味", "花香"),
    # 阅读 6
    ("数", "shǔ"):   ("数星星", "数不清"),
    ("晚", "wǎn"):   ("晚上", "夜晚"),
    ("奶", "nǎi"):   ("奶奶", "牛奶"),
    ("您", "nín"):   ("您好", "请您"),
    ("爷", "yé"):    ("爷爷", "大爷"),
    ("很", "hěn"):   ("很好", "很多"),
    ("变", "biàn"):  ("变化", "变成"),
    ("勺", "sháo"):  ("勺子", "铁勺"),
    ("张", "zhāng"): ("张开", "一张纸"),
    ("汉", "hàn"):   ("汉字", "汉朝"),
    # 语文园地三
    ("图", "tú"):    ("图画", "地图"),
    ("泥", "ní"):    ("泥土", "泥人"),
    ("铁", "tiě"):   ("铁环", "钢铁"),
    ("环", "huán"):  ("铁环", "花环"),

    # === 第四单元 (36) ===
    # 阅读 7
    ("依", "yī"):    ("依靠", "依然"),
    ("尽", "jìn"):   ("尽力", "用尽"),
    ("穷", "qióng"): ("无穷", "贫穷"),
    ("层", "céng"):  ("云层", "一层楼"),
    ("照", "zhào"):  ("阳光照", "照亮"),
    ("炉", "lú"):    ("香炉", "火炉"),
    ("烟", "yān"):   ("烟火", "青烟"),
    ("川", "chuān"): ("山川", "冰川"),
    ("直", "zhí"):   ("一直", "笔直"),
    ("银", "yín"):   ("银色", "银行"),
    # 阅读 8
    ("仙", "xiān"):  ("神仙", "仙女"),
    ("顶", "dǐng"):  ("山顶", "头顶"),
    ("巨", "jù"):    ("巨大", "巨石"),
    ("位", "wèi"):   ("座位", "位置"),
    ("闪", "shǎn"):  ("闪亮", "闪电"),
    ("狗", "gǒu"):   ("小狗", "猎狗"),
    ("形", "xíng"):  ("形状", "圆形"),
    ("状", "zhuàng"):("形状", "奖状"),
    # 阅读 9
    ("湖", "hú"):    ("湖水", "西湖"),
    ("区", "qū"):    ("景区", "山区"),
    ("胜", "shèng"): ("胜利", "名胜"),
    ("岛", "dǎo"):   ("小岛", "海岛"),
    ("弯", "wān"):   ("弯腰", "拐弯"),
    ("现", "xiàn"):  ("现在", "发现"),
    ("就", "jiù"):   ("就是", "成就"),
    ("外", "wài"):   ("外面", "中外"),
    # 阅读 10
    ("份", "fèn"):   ("一份", "月份"),
    ("枝", "zhī"):   ("树枝", "枝叶"),
    ("客", "kè"):    ("客人", "游客"),
    ("城", "chéng"): ("城市", "长城"),
    ("市", "shì"):   ("城市", "市场"),
    ("孔", "kǒng"):  ("小孔", "孔雀"),
    ("钉", "dìng"):  ("钉扣子", "钉牢"),
    ("味", "wèi"):   ("味道", "香味"),
    # 语文园地四
    ("号", "hào"):   ("口号", "铜号"),
    ("丰", "fēng"):  ("丰收", "丰富"),

    # === 第五单元 (27) ===
    # 阅读 11
    ("观", "guān"):  ("观看", "坐井观天"),
    ("呀", "ya"):    ("哎呀", "来呀"),
    ("答", "dá"):    ("回答", "答案"),
    ("话", "huà"):   ("说话", "童话"),
    ("抬", "tái"):   ("抬头", "抬起"),
    ("能", "néng"):  ("能够", "本能"),
    ("信", "xìn"):   ("相信", "写信"),
    # 阅读 12
    ("阵", "zhèn"):  ("阵雨", "一阵风"),
    ("做", "zuò"):   ("做事", "做饭"),
    ("冻", "dòng"):  ("冰冻", "冻住"),
    ("第", "dì"):    ("第一", "第几"),
    ("像", "xiàng"): ("好像", "头像"),
    ("冷", "lěng"):  ("寒冷", "冷水"),
    ("冰", "bīng"):  ("冰块", "结冰"),
    ("亮", "liàng"): ("明亮", "月亮"),
    # 阅读 13
    ("种", "zhòng"): ("种花", "种树"),
    ("棵", "kē"):    ("一棵树", "一棵草"),
    ("以", "yǐ"):    ("以后", "可以"),
    ("次", "cì"):    ("一次", "每次"),
    ("想", "xiǎng"): ("想法", "想念"),
    ("邻", "lín"):   ("邻居", "邻近"),
    ("居", "jū"):    ("邻居", "居住"),
    ("吧", "ba"):    ("好吧", "走吧"),
    ("奇", "qí"):    ("奇怪", "神奇"),
    ("怪", "guài"):  ("奇怪", "怪事"),
    # 语文园地五
    ("货", "huò"):   ("货车", "货物"),
    ("科", "kē"):    ("科学", "科技"),

    # === 第六单元 (36) ===
    # 阅读 14
    ("楼", "lóu"):   ("大楼", "高楼"),
    ("代", "dài"):   ("年代", "代表"),
    ("穿", "chuān"): ("穿衣", "穿过"),
    ("视", "shì"):   ("电视", "凝视"),
    ("利", "lì"):    ("胜利", "利用"),
    ("路", "lù"):    ("马路", "道路"),
    # 阅读 15
    ("同", "tóng"):  ("同学", "相同"),
    ("志", "zhì"):   ("同志", "志气"),
    ("军", "jūn"):   ("军人", "海军"),
    ("敌", "dí"):    ("敌人", "敌军"),
    ("常", "cháng"): ("经常", "平常"),
    ("非", "fēi"):   ("非常", "是非"),
    ("每", "měi"):   ("每天", "每次"),
    ("战", "zhàn"):  ("战士", "战斗"),
    ("士", "shì"):   ("战士", "护士"),
    ("戴", "dài"):   ("戴帽", "穿戴"),
    # 阅读 16
    ("难", "nán"):   ("难忘", "困难"),
    ("忘", "wàng"):  ("难忘", "忘记"),
    ("民", "mín"):   ("人民", "民族"),
    ("因", "yīn"):   ("因为", "原因"),
    ("理", "lǐ"):    ("道理", "理由"),
    ("串", "chuàn"): ("一串", "串门"),
    ("裤", "kù"):    ("裤子", "长裤"),
    ("令", "lìng"):  ("命令", "口令"),
    # 阅读 17
    ("反", "fǎn"):   ("反对", "正反"),
    ("村", "cūn"):   ("村子", "农村"),
    ("由", "yóu"):   ("由于", "自由"),
    ("于", "yú"):    ("于是", "由于"),
    ("员", "yuán"):  ("队员", "成员"),
    ("被", "bèi"):   ("被子", "棉被"),
    ("声", "shēng"): ("声音", "大声"),
    ("岁", "suì"):   ("岁月", "几岁"),
    ("消", "xiāo"):  ("消息", "消失"),
    ("息", "xī"):    ("消息", "休息"),
    # 语文园地六
    ("抄", "chāo"):  ("抄写", "摘抄"),
    ("炒", "chǎo"):  ("炒菜", "炒饭"),

    # === 第七单元 (29) ===
    # 阅读 18
    ("绝", "jué"):   ("绝句", "绝对"),
    ("灭", "miè"):   ("灭火", "消灭"),
    ("舟", "zhōu"):  ("小舟", "龙舟"),
    ("独", "dú"):    ("独自", "单独"),
    ("阴", "yīn"):   ("阴天", "树阴"),
    ("似", "sì"):    ("似乎", "相似"),
    ("野", "yě"):    ("田野", "野外"),
    ("低", "dī"):    ("低头", "高低"),
    # 阅读 19
    ("论", "lùn"):   ("无论", "讨论"),
    ("船", "chuán"): ("小船", "轮船"),
    ("猫", "māo"):   ("小猫", "熊猫"),
    ("切", "qiè"):   ("一切", "亲切"),
    ("该", "gāi"):   ("应该", "本该"),
    ("散", "sàn"):   ("散步", "分散"),
    ("步", "bù"):    ("散步", "脚步"),
    ("失", "shī"):   ("消失", "失去"),
    # 阅读 20
    ("要", "yào"):   ("重要", "需要"),
    ("伙", "huǒ"):   ("伙伴", "大伙"),
    ("伴", "bàn"):   ("伙伴", "陪伴"),
    ("歌", "gē"):    ("唱歌", "歌曲"),
    ("得", "de"):    ("跑得快", "写得好"),
    ("闭", "bì"):    ("闭眼", "关闭"),
    ("忙", "máng"):  ("连忙", "帮忙"),
    ("谁", "shuí"):  ("是谁", "谁家"),
    ("汽", "qì"):    ("汽车", "水汽"),
    # 语文园地七
    ("饥", "jī"):    ("饥饿", "饥寒"),
    ("饿", "è"):     ("饥饿", "饿了"),
    ("宁", "níng"):  ("安宁", "宁静"),
    ("库", "kù"):    ("水库", "车库"),

    # === 第八单元 (25) ===
    # 阅读 21
    ("拿", "ná"):    ("拿着", "拿来"),
    ("仔", "zǐ"):    ("仔细", "很仔细"),
    ("极", "jí"):    ("北极", "极好"),
    ("送", "sòng"):  ("送给", "送别"),
    ("椅", "yǐ"):    ("椅子", "木椅"),
    ("怎", "zěn"):   ("怎么", "怎样"),
    ("拉", "lā"):    ("拉手", "拉开"),
    ("收", "shōu"):  ("丰收", "收到"),
    ("接", "jiē"):   ("接受", "接着"),
    # 阅读 22
    ("纸", "zhǐ"):   ("纸船", "白纸"),
    ("抓", "zhuā"):  ("抓住", "抓紧"),
    ("线", "xiàn"):  ("毛线", "直线"),
    ("吵", "chǎo"):  ("吵架", "争吵"),
    ("但", "dàn"):   ("但是", "不但"),
    ("受", "shòu"):  ("接受", "感受"),
    ("句", "jù"):    ("句子", "造句"),
    ("哭", "kū"):    ("哭泣", "大哭"),
    # 阅读 23
    ("游", "yóu"):   ("游戏", "游泳"),
    ("戏", "xì"):    ("游戏", "看戏"),
    ("爱", "ài"):    ("可爱", "热爱"),
    ("呢", "ne"):    ("你呢", "在哪呢"),
    ("跳", "tiào"):  ("跳高", "跳远"),
    ("咱", "zán"):   ("咱们", "咱俩"),
    # 语文园地八
    ("狼", "láng"):  ("大灰狼", "野狼"),
    ("蛇", "shé"):   ("小蛇", "毒蛇"),
}


def parse_pdf(pdf_path):
    doc = fitz.open(pdf_path)
    page = doc[0]
    d = page.get_text("dict")
    labels, pinyins, chars = [], [], []
    for b in d["blocks"]:
        if b["type"] == 0:
            for line in b["lines"]:
                for s in line["spans"]:
                    t = s["text"].strip()
                    if not t:
                        continue
                    x0, y0, x1, y1 = s["bbox"]
                    if y0 < 45:
                        continue
                    col = 0 if x0 < 420 else 1
                    xc = (x0 + x1) / 2
                    yc = (y0 + y1) / 2
                    sz = round(s["size"], 1)
                    if sz >= 15:
                        chars.append((col, yc, xc, t))
                    elif (col == 0 and x0 < 75) or (col == 1 and x0 < 480):
                        labels.append((col, yc, x0, t))
                    else:
                        pinyins.append((col, yc, xc, t))

    chars.sort(key=lambda r: (r[0], r[1], r[2]))
    char_rows = []
    for c in chars:
        if char_rows and char_rows[-1][0][0] == c[0] and abs(char_rows[-1][0][1] - c[1]) < 10:
            char_rows[-1].append(c)
        else:
            char_rows.append([c])

    units = []
    cur_unit = []
    for row in char_rows:
        row.sort(key=lambda c: c[2])
        col = row[0][0]
        row_y = row[0][1]
        row_labels = sorted(
            [l for l in labels if l[0] == col and abs(l[1] - row_y) < 10],
            key=lambda l: l[2],
        )
        label = " ".join(l[3] for l in row_labels)
        pairs = []
        for _, cy, cx, ch in row:
            cands = [p for p in pinyins if p[0] == col and abs(p[2] - cx) < 14 and 0 < (cy - p[1]) < 18]
            assert len(cands) == 1, f"Pinyin mismatch for {ch}: {cands}"
            pairs.append((ch, cands[0][3]))
        cur_unit.append((label, pairs))
        if label.startswith("语文园地"):
            units.append(cur_unit)
            cur_unit = []

    assert not cur_unit
    assert len(units) == 8
    return units


def lua_str(s):
    return '"' + s.replace("\\", "\\\\").replace('"', '\\"') + '"'


def make_cloze(word, ch):
    assert ch in word, f"{ch} not in {word}"
    cloze = word.replace(ch, "□")
    assert ch not in cloze
    return cloze


def main():
    units = parse_pdf(PDF_PATH)
    used_keys = set()
    seen_ids = set()
    total_count = 0
    lua_units = []

    for u_idx, lessons in enumerate(units, 1):
        entries = []
        for lesson_label, pairs in lessons:
            for ch, py in pairs:
                key = (ch, py)
                assert key in WORDS, f"Missing words for {key} in Unit {u_idx} {lesson_label}"
                w1, w2 = WORDS[key]
                assert ch in w1 and ch in w2, f"Word missing char {ch}: {w1}, {w2}"
                assert w1 != w2, f"Duplicate words for {ch}: {w1}"
                for w in (w1, w2):
                    assert 2 <= len(w) <= 4, f"Bad word length for {ch}: {w}"
                    assert all("\u4e00" <= c <= "\u9fff" for c in w), f"Non-CJK char in {w}"
                c1, c2 = make_cloze(w1, ch), make_cloze(w2, ch)
                used_keys.add(key)

                entry_id = f"x_{ch}"
                assert entry_id not in seen_ids, f"Duplicate ID {entry_id}"
                seen_ids.add(entry_id)
                total_count += 1

                entries.append({
                    "id": entry_id,
                    "char": ch,
                    "pinyin": py,
                    "words": (w1, w2),
                    "cloze": (c1, c2),
                    "lesson": lesson_label,
                    "unit": u_idx,
                })
        lua_units.append((u_idx, UNIT_TITLES[u_idx - 1], entries))

    assert total_count == 250, f"Expected 250 chars, got {total_count}"
    unused = set(WORDS.keys()) - used_keys
    assert not unused, f"Unused entries in WORDS: {unused}"

    lines = [
        "-- Auto-generated from 写字表-250字带拼音-A4横向单页.pdf",
        "-- 二年级写字表：共 8 个单元，250 个会写字（带标准拼音与挖空组词）",
        "local XieziData = {",
        '    version = "2026.1",',
        '    mode = "xiezi",',
        "    total_count = 250,",
        "    units = {",
    ]
    for u_idx, u_title, entries in lua_units:
        lines.append("        {")
        lines.append(f"            id = {u_idx},")
        lines.append(f"            title = {lua_str(u_title)},")
        lines.append(f"            count = {len(entries)},")
        lines.append("            items = {")
        for e in entries:
            lines.append(
                f"                {{ id = {lua_str(e['id'])}, char = {lua_str(e['char'])}, "
                f"pinyin = {lua_str(e['pinyin'])}, "
                f"words = {{ {lua_str(e['words'][0])}, {lua_str(e['words'][1])} }}, "
                f"cloze = {{ {lua_str(e['cloze'][0])}, {lua_str(e['cloze'][1])} }}, "
                f"lesson = {lua_str(e['lesson'])}, unit = {e['unit']} }},"
            )
        lines.append("            },")
        lines.append("        },")
    lines.append("    },")
    lines.append("}")
    lines.append("")
    lines.append("function XieziData.getItems(unit_id)")
    lines.append("    local out = {}")
    lines.append("    for _, unit in ipairs(XieziData.units) do")
    lines.append("        if not unit_id or unit.id == unit_id then")
    lines.append("            for _, item in ipairs(unit.items) do")
    lines.append("                out[#out + 1] = item")
    lines.append("            end")
    lines.append("        end")
    lines.append("    end")
    lines.append("    return out")
    lines.append("end")
    lines.append("")
    lines.append("function XieziData.getUnit(unit_id)")
    lines.append("    return XieziData.units[unit_id]")
    lines.append("end")
    lines.append("")
    lines.append("return XieziData")
    lines.append("")

    with open(OUT_LUA, "w", encoding="utf-8", newline="\n") as f:
        f.write("\n".join(lines))

    print(f"SUCCESS: Wrote {OUT_LUA}")
    print(f"Verified {len(lua_units)} units, {total_count} unique characters with exact pinyin & cloze words.")
    for u_idx, u_title, entries in lua_units:
        print(f"  {u_title}: {len(entries)} 字")


if __name__ == "__main__":
    main()
