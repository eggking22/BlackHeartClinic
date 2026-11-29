package services.patient

import munit.FunSuite
import services.patient.calculators.PatientGenerator
import services.patient.objects.{PatientEmotion}

import scala.util.Random

final class PatientGeneratorSuite extends FunSuite:
  test("患者生成器每次生成一名属性位于合法范围的患者") {
    val patient = PatientGenerator.generate(60.0, new Random(7))

    assert(patient.id.startsWith("patient-"))
    assert(patient.name.nonEmpty)
    assert(patient.attributes.illnessDifficulty >= 1 && patient.attributes.illnessDifficulty <= 5)
    assert(patient.attributes.paymentWillingness >= 1 && patient.attributes.paymentWillingness <= 5)
    assert(patient.attributes.communicationDifficulty >= 1 && patient.attributes.communicationDifficulty <= 5)
    assert(patient.attributes.disputeRisk > 0 && patient.attributes.disputeRisk < 1)
    assert(PatientEmotion.values.contains(patient.initialEmotion))
  }
