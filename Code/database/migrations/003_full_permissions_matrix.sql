/*
  NephroCareSys Migration 003
  Full operation-level permissions matrix.
  Target DBMS: SQL Server 2014
*/

USE [NephroCareSys];
GO

SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

IF COL_LENGTH('sec.Permissions', 'PermissionNameEn') IS NULL
    ALTER TABLE sec.Permissions ADD PermissionNameEn NVARCHAR(200) NULL;
GO
IF COL_LENGTH('sec.Permissions', 'OperationType') IS NULL
    ALTER TABLE sec.Permissions ADD OperationType NVARCHAR(50) NOT NULL CONSTRAINT DF_Permissions_OperationType DEFAULT(N'VIEW');
GO
IF COL_LENGTH('sec.Permissions', 'DescriptionAr') IS NULL
    ALTER TABLE sec.Permissions ADD DescriptionAr NVARCHAR(500) NULL;
GO
IF COL_LENGTH('sec.Permissions', 'RequiresAudit') IS NULL
    ALTER TABLE sec.Permissions ADD RequiresAudit BIT NOT NULL CONSTRAINT DF_Permissions_RequiresAudit DEFAULT(1);
GO
IF COL_LENGTH('sec.Permissions', 'SortOrder') IS NULL
    ALTER TABLE sec.Permissions ADD SortOrder INT NOT NULL CONSTRAINT DF_Permissions_SortOrder DEFAULT(0);
GO

IF OBJECT_ID('tempdb..#PermissionSeed') IS NOT NULL DROP TABLE #PermissionSeed;
CREATE TABLE #PermissionSeed (
    PermissionCode NVARCHAR(100) COLLATE DATABASE_DEFAULT NOT NULL PRIMARY KEY,
    ModuleCode NVARCHAR(50) COLLATE DATABASE_DEFAULT NOT NULL,
    PermissionNameAr NVARCHAR(200) COLLATE DATABASE_DEFAULT NOT NULL,
    PermissionNameEn NVARCHAR(200) COLLATE DATABASE_DEFAULT NULL,
    OperationType NVARCHAR(50) COLLATE DATABASE_DEFAULT NOT NULL,
    DescriptionAr NVARCHAR(500) COLLATE DATABASE_DEFAULT NULL,
    RequiresAudit BIT NOT NULL,
    SortOrder INT NOT NULL
);

INSERT INTO #PermissionSeed (PermissionCode, ModuleCode, PermissionNameAr, PermissionNameEn, OperationType, DescriptionAr, RequiresAudit, SortOrder)
VALUES
(N'DASHBOARD.VIEW',N'DASHBOARD',N'عرض لوحة التحكم',N'View dashboard',N'VIEW',N'عرض مؤشرات التشغيل والتنبيهات العامة.',0,10),
(N'DASHBOARD.KPI.VIEW',N'DASHBOARD',N'عرض مؤشرات الأداء',N'View KPIs',N'VIEW',N'عرض مؤشرات الأداء الطبية والتشغيلية.',0,20),

(N'PATIENT.VIEW',N'PATIENT',N'عرض بيانات المرضى',N'View patients',N'VIEW',N'عرض قائمة وملفات المرضى.',0,100),
(N'PATIENT.SEARCH',N'PATIENT',N'البحث عن مريض',N'Search patients',N'VIEW',N'البحث السريع بالاسم أو رقم الملف أو الرقم الوطني.',0,110),
(N'PATIENT.CREATE',N'PATIENT',N'إضافة مريض',N'Create patient',N'CREATE',N'إنشاء ملف مريض جديد.',1,120),
(N'PATIENT.UPDATE',N'PATIENT',N'تعديل بيانات مريض',N'Update patient',N'UPDATE',N'تعديل البيانات الأساسية للمريض.',1,130),
(N'PATIENT.DEACTIVATE',N'PATIENT',N'تعطيل ملف مريض',N'Deactivate patient',N'DEACTIVATE',N'إيقاف استخدام ملف المريض دون حذف السجل.',1,140),
(N'PATIENT.PHOTO.UPDATE',N'PATIENT',N'تحديث صورة المريض',N'Update patient photo',N'UPDATE',N'رفع أو تحديث صورة المريض.',1,150),
(N'PATIENT.QR.PRINT',N'PATIENT',N'طباعة رمز QR للمريض',N'Print patient QR',N'PRINT',N'طباعة بطاقة أو رمز QR للمريض.',1,160),
(N'PATIENT.CONTACT.MANAGE',N'PATIENT',N'إدارة مرافقين وجهات اتصال المريض',N'Manage patient contacts',N'MANAGE',N'إضافة وتعديل بيانات الاتصال الخاصة بالمريض.',1,170),
(N'PATIENT.DOCUMENT.VIEW',N'PATIENT',N'عرض مستندات المريض',N'View patient documents',N'VIEW',N'عرض الأرشيف الإلكتروني للمريض.',0,180),
(N'PATIENT.DOCUMENT.UPLOAD',N'PATIENT',N'رفع مستندات للمريض',N'Upload patient documents',N'CREATE',N'رفع مستندات أو صور أو نماذج طبية.',1,190),
(N'PATIENT.DOCUMENT.DELETE',N'PATIENT',N'حذف مستند مريض',N'Delete patient document',N'DELETE',N'حذف منطقي لمستند مرفق بملف المريض.',1,200),

(N'STAFF.VIEW',N'STAFF',N'عرض الموظفين',N'View staff',N'VIEW',N'عرض بيانات موظفي المركز.',0,300),
(N'STAFF.CREATE',N'STAFF',N'إضافة موظف',N'Create staff',N'CREATE',N'إضافة موظف جديد.',1,310),
(N'STAFF.UPDATE',N'STAFF',N'تعديل موظف',N'Update staff',N'UPDATE',N'تعديل بيانات الموظف.',1,320),
(N'STAFF.DEACTIVATE',N'STAFF',N'تعطيل موظف',N'Deactivate staff',N'DEACTIVATE',N'تعطيل سجل موظف دون حذف بياناته.',1,330),
(N'STAFF.LOOKUPS.MANAGE',N'STAFF',N'إدارة تصنيفات الموظفين',N'Manage staff lookups',N'MANAGE',N'إدارة التصنيفات وأنواع التعاقد والمرتبات.',1,340),

