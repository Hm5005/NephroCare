/*
  NephroCareSys Migration 012
  Doctor workspace, doctor-scoped patient access, and patient timeline permissions.
*/

USE [NephroCareSys];
GO

SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

IF NOT EXISTS (SELECT 1 FROM sec.Permissions WHERE PermissionCode = N'DOCTOR.WORKSPACE')
BEGIN
    INSERT INTO sec.Permissions
    (PermissionCode, PermissionNameAr, PermissionNameEn, ModuleCode, OperationType, DescriptionAr, RequiresAudit, SortOrder, IsActive)
    VALUES
    (N'DOCTOR.WORKSPACE', N'مساحة الطبيب', N'Doctor workspace', N'DOCTOR', N'VIEW', N'عرض مرضى الطبيب وجلسات اليوم والتحاليل المعلقة والحرجة.', 0, 145, 1);
END
GO

IF NOT EXISTS (SELECT 1 FROM sec.Permissions WHERE PermissionCode = N'PATIENT.VIEW.ALL')
BEGIN
    INSERT INTO sec.Permissions
    (PermissionCode, PermissionNameAr, PermissionNameEn, ModuleCode, OperationType, DescriptionAr, RequiresAudit, SortOrder, IsActive)
    VALUES
    (N'PATIENT.VIEW.ALL', N'عرض جميع المرضى', N'View all patients', N'PATIENT', N'VIEW', N'السماح بعرض مرضى كل الأطباء عند الحاجة الإدارية أو الإشرافية.', 0, 146, 1);
END
GO

INSERT INTO sec.RolePermissions (RoleID, PermissionID)
SELECT r.RoleID, p.PermissionID
FROM sec.Roles r
CROSS JOIN sec.Permissions p
WHERE r.RoleCode IN (N'ADMIN', N'MANAGEMENT')
  AND p.PermissionCode IN (N'DOCTOR.WORKSPACE', N'PATIENT.VIEW.ALL')
  AND NOT EXISTS (
      SELECT 1 FROM sec.RolePermissions rp
      WHERE rp.RoleID = r.RoleID AND rp.PermissionID = p.PermissionID
  );
GO

INSERT INTO sec.RolePermissions (RoleID, PermissionID)
SELECT r.RoleID, p.PermissionID
FROM sec.Roles r
CROSS JOIN sec.Permissions p
WHERE r.RoleCode = N'DOCTOR'
  AND p.PermissionCode = N'DOCTOR.WORKSPACE'
  AND NOT EXISTS (
      SELECT 1 FROM sec.RolePermissions rp
      WHERE rp.RoleID = r.RoleID AND rp.PermissionID = p.PermissionID
  );
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'IX_PatientDoctorAssignments_Current' AND object_id = OBJECT_ID(N'core.PatientDoctorAssignments'))
    CREATE INDEX IX_PatientDoctorAssignments_Current ON core.PatientDoctorAssignments(PatientID, DoctorStaffID, IsPrimary, EndDate);
GO

PRINT N'Migration 012 completed: doctor workspace and timeline permissions added.';
GO
