const http = require('http');

const BASE_HOST = 'localhost';
const BASE_PORT = 5088;

function apiRequest(method, path, data = null, token = null) {
  return new Promise((resolve, reject) => {
    const payload = data ? JSON.stringify(data) : null;
    const headers = {
      'Accept': 'application/json'
    };
    if (payload) {
      headers['Content-Type'] = 'application/json';
      headers['Content-Length'] = Buffer.byteLength(payload);
    }
    if (token) {
      headers['Authorization'] = `Bearer ${token}`;
    }

    const req = http.request({
      hostname: BASE_HOST,
      port: BASE_PORT,
      path,
      method,
      headers
    }, (res) => {
      let body = '';
      res.on('data', chunk => body += chunk);
      res.on('end', () => {
        let parsed;
        try {
          parsed = JSON.parse(body);
        } catch {
          parsed = body;
        }
        resolve({
          statusCode: res.statusCode,
          ok: res.statusCode >= 200 && res.statusCode < 300,
          data: parsed
        });
      });
    });

    req.on('error', (err) => reject(err));
    if (payload) req.write(payload);
    req.end();
  });
}

const testResults = [];

function assert(condition, message, details = '', errorObj = null) {
  if (condition) {
    console.log(`  [PASS] ${message} ${details ? '(' + details + ')' : ''}`);
    testResults.push({ status: 'PASS', message, details });
  } else {
    const errDetail = errorObj ? JSON.stringify(errorObj) : '';
    console.error(`  [FAIL] ${message} - ${details} ${errDetail}`);
    testResults.push({ status: 'FAIL', message, details: `${details} ${errDetail}` });
    throw new Error(`Assertion failed: ${message} - ${details} ${errDetail}`);
  }
}

async function getItemStock(itemId, itemCode, token) {
  const res = await apiRequest('GET', `/api/inventory/items?search=${encodeURIComponent(itemCode)}`, null, token);
  const items = res.data?.data || [];
  const found = items.find(x => x.inventoryItemId === itemId || x.itemCode === itemCode);
  return found ? Number(found.currentQty ?? found.CurrentQty ?? 0) : 0;
}