(N'SECURITY.USER.VIEW',N'SECURITY',N'عرض المستخدمين',N'View users',N'VIEW',N'عرض حسابات مستخدمي النظام.',0,400),
(N'SECURITY.USER.CREATE',N'SECURITY',N'إنشاء مستخدم',N'Create user',N'CREATE',N'إنشاء حساب مستخدم مربوط بموظف.',1,410),
(N'SECURITY.USER.UPDATE',N'SECURITY',N'تعديل مستخدم',N'Update user',N'UPDATE',N'تعديل بيانات حساب المستخدم.',1,420),
(N'SECURITY.USER.RESET_PASSWORD',N'SECURITY',N'تصفير كلمة المرور',N'Reset password',N'UPDATE',N'تصفير كلمة مرور المستخدم.',1,430),
(N'SECURITY.USER.DEACTIVATE',N'SECURITY',N'تعطيل مستخدم',N'Deactivate user',N'DEACTIVATE',N'تعطيل حساب مستخدم.',1,440),
(N'SECURITY.ROLE.ASSIGN',N'SECURITY',N'إسناد الأدوار',N'Assign roles',N'MANAGE',N'إسناد أو سحب أدوار المستخدم.',1,450),
(N'SECURITY.PERMISSION.VIEW',N'SECURITY',N'عرض الصلاحيات',N'View permissions',N'VIEW',N'عرض قائمة صلاحيات النظام.',0,460),
(N'SECURITY.PERMISSION.MANAGE',N'SECURITY',N'إدارة الصلاحيات',N'Manage permissions',N'MANAGE',N'إدارة ربط الصلاحيات بالأدوار.',1,470),
(N'SECURITY.SESSION.VIEW',N'SECURITY',N'عرض جلسات المستخدمين',N'View user sessions',N'VIEW',N'متابعة الجلسات النشطة.',0,480),
(N'SECURITY.SESSION.REVOKE',N'SECURITY',N'إنهاء جلسة مستخدم',N'Revoke user session',N'UPDATE',N'إنهاء جلسة مستخدم نشطة.',1,490),

(N'EMR.VIEW',N'EMR',N'عرض الملف الطبي',N'View EMR',N'VIEW',N'عرض الملف الطبي الإلكتروني للمريض.',0,500),
(N'EMR.DIAGNOSIS.MANAGE',N'EMR',N'إدارة التشخيصات',N'Manage diagnoses',N'MANAGE',N'إضافة وتعديل تشخيصات المريض.',1,510),
(N'EMR.ALLERGY.MANAGE',N'EMR',N'إدارة الحساسية',N'Manage allergies',N'MANAGE',N'إضافة وتعديل حساسية المريض.',1,520),
(N'EMR.COMORBIDITY.MANAGE',N'EMR',N'إدارة الأمراض المصاحبة',N'Manage comorbidities',N'MANAGE',N'إضافة وتعديل الأمراض المصاحبة.',1,530),
(N'EMR.VASCULAR_ACCESS.MANAGE',N'EMR',N'إدارة منفذ الغسيل',N'Manage vascular access',N'MANAGE',N'إدارة AVF أو القسطرة أو منفذ الغسيل.',1,540),
(N'EMR.CURRENT_MEDICATION.MANAGE',N'EMR',N'إدارة الأدوية الحالية',N'Manage current medications',N'MANAGE',N'إدارة الأدوية الحالية للمريض.',1,550),

(N'PRESCRIPTION.VIEW',N'PRESCRIPTION',N'عرض وصفة الغسيل',N'View dialysis prescription',N'VIEW',N'عرض وصفات الغسيل الحالية والسابقة.',0,600),
(N'PRESCRIPTION.CREATE',N'PRESCRIPTION',N'إنشاء وصفة غسيل',N'Create dialysis prescription',N'CREATE',N'إنشاء وصفة غسيل جديدة.',1,610),
(N'PRESCRIPTION.UPDATE',N'PRESCRIPTION',N'تعديل وصفة غسيل',N'Update dialysis prescription',N'UPDATE',N'تعديل وصفة غسيل غير معتمدة.',1,620),
(N'PRESCRIPTION.APPROVE',N'PRESCRIPTION',N'اعتماد وصفة الغسيل',N'Approve dialysis prescription',N'APPROVE',N'اعتماد الوصفة من الطبيب.',1,630),
(N'PRESCRIPTION.SIGN',N'PRESCRIPTION',N'التوقيع الإلكتروني على الوصفة',N'Electronic signature',N'SIGN',N'توقيع الوصفة إلكترونياً.',1,640),
(N'PRESCRIPTION.DEACTIVATE',N'PRESCRIPTION',N'إيقاف وصفة غسيل',N'Deactivate prescription',N'DEACTIVATE',N'إيقاف وصفة غسيل قديمة.',1,650),
(N'PRESCRIPTION.MEDICATION.MANAGE',N'PRESCRIPTION',N'إدارة أدوية وصفة الغسيل',N'Manage prescription medications',N'MANAGE',N'إضافة وتعديل أدوية أثناء الغسيل.',1,660),
(N'PRESCRIPTION.SYMPTOM.MANAGE',N'PRESCRIPTION',N'إدارة أعراض وصفة الغسيل',N'Manage prescription symptoms',N'MANAGE',N'تسجيل أعراض وملاحظات الوصفة.',1,670),

