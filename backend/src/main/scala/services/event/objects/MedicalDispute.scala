package services.event.objects

import io.circe.Codec
import io.circe.generic.semiauto.deriveCodec
import services.consultation.objects.{PatientCase, PrescriptionItem}
import services.patient.objects.Patient

final case class MedicalDispute(
    consultationId: String,
    patient: Patient,
    patientCase: PatientCase,
    prescriptions: List[PrescriptionItem],
    cause: MedicalDisputeCause,
    openingText: String,
    calmingDeadlineSeconds: Int = 20
)

object MedicalDispute:
  given Codec.AsObject[MedicalDispute] = deriveCodec
