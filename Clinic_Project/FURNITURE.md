# 家具交付与验收

当前范围：房间、药柜、办公桌、医生转椅、患者木椅。室内净尺寸 **10 × 8 × 4 m**，门洞 **2.20 × 2.50 m**。门扇及门框尚未制作；不含药品、电脑、病历或其他道具。

## 打开与文件

- `打开总装配.cmd`：Blender 4.5.17 打开 `Clinic_Main.blend`。
- `打开家具测试.cmd`：独立 Godot 模型验收场景，无需后端。
- `Assets/MedicineCabinet/MedicineCabinet.blend`：药柜。
- `Assets/DoctorDesk/DoctorDesk.blend`：办公桌。
- `Assets/Chair/DoctorChair.blend`、`PatientChair.blend`：两把椅子。
- `Exports/`：各资产独立 GLB 和 `Clinic_Main.glb` 总装配。导出排除展示用摄像机和灯光。
- `Previews/`：各资产预览、`Clinic_Assembled.png` 总装、`Furniture_Closeup.png` 桌椅近景、`Godot_Furnished.png` 实机截图。
- `Validation/furniture_manifest.json`：实测尺寸、节点、几何统计、布局、碰撞参数。
- `Validation/furniture_godot_qa.txt`、`blender_portability.txt`：Godot 和 Blender 验证结果。

## 尺寸与结构

| 资产 | 宽 × 深 × 高（米） | 结构 |
|---|---|---|
| MedicineCabinet | 1.20 × 0.40 × 1.80 | 木柜体、两扇玻璃柜门、三层独立隔板 |
| DoctorDesk | 1.60 × 0.80 × 0.75 | 左右各三个独立抽屉、绿色嵌板、空桌面 |
| DoctorChair | 约 0.66 × 0.67 × 1.04 | 五爪脚轮底座、独立转椅上部、坐姿和起身锚点 |
| PatientChair | 0.48 × 0.46 × 0.91 | 固定木椅、坐姿锚点 |

Blender 使用米，Z 向上，+Y 为北。Godot Y 向上，北为 -Z。独立家具根节点位于底部中心，局部前方为 Blender -Y / Godot +Z，网格旋转和缩放已应用。活动部件原点位于铰链或转轴，抽屉以独立节点沿局部 -Y 滑动。

## 活动结构与预留

- `MedicineCabinet_Hinge_Left/Right`：局部 Z 铰链，向外旋转 -100° / +100°；玻璃随门框运动。
- `MedicineCabinet_Storage_1/2/3`：三个隔板上方的药品摆放定位点。
- `DoctorDesk_Drawer_Left_1..3` / `Right_1..3`：有底和侧壁的抽屉，滑动距离 0.28 m。
- `DoctorDesk_WorkSurface`：桌面摆放定位点。
- `DoctorChair_Swivel`：上部独立旋转，底座固定。
- `DoctorChair_SeatAnchor`、`DoctorChair_ExitAnchor`、`PatientChair_SeatAnchor`：后续坐下/起身定位点，尚未接入正式角色动画。

测试中 WASD 移动，鼠标转向，Esc 释放鼠标，C 隐藏天花板；数字 1 切换柜门，2 切换抽屉，3 转动医生椅。活动演示只检验模型层级，碰撞包围体保持关闭姿态；正式交互需加入活动部件随动碰撞及角色状态切换。

## 布局与碰撞

Blender 位置：药柜 (-4.75, 0.65, 0)，朝东；桌子 (-0.3, -0.5, 0)，朝南；医生椅 (-0.3, -1.4, 0)，朝北；患者椅 (-0.3, 0.4, 0)，朝南。

医生椅实际最南端到南侧踢脚线约 **2.24 m**，桌右侧到东侧踢脚线约 **4.48 m**。药柜正面预留 **1.2 × 1.4 m** 交互区域。验证包含医生椅后方、主通道移动及柜桌椅碰撞。

Godot 场景根据 manifest 创建 8 个房屋盒碰撞、1 个柜体盒碰撞、4 个桌体分块碰撞及两把椅子的包围盒。桌子未用整块碰撞填满腿部空间。GLB 是可视模型，碰撞配置随 manifest 和测试场景一起交付。

家具合计约 5512 个三角面、18 个网格，复用 6 种材质与 1 张 512² 木纹贴图；房屋另有 216 个三角面、18 个网格。静态零件按刚体合并，活动节点独立。贴图打包进 blend 和 GLB。

## 重建与验证

依次用 Blender 后台运行 `../tools/build_room_stage1.py`、`../tools/build_clinic_furniture.py`、`../tools/verify_furniture_blends.py`。最后一步检查独立工程并保存为普通交互式 Blender 文件，同时生成家具组合预览。脚本会覆盖生成资产，手工修改请先另存。已有家具时，房屋脚本不覆盖总装配；重建房屋后再运行家具脚本更新总装。

PowerShell 运行 `../tools/Test-ClinicFurniture.ps1` 验证，加 `-Preview` 生成实机截图，加 `-Play` 打开交互验收场景。正式游戏入口和旧 `clinic.glb` 未替换，当前交付为独立资产及验收场景。
