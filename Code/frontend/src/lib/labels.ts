// Arabic labels for the generic tables (column names come straight from the API) and for code values.

const COLUMN_LABELS: Record<string, string> = {
  absentPatients: 'المرضى الغائبون', actionName: 'العملية', activePatients: 'المرضى النشطون', activeSessions: 'الجلسات الجارية',
  actualEndTime: 'وقت الانتهاء', actualStartTime: 'وقت البدء', addressText: 'العنوان', approvedAt: 'تاريخ الاعتماد',
  approvedSessions: 'جلسات معتمدة', attendanceStatusNameAr: 'حالة الحضور', availableMachines: 'أجهزة متاحة',
  backupFilePath: 'ملف النسخة الاحتياطية', bagMonth: 'الشهر', bagNo: 'رقم الشنطة', bagTotalCost: 'تكلفة الشنطة', bagYear: 'السنة',
  barcode: 'الباركود', batchNo: 'رقم التشغيلة', cancelledAt: 'تاريخ الإلغاء', categoryNameAr: 'الفئة', cityName: 'المدينة',
  consumablesCost: 'تكلفة المستهلكات', createdAt: 'تاريخ الإنشاء', criticalCount: 'عدد الحرج', criticalLabs: 'تحاليل حرجة',
  criticalLabsLast30Days: 'تحاليل حرجة آخر 30 يومًا', criticalStockItems: 'أصناف حرجة', currentDispenseDate: 'تاريخ الصرف الحالي',
  currentPatients: 'المرضى الحاليون', currentQty: 'الرصيد الحالي', daysRemaining: 'الأيام المتبقية', disabledReason: 'سبب الإيقاف',
  dispensedAt: 'تاريخ التسليم', doctorName: 'الطبيب', documentCode: 'رمز المستند', documentDate: 'تاريخ المستند',
  documentTitle: 'عنوان المستند', documentType: 'نوع المستند', email: 'البريد الإلكتروني', endTime: 'وقت الانتهاء',
  entityID: 'رقم السجل', entityName: 'الجدول', errorMessage: 'رسالة الخطأ', eventSource: 'المصدر', eventTitle: 'الحدث',
  eventType: 'نوع الحدث', expiredBatches: 'تشغيلات منتهية', expiringSoonBatches: 'تشغيلات قاربت الانتهاء', expiryDate: 'تاريخ الانتهاء',
  fileExtension: 'الامتداد', filePath: 'مسار الملف', fileSizeBytes: 'الحجم (بايت)', finishedAt: 'وقت الانتهاء',
  fullNameAr: 'الاسم', genderNameAr: 'الجنس', groupCode: 'رمز المجموعة', groupNameAr: 'المجموعة', hBVResult: 'نتيجة HBV',
  hCVResult: 'نتيجة HCV', hIVResult: 'نتيجة HIV', hasCritical: 'فيه نتيجة حرجة', iPAddress: 'عنوان الجهاز',
  infectionNameAr: 'العدوى', infectionPatients: 'مرضى العدوى', internalCode: 'الرمز الداخلي', inventoryCost: 'تكلفة المخزون',
  invoiceNo: 'رقم الفاتورة', isActive: 'نشط', isBatchTracked: 'يتتبع التشغيلة', isExpired: 'منتهي الصلاحية',
  isExpiringSoon: 'قارب الانتهاء', isExpiryTracked: 'يتتبع الصلاحية', isLegalConsent: 'موافقة قانونية', isLocked: 'مقفل',
  isLowStock: 'رصيد منخفض', isOpen: 'مفتوح', isOutOfStock: 'نفد', isSensitive: 'حساس', issueDate: 'تاريخ الصرف',
  issueStatus: 'حالة الصرف', issueTypeCode: 'نوع الصرف', issueVoucherNo: 'رقم إذن الصرف', itemCode: 'رمز الصنف',
  itemCount: 'عدد الأصناف', itemNameAr: 'الصنف', itemNameEn: 'الصنف (إنجليزي)', itemTypeCode: 'نوع الصنف', itemsCount: 'عدد الأصناف',
  kpiMonth: 'الشهر', kpiYear: 'السنة', labCost: 'تكلفة المختبر', labOrderNo: 'رقم طلب التحليل', labOrders: 'طلبات التحاليل',
  lastDispenseDate: 'آخر صرف', lastLabDate: 'آخر تحليل', lastMaintenanceAt: 'آخر صيانة', lastPurchasePrice: 'آخر سعر شراء',
  lastSessionDate: 'آخر جلسة', lastUnitCost: 'آخر تكلفة وحدة', latestExpiryDate: 'أبعد تاريخ انتهاء', licenseNo: 'رقم الترخيص',
  locationNameAr: 'المخزن', locationText: 'الموقع', loginName: 'اسم المستخدم', lotNo: 'رقم الدفعة', lowStockItems: 'أصناف منخفضة',
  machineCode: 'رمز الجهاز', machineCost: 'تكلفة الجهاز', machineName: 'الجهاز', machineNo: 'رقم الجهاز',
  maintenanceDueSoon: 'صيانة قريبة', maintenanceNotes: 'ملاحظات الصيانة', manufacturer: 'الشركة المصنعة', manufacturerName: 'الشركة المصنعة',
  manufacturingDate: 'تاريخ التصنيع', maxPatients: 'أقصى عدد مرضى', maxStockQty: 'الحد الأعلى', medicalRecordNo: 'رقم الملف',
  minStockQty: 'الحد الأدنى', mobileNo: 'الهاتف', modelName: 'الطراز', monthCost: 'تكلفة الشهر', movementDate: 'تاريخ الحركة',
  movementType: 'نوع الحركة', nationalNo: 'الرقم الوطني', nationalityNameAr: 'الجنسية', nearestExpiryDate: 'أقرب تاريخ انتهاء',
  nextMaintenanceAt: 'الصيانة القادمة', nextPickupDate: 'موعد الاستلام القادم', notes: 'ملاحظات', openSessions: 'جلسات مفتوحة',
  operationType: 'نوع العملية', orderStatus: 'حالة الطلب', orderedAt: 'تاريخ الطلب', orderedBy: 'طلبه', originCountry: 'بلد المنشأ',
  originalFileName: 'اسم الملف الأصلي', patientCount: 'عدد المرضى', patientFileNo: 'رقم الملف', patientName: 'المريض',
  phoneNo: 'الهاتف', preparedAt: 'تاريخ التجهيز', priorityCode: 'الأولوية', quantityIn: 'وارد', quantityOut: 'صادر',
  reasonText: 'السبب', receiptDate: 'تاريخ التوريد', receiptNo: 'رقم فاتورة التوريد', receiptStatus: 'حالة التوريد',
  receivedBy: 'استلمه', registrationNo: 'رقم التسجيل', reorderPointQty: 'حد إعادة الطلب', resultText: 'النتيجة',
  returnDate: 'تاريخ الإرجاع', returnStatus: 'حالة الإرجاع', returnTypeCode: 'نوع الإرجاع', returnVoucherNo: 'رقم سند الإرجاع',
  roomName: 'الغرفة', rowNo: '#', runStatus: 'حالة التشغيل', scheduledDays: 'الأيام', screenName: 'الشاشة', screeningDate: 'تاريخ الفحص',
  searchKeywords: 'كلمات البحث', serialNo: 'الرقم التسلسلي', sessionCostLast30Days: 'تكلفة الجلسات آخر 30 يومًا', sessionCount: 'عدد الجلسات',
  sessionDate: 'تاريخ الجلسة', sessionMonth: 'الشهر', sessionNo: 'رقم الجلسة', sessionYear: 'السنة', sessionsLast30Days: 'جلسات آخر 30 يومًا',
  severityCode: 'الخطورة', shiftNameAr: 'الوردية', signedByPatient: 'موقع من المريض', sourceType: 'المصدر', startTime: 'وقت البدء',
  startedAt: 'وقت البدء', statusCode: 'الحالة', statusDate: 'تاريخ الحالة', statusNameAr: 'الحالة', stockValue: 'قيمة المخزون',
  stoppedMachines: 'أجهزة متوقفة', supplierCode: 'رمز المورد', supplierNameAr: 'المورد', supplyDate: 'تاريخ التوريد', taxNo: 'الرقم الضريبي',
  testCount: 'عدد التحاليل', testNameAr: 'التحليل', todaySessions: 'جلسات اليوم', totalCost: 'التكلفة الإجمالية',
  totalInventoryCost: 'إجمالي تكلفة المخزون', totalQty: 'الكمية الإجمالية', totalSessionCost: 'تكلفة الجلسة', unitCost: 'تكلفة الوحدة',
  unitNameAr: 'الوحدة', unreviewedCriticalLabs: 'نتائج حرجة غير مراجعة', uploadedAt: 'تاريخ الرفع', voucherNo: 'رقم السند',
  waitingApprovalSessions: 'بانتظار الاعتماد', workstationName: 'الجهاز',
  // Report columns (official reports, Excel export)
  absenceDate: 'تاريخ الغياب', absenceReason: 'سبب الغياب', absenceType: 'نوع الغياب', attendanceStatus: 'الحضور',
  infectionPositive: 'إيجابيو العدوى', isAbnormal: 'غير طبيعي', isCritical: 'حرج', notReleased: 'لم يُحرَّر الجهاز',
  numericValue: 'القيمة', patientStatus: 'حالة المريض', plannedStartTime: 'الموعد المخطط', resultDate: 'تاريخ النتيجة',
  sessionStatus: 'حالة الجلسة', textValue: 'النتيجة النصية', totalMinutes: 'إجمالي الدقائق', usageCount: 'مرات الاستخدام',
}

