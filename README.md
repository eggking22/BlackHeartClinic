# 黑心诊所模拟器 Godot 迁移版

本工程把原 React 客户端替换为 Godot 原生客户端，保留 Scala 规则后端和 PostgreSQL。Blender 提供可编辑诊室源文件，Godot 使用导出的 GLB。

## 使用

- 双击 `启动完整游戏.cmd`：启动 E 盘数据库、本地后端和游戏。
- 双击 `打开Godot.cmd`：进入 Godot 编辑器。
- 双击 `打开Blender.cmd`：编辑诊室。
- 双击 `停止游戏服务.cmd`：退出游戏后停止本工程后台服务，释放内存。
- `开始游戏.cmd` 仅打开客户端，服务已启动时使用。

新建游戏保留已有存档；载入页支持读取和二次确认删除。操作实时保存到迁移数据库。文字问诊仍使用原项目的 AI 配置。配置保存在 `backend/.env`，不要分享此文件或将其提交到版本库。

## 目录与数据

| 目录 | 用途 |
|---|---|
| godot | 原生游戏工程、UI、HTTP 适配器、GLB |
| art/blender/clinic.blend | 可编辑的低多边形诊室 |
| backend | 原项目后端源码及疾病目录 |
| runtime/db | 新数据库，端口 55432 |
| runtime/logs | Godot、Blender、后端与数据库日志 |
| runtime/coursier、runtime/sbt | E 盘构建缓存 |
| runtime/temp、runtime/appdata、runtime/localappdata | 启动脚本定向的临时文件和配置 |
| backups/original-clinic.dump | 原数据库的迁移快照 |

后端地址为 `http://127.0.0.1:18080`，健康检查为 `/api/health`。新数据库与原 5432 端口数据库相互独立，不同步后续修改。

目前 PostgreSQL 复用 `D:\program files(D)\postgresql\bin` 的程序，只把新的数据库和日志写入 E 盘；Java 复用现有安装，不重新在 C 盘安装软件。

通过这里的启动脚本运行，可把本工程可配置的缓存和用户数据留在 E 盘。Godot 软件目录已启用 `_sc_` 自包含模式，Blender 已建立 `portable` 目录。Java 复用本机安装，只读取程序文件。系统和驱动自身的写入不属于项目能完全控制的范围。

## 已迁移的流程

主菜单、新建与载入、删除确认、3D 诊室、文字 AI 问诊、处方购物清单、离场结算、药房采购、护士与保安招聘、康复回访、限时医闹、日结算、历史流水、成就目录、未完成接诊恢复。

所有现金、库存、声誉规则继续由后端决定。客户端会锁定请求中的操作按钮，不自动重试有副作用的请求；超时后请先刷新确认结果。原始版本的数值与疾病目录保持不变。

## 当前边界

- 这是能连接真实数据的第一阶段迁移版，还没有把经营规则改写成纯 GDScript 单机架构。
- 诊室是可编辑原型，患者目前用占位角色；完整人物建模、表情和动画仍待后续制作。
- 原项目未完成的 ASR/TTS、扩建、季节及完整长期成就，本次未伪装成已实现功能。
- 暂未制作独立安装包，直接通过现有 Godot 运行。
- 医闹计时与原 Web 版一致，恢复事件时重新计时；若未来需要防止退出刷新计时，应把截止时间持久化到后端。
- 旧后端用 `bankrupt` 同时表示部分终局停业状态，客户端统一显示经营结束，未擅自重定义规则。

## 开发与验证

谈话对象与接诊流程的职责划分、文件去留及旧存档兼容规则，见 [谈话模型重构](docs/consultation-refactor.md)。

```powershell
& E:\BlackHeartClinic\tools\Build-Backend.ps1
& E:\BlackHeartClinic\tools\Start-Game.ps1 -Check
& E:\BlackHeartClinic\tools\Test-Game.ps1
```

`godot/tests/integration.gd` 使用一次性测试存档验证采购、招聘、日结、重新载入和删除；带 `--ai` 会额外调用真实 AI 验证问诊、售药和纠纷。只针对新数据库运行，避免污染旧档。

修改 Blender 场景后导出 GLB 到 `godot/assets/clinic.glb`，Godot 自动重新导入。`tools/build_clinic.py` 是原型生成器：重新运行会覆盖诊室源文件，因此手工美术迭代后应另存版本，或直接从 Blender 导出。

Godot 数据目录依据：https://docs.godotengine.org/en/stable/tutorials/io/data_paths.html

Blender 便携配置依据：https://docs.blender.org/manual/en/latest/advanced/blender_directory_layout.html

## 本次验证记录

