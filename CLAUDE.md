# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

~~**Priority**: When the existing code conflicts with the game design document（《洛之动脉_缤纷繁饰_260613.pdf》）, the design document takes precedence.~~

## Project Overview

**LuoPulse（洛之动脉）** — a Godot 4.8 rhythm game (Forward+ renderer), targeting **mobile (横屏, 16+)**. A non-commercial, Chinese Vocaloid fan-made 4K fixed-track falling-note rhythm game.

Two game lines:

- **Sympathy（共鸣主线）**: Fixed song list, chapter/level-gated. Story-driven progression. ~15-20 songs across 5 chapters.
- **Side Line（断章主线）**: Album-based, free selection. Unlocked when 共鸣 progress ≥ 60%. Supports custom song import.

Core experience: **Music + Atmosphere Evolution (color/saturation tied to progress) + Story Collection (diary fragments)**.

Theme: Telling stories of Chinese Vocaloid culture — producers and their creative backgrounds are equally important as the virtual singers themselves.

## Running / Testing

- **Editor**: Open `project.godot` in Godot 4.8. Main scene configured via `run/main_scene`.
- **Run**: F6 (main scene) or F5 (current scene) in Godot editor.
- **Godot MCP**: 通过 `addons/godot_ai/`（Godot AI 插件）接入；`project.godot` 的 `_mcp_game_helper` autoload (`addons/godot_ai/runtime/game_helper.gd`) 负责运行期桥接。
- **目录约定**: 场景与脚本统一放在 `Scene/` 下（原 `Script/` 目录已取消），每个场景一个同名文件夹，场景 `.tscn` 与脚本 `.gd` 及该场景专用辅助脚本放在一起。例如 `Scene/Core/Gameplay/`、`Scene/Ui/Menu/MainMenu/`；音符模板按类型分目录（`Scene/Core/NoteTemplate/Tap/Tap.tscn` + `Tap.gd`），共享基类 `NoteTemplate/NoteBase.gd` 放在父目录。无独立场景的脚本放相关类别目录（如 `Scene/GameManager/TimeManager.gd`、`Scene/GameManager/ApiKey.gd`）。移动文件后需同步更新脚本中的 `res://` 路径、`.tscn` 的 `ext_resource` 路径与 `export_presets.cfg` 的 `export_files`/`include_filter`。
- No CLI build/lint — all development inside Godot editor.

## Architecture

### Autoloads (Singletons)

| Autoload     | Script                                    | Purpose                                                                                                                        |
| ------------ | ----------------------------------------- | ------------------------------------------------------------------------------------------------------------------------------ |
| `Global`     | `Scene/GameManager/Global/Global.gd`      | Shared game state: user prefs, song lists, judging constants, game mode, combo/accuracy. Holds `NOTICE_BOX` for notifications. 通过 `Scene/GameManager/Global/Global.tscn` 挂载为 autoload。 |
| `_mcp_game_helper` | `addons/godot_ai/runtime/game_helper.gd` | Godot AI MCP runtime helper（`project.godot` 中的 autoload 名为 `_mcp_game_helper`；编辑器插件为 `res://addons/godot_ai/plugin.cfg`）。 |

> **SceneManager 不是 autoload**: `Scene/GameManager/SceneManager/SceneManager.gd` / `SceneManager.tscn` 是 **main_scene**(`run/main_scene`, 按 UID 引用)。它管理场景转场(淡入淡出 0.25s),所有 UI 场景作为其子节点存在,通过 `$"..".start_scene_by_path(path)` / `$"..".back_to_previous_scene()` 切换(不再调用 `SceneManager.change_scene`)。启动时自动 `start_scene_by_path("res://Scene/Ui/Launch/Launch.tscn")`。

### Scene Flow

```
Launch ──→ MainMenu ──→ Sympathy (song select) ──→ Gameplay ──→ FinishMenu
				├──→ Album (断章, 当前代码命名, UI 显示「断章」)
				├──→ Notebook (资料卡 + 故事碎片)
				└──→ SettingsMenu (设置)
					  └──→ AboutMenu (关于;入口按钮「! 关于」已在 SettingsMenu 场景中, 尚未接线)
```

> **Current code**: MainMenu 四个按钮路由已正确 —— 共鸣→`Sympathy.tscn`、断章→`Album.tscn`、笔记→`Notebook.tscn`、设置→`SettingsMenu.tscn`。`AboutMenu.tscn` 场景存在,`! 关于` 按钮已放在 SettingsMenu 场景中,但尚未连接 `pressed` 信号(AboutMenu 脚本已实现返回/感谢逻辑)。Credits/感谢名单场景 `ThanksMenu.tscn` 尚不存在。
>
> **主页卡片 (不切场景)**: 点 MainMenu 左上角的头像 → 在**同一个 MainMenu 场景**里弹出用户主页卡片 (`MainMenu.tscn` 的 `ProfilePanel`), 显示头像 / 昵称 / 共鸣值 / 水晶 / 已解锁歌曲 / 已解锁故事碎片。卡片上的「编辑」切到编辑态 (改昵称 + 从头像表里选一个), 编辑态左上角的 `<` 回信息态, 点卡片外的遮罩关闭。整个流程一次都不经过 `SceneManager`。改昵称原先在设置页 (那是 `Global.SETTINGS` 里动态生成的一个 LineEdit), 现已迁到这里 —— 编辑态有「确定」按钮, 校验通过才写盘, `<` 等于取消 (见 `MainMenu.gd` 的 `_setup_profile_card` 一节)。

### Data Storage

Currently implemented via `OS.get_user_data_dir()`.

```
OS.get_user_data_dir()/
	├── CustomizedPlaylist/
	│   ├── xxx.lpz
	│   ├── yyy.lpz
	│   └── zzz.lpz
	├── user.json        # User data
	└── config.json      # Game config
```

**user.json** (auto-created with defaults if missing):

