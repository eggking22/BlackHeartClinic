// 现金流水分类：收入只来自售药与小费；其余类型为经营支出或预留支出。
package services.economy.objects

object LedgerTransactionType:
  val MedicineSale = "medicine-sale"
  val PatientTip = "patient-tip"
  val MedicinePurchase = "medicine-purchase"
  // 保留旧类型以兼容历史存档；新局的日固定支出使用 SurvivalExpense。
  val RentAndUtilities = "rent-and-utilities"
  val SurvivalExpense = "survival-expense"
  val StaffSalary = "staff-salary"
  val FacilityExpansion = "facility-expansion"
  val FacilityExpansionRefund = "facility-expansion-refund"

  val incomeTypes: Set[String] = Set(MedicineSale, PatientTip, FacilityExpansionRefund)
  val expenseTypes: Set[String] = Set("furniture-purchase", MedicinePurchase, RentAndUtilities, SurvivalExpense, StaffSalary, FacilityExpansion)