2026-11-21：212 个后端源文件编译成功；Godot 无界面启动与 GLB 导入通过，主菜单已截图检查。独立临时存档验证了采购、招聘、真实 AI 开场和回复、结束问诊、医闹处理、日结、次日载入、成就查询和删除。另一次售药测试确认库存恰好扣除一份，销售流水恰好写入一次。主要 UI 页面加载测试通过。

迁移后核对：原库与新库均为 2 个存档、60 个疾病、59 个药品；所有测试档已删除。原数据库未改动。本次没有运行旧项目的全量测试套件，也没有声称未开发功能已经完成。

2026-11-22：完成上次中断的后台服务关闭，停止脚本支持重复执行，并处理 Java 启动器与实际 JVM 的不同进程编号。完成开发后可运行“停止游戏服务.cmd”释放本工程后台资源。

2026-11-27：完成谈话对象重构及 Godot 接口适配。后端编译成功，ConsultationRefactorSuite、ConversationRulesSuite、PromptManagerSuite 共 8 项测试通过，覆盖纯谈话字段、派生消息数、零收入重复结算、病例关闭及回访日期读写。Godot 真实 AI 集成测试与 UI 加载测试通过，临时存档已删除。未运行旧项目全量测试。旧数据库列作为兼容存储保留，具体边界见重构说明。

2026-11-27 后续数据库更新：经授权清空迁移版全部 3 个存档，保留 60 个疾病、59 个药品等基础数据；完成 consultations、patient_visits、consultation_outcomes、follow_up_records 物理表拆分，旧兼容列已删除。扩展后的 8 项针对性测试、Godot 非 AI 集成与 UI 测试通过。真实 AI 测试两次遇到话术格式错误/空回复，本阶段完整 AI 流程未通过；临时档已清理。清档前备份保存在 backups/before-physical-split-20261127-163909.dump，D 盘原库未改动。正常启动不会再次清档。

## 2026-12-01 测试家具

已用 Blender 生成 12 件独立、模块化家具：`art/blender/test_furniture/*.blend` 为源文件，`Collection.blend` / `Collection.png` 为总览，`godot/assets/test_furniture/*.glb` 为游戏资源，`catalog.json` 保存尺寸、面积、装饰、声誉、建议售价及座位数。运行 `tools/build_test_furniture.py` 可重新生成此批资源（会覆盖此目录下的生成资源）。本次使用本机 Blender 5.3；模型不依赖外部贴图。

进入 3D 诊所后按 F 打开家具列表。测试家具各一件免费进入仓库，不占用初始 24 m² 房间；旧存档缺少这些家具时同样补齐到仓库。选择家具后移动鼠标预览、R 旋转 90°、左键确认、Esc 取消，选中后按 Del 或点击收纳按钮。再次选择已摆家具即可移动。原有四件接诊必需家具维持现有摆放，不开放收纳。大组合按一个单位占地，使用空间包含在声明占地内，16 个 `SeatAnchor_*` 节点供后续排队患者使用，本次不自动安排患者坐到新座位。

后端根据合法占地、入口避让及重叠检查计算收益：同类有效摆放第一件 100%、第二件 50%、其后 0%；装饰每点增加原有小费 1%，最多 50%，零小费仍为零；家具声誉最多 +10，最终声誉最多 100。家具收益是派生值，永久声誉单独保留，收纳撤销收益。小费以原小费先保留两位小数再应用倍率。家具声誉用于当前患者生成和医闹概率计算；HUD 分别展示装饰度、小费倍率、家具声誉与有效总声誉。建议售价暂作为目录信息，本次没有增加买卖接口。

仓库状态随世界存档保存；旧家具记录缺少 `stored` 字段时按已摆放读取。连续操作遇到进行中的保存会再排一次保存，避免最后一次收纳被跳过。未手工批量改写现有存档。

验证：Blender 构建检查 12 件模型全部位于声明占地内；Godot `test_furniture.gd` 和 `placement_qa.gd` 通过（测试场景禁用玩家存档读写）；Scala `FurnitureRulesSuite`、`FurniturePersistenceSuite`、`ConsultationRefactorSuite` 共 8 项通过。数据库验证明确使用 E 盘 55432 端口，临时数据在事务结束时回滚，覆盖真实小费入账、重复结算及摆放/收纳不增加永久声誉。

收尾验收补充：真实 HTTP 测试发现并修复首次读取世界时尝试写只读连接的问题。`tools/Test-TestFurniture.ps1` 使用临时存档验证首次加载、12 件入库、摆放收益、基础声誉保持、收纳撤销、重载保存，结束后删除临时档；已在独立 18081 端口后端通过。Godot 实际渲染的仓库页面已检查。