```json
{
	"username": "小白",
	"is_first_open": true,
	"crystal": 100,                  // crystal currency
	"unlocked_song_ids": [ "心印" ],  // 已解锁的共鸣曲目 (存稳定 song_id 集合, 不存数量/下标)
	"unlocked_fragment_ids": [ "prologue" ], // 已解锁的故事碎片 (存稳定 fragment id 集合)
	"avatar_index": 0,               // 选用的头像序号 (Global.AVATAR_PATHS 的下标)
	"max_accuracy": {}               // 每首歌的历史最高准度 (键: song_id, 值: 0 ~ 1)
}
```

> 读盘在 `Launch._load_user_data()`, 用的是"默认值字典 + 逐键合并"—— 老存档里缺的键会自动落回默认值, 所以新增字段不需要迁移脚本。写盘在 `Global.save_user_data()`。
>
> **解锁 / 身份记录的设计 (重要)**: 持久化状态里**只存稳定 ID 的集合**, 顺序与位置只用于展示 / 发放顺序, 两者严格分开 —— 以后在任意位置插入或删除歌曲 / 资料卡 / 故事碎片, 已有解锁记录都不会错位。
> - **song_id** (`Global.get_song_id_from_general`): `chart.lp` 的 `General.ID` (推荐, 显式指定的不可变 ID) → 没有时退回 `General.Title` (旧曲包兼容) → 再退回曲包文件名去掉 `<序号>-` 前缀。`Launch._record_sympath_song_ids()` 扫描后填进 `Global.sympath_song_id_list` (与路径列表一一对应)。主线顺序仍按文件名序号前缀排序, 但它**不再参与身份判定**; 解锁 = 把当前曲目的 song_id 写入 `unlocked_song_ids` (`Global.unlock_sympath_song`), 顺序解锁规则由 `Global.can_unlock_sympath_song` 检查"前面全部已解锁"。
> - **fragment id** (`fragments.json` 数组里的 `id` 字段): 数组顺序 = 解锁顺序 = 笔记页侧栏顺序; 增删碎片只改数组并给新碎片一个全新的 id, 已有 id 永不改变。
> - **资料卡**: 不单独记录解锁状态 —— 资料卡跟随所属歌曲, 歌曲解锁即可读; 映射表 `cards.json` 按 song_id 指向资料卡文件, 不再用数字序号。
> - **老存档迁移**: `Launch._load_user_data()` 先 `Global.prepare_user_data_migration()` 暂存旧字段 (`main_line_unlocked` 数量 / `story_fragments_unlocked` 数字编号 / 按曲名记录的 `max_accuracy`), 等 `load_sympathy_song()` 扫描出 song_id 后调用 `Global.finalize_user_data_migration()` 换算成 ID 并写盘; 新存档在这里赠送第一首歌与第一块碎片 (`prologue`) 的初始解锁。若还没有任何曲包则不迁移也不写盘, 留到下次启动。

**config.json** (auto-created with defaults if missing):

```json
{
	"version": "0.0.0.1",
	"volume_song": 90,
	"volume_note": 70,
	"volume_ui": 60,
	"volume_bg": 60,
	"offset": 0,          // milliseconds, chart offset
	"speed": 10,          // note_flow_speed, 滑块范围 -20 ~ 20 (映射实际下落速度约 1 ~ 20)
	"if_play_start_animation": true
}
```

### Judging System

Per design doc — **4 timing windows** based on ms offset from ideal hit time:

| Range  | Judgment            | Single Accuracy (a) | Display Color |
| ------ | ------------------- | ------------------- | ------------- |
| ±60ms  | **Harmonious（和一）**  | 1.0                 | —             |
| ±120ms | **Sympathetic（共鸣）** | 0.7                 | —             |
| ±180ms | **Aware（觉醒）**       | 0.5                 | —             |
| ±240ms | **Lost（丢失）**        | 0.0                 | —             |

> **Code status**: `Global.gd` 已实现 4 档边界, 且判定窗口是**运行时可变的** —— 六个值有 `JUDGE_WINDOW_NORMAL` / `JUDGE_WINDOW_HEART` 两组预设, 由 `apply_judge_window()` 整组切换;当前生效值在 `start_judge_time` / `end_judge_time` / `harmonious_time` / `sympathetic_time` / `aware_time` / `lost_time`,与上表一致。
>
> **heart 谱面特效期间窗口整体收紧**: Harmonious ±40、Sympathetic ±80、Aware ±120、Lost ±180(`start_judge_time` / `end_judge_time` = ∓180), 特效结束自动恢复。见下方 Chart Effects。

**Accuracy formula** (代码实现, `NoteBase._update_accuracy`):

```gdscript
# 游戏开始时 (Global.gd)
Global.accuracy     = 0.0
Global.total_judged = 0

# 每次判定后 (NoteBase._update_accuracy)
Global.total_judged += 1
var n: int = Global.total_judged
Global.accuracy = (Global.accuracy * float(n - 1) + a) / float(n)   # 等价于纯平均 (a₁+…+a_N)/N
```

> 即所有已判定音符准度的算术平均 (lost 记 `a=0` 自然拉低)。全 Perfect → 1.0。注:设计文档公式 (初始 acc=1.0, `(acc*n+a)/(n+1)`) 会使满分永远不可达 (恒为 N/(N+1)), 已弃用, 以代码为准。

**Visual feedback**: 早击/晚击用 `▲ EARLY` / `▼ LATE` 文字(早击在判定线上方上浮, 晚击在下方下沉), 颜色取判定等级色 (`JUDGMENT_COLORS`: 和一绿/共鸣蓝/觉醒金/丢失灰)。`EARLY_COLOR`/`LATE_COLOR` 常量已定义但未使用。

### Rating System

| Grade      | acc Range    | Color                     |
| ---------- | ------------ | ------------------------- |
| ∞ Infinity | ≥ 0.95       | Gold (current saturation) |
| A          | [0.85, 0.95) | Orange                    |
| B          | [0.70, 0.85) | Yellow                    |
| C          | [0.50, 0.70) | Gray-blue                 |
| D          | < 0.50       | Gray                      |

### Note Types

