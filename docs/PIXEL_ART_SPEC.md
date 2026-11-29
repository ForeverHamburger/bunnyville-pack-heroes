# 《兔村卡包英雄》全游戏纯代码高精像素规范（v4.0 · 元气骑士前传级）

> **核心目标**：全游戏（首页兔村广场、3 章节探索战斗地图、6 位英雄、6 种怪物、独立巨型史莱姆王 Boss、3D 铝箔卡包、5 层全息卡、17 组战斗特效、全套 9-Slice UI 与图标）实现 **100% 纯代码生成（零 AI 生图）** 与 **1.0 px 统一屏幕像素密度**，达到《元气骑士前传》商业成品像素质感。

---

## 一、底层引擎架构（`tools/pixelkit/`）

全部美术资产由同一套纯 Python + Pillow 延迟着色像素引擎生成（零 numpy、零外部贴图、零 AI 生图）：

- **[`palette.py`](../tools/pixelkit/palette.py)**：全局唯一色板生成器 `ramp()` —— 暗部统一向冷蓝紫（255°）偏移并提纯，亮部向暖阳黄（55°）偏移，输出 6 阶色带 `[0 描边 / 1 深暗 / 2 暗面 / 3 主色 / 4 亮面 / 5 高光]`。
- **[`engine.py`](../tools/pixelkit/engine.py)**：2.5D 延迟着色 G-Buffer 引擎 —— 支持左上角 45° 统一主光、右下冷色轮廓反光、零件间实时投影（头压衣领、帽檐压脸、手臂压胸甲）、暖深梅紫彩色外描边（`#1c1220` 混色）、内部结构彩色描边、孤立噪点自动聚类清理（Cluster Cleanup），以及 10 种材质响应（`fur / skin / cloth / metal / jelly / gem / wood / leaf / stone / glow`）。
- **[`STYLE_BIBLE.md`](../tools/pixelkit/STYLE_BIBLE.md)**：全模块共享的像素密度、光照方向、描边分层、地面融合（接触影 + 草簇压脚）与审核闭环规范。

---

## 二、全游戏 1.0 px 统一分辨率资产表

| 模块 | 生成脚本 | 目标资产路径 | 原生逻辑尺寸 | 屏幕倍率 | 关键特性 |
|---|---|---|---|---|---|
| **6 位英雄** | `tools/pixelkit/heroes.py` | `assets/sprites/heroes_anim.png` / `heroes_atlas.png` | `128×128` × 6 帧 (`768×768`) | **1:1 (1.0 px)** | 待机/眨眼/3 帧奔跑/元素挥砍残影，脚底基线 `y=118` |
| **6 种怪物** | `tools/pixelkit/monsters.py` | `assets/sprites/enemies_anim.png` / `enemies_atlas.png` | `128×128` × 4 帧 (`768×512`) | **1:1 (1.0 px)** | 史莱姆/蘑菇/蝙蝠/石魔/橡果骑士/吐舌宝箱怪，脚底基线 `y=118` |
| **独立 Boss** | `tools/pixelkit/monsters.py` | `assets/sprites/boss_slime_king.png` | `160×160` × 4 帧 (`640×160`) | **1:1 (1.0 px)** | 独立雕刻五尖宝石绒布王冠史莱姆王，严禁拉伸小怪，基线 `y=150` |
| **3 章节世界 & 首页箱庭** | `tools/pixelkit/environment.py` | `assets/env/tiles_0..2.png`, `props_0..2.png`, `map_0..2.json`, `home_diorama.png` | `32×32` 瓦片 + 独立地物 + `540×480` 首页村庄 | **1:1 (1.0 px)** | 无描边低对比无缝地面 + Wang 弯道自动拼接 + 接地接触影 + 草簇压脚 + Godot `y_sort_enabled` 遮挡 |
| **3D 铝箔卡包** | `tools/pixelkit/packs.py` | `assets/sprites/packs_atlas.png` | `220×336` × 3 包 (`660×336`) | **1:1 (1.0 px)** | 锯齿金属封口、斜向铝箔高光带、浮雕徽章，精准对齐 `TEAR_SEAM_Y` |
| **17 组战斗特效 & 武器** | `tools/pixelkit/vfx.py` | `assets/vfx_baked/*.png`, `vfx_atlas.png`, `weapons_atlas.png` | 原生 1× (`scale_mul = 1.0`) | **1:1 (1.0 px)** | 硬边 4 阶元素色带、严格 3 阶像素透明 `{0, 110, 255}`、≤48 色/表 |
| **商业 9-Slice UI & 图标** | `tools/pixelkit/ui_kit.py` | `assets/ui/v4/*.png`, `ui_kit.json`, `icons.png`, `icons.json` | 1× 原生 9-Slice + `24×24`/`16×16` 图标 | **1:1 (1.0 px)** | 深木金铆钉 HUD、羊皮纸面板、凹陷槽、4 稀有度卡框、立体按压像素按钮 |
| **像素中文字体** | `tools/subset_pixel_font.py` | `assets/fonts/pixel_zh.otf` | Fusion Pixel 12px 子集 | 整数像素清晰 | 自动扫描全仓库 `.gd/.tscn/.json` 字符串，零缺字豆腐块 |

---

## 三、自动化验收门禁

1. **像素规范自动检查**：`python3 tools/lint_pixel_spec.py`（检查 5 张原生精灵表尺寸 + 17 张特效表 `scale_mul == 1.0` & 透明度严格属于 `{0, 110, 255}`）。
2. **中文字库全覆盖检查**：`python3 tools/subset_pixel_font.py`（`missing: []`）。
3. **Godot 4.3 WebGL 实机 QA**：无头导出 `build/web/index.html`（`index.pck ≈ 1.1 MB`）+ Playwright 无头 Chromium 全页面实机截屏与 `Errors: []` 验证。
