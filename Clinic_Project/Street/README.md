# 老城区街道 · 基础与背景商铺

基础街道已延长至 60 m，完成三家背景商铺及第三阶段独立街道设施。车辆和诊所外立面尚未制作。

## 尺寸和坐标

- 可见长度：60 m，X=-30..30。
- Blender Z 向上、+Y 向北；Godot 转换为 (X,Z,-Y)。诊所在街道南侧。
- 诊所侧人行道：Y=0.15..2.15，宽 2 m，顶面 Z=0。
- 机动车道：Y=2.15..8.15，净宽 6 m，顶面 Z=-0.15；中心虚线 Y=5.15，两侧各 3 m。
- 对面人行道：Y=8.15..10.15，宽 2 m，顶面 Z=0。
- 路沿石在两侧人行道边缘，顶面 Z=0.01，避免与砖面重合；路面至路沿顶高差 0.16 m。
- 既有模块诊所入口保持 Blender (1.5,0,0)，净口 2.20 × 2.50 m。Y=0..0.15 是既有外墙厚度区域，门槛与人行道的最终连接在第四阶段完成。

## 资产与文件

| 独立资产 | 尺寸 / 用途 | 原点 |
|---|---|---|
| RoadSegment | 2 × 6 × 0.15 m，30 段组成道路 | 顶面中心 |
| SidewalkTile | 1 × 1 × 0.15 m，纹理内含四块旧砖 | 顶面中心 |
| CurbStone | 1 × 0.15 × 0.16 m | 底面中心 |
| RoadMarking | 1.5 × 0.08 m，褪色虚线 | 路面中心 |
| RoadWear | 少量修补面及细裂纹，共七处实例 | 路面中心 |

各资产在 `Assets/Street/<名称>/<名称>.blend`，独立 GLB 在 `Exports/Street/`。总装为 `Street_Stage1.blend` 与 `Exports/Street_Stage1.glb`。总装没有 Join 成单个网格，可重复模块共享 mesh 数据。所有源文件使用 Blender 4.5.17、米制；贴图打包进 blend 和 GLB。

`Previews/Street_Overview.png` 是整体预览，`Street_SurfaceDetail.png` 是路面近景。`Validation/street_manifest.json` 保存模块尺寸、实例位置、入口锚点、分区和碰撞建议；`stage1_qa.txt` 为本阶段模型及文件检查报告。

## 后续碰撞预留

manifest 给出道路、两条人行道及两条路沿的简化碰撞盒；另外给出靠车道一侧及街道左右两端的玩家限制边界。实际 Godot 角色连接与边界验证在第五阶段进行，当前不能声称已实现玩家禁止进入车道。

最终玩家活动区是诊所内部与诊所侧人行道，不能进入车道、对面人行道及商铺。后续商铺须使用封闭背景模型和完整阻挡，不创建可进入室内。当前空的人行道保留完整宽度，之后摆设也必须留出可走通道。

## 重建和验证

完整生成代码：`../../tools/build_street_stage1.py`；检查代码：`../../tools/verify_street_stage1.py`（相对于项目根应位于 E:/BlackHeartClinic/tools）。在项目根运行：

```powershell
. .\tools\Environment.ps1
& E:\software\blender-4.5.17-windows-x64\blender.exe -b --factory-startup --python tools\build_street_stage1.py
& E:\software\blender-4.5.17-windows-x64\blender.exe -b --factory-startup --python tools\verify_street_stage1.py
```

验证范围：原生文件、独立命名、旋转缩放、贴图打包/拼接、GLB 容器、60/6/2 m 实际尺寸、拼缝、高差和入口锚点。Godot 实际导入及玩家物理测试留到第五阶段。

## 第二阶段：背景商铺

三家店面位于对面人行道后方 Y=10.15，分别以 X=-6、0、6 为中心，连续占据中段 18 m。延长街道未同步拉伸店面，两端保持空间供后续阶段布置。

| 资产 | 建筑宽 × 深 × 高 | 特点 |
|---|---|---|
| GroceryStoreFacade | 6 × 5 × 3.8 m | 邻里杂货、褪色木招牌、货架商品、门口两只纸箱 |
| RestaurantFacade | 6 × 5 × 4.4 m | 家常小馆、红褐墙面、条纹遮阳棚、桌椅展示 |
| BarberShopFacade | 6 × 5 × 4.05 m | 老街理发、灰绿立面、条纹灯柱、理发椅与镜面展示 |

每家均只有封闭背景体块、0.6 m 深的橱窗展示区和关闭门扇，没有可进入的室内。独立原点位于正面底边中心，局部 -Y 朝街道。碰撞清单为覆盖建筑全部体积的简化阻挡盒，实际玩家阻挡在第五阶段接入。

独立工程在 `Assets/Shops/<名称>/<名称>.blend`，独立 GLB 在 `Exports/Shops/`。总装为 `Street_Stage2.blend` / `Exports/Street_Stage2.glb`，基础街道仍单独保留在 `Street_Stage1.blend`。

预览：`Previews/Shops_Row.png`、`Street_60m_Shops.png` 和三家单独店面图。尺寸、摆放及碰撞数据在 `Validation/shops_manifest.json`，检查报告为 `stage2_qa.txt`。

完整代码：`../../tools/build_street_shops.py` 与 `../../tools/verify_street_shops.py`。使用与基础街道相同的 Blender 后台命令执行这两个脚本即可重建和检查。重建总装前先生成最新基础街道；不要覆盖手工修改未另存的版本。

## 第三阶段：街道设施

独立资产包括 StreetLamp、TrashBin、Bench、Plant、Tree、BulletinBoard、UtilityPole、SignBoard、Poster、CardboardBoxes。分别保存到 `Assets/StreetProps/<名称>/<名称>.blend`，独立 GLB 在 `Exports/StreetProps/`。树木使用低面数树冠，花盆、垃圾桶、木椅、公告栏及路牌均为独立底部原点模型。路灯只有灯罩的弱自发光材质，实际夜间照明尚未接入。

总装为 `Street_Stage3.blend` / `Exports/Street_Stage3.glb`。原第二阶段总装仍保留。电线是单独的 StreetCables 层级，架设于电线杆之间，不与街道或其他家具合并。

实例数量与摆放、尺寸和碰撞数据在 `Validation/props_manifest.json`。诊所侧 Y=0.15..1.45 保留 **1.30 m** 连续净通道；入口前 X=-0.2..3.2、Y=0..2.15 不摆放道具。树冠及灯臂在头顶高度以上，电线实体最低点高于 4.8 m。叶片不使用复杂网格碰撞，树坑和树干使用简化盒。

检查报告 `Validation/stage3_qa.txt` 验证独立原点、变换、GLB 名称、地面通道、入口净空、道具碰撞包围盒不互相穿插以及电线高度。这里是几何及元数据检查；真实玩家行走、道路禁入、场景边界和商铺阻挡仍在第五阶段接入 Godot。

完整代码为 `../../tools/build_street_props.py` 和 `../../tools/verify_street_props.py`，用同一 Blender 4.5 后台命令执行。前者读取已确认的 `Street_Stage2.blend`，因此不会重新制作诊所或覆盖前两阶段源资产。

预览：`Previews/Street_Props_Overview.png` 全景、`Street_Props_Center.png` 中段、`Street_Props_Detail.png` 道具近景。

下一阶段等待确认后制作诊所招牌、绿色雨棚及门口连接，复用既有诊所门框和玻璃门。