| Name         | Code Name | Color   | Behavior                                                                                                               |
| ------------ | --------- | ------- | ---------------------------------------------------------------------------------------------------------------------- |
| 蓝键 (Tap)     | `tap`     | #66CCFF | Requires precise tap                                                                                                   |
| 黄键 (Drag)    | `drag`    | #FFFF00 | Hold the track at any time while this note is **inside the judging area** → Harmonious (it explodes at the line, or at once if already past it). Never held → Lost when it leaves the area.                                                                                                     |
| 红键 (Release) | `release` | #FF0000 | Press the track, release at the judgment line — the release moment is judged by the same windows. Never pressing = Lost.                                                                                         |
| 心键 (Heart)   | `heart`   | #701010 | Like tap, but triggers special hit effect + ECG animation across background. Scrambles column mapping of next 4 notes. |
| 长键 (Hold)    | `hold`    | #90B070 | Head judgment like tap, must hold until end; tail settled from the head's accuracy. See `release` for a true tail judgment.                                                         |

> **碎裂反馈 (代码现状)**: 非 hold 音符 (tap / drag / heart / release) 命中后**原地消失、不发射粒子** —— 唯一的反馈是对应轨道判定线上一个**迅速变大变淡的矩形**: 颜色取音符自身颜色, 时长与起止倍率见 `InputProcesser` 顶部的 `BURST_*` 常量 (见 `InputProcesser.show_hit_burst`)。漏键、以及"打到丢失档的点击"连矩形也不给, 只留灰色飘字。长键仍用粒子, 但**只有头部命中**才打一次爆发, 按住期间持续发射 (`InputProcesser._update_hold_particles` 每帧看着"是否正被按住", 松手 / 按满 / 长键被移除时自动收掉); **头部漏键则连粒子也不出**, 只把长条转半透明 (表示这条已废) + 灰色飘字 —— miss 就是 miss, 不给任何带"命中感"的反馈。该粒子发射器 (`Column/GPUParticles3D`) 被约束成**只能背离相机散开** (`direction = (0,0,-1)` / `spread = 90` / 盒体 z 跨度归零), 不再有糊到玩家眼前的粒子。

### Core Gameplay Pipeline

1. **Audio Sync** (design doc): Use `AudioStreamPlayer.get_playback_position()` as the **master clock**. Do NOT accumulate `_process(delta)` for timing — causes drift. Check note times against playback position each frame in `_process`. Offset compensation via `config.offset` parameter.

2. **Pause**: On pause (tap small cover art top-left), record `playback_position`. Resume from recorded position.

3. **NoteLoader** (`Scene/Core/Gameplay/NoteLoader.gd`): Factory instantiating note scenes from `res://Scene/Core/NoteTemplate/<Type>/<Type>.tscn` (`Tap/Tap.tscn`, `Drag/Drag.tscn`, `Release/Release.tscn`, `Hold/Hold.tscn`, `Heart/Heart.tscn`) based on chart `type` string.

4. **InputProcesser** (`Scene/Core/Column/InputProcesser.gd`, 挂在 `Scene/Core/Column/Column.tscn`): 每根轨道 (Column 节点) 挂载一个实例, 处理该轨道的触屏/按键判定。触屏输入已在 `Gameplay._input` 实现 (根据屏幕 X 映射到轨道列, 支持多点触控; 换位后若多根轨道重叠在同一位置, 会同时按下 / 判定它们); 键盘 D/F/J/K 保留为桌面调试输入。轨道按下/松开触发 `press_judge` / hold 释放逻辑, 附带轨道高亮 shader 反馈。红键与黄键都不参与按下候选: 红键松手时由 `_release_judge` 按松手时刻结算, 黄键由音符自己在进入判定区时查一次本轨是否被按住 (见 Note Types)。

5. **Note templates** (`Scene/Core/NoteTemplate/`，基类 `NoteBase.gd` 在父目录，各类型在 `Tap/`、`Drag/`、`Release/`、`Hold/`、`Heart/` 子目录): 音符为 3D 轨道内的 `MeshInstance3D` (`NoteBase`), 通过 `position.z = note_speed * (master_time - time) / 1000` 定位下落 (到达判定线时 z=0)。进入判定窗时注册到 `Global.judging_area`, 命中调用 `judge()`, 未中 `_lose()`, 两者最后都 `queue_free()` **原地消失** (碎裂反馈见 Note Types 表下方的说明); 长键的粒子由 `Hold.gd` 自己发, 不继承 `NoteBase`。

### Track Design

- **Default**: 3D slanted rails (梯形 on screen), camera俯视角 adjustable.
- **Optional**: Straight rails (设置中选择), 4 tracks centered, total width = 2/5 ~ 1/2 of screen.
- Track贴图: pencil-sketch style matching the art direction.
- **按列染色**: 每条轨道是黑底叠 35% 的身份色 (`Global.TRACK_COLORS` / `TRACK_LANE_TINT` / `TRACK_BASE_ALPHA`), 由 `InputProcesser._ready` 写进各自的材质副本。颜色跟着**轨道**走 (不是槽位), 所以换位时能一眼看出谁挪到了哪儿。配色与 LPEditor 预览窗口的 `ChartDefs.TRACK_COLORS` 一致, 改一边要同步另一边。

### Color / Saturation Progression System

The entire game's color saturation is tied to 共鸣 progress. This is the core visual identity:

| Phase | Progress   | Saturation  | Fragments        | Psychological State          |
| ----- | ---------- | ----------- | ---------------- | ---------------------------- |
| 压抑    | 0% – 10%   | 0.80 – 0.85 | ~~1-2: 伊甸园, 萧墙~~ | Trapped, no escape           |
| 喘息    | 10% – 30%  | 0.85 – 0.70 | ~~3-4: 裂隙, 公交车~~ | Small freedoms               |
| 平静    | 30% – 55%  | 0.70 – 0.50 | ~~5-6: 面馆, 凝固~~  | Brief peace → trauma trigger |
| 崩溃    | 55% – 70%  | 0.50 – 0.70 | ~~7: 灼烧~~        | Pain, escape, burning        |
| 反思    | 70% – 85%  | 0.70 – 0.85 | ~~8: 阴虫~~        | Anger, accusation            |
| 蜕变    | 85% – 100% | 0.85 – 1.00 | ~~9-10: 蝶, 光与影~~ | Emergence, release, rebirth  |