(N'SCHEDULE.VIEW',N'SCHEDULE',N'عرض جداول الغسيل',N'View dialysis schedules',N'VIEW',N'عرض جدول جلسات الغسيل.',0,700),
(N'SCHEDULE.CREATE',N'SCHEDULE',N'إنشاء جدول غسيل',N'Create dialysis schedule',N'CREATE',N'إضافة جدول غسيل للمريض.',1,710),
(N'SCHEDULE.UPDATE',N'SCHEDULE',N'تعديل جدول غسيل',N'Update dialysis schedule',N'UPDATE',N'تعديل أيام أو ورديات الغسيل.',1,720),
(N'SCHEDULE.CANCEL',N'SCHEDULE',N'إلغاء جدول غسيل',N'Cancel dialysis schedule',N'CANCEL',N'إيقاف أو إلغاء جدول غسيل.',1,730),

(N'SESSION.VIEW',N'SESSION',N'عرض جلسات الغسيل',N'View dialysis sessions',N'VIEW',N'عرض جلسات الغسيل اليومية والسابقة.',0,800),
(N'SESSION.CREATE',N'SESSION',N'إنشاء جلسة غسيل',N'Create dialysis session',N'CREATE',N'إنشاء جلسة غسيل للمريض.',1,810),
(N'SESSION.START',N'SESSION',N'بدء جلسة غسيل',N'Start session',N'UPDATE',N'بدء جلسة الغسيل الفعلية.',1,820),
(N'SESSION.UPDATE',N'SESSION',N'تعديل جلسة غسيل',N'Update session',N'UPDATE',N'تعديل بيانات الجلسة.',1,830),
(N'SESSION.CLOSE',N'SESSION',N'إغلاق جلسة غسيل',N'Close session',N'CLOSE',N'إغلاق جلسة الغسيل بعد الانتهاء.',1,840),
(N'SESSION.CANCEL',N'SESSION',N'إلغاء جلسة غسيل',N'Cancel session',N'CANCEL',N'إلغاء جلسة غسيل.',1,850),
(N'SESSION.EMERGENCY_STOP',N'SESSION',N'إيقاف طارئ للجلسة',N'Emergency stop',N'EMERGENCY',N'تسجيل إيقاف طارئ للجلسة.',1,860),
(N'SESSION.READING.ADD',N'SESSION',N'إضافة قراءة جلسة',N'Add session reading',N'CREATE',N'إضافة قراءة ضغط أو نبض أو SPO2 أو UF.',1,870),
(N'SESSION.READING.UPDATE',N'SESSION',N'تعديل قراءة جلسة',N'Update session reading',N'UPDATE',N'تعديل قراءة جلسة مدخلة.',1,880),
(N'SESSION.EVENT.ADD',N'SESSION',N'إضافة حدث جلسة',N'Add session event',N'CREATE',N'تسجيل حدث أو طارئ أثناء الجلسة.',1,890),
(N'SESSION.MEDICATION.ADD',N'SESSION',N'إضافة دواء أثناء الجلسة',N'Add session medication',N'CREATE',N'تسجيل دواء تم إعطاؤه أثناء الغسيل.',1,900),
(N'SESSION.CONSUMPTION.ADD',N'SESSION',N'تسجيل استهلاك جلسة',N'Add session consumption',N'CREATE',N'تسجيل استهلاك مستلزمات الجلسة.',1,910),
(N'SESSION.PRINT',N'SESSION',N'طباعة تقرير جلسة',N'Print session report',N'PRINT',N'طباعة تقرير جلسة الغسيل.',1,920),

(N'LAB.ORDER.VIEW',N'LAB',N'عرض طلبات التحاليل',N'View lab orders',N'VIEW',N'عرض طلبات التحاليل.',0,1000),
(N'LAB.ORDER.CREATE',N'LAB',N'إنشاء طلب تحليل',N'Create lab order',N'CREATE',N'إنشاء طلب تحليل للمريض.',1,1010),
(N'LAB.ORDER.UPDATE',N'LAB',N'تعديل طلب تحليل',N'Update lab order',N'UPDATE',N'تعديل طلب تحليل.',1,1020),
(N'LAB.ORDER.CANCEL',N'LAB',N'إلغاء طلب تحليل',N'Cancel lab order',N'CANCEL',N'إلغاء طلب تحليل.',1,1030),
(N'LAB.RESULT.VIEW',N'LAB',N'عرض نتائج التحاليل',N'View lab results',N'VIEW',N'عرض نتائج التحاليل للمريض.',0,1040),
(N'LAB.RESULT.ENTER',N'LAB',N'إدخال نتيجة تحليل',N'Enter lab result',N'CREATE',N'إدخال نتائج التحاليل.',1,1050),
(N'LAB.RESULT.UPDATE',N'LAB',N'تعديل نتيجة تحليل',N'Update lab result',N'UPDATE',N'تعديل نتيجة تحليل.',1,1060),
(N'LAB.RESULT.VERIFY',N'LAB',N'اعتماد نتيجة تحليل',N'Verify lab result',N'APPROVE',N'اعتماد نتيجة تحليل من المختبر.',1,1070),
(N'LAB.CRITICAL.ACK',N'LAB',N'تأكيد الاطلاع على نتيجة حرجة',N'Acknowledge critical lab',N'ACK',N'تأكيد الاطلاع على نتيجة تحليل حرجة.',1,1080),
(N'LAB.TREND.VIEW',N'LAB',N'عرض منحنيات التحاليل',N'View lab trends',N'VIEW',N'عرض مقارنة تاريخية ومنحنيات التحاليل.',0,1090),

