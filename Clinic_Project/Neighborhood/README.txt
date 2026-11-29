黑心社区诊所 · 街区建模与第三轮 Godot 验收

直接试玩：试玩诊所与街道.cmd
最新参考图风格版：Clinic_Neighborhood_Reference.blend；对应导出 Exports/Clinic_Neighborhood_Reference.glb。
试玩入口现在载入参考风格版，原 Clinic_Neighborhood.blend 保留用于回退。
本轮增加平屋顶、局部二层阳台、屋顶水箱和花槽、条纹雨棚、暖色上层窗与更饱满的树冠。
新增静态细节按所属建筑或树木合并为 52 组，保留原资产根节点和碰撞资料。
操作：WASD 移动；鼠标观察；靠近并看向入口后按 E 开关门。
Shift 快走；Esc 释放鼠标；单击窗口重新捕获鼠标；R 返回诊室。
当前可横穿机动车道，在两侧人行道活动，并靠近对面居民楼和商铺。
两侧路沿可直接步行上下，无需跳跃；建筑内部仍不开放。
这是独立验收场景，不依赖后端；原有经营主场景与存档不变。

打开：打开完整社区街景.cmd
总装工程：Clinic_Neighborhood.blend
完整场景：Exports/Clinic_Neighborhood.glb
仅新增背景：Exports/Neighborhood_Background.glb
独立模型：Assets/<名称>/<名称>.blend；对应 GLB 在 Exports 中。
天空参数：Exports/sky_environment.json（GLB 不携带 Blender World 天空设置）。

完成内容
保留原有 6 × 4 × 4 m 诊所、60 m 主街、三家商铺与原有家具、街道设施。
补充连续低层住宅、卷帘门修鞋店、旧院门、屋顶远景和少量远景树木。
道路两端增加视觉延伸与北向转角，转角外侧和后方以建筑围合。
补齐外围地面、人行道延伸与路沿，增加简化低多边形云朵和天空预览。
背景建筑均为关闭的不可进入环境模型；没有完整可进入室内。

范围说明
60 m 仍是预定玩家活动主街长度（X=-30..30）。两端延伸只是视觉背景。
已按最新要求移除道路入口限制，保留跨越整条街道宽度的两端边界与建筑实体碰撞。
68 项真实物理/交互检查及 6 项窗口输入检查通过，并输出 8 张 Godot 画面。
天空和正常抬头可见的开阔天空属于设计的一部分；没有用天空球假冒地面遮挡。

集合划分
Background_North：对面原有商铺两侧的背景建筑。
Background_Corners：两端转角围合建筑。
Background_ReplaceOnExpansion：位于未来可购买地块上的南侧、后方及部分转角背景。
Background_Distant：北侧远景建筑与树木。
Street_VisualExtensions：主街两端的道路、人行道与路沿。
Environment_Ground：外围地面及邻接建筑门前铺地。
Environment_SkyDetails：云朵；天空渐变保存在 Blender World 中。

后续扩建
replace_on_expansion 标记和 occupied_plot_bounds_blender 占地数据已保留到 GLB。
这是建模数据预留，自动替换逻辑尚未实现。
后续购买地块时，凡与背景占地相交，应替换整个背景根节点，不注册为永久诊所墙体。
新购地块及玩家家具应继续由诊所地块系统维护，不能由背景建筑反推可购买区域。

检查与预览
Validation/milestone2_qa.txt：最终检查报告。
Validation/sightline_samples.json：19,008 条视线抽样，包含抽样范围与检测方法。
Previews：诊所邻接立面、门内向外、人行道左右、两端和全景预览。
原第一轮工程保存在 Clinic_Project/Integration，未覆盖。

重建：tools/build_clinic_neighborhood.py
验证：tools/verify_clinic_neighborhood.py
第三轮实现与复验
场景：godot/tests/clinic_neighborhood.tscn
场景与控制：godot/tests/clinic_neighborhood.gd
物理验收：godot/tests/neighborhood_qa.gd
模型和碰撞资料副本：godot/assets/neighborhood
从项目根目录运行 tools/Test-ClinicNeighborhood.ps1 可复验实际碰撞。
加 -InputQA 检查有窗口时的键鼠输入；加 -Preview 输出游戏截图；加 -Play 直接试玩。

碰撞与交互
玩家直径 0.50 m、高 1.80 m、视线高 1.65 m；行走 2.4 m/s、快走 3.6 m/s。
地面、墙壁、独立天花板、家具、街道设施、背景商铺均采用简化碰撞。
机动车道与两侧人行道均可通行；街道两端仍为实体活动边界，不能斜向绕出场景。
两侧路沿各有 0.35 m 宽的斜面碰撞过渡，沿用原路沿外观，让玩家平顺跨越 0.16 m 高差。
建筑与外围底板的碰撞统一读取资产清单，修复 glTF 附加资料未直接映射到 Godot 节点导致的漏接。
居民楼和商铺使用实体建筑碰撞，门窗和建筑接缝不可穿入；外围底板也已接入物理世界。
北侧双扇门分别保留门轴和跟随门扇移动的碰撞体，支持 0—100° 开合。
运行场景将门扇安装位置向室内侧移动 0.105 m，避免门轴位于门框厚度中间造成开门穿框。
这是 Godot 实例的安装修正；原 Blender 工程、GLB 与诊所入口世界位置未改动。
开门、关门期间若玩家挡住门扇，门会暂停；玩家离开后自动继续。
家具保持原位；现已加入 Quaternius 路人及 T 键两把椅子的坐姿测试。未新增家具摆放、扩建购买或保存系统。

光照与性能
保留项目原有 Compatibility 渲染方式，使用程序天空、暖色日光和两盏向下的室内灯。
太阳保留阴影；室内宽角灯不投阴影，以减少平面墙面上的阴影条纹和实时开销。
模型共约 6.8 万三角面；场景采用 348 个简化物理体。
此处为模型/物理复杂度记录，不代表已经测量所有目标设备的帧率。

第三轮记录
Validation/godot_neighborhood_qa.txt：68 项实际物理与交互检查。
其中包含多处横穿往返、两侧人行道与道路沿线行走、居民楼和商铺接缝阻挡，
以及 1,190 个地面支撑采样（0 缺口），44 个背景建筑/底板的实际碰撞检查（0 缺失）。
Validation/godot_neighborhood_input_qa.txt：6 项窗口渲染后端和键鼠输入检查，含按键横穿与返回。
Previews/Godot_*.png：室内、门内向外、人行道、诊所外立面、街道东西两端、对面人行道与居民楼近景。

路人操作：N 重播路线；T 切换医生椅坐姿、患者椅坐姿、返回街道。
详见 ../Characters/Quaternius/STATUS.txt。