**Key insight**: The saturation curve is U-shaped, not linear. Colors start muted → fade to grayscale at ~55% → recover to full color at 100%. The narrative's darkest moment (碎片 7) occurs while colors are recovering — this intentional mismatch is part of the artistic expression.

### Shader System

All `canvas_item` type (except `hit_burst`, which is `spatial`):

| Shader                         | Purpose                                                                                                                                                                                              |
| ------------------------------ | ---------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `Shader/gray_scale.gdshader`   | Single `gray_scale` uniform (0–1), converts to grayscale by mixing luma with original. Used across all UI backgrounds.                                                                               |
| `Shader/dark_manager.gdshader` | Colored-pencil art style: Sobel 3×3 edge detection, paper color blending, FBM noise texture, edge fade vignette, saturation/brightness controls, plus `gray_scale`. 挂在 `Gameplay.tscn` 的 **PV 视频 (`UI/VideoStreamPlayer`)** 上 (材质里 `gray_scale = 1.0`, 画面整体去色)。纸纹是程序化 FBM: 哈希用 Dave Hoskins 的 "hash without sine" (只用乘加与 `fract`, 省掉每像素十几次 `sin()` 的开销, 也避开大参数 `sin` 在移动端的精度伪影); 叠加层数是 `FBM_OCTAVES` 常量, 低端机可降到 3 层 (第 4 层已细于一个像素, 几乎看不出差别)。 |
| `Shader/paper.gdshader`        | Paper texture overlay from `paper_texture` uniform.                                                                                                                                                  |
| `Shader/hit_burst.gdshader`    | 判定线命中矩形用的 `spatial` shader: 只有一个 `burst_color` uniform, 画一块半透明纯色片。放大与淡出由 `InputProcesser` 每帧写 `scale` 与 `burst_color.a` 驱动 (相位取 `Global.master_time`, 所以暂停时会一起冻住)。 |
| `Shader/heart_vignette.gdshader` | heart 特效的屏幕边缘血色光晕 (`canvas_item`), 走手绘纸感: 按"到最近屏幕边的距离"算一条四周等厚的带子, **四角再由 `corner_outer` 额外往里铺开一层暗色** (用"靠边程度"两个方向相乘来定位四角, 与宽高比无关 —— 直接用径向距离会把宽屏的左右边误判成角)。颜色从外缘深血红 (`edge_color`, `#700f0f`) 渐变到内缘暖红 (`inner_color`); 外边界被低频 FBM 扰成不规则的渗色轮廓 (`bleed_strength` / `bleed_scale`), 浓度再乘一层高频 FBM 纸纹 (`texture_strength` / `texture_scale`, 与 `dark_manager.gdshader` 同一套噪声, 只叠 2 层、并在远离带子的像素上整段跳过)。三个强度分开写: `intensity` (会呼吸的底子, 整体淡入淡出 × `EffectManager.heart_vignette_base` × 1Hz 正弦脉动)、`flash` (命中时 `HeartVignette.flash_once()` 累加封顶、只点亮靠中心的内缘一圈)、`strain` (漏键时 `HeartVignette.strain_once()` 把外边界向内收并压暗墨色), 各自截到 1; `aspect` 在尺寸变化时由 `HeartVignette` 写 (不修正的话 16:9 屏上左右会比上下厚 1.78 倍)。 |
| `Shader/torn_photo_frame.gdshader` | 破损老相片相框 (`canvas_item`, 静态无 `TIME`): 由 `Scene/Ui/Widget/TornPhotoFrame/` 组件挂在 `MainMenu` 用户信息卡片与 `FinishMenu` 结算卡片的 `Card/PhotoFrame` 上。以像素坐标 (`rect_size` 由 `TornPhotoFrame` 写) 用噪声扰动四条边生成锯齿/纤维状外纸边与内洞口; 纸边框灰白做旧 (`paper_color` + 泛黄污渍 + 各向异性纸纤维 + 颗粒/刮痕), 左右边框宽于上下 (`frame_left/right/top/bottom`); 相片内区低饱和暗棕/冷灰 + 雾气 + 暗角 + 粗/细颗粒 + 刮痕灰尘; 最外圈 alpha 透明直接露出背景。 |
| `Shader/vintage_veil.gdshader` | 全屏老旧胶片遮罩 (`canvas_item`, 无 screen texture/`TIME`): 暗暖灰半透明罩 + 四周暗角 + 中央雾气 + 粗/细颗粒。用于 `MainMenu` 的 `ProfilePanel/Mask` 与 `FinishMenu` 的 `BackdropVeil`。 |
| `Shader/pencil_line.gdshader` | 手绘铅笔分割线 (`canvas_item`, 静态): 中心线用慢漂移 + 手抖噪声 + 轻微倾斜, 两端收笔变细变淡, 笔芯叠纸纹颗粒与石墨晕。挂在 `Scene/Ui/Widget/PencilLine/PencilLine.gd` + `PencilLine.tscn` (`class_name PencilLine`) 上, 用于 `FinishMenu` 的 `Rule1` / `Rule2`、`SettingsGroup` 的 `HSeparator` 以及 `Notebook` 标签页 `Underline` (各自 `noise_seed` 不同, 笔迹不重复); 颜色 / 粗细 / 抖动幅度 / 颗粒度均为导出参数。 |

**Dynamic shader params during gameplay**: 

```gdscript
# Per-frame update in Gameplay
shader.set_shader_param("saturation", song_progress)
shader.set_shader_param("line_strength", 1.0 - song_progress)
```

**Gameplay background progression** (per-song, not global):

- The per-song saturation change is **linear** with song progress: from 0.8 at start to nearly full color at end. No mid-song dip — unlike the global U-shaped curve.
- Start (0%): 0.8 saturation, light shader, slightly muted colors.
- End (100%): Nearly restored original colors, light paper texture remains.

For 共鸣 songs: play PV (`video.ogv` from .lpz) as background when available.

### .lpz Song Package Format

A `.lpz` file is a ZIP archive:

