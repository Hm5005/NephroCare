namespace NephroCare.Api.Infrastructure;

/// <summary>
/// Arabic names for report columns and code values, for the Excel export and the printed report.
/// Keep in step with frontend/src/lib/labels.ts (the same lists, used by the on-screen tables).
/// Lookups ignore case, so the SQL column FullNameAr and the JSON key fullNameAr share one entry.
/// </summary>
public static class ReportLabels
{
    private static readonly Dictionary<string, string> Columns = new(StringComparer.OrdinalIgnoreCase)
    {
        ["absentPatients"] = "المرضى الغائبون", ["actionName"] = "العملية", ["activePatients"] = "المرضى النشطون",
        ["activeSessions"] = "الجلسات الجارية", ["actualEndTime"] = "وقت الانتهاء", ["actualStartTime"] = "وقت البدء", ["addressText"] = "العنوان",
        ["approvedAt"] = "تاريخ الاعتماد", ["approvedSessions"] = "جلسات معتمدة", ["attendanceStatusNameAr"] = "حالة الحضور",
        ["availableMachines"] = "أجهزة متاحة", ["backupFilePath"] = "ملف النسخة الاحتياطية", ["bagMonth"] = "الشهر", ["bagNo"] = "رقم الشنطة",
        ["bagTotalCost"] = "تكلفة الشنطة", ["bagYear"] = "السنة", ["barcode"] = "الباركود", ["batchNo"] = "رقم التشغيلة",
        ["cancelledAt"] = "تاريخ الإلغاء", ["categoryNameAr"] = "الفئة", ["cityName"] = "المدينة", ["consumablesCost"] = "تكلفة المستهلكات",
        ["createdAt"] = "تاريخ الإنشاء", ["criticalCount"] = "عدد الحرج", ["criticalLabs"] = "تحاليل حرجة",
        ["criticalLabsLast30Days"] = "تحاليل حرجة آخر 30 يومًا", ["criticalStockItems"] = "أصناف حرجة",
        ["currentDispenseDate"] = "تاريخ الصرف الحالي", ["currentPatients"] = "المرضى الحاليون", ["currentQty"] = "الرصيد الحالي",
        ["daysRemaining"] = "الأيام المتبقية", ["disabledReason"] = "سبب الإيقاف", ["dispensedAt"] = "تاريخ التسليم", ["doctorName"] = "الطبيب",
        ["documentCode"] = "رمز المستند", ["documentDate"] = "تاريخ المستند", ["documentTitle"] = "عنوان المستند", ["documentType"] = "نوع المستند",
        ["email"] = "البريد الإلكتروني", ["endTime"] = "وقت الانتهاء", ["entityID"] = "رقم السجل", ["entityName"] = "الجدول",
        ["errorMessage"] = "رسالة الخطأ", ["eventSource"] = "المصدر", ["eventTitle"] = "الحدث", ["eventType"] = "نوع الحدث",
        ["expiredBatches"] = "تشغيلات منتهية", ["expiringSoonBatches"] = "تشغيلات قاربت الانتهاء", ["expiryDate"] = "تاريخ الانتهاء",
        ["fileExtension"] = "الامتداد", ["filePath"] = "مسار الملف", ["fileSizeBytes"] = "الحجم (بايت)", ["finishedAt"] = "وقت الانتهاء",
        ["fullNameAr"] = "الاسم", ["genderNameAr"] = "الجنس", ["groupCode"] = "رمز المجموعة", ["groupNameAr"] = "المجموعة",
        ["hBVResult"] = "نتيجة HBV", ["hCVResult"] = "نتيجة HCV", ["hIVResult"] = "نتيجة HIV", ["hasCritical"] = "فيه نتيجة حرجة",
        ["iPAddress"] = "عنوان الجهاز", ["infectionNameAr"] = "العدوى", ["infectionPatients"] = "مرضى العدوى", ["internalCode"] = "الرمز الداخلي",
        ["inventoryCost"] = "تكلفة المخزون", ["invoiceNo"] = "رقم الفاتورة", ["isActive"] = "نشط", ["isBatchTracked"] = "يتتبع التشغيلة",
        ["isExpired"] = "منتهي الصلاحية", ["isExpiringSoon"] = "قارب الانتهاء", ["isExpiryTracked"] = "يتتبع الصلاحية",
        ["isLegalConsent"] = "موافقة قانونية", ["isLocked"] = "مقفل", ["isLowStock"] = "رصيد منخفض", ["isOpen"] = "مفتوح", ["isOutOfStock"] = "نفد",
        ["isSensitive"] = "حساس", ["issueDate"] = "تاريخ الصرف", ["issueStatus"] = "حالة الصرف", ["issueTypeCode"] = "نوع الصرف",
        ["issueVoucherNo"] = "رقم إذن الصرف", ["itemCode"] = "رمز الصنف", ["itemCount"] = "عدد الأصناف", ["itemNameAr"] = "الصنف",
        ["itemNameEn"] = "الصنف (إنجليزي)", ["itemTypeCode"] = "نوع الصنف", ["itemsCount"] = "عدد الأصناف", ["kpiMonth"] = "الشهر",
        ["kpiYear"] = "السنة", ["labCost"] = "تكلفة المختبر", ["labOrderNo"] = "رقم طلب التحليل", ["labOrders"] = "طلبات التحاليل",
        ["lastDispenseDate"] = "آخر صرف", ["lastLabDate"] = "آخر تحليل", ["lastMaintenanceAt"] = "آخر صيانة", ["lastPurchasePrice"] = "آخر سعر شراء",
        ["lastSessionDate"] = "آخر جلسة", ["lastUnitCost"] = "آخر تكلفة وحدة", ["latestExpiryDate"] = "أبعد تاريخ انتهاء",
        ["licenseNo"] = "رقم الترخيص", ["locationNameAr"] = "المخزن", ["locationText"] = "الموقع", ["loginName"] = "اسم المستخدم",
        ["lotNo"] = "رقم الدفعة", ["lowStockItems"] = "أصناف منخفضة", ["machineCode"] = "رمز الجهاز", ["machineCost"] = "تكلفة الجهاز",
        ["machineName"] = "الجهاز", ["machineNo"] = "رقم الجهاز", ["maintenanceDueSoon"] = "صيانة قريبة", ["maintenanceNotes"] = "ملاحظات الصيانة",
        ["manufacturer"] = "الشركة المصنعة", ["manufacturerName"] = "الشركة المصنعة", ["manufacturingDate"] = "تاريخ التصنيع",
        ["maxPatients"] = "أقصى عدد مرضى", ["maxStockQty"] = "الحد الأعلى", ["medicalRecordNo"] = "رقم الملف", ["minStockQty"] = "الحد الأدنى",
        ["mobileNo"] = "الهاتف", ["modelName"] = "الطراز", ["monthCost"] = "تكلفة الشهر", ["movementDate"] = "تاريخ الحركة",
        ["movementType"] = "نوع الحركة", ["nationalNo"] = "الرقم الوطني", ["nationalityNameAr"] = "الجنسية",
        ["nearestExpiryDate"] = "أقرب تاريخ انتهاء", ["nextMaintenanceAt"] = "الصيانة القادمة", ["nextPickupDate"] = "موعد الاستلام القادم",
        ["notes"] = "ملاحظات", ["openSessions"] = "جلسات مفتوحة", ["operationType"] = "نوع العملية", ["orderStatus"] = "حالة الطلب",
        ["orderedAt"] = "تاريخ الطلب", ["orderedBy"] = "طلبه", ["originCountry"] = "بلد المنشأ", ["originalFileName"] = "اسم الملف الأصلي",
        ["patientCount"] = "عدد المرضى", ["patientFileNo"] = "رقم الملف", ["patientName"] = "المريض", ["phoneNo"] = "الهاتف",
        ["preparedAt"] = "تاريخ التجهيز", ["priorityCode"] = "الأولوية", ["quantityIn"] = "وارد", ["quantityOut"] = "صادر", ["reasonText"] = "السبب",
        ["receiptDate"] = "تاريخ التوريد", ["receiptNo"] = "رقم فاتورة التوريد", ["receiptStatus"] = "حالة التوريد", ["receivedBy"] = "استلمه",
        ["registrationNo"] = "رقم التسجيل", ["reorderPointQty"] = "حد إعادة الطلب", ["resultText"] = "النتيجة", ["returnDate"] = "تاريخ الإرجاع",
        ["returnStatus"] = "حالة الإرجاع", ["returnTypeCode"] = "نوع الإرجاع", ["returnVoucherNo"] = "رقم سند الإرجاع", ["roomName"] = "الغرفة",
        ["rowNo"] = "#", ["runStatus"] = "حالة التشغيل", ["scheduledDays"] = "الأيام", ["screenName"] = "الشاشة", ["screeningDate"] = "تاريخ الفحص",
        ["searchKeywords"] = "كلمات البحث", ["serialNo"] = "الرقم التسلسلي", ["sessionCostLast30Days"] = "تكلفة الجلسات آخر 30 يومًا",
        ["sessionCount"] = "عدد الجلسات", ["sessionDate"] = "تاريخ الجلسة", ["sessionMonth"] = "الشهر", ["sessionNo"] = "رقم الجلسة",
        ["sessionYear"] = "السنة", ["sessionsLast30Days"] = "جلسات آخر 30 يومًا", ["severityCode"] = "الخطورة", ["shiftNameAr"] = "الوردية",
        ["signedByPatient"] = "موقع من المريض", ["sourceType"] = "المصدر", ["startTime"] = "وقت البدء", ["startedAt"] = "وقت البدء",
        ["statusCode"] = "الحالة", ["statusDate"] = "تاريخ الحالة", ["statusNameAr"] = "الحالة", ["stockValue"] = "قيمة المخزون",
        ["stoppedMachines"] = "أجهزة متوقفة", ["supplierCode"] = "رمز المورد", ["supplierNameAr"] = "المورد", ["supplyDate"] = "تاريخ التوريد",
        ["taxNo"] = "الرقم الضريبي", ["testCount"] = "عدد التحاليل", ["testNameAr"] = "التحليل", ["todaySessions"] = "جلسات اليوم",
        ["totalCost"] = "التكلفة الإجمالية", ["totalInventoryCost"] = "إجمالي تكلفة المخزون", ["totalQty"] = "الكمية الإجمالية",
        ["totalSessionCost"] = "تكلفة الجلسة", ["unitCost"] = "تكلفة الوحدة", ["unitNameAr"] = "الوحدة",
        ["unreviewedCriticalLabs"] = "نتائج حرجة غير مراجعة", ["uploadedAt"] = "تاريخ الرفع", ["voucherNo"] = "رقم السند",
        ["waitingApprovalSessions"] = "بانتظار الاعتماد", ["workstationName"] = "الجهاز", ["absenceDate"] = "تاريخ الغياب",
        ["absenceReason"] = "سبب الغياب", ["absenceType"] = "نوع الغياب", ["attendanceStatus"] = "الحضور", ["infectionPositive"] = "إيجابيو العدوى",
        ["isAbnormal"] = "غير طبيعي", ["isCritical"] = "حرج", ["notReleased"] = "لم يُحرَّر الجهاز", ["numericValue"] = "القيمة",
        ["patientStatus"] = "حالة المريض", ["plannedStartTime"] = "الموعد المخطط", ["resultDate"] = "تاريخ النتيجة",
        ["sessionStatus"] = "حالة الجلسة", ["textValue"] = "النتيجة النصية", ["totalMinutes"] = "إجمالي الدقائق", ["usageCount"] = "مرات الاستخدام",
    };

