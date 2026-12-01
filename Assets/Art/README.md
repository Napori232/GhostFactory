# 美术素材目录（Assets/Art）

本目录是《鬼工厂》的**零代码美术接入区**：按命名把 3D 模型、2.5D 立绘、UI 图标或音效放进对应子目录，游戏会在运行时自动替换程序化占位，**无需修改任何脚本**。

- 详细建模规范、尺度标准、节点命名、色板与预览验收流程：请阅读 **[ART_GUIDE.md](ART_GUIDE.md)**。
- 微调缩放/偏移/旋转清单：`Data/art.json`。
- 大文件（`.glb` / `.png` / `.psd` / `.aseprite` / `.wav` 等）已由根目录 `.gitattributes` 接入 Git LFS。

## 目录速览

| 目录 | 放什么 | 示例 |
|---|---|---|
| `models/ghosts/` | 鬼的 3D 模型（`.glb` / `.gltf` / `.tscn`） | `waver.glb`, `hammer.glb`, `anchor.glb` |
| `models/mechanisms/` | 鬼能机关 3D 模型 | `pusher.glb`, `crank.glb`, `lifter.glb`, `tuner.glb` |
| `models/belts/` | 传送带 / 升降梯 3D 模型 | `belt.glb`, `express.glb`, `elevator.glb` |
| `models/swappers/` | 搬运手 / 装卸臂 3D 模型 | `hand.glb`, `arm.glb` |
| `models/crystals/` | 鬼晶 3D 模型 | `crystal.glb`, `cell.glb` |
| `models/decks/` | 立体龙门机架 3D 模型（1.0 × 1.65 × 1.0 m） | `gantry.glb` |
| `models/enemies/` | 四类魅 3D 模型 | `normal.glb`, `fast.glb`, `armored.glb`, `boss.glb` |
| `models/environment/` | 场地地砖、中央祭坛、外围灯柱 | `floor_tile.glb`, `altar.glb`, `pylon.glb` |
| `models/avatar/` | 平视全景里的主角幽灵模型 | `player_ghost.glb` |
| `sprites/<类别>/` | 2.5D 纸片立绘（`.png` / `.webp`），无 3D 模型时自动生效 | `sprites/ghosts/waver.png` |
| `textures/` | PBR 贴图与地面纹理 | `floor_albedo.png`, `metal_roughness.png` |
| `ui/icons/` | 底部蓝图卡片图标（建议 128×128 透明 PNG） | `waver.png`, `gantry.png`, `lifter.png` |
| `ui/backdrop/` | 主界面背景图（`title_bg.png`） | `title_bg.png` |
| `audio/` | 音效替换（`.wav` / `.ogg`，缺省用程序化合成） | `pulse.wav`, `stand.wav`, `clear.wav` |