(N'EVALUATION.VIEW',N'EVALUATION',N'عرض التقييم الشهري',N'View monthly evaluation',N'VIEW',N'عرض التقييمات الشهرية.',0,1100),
(N'EVALUATION.CREATE',N'EVALUATION',N'إنشاء تقييم شهري',N'Create monthly evaluation',N'CREATE',N'إنشاء تقييم شهري للمريض.',1,1110),
(N'EVALUATION.UPDATE',N'EVALUATION',N'تعديل تقييم شهري',N'Update monthly evaluation',N'UPDATE',N'تعديل التقييم الشهري.',1,1120),
(N'EVALUATION.LOCK',N'EVALUATION',N'قفل التقييم الشهري',N'Lock monthly evaluation',N'APPROVE',N'قفل أو اعتماد التقييم الشهري.',1,1130),
(N'MANAGEMENT_PLAN.VIEW',N'EVALUATION',N'عرض خطة العلاج',N'View management plan',N'VIEW',N'عرض خطة العلاج والمتابعة.',0,1140),
(N'MANAGEMENT_PLAN.CREATE',N'EVALUATION',N'إنشاء خطة علاج',N'Create management plan',N'CREATE',N'إضافة خطة علاج أو متابعة.',1,1150),
(N'MANAGEMENT_PLAN.UPDATE',N'EVALUATION',N'تعديل خطة علاج',N'Update management plan',N'UPDATE',N'تعديل خطة علاج.',1,1160),
(N'MANAGEMENT_PLAN.CLOSE',N'EVALUATION',N'إغلاق خطة علاج',N'Close management plan',N'CLOSE',N'إغلاق بند متابعة أو خطة علاج.',1,1170),

(N'INFECTION.VIEW',N'INFECTION',N'عرض مكافحة العدوى',N'View infection control',N'VIEW',N'عرض بيانات العدوى والتصنيفات.',0,1200),
(N'INFECTION.STATUS.UPDATE',N'INFECTION',N'تحديث حالة عدوى المريض',N'Update infection status',N'UPDATE',N'تحديث حالة العدوى الحالية للمريض.',1,1210),
(N'INFECTION.SCREENING.CREATE',N'INFECTION',N'إضافة فحص عدوى',N'Create infection screening',N'CREATE',N'إضافة فحص HIV/HCV/HBV.',1,1220),
(N'INFECTION.SCREENING.UPDATE',N'INFECTION',N'تعديل فحص عدوى',N'Update infection screening',N'UPDATE',N'تعديل نتيجة فحص عدوى.',1,1230),
(N'INFECTION.INCIDENT.CREATE',N'INFECTION',N'تسجيل حادثة عدوى',N'Create infection incident',N'CREATE',N'تسجيل حادثة أو مخالفة مكافحة عدوى.',1,1240),
(N'INFECTION.INCIDENT.UPDATE',N'INFECTION',N'تعديل حادثة عدوى',N'Update infection incident',N'UPDATE',N'تعديل حادثة عدوى.',1,1250),
(N'INFECTION.INCIDENT.CLOSE',N'INFECTION',N'إغلاق حادثة عدوى',N'Close infection incident',N'CLOSE',N'إغلاق حادثة عدوى بعد الإجراء.',1,1260),
(N'INFECTION.ROOM_ASSIGN',N'INFECTION',N'تخصيص غرف العدوى',N'Assign infection rooms',N'MANAGE',N'تخصيص غرف عزل حسب نوع العدوى.',1,1270),
(N'INFECTION.MACHINE_ASSIGN',N'INFECTION',N'تخصيص أجهزة العدوى',N'Assign infection machines',N'MANAGE',N'تخصيص أجهزة غسيل حسب نوع العدوى.',1,1280),
(N'INFECTION.DASHBOARD.VIEW',N'INFECTION',N'عرض لوحة مكافحة العدوى',N'View infection dashboard',N'VIEW',N'عرض خريطة ومؤشرات العدوى.',0,1290),

(N'PHARMACY.MEDICATION.VIEW',N'PHARMACY',N'عرض الأدوية',N'View medications',N'VIEW',N'عرض دليل الأدوية.',0,1300),
(N'PHARMACY.MEDICATION.CREATE',N'PHARMACY',N'إضافة دواء',N'Create medication',N'CREATE',N'إضافة دواء جديد.',1,1310),
(N'PHARMACY.MEDICATION.UPDATE',N'PHARMACY',N'تعديل دواء',N'Update medication',N'UPDATE',N'تعديل بيانات دواء.',1,1320),
(N'PHARMACY.MEDICATION.DEACTIVATE',N'PHARMACY',N'تعطيل دواء',N'Deactivate medication',N'DEACTIVATE',N'تعطيل دواء من الاستخدام.',1,1330),
(N'PHARMACY.DISPENSE.VIEW',N'PHARMACY',N'عرض صرف الأدوية',N'View dispensing',N'VIEW',N'عرض عمليات صرف الأدوية.',0,1340),
(N'PHARMACY.DISPENSE.CREATE',N'PHARMACY',N'صرف دواء',N'Dispense medication',N'CREATE',N'صرف دواء لمريض.',1,1350),
(N'PHARMACY.DISPENSE.CANCEL',N'PHARMACY',N'إلغاء صرف دواء',N'Cancel dispensing',N'CANCEL',N'إلغاء عملية صرف دواء.',1,1360),