| File        | Required | Description                               |
| ----------- | -------- | ----------------------------------------- |
| `chart.lp`  | Yes      | JSON chart data                           |
| `audio.ogg` | Yes      | Song audio (.ogg format)                  |
| `cover.png` | Yes      | Album art (.png format)                   |
| `video.ogv` | No       | Background PV video. If absent, no error. |

> **文件名 / 顺序**: 曲包命名为 `序号-曲包名.lpz` (如 `1-Step-on-your-heart.lpz`)。主线 (Sympathy) 的曲目顺序由 `Launch._record_sympath_song_paths` 扫描后按前缀**数值**升序排列 (`Global.sort_song_package_paths`, 10 排在 9 之后); 没有 `序号-` 前缀的文件排在最后。序号只决定**展示 / 顺序解锁**的顺序, 不决定身份: 解锁记录按 `song_id` 存 (见 Data Storage 一节), 改序号 / 在前面插入或删除曲目不会让已解锁曲目错位。`chart.lp` 的 `General` 建议新增 `"ID"` 字段作为永久不变的 song_id; 没有该字段的旧曲包用 `Title` 兜底。

**chart.lp structure**:

```json
{
	"General": {
		"Title": "title",
		"Producer": "...",
		"Vocalist": "...",
		"Creator": "...",
		//"Difficulty": "EZ",      // EZ / NM / HD
		"Version": "1.0",
		"BPM": 80
	},
	"HitObjects": [
		{ "type": "tap", "time": 1000, "column": 1 },
		{ "type": "drag", "time": 1000, "column": 2 },
		{ "type": "release", "time": 1000, "column": 3 },
		{ "type": "hold", "time": 1000, "column": 4, "duration": 1500 },
		{ "type": "heart", "time": 1500, "column": 2, "map": [4, 2, 3, 1] }
	]
}
```

> **Code status**: 读取逻辑在 `Global._read_lpz` / `_read_audio_from_lpz`(读 `audio.ogg`, `AudioStreamOggVorbis.load_from_buffer`), 封面读 `cover.png`, 视频读 `video.ogv`。与上表一致。

### Chart Effects（谱面效果: chart.lp 的 `Effects` 段）

`Effects` 与 `HitObjects` 并列, 由 `Scene/Core/Gameplay/EffectManager.gd` 消费。两种效果的参数与校验完全一致:

| type     | 行为                                                                                                              |
| -------- | ----------------------------------------------------------------------------------------------------------------- |
| `change` | 轨道换位: 把整根 Column 沿 x 挪到别的槽位, `duration` 到期后复原                                                    |
| `heart`  | `change` 的**超集**: 换位之外, 整组收紧判定窗口(见 Judging System), 并淡入三样视觉: 顶部手绘心电图条 `Scene/Ui/Widget/HeartLine/HeartLine.tscn` (位于 `UI/ProgressBar` 下方的窄带)、屏幕边缘血色光晕 `Scene/Ui/Widget/HeartVignette/HeartVignette.tscn`、以及心跳收缩 `Scene/Core/Gameplay/HeartPulse.gd` (挂在 `Gameplay` 的 `UI/3DPort` TextureRect 上, 让 3D 演奏区做叠加式阻尼弹簧收缩 + 轻微倾斜; 由命中触发) |

```json
"Effects": [
	{ "type": "change", "time": 3000, "duration": 4000, "changed": [ 2, 3, 4, 1 ] },
	{ "type": "heart",  "time": 5000, "duration": 3000, "changed": [ 3, 4, 1, 2 ] }
]
```

