# 建模与运动控制

## 1. 引言

怎么把模型调成控制器能驱动的样子，以及怎么用 UniMate 给新角色生成动作并接进游戏。

前提：电脑已按 [README 的安装步骤](../README.md#run-the-prototype)装好 Godot 4.7.2、Blender、JDK（账号服务才需要），并且 `git lfs pull` + `godot --headless --path . --import` 跑过一遍。

```
原始 FBX ──export_character_glb.py──> art/characters/<slug>.glb ────────┐
   │                                                                   │ 显示模型（Tab 菜单可见）
   │──prepare_body.py──> body.glb（24 关节）                           │
                │                                                      │
                └─rig_preprocess──> rig/cond.npy + rig/<asset>.glb     │
                                    │                                  │
                       generate.py ─┘  → movement-takes/               │
                                    │    motions/*.npy (60×24×12)      │
                                    │    baked/*.glb (30 fps, 带指纹)  │
                                    │    manifest / measurements       │
                                    ↓                                  │
                    build-character-motions.gd（重定向到显示骨架 + 测速）│
                                    ↓                                  │
              art/characters/motions/<slug>.res + .json ───────────────┘
                                    ↓
              控制器：胶囊定位置，动作库定姿态，足/手 IK 贴接触面
```

## 2. 建模

### 2.1 目录与命名

| 位置 | 内容 | 硬规则 |
| --- | --- | --- |
| `design/characters/<slug>/source/` | 原始 FBX，**恰好一个** `*.fbx` | 多一个就 `ValueError`；`--roster` 时遍历全部目录 |
| `design/characters/<slug>/textures/` | 身体/脸/眼/发/尾 atlas，命名 `tex_bdy<4位id>_<2位变体>_diff.png` 等 | 身份 4 位数字从身体漫反射图文件名里取 |
| `design/characters/<slug>/gltf/` | 可选，Sketchfab 转换件，只作缺图回退 | 不要拿它做动画骨骼来源 |
| `art/characters/<slug>.glb` | 导出产物，Tab 菜单扫描这里 | 中间 rig 不要放这个目录 |

`<slug>` 是小写连字符（`silence-suzuka`、`special-week` 等），FBX 文件名保持原样（如 `source/1002_Silence Suzuka.fbx`）。目录结构细节见 [角色资产说明](../design/characters/README.md)。

### 2.2 导出脚本

`tools/characters/export_character_glb.py`

1. 槽名去掉 `mtl_` 前缀、去掉 `.001` 后缀与 `_Alpha` 片段 → `atlas`；
2. 以 `tail` 开头的槽 → `tex_{atlas}_{character_id}_diff.png`；
3. 以 `_eye` 结尾 → 通配 `tex_{atlas}0*.png`；
4. 其余（含 `_mayu` → `_face`）→ `tex_{atlas}_diff.png`；
5. 找不到时回退到 `gltf/textures/{part}_baseColor.png`，并打印 `<fbx>: using <png> for <material>`。

材质被强制成 Base Color 纯白、Roughness 0.85、Metallic 0、Specular IOR Level 0；只有原槽名含 `_Alpha` 才接 Alpha。导出不传缩放与轴参数，场景单位沿用源文件与 Blender 场景；控制器在绑定时按骨骼跨度归一（§2.4），所以小偏差会被吸收，大偏差会被整体缩放。

### 2.3 导出与导入

```sh
slug=silence-suzuka
blender=/Applications/Blender.app/Contents/MacOS/Blender
godot=/Applications/Godot.app/Contents/MacOS/Godot

# 单个角色（含 special-week）
"$blender" --background --python-exit-code 1 --python tools/characters/export_character_glb.py -- "$slug"
# 全部 39 名角色（无骨架的目录会被跳过并输出原因）
"$blender" --background --python-exit-code 1 --python tools/characters/export_character_glb.py -- --roster
# 导入并把内嵌纹理抽成旁挂 PNG
"$godot" --headless --path . --import
```

Godot 导入后：GLB 内嵌 PNG 被抽成 `<glb名>_<图名>.png` + `.import`（保持 VRAM 压缩与 mipmap）；`art/characters/*.glb` 自动出现在 Tab 菜单并按文件名排序。

### 2.4 模型必须满足的条件

控制器按骨骼名驱动

| 条件 | 判定方式 | 不满足的后果 |
| --- | --- | --- |
| rest pose：**up = +Y，脸朝 +Z** | 导入后看朝门方向是否与代理一致 | 角色横躺、倒走 |
| 单 armature，且**身体 armature 是第一个 `Skeleton3D`** | 场景节点顺序 | 动画绑到错误的骨架上，或完全不驱动 |
| 24 个关节名（§3.1） | `check-runner-movement.gd -- <glb>` | 找不到骨骼，动作回退到程序化姿态 |
| 头到踝（`Head`→`Ankle_L`）跨度 0.75–1.75 m | 绑定时 `standing_span` | 超出范围按 `1.22/span` 整体缩放，比例失真但能跑 |
| 踝点即在 rest 姿态下的鞋底高度 | 站立不动看脚是否悬空/陷地 | 悬空、陷地，足 IK 会把身体往下拉 |

跨度小于 0.001 m 直接放弃绑定（`runner-pose.gd`）。厚鞋跟、原点偏移、单位错（0.01 vs 1）都属于这一类问题。

### 2.5 调整模型时的操作顺序

1. 改 `source/*.fbx`（或在 Blender 里打开后改）——**不要**改 `gltf/` 里的转换件；四个最常见的修正在 rest 姿态下做，并在导出前 apply：
   - **朝向**：rest 姿态下整体绕竖直轴转到 up=+Y、脸朝 +Z，apply rotation；
   - **比例**：按 1.7 m 人高对齐，apply scale。跨度落在 0.75–1.75 m 之外会被运行时归一，比例会被悄悄改掉；
   - **原点/脚跟**：让 rest 姿态的踝点贴近地面；厚鞋跟要调踝骨高度或模型偏移，不要把整体往下压（会把整个人埋进地面）；
   - **多余骨骼**：删之前先把权重并到最近的身体祖先，并保留 24 个身体关节名，否则 §3.3 的 body rig 会拆错；
2. 若材质槽改了名，确认新名字仍符合 `mtl_<atlas>` 规则，否则导出会报"找不到漫反射图"；
3. 重新导出 + `--import`；
4. `godot --headless --path . --fixed-fps 60 --script res://game/tests/runner/check-runner-movement.gd -- "res://art/characters/$slug.glb"`，先过程序化基线；
5. 只有在基线通过后，才去生成/重定向动作库（§4、§5）。

### 2.6 导出/绑定失败对照

| 报错或症状 | 原因 | 处理 |
| --- | --- | --- |
| `ValueError: ... expected one diffuse texture for <mtl>, found [...]` | 槽名与图不匹配，或匹配到 0/多张 | 按 §2.2 的规则改名或补图 |
| `ValueError: <slug>: the FBX has no armature.` | 该 FBX 没有骨架 | 换带骨架的源；`--roster` 下会跳过而不是报错 |
| `Skipping <slug>: the FBX has no armature.` | 同上（roster 模式） | 补骨架或移出目录 |
| 骨骼找不到（节点名带 `_05`） | 用了 Sketchfab glTF 转换件 | 用 `source/*.fbx` |
| 第一次导入提示"检测到 5 张 3D 纹理" | trial 纹理被猜成 3D 纹理 | 仅提示，生成的旁挂 `.import` 已固定设置 |
| 角色过大/过小但能跑 | 跨度超出 0.75–1.75 m，被归一缩放 | 检查单位与骨架比例 |

## 3. 骨架与重定向

### 3.1 24 关节

| 部位 | 关节（父子链） | 数量 |
| --- | --- | --- |
| 躯干 | `Hip` → `Waist` → `Spine` → `Chest` → `Neck` → `Head` | 6 |
| 手臂 ×2 | `Chest` → `Shoulder_{L,R}` → `Arm` → `Elbow` → `Wrist` → `Hand_Attach` | 10 |
| 腿 ×2 | `Hip` → `Thigh_{L,R}` → `Knee` → `Ankle` → `Toe` | 8 |

每个动作在库里有 **24 条旋转轨 + 1 条 Hip 位移轨**，源数据 30 fps，按源帧逐帧烘焙。

### 3.2 标签与顺序为什么不能改

UniMate 的重定向按骨骼名匹配，参考 rig 的标签表在 `tools/unimate/motion_inputs.py`（如 `Knee → Right Shin`、`Wrist → Right Hand`、`Hand_Attach → Right Hand End`）。38 个 roster rig 里每个都有 12 个标签与 Special Week 参考条件不同（Right Elbow ↔ Right Forearm、Right Wrist ↔ Right Hand），18 个关节顺序不同。

**反例数字**：同一 rig、prompt、seed、noise 下，标签不同会让 run 周期从 0.97 s 变成 0.53 s、jump 躯干中位前倾从 48° 变成 32°。这不是"看起来差不多"，是换了一个动作。

所以：改标签/关节顺序后，必须重新走 §4 的生成，不能复用旧动作库。

### 3.3 从显示 rig 拆出身体 rig

`tools/unimate/prepare_body.py`：单个 armature → 清动画 → 切 `REST` → 记录 24 关节 rest 矩阵 → 顶点权重归并到最近身体祖先并归一化、删非身体顶点组 → 骨骼重挂到最近身体祖先、删其余骨骼 → 校验 rest 矩阵偏差 ≤ 1e-4 → 导出 `body.glb`。

```sh
unimate_dir="$PWD/design/unimate"
work_dir="$unimate_dir/characters/<slug>"
"$unimate_dir/.rig-env/bin/python" "tools/unimate/prepare_body.py" \
  "design/characters/<slug>/source/<model>.fbx" "$work_dir"
```

### 3.4 预处理出 cond.npy

跑两遍 UniMate 的 `data_process.rig_preprocess`（第二遍用第一遍的标注），得到 `rig/cond.npy`、`rig/<asset>.glb`、`preview.png`、`summary.json`：

```sh
cd "$unimate_dir/upstream"
../.rig-env/bin/python -m data_process.rig_preprocess run --input "$work_dir/body.glb" \
  --output_dir "$work_dir/rig" --exp_dir "$unimate_dir/model" \
  --annotate rule --review --face_r Thigh_R --face_l Thigh_L
../.rig-env/bin/python -m data_process.rig_preprocess run --input "$work_dir/body.glb" \
  --output_dir "$work_dir/rig" --exp_dir "$unimate_dir/model" \
  --annotation "$work_dir/rig/annotation.json"
```

第一遍的 `--review` 产物要与 `design/unimate/rig/annotation.json` 比对 topology 与 face pair；不一致说明骨架朝向/关节结构不对，回到 §2.4。

`cond.npy` 与 canonical GLB 是绑定的：`generate.py` 校验 `cond_frame_digest(cond) == glb_node_extra(glb)`，不匹配直接 `Missing or mismatched canonical GLB`。所以**不能手工替换 cond.npy 或改 GLB 节点属性**。

### 3.5 重定向做了什么

`game/tools/retarget-motion.gd`：按骨骼名把源 24 关节的**相对 rest 的旋转**套到目标骨架，保留目标骨段长度；Hip 位移按 `scale = target_span / source_span` 换算到目标单位；再用 `speed_per_rig_unit = 前进距离 × metres_per_unit / 时长` 记下速度。控制器随后用显示 rig 的步速驱动胶囊，动作只负责姿态。

## 4. 用 UniMate 生成动作

### 4.1 环境

| 环境 | 用途 | 要求 |
| --- | --- | --- |
| `design/unimate/.venv` | 推理（`generate.py`） | `model/checkpoints/checkpoint_step_150000.pt`、`model/config.json`、`model/dataset_stats.npy`、`upstream/` |
| `design/unimate/.rig-env` | Blender/预处理（`prepare_body.py`、`bake.py`、`measure.py`） | Blender Python API |

`generate.py` 强制：参考噪声或 MPS 设备必须 `torch.backends.mps.is_available()`（Apple Metal），否则 `parser.error("Apple Metal is required to draw the original reference noise or run on MPS")`。常用环境变量：`PYTORCH_ENABLE_MPS_FALLBACK=1`、`HF_HUB_OFFLINE=1`、`OMP_NUM_THREADS=6`。

### 4.2 参数

| 参数 | 含义 | 默认 | 约束 | 建议 |
| --- | --- | --- | --- | --- |
| `<rig>` | `rig_preprocess` 输出目录 | 必填 | 含 `cond.npy` 与同名 GLB | — |
| `<output>` | 新目录 | 必填 | 已存在即报错 | 每次生成换新目录，别覆盖旧结果 |
| `--device` | `auto/mps/cpu` | auto | 参考模式需要本机 Metal 来抽原始噪声，求解可 mps 或 cpu | 有 Apple Silicon 就 mps；cpu 也能跑，只是慢 3 倍 |
| `--takes` | 每个 prompt 采样数 | 1 | ≥1；参考模式必须 1 | 1 |
| `--batch-size` | 每批 prompt 数 | 1 | ≥1 | 4（Silence Suzuka 全量在 M4 Pro 上约 6 分 46 秒，其中推理 398 s） |
| `--seed` | 噪声种子 | 10 | 参考模式必须 10 | 10 |
| `--motion` | 只跑指定动作，可重复 | 全部 24 | — | 调参时 `--motion run` |
| `--reference-motions` | 复现原始噪声/种子/批次形状 | 关 | 与 `--reference-run` 互斥 | roster 全量用这个 |
| `--reference-run` | 单样本 Metal 跑（字节级复现） | 关 | 需 `--batch-size 1`、非 cpu、仅 `run` | 只做基准比对 |

24 个动作归并为 **22 个 take**（jump 与 land 共用，wall-down 复用 wall-up 并反向播放），所以求解批数 = `ceil(22 / batch_size)`：size 1→22 批，2→11，4→6，6→4。`--reference-motions` 下噪声按 `batch_size` 切块，形状不符会抛 `Unexpected reference noise shape`。

### 4.3 一次完整生成

```sh
unimate_dir="$PWD/design/unimate"
slug=silence-suzuka
work_dir="$unimate_dir/characters/$slug"

# 前置：§3.3 的 body.glb、§3.4 的两遍 rig_preprocess（产出 rig/cond.npy + rig/<asset>.glb）
# 一次生成：采样 → 校验指纹 → Blender 烘焙 → 测量，全在一条命令里完成
"$unimate_dir/.venv/bin/python" "tools/unimate/generate.py" \
  "$work_dir/rig" "$work_dir/movement-takes" --reference-motions --batch-size 4
```

`generate.py` 自己会校验 `cond.npy` 与 canonical GLB 的指纹、把候选烘成 `baked/*.glb` 并写出 `measurements.json`、`generation.json`。

输出目录：

| 路径 | 内容 |
| --- | --- |
| `config/config.json`、`config/dataset_stats.npy` | 设备与 `dataset.max_joints=24` |
| `cases.json` | `[{asset, prompt, id}]` |
| `reference-rig/` | 仅当标签与参考不一致时自动生成 |
| `motions/<asset>-<action>-rep_<i>-<slot>.npy` | 形状 `60×24×12` + sha256 |
| `baked/<...>.glb` + `baked/provenance.json` | `frame_digest`、`joint_count`、`motion_sha256`、`seed`、`regenerated`、`baked_sha256` |
| `manifest.json` | 每条 sample 的 `case_id`、`prompt`、`sha256`、`reference_noise` |
| `measurements.json` | 速度、漂移、高低点、lean 中位角、toe slide、循环窗口 |
| `generation.json` | 设备、batch、帧指纹、takes、耗时 |

### 4.4 合格的判定链

没有"评分"，只有一条硬校验链，任何一环断了打包器会拒绝：

1. 每条 motion 形状 `(60, 24, 12)` 且数值有限；
2. `cond_frame_digest(cond) == GLB 节点 extra`；
3. sample 数 == `22 × takes`，且 prompt/digest 与 manifest 相符；
4. bake 时 digest == manifest 的 `sha256`；
5. 打包时 `baked_sha256`、`motion_sha256`、`reference_noise == recipe_for(...)`、`joint_count == 24`、`regenerated == true` 全部相符。

### 4.5 时间成本（M4 Pro 实测）

| 阶段 | 数值 |
| --- | --- |
| Metal 全量 22 take 推理 | 398 s |
| bake | 6 s |
| measure | 2 s |
| roster 38 组：mps 25 组 | 285–414 s（中位 348.6） |
| roster 38 组：cpu 14 组 | 1063–1777 s（中位 1196.9） |

并发用 `design/unimate/roster-reference-movements-voil0_mm/resume-roster.py`（三线程：`("mps",6)`, `("cpu",2)`, `("cpu",2)`；`--verify-only` 只校验）。

### 4.6 调生成时的三个现实约束

- **换 prompt 就换动作**：sprint 来自 `sprint-long-strides`，prompt 是 "An object sprints at top speed on a flat track with long, rapid alternating strides."。
- **换设备会影响数值细节**（浮点路径不同），所以复现必须同设备；`--reference-run` 可做单样本 Metal 基准比对。
- **换 batch 会改变数值**：参考噪声按 batch 切块，所以全量固定 `--batch-size`。

## 5. 打包动作库

### 5.1 picks.json：动作从哪段帧取、怎么循环

`tools/unimate/picks.json` 每个动作一条：`source`（take 名）、`loop_frames` 或 `start/end`（秒）、可选 `speed`、`weight`、`reverse`、`contact_phase`、`takeoff_phase`。

| 动作 | 循环帧（30 fps） | 周期 | 基础速度 |
| --- | --- | --- | --- |
| walk | 3–44（41 帧） | 1.3667 s | 0.854 m/s |
| jog | 1–31（30 帧） | 1.000 s | 1.571 m/s |
| run | 参考 23–39，当前打包窗口 35–51（16 帧） | 0.5333 s | 角色实测 3.38–4.25 m/s |
| sprint（加速混合） | 20–39（19 帧） | 0.6333 s | 4.581 m/s |
| idle | 8–37（29 帧） | 0.9667 s | — |
| stairs-up / stairs-down | 12–57 / 11–45 | 1.5 / 1.1333 s | 0.98 / 0.864 m/s |
| wall-up / wall-left-right | 24–55 / 6–57 | 1.0333 / 1.7 s | — |
| tree / ladder | 2–49 / 14–56 | 1.5667 / 1.4 s | — |

周期 = `(end − start) / 30`；地面速度由该窗口内的前向位移除以周期得到，所以**改窗口必须重测速度**。

### 5.2 全员打包

```sh
roster_status="$PWD/design/unimate/roster-reference-movements-voil0_mm/roster-status.json"
godot --headless --path . --script res://game/tools/build-character-motions.gd -- "$roster_status"
# 可选第二个参数 = 中间目录（灰度用）
godot --headless --path . --script res://game/tools/build-character-motions.gd -- "$roster_status" /tmp/motions-staging
```

- 统一处理全部 39 名角色（含 `special-week`），跳过 `state != "complete"` 的条目；
- 每个角色输出 `art/characters/motions/<slug>.res` + 同名 `.json`（info 字典：`source`、`generation{...}`、`loop_frames`、`cycle`、`speed_per_rig_unit`、`same_foot_window` 等）；
- 打印 `<slug>: %d actions, %.3f s run`；`check-character-motions.gd -- 39 --full` 强制校验 `art/characters/motions`。

## 6. 贴合：手指、耳部、尾巴与裙摆

- **手指与耳朵**：显示模型保留原版全部骨骼；`runner-pose.gd` 在站立与跑动中统一计算手指弯曲度并驱动 `Ear_01_{L,R}` 随步频摆动。
- **尾巴**：`runner-tail.gd` 统一绑定原生三段尾骨（`Tail_Ctrl` → `Sp_Hi_Tail0_B_02` → `Sp_Hi_Tail0_B_04`），随步态与转向叠加相位滞后摆动。
- **裙摆防穿模**：`runner-skirt.gd` 在身体与腿部 IK 求解完成后，根据大腿与手部实时距离计算 10 片裙骨（`Sp_Hi_MSkirt0_<section>_0{0,1,2}`）的外扩偏移；如安装了逐角色预拟合曲线 `art/characters/skirts/<slug>.json`，则会额外叠加周期补偿。

## 7. 运动控制

### 7.1 物理骨架

| 项 | 值 | 说明 |
| --- | --- | --- |
| 胶囊 | 半径 0.28 m、高 1.64 m、中心 `y = 0.82` | 蹲 1.22 m、趴 0.66 m，两段 smoothstep 过渡 |
| 碰撞层 | body `layer = 2`，`mask` 默认 1（只撞校园几何） | 跑者之间不互相撞 |
| 贴地 | `floor_snap_length = 0.24`、`floor_constant_speed = true` | |
| 踏面判定 | 从 `+0.04` 向下探 `reach = max(STEP_HEIGHT, snap) + margin`；法线 `y ≥ cos(45°)` | 坡面/路缘靠这条 |
| 台阶 | 高 0.23 m、深 0.15 m、边缘净空 0.055 m | 抬升后需在 0.15 与 0.335 m 两处验踏面 |
| 坡度采样 | 9 条射线，前向 −0.28…+0.68 m、射线 +0.53→−0.62 m；法线 y ≥ 0.96 | 上坡最多降速 22%，下坡 17% |
| 重力 | 引擎默认 9.8 m/s² | |

### 7.2 相机

SpringArm 位置 `(0, 1.42, 0)`，长度 4.3、margin 0.1、探针球半径 0.22；Camera FOV 59°、near 0.1。pitch 限制 −70°…+16°，灵敏度 0.0028；高度 `1.42 − 0.36·crouch − 0.36·prone + 0.72·step_offset`，以 2.5 m/s 追随。

### 7.3 输入与步态

| 输入 | 行为 |
| --- | --- |
| WASD | 相机相对慢跑 |
| Alt | 走 |
| Shift | 跑 |
| 按住右键 | 探索/练习中从基础步速 2 s 线性拉到 5.1 m/s，松手 0.75 s 回落 |
| C / Z | 蹲 / 趴，起身前先 `test_move` 验净空 |
| Space | 跳跃（起跳 4.9 m/s），空中再按一次二段跳（3.35 m/s） |
| F | 抓墙/檐/树干；梯子前按 F 上梯 |
| G | 起跑线报名 / 取消 |

| 项 | 值 |
| --- | --- |
| 步态速度 | `[0.86, 2.45, 3.65]` m/s（walk/jog/run） |
| 上限 | `MAX_RUN_SPEED = 5.1` m/s；比赛中右键蓄力不生效（`run_boost = 0`） |
| 步态回差 | 0.13 m/s |
| 转向 | `target *= lerp(0.30, 1.0, smoothstep(-0.5, 0.96, dot))`；反方向急停阈值 `dot < −0.55` |
| 加减速 | 16.0 / 10.5 m/s² |
| 空中操控 | 有输入 3.8、无输入 1.4 m/s² |
| 跳跃时序 | 蓄力 0.085 s、coyote 0.075 s、输入缓冲 0.13 s、二段跳要求 `flight_age > 0.11` |

比赛里速度不是本地决定的：`running-race.gd` 每帧调 `pace.spend()` / `pace.update_limits()`，跑者用 `speed_cap × (1.0 或 0.94 巡航)` 作为目标，再经 `race_pace.speed_after_acceleration()` 施加加速度。所以改比赛速度去改 `race-pace.gd`，不要改 `runner-control.gd`。

`pose/ground-playback.gd` 选择步态、转身、起跳、落地和蹲趴动作。`pose/stride-blend.gd` 把左右脚的支撑时刻对齐，walk、jog、run、sprint 的采样相位分别偏移 −0.15、+0.18、+0.18、+0.93 周。混合前先剥离每条步态的水平净位移。加速时把额外速度的 80% 用于延长步幅，上限取角色的冲刺步幅，剩余部分提高步频。每帧以实际位移除以当前步幅推进相位，躯干额外前倾最多 8°。

下蹲取 UniMate 动作的前 30 个帧间隔，骨盆下降量按髋踝高度差的 40% 计算。蹲行采用短步和交替支撑，趴下与起身共用一条腿部轨迹。每段下蹲用 0.35 秒，起身用 0.40 秒，净空不足时保持当前姿态。

### 7.4 姿态求解流水

`game/runner/pose/runner-pose.gd` 每帧按固定顺序工作：

1. **米制化**：以 facing 空间求 rest；`standing_span = (Head − Ankle).y`，超出 0.75–1.75 m 时整体 `scale *= 1.22/span`；
2. **骨架落位**：控制器给出胶囊位置，姿态系统在 facing 空间把骨架摆到胶囊里；
3. **足部射线**：从 `base + UP*0.34` 探到 `−0.40`，只认 `normal.y > 0.60` 的地板，`floor_y` 以 `1.65 × delta` 追随；
4. **足底目标**：`target = inv*base + UP*(boot_height + lift)`，并按脚掌前/后缘枢轴做滚转；
5. **两骨 IK（闭式，不迭代）**：`reach = clamp(|target − root|, |a−b|+0.001, a+b−0.001)`；`along = (a²−b²+reach²)/(2·reach)`；`joint = center + axis·along + bend·√(a²−along²)`；
6. **骨盆下压**：逐脚算 `vertical = √(max(0.08, available²−dx²−dz²))`，`reach_drop = clamp(shift.y − knee_y, 0, 0.18)`，指数 16 平滑；
7. **水平收脚**：支撑趾离地 <0.020 m 时，纠正量 `limit_length(0.055)`，以 0.48 m/s 收敛；
8. **手与手指**：攀爬时单侧手点横向偏移 0.11 m（树）或 0.16 m（墙），手高取肩高减 0.02 m，脚点基准高度 0.14 m；5 指 × 3 关节，curl 权重 0.56/1.0/0.72，指序缩放 `0.45 + 0.20·i`；
9. **裙与尾**：裙径向输出 clamp 到 −0.105…0.29 m、动作切换 0.19 s 淡入；尾巴 3 关节摆幅 4.5/11/20°（walk/jog/run），段权重 0.60/0.32/0.24、相位滞后 0.20/0.61/1.02。

接触权重 `support = smoothstep(0, 0.09, phase) × (1 − smoothstep(stance−0.09, stance+0.045, phase))`，再乘速度项；楼梯 ×0.72；`<0.001` 直接跳过。

### 7.5 攀爬与越障

| 系统 | 关键数值 |
| --- | --- |
| 墙面 | 胸点 +0.90 m 前探 0.76 m；法线倾角 ≤0.13（树 0.54）；`STANDOFF = 0.36`、`TRIM_DEPTH = 0.24`；爬 0.78 m/s、横移 0.62 m/s、加速度 4.8、接触周期位移 0.43 m，反向时沿原轨迹回收，停下时保持支撑点 |
| 檐口 | 距檐 ≤1.30 m 且按上切 WallLedge；`REACH = 1.59`，`deck − foot ≥ 0.46`、`rim − hang ≥ 0.44`；沿路径 1.30 m/s（加速 5.5），角落 0.13 m 用二次弧 |
| 梯子 | `RUNG_GAP = 0.235`、8 级平台 1.88 m；攀爬 0.76 m/s，接触点随实际高度切换，动作相位按攀爬速度及原始周期推进 |
| 翻越 | 高 0.28–0.83 m、深 ≤0.82 m、落点高差 ≤0.22 m、落点法线 y ≥ 0.79；时长 `clamp(across/speed + 0.26, 0.57, 0.83)` s；触发速度上限 1.44 m/s，冷却 0.36 s |
| 树干 | 碰撞体 3 m 高圆柱，加入 `climbable_trunks` 组；树上只接受 W/S |
| 踢球 | `actions/timed-action.gd` 管理触球时间窗，`actions/ball-kick.gd` 在脚趾距球 ≤ `半径 + 0.075` 时施加一次冲量 `direction × 3.0 + UP × 0.22` |
| 阻挡脱手 | 连续 0.45 s 无位移 |

## 8. 调参与验收

### 8.1 常用旋钮

| 想改 | 改这里 | 连锁影响 |
| --- | --- | --- |
| 角色整体比例/朝向 | 模型源文件 → `export_character_glb.py` → `--import` | 需重跑 §3.3 的 body rig 与动作库 |
| 步速 | `picks.json` 的 `speed` 或重新测窗口 | 影响比赛配速与 `check-character-motions` 的地面速断言 |
| 走路动画太慢 | `picks.json` 的 walk 窗口 | 必须同步重测 `speed` |
| 站立抖动 | `idle` 的 `loop_frames`、`IDLE_LOOP_JOIN` | 接缝混合变长 |
| 脚滑 | §7.4 第 6/7 步的阈值（`reach_drop`、0.055、0.48） | 影响楼梯与坡面 |
| 跳跃手感 | `runner-control.gd` 的 LOAD/速度、`coyote`/`buffer` | 影响二段跳条件 |
| 台阶/路缘 | `STEP_HEIGHT`、`STEP_EDGE_CLEARANCE` | 太大会把路缘当台阶 |
| 相机 | `runner.tscn` 的 SpringArm/相机 | 穿墙风险由探针半径控制 |
| 裙摆穿腿 | `runner-skirt.gd` 的 `offset_at` 与 clamp | 影响 10 片裙骨的外扩量 |
| 比赛速度 | `race-pace.gd` | 与角色步态无关，见 §7.3 |

### 8.2 检查脚本

```sh
# 程序化基线（不需要动作库）；--proxy 走代理
godot --headless --path . --fixed-fps 60 --script res://game/tests/runner/check-runner-movement.gd
godot --headless --path . --fixed-fps 60 --script res://game/tests/runner/check-runner-movement.gd -- "res://art/characters/<slug>.glb"
# 逐角色预览和攀爬接触测试
godot --path . --fixed-fps 60 --script res://game/tools/review-movement.gd -- special-week
godot --headless --path . --fixed-fps 60 --script res://game/tests/runner/check-climb-contacts.gd -- --full
# 动作库完整性与步速/步频
godot --headless --path . --fixed-fps 60 --script res://game/tests/runner/check-character-motions.gd -- 39 --full
# 39 个模型的切换
godot --headless --path . --fixed-fps 60 --script res://game/tests/runner/check-character-switching.gd -- 39
# 资产层校验
python3 tools/characters/verify_models.py
```

`check-runner-movement.gd` 是最有信息量的一条，关键阈值：

| 断言 | 阈值 |
| --- | --- |
| 循环接缝 | 关节角 `< 0.025 rad`、骨盆位移 `< 0.004 m` |
| 稳态步速 | 与 `gait_speed` 误差 `< 0.09 m/s` |
| 支撑脚滑动 | `< 0.075 m`（接触样本 ≥3） |
| 步长 / 躯干俯仰 | 0.20–1.45 m / −18°…+45° |
| 加速曲线 | 0.5 s 走完 25% 行程，误差 `< 0.05`；上限 5.1 ± 0.05 |
| 换步态 | 每帧 Δv `< 0.37`、相位跳变 `< 0.08` |
| 楼梯 | 落差 16.85 cm、终点 y ±0.04、单帧趾移 `< 0.10 m` |
| 跳 | 顶点 `> 0.8 m`、二段跳 vy `> 3.5` |
| 趴 | 胶囊 `< 0.70 m`、骨盆降 `> 0.45 m`、起身后高 `> 1.60 m` |

`check-character-motions.gd`：每个库 24 个动作、`period == (loop_frames[1]−loop_frames[0])/30`、地面速度误差 `< 0.10 m/s`、顶速误差 `< 0.05 m/s`、原动作关节角误差 `< 0.6°`（冲刺时另行调整腰、颈、手腕）。冲刺步幅增大超过 12%，两踝前后最大间距增加超过 3%，躯干平均前倾增加超过 6°。

### 8.3 排错

| 症状 | 先查 |
| --- | --- |
| 角色不动/动作不播 | 第一个 `Skeleton3D` 是不是身体骨架；GLB 路径是否被 Tab 菜单发现 |
| 动作在播但脚乱跑 | 24 关节名是否与 §3.1 一致；`picks.json` 的 `source` 是否存在 |
| 步频对但速度不对 | `speed_per_rig_unit` / `metres_per_unit`；窗口是否改过 |
| 悬空或陷地 | 踝点位置、`boot_height`、`standing_span` |
| 重定向后动作变形 | 标签是否被 `rig_preprocess` 改过；是否用了不同 seed/batch |
| 打包报 provenance 不符 | 是否用了旧目录或改过 `.npy`；重新生成 |
| 裙摆穿腿 | 是否重采样后拟合；只看计数不够，要看渲染 |

