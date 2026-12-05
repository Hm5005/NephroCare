/*
  NephroCareSys Migration 007
  Simplify permissions matrix and fix Arabic text encoding.

  IMPORTANT:
  Run this script with UTF-8 input, for example:
  sqlcmd -f 65001 -S "HIESHAM0\SQL_SERVER2014" -U <admin_login> -P "<password>" -d NephroCareSys -b -i "...\007_simplify_permissions_fix_arabic.sql"
*/

USE [NephroCareSys];
GO

SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

/* ============================================================
   1) Fix Arabic role names
   ============================================================ */

UPDATE sec.Roles SET RoleNameAr = N'مدير النظام' WHERE RoleCode = N'ADMIN';
UPDATE sec.Roles SET RoleNameAr = N'طبيب' WHERE RoleCode = N'DOCTOR';
UPDATE sec.Roles SET RoleNameAr = N'تمريض' WHERE RoleCode = N'NURSE';
UPDATE sec.Roles SET RoleNameAr = N'المختبر' WHERE RoleCode = N'LAB';
UPDATE sec.Roles SET RoleNameAr = N'الصيدلية' WHERE RoleCode = N'PHARMACY';
UPDATE sec.Roles SET RoleNameAr = N'التسجيل' WHERE RoleCode = N'RECEPTION';
UPDATE sec.Roles SET RoleNameAr = N'مكافحة العدوى' WHERE RoleCode = N'INFECTION_CONTROL';
UPDATE sec.Roles SET RoleNameAr = N'الإدارة' WHERE RoleCode = N'MANAGEMENT';
UPDATE sec.Roles SET RoleNameAr = N'الدعم الفني' WHERE RoleCode = N'TECH_SUPPORT';
GO

/* ============================================================
   2) Replace granular permissions with a simpler practical model
   ============================================================ */

DELETE FROM sec.RolePermissions;
DELETE FROM sec.Permissions;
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
(N'DASHBOARD.VIEW', N'DASHBOARD', N'عرض لوحة التحكم', N'View dashboard', N'VIEW', N'عرض المؤشرات والتنبيهات العامة.', 0, 10),

(N'PATIENT.VIEW', N'PATIENT', N'عرض المرضى', N'View patients', N'VIEW', N'عرض بيانات المرضى والبطاقة المختصرة.', 0, 100),
(N'PATIENT.MANAGE', N'PATIENT', N'إدارة المرضى', N'Manage patients', N'MANAGE', N'إضافة وتعديل بيانات المرضى وجهات الاتصال.', 1, 110),
(N'PATIENT.ARCHIVE', N'PATIENT', N'أرشفة مستندات المرضى', N'Patient archive', N'MANAGE', N'رفع وإدارة مستندات وموافقات المرضى.', 1, 120),
(N'PATIENT.CARD', N'PATIENT', N'إدارة البطاقة الذكية', N'Manage smart card', N'MANAGE', N'إصدار ومسح بطاقة المريض و QR.', 1, 130),

(N'STAFF.VIEW', N'STAFF', N'عرض الموظفين', N'View staff', N'VIEW', N'عرض بيانات الكوادر والموظفين.', 0, 200),
(N'STAFF.MANAGE', N'STAFF', N'إدارة الموظفين', N'Manage staff', N'MANAGE', N'إضافة وتعديل الموظفين والتخصصات وساعات العمل.', 1, 210),

(N'SECURITY.VIEW', N'SECURITY', N'عرض المستخدمين والصلاحيات', N'View users and permissions', N'VIEW', N'عرض المستخدمين والأدوار والصلاحيات.', 0, 300),
(N'SECURITY.MANAGE', N'SECURITY', N'إدارة المستخدمين والصلاحيات', N'Manage users and permissions', N'MANAGE', N'إدارة المستخدمين والأدوار وربط الصلاحيات.', 1, 310),

(N'EMR.VIEW', N'EMR', N'عرض الملف الطبي', N'View EMR', N'VIEW', N'عرض الملف الطبي والزيارات والتشخيصات.', 0, 400),
(N'EMR.MANAGE', N'EMR', N'إدارة الملف الطبي', N'Manage EMR', N'MANAGE', N'تسجيل التشخيصات والزيارات والخطط والتحويلات.', 1, 410),