- `changed`: 长度须等于轨道数, 每项是 1~轨道数, 语义是 `changed[槽位] = 轨道号`(1-based); 允许重复 / 留空 —— 重复值取第一次出现的位置, 没出现的轨道留在原位, 因此可能有两根轨道重叠在同一槽位 (例如 `[1,2,4,4]`: 轨道 4 去槽位 3, 轨道 3 留在原位也是槽位 3; 槽位 4 空着)。重叠的轨道在触屏 / 键盘判定时共同响应 (`EffectManager.track_indices_for_world_x` 返回数组)。`heart` 传恒等排列 `[ 1, 2, 3, 4 ]` 就等于"只收紧判定 + 心电图, 不换位"。
- 换位动画采用**指数收敛**, 与 LPEditor 预览窗口的轨道切换一致 (起步快、尾部柔和), 而不是定长 smoothstep: `effect_change_time` (默认 0.2s) 仍是"走到 95% 的时间", 位置的名义单程时长取它的 `POSITION_RAMP_SCALE` (3) 倍, 结束时残差约 0.01%, 归位看不出跳变。心电图的淡入淡出仍用 `effect_change_time` 的定长 smoothstep。
- **心跳收缩 (`HeartPulse`)**: 与心电图同一条逻辑 —— **每打中一个音符收一下**, 不是定时节拍。物理是**叠加冲量的阻尼弹簧** (不是每次命中把弹簧从头重播): 命中把冲量加进速度 (`KICK_GAIN`), 连续命中自然叠成一串心跳; 位移 / 速度有上限 (`MAX_OFFSET` / `MAX_VELOCITY`), 密集连打不会把画面压死。动作: 向下沉到 `控件高度 × dip_ratio` (默认 0.012) + 极小向内收缩 (`scale_percent` 默认 0.4%, 支点在 `pivot_ratio` 高度的判定线附近) + 左右倾斜 (`tilt_degrees` 默认 0.22°, 每次命中方向交替); 回弹过冲后收住并精确复位。幅度 = 判定等级强度 × `EffectManager` 当前 heart fade, 所以特效淡入/淡出与弱判定更轻; 丢失档不触发。幅度很小, 触屏映射不需要补偿; 背景 PV 与 UI 文字不跟着动。积分用 `Global.master_time` 的差值, 暂停时自动冻结。
- heart 特效的三样视觉**都由玩家踩出来**, 统一由 `EffectManager.on_note_hit(strength)` 驱动。**命中**: 每打中一个音符 (tap / drag / heart / release / 长键头部) 就走 `Gameplay.on_note_hit(strength)` → `EffectManager.on_note_hit()` → 屏幕边缘内缘闪一下 (`HeartVignette.flash_once(strength)`) + 心电图笔尖**正好画出一个完整心搏** (`HeartLine.advance(strength)`) + 3D 演奏区收一下 (`HeartPulse.kick(strength × fade)`)。强度沿用判定等级那张表 (`HitFeedback.flash_of`), 特效没开时 `EffectManager` 会把所有调用丢掉。
- **漏键**: 走 `Gameplay.on_note_miss()` → `EffectManager.on_note_miss()` → 心电图**往回退半个心搏** (`HeartLine.rewind`, 退到 0 就打住) **并且**屏幕边缘**收紧并压暗** (`HeartVignette.strain_once`, 按 240ms 恢复), 不触发心跳。半步而不是一整步 —— 一次失误不该把一次命中完全抹平, 否则准度刚好一半的玩家会让心电图长期贴在零点、特效等于没画。漏键反馈保持克制 (无全屏去色/暗场后处理)。
- 哪些算漏键: `NoteBase._lose` (从头没被点) / `NoteBase` 打到"丢失"档的点击 / `Hold._lose` (长键头部漏掉)。**长键尾判丢失不算** —— 那一条长键的头部已经推进过心电图了, 所以一条长键的净收益仍是 +1。
- 心电图 (`HeartLine`) 是**顶部进度条下方**的窄带, 走滚动窗口: 笔尖固定在条带右侧, 每次命中推进一个心搏, 旧波形顺着左边缘滚出去 (不再"画满整屏清空重画"); 手绘质感 = 每个心搏确定性小抖动 + 三层描边 (洇墨底层/红铅笔主线/深色笔芯) + 会随命中亮一下的笔尖墨点。已删除停手自动推进 (`heart_auto_advance_speed` / `heart_auto_advance_delay` 均已删): 打不中就停在原地 —— 心跳完全由玩家踩出来。
- 特效期间光晕平时只有一层会呼吸的底子 (`EffectManager.heart_vignette_base`, 默认 0.3, 按 1Hz 正弦 ±15% 脉动), 命中闪动与漏键收紧叠在它上面; 想做成"只在打击时才亮"把它设成 0 即可, 调得接近 1 则看不见闪动。命中闪动按 `FLASH_GAIN` (0.45) 累加并封顶到 1、按 260ms (`FLASH_DECAY_MS`) 衰减 —— 单次命中只亮一截, 密集连打会连成一层持续微光而不是逐音符频闪。
- 打击**不再有背景闪光**: 背景高亮现在只由连击数驱动 (`_combo_background_level`), 逐音符的瞬时增量已删除 (密集谱面下那是频闪)。
- `HeartVignette.flash_once(strength)` 本身仍是公开接口, 别的场合想单独闪一下屏幕边缘可以直接调它。
- `heart` 的换位与它的判定收紧 / 三样视觉是**两条独立时间线**: 换位槽会被后来的效果顶掉, 而收紧与视觉一定会跑到 `heart` 自己的结束时间。
- **换位时的按住状态**: 触屏/键盘的按住状态跟着"手指所在的槽位"走, 不跟着轨道身份走。`EffectManager` 在某次换位触发、复原完成或复位时递增 `layout_generation`; `Gameplay` 在 `tick()` 后调用 `_resync_held_inputs()` —— 释放离开该槽位的旧轨道、按下进入该槽位的新轨道 (重叠轨道一并处理)。
- **3D 演奏区纹理**: `SubViewport` 位于 `UI/3DPort` (TextureRect) 下, 纹理不在场景里用 `ViewportTexture` 子资源 (其 `viewport_path` 在 Godot 4.8 编辑器加载校验时会报 invalid), 而是由 `Gameplay._ready()` 执行 `heart_pulse.texture = _subviewport.get_texture()` 在运行时绑定。
- ⚠ `Effects` 里的 `"heart"` 是**效果类型**, 与 `HitObjects` 里的 `"heart"`(心键) 同名但不同段。

### Economic System

**Crystal（水晶）** — virtual currency:

> **⚠ 平衡性待调整**: 以下获取与消耗数值为策划案初版数据，需在实际测试后根据游戏节奏和玩家体验重新平衡。

- **Earning**: Based on acc after completing a song (formula per design doc page 20-21):
  - [0.00, 0.75): 10 crystals
  - [0.75, 0.91): `20 * acc - 4`
  - [0.91, 0.95): `40 * acc - 22`
  - [0.95, 1.00): `60 * acc - 41`
  - 1.00: 20 crystals
- **Daily login bonus**: 5 crystals (shown as popup on MainMenu)
- **Spending**: 15 per song unlock (共鸣); 设计文档另写"改用户名 6 水晶", 但**代码从未收过费**, 主页卡片里的改昵称也不收 —— 以代码为准
- **Display**: Shown on MainMenu, song select, and results screens

### Story Fragments System

The "soul" of LuoPulse — a personal narrative about school bullying, broken family, and finding light in the cracks. Told through first-person diary entries.

**10 core fragments** (sequentially unlocked by 共鸣 progress):

| ID  | Title   | Progress Threshold | Source      |
| --- | ------- | ------------------ | ----------- |
| 1   | ~~伊甸园~~ | ~5%                | ~~《祸起萧墙》~~  |
| 2   | ~~萧墙~~  | ~10%               | ~~《祸起萧墙》~~  |
| 3   | ~~裂隙~~  | ~20%               | ~~《祸起萧墙》~~  |
| 4   | ~~公交车~~ | ~30%               | ~~《祸起萧墙》~~  |
| 5   | ~~面馆~~  | ~45%               | ~~《祸起萧墙》~~  |
| 6   | ~~凝固~~  | ~55%               | ~~《祸起萧墙》~~  |
| 7   | ~~灼烧~~  | ~70%               | ~~《祸起萧墙》~~  |
| 8   | ~~阴虫~~  | ~85%               | ~~《诗集·阴虫》~~ |
| 9   | ~~蝶~~   | ~95%               | ~~《诗集·蝶》~~  |
| 10  | ~~光与影~~ | 100%               | ~~终章~~      |

> The Title and the Source need further design. Now they are uncertain.

