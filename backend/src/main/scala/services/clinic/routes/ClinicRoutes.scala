// 诊所服务注册：后续注册员工、安保和设施管理 API Message。
package services.clinic.routes

import io.circe.generic.auto.*
import services.system.api.ApiServiceMessages
import services.system.api.RegisteredAPIMessage
import services.clinic.api.{GetStaffAPIMessage, HireStaffAPIMessage}
import services.clinic.objects.Staff

object ClinicRoutes:
  val apiMessages: ApiServiceMessages = ApiServiceMessages(
    "clinic",
    List(
      RegisteredAPIMessage.query[GetStaffAPIMessage, List[Staff]],
      RegisteredAPIMessage.api[HireStaffAPIMessage, Staff]
    )
  )