(N'INVENTORY.ITEM.VIEW',N'INVENTORY',N'عرض الأصناف',N'View inventory items',N'VIEW',N'عرض أصناف المخزون.',0,1400),
(N'INVENTORY.ITEM.CREATE',N'INVENTORY',N'إضافة صنف',N'Create inventory item',N'CREATE',N'إضافة صنف مخزون.',1,1410),
(N'INVENTORY.ITEM.UPDATE',N'INVENTORY',N'تعديل صنف',N'Update inventory item',N'UPDATE',N'تعديل بيانات صنف مخزون.',1,1420),
(N'INVENTORY.ITEM.DEACTIVATE',N'INVENTORY',N'تعطيل صنف',N'Deactivate inventory item',N'DEACTIVATE',N'تعطيل صنف من المخزون.',1,1430),
(N'INVENTORY.BATCH.CREATE',N'INVENTORY',N'إضافة دفعة مخزون',N'Create batch',N'CREATE',N'إضافة Batch أو تاريخ صلاحية.',1,1440),
(N'INVENTORY.BATCH.UPDATE',N'INVENTORY',N'تعديل دفعة مخزون',N'Update batch',N'UPDATE',N'تعديل بيانات Batch.',1,1450),
(N'INVENTORY.STOCK.VIEW',N'INVENTORY',N'عرض حركة المخزون',N'View stock',N'VIEW',N'عرض أرصدة وحركة المخزون.',0,1460),
(N'INVENTORY.STOCK.RECEIVE',N'INVENTORY',N'توريد مخزون',N'Receive stock',N'CREATE',N'إضافة كمية واردة للمخزون.',1,1470),
(N'INVENTORY.STOCK.ISSUE',N'INVENTORY',N'صرف مخزون',N'Issue stock',N'CREATE',N'صرف كمية من المخزون.',1,1480),
(N'INVENTORY.STOCK.ADJUST',N'INVENTORY',N'تسوية مخزون',N'Adjust stock',N'UPDATE',N'تسوية كمية مخزون.',1,1490),
(N'INVENTORY.STOCK.TRANSFER',N'INVENTORY',N'نقل مخزون',N'Transfer stock',N'UPDATE',N'نقل كمية بين مواقع المخزون.',1,1500),
(N'INVENTORY.EXPIRY.VIEW',N'INVENTORY',N'عرض الصلاحيات المنتهية والقريبة',N'View expiry alerts',N'VIEW',N'عرض تنبيهات انتهاء الصلاحية.',0,1510),

(N'DEVICE.VIEW',N'DEVICE',N'عرض الأجهزة الطبية',N'View devices',N'VIEW',N'عرض أجهزة الغسيل والأجهزة الطبية.',0,1600),
(N'DEVICE.CREATE',N'DEVICE',N'إضافة جهاز',N'Create device',N'CREATE',N'إضافة جهاز غسيل أو جهاز طبي.',1,1610),
(N'DEVICE.UPDATE',N'DEVICE',N'تعديل جهاز',N'Update device',N'UPDATE',N'تعديل بيانات جهاز.',1,1620),
(N'DEVICE.DEACTIVATE',N'DEVICE',N'تعطيل جهاز',N'Deactivate device',N'DEACTIVATE',N'إخراج جهاز من الاستخدام.',1,1630),
(N'DEVICE.STATUS.UPDATE',N'DEVICE',N'تحديث حالة جهاز',N'Update device status',N'UPDATE',N'تغيير حالة الجهاز جاهز/صيانة/خارج الخدمة.',1,1640),
(N'DEVICE.MAINTENANCE.CREATE',N'DEVICE',N'إضافة صيانة جهاز',N'Create maintenance',N'CREATE',N'تسجيل عملية صيانة.',1,1650),
(N'DEVICE.MAINTENANCE.UPDATE',N'DEVICE',N'تعديل صيانة جهاز',N'Update maintenance',N'UPDATE',N'تعديل سجل صيانة.',1,1660),
(N'DEVICE.MAINTENANCE.CLOSE',N'DEVICE',N'إغلاق صيانة جهاز',N'Close maintenance',N'CLOSE',N'إنهاء عملية صيانة.',1,1670),

(N'ATTENDANCE.VIEW',N'ATTENDANCE',N'عرض الحضور والورديات',N'View attendance',N'VIEW',N'عرض حضور الموظفين والورديات.',0,1700),
(N'ATTENDANCE.CHECKIN',N'ATTENDANCE',N'تسجيل حضور',N'Check in',N'CREATE',N'تسجيل حضور موظف.',1,1710),
(N'ATTENDANCE.CHECKOUT',N'ATTENDANCE',N'تسجيل انصراف',N'Check out',N'UPDATE',N'تسجيل انصراف موظف.',1,1720),
(N'ATTENDANCE.MANAGE',N'ATTENDANCE',N'إدارة الحضور والورديات',N'Manage attendance',N'MANAGE',N'تعديل وإدارة سجلات الحضور والورديات.',1,1730),

(N'REPORT.VIEW',N'REPORT',N'عرض التقارير',N'View reports',N'VIEW',N'عرض شاشة التقارير.',0,1800),
(N'REPORT.EXPORT',N'REPORT',N'تصدير التقارير',N'Export reports',N'EXPORT',N'تصدير التقارير PDF أو Excel.',1,1810),
(N'REPORT.PATIENT',N'REPORT',N'تقارير المرضى',N'Patient reports',N'VIEW',N'عرض تقارير المرضى.',0,1820),
(N'REPORT.SESSION',N'REPORT',N'تقارير الجلسات',N'Session reports',N'VIEW',N'عرض تقارير جلسات الغسيل.',0,1830),
(N'REPORT.LAB',N'REPORT',N'تقارير المختبر',N'Lab reports',N'VIEW',N'عرض تقارير التحاليل.',0,1840),
(N'REPORT.INFECTION',N'REPORT',N'تقارير مكافحة العدوى',N'Infection reports',N'VIEW',N'عرض تقارير العدوى.',0,1850),
(N'REPORT.INVENTORY',N'REPORT',N'تقارير المخزون',N'Inventory reports',N'VIEW',N'عرض تقارير المخزون والاستهلاك.',0,1860),
(N'REPORT.FINANCIAL',N'REPORT',N'تقارير التكلفة',N'Cost reports',N'VIEW',N'عرض تقارير التكلفة والاستهلاك المالي.',0,1870),

(N'ALERT.VIEW',N'ALERT',N'عرض التنبيهات',N'View alerts',N'VIEW',N'عرض تنبيهات النظام.',0,1900),
(N'ALERT.ACK',N'ALERT',N'تأكيد التنبيه',N'Acknowledge alert',N'ACK',N'تأكيد الاطلاع على تنبيه.',1,1910),
(N'ALERT.RULE.MANAGE',N'ALERT',N'إدارة قواعد التنبيه',N'Manage alert rules',N'MANAGE',N'تفعيل أو تعديل قواعد التنبيه.',1,1920),