(N'PRESCRIPTION.VIEW', N'PRESCRIPTION', N'عرض وصفات الغسيل', N'View prescriptions', N'VIEW', N'عرض وصفات الغسيل الحالية والسابقة.', 0, 500),
(N'PRESCRIPTION.MANAGE', N'PRESCRIPTION', N'إدارة وصفات الغسيل', N'Manage prescriptions', N'MANAGE', N'إنشاء وتعديل وصفات الغسيل والأدوية والأعراض.', 1, 510),
(N'PRESCRIPTION.APPROVE', N'PRESCRIPTION', N'اعتماد وصفات الغسيل', N'Approve prescriptions', N'APPROVE', N'اعتماد وتوقيع وصفات الغسيل.', 1, 520),

(N'SESSION.VIEW', N'SESSION', N'عرض جلسات الغسيل', N'View sessions', N'VIEW', N'عرض جلسات الغسيل اليومية والسابقة.', 0, 600),
(N'SESSION.MANAGE', N'SESSION', N'إدارة جلسات الغسيل', N'Manage sessions', N'MANAGE', N'إنشاء وبدء وإغلاق وإلغاء الجلسات.', 1, 610),
(N'SESSION.MONITOR', N'SESSION', N'متابعة قراءات الجلسة', N'Monitor session', N'MANAGE', N'تسجيل القراءات والأحداث والطوارئ أثناء الجلسة.', 1, 620),
(N'SESSION.ORDERS', N'SESSION', N'إدارة طلبات الجلسة', N'Manage session orders', N'MANAGE', N'طلبات التحاليل والأشعة والأدوية والإجراءات داخل الجلسة.', 1, 630),
(N'SESSION.ATTENDANCE', N'SESSION', N'حضور وغياب الجلسات', N'Session attendance', N'MANAGE', N'تسجيل حضور وغياب المرضى عن جلسات الغسيل.', 1, 640),

(N'LAB.VIEW', N'LAB', N'عرض المختبر', N'View lab', N'VIEW', N'عرض طلبات ونتائج التحاليل.', 0, 700),
(N'LAB.MANAGE', N'LAB', N'إدارة المختبر', N'Manage lab', N'MANAGE', N'إدارة طلبات التحاليل والعينات.', 1, 710),
(N'LAB.RESULTS', N'LAB', N'إدخال واعتماد نتائج التحاليل', N'Manage lab results', N'APPROVE', N'إدخال وتعديل واعتماد نتائج التحاليل.', 1, 720),

(N'RADIOLOGY.VIEW', N'RADIOLOGY', N'عرض الأشعة', N'View radiology', N'VIEW', N'عرض طلبات ونتائج الأشعة.', 0, 800),
(N'RADIOLOGY.MANAGE', N'RADIOLOGY', N'إدارة الأشعة', N'Manage radiology', N'MANAGE', N'إدارة طلبات ونتائج الأشعة.', 1, 810),

(N'INFECTION.VIEW', N'INFECTION', N'عرض مكافحة العدوى', N'View infection control', N'VIEW', N'عرض حالات العدوى ولوحاتها.', 0, 900),
(N'INFECTION.MANAGE', N'INFECTION', N'إدارة مكافحة العدوى', N'Manage infection control', N'MANAGE', N'إدارة التصنيف والعزل والحوادث.', 1, 910),

(N'PHARMACY.VIEW', N'PHARMACY', N'عرض الصيدلية', N'View pharmacy', N'VIEW', N'عرض الأدوية وعمليات الصرف.', 0, 1000),
(N'PHARMACY.MANAGE', N'PHARMACY', N'إدارة الصيدلية', N'Manage pharmacy', N'MANAGE', N'إدارة الأدوية والصرف وشنط الدواء الشهرية.', 1, 1010),
(N'PHARMACY.APPROVE_BAG', N'PHARMACY', N'اعتماد شنطة الدواء الشهرية', N'Approve medication bag', N'APPROVE', N'اعتماد شنطة الدواء الشهرية من الطبيب.', 1, 1020),

