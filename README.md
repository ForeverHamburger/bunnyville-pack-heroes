# 暮光旅途 · 异世界像素冒险（Stage 1 Visual Slice）

基于 **Godot 4.3（GL Compatibility / WebGL 2）** 从零构建的 **3/4 斜俯视异世界奇幻像素动作冒险** 视觉样板。  
美术方向融合 **小红书「深空巨兽」（《生生不息：烟火》）低饱和细腻烟火像素体系** × **《风来之国（Eastward）》电影级冷暖光影**。

## 在线体验
- 线上地址：`https://foreverhamburger.github.io/bunnyville-pack-heroes/`

## 操作方式
- `WASD` / 方向键：8 方向自由探索（像素整数对齐）
- `J` / `空格`：三段连斩（第三击触发金色暴击与重顿帧）
- `K` / `Shift`：残影闪避冲刺（消耗体力）
- `E`：与小镇 NPC、暮光营火、古剑残碑交互
- 右上角齿轮图标：切换 **暮光蓝调 / 深夜星月 / 暖金黄昏** 昼夜光影、调节打击震屏强度、恢复生命或刷新林地魔物

## 核心规格与校验
- **逻辑视口**：`480 × 270`（`viewport` + `integer` 整数缩放，`NEAREST` 采样，零 Mixels）
- **美术红线**：严禁 `#000000` 纯黑轮廓、低频柔和地面、3–4 阶大团块树冠、真关键帧角色与小怪动画
- **自动化验证**：
  - `python3 tools/bake_env_assets.py && python3 tools/bake_char_assets.py`（烘焙全部 1:1 逻辑像素资产）
  - `python3 tools/subset_font.py`（按需子集化开源像素中文字库，零缺字）
  - `python3 tools/lint_visual_bible.py`（检查零 `#000000` 与零 `res://` 断链）
  - `godot4 --headless --path . -s res://tests/headless_ci_check.gd`（无头启动 + 顿帧 `Engine.time_scale == 1.0` 恢复断言）
  - `python3 tools/qa_webgl_visual_slice.py`（Playwright WebGL 实机截屏与零控制台报错验收）