(N'AUDIT.VIEW',N'AUDIT',N'عرض سجل التدقيق',N'View audit log',N'VIEW',N'عرض سجل عمليات النظام.',0,2000),
(N'AUDIT.EXPORT',N'AUDIT',N'تصدير سجل التدقيق',N'Export audit log',N'EXPORT',N'تصدير سجل العمليات.',1,2010),

(N'RADIOLOGY.ORDER.VIEW',N'RADIOLOGY',N'عرض طلبات الأشعة',N'View radiology orders',N'VIEW',N'عرض طلبات الأشعة.',0,2100),
(N'RADIOLOGY.ORDER.CREATE',N'RADIOLOGY',N'إنشاء طلب أشعة',N'Create radiology order',N'CREATE',N'إنشاء طلب أشعة للمريض.',1,2110),
(N'RADIOLOGY.RESULT.ENTER',N'RADIOLOGY',N'إدخال نتيجة أشعة',N'Enter radiology result',N'CREATE',N'إدخال نتيجة أو تقرير أشعة.',1,2120),
(N'RADIOLOGY.RESULT.VIEW',N'RADIOLOGY',N'عرض نتائج الأشعة',N'View radiology results',N'VIEW',N'عرض تقارير ونتائج الأشعة.',0,2130),

(N'SYSTEM.LOOKUP.VIEW',N'SYSTEM',N'عرض البيانات المرجعية',N'View lookup data',N'VIEW',N'عرض القوائم المرجعية للنظام.',0,2200),
(N'SYSTEM.LOOKUP.MANAGE',N'SYSTEM',N'إدارة البيانات المرجعية',N'Manage lookup data',N'MANAGE',N'إدارة القوائم المرجعية للنظام.',1,2210),
(N'SYSTEM.SETTINGS.MANAGE',N'SYSTEM',N'إدارة إعدادات النظام',N'Manage system settings',N'MANAGE',N'تعديل إعدادات النظام العامة.',1,2220),
(N'SYSTEM.BACKUP.VIEW',N'SYSTEM',N'عرض النسخ الاحتياطي',N'View backup status',N'VIEW',N'عرض حالة النسخ الاحتياطي.',0,2230),
(N'SYSTEM.BACKUP.RUN',N'SYSTEM',N'تشغيل نسخة احتياطية',N'Run backup',N'CREATE',N'تشغيل نسخة احتياطية يدوية.',1,2240);

INSERT INTO sec.Permissions (PermissionCode, PermissionNameAr, PermissionNameEn, ModuleCode, OperationType, DescriptionAr, RequiresAudit, SortOrder, IsActive)
SELECT s.PermissionCode, s.PermissionNameAr, s.PermissionNameEn, s.ModuleCode, s.OperationType, s.DescriptionAr, s.RequiresAudit, s.SortOrder, 1
FROM #PermissionSeed s
WHERE NOT EXISTS (SELECT 1 FROM sec.Permissions p WHERE p.PermissionCode = s.PermissionCode);

UPDATE p
SET p.PermissionNameAr = s.PermissionNameAr,
    p.PermissionNameEn = s.PermissionNameEn,
    p.ModuleCode = s.ModuleCode,
    p.OperationType = s.OperationType,
    p.DescriptionAr = s.DescriptionAr,
    p.RequiresAudit = s.RequiresAudit,
    p.SortOrder = s.SortOrder,
    p.IsActive = 1
FROM sec.Permissions p
JOIN #PermissionSeed s ON s.PermissionCode = p.PermissionCode;
GO

IF OBJECT_ID('tempdb..#RolePermissionSeed') IS NOT NULL DROP TABLE #RolePermissionSeed;
CREATE TABLE #RolePermissionSeed (
    RoleCode NVARCHAR(50) COLLATE DATABASE_DEFAULT NOT NULL,
    PermissionCode NVARCHAR(100) COLLATE DATABASE_DEFAULT NOT NULL,
    PRIMARY KEY (RoleCode, PermissionCode)
);

INSERT INTO #RolePermissionSeed (RoleCode, PermissionCode)
SELECT N'ADMIN', PermissionCode FROM sec.Permissions WHERE IsActive = 1;

INSERT INTO #RolePermissionSeed (RoleCode, PermissionCode)
VALUES
(N'DOCTOR',N'DASHBOARD.VIEW'),(N'DOCTOR',N'DASHBOARD.KPI.VIEW'),
(N'DOCTOR',N'PATIENT.VIEW'),(N'DOCTOR',N'PATIENT.SEARCH'),(N'DOCTOR',N'PATIENT.DOCUMENT.VIEW'),
(N'DOCTOR',N'EMR.VIEW'),(N'DOCTOR',N'EMR.DIAGNOSIS.MANAGE'),(N'DOCTOR',N'EMR.ALLERGY.MANAGE'),(N'DOCTOR',N'EMR.COMORBIDITY.MANAGE'),(N'DOCTOR',N'EMR.VASCULAR_ACCESS.MANAGE'),(N'DOCTOR',N'EMR.CURRENT_MEDICATION.MANAGE'),
(N'DOCTOR',N'PRESCRIPTION.VIEW'),(N'DOCTOR',N'PRESCRIPTION.CREATE'),(N'DOCTOR',N'PRESCRIPTION.UPDATE'),(N'DOCTOR',N'PRESCRIPTION.APPROVE'),(N'DOCTOR',N'PRESCRIPTION.SIGN'),(N'DOCTOR',N'PRESCRIPTION.DEACTIVATE'),(N'DOCTOR',N'PRESCRIPTION.MEDICATION.MANAGE'),(N'DOCTOR',N'PRESCRIPTION.SYMPTOM.MANAGE'),
(N'DOCTOR',N'SCHEDULE.VIEW'),(N'DOCTOR',N'SESSION.VIEW'),(N'DOCTOR',N'SESSION.EVENT.ADD'),(N'DOCTOR',N'SESSION.EMERGENCY_STOP'),(N'DOCTOR',N'SESSION.PRINT'),
(N'DOCTOR',N'LAB.ORDER.VIEW'),(N'DOCTOR',N'LAB.ORDER.CREATE'),(N'DOCTOR',N'LAB.RESULT.VIEW'),(N'DOCTOR',N'LAB.CRITICAL.ACK'),(N'DOCTOR',N'LAB.TREND.VIEW'),
(N'DOCTOR',N'EVALUATION.VIEW'),(N'DOCTOR',N'EVALUATION.CREATE'),(N'DOCTOR',N'EVALUATION.UPDATE'),(N'DOCTOR',N'EVALUATION.LOCK'),(N'DOCTOR',N'MANAGEMENT_PLAN.VIEW'),(N'DOCTOR',N'MANAGEMENT_PLAN.CREATE'),(N'DOCTOR',N'MANAGEMENT_PLAN.UPDATE'),(N'DOCTOR',N'MANAGEMENT_PLAN.CLOSE'),
(N'DOCTOR',N'INFECTION.VIEW'),(N'DOCTOR',N'RADIOLOGY.ORDER.VIEW'),(N'DOCTOR',N'RADIOLOGY.ORDER.CREATE'),(N'DOCTOR',N'RADIOLOGY.RESULT.VIEW'),(N'DOCTOR',N'ALERT.VIEW'),(N'DOCTOR',N'ALERT.ACK'),

