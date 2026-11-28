# 《星辉卡包英雄》(Pixel Pack Heroes) — Godot 4 设计文档 (DESIGN.md)

> **引擎与目标**：Godot 4.3+ (`GDScript` / `GL Compatibility`)，面向 PC / Steam / 安卓 / H5。  
> **视觉基准**：致敬《卡包英雄》（Booster Pack Heroes）——深曜石紫/石板灰暗底 + 鎏金 9-Slice (`NinePatchRect`) 像素边框 + `PointLight2D` 暖光火把 + `CanvasItem` Shader（全息斜向扫光、受击纯白剪影闪帧）。

---

## 1. 真像素画质铁律（已在 `project.godot` 锁定）

| 配置项 | 设定值 | 作用 |
| --- | --- | --- |
| 逻辑分辨率 | `270 × 480`（9:16 竖屏） | 复古大颗粒像素比例，桌面默认 2× 窗口 (`540 × 960`) |
| 缩放模式 | `viewport` + `keep` + `integer` | 整数倍锐利缩放，绝不出现像素大小不一 |
| 默认纹理过滤 | `Nearest` (`default_texture_filter = 0`) | 全项目精灵与 UI 零模糊 |
| 像素对齐 | `snap_2d_transforms_to_pixel = true` | 镜头震动/移动时避免亚像素抖动 |
| 触屏模拟 | `emulate_touch_from_mouse = true` | 鼠标与手机单指滑动一套输入代码通吃 |

---

## 2. 工程目录结构

```text
PixelPackGodot/
├── project.godot                   # 270x480 真像素与 Autoload 工程配置
├── DESIGN.md                       # 核心设计文档（本文）
├── autoload/                       # 全局单例（第 2 步起按需注册）
│   ├── GameState.gd                # 玩家存档、资源、英雄进度、全局属性聚合
│   ├── GameData.gd                 # 数据驱动配置加载器（JSON/Resource）
│   └── AudioManager.gd             # 集中式复古奇幻程序化/采样音效管理器
├── data/                           # 纯数据驱动配置（随时扩卡调数值）
│   ├── heroes.json                 # 6 名英雄（圣殿骑士/雷霆法师/霜语游侠/绯红术士/暗影刺客/星辉圣女）
│   ├── enemies.json                # 6 种怪物（史莱姆/骷髅/暗影蝠/紫晶傀儡/曜石暗骑/黄金宝箱怪）
│   ├── packs.json                  # 3 种卡包概率权重与售价配置
│   └── talents.json                # 19 个暗夜星盘节点坐标、前置依赖与成长公式
├── shaders/                        # Godot 4 CanvasItem Shader（HD-Pixel Juice）
│   ├── hit_flash.gdshader          # 怪物受击纯白剪影闪帧
│   ├── holo_card.gdshader          # 蓝/紫/金闪卡全息斜向扫光 + 彩虹流光
│   └── vignette_torch.gdshader     # 暗黑地牢边缘暗角与暖光氛围
├── scenes/
│   ├── Main.tscn                   # 顶层场景切换器与持久化顶/底 HUD
│   ├── battle/
│   │   ├── BattleArena.tscn        # 20 秒深渊爽刷竞技场（灰盒优先）
│   │   ├── Enemy.tscn              # 怪物通用节点（碰撞/白闪/弹性缩放）
│   │   └── LootOrb.tscn            # 金币与魔晶掉落（磁铁加速吸附）
│   ├── packs/
│   │   ├── PackShop.tscn           # 卡包商店 + 横划撕包舞台
│   │   └── CardReveal.tscn         # 翻卡 3D 伪透视翻转 + 光柱 + 全息 Shader
│   └── talents/
│       └── TalentTree.tscn         # 可拖拽 19 节点暗夜星盘
├── scripts/                        # 与 scenes/ 一一对应的 GDScript 脚本
└── assets/
    ├── sprites/                    # 已切分去底的透明 PNG 图集（packs/heroes/enemies）
    └── raw/                        # 3 张暗黑奇幻像素原画源图
```

---

## 3. 核心数据结构（GDScript 类型化规范）

