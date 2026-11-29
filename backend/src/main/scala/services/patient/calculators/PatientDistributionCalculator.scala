// 患者分布计算器：根据声誉决定患者属性分布，保留可测试的纯函数边界。
package services.patient.calculators

import services.patient.objects.PatientAttributes

import scala.util.Random

object PatientDistributionCalculator:
  // 每天开场的声誉决定分布中心；单名患者再在截断正态分布中抽取实际属性。
  private[patient] def attributesFor(reputation: Double, random: Random): PatientAttributes =
    val normalizedReputation = reputation.max(0.0).min(100.0)
    val profile =
      if normalizedReputation >= 80 then AttributeProfile(2.5, 0.6, 4.0, 0.55, 1.2, 0.45, 0.12, 0.06)
      else if normalizedReputation >= 40 then AttributeProfile(1.2, 0.55, 3.0, 0.75, 2.0, 0.75, 0.50, 0.12)
      else AttributeProfile(1.2, 0.55, 1.2, 0.55, 4.7, 0.55, 0.85, 0.10)
    PatientAttributes(
      illnessDifficulty = sampleLevel(profile.illnessMean, profile.illnessDeviation, random),
      paymentWillingness = sampleLevel(profile.paymentMean, profile.paymentDeviation, random),
      communicationDifficulty = sampleLevel(profile.communicationMean, profile.communicationDeviation, random),
      disputeRisk = sampleRisk(profile.disputeMean, profile.disputeDeviation, random)
    )

  private[patient] def attributesFor(reputation: Double): PatientAttributes =
    attributesFor(reputation, new Random())

  private[patient] def clampReputation(value: Double): Double = value.max(0.0).min(100.0)

  private def sampleLevel(mean: Double, deviation: Double, random: Random): Int =
    math.round(mean + random.nextGaussian() * deviation).toInt.max(1).min(5)

  private def sampleRisk(mean: Double, deviation: Double, random: Random): Double =
    (mean + random.nextGaussian() * deviation).max(0.01).min(0.99)

  private final case class AttributeProfile(
      illnessMean: Double,
      illnessDeviation: Double,
      paymentMean: Double,
      paymentDeviation: Double,
      communicationMean: Double,
      communicationDeviation: Double,
      disputeMean: Double,
      disputeDeviation: Double
  )