// Code values shown in tables and lists (status, priority, movement types...).
const VALUE_LABELS: Record<string, string> = {
  ORDERED: 'مطلوب', SAMPLE_COLLECTED: 'سُحبت العينة', IN_PROGRESS: 'قيد التنفيذ', RESULTED: 'صدرت النتيجة', FINAL: 'نهائية', PROCESSING: 'قيد التنفيذ', REVIEWED: 'تمت المراجعة',
  DRAFT: 'مسودة', APPROVED: 'معتمد', POSTED: 'مرحّل', CANCELLED: 'ملغى', REJECTED: 'مرفوض', PENDING: 'معلّق',
  OPEN: 'مفتوحة', PLANNED: 'مجدولة', COMPLETED: 'مكتملة', ABSENT: 'غياب', WAITING_DOCTOR_APPROVAL: 'بانتظار اعتماد الطبيب',
  EMERGENCY_STOP: 'إيقاف طارئ', PREPARED: 'جاهزة', READY: 'جاهزة', DISPENSED: 'سُلّمت', DELIVERED: 'سُلّمت',
  ACTIVE: 'نشط', INACTIVE: 'غير نشط', ACKNOWLEDGED: 'رُوجعت', SUCCESS: 'نجح', SUCCEEDED: 'نجح', FAILED: 'فشل', RUNNING: 'جارٍ',
  ROUTINE: 'روتيني', URGENT: 'عاجل', STAT: 'طارئ', LOW: 'منخفضة', MEDIUM: 'متوسطة', HIGH: 'عالية', CRITICAL: 'حرجة', INFO: 'معلومة', WARNING: 'تنبيه',
  IN: 'وارد', OUT: 'صادر', RECEIPT: 'توريد', ISSUE: 'صرف', RETURN: 'إرجاع', TRANSFER: 'تحويل', ADJUSTMENT: 'تسوية', DISPOSAL: 'إهلاك',
  SESSION: 'جلسة', PATIENT: 'مريض', MEDICATION: 'دواء', CONSUMABLE: 'مستهلك', DEVICE: 'جهاز', INSERT: 'إضافة', UPDATE: 'تعديل', DELETE: 'حذف',
  POSITIVE: 'إيجابي', NEGATIVE: 'سلبي', MANUAL: 'يدوي', LAB: 'مختبر', SYSTEM: 'النظام',
}