(N'INVENTORY.VIEW', N'INVENTORY', N'عرض المخزون', N'View inventory', N'VIEW', N'عرض الأرصدة والحركات والتنبيهات.', 0, 1100),
(N'INVENTORY.MANAGE', N'INVENTORY', N'إدارة المخزون', N'Manage inventory', N'MANAGE', N'إدارة الأصناف والدفعات والموردين.', 1, 1110),
(N'INVENTORY.STOCK', N'INVENTORY', N'حركات المخزون', N'Stock movements', N'MANAGE', N'توريد وصرف وتسوية ونقل المخزون.', 1, 1120),

(N'DEVICE.VIEW', N'DEVICE', N'عرض الأجهزة', N'View devices', N'VIEW', N'عرض أجهزة الغسيل وحالاتها.', 0, 1200),
(N'DEVICE.MANAGE', N'DEVICE', N'إدارة الأجهزة والصيانة', N'Manage devices', N'MANAGE', N'إدارة الأجهزة والحالة والصيانة.', 1, 1210),

(N'REPORT.VIEW', N'REPORT', N'عرض التقارير', N'View reports', N'VIEW', N'عرض التقارير الطبية والإدارية.', 0, 1300),
(N'REPORT.EXPORT', N'REPORT', N'تصدير التقارير', N'Export reports', N'EXPORT', N'تصدير التقارير إلى PDF أو Excel.', 1, 1310),

(N'ALERT.VIEW', N'ALERT', N'عرض التنبيهات', N'View alerts', N'VIEW', N'عرض التنبيهات الطبية والتشغيلية.', 0, 1400),
(N'ALERT.MANAGE', N'ALERT', N'إدارة التنبيهات', N'Manage alerts', N'MANAGE', N'تأكيد التنبيهات وإدارة قواعدها.', 1, 1410),

(N'AUDIT.VIEW', N'AUDIT', N'عرض سجل التدقيق', N'View audit log', N'VIEW', N'عرض سجل العمليات والتدقيق.', 0, 1500),

(N'SYSTEM.SETTINGS', N'SYSTEM', N'إعدادات النظام', N'System settings', N'MANAGE', N'إدارة الإعدادات والقوائم المرجعية والجهات الخارجية.', 1, 1600),
(N'SYSTEM.BACKUP', N'SYSTEM', N'النسخ الاحتياطي', N'Backup management', N'MANAGE', N'إدارة ومتابعة النسخ الاحتياطي.', 1, 1610);

INSERT INTO sec.Permissions (PermissionCode, PermissionNameAr, PermissionNameEn, ModuleCode, OperationType, DescriptionAr, RequiresAudit, SortOrder, IsActive)
SELECT PermissionCode, PermissionNameAr, PermissionNameEn, ModuleCode, OperationType, DescriptionAr, RequiresAudit, SortOrder, 1
FROM #PermissionSeed;
GO

/* ============================================================
   3) Role-permission mapping
   ============================================================ */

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
(N'DOCTOR',N'DASHBOARD.VIEW'),(N'DOCTOR',N'PATIENT.VIEW'),(N'DOCTOR',N'EMR.VIEW'),(N'DOCTOR',N'EMR.MANAGE'),
(N'DOCTOR',N'PRESCRIPTION.VIEW'),(N'DOCTOR',N'PRESCRIPTION.MANAGE'),(N'DOCTOR',N'PRESCRIPTION.APPROVE'),
(N'DOCTOR',N'SESSION.VIEW'),(N'DOCTOR',N'SESSION.ORDERS'),(N'DOCTOR',N'LAB.VIEW'),(N'DOCTOR',N'RADIOLOGY.VIEW'),
(N'DOCTOR',N'INFECTION.VIEW'),(N'DOCTOR',N'PHARMACY.APPROVE_BAG'),(N'DOCTOR',N'REPORT.VIEW'),(N'DOCTOR',N'ALERT.VIEW'),

(N'NURSE',N'DASHBOARD.VIEW'),(N'NURSE',N'PATIENT.VIEW'),(N'NURSE',N'PATIENT.CARD'),(N'NURSE',N'EMR.VIEW'),
(N'NURSE',N'PRESCRIPTION.VIEW'),(N'NURSE',N'SESSION.VIEW'),(N'NURSE',N'SESSION.MANAGE'),(N'NURSE',N'SESSION.MONITOR'),
(N'NURSE',N'SESSION.ORDERS'),(N'NURSE',N'SESSION.ATTENDANCE'),(N'NURSE',N'LAB.VIEW'),(N'NURSE',N'RADIOLOGY.VIEW'),(N'NURSE',N'ALERT.VIEW'),

