// AI 上下文组装：只传递症状快照、患者公开属性和最近对话。
package services.consultation.utils

import services.patient.objects.{PatientVisit, VisitState}

import services.ai.objects.{DialogueMedicine, DialogueSymptom, PatientDialogueContext}
import services.consultation.objects.{CaseSymptom, DialogueMessage}
import services.pharmacy.objects.Medicine
import services.patient.objects.Patient

object DialogueAIContextBuilder:
  private[consultation] def build(
      consultation: services.consultation.objects.Consultation,
      patient: Patient,
      symptomsAllowed: List[CaseSymptom],
      medicines: List[Medicine],
      messages: List[DialogueMessage],
      playerText: Option[String],
      hasExistingPrescription: Boolean = false
  ): PatientDialogueContext =
    PatientDialogueContext(
      patientName = patient.name,
      communicationDifficulty = patient.attributes.communicationDifficulty,
      emotion = consultation.emotion,
      symptomsAllowed = symptomsAllowed.map(symptom => DialogueSymptom(symptom.symptom.id, symptom.symptom.name, symptom.severity)),
      medicinesAllowed = medicines.map(medicine => DialogueMedicine(medicine.id, medicine.name)),
      recentMessages = DialogueContextBuilder.latest(messages, maxMessages = 10),
      playerText = playerText,
      hasExistingPrescription = hasExistingPrescription
    )
