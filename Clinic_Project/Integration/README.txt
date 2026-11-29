诊所与街道整合 · 第一轮验收

打开：打开诊所街道总装.cmd
总装：Clinic_Street_Integrated.blend
导出：Exports/Clinic_Street_Integrated.glb（诊所及已有街道）
      Exports/Clinic_Integrated.glb（仅诊所）
独立资产：Assets/<资产名>/<资产名>.blend；对应 GLB 在 Exports。

本轮完成
初始诊所 6 × 4 m，室内净高 4 m；原有 60 m 街道未改动。
北侧入口中心 Blender 坐标 (1.5, 0, 0)，门框净开口 2.20 × 2.50 m。
原有四件家具重新布置，保留门铰链、柜门、抽屉和医生椅旋转结构。
新增透光木框窗、绿色雨棚、社区诊所招牌、墙面收边、落水管、齐平门槛。
24 块独立天花板模块及屋面模块，附简单双管灯具。

编辑方式
Clinic_Ceiling 集合：天花板、室内顶角线、灯具，可单独隐藏。
Clinic_Roof 集合：屋面及屋檐收边；查看俯视布局时与天花板一同隐藏。
Clinic_Lighting 集合：Blender 预览灯光，不包含在视觉 GLB 中。
Clinic_CollisionDesign 集合：默认隐藏的简化碰撞设计辅助框。
碰撞框不是已经启用的 Godot 碰撞；具体父节点、尺寸和动态标记见
Validation/integration_manifest.json。门扇碰撞框隶属于各自铰链。
默认总装和导出的门是关闭的。开门通行预览单独渲染，不改变保存状态。
Clinic_Layout_Cutaway.png 为隐藏局部墙壁与屋顶的展示图；保存的建筑完整。

验证
Validation/milestone1_qa.txt 包含原生文件、GLB、尺寸和几何通路检查结果。
医生椅后方按碰撞范围净距 1.07 m，桌右侧主通道 2.78 m。
按直径 0.50 m、高 1.80 m 的人物包络验证起身出口到人行道路线。
门扇向内开启 0—100° 与家具不重叠。

尚待后续轮次
第二轮：街道两侧背景建筑、尽头遮挡、外围地面和远景；目前仍可看到环境空白。
第三轮：Godot 中实际玩家行走、门交互、区域边界、碰撞及全视角检查。
本轮不修改现有游戏主场景，不覆盖旧版 10 × 8 m 诊所或街道 Stage1—Stage3。

重建（项目根目录，Blender 4.5）
tools/build_clinic_street_integration.py
独立文件启动场景整理：tools/finalize_clinic_integration_assets.py
检验：tools/verify_clinic_street_integration.py
