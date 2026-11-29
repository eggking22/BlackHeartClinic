// 玩家文字接诊响应：返回已保存的两条消息及受限理解结果。
package services.consultation.objects.apiTypes
import services.consultation.objects.apiTypes.ConsultationEndReason

import services.patient.objects.{PatientVisit, VisitState}

import io.circe.Codec
import io.circe.generic.semiauto.deriveCodec
import services.consultation.objects.{DialogueMessage, PlayerTextAnalysis, PrescriptionItem}
import services.event.objects.GameEvent

final case class PlayerTextDialogueResponse(
    playerMessage: DialogueMessage,
    patientMessage: Option[DialogueMessage],
    analysis: PlayerTextAnalysis,
    shoppingList: List[PrescriptionItem],
    endReason: Option[ConsultationEndReason],
    nurseGuidance: Option[DialogueMessage],
    medicalDispute: Option[GameEvent],
    stockShortage: Boolean,
    modelName: String
)

object PlayerTextDialogueResponse:
  given Codec.AsObject[PlayerTextDialogueResponse] = deriveCodec
