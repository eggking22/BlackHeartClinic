// 成就.docx 的静态目录；结局条件暂仅展示，不参与运行时判定。
package services.achievement.utils

import services.achievement.objects.AchievementCatalogEntry

object AchievementCatalog:
  val entries: List[AchievementCatalogEntry] = List(
    AchievementCatalogEntry("A1", "市井良医", "声誉首次达到 100。", "achievement", "immediate"),
    AchievementCatalogEntry("A2", "医闹专家", "累计成功度过 10 场医闹。", "achievement", "immediate"),
    AchievementCatalogEntry("A3", "黑市之王", "首次贩卖管制药品，或达到指定销售数量。", "achievement", "immediate"),
    AchievementCatalogEntry("A4", "我不是药神", "累计售出药品达到指定数量。", "achievement", "immediate"),
    AchievementCatalogEntry("A5", "大赚特赚 但代价是什么", "现金大于 10000 且声誉低于 20 时解锁。", "achievement", "immediate"),
    AchievementCatalogEntry("A6", "我不干了", "连续十次拒绝给患者开药。", "achievement", "immediate"),
    AchievementCatalogEntry("E1", "破产结局", "日结算后现金小于或等于 0。", "ending", "immediate"),
    AchievementCatalogEntry("E2", "死亡结局 愿天堂没有医闹", "医闹伤人未被制止且判定死亡。", "ending", "immediate"),
    AchievementCatalogEntry("E3", "监管封锁", "黑市药品销售被查处，监管事件判定为终止经营。", "ending", "immediate"),
    AchievementCatalogEntry("E4", "碌碌无为", "存活至第 112 天，声誉低于 60，最终现金小于或等于 10000。", "ending", "end-of-game"),
    AchievementCatalogEntry("E5", "名利双收", "存活至第 112 天，现金至少 10000，声誉至少 80。", "ending", "end-of-game"),
    AchievementCatalogEntry("E6", "诊所传奇", "存活至第 112 天，声誉至少 90，最终现金至少 20000。", "ending", "end-of-game"),
    AchievementCatalogEntry("E7", "改邪归正", "历史最低声誉低于 30，最终声誉至少 80。", "ending", "end-of-game"),
    AchievementCatalogEntry("E8", "医患和谐", "存活至第 112 天，医闹次数为 0，声誉至少 80。", "ending", "end-of-game"),
    AchievementCatalogEntry("E9", "沟通传奇", "整个经营期间没有因沟通导致声誉下降。", "ending", "end-of-game"),
    AchievementCatalogEntry("E10", "蠕动前进", "声誉低于 20 且现金低于 2000。", "ending", "end-of-game")
  )

  val achievementIds: Set[String] = entries.filter(_.category == "achievement").map(_.id).toSet