### 3.1 存档结构 (`user://save_v1.json`)

```gdscript
# GameState 管理的持久化字典，每次结算/抽卡/点天赋后自动落盘
var save_data := {
	"version": 1,
	"gold": 50,
	"crystals": 4,
	"run_count": 0,
	"best_run_gold": 0,
	"total_kills": 0,
	"packs_opened": 0,
	"pity_legend": 0,
	"sound_enabled": true,
	"heroes": {
		"paladin": { "unlocked": true, "stars": 1, "copies": 0 }
		# 其余 5 名英雄默认 unlocked = false, stars = 0, copies = 0
	},
	"talents": {} # talent_id -> int level
}
```

### 3.2 战斗派生属性 (`ComputedStats`)

每次进局前由 `GameState.compute_stats()` 根据「已解锁英雄 + 星级 + 天赋树」统一算出，保证战斗场景零耦合：
- `run_duration`: `20.0 + time_1 * 3.0 + time_2 * 4.0`（20s → 最高 44s）
- `damage_mult`: `(1 + core * 0.18) * (1 + dmg_1 * 0.20) * (1 + (squad_count - 1) * squad_aura * 0.12)`
- `attack_speed_mult`: `1.0 + haste_1 * 0.14`（叠加连斩狂热最高 +60%）
- `crit_chance / crit_mult / crit_splash_ratio`: 暴击率 `10% → 50%`，暴击溅射最高 `140%`
- `magnet_radius / magnet_pull_speed`: 初始 `48px` → 最高 `108px`，终局最后 `1.2s` 触发**全屏星辉清场磁吸**
- `gold_mult / crystal_mult / mimic_chance / luck_boost / pack_discount`

---

## 4. 数值曲线与 30 秒核心循环

| 阶段 | 核心体验 | 关键数值 |
| --- | --- | --- |
| **① 20 秒深渊爽刷** | 单指拖拽星辉游标，自动连招轰碎敌潮，收割金币/魔晶/宝箱怪 | 开局 1★圣殿骑士单局收益 ~45~65 金币 + 4~7 魔晶，保证**第 1 局结束就能撕第 1 包 + 点亮星核** |
| **② 横划撕包升星** | 手指横划撕开卡包封口 → 爆光震屏 → 3 张闪卡逐张翻开升星 | 冒险者包 45G / 奥术包 120G / 星辉传说包 260G；升星需求 `2 / 4 / 7 / 12` 碎片；每升 1★ 伤害 `×1.52`、冷却 `×0.90` 并进化技能形态 |
| **③ 19 节点星盘** | 拖拽暗夜星空点亮四象限分支（时序/毁灭/贪婪/命运） | 升级消耗 `floor(base_cost * cost_mult ^ level)`，支持开局自动星陨、暴击星爆、宝箱怪 UP、出金率 UP |

---

## 5. 分步迭代路线图（严格单模块推进）

- **第 1 步（当前已完成）**：`DESIGN.md` + `project.godot` 真像素工程初始化 + 3 套透明像素图集就位 + Git 初始化。
- **第 2 步（待确认启动）**：**灰盒原型 — 20 秒深渊爽刷局**（色块/基础精灵 + 丝滑单指游标 + 自动攻击 + 碰撞击退 + 受击白闪 Shader + 弹性缩放 + 微震相机 + 磁铁吸金币 + 20 秒结算闭环 + `AudioManager` 合成音效）。
- **第 3 步**：**横划撕卡包交互 + 全息闪卡 Shader + 升星进化系统**（3 主题卡包、撕封口交互、纸屑粒子、`holo_card.gdshader` 斜向流光与光柱、6 英雄解锁与技能进化）。
- **第 4 步**：**可拖拽 19 节点暗夜星盘 + 自动本地存档**（四象限星座连线、视差星空、魔晶升级与全局数值闭环）。
- **第 5 步**：**像素美术替换与 HD-Pixel 光影打磨**（接入 `packs/heroes/enemies` 图集、`NinePatchRect` 鎏金像素框、`PointLight2D` 摇曳火把暖光、`GPUParticles2D` 粒子升级）。