(N'NURSE',N'DASHBOARD.VIEW'),(N'NURSE',N'PATIENT.VIEW'),(N'NURSE',N'PATIENT.SEARCH'),(N'NURSE',N'PATIENT.DOCUMENT.VIEW'),
(N'NURSE',N'EMR.VIEW'),(N'NURSE',N'PRESCRIPTION.VIEW'),(N'NURSE',N'SCHEDULE.VIEW'),
(N'NURSE',N'SESSION.VIEW'),(N'NURSE',N'SESSION.CREATE'),(N'NURSE',N'SESSION.START'),(N'NURSE',N'SESSION.UPDATE'),(N'NURSE',N'SESSION.CLOSE'),(N'NURSE',N'SESSION.CANCEL'),(N'NURSE',N'SESSION.EMERGENCY_STOP'),(N'NURSE',N'SESSION.READING.ADD'),(N'NURSE',N'SESSION.READING.UPDATE'),(N'NURSE',N'SESSION.EVENT.ADD'),(N'NURSE',N'SESSION.MEDICATION.ADD'),(N'NURSE',N'SESSION.CONSUMPTION.ADD'),(N'NURSE',N'SESSION.PRINT'),
(N'NURSE',N'LAB.RESULT.VIEW'),(N'NURSE',N'LAB.TREND.VIEW'),(N'NURSE',N'INFECTION.VIEW'),(N'NURSE',N'ALERT.VIEW'),(N'NURSE',N'ALERT.ACK'),

(N'LAB',N'DASHBOARD.VIEW'),(N'LAB',N'PATIENT.VIEW'),(N'LAB',N'PATIENT.SEARCH'),
(N'LAB',N'LAB.ORDER.VIEW'),(N'LAB',N'LAB.ORDER.CREATE'),(N'LAB',N'LAB.ORDER.UPDATE'),(N'LAB',N'LAB.ORDER.CANCEL'),(N'LAB',N'LAB.RESULT.VIEW'),(N'LAB',N'LAB.RESULT.ENTER'),(N'LAB',N'LAB.RESULT.UPDATE'),(N'LAB',N'LAB.RESULT.VERIFY'),(N'LAB',N'LAB.CRITICAL.ACK'),(N'LAB',N'LAB.TREND.VIEW'),
(N'LAB',N'REPORT.LAB'),(N'LAB',N'ALERT.VIEW'),(N'LAB',N'ALERT.ACK'),

(N'PHARMACY',N'DASHBOARD.VIEW'),(N'PHARMACY',N'PATIENT.VIEW'),(N'PHARMACY',N'PATIENT.SEARCH'),
(N'PHARMACY',N'PHARMACY.MEDICATION.VIEW'),(N'PHARMACY',N'PHARMACY.MEDICATION.CREATE'),(N'PHARMACY',N'PHARMACY.MEDICATION.UPDATE'),(N'PHARMACY',N'PHARMACY.MEDICATION.DEACTIVATE'),(N'PHARMACY',N'PHARMACY.DISPENSE.VIEW'),(N'PHARMACY',N'PHARMACY.DISPENSE.CREATE'),(N'PHARMACY',N'PHARMACY.DISPENSE.CANCEL'),
(N'PHARMACY',N'INVENTORY.ITEM.VIEW'),(N'PHARMACY',N'INVENTORY.STOCK.VIEW'),(N'PHARMACY',N'INVENTORY.STOCK.ISSUE'),(N'PHARMACY',N'INVENTORY.EXPIRY.VIEW'),(N'PHARMACY',N'ALERT.VIEW'),(N'PHARMACY',N'ALERT.ACK'),

(N'RECEPTION',N'DASHBOARD.VIEW'),(N'RECEPTION',N'PATIENT.VIEW'),(N'RECEPTION',N'PATIENT.SEARCH'),(N'RECEPTION',N'PATIENT.CREATE'),(N'RECEPTION',N'PATIENT.UPDATE'),(N'RECEPTION',N'PATIENT.PHOTO.UPDATE'),(N'RECEPTION',N'PATIENT.QR.PRINT'),(N'RECEPTION',N'PATIENT.CONTACT.MANAGE'),(N'RECEPTION',N'PATIENT.DOCUMENT.VIEW'),(N'RECEPTION',N'PATIENT.DOCUMENT.UPLOAD'),
(N'RECEPTION',N'SCHEDULE.VIEW'),(N'RECEPTION',N'SCHEDULE.CREATE'),(N'RECEPTION',N'SCHEDULE.UPDATE'),(N'RECEPTION',N'SCHEDULE.CANCEL'),(N'RECEPTION',N'ALERT.VIEW'),

