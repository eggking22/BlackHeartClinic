# 模块化建筑资产 · 阶段一

墙高 **4 m**；地板 **1 × 1 m**；入口门框内净口 **2.20 × 2.50 m**。六类资产和三个墙段裁短变体均为独立 blend / GLB，不是固定尺寸整屋。

- `Architecture_Kit.blend`：静态拼接样本；可查看门、门框、墙角、重复地板。
- `Assets/Architecture/`：完整独立 Blender 4.5 工程。
- `Exports/Architecture/`：独立 GLB。
- `Textures/`：四张周期贴图；已打包进工程并嵌入导出。
- `Previews/`：单件及拼接预览。
- `Validation/architecture_manifest.json`：尺寸、命名、局部碰撞及接口数据。
- `Validation/blender_assets_qa.txt`、`godot_assets_qa.txt`：验证报告。

完整规格、现有项目分析、阶段职责、运行命令和后续设计见 [模块化诊所设计](../../docs/modular-clinic-design.md)。完整源代码在 `../../tools/build_modular_architecture.py`、`../../tools/verify_modular_architecture.py` 和 `../../godot/tests/modular_assets.gd`。

当前尚未实现 6 × 4 自动建房、买地、家具自由摆放或布局保存；它们分别属于后续阶段。原房屋和家具工程保持原样。
