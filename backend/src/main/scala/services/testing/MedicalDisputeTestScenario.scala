// 测试场景唯一入口：正常业务代码不保存测试账号或强制概率规则。
package services.testing

import scala.util.Random

object MedicalDisputeTestScenario:
  private val forcedDisputePlayerName = "medicaldispute"

  // 命中测试档时提供恒为 0 的随机源，使原有概率计算器必定通过；其余存档维持正常随机逻辑。
  def randomOverrideFor(playerName: String): Option[Random] =
    Option.when(playerName.trim.equalsIgnoreCase(forcedDisputePlayerName))(new Random:
      override def nextDouble(): Double = 0.0
    )