(N'INFECTION_CONTROL',N'DASHBOARD.VIEW'),(N'INFECTION_CONTROL',N'PATIENT.VIEW'),(N'INFECTION_CONTROL',N'PATIENT.SEARCH'),(N'INFECTION_CONTROL',N'SESSION.VIEW'),(N'INFECTION_CONTROL',N'SCHEDULE.VIEW'),
(N'INFECTION_CONTROL',N'LAB.RESULT.VIEW'),(N'INFECTION_CONTROL',N'LAB.TREND.VIEW'),
(N'INFECTION_CONTROL',N'INFECTION.VIEW'),(N'INFECTION_CONTROL',N'INFECTION.STATUS.UPDATE'),(N'INFECTION_CONTROL',N'INFECTION.SCREENING.CREATE'),(N'INFECTION_CONTROL',N'INFECTION.SCREENING.UPDATE'),(N'INFECTION_CONTROL',N'INFECTION.INCIDENT.CREATE'),(N'INFECTION_CONTROL',N'INFECTION.INCIDENT.UPDATE'),(N'INFECTION_CONTROL',N'INFECTION.INCIDENT.CLOSE'),(N'INFECTION_CONTROL',N'INFECTION.ROOM_ASSIGN'),(N'INFECTION_CONTROL',N'INFECTION.MACHINE_ASSIGN'),(N'INFECTION_CONTROL',N'INFECTION.DASHBOARD.VIEW'),
(N'INFECTION_CONTROL',N'REPORT.INFECTION'),(N'INFECTION_CONTROL',N'ALERT.VIEW'),(N'INFECTION_CONTROL',N'ALERT.ACK'),

(N'MANAGEMENT',N'DASHBOARD.VIEW'),(N'MANAGEMENT',N'DASHBOARD.KPI.VIEW'),(N'MANAGEMENT',N'PATIENT.VIEW'),(N'MANAGEMENT',N'PATIENT.SEARCH'),(N'MANAGEMENT',N'STAFF.VIEW'),(N'MANAGEMENT',N'SESSION.VIEW'),(N'MANAGEMENT',N'LAB.RESULT.VIEW'),(N'MANAGEMENT',N'INFECTION.VIEW'),(N'MANAGEMENT',N'PHARMACY.DISPENSE.VIEW'),(N'MANAGEMENT',N'INVENTORY.STOCK.VIEW'),(N'MANAGEMENT',N'DEVICE.VIEW'),(N'MANAGEMENT',N'ATTENDANCE.VIEW'),
(N'MANAGEMENT',N'REPORT.VIEW'),(N'MANAGEMENT',N'REPORT.EXPORT'),(N'MANAGEMENT',N'REPORT.PATIENT'),(N'MANAGEMENT',N'REPORT.SESSION'),(N'MANAGEMENT',N'REPORT.LAB'),(N'MANAGEMENT',N'REPORT.INFECTION'),(N'MANAGEMENT',N'REPORT.INVENTORY'),(N'MANAGEMENT',N'REPORT.FINANCIAL'),(N'MANAGEMENT',N'AUDIT.VIEW'),(N'MANAGEMENT',N'ALERT.VIEW'),

(N'TECH_SUPPORT',N'DASHBOARD.VIEW'),(N'TECH_SUPPORT',N'STAFF.VIEW'),(N'TECH_SUPPORT',N'SECURITY.USER.VIEW'),(N'TECH_SUPPORT',N'SECURITY.USER.CREATE'),(N'TECH_SUPPORT',N'SECURITY.USER.UPDATE'),(N'TECH_SUPPORT',N'SECURITY.USER.RESET_PASSWORD'),(N'TECH_SUPPORT',N'SECURITY.USER.DEACTIVATE'),(N'TECH_SUPPORT',N'SECURITY.ROLE.ASSIGN'),(N'TECH_SUPPORT',N'SECURITY.PERMISSION.VIEW'),(N'TECH_SUPPORT',N'SECURITY.PERMISSION.MANAGE'),(N'TECH_SUPPORT',N'SECURITY.SESSION.VIEW'),(N'TECH_SUPPORT',N'SECURITY.SESSION.REVOKE'),
(N'TECH_SUPPORT',N'DEVICE.VIEW'),(N'TECH_SUPPORT',N'DEVICE.STATUS.UPDATE'),(N'TECH_SUPPORT',N'SYSTEM.LOOKUP.VIEW'),(N'TECH_SUPPORT',N'SYSTEM.LOOKUP.MANAGE'),(N'TECH_SUPPORT',N'SYSTEM.SETTINGS.MANAGE'),(N'TECH_SUPPORT',N'SYSTEM.BACKUP.VIEW'),(N'TECH_SUPPORT',N'SYSTEM.BACKUP.RUN'),(N'TECH_SUPPORT',N'AUDIT.VIEW'),(N'TECH_SUPPORT',N'AUDIT.EXPORT'),(N'TECH_SUPPORT',N'ALERT.VIEW'),(N'TECH_SUPPORT',N'ALERT.RULE.MANAGE');

INSERT INTO sec.RolePermissions (RoleID, PermissionID)
SELECT r.RoleID, p.PermissionID
FROM #RolePermissionSeed rp
JOIN sec.Roles r ON r.RoleCode = rp.RoleCode
JOIN sec.Permissions p ON p.PermissionCode = rp.PermissionCode
WHERE NOT EXISTS (
    SELECT 1
    FROM sec.RolePermissions existing
    WHERE existing.RoleID = r.RoleID
      AND existing.PermissionID = p.PermissionID
);
GO

PRINT N'Migration 003 completed: full permissions matrix seeded.';
GO