**Fragment JSON structure** (stored in `res://Asset/NoteBook/fragments.json`):

```json
{
	"version": 2,
	"fragments": [
		{ "id": "prologue", "title": "序曲" },
		{ "id": "eden", "title": "伊甸园" }
	],
	"legacy_id_map": { "1": "prologue", "2": "eden" }
}
```

> 数组顺序 = 解锁顺序 = 笔记页侧栏顺序。`id` 是永久不变的稳定标识 (正文文件 `fragments/fragment_<id>.bbcode`), 增删碎片只改数组顺序/条目并给新碎片**从未用过的新 id**, 不要重新编号已有 id。`legacy_id_map` 仅用于把老存档的 `story_fragments_unlocked` 数字编号迁移成新 id, 迁移稳定后可删除。

**Trigger mechanism**:

- **随曲目解锁**: 在选歌页点「解锁」买下一首歌时, 同时顺次解锁一块故事碎片 (`Global.unlock_next_story_fragment()`) —— 按 `fragments.json` 的数组顺序找下一块未解锁的, 把它的 `id` 写入 `Global.unlocked_fragment_ids`; 曲目与碎片共用一次 `save_user_data()`。
- Notification: `Global.display_notice("碎片#N <标题> 已解锁")` (例如 `碎片#3 <雨天> 已解锁`), 与「解锁成功」一起弹出; 序号 N 按当前数组顺序计算, 只用于显示。碎片全部解锁后不再提示。
- Fallback: red dot on Notebook button in MainMenu if unread. (未实现)

### Notebook Scene

Two tabs: **资料卡 (Cards)** + **故事碎片 (Fragments)**.

- Left sidebar: vertical index list. Unlocked items show titles; locked items show "???", grayed out, unclickable.
- Right panel: selected item content.
- Card data from `res://Asset/NoteBook/cards.json` (`{ "version": 2, "cards": { "<song_id>": "card_<id>.bbcode" } }`, 文件在 `Asset/NoteBook/cards/`); fragment data from `res://Asset/NoteBook/fragments.json` (解析见 `Global.get_fragments()`, 文件在 `Asset/NoteBook/fragments/fragment_<id>.bbcode`).
- 资料卡解锁跟随所属歌曲: `Global.is_song_unlocked(song_id)` 为真即可读; 没有单独的"资料卡解锁记录"。
- Paper texture background with fold marks for fragments.
- When all fragments collected: blue-white butterfly knot mark on notebook cover.

### 共鸣 Song Chapters (Planned)

| Chapter     | Songs                      | Mood                                                          |
| ----------- | -------------------------- | ------------------------------------------------------------- |
| Ⅰ. 序曲 (2-3) | 心印, 镜的绮想, T.A.O.           | Gentle, bright — first impression before darkness             |
| Ⅱ. 暗涌 (3-4) | code:T Y712, 注入式, 黑鸟       | Turning dark, loneliness, hidden pain                         |
| Ⅲ. 挣扎 (3-4) | 那些我恐惧至极的事, 不老不死, 四重罪孽, 葬歌  | Most intense — resistance, self-doubt, inner struggle         |
| Ⅳ. 反思 (3-4) | 塔与少女的无题诗, 白鸟过河滩, 走马灯, 九重现实 | Slower, contemplative — reflection, understanding, acceptance |
| Ⅴ. 破晓 (2-3) | 昨日之声, 蝴蝶, 光与影的对白           | Release, hope, rebirth — world recovers color                 |

### Settings Page (Planned)

Categories per design doc:

- **Audio**: song volume, hit SFX volume, UI SFX volume, chart offset (±5ms), audio delay calibration (±1ms)
- **Game**: scroll speed (1-20 slider)
- **Appearance**: language (中文/English/日本語), UI saturation baseline (0.5-0.6)
- **Data**: reset 共鸣 progress (2nd confirm, keep crystals), reset all data (2nd confirm, requires typing username), export/import config

All settings save immediately to `config.json`.

> **改用户名已迁走**: 设置页原来有一组 `数据 / 用户名`(`Global.SETTINGS` 里动态生成的 LineEdit, 每敲一个字就写盘), 现已搬到主菜单的主页卡片 —— 那边有「确定」按钮与 `Global.is_user_name_valid` 校验。设置项类型里 `LineEdit` 的支持仍保留(见 `SettingsGroup._create_lineedit`), 只是当前没有设置项用它。

### UI Design Principles

- **Text style**: Replace icon buttons with symbolic characters (`< 返回`, `@ 开始`, `& 关于`).
- **Click feedback**: Flash/blink effect on all UI.
- **Color saturation**: UI baseline 0.5-0.6 for harmony with color-changing system.
- **External text**: ALL UI strings in external JSON files keyed by dictionary for i18n.
- **Slip-paper popup**: Horizontally centered, slides in from top of screen. Styled as a small paper note being passed to the player. Used for fragment discovery notifications or other notifications in the game.
- **Touch**: Minimum touch area 48×48px. Each gameplay track touch area covers full track width. Touch latency ≤ 10ms.

### Miscellaneous Design Details

- **Pause**: Tap small cover art (top-left during gameplay) → pause menu with offset adjustment, speed adjustment, continue, retry, exit. Menu animation uses custom rate curve for smoothness.
- **Results screen**: Animated counters (0.3s interval), crystal count ticks up with glow, background uses曲绘 at completion shader state. "继续" button → Notebook资料卡, then back to song select.
- **Credits**: Scroll-up movie-style credits. Unlocked at 100% 共鸣 progress (hidden入口 on Launch page, or via About page). Ends with: "献给所有在黑暗中寻找光明的人."
- **彩蛋 (Easter eggs)**: Non-story — specific P主 B站 ID as username changes avatar; tap小白头像 100× on developer page for hidden photo. Story — see fragments system above.
- **头像 (avatar)**: 可选头像是一张固定表 `Global.AVATAR_PATHS` (6 条, 路径形如 `Asset/Image/Avatar/avatar_N.png`), 在主菜单主页卡片的编辑态里选。**美术素材暂时缺失** —— 文件不存在时 `Global.get_avatar_texture()` 回退到 `Asset/Image/Godot-headimg.png`, 所以现在 6 个槽位都是同一张图, 只靠灰度("选中原色 / 未选全灰", 复用 `Shader/circular_mask.gdshader` 的 `gray_scale`)区分。美术按路径把文件放进去就自动生效, 不用改代码或场景; 增减头像只改 `AVATAR_PATHS` 的条目数。
- **Performance**: Target ≥ 100 FPS on mobile. Shader effects have fallback on low-end devices (reduce noise layers, lower paper texture resolution).

