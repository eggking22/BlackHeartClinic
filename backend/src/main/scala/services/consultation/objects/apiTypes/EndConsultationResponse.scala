// 结束文字接诊的返回结果：保留购物清单，结算仍由后续阶段独立处理。
package services.consultation.objects.apiTypes
import services.consultation.objects.apiTypes.ConsultationEndReason

import services.patient.objects.{PatientVisit, VisitState}

import io.circe.Codec
import io.circe.generic.semiauto.deriveCodec
import services.consultation.objects.{DialogueMessage, PlayerTextAnalysis, PrescriptionItem}
import services.event.objects.GameEvent

final case class EndConsultationResponse(
    playerMessage: DialogueMessage,
    patientMessage: DialogueMessage,
    analysis: Option[PlayerTextAnalysis],
    endReason: ConsultationEndReason,
    shoppingList: List[PrescriptionItem],
    nurseGuidance: Option[DialogueMessage],
    medicalDispute: Option[GameEvent],
    stockShortage: Boolean,
    modelName: String
)

object EndConsultationResponse:
  given Codec.AsObject[EndConsultationResponse] = deriveCodec
