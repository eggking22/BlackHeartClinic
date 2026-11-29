package services.event.calculators

import services.consultation.objects.{PatientCase, PlayerAttitude, PrescriptionItem}
import services.event.objects.{MedicalDispute, MedicalDisputeCause}
import services.patient.objects.{Patient, PatientEmotion}
import scala.util.Random

object MedicalDisputeCalculator:
  private val calmingDeadlineSeconds = 20

  def tryCreate(
      consultationId: String,
      patient: Patient,
      patientCase: PatientCase,
      prescriptions: List[PrescriptionItem],
      reputation: Double,
      attitude: Option[PlayerAttitude],
      random: Random = new Random()
  ): Option[MedicalDispute] =
    val cause = selectCause(prescriptions, attitude)
    val probability = triggerProbability(patient, prescriptions, reputation, cause)
    if random.nextDouble() >= probability then None
    else Some(MedicalDispute(
      consultationId = consultationId,
      patient = patient,
      patientCase = patientCase,
      prescriptions = prescriptions,
      cause = cause,
      openingText = openingText(patient, patientCase, prescriptions, cause),
      calmingDeadlineSeconds = calmingDeadlineSeconds
    ))

  private def selectCause(prescriptions: List[PrescriptionItem], attitude: Option[PlayerAttitude]): MedicalDisputeCause =
    if prescriptions.isEmpty || attitude.exists(value => value == PlayerAttitude.Rude || value == PlayerAttitude.Abusive) then MedicalDisputeCause.Attitude
    else MedicalDisputeCause.MedicinePrice

  private def triggerProbability(patient: Patient, prescriptions: List[PrescriptionItem], reputation: Double, cause: MedicalDisputeCause): Double =
    val lowReputation = (100.0 - reputation.max(0).min(100)) / 100.0
    val lowPayment = (6 - patient.attributes.paymentWillingness.max(1).min(5)).toDouble / 5.0
    val expensiveMedicine = prescriptions.map(item => item.medicine.price.salePrice * item.quantity).sum >= BigDecimal(80)
    val causeBonus = cause match
      case MedicalDisputeCause.Attitude => 0.12
      case MedicalDisputeCause.MedicinePrice if expensiveMedicine => 0.12
      case _ => 0.02
    (0.03 + lowReputation * 0.18 + patient.attributes.disputeRisk.max(0).min(1) * 0.28 + lowPayment * 0.12 + causeBonus).min(0.75)

  private def openingText(patient: Patient, patientCase: PatientCase, prescriptions: List[PrescriptionItem], cause: MedicalDisputeCause): String =
    val mood = patient.initialEmotion match
      case PatientEmotion.Angry => "怒气冲冲地"
      case PatientEmotion.Anxious => "焦躁地"
      case _ => "不满地"
    cause match
      case MedicalDisputeCause.Attitude => s"${patient.name}${mood}拍桌：\"${patientCase.disease.name}还没看明白，你就要赶我走？这算什么诊所！\""
      case MedicalDisputeCause.MedicinePrice =>
        val medicineNames = prescriptions.map(_.medicine.name).mkString("、")
        s"${patient.name}${mood}质问：\"${patientCase.disease.name}就开${medicineNames}，怎么要这么多钱？你们是不是故意坑人！\""
      case MedicalDisputeCause.UncuredDisease => s"${patient.name}${mood}喊道：\"我的${patientCase.disease.name}根本没好，你们必须给个说法！\""