/** Internal ids (patientID, dialysisSessionID...) mean nothing to users and are hidden from tables. */
export function isTechnicalColumn(key: string) {
  return /ID$/.test(key) && key !== 'entityID'
}

// Medical file columns.
const MORE_LABELS: Record<string, string> = {
  fullNameEn: 'الاسم (إنجليزي)', cityNameAr: 'المدينة', contactPersonName: 'شخص التواصل', emergencyPhone: 'هاتف الطوارئ',
  infectionStatus: 'حالة العدوى', registrationDate: 'تاريخ التسجيل', preWeight_Kg: 'الوزن قبل (كجم)', postWeight_Kg: 'الوزن بعد (كجم)',
  preBloodPressure: 'الضغط قبل', postBloodPressure: 'الضغط بعد', sessionNotes: 'ملاحظات الجلسة', quantity: 'الكمية', changeReason: 'السبب',
}

export function columnLabel(key: string) {
  return COLUMN_LABELS[key] ?? MORE_LABELS[key] ?? key
}

/** Translates code values such as RESULTED or ROUTINE; anything else is returned unchanged. */
export function valueLabel(value: string | number | boolean | null | undefined) {
  if (typeof value !== 'string') return value
  return VALUE_LABELS[value.toUpperCase()] ?? value
}