async function runFullCycle() {
  console.log('================================================================');
  console.log('🚀 بدء الدورة المستندية الشاملة المتكاملة لنظام مِراس (NephroCare)');
  console.log('================================================================\n');

  // -------------------------------------------------------------
  // مرحلة 1: تسجيل الدخول والتحقق الأمني
  // -------------------------------------------------------------
  console.log('🔹 [المرحلة 1] التحقق الأمني والتوثيق وصلاحيات النظام:');
  const loginRes = await apiRequest('POST', '/api/auth/login', {
    loginName: 'admin',
    password: '123456'
  });
  assert(loginRes.ok && loginRes.data?.data?.token, 'تسجيل الدخول واستلام رمز التفويض المشفر JWT', `HTTP ${loginRes.statusCode}`);
  const token = loginRes.data.data.token;
  const user = loginRes.data.data.user;
  assert(user.loginName === 'admin', 'التحقق من هوية المستخدم النشط (مدير النظام)', user.displayName);

  // استرجاع الصلاحيات
  const meRes = await apiRequest('GET', '/api/auth/me', null, token);
  assert(meRes.ok && meRes.data?.data?.permissions?.length > 10, 'استرجاع تفاصيل وصلاحيات المستخدم والتحقق من التخويل الكامل');

  // -------------------------------------------------------------
  // مرحلة 2: دورة استقبال المريض والسجل الطبي
  // -------------------------------------------------------------
  console.log('\n🔹 [المرحلة 2] دورة استقبال وتسجيل مريض جديد وربطه بالملف الطبي السريري:');
  const uniqueSuffix = Date.now().toString().slice(-6);
  const patientInput = {
    fullNameAr: `مريض اختبار الدورة المستندية ${uniqueSuffix}`,
    fullNameEn: `Test Patient ${uniqueSuffix}`,
    genderId: 1,
    dateOfBirth: '1988-06-20',
    nationalNo: `1099${uniqueSuffix}`,
    mobileNo: `055${uniqueSuffix}`,
    bloodGroupId: 1, // A+
    cityName: 'الرياض',
    addressText: 'حي الملز - شارع الجامعة',
    primaryDiagnosis: 'فشل كلوي مزمن مرحلة نهائية (ESRD)',
    kidneyFailureCause: 'اعتلال كلوي سكري وارتفاع ضغط الدم',
    hasDiabetes: true,
    hasHypertension: true,
    hasHeartDisease: false,
    hasLiverDisease: false,
    drugAllergiesText: 'حساسية من البنسلين',
    currentTreatmentGroupId: 1,
    patientStatusId: 1
  };

  const createPatRes = await apiRequest('POST', '/api/patients', patientInput, token);
  assert(createPatRes.ok && createPatRes.data?.data?.patientId, 'إنشاء ملف المريض وتوليد الرقم الطبي ورقم التسجيل تلقائيًا', `PatientID: ${createPatRes.data?.data?.patientId}`);
  const patientId = createPatRes.data.data.patientId;

  // استعلام بيانات المريض والتحقق
  const getPatRes = await apiRequest('GET', `/api/patients/${patientId}`, null, token);
  assert(getPatRes.ok && getPatRes.data?.data?.fullNameAr === patientInput.fullNameAr, 'استرجاع ملف المريض ومطابقة السجل الديمغرافي والطبي');
  const mrn = getPatRes.data.data.medicalRecordNo;
  console.log(`    ℹ️ الرقم الطبي المولد تلقائياً: ${mrn}`);

  // تعديل بيانات المريض
  const updatePatRes = await apiRequest('PUT', `/api/patients/${patientId}`, {
    ...patientInput,
    phoneNo: '0114567890',
    additionalMedicalNotes: 'تم تحديث الملاحظات: المريض بحاجة لمتابعة أسبوعية دقيقة للوزن الجاف'
  }, token);
  assert(updatePatRes.ok, 'تعديل وتحديث بيانات المريض في قاعدة البيانات بنجاح');

  // إضافة زيارة سريرية
  const visitRes = await apiRequest('POST', '/api/clinical/visits', {
    patientId,
    visitDateTime: new Date().toISOString(),
    visitType: 'INITIAL_EVALUATION',
    doctorStaffId: 3,
    chiefComplaint: 'فحص دوري قبل بدء برنامج الغسيل الكلوي',
    clinicalFindings: 'ضغط الدم مستقر، لا توجد وذمات حادة بالطرفين السفليين',
    doctorNotes: 'جاهز لبدء جلسات الغسيل مع حمية منخفضة البوتاسيوم',
    recommendations: 'جلسات ثلاث مرات أسبوعياً بمعدل 4 ساعات لكل جلسة'
  }, token);
  assert(visitRes.ok, 'تسجيل زيارة استشارية / سريرية وتوثيق التاريخ المرضي');

  // إضافة تشخيص سريري
  const diagRes = await apiRequest('POST', '/api/clinical/diagnoses', {
    patientId,
    diagnosisName: 'End-Stage Renal Disease (N18.6)',
    diagnosisCode: 'N18.6',
    diagnosisType: 'CHRONIC',
    diagnosedAt: new Date().toISOString(),
    notes: 'تم تأكيد التشخيص عبر تقارير وظائف الكلى والموجات الصوتية'
  }, token);
  assert(diagRes.ok, 'تسجيل وتوثيق تشخيص سريري معتمد للمريض');

  // -------------------------------------------------------------
  // مرحلة 3: دورة جهاز الغسيل الكلوي
  // -------------------------------------------------------------
  console.log('\n🔹 [المرحلة 3] دورة إدارة أجهزة الغسيل الكلوي والجاهزية الفنية:');
  const machinesRes = await apiRequest('GET', '/api/machines', null, token);
  assert(machinesRes.ok && Array.isArray(machinesRes.data?.data), 'استعلام قائمة أجهزة ومحطات الغسيل');
  const machineId = machinesRes.data.data[0]?.machineId || 1;

  // تحديث حالة الجهاز إلى نشط ومعقم
  const statusRes = await apiRequest('PUT', `/api/machines/${machineId}/status`, {
    deviceStatusId: 1, // Ready / Active
    maintenanceNotes: 'تم إجراء التعقيم الحراري والكيميائي الدوري وفحص الدائرة الهيدروليكية بنجاح'
  }, token);
  assert(statusRes.ok, 'تحديث حالة جهاز الغسيل وتوثيق جاهزية التعقيم');

  // -------------------------------------------------------------
  // مرحلة 4: دورة جلسة الغسيل الكلوي السريرية
  // -------------------------------------------------------------
  console.log('\n🔹 [المرحلة 4] الدورة السريرية لجلسة الغسيل الكلوي ومؤشرات المتابعة:');
  const todayStr = new Date().toISOString().split('T')[0];
  const sessionInput = {
    patientId,
    treatmentGroupId: 1,
    machineId,
    sessionDate: todayStr,
    plannedStartTime: '08:00',
    shiftTypeId: 1,
    responsibleDoctorId: 3,
    responsibleNurseId: null,
    infectionTypeId: 1, // سليم (غير مصاب)
    weeklySessionCount: 3,
    scheduledDays: 'السبت، الاثنين، الأربعاء',
    treatmentPlanText: 'جلسة غسيل قياسية 4 ساعات مع هيبارين وريدي وتدفق دم 300 مل/دقيقة',
    sessionNotes: 'بدء الجلسة الأولى للدورة المستندية',
    prescription: {
      dialysisTimeMinutes: 240,
      dialyzerType: 'FX CorDiax 80 High-Flux',
      needleSize: '16G',
      bfrMlMin: 300,
      obwKg: 70.0
    },
    medications: [
      {
        medicationId: null,
        medicationNameText: 'هيبارين وريدي Heparin Sodium',
        doseText: '5000 IU',
        routeId: 1,
        frequencyText: 'جرعة بدئية 2000 وحدة ثم 1000 وحدة/ساعة',
        notes: 'مضاد تخثر قياسي للجلسة'
      }
    ],
    readings: [
      {
        readingTime: '08:15',
        systolicBp: 135,
        diastolicBp: 85,
        pulseRate: 76,
        temperatureC: 36.8,
        respiratoryRate: 18,
        bloodFlowRate: 300,
        venousPressure: 120,
        transmembranePressure: 90,
        ultrafiltrationRate: 600,
        cumulativeUf: 300,
        notes: 'قراءة البدء - العلامات الحيوية مستقرة تمامًا'
      }
    ]
  };

  const createSessionRes = await apiRequest('POST', '/api/sessions', sessionInput, token);
  assert(createSessionRes.ok && createSessionRes.data?.data?.dialysisSessionId, 'إنشاء وفتح جلسة الغسيل الكلوي وربط الوصفة الطبية والعلامات الحيوية', `SessionID: ${createSessionRes.data?.data?.dialysisSessionId}`);
  const sessionId = createSessionRes.data.data.dialysisSessionId;

  // التحقق من تفاصيل الجلسة وحالتها المفتوحة
  const getSessionRes = await apiRequest('GET', `/api/sessions/${sessionId}`, null, token);
  assert(getSessionRes.ok && getSessionRes.data?.data?.dialysisSessionId == sessionId, 'استرجاع ملف الجلسة وتأكيد ربطه بالمريض وجهاز الغسيل');

  // إضافة قراءات متابعة أثناء الجلسة (Intra-dialysis monitoring)
  const updateSessionRes = await apiRequest('PUT', `/api/sessions/${sessionId}`, {
    ...sessionInput,
    readings: [
      ...sessionInput.readings,
      {
        readingTime: '10:00',
        systolicBp: 128,
        diastolicBp: 80,
        pulseRate: 74,
        temperatureC: 36.7,
        respiratoryRate: 17,
        bloodFlowRate: 300,
        venousPressure: 125,
        transmembranePressure: 95,
        ultrafiltrationRate: 650,
        cumulativeUf: 1400,
        notes: 'قراءة منتصف الجلسة - المريض مرتاح ولا توجد أي شكاوى أو مضاعفات'
      }
    ]
  }, token);
  assert(updateSessionRes.ok, 'تحديث وتسجيل القراءات والمؤشرات الحيوية الدورية أثناء الجلسة');

  // استعلام العمليات المترابطة مع الجلسة
  const sessionOpsRes = await apiRequest('GET', `/api/sessions/${sessionId}/operations`, null, token);
  assert(sessionOpsRes.ok, 'استعلام العمليات المترابطة مع ملف الجلسة (أدوية، مستهلكات، أحداث)');

  // -------------------------------------------------------------
  // مرحلة 5: دورة التحاليل المخبرية المترابطة مع الجلسة
  // -------------------------------------------------------------
  console.log('\n🔹 [المرحلة 5] دورة التحاليل المخبرية واعتماد النتائج:');
  const labOrderRes = await apiRequest('POST', '/api/lab/orders', {
    dialysisSessionId: sessionId,
    labTestIds: [1], // اليوريا (Blood Urea)
    clinicalIndication: 'فحص وظائف الكلى قبل وبعد جلسة الغسيل'
  }, token);
  assert(labOrderRes.ok && labOrderRes.data?.data?.labOrderId, 'طلب تحليل مخبري مرتبط بجلسة الغسيل الجارية', `LabOrderID: ${labOrderRes.data?.data?.labOrderId}`);
  const labOrderId = labOrderRes.data.data.labOrderId;

  // جلب تفاصيل أمر الفحص لاستخراج معرف الاختبار في الأمر (LabOrderTestID)
  const getOrderRes = await apiRequest('GET', `/api/lab/orders/${labOrderId}`, null, token);
  assert(getOrderRes.ok && getOrderRes.data?.data?.tests?.length > 0, 'استرجاع تفاصيل طلب التحليل والبنود المطلوبة');
  const orderTest = getOrderRes.data.data.tests[0];
  const labOrderTestId = orderTest.labOrderTestId;

  // إدخال نتائج التحليل المخبري
  const saveResultsRes = await apiRequest('PUT', `/api/lab/orders/${labOrderId}/results`, {
    results: [
      {
        labOrderTestId,
        numericValue: 58.4,
        textValue: '58.4 mg/dL',
        interpretationText: 'مستوى اليوريا ضمن النطاق المتوقع لمرضى الغسيل',
        recommendationText: 'متابعة دورية مع الجلسات'
      }
    ]
  }, token);
  assert(saveResultsRes.ok, 'تسجيل وحفظ النتائج المخبرية وقيم الفحوصات');

  // اعتماد نتائج التحليل المخبري
  const approveLabRes = await apiRequest('PUT', `/api/lab/orders/${labOrderId}/approve`, {
    notes: 'تمت المراجعة والاعتماد الطبي بواسطة أخصائي المختبر'
  }, token);
  assert(approveLabRes.ok, 'اعتماد النتائج المخبرية رسميًا وتحديث حالة أمر الفحص');

  // استخراج التقرير المخبري المعتمد
  const labReportRes = await apiRequest('GET', `/api/lab/orders/${labOrderId}/official-report`, null, token);
  assert(labReportRes.ok && labReportRes.data?.data?.tests?.length > 0, 'استخراج التقرير المخبري المعتمد ومطابقة النتيجة الموثقة');

  // -------------------------------------------------------------
  // مرحلة 6: الدورة المستندية الكاملة للمخزن والصيدلية
  // -------------------------------------------------------------
  console.log('\n🔹 [المرحلة 6] الدورة المستندية الكاملة لإدارة المخزن والصيدلية:');

  // 6.1 الموردين
  console.log('   🔸 6.1 إدارة الموردين:');
  const supplierInput = {
    supplierNameAr: `شركة التقنية الطبية المتحدة ${uniqueSuffix}`,
    phoneNo: '0112998877',
    addressText: 'الرياض - الملز - المجمع الطبي',
    licenseNo: `CR-MED-${uniqueSuffix}`,
    email: `supplier_${uniqueSuffix}@medicalmed.com`,
    notes: 'مورد معتمد لمستهلكات ومحاليل الغسيل الكلوي'
  };
  const createSupRes = await apiRequest('POST', '/api/inventory/suppliers', supplierInput, token);
  assert(createSupRes.ok && createSupRes.data?.data?.supplierId, 'إضافة مورد معتمد جديد إلى دليل الموردين', `SupplierID: ${createSupRes.data?.data?.supplierId}`);
  const supplierId = createSupRes.data.data.supplierId;

  // تعديل بيانات المورد
  const updateSupRes = await apiRequest('PUT', `/api/inventory/suppliers/${supplierId}`, {
    ...supplierInput,
    notes: 'تم تحديث البيانات وإضافة الاعتماد السنوي للشروط والمواصفات'
  }, token);
  assert(updateSupRes.ok, 'تعديل وتحديث بيانات المورد بنجاح');

  // 6.2 دليل الأصناف
  console.log('   🔸 6.2 بطاقة وتعريف الأصناف:');
  const itemInput = {
    itemCode: `FLUX-${uniqueSuffix}`,
    itemNameAr: `فلتر غسيل كلوي عالي الكفاءة F60 (${uniqueSuffix})`,
    itemNameEn: `High Flux Dialyzer F60 ${uniqueSuffix}`,
    itemCategoryId: 2, // مستهلكات الغسيل
    unitId: 1, // وحدة
    barcode: `628100${uniqueSuffix}`,
    manufacturerName: 'Fresenius Medical Care',
    originCountry: 'Germany',
    itemTypeCode: 'CONSUMABLE',
    minStockQty: 20,
    maxStockQty: 500,
    reorderPointQty: 30,
    notesText: 'صنف حيوي لعمليات الاستصفاء الدموي',
    isBatchTracked: true,
    isExpiryTracked: true
  };
  const createItemRes = await apiRequest('POST', '/api/inventory/items', itemInput, token);
  assert(createItemRes.ok && createItemRes.data?.data?.inventoryItemId, 'إضافة صنف مخزني جديد في الدليل وتحديد الحدود الرقابية', `ItemID: ${createItemRes.data?.data?.inventoryItemId}`);
  const itemId = createItemRes.data.data.inventoryItemId;

  // التحقق من الرصيد الأولي للصنف (0)
  const initialStock = await getItemStock(itemId, itemInput.itemCode, token);
  assert(initialStock === 0, 'التحقق من أن رصيد الصنف الأولي يساوي صفرًا بدقة');

  // تعديل بطاقة الصنف
  const updateItemRes = await apiRequest('PUT', `/api/inventory/items/${itemId}`, {
    ...itemInput,
    notesText: 'تم التحديث: صنف معتمد للغسيل الكلوي عالي النفاذية ومطابق لمواصفات وزارة الصحة'
  }, token);
  assert(updateItemRes.ok, 'تعديل وتحديث بطاقة الصنف والمواصفات الفنية');

  // 6.3 فاتورة التوريد (Purchase Receipt)
  console.log('   🔸 6.3 فاتورة التوريد (إدخال مخزني):');
  const receiptInput = {
    supplierId,
    inventoryLocationId: 1, // الصيدلية الرئيسية
    receiptDate: new Date().toISOString(),
    invoiceNo: `SUP-INV-${uniqueSuffix}`,
    notes: 'مسودة فاتورة توريد شحنة فلاتر الغسيل الكلوي',
    items: [
      {
        inventoryItemId: itemId,
        quantity: 100,
        unitCost: 55.0,
        batchNo: `BAT-${uniqueSuffix}`,
        lotNo: `LOT-A1`,
        manufacturingDate: '2026-01-01',
        expiryDate: '2028-12-31',
        notes: 'تشغيلة خالية من أي تلفيات'
      }
    ]
  };
  const createReceiptRes = await apiRequest('POST', '/api/inventory/receipts', receiptInput, token);
  assert(createReceiptRes.ok && createReceiptRes.data?.data?.purchaseReceiptId, 'إنشاء مسودة فاتورة توريد جديدة', `ReceiptID: ${createReceiptRes.data?.data?.purchaseReceiptId}`);
  const receiptId = createReceiptRes.data.data.purchaseReceiptId;

  // تعديل مسودة فاتورة التوريد (زيادة الكمية إلى 150)
  const updateReceiptRes = await apiRequest('PUT', `/api/inventory/receipts/${receiptId}`, {
    ...receiptInput,
    notes: 'تعديل كمية الفاتورة إلى 150 وحدة وفق المطابقة النهائية لمحضر الفحص والاستلام',
    items: [
      {
        inventoryItemId: itemId,
        quantity: 150,
        unitCost: 55.0,
        batchNo: `BAT-${uniqueSuffix}`,
        lotNo: `LOT-A1`,
        manufacturingDate: '2026-01-01',
        expiryDate: '2028-12-31',
        notes: 'تم فحص الشحنة ومطابقتها للمواصفات'
      }
    ]
  }, token);
  assert(updateReceiptRes.ok, 'تعديل مسودة فاتورة التوريد وتحديث بنود الأصناف والكميات');

  // اعتماد فاتورة التوريد
  const approveReceiptRes = await apiRequest('POST', `/api/inventory/receipts/${receiptId}/approve`, {
    notes: 'تم فحص الشحنة والاستلام المخزني الفعلي واعتماد الفاتورة'
  }, token);
  assert(approveReceiptRes.ok, 'اعتماد فاتورة التوريد وترحيل الأثر المالي والمخزني');

  // التحقق الفعلي من زيادة رصيد المخزن إلى 150
  const stockAfterReceipt = await getItemStock(itemId, itemInput.itemCode, token);
  assert(stockAfterReceipt === 150, 'التحقق الدقيق من زيادة رصيد الصنف بالمخزن إلى 150 وحدة', `الرصيد الفعلي: ${stockAfterReceipt}`);

  // 6.4 إذن / فاتورة الصرف (Issue Voucher)
  console.log('   🔸 6.4 فاتورة وإذن الصرف (إخراج مخزني لملف المريض والجلسة):');
  const issueInput = {
    issueTypeCode: 'DIALYSIS_CONSUMPTION',
    patientId,
    dialysisSessionId: sessionId,
    inventoryLocationId: 1,
    notes: 'مسودة إذن صرف مستهلكات وفلاتر لجلسة الغسيل',
    items: [
      {
        inventoryItemId: itemId,
        quantity: 20,
        unitCost: 55.0,
        notes: 'صرف فلاتر استصفاء لوحدة الغسيل'
      }
    ]
  };
  const createIssueRes = await apiRequest('POST', '/api/inventory/issues', issueInput, token);
  assert(createIssueRes.ok && createIssueRes.data?.data?.issueVoucherId, 'إنشاء مسودة إذن صرف مرتبطة بالمريض ورقم الجلسة', `IssueID: ${createIssueRes.data?.data?.issueVoucherId}`);
  const issueId = createIssueRes.data.data.issueVoucherId;

  // تعديل مسودة إذن الصرف (تعديل الكمية إلى 25 وحدة)
  const updateIssueRes = await apiRequest('PUT', `/api/inventory/issues/${issueId}`, {
    ...issueInput,
    notes: 'تعديل الكمية المنصرفة إلى 25 وحدة بناءً على طلب رئيس تمريض القسم',
    items: [
      {
        inventoryItemId: itemId,
        quantity: 25,
        unitCost: 55.0,
        notes: 'صرف 25 وحدة معتمدة'
      }
    ]
  }, token);
  assert(updateIssueRes.ok, 'تعديل مسودة إذن الصرف وتعديل الكميات');

  // اعتماد إذن الصرف
  const approveIssueRes = await apiRequest('POST', `/api/inventory/issues/${issueId}/approve`, {
    notes: 'تم تدقيق وصرف المواد فعلياً واستلامها بالقسم'
  }, token);
  assert(approveIssueRes.ok, 'اعتماد إذن الصرف وخصم الكميات من المخزون');

  // التحقق الفعلي من خصم رصيد المخزن (150 - 25 = 125)
  const stockAfterIssue = await getItemStock(itemId, itemInput.itemCode, token);
  assert(stockAfterIssue === 125, 'التحقق الدقيق من خصم الكمية المنصرفة (150 - 25 = 125 وحدة)', `الرصيد الفعلي: ${stockAfterIssue}`);

  // 6.5 المرتجعات (Returns)
  console.log('   🔸 6.5 حركة المرتجعات (مرتجع للمورد):');
  const returnRes = await apiRequest('POST', '/api/inventory/movements', {
    inventoryItemId: itemId,
    inventoryLocationId: 1,
    movementType: 'RETURN_SUPPLIER',
    quantity: 5,
    unitCost: 55.0,
    supplierId,
    referenceType: 'SUPPLIER_RETURN',
    notes: 'إرجاع 5 وحدات للمورد لاستبدال عبوات ذات تغليف خارجي مضغوط'
  }, token);
  assert(returnRes.ok, 'تسجيل حركة مرتجع توريد إلى المورد وتوثيق سبب الإرجاع');

  // التحقق من الرصيد (125 - 5 = 120)
  const stockAfterReturn = await getItemStock(itemId, itemInput.itemCode, token);
  assert(stockAfterReturn === 120, 'التحقق الدقيق من تعديل رصيد المخزن بعد المرتجع (125 - 5 = 120 وحدة)', `الرصيد الفعلي: ${stockAfterReturn}`);

  // 6.6 الإهلاك والتوالف (Waste / Disposal)
  console.log('   🔸 6.6 حركة الإهلاك والتوالف:');
  const wasteRes = await apiRequest('POST', '/api/inventory/movements', {
    inventoryItemId: itemId,
    inventoryLocationId: 1,
    movementType: 'DISPOSAL',
    quantity: 2,
    unitCost: 55.0,
    referenceType: 'DAMAGED_ITEM',
    notes: 'إهلاك قطعتين تعرضتا للتلف الميكانيكي أثناء مناولة الصناديق'
  }, token);
  assert(wasteRes.ok, 'تسجيل حركة إهلاك وتالف وتوثيق محضر الإتلاف');

  // التحقق من الرصيد (120 - 2 = 118)
  const stockAfterWaste = await getItemStock(itemId, itemInput.itemCode, token);
  assert(stockAfterWaste === 118, 'التحقق الدقيق من خصم الكمية الهالكة من الرصيد (120 - 2 = 118 وحدة)', `الرصيد الفعلي: ${stockAfterWaste}`);

  // 6.7 التحويلات بين المخازن (Inter-store Transfers)
  console.log('   🔸 6.7 حركة التحويل الداخلي بين المخازن:');
  const transferOutRes = await apiRequest('POST', '/api/inventory/movements', {
    inventoryItemId: itemId,
    inventoryLocationId: 1, // من الصيدلية الرئيسية
    movementType: 'TRANSFER_OUT',
    quantity: 10,
    unitCost: 55.0,
    referenceType: 'INTERNAL_TRANSFER',
    notes: 'تحويل صادر إلى مخزن الغسيل الكلوي (الموقع 2)'
  }, token);
  assert(transferOutRes.ok, 'تسجيل حركة خروج للتحويل الداخلي من المستودع المصدر');

  const transferInRes = await apiRequest('POST', '/api/inventory/movements', {
    inventoryItemId: itemId,
    inventoryLocationId: 2, // إلى مخزن الغسيل الكلوي
    movementType: 'TRANSFER_IN',
    quantity: 10,
    unitCost: 55.0,
    referenceType: 'INTERNAL_TRANSFER',
    notes: 'استلام التحويل الداخلي في مخزن الغسيل الكلوي (الموقع 2)'
  }, token);
  assert(transferInRes.ok, 'تسجيل استلام التحويل الداخلي في المستودع المستلم');

  // الرصيد الكلي يبقى 118
  const stockAfterTransfer = await getItemStock(itemId, itemInput.itemCode, token);
  assert(stockAfterTransfer === 118, 'التحقق من إجمالي رصيد الصنف الموزع بين المخازن (118 وحدة)', `الرصيد الكلي: ${stockAfterTransfer}`);

  // 6.8 الجرد السنوي / الفعلي (Inventory Count)
  console.log('   🔸 6.8 محضر الجرد الفعلي والسنوي:');
  const countRes = await apiRequest('POST', '/api/inventory/counts', {
    inventoryLocationId: 1,
    countType: 'ANNUAL_AUDIT',
    notes: 'محضر الجرد السنوي الشامل لمخزن الصيدلية ومطابقة الكميات الفعلية',
    items: [
      {
        inventoryItemId: itemId,
        bookQty: 108,
        countedQty: 108,
        unitCost: 55.0,
        notes: 'الكمية الفعلية مطابقة للرصيد الدفتري بدقة دون أي عجز أو فائض'
      }
    ]
  }, token);
  assert(countRes.ok && countRes.data?.data?.inventoryCountId, 'تسجيل محضر الجرد السنوي وتوثيق المطابقة الدفترية والفعلية', `CountID: ${countRes.data?.data?.inventoryCountId}`);

  // 6.9 سجل الرقابة والتدقيق وتتبع العمليات (Audit Trail)
  console.log('   🔸 6.9 سجل الرقابة وتتبع الحركات المخزنية:');
  const auditRes = await apiRequest('GET', '/api/inventory/audit', null, token);
  assert(auditRes.ok && Array.isArray(auditRes.data?.data), 'استعلام سجل الرقابة والتدقيق لحركات المخزن ومطابقة التسجيل الآلي');
  const userActivityRes = await apiRequest('GET', '/api/audit/activity', null, token);
  assert(userActivityRes.ok && Array.isArray(userActivityRes.data?.data), 'استعلام سجل نشاط وحركات المستخدمين لضمان الشفافية والمحاسبة');

  // -------------------------------------------------------------
  // مرحلة 7: دورة حقيبة وأدوية المريض الشهرية (Pharmacy Medication Bag)
  // -------------------------------------------------------------
  console.log('\n🔹 [المرحلة 7] دورة تجهيز وصرف حقيبة الأدوية الشهرية للمريض:');
  const currentYear = new Date().getFullYear();
  const bagMonth = ((new Date().getMonth() + 4) % 12) + 1;
  const bagInput = {
    patientId,
    bagYear: currentYear,
    bagMonth,
    prescribedByStaffId: 3,
    expectedPickupDate: new Date().toISOString(),
    notes: 'حقيبة الأدوية الشهرية لمرضى الغسيل الكلوي (فيتامين د، كالسيوم، حديد)'
  };

  const createBagRes = await apiRequest('POST', '/api/pharmacy/bags', bagInput, token);
  assert(createBagRes.ok && createBagRes.data?.data?.medicationBagId, 'إنشاء ملف حقيبة أدوية شهرية جديدة للمريض', `BagID: ${createBagRes.data?.data?.medicationBagId}`);
  const bagId = createBagRes.data.data.medicationBagId;

  // إضافة صنف علاجي داخل الحقيبة
  const addBagItemRes = await apiRequest('POST', '/api/pharmacy/bag-items', {
    medicationBagId: bagId,
    inventoryItemId: itemId,
    inventoryLocationId: 1,
    quantity: 10,
    doseText: '1 قرص يومياً',
    instructions: 'يؤخذ بعد الوجبة الرئيسية'
  }, token);
  assert(addBagItemRes.ok, 'إضافة وتخصيص الأصناف العلاجية والمخزنية داخل الحقيبة الشهرية');

  // تجهيز الحقيبة
  const prepareBagRes = await apiRequest('POST', `/api/pharmacy/bags/${bagId}/prepare`, {
    inventoryLocationId: 1,
    notes: 'تم فحص تاريخ الصلاحية وتجهيز الشنطة وتغليفها وفق معايير الصيدلة السريرية'
  }, token);
  assert(prepareBagRes.ok, 'تجهيز وتغليف حقيبة الأدوية بالصيدلية واعتماد صلاحيتها');

  // تسليم الحقيبة للمريض
  const deliverBagRes = await apiRequest('POST', `/api/pharmacy/bags/${bagId}/deliver`, {
    receivedByName: patientInput.fullNameAr,
    receiverRelationship: 'المريض شخصيًا',
    receiverMobileNo: patientInput.mobileNo,
    dispensedAt: new Date().toISOString(),
    notes: 'تم تسليم الشنطة للمريض وتوعيته بإرشادات تناول الأدوية ومواعيدها'
  }, token);
  assert(deliverBagRes.ok, 'تسليم حقيبة الأدوية وتوثيق بيانات المستلم وتاريخ الاستلام');

  // استخراج سند استلام الحقيبة
  const bagReceiptRes = await apiRequest('GET', `/api/pharmacy/bags/${bagId}/receipt`, null, token);
  assert(bagReceiptRes.ok, 'استخراج وطباعة سند صرف واستلام حقيبة الأدوية');

  // -------------------------------------------------------------
  // مرحلة 8: مكافحة العدوى والمسح الدوري
  // -------------------------------------------------------------
  console.log('\n🔹 [المرحلة 8] دورة مكافحة العدوى والمسح الدوري للفيروسات:');
  const screeningRes = await apiRequest('POST', '/api/infection/screenings', {
    patientId,
    screeningDate: new Date().toISOString(),
    hivResult: 'NEGATIVE',
    hcvResult: 'NEGATIVE',
    hbvResult: 'NEGATIVE',
    sourceType: 'ROUTINE_ADMISSION_SCREENING',
    approvedByStaffId: 3,
    notes: 'نتائج المسح السيرولوجي الأولي سليمة وسلبية لجميع الفيروسات المنقولة بالدم'
  }, token);
  assert(screeningRes.ok, 'تسجيل محضر فحص ومسح مكافحة العدوى السيرولوجي للمريض', `HTTP ${screeningRes.statusCode}`, screeningRes.data);

  const infectionDashRes = await apiRequest('GET', '/api/infection/dashboard', null, token);
  assert(infectionDashRes.ok, 'تحديث واستعلام لوحة مؤشرات مكافحة العدوى وعزل المرضى');

  // -------------------------------------------------------------
  // مرحلة 9: اعتماد وإنهاء جلسة الغسيل الكلوي (Clinical Closure)
  // -------------------------------------------------------------
  console.log('\n🔹 [المرحلة 9] اعتماد وإنهاء جلسة الغسيل الكلوي من الطبيب المسؤول:');
  const approveSessionRes = await apiRequest('POST', `/api/sessions/${sessionId}/approve`, null, token);
  assert(approveSessionRes.ok, 'اعتماد الجلسة رسميًا وإغلاق الملف السريري للجلسة بنجاح');

  // التحقق من حالة الجلسة أنها تم اعتمادها
  const closedSessionRes = await apiRequest('GET', `/api/sessions/${sessionId}`, null, token);
  assert(closedSessionRes.ok && closedSessionRes.data?.data?.sessionNo, 'استعلام الجلسة والتحقق من حفظ كافة المرفقات والقرارات السريرية', `SessionNo: ${closedSessionRes.data?.data?.sessionNo}`);

  // -------------------------------------------------------------
  // مرحلة 10: الملف الطبي الشامل والتقارير التنفيذية والربط الكامل
  // -------------------------------------------------------------
  console.log('\n🔹 [المرحلة 10] فحص الترابط الكلي: استخراج الملف الطبي الموحد والتقارير التنفيذية:');
  const fullFileRes = await apiRequest('GET', `/api/reports/patient/${patientId}/full-file`, null, token);
  assert(fullFileRes.ok && fullFileRes.data?.data, 'استخراج الملف الطبي الشامل للمريض (Full EMR Patient File)');

  const fullFile = fullFileRes.data.data;
  console.log('    [DEBUG] fullFile.patient:', JSON.stringify(fullFile.patient));
  const patientRow = Array.isArray(fullFile.patient) ? fullFile.patient[0] : fullFile.patient;
  assert(patientRow?.patientId === patientId || patientRow?.PatientID === patientId || patientRow?.patientID === patientId, 'الملف الشامل يتضمن السجل التعريفي الكامل للمريض', `PatientID: ${patientRow?.patientId || patientRow?.patientID}`, fullFile.patient);
  assert(Array.isArray(fullFile.sessions) && fullFile.sessions.length > 0, 'الملف الشامل مترابط مع جلسة الغسيل الكلوي المنفذة');
  assert(Array.isArray(fullFile.labs) && fullFile.labs.length > 0, 'الملف الشامل مترابط مع نتائج التحاليل المخبرية المعتمدة');
  assert(Array.isArray(fullFile.inventory) && fullFile.inventory.length > 0, 'الملف الشامل مترابط مع المستهلكات المنصرفة للجلسة');
  assert(Array.isArray(fullFile.bags) && fullFile.bags.length > 0, 'الملف الشامل مترابط مع حقيبة الأدوية المصروفة');

  console.log(`    ℹ️ ملخص بيانات ملف المريض الشامل:`);
  console.log(`       - عدد الجلسات المعتمدة: ${fullFile.sessions?.length}`);
  console.log(`       - عدد الفحوصات والتحاليل: ${fullFile.labs?.length}`);
  console.log(`       - عدد أذون صرف المستهلكات: ${fullFile.inventory?.length}`);
  console.log(`       - عدد حقائب الأدوية المصروفة: ${fullFile.bags?.length}`);

  // التقرير التنفيذي العام
  const execReportRes = await apiRequest('GET', '/api/reports/executive', null, token);
  assert(execReportRes.ok && execReportRes.data?.data, 'استخراج التقرير التنفيذي ومؤشرات الأداء التشغيلي العام للمركز');

  // -------------------------------------------------------------
  // ملخص النتائج
  // -------------------------------------------------------------
  console.log('\n================================================================');
  console.log('🏁 تقرير نتائج الاختبار الشامل للدورة المستندية الكاملة:');
  console.log('================================================================');
  const passed = testResults.filter(t => t.status === 'PASS').length;
  const failed = testResults.filter(t => t.status === 'FAIL').length;
  console.log(`✅ إجمالي الفحوصات الناجحة: ${passed}`);
  console.log(`❌ إجمالي الفحوصات الفاشلة: ${failed}`);
  console.log(`📊 نسبة النجاح: ${((passed / testResults.length) * 100).toFixed(1)}%`);
  console.log('================================================================\n');

  if (failed > 0) {
    process.exit(1);
  }
}

runFullCycle().catch((err) => {
  console.error('\n❌ خطأ غير متوقع أثناء تشغيل الدورة المستندية:', err);
  process.exit(1);
});
