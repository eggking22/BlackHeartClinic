// 对话结束规则：常规文字问诊最多允许十个玩家回合；语言结束意图由 AI 解析并保存。
package services.consultation.utils

import services.consultation.objects.DialogueMessage

object ConversationEndDetector:
  val maximumPlayerTurns: Int = 10

  private val explicitDismissalPhrases = List(
    "结束问诊",
    "结束接诊",
    "结束咨询",
    "下一位",
    "让患者离开",
    "让他离开",
    "让她离开",
    "赶患者走",
    "赶他走",
    "赶她走",
    "你走吧",
    "请离开",
    "离开吧"
  )

  private[consultation] def playerTurnCount(messages: List[DialogueMessage]): Int =
    messages.count(_.speaker.equalsIgnoreCase("player"))

  private[consultation] def isExplicitDismissal(text: String): Boolean =
    val normalized = text.replaceAll("\\s+", "")
    explicitDismissalPhrases.exists(normalized.contains)
