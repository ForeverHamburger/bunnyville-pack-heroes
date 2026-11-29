# 兔村卡包英雄 (Bunnyville Pack Heroes)

致敬 **《赛菲莉娅》(Sephiria / TEAM HORAY)** 小清新童话像素风 + **`holo.yashb.xyz`** 全息铝箔撕卡包交互的 **Godot 4.3+** 竖屏像素增量小游戏。

## 在线试玩（Godot 4.3 原生 WebGL 导出）
- **GitHub Pages**：https://foreverhamburger.github.io/bunnyville-pack-heroes/

## 本地运行（Godot 4.3+）
```bash
git clone https://github.com/ForeverHamburger/bunnyville-pack-heroes.git
```
使用 **Godot 4.3+** 打开 `project.godot`，直接按 **`F5`** 即可运行（零外部音频依赖，内含程序化合成音效与像素中文字体）。

## 已完成模块
- **第 1 步**：`270×480` 竖屏真像素工程配置（`project.godot`）、`DESIGN.md`、赛菲莉娅森系透明图集（`assets/sprites/`）。
- **第 2 步**：20 秒阳光草地爽刷原型（`BattleArena.gd`、`Enemy.gd`、`LootOrb.gd`、`hit_flash.gdshader`、程序化合成 `AudioManager.gd`）。
- **第 3 步**：仿 `holo.yashb.xyz` 3D 铝箔撕包与全息闪卡系统（`PackOpener.gd`、`foil_pack.gdshader`、`holo_card.gdshader`、`GameState.gd`）。