## Coding Conventions

From `README.md` — follow these strictly:

- **File naming**: 场景与脚本按场景集中放在 `Scene/<Category>/<SceneName>/`：文件夹、`.tscn` 与场景脚本 `.gd` 均用 PascalCase，主脚本与场景同名；同一场景的辅助脚本也放在该文件夹。共享/无独立场景的脚本可按类放在父目录（如 `Scene/Core/NoteTemplate/NoteBase.gd`、`Scene/GameManager/TimeManager.gd`、`Scene/GameManager/ApiKey.gd`）。其他资源文件（`.bbcode` 等）可用 snake_case。
- **Node naming**: Root node name = scene file name. All nodes PascalCase. No default names.
- **Variables**: snake_case, typed with initial value: `var i: int = 0`
- **Booleans**: `is_` prefix: `var is_pressed: bool = false`
- **Constants**: `UPPER_SNAKE_CASE`
- **Functions**: snake_case, must declare return type. 2 blank lines between functions.
- **Scene references**: Group `@onready` vars at top. Prefer `@export var node_ref: NodeType = null` with inspector drag-and-drop.
- **Arrays/Dicts**: Spaces inside brackets: `[ 1, 2, 3 ]`, `{ "a": 1 }`. Multi-line gets trailing commas.
- **Long function calls**: Break parameters to separate lines, 4-space indent.
- **Blocks**: Every block (if/for/while/func) ends with `pass`.
- **Class names**: PascalCase via `class_name`.

## Key Known Conflicts: Code vs Design Doc (以代码为准)

> 多数冲突已在代码中解决。下表记录各项**现状** —— 已实现行标 ✅,仍与设计文档有差异的行注明"以代码为准保留"。

| Issue               | 现状 (以代码为准)                                                    |
| ------------------- | --------------------------------------------------------------------- |
| Judging boundaries  | ✅ 已实现 4 档, max ±240ms                                           |
| Judging constant names | ✅ 已改为运行时变量 (snake_case): `harmonious_time` / `sympathetic_time` / `aware_time` / `lost_time` |
| Lost boundary       | ✅ `start_judge_time` / `end_judge_time` = ∓240 (heart 特效期间收紧为 ∓180) |
| 断章命名             | 代码保留 `Album` (场景/脚本/变量); UI 显示「断章」                        |
| Audio in .lpz       | ✅ 已读 `audio.ogg` (`AudioStreamOggVorbis.load_from_buffer`)           |
| Cover in .lpz       | ✅ `cover.png`                                                         |
| Audio clock         | ✅ 音频启动后以 `playback_position` 为主时钟 (非音频预载段用 tick)         |
| Autoload 名          | 保留 `Global.tscn` (未改 GameData)                                     |
| 主菜单按钮           | ✅ 路由正确 (共鸣→Sympathy / 断章→Album / 笔记→Notebook / 设置→SettingsMenu) |
| Input               | ✅ 触屏已实现, 键盘 D/F/J/K 保留为桌面调试                               |
| Release 机制         | ✅ 已由"不可触摸, 触摸即 Lost"改为"按住本轨 → 判定线处松手, 松手时刻参与常规判定"; 红键现在也计入 `total_judged`(旧版静默通过不计入) |
| Drag 机制            | ✅ 已由"触摸触发、按按下时刻分级"改为"判定区内任意一帧本轨被按住即算通过 → 恒定判和一(到判定线才碎裂, 越过判定线才按住的则当场碎裂); 一直没按住 → 越过最大判定区间才判 Lost" |

## Key Script Paths

| Purpose              | Path                                             |
| -------------------- | ------------------------------------------------ |
| Global state         | `Scene/GameManager/Global/Global.gd`             |
| Scene transitions    | `Scene/GameManager/SceneManager/SceneManager.gd` |
| Note factory         | `Scene/Core/Gameplay/NoteLoader.gd`              |
| Input handling       | `Scene/Core/Column/InputProcesser.gd`            |
| Chart effects        | `Scene/Core/Gameplay/EffectManager.gd`           |
| Heartbeat pulse      | `Scene/Core/Gameplay/HeartPulse.gd`              |
| Gameplay loop        | `Scene/Core/Gameplay/Gameplay.gd`                |
| Note base            | `Scene/Core/NoteTemplate/NoteBase.gd`            |
| Tap note             | `Scene/Core/NoteTemplate/Tap/Tap.gd`             |
| Time tracker         | `Scene/GameManager/TimeManager.gd`               |
| API key              | `Scene/GameManager/ApiKey.gd`                    |
| Downloader           | `Scene/GameManager/NetworkDownloader/Downloader.gd` |
| Launch / init        | `Scene/Ui/Launch/Launch.gd`                      |
| Sympathy song select | `Scene/Ui/SongSelect/Sympathy/Sympathy.gd`       |
| Album song select    | `Scene/Ui/SongSelect/Album/Album.gd`             |
| Main menu            | `Scene/Ui/Menu/MainMenu/MainMenu.gd`             |
| Notebook             | `Scene/Ui/Menu/Notebook/Notebook.gd`             |
| Finish/results       | `Scene/Ui/Menu/FinishMenu/FinishMenu.gd`         |
| Settings             | `Scene/Ui/Menu/SettingsMenu/SettingsMenu.gd`     |
| About                | `Scene/Ui/Menu/AboutMenu/AboutMenu.gd`           |
| Gray scale shader    | `Shader/gray_scale.gdshader`                     |
| Pencil art shader    | `Shader/dark_manager.gdshader`                   |
| Paper texture shader | `Shader/paper.gdshader`                          |