    private static readonly Dictionary<string, string> Values = new(StringComparer.OrdinalIgnoreCase)
    {
        ["ORDERED"] = "مطلوب", ["SAMPLE_COLLECTED"] = "سُحبت العينة", ["IN_PROGRESS"] = "قيد التنفيذ", ["RESULTED"] = "صدرت النتيجة",
        ["FINAL"] = "نهائية", ["DRAFT"] = "مسودة", ["APPROVED"] = "معتمد", ["POSTED"] = "مرحّل", ["CANCELLED"] = "ملغى", ["REJECTED"] = "مرفوض",
        ["PENDING"] = "معلّق", ["OPEN"] = "مفتوحة", ["PLANNED"] = "مجدولة", ["COMPLETED"] = "مكتملة", ["ABSENT"] = "غياب",
        ["WAITING_DOCTOR_APPROVAL"] = "بانتظار اعتماد الطبيب", ["EMERGENCY_STOP"] = "إيقاف طارئ", ["PREPARED"] = "جاهزة", ["READY"] = "جاهزة",
        ["DISPENSED"] = "سُلّمت", ["DELIVERED"] = "سُلّمت", ["ACTIVE"] = "نشط", ["INACTIVE"] = "غير نشط", ["ACKNOWLEDGED"] = "رُوجعت",
        ["SUCCESS"] = "نجح", ["SUCCEEDED"] = "نجح", ["FAILED"] = "فشل", ["RUNNING"] = "جارٍ", ["ROUTINE"] = "روتيني", ["URGENT"] = "عاجل",
        ["STAT"] = "طارئ", ["LOW"] = "منخفضة", ["MEDIUM"] = "متوسطة", ["HIGH"] = "عالية", ["CRITICAL"] = "حرجة", ["INFO"] = "معلومة",
        ["WARNING"] = "تنبيه", ["IN"] = "وارد", ["OUT"] = "صادر", ["RECEIPT"] = "توريد", ["ISSUE"] = "صرف", ["RETURN"] = "إرجاع",
        ["TRANSFER"] = "تحويل", ["ADJUSTMENT"] = "تسوية", ["DISPOSAL"] = "إهلاك", ["SESSION"] = "جلسة", ["PATIENT"] = "مريض",
        ["MEDICATION"] = "دواء", ["CONSUMABLE"] = "مستهلك", ["DEVICE"] = "جهاز", ["INSERT"] = "إضافة", ["UPDATE"] = "تعديل", ["DELETE"] = "حذف",
        ["POSITIVE"] = "إيجابي", ["NEGATIVE"] = "سلبي", ["MANUAL"] = "يدوي", ["LAB"] = "مختبر", ["SYSTEM"] = "النظام",
    };

    /// <summary>Internal ids (PatientID, DialysisSessionID...) mean nothing to readers and are left out.</summary>
    public static bool IsTechnical(string column) => column.EndsWith("ID", StringComparison.Ordinal) && !column.Equals("EntityID", StringComparison.OrdinalIgnoreCase);

    public static string Column(string column) => Columns.TryGetValue(column, out var label) ? label : column;

    public static object? Value(object? value) => value is string text && Values.TryGetValue(text, out var label) ? label : value;

    public static string[] VisibleColumns(IEnumerable<string> columns) => columns.Where(c => !IsTechnical(c)).ToArray();
}
