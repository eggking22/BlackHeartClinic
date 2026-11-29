# 谈话模型重构

Consultation 现在只有 id、patientId、emotion、dialogueHistory、day。day 是创建时的游戏日；没有 caseId、状态、持久化计数、结算标记、收入、声誉变化或回访标记。谈话按不可变内容快照使用，追加消息后重新读取。

PatientVisit 归属 patient 模块，组合 Consultation、caseId、VisitState、可选 ConsultationOutcome 和可选 FollowUpRecord。病例关联仍然唯一、明确，不使用“患者最近病例”替代准确关联。

ConsultationOutcome 记录结算日、现金和声誉变化、治疗匹配评价。即使没有售药收入，也会保存结果，保证结算不会重复执行。FollowUpRecord 记录回访日。

ConsultationStatus 已删除，接诊过程改用 patient/objects/VisitState。这个状态不会出现在谈话对象或开始、回复、结束响应中。流程状态仍必须持久化，才能在退出后继续问诊，并拒绝已结束接诊上的追加操作。

ConsultationSnapshot 移到 game/objects，作为读取存档的组合结果：consultation、active、patientCase、playerTextAnalyses、prescriptionItems、outcome、followUp。Godot 通过 active 恢复当前接诊。ConsultationEndReason 移到 objects/apiTypes，继续表达这次操作为何结束。

保留 DialogueMessage、PatientCase、CaseStatus、CaseSymptom、PrescriptionItem、TreatmentEvaluation 和 AI 的态度、意图、动作枚举：这些对象各有业务用途，不以任意字符串取代有限值校验。

## 数据库结构

2026-11-27 经用户授权清空迁移数据库的全部 3 个存档，并完成物理表拆分，替代此前保留旧列的兼容实现。60 个疾病与 59 个药品等基础目录数据保留。

| 表 | 保存内容 |
|---|---|
| consultations | id、patient_id、emotion、day |
| dialogue_messages | 按 consultation_id 关联的单条消息 |
| patient_visits | consultation_id、case_id、state |
| consultation_outcomes | consultation_id、结算日、现金及声誉变化、治疗评价 |
| follow_up_records | consultation_id、回访日 |

患者到谈话是一对多；每次谈话对应一条接诊流程记录，最多一条结算结果和一条回访记录。病例只由 patient_visits 关联。游戏归属通过 patients.game_id 查询，不在谈话表中重复存储。ConsultationTable 负责跨表组合 PatientVisit，调用者继续使用事务连接完成原子读写。

已物理删除 consultations 的 case_id、status、dialogue_count、settled、closed_day、follow_up_completed、follow_up_day、收入/声誉/治疗评价及 game_id 列。结算与回访是否完成由关联记录是否存在判断；消息数从消息集合计算，玩家回合数只统计 player 消息。重复回访标记保留首次回访日期。

主键保证每次接诊最多一个结果和一个回访；外键保证回访必须关联已存在的结果。删除游戏存档会级联删除患者、病例、谈话、接诊、消息、结算和回访。正常初始化只创建缺失结构，绝不清空存档；重置脚本 tools/migrations/20261127-reset-consultations.sql 限定 E 盘数据库及 55432 端口，且新结构下拒绝再次清档。

重构前源码保存在 backups/refactor-v1；清档前最新备份为 backups/before-physical-split-20261127-163909.dump。旧备份仍含旧表结构，不应直接覆盖新库供新版后端使用。D 盘原 Web 项目和原数据库未修改。

## 验证

对象重构阶段（物理表拆分前）：后端编译及 8 项针对性测试通过；Godot 真实 AI 集成测试和 UI 页面加载测试通过。

2026-11-27 物理表拆分后：后端编译成功，ConsultationRefactorSuite、ConversationRulesSuite、PromptManagerSuite 共 8 项测试通过。覆盖纯谈话字段、真实数据库列集合、消息计数、零收入重复结算、病例关闭、谈话日期不变、回访记录创建/更新/读取与筛选、重复回访保留首次日期、已有数据上重复初始化、整局删除后的级联清理及延迟外键校验。测试事务自动回滚。

Godot 非 AI 集成测试及 UI 页面加载通过；真实 AI 集成测试两次分别遇到外部话术格式错误和 TokenHub 无可用文本，完整 AI 流程本阶段未通过，未更改 AI 调用逻辑来掩盖异常。所有临时存档已删除。未运行旧项目全量测试套件。
