// 到诊数量规则：游戏服务决定何时、多少患者到来；患者服务只负责生成单个患者。
package services.game.calculators

object PatientArrivalCalculator:
  private[game] val initialPatientCount = 1
  private[game] val dailyPatientCount = 2

