-- Defaults a new installation starts with that live in operational tables (not copied from the reference
-- database, which holds the center's own data). Appended to 001_full_schema.sql by generate-install-script.ps1.

-- 040: periodic maintenance plans for all machines; the center edits or stops them from the machines screen.
IF NOT EXISTS (SELECT 1 FROM ops.MaintenancePlans)
    INSERT INTO ops.MaintenancePlans (MachineID, TaskNameAr, IntervalType, IntervalValue, WarnBefore, Instructions)
    VALUES
     (NULL, N'صيانة وقائية شهرية', N'DAYS', 30, 5, N'فحص التسريب، الحساسات، المضخات، وإنذارات الجهاز.'),
     (NULL, N'تغيير الفلاتر', N'HOURS', 500, 50, N'تغيير فلاتر الماء والسوائل حسب ساعات التشغيل.'),
     (NULL, N'معايرة سنوية من الشركة', N'DAYS', 365, 30, N'معايرة الموصلية والحرارة والضغط وإصدار شهادة.');
GO
