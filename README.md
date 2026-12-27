# Kindle 二年级生字（识字 + 写字）

> 一款专为小学二年级小朋友打造的 **Kindle（KOReader）离线识字与写字练习应用**。  
> 无需联网，支持 **Kindle 主页独立图标一键直达**。按记忆曲线复习生字，还能帮小猫钓鱼、喂小猫。

![License: MIT](https://img.shields.io/badge/License-MIT-blue.svg)
![Platform: KOReader](https://img.shields.io/badge/Platform-KOReader%20%2F%20Kindle-black.svg)
![Language: Lua](https://img.shields.io/badge/Language-Lua%20(LuaJIT)-2C2D72.svg)

---

## 界面预览

![首页、识字、写字与我的小猫（模拟预览）](docs/images/preview_screens.png)

<details>
<summary>查看 Kindle 书架独立入口封面图标</summary>

<p align="center">
  <img src="launcher/ShengZi.sh.sdr/icon.png" alt="Kindle 主页封面图标" width="240" />
</p>

</details>

---

## 核心功能

### 1. 一级分流首页（识字 / 写字双模式独立）
- 打开应用即见 **「识字练习」** 与 **「写字练习」** 两个大卡片，实时展示各自已学字数、今日待复习数和已掌握数。
- 识字与写字使用**完全独立的两套进度文件与艾宾浩斯记忆曲线**，互不干扰。

### 2. 识字练习（460 生字 + 可选 22 多音字，先无拼音自读 → 查看正确拼音核对）
- 覆盖小学二年级上册 **8 个单元（阅读 1～23、识字 1～4、语文园地一～八）** 全部 **460 个识字表生字**，设置中还可一键开启包含 **22 个已学多音字**（共 482 项），全部标注课文语境下的准确带调拼音。
- **两步自测核对流**：
  1. **出题面（无拼音）**：左侧大号**田字格**展示单个大字，右侧配 **2 个二年级常用组词（无拼音）**，小朋友先自己读，底部点击 **`查看答案`**。
  2. **核对面（显拼音）**：田字格上方立刻显现 **超大标准带调拼音**，核对读音后选择 **`✓ 认识`** / **`✕ 不认识`**（带 300ms 防误触保护；右上角支持**撤销上一字**）。

### 3. 写字练习（250 会写字，纸笔配合 + 翻面核对）
- 覆盖 8 个单元共 **250 个写字表会写字**，每个字配有原表标准带调拼音与 **2 个消除同音字歧义的挖空词语**（如 `zuò` 对应 `□业 / 工□`）。
- **两步纸笔核对流**：
  1. **出题面**：显示拼音、空田字格与挖空词，小朋友在真实纸质田字格本上书写。
  2. **核对面**：点击 **`查看答案`** 翻面显现超大标准字形与完整词语，对照笔画后点 **`✓ 写对了`** / **`✕ 没写对`**（带 300ms 防误触保护）。

### 4. 艾宾浩斯记忆曲线强化
- **当堂巩固**：点 `✕` 后，该字会在隔 3～4 个字后自动弹出「再认一次 / 再写一次」（单字当轮最多重练 2 次，防止死循环）。
- **跨天记忆曲线**：复习间隔按 **1 天 → 2 天 → 4 天 → 7 天 → 15 天 → 30 天 → 60 天** 逐步拉长（按 20h / 44h 等日友好阈值计算，确保每天傍晚练习准时到期）。
- **灵活复习入口**：支持 **今日强化复习**、**错字强化本**、**按第 1～8 单元练习**、**全部单元综合练习**；**长按任意单元**可单练该单元错字、查看字表记忆状态、重练全单元或单独重置该单元进度。

### 5. 小猫钓鱼和「我的小猫」
- 识字和写字时，小猫从左边出发，鱼固定在右边。**每答对一个字，小猫往前走一步**。查看答案、答错或插入重练题时，位置保持不变。
- 本轮每个字都答对过一次，就能钓到一条鱼。重练答对也算。撤销会退回对应的步数，撤销最后一步也会收回这条鱼。

从首页进入 **「我的小猫」**，可以查看两条状态栏，也可以直接点小猫。小猫只在互动时短暂做动作，平时静止，减少墨水屏刷新。

![和小猫击掌、玩毛球、喂小鱼（模拟预览）](docs/images/preview_cat.png)

| 试着点这里 | 小猫的反应 |
| --- | --- |
| 头顶、左耳或右耳 | 点头撒娇，或朝碰到的那一侧探头听 |
| 脸颊、鼻子、下巴 | 眨眼、打喷嚏，或眯起眼睛打盹 |
| 铃铛、肚皮、尾巴 | 摇铃铛、举起两只爪子，或翘尾巴 |
| 左爪或右爪 | 抬起对应的爪子击掌，可以再碰一次小肉垫 |
| 「玩毛球」 | 左右拍球，趁毛球还在画面上点它，可以继续来回玩 |
| 小碗或「喂小鱼」 | 吃一条鱼，吃完舔舔嘴 |

- **饥饿度**越高越饿。首次送一条鱼，识字和写字共用一个鱼篓。喂饱后饥饿度归零，3 小时后达到 50%，可以再喂。6 小时后达到 100%。还不饿时点碗不会消耗小鱼。
- **心情**初始为 60%，每小时下降 5 个百分点。摸摸小猫增加 4 点，玩毛球增加 10 点，成功喂食增加 12 点，最高为 100%。没有鱼也能陪小猫玩。

### 6. 墨水屏与操作细节
- **大行距选单元**：单元列表每页 6 行、24pt 大字，大幅拓宽点击热区，适合小朋友手指点按。
- **防误触退出确认**：一级分流页点击右上角 `×` 退出前弹出二次确认框，避免误退回系统。
- **随时调背光**：首页设置菜单与练习页右上角菜单均内置**背光亮度调节**，直接唤起设备原生背光滑块。
- **离线防丢进度**：采用临时文件 + `fsync` + 原子替换写入 `koreader/settings/`，自动维护 `.bak` 备份，升级插件不丢进度。
- **支持自由更换楷体**：默认使用 KOReader 内置思源黑体 SC；可将楷体字体放入 `koreader/fonts/` 后在设置中切换，更贴合小学书写规范。

---

## 安装指南

> 前置要求：设备已安装 **KOReader**（已实测于越狱 Kindle Paperwhite 3 + KOReader `v2026.07.1`，插件本身也兼容其他运行 KOReader 的墨水屏设备）。

### 第一步：安装插件本体（所有 KOReader 设备通用）
1. 用数据线将 Kindle / 电纸书连接电脑。
2. 将本仓库中的整个 **`shizi.koplugin/`** 文件夹复制到设备目录：
   ```text
   <Kindle根目录>/koreader/plugins/shizi.koplugin/
   ```
3. 安全弹出设备，启动（或重启）KOReader。
4. 点击顶部菜单 → 工具图标（扳手）→ **更多工具** → **二年级生字** 即可开始使用。

### 第二步（推荐）：添加 Kindle 主页独立图标一键直启
如果您的 Kindle 使用 **Scriptlet / KMC (`kpm`)** 方式在书架直接点图标启动 KOReader（即 `documents/` 下已有 `KOReader.sh`）：
1. 将本仓库 `launcher/` 下的文件复制到 Kindle 根目录的 `documents/`：
   ```text
   <Kindle根目录>/documents/ShengZi.sh
   <Kindle根目录>/documents/ShengZi.sh.sdr/icon.png
   ```
   > **提示**：如果您的 KOReader 不是通过 `/var/local/kmc/bin/kpm launch koreader --asap` 启动，请打开 `launcher/ShengZi.sh`，将最后一行替换为您设备上 `KOReader.sh` 的启动命令即可。
2. 安全弹出 Kindle，等待几秒书架刷新后，即可在 Kindle 主页看到 **「二年级生字」** 专属封面图标。
3. **体验效果**：
   - 点击 **「二年级生字」** 封面 → 自动跳过 KOReader 文件管理器，**直接进入「识字练习 / 写字练习」首页**；
   - 点击首页右上角 `×` 并确认 → **直接退出回到 Kindle 原生主页**；
   - 在左上角设置菜单也可一键「切换到 KOReader 阅读器」；
   - 点击原有的 `KOReader` 图标仍然正常进入阅读器，两者共用同一份学习进度。

---

## 自定义字体（推荐练字搭配楷体）

为了在写字核对时呈现与小学课本一致的标准楷体笔画（如走之底、木字旁等）：
1. 准备任意简体楷体字体文件（如开源字体 [霞鹜文楷 LXGW WenKai](https://github.com/lxgw/LxgwWenKai) 或系统 `simkai.ttf`）。
2. 将 `.ttf` / `.otf` 字体文件复制到 `<Kindle根目录>/koreader/fonts/`。
3. 打开「二年级生字」→ 左上角菜单 `≡` → **切换显示字体** → 选中刚才放入的楷体即可。

---

## 目录结构

```text
.
├── shizi.koplugin/                 # KOReader 插件本体（复制到 koreader/plugins/）
│   ├── _meta.lua                   # 插件元信息
│   ├── main.lua                    # 主控制器（菜单、双模式流程、统计、设置、背光、独立启动）
│   ├── shizi_home.lua              # 首页（识字 / 写字 / 我的小猫）
│   ├── shizi_card.lua              # 识字全屏大字卡片界面
│   ├── xiezi_card.lua              # 写字纸笔翻面核对界面
│   ├── shizi_chase.lua             # 两种练习共用的小猫钓鱼进度条
│   ├── shizi_cat.lua               # 鱼篓、喂食、饥饿度与心情
│   ├── shizi_cat_portrait.lua      # 小猫动作、分层绘制和触摸区域
│   ├── shizi_cat_screen.lua        # 小猫互动页、状态栏与动作计时
│   ├── shizi_srs.lua               # 艾宾浩斯记忆曲线与练习队列引擎（纯 Lua，无 UI 依赖）
│   ├── shizi_storage.lua           # 原子写入 + .bak 备份持久化模块
│   ├── shizi_data.lua              # 识字表字库（8 单元 460 生字 + 22 多音字，含标准拼音与无拼音组词）
│   ├── xiezi_data.lua              # 写字表字库（8 单元 250 会写字，带拼音与挖空组词）
│   └── icons/                      # 墨水屏高对比度 SVG 图标、小猫表情和钓鱼插画
├── launcher/                       # Kindle 主页独立直启脚本与封面图标（复制到 documents/）
│   ├── ShengZi.sh
│   └── ShengZi.sh.sdr/icon.png
├── tools/                          # 字库生成、封面生成与离线单元测试工具
│   ├── build_data.py               # 从识字表 PDF 生成并校验 shizi_data.lua
│   ├── build_xiezi_data.py         # 从写字表 PDF 生成并校验 xiezi_data.lua
│   ├── build_launcher.py           # 重新生成 Kindle 封面图与 ShengZi.sh
│   ├── run_tests.py                # LuaJIT 2.1 测试运行入口
│   └── test_shizi.lua              # 离线单元测试与 KOReader Mock 冒烟测试
├── docs/images/                    # README 界面预览图
├── 识字表-460个生字-无拼音-A4横向单页.pdf
├── 写字表-250字带拼音-A4横向单页.pdf
├── LICENSE                         # MIT 开源协议
└── README.md
```

---

## 记忆曲线与数据存储说明

学习记录保存在 Kindle 的 `koreader/settings/` 目录下（插件目录之外，覆盖升级插件不会丢失数据）：
- 识字进度：`koreader/settings/shizi_progress.tsv`（自动备份 `.bak`）
- 写字进度：`koreader/settings/xiezi_progress.tsv`（自动备份 `.bak`）
- 鱼篓、上次喂食时间、心情和心情更新时间保存在 KOReader 的 `shizi_cat` 设置中，与两套学习进度分开保存。升级后保留原有小鱼和喂食记录。

| 记忆阶段 | 下次复习间隔 | 触发条件 |
| :---: | :---: | :--- |
| Stage 0 | 立即强化 | 标记为「不认识 / 没写对」（当次隔 3～4 字重出，且进入错字强化本） |
| Stage 1 | 1 天后（20h） | 当次出错后再次认出 / 写对 |
| Stage 2 | 2 天后（44h） | 新字首次即认出 / 写对，或 Stage 1 复习通过 |
| Stage 3 | 4 天后（92h） | 连续复习通过 |
| Stage 4 | 7 天后（164h） | 连续复习通过 |
| Stage 5 | 15 天后 | 达到「已掌握」门槛 |
| Stage 6 | 30 天后 | 长期巩固 |
| Stage 7 | 60 天后 | 稳定掌握 |

---

## 二次开发与离线测试

如果您想将字库替换成**一年级、二年级下册或其他年级的生字表**，只需按相同结构编辑 `shizi.koplugin/shizi_data.lua`、`xiezi_data.lua` 或修改 `tools/build_data.py`、`tools/build_xiezi_data.py` 重新生成即可。

### 运行离线单元测试（LuaJIT 2.1）
无需连接 Kindle，可在电脑本地验证字库完整性、艾宾浩斯算法、存储损坏恢复、钓鱼进度、小猫触摸区域、动作、饥饿度和心情变化。

```bash
pip install lupa
python tools/run_tests.py
```

测试输出示例：
```text
Engine: Lua 5.1 | LuaJIT 2.1.x
[PASS] 1. Metadata, 460+22 shizi dataset & 250 xiezi dataset verified
[PASS] 2. Ebbinghaus SRS, retry queue, undo & summary verified
[PASS] 3. Independent dual-mode storage & .bak recovery verified
[PASS] 4. Full dual-mode KOReader smoke test verified (7432 assertions passed!)
```

### 重新生成字库或封面启动脚本
```bash
pip install pymupdf pillow
python tools/build_data.py
python tools/build_xiezi_data.py
python tools/build_launcher.py
```

---

## 开源协议

本项目采用 [MIT License](LICENSE) 开源，欢迎家长和开发者自由使用、修改与适配更多年级的生字表！
