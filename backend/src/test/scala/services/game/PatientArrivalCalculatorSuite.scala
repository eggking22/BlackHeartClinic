package services.game

import munit.FunSuite
import services.game.calculators.PatientArrivalCalculator

final class PatientArrivalCalculatorSuite extends FunSuite:
  test("开局固定生成一名患者") {
    assertEquals(PatientArrivalCalculator.initialPatientCount, 1)
  }

  test("每日到诊人数固定，不受声誉影响") {
    assertEquals(PatientArrivalCalculator.dailyPatientCount, 2)
  }