(N'LAB',N'DASHBOARD.VIEW'),(N'LAB',N'PATIENT.VIEW'),(N'LAB',N'LAB.VIEW'),(N'LAB',N'LAB.MANAGE'),(N'LAB',N'LAB.RESULTS'),(N'LAB',N'REPORT.VIEW'),(N'LAB',N'ALERT.VIEW'),

(N'PHARMACY',N'DASHBOARD.VIEW'),(N'PHARMACY',N'PATIENT.VIEW'),(N'PHARMACY',N'PATIENT.CARD'),(N'PHARMACY',N'PHARMACY.VIEW'),
(N'PHARMACY',N'PHARMACY.MANAGE'),(N'PHARMACY',N'INVENTORY.VIEW'),(N'PHARMACY',N'INVENTORY.STOCK'),(N'PHARMACY',N'REPORT.VIEW'),(N'PHARMACY',N'ALERT.VIEW'),

(N'RECEPTION',N'DASHBOARD.VIEW'),(N'RECEPTION',N'PATIENT.VIEW'),(N'RECEPTION',N'PATIENT.MANAGE'),(N'RECEPTION',N'PATIENT.ARCHIVE'),
(N'RECEPTION',N'PATIENT.CARD'),(N'RECEPTION',N'SESSION.VIEW'),(N'RECEPTION',N'SESSION.ATTENDANCE'),(N'RECEPTION',N'ALERT.VIEW'),

(N'INFECTION_CONTROL',N'DASHBOARD.VIEW'),(N'INFECTION_CONTROL',N'PATIENT.VIEW'),(N'INFECTION_CONTROL',N'EMR.VIEW'),
(N'INFECTION_CONTROL',N'SESSION.VIEW'),(N'INFECTION_CONTROL',N'LAB.VIEW'),(N'INFECTION_CONTROL',N'INFECTION.VIEW'),
(N'INFECTION_CONTROL',N'INFECTION.MANAGE'),(N'INFECTION_CONTROL',N'REPORT.VIEW'),(N'INFECTION_CONTROL',N'ALERT.VIEW'),

(N'MANAGEMENT',N'DASHBOARD.VIEW'),(N'MANAGEMENT',N'PATIENT.VIEW'),(N'MANAGEMENT',N'STAFF.VIEW'),(N'MANAGEMENT',N'SESSION.VIEW'),
(N'MANAGEMENT',N'LAB.VIEW'),(N'MANAGEMENT',N'RADIOLOGY.VIEW'),(N'MANAGEMENT',N'INFECTION.VIEW'),(N'MANAGEMENT',N'PHARMACY.VIEW'),
(N'MANAGEMENT',N'INVENTORY.VIEW'),(N'MANAGEMENT',N'DEVICE.VIEW'),(N'MANAGEMENT',N'REPORT.VIEW'),(N'MANAGEMENT',N'REPORT.EXPORT'),
(N'MANAGEMENT',N'AUDIT.VIEW'),(N'MANAGEMENT',N'ALERT.VIEW'),

(N'TECH_SUPPORT',N'DASHBOARD.VIEW'),(N'TECH_SUPPORT',N'STAFF.VIEW'),(N'TECH_SUPPORT',N'SECURITY.VIEW'),(N'TECH_SUPPORT',N'SECURITY.MANAGE'),
(N'TECH_SUPPORT',N'DEVICE.VIEW'),(N'TECH_SUPPORT',N'DEVICE.MANAGE'),(N'TECH_SUPPORT',N'ALERT.VIEW'),(N'TECH_SUPPORT',N'ALERT.MANAGE'),
(N'TECH_SUPPORT',N'AUDIT.VIEW'),(N'TECH_SUPPORT',N'SYSTEM.SETTINGS'),(N'TECH_SUPPORT',N'SYSTEM.BACKUP');

INSERT INTO sec.RolePermissions (RoleID, PermissionID)
SELECT r.RoleID, p.PermissionID
FROM #RolePermissionSeed rp
JOIN sec.Roles r ON r.RoleCode = rp.RoleCode
JOIN sec.Permissions p ON p.PermissionCode = rp.PermissionCode;
GO

PRINT N'Migration 007 completed: simplified permissions and fixed Arabic text.';
GO
