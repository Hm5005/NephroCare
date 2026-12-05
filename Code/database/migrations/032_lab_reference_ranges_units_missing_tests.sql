/*
  032 - Lab reference ranges, critical limits, units, missing dialysis tests, and critical-result alerts.

  !!! MEDICAL REVIEW REQUIRED BEFORE DEPLOYING TO A CENTER !!!
  The values below are common ADULT reference values in conventional units (mg/dL, mmol/L, g/dL ...).
  Each laboratory must confirm them against its own analyzers and units, and the center's nephrologists
  must confirm the critical limits, before this script is run on a client database.

  Critical limits are left EMPTY on purpose where no accepted universal limit exists, or where the value is
  expected to be abnormal in dialysis patients (e.g. creatinine, PTH, ferritin) - a limit there would flood
  doctors with meaningless alerts.

  What this script does (safe to run more than once):
    1. Adds lab units to ref.UnitsOfMeasure.
    2. Adds two test categories: diabetes & lipids, vitamins & inflammation.
    3. Sets unit, normal range and critical limits on the existing tests.
    4. Adds the tests a dialysis unit needs that were missing.
    5. Re-flags existing numeric results (abnormal / critical) with the new ranges.
       This runs BEFORE the alert trigger exists, so old results do not create alerts.
    6. Creates trg_LabResults_CriticalNotification: every result that becomes critical
       (typed in, imported, composite or positive infection) creates an alert for the responsible doctor.
*/
SET NOCOUNT ON;
GO

/* ---------- 1. Units ---------- */
DECLARE @Units TABLE (UnitCode NVARCHAR(30), UnitNameAr NVARCHAR(100), UnitNameEn NVARCHAR(100));
INSERT INTO @Units VALUES
 (N'U/L',     N'وحدة/لتر',               N'Units per litre'),
 (N'pg/mL',   N'بيكوغرام/مل',            N'Picograms per millilitre'),
 (N'ng/mL',   N'نانوغرام/مل',            N'Nanograms per millilitre'),
 (N'ug/dL',   N'ميكروغرام/ديسيلتر',      N'Micrograms per decilitre'),
 (N'%',       N'نسبة مئوية',             N'Percent'),
 (N'fL',      N'فيمتولتر',               N'Femtolitre'),
 (N'pg',      N'بيكوغرام',               N'Picograms'),
 (N'10^3/uL', N'ألف/ميكرولتر',           N'Thousand per microlitre'),
 (N'10^6/uL', N'مليون/ميكرولتر',         N'Million per microlitre'),
 (N'mIU/mL',  N'ملي وحدة دولية/مل',      N'Milli-international units per millilitre'),
 (N'mg/L',    N'ملغم/لتر',               N'Milligrams per litre');

INSERT INTO ref.UnitsOfMeasure (UnitCode, UnitNameAr, UnitNameEn, IsActive)
SELECT u.UnitCode, u.UnitNameAr, u.UnitNameEn, 1
FROM @Units u
WHERE NOT EXISTS (SELECT 1 FROM ref.UnitsOfMeasure x WHERE x.UnitCode = u.UnitCode);
GO

/* ---------- 2. Categories ---------- */
IF NOT EXISTS (SELECT 1 FROM ref.LabTestCategories WHERE CategoryCode = N'DIABETES_LIPIDS')
    INSERT INTO ref.LabTestCategories (CategoryCode, CategoryNameAr, CategoryNameEn, SortOrder, IsActive)
    VALUES (N'DIABETES_LIPIDS', N'السكر والدهون', N'Diabetes & Lipids', 7, 1);
IF NOT EXISTS (SELECT 1 FROM ref.LabTestCategories WHERE CategoryCode = N'VITAMINS_INFLAMMATION')
    INSERT INTO ref.LabTestCategories (CategoryCode, CategoryNameAr, CategoryNameEn, SortOrder, IsActive)
    VALUES (N'VITAMINS_INFLAMMATION', N'الفيتامينات والالتهاب', N'Vitamins & Inflammation', 8, 1);
GO

/* ---------- 3 + 4. Ranges for existing tests, and the missing tests ----------
   NormalLow/NormalHigh = reference range; CriticalLow/CriticalHigh = alert the doctor.  NULL = no limit. */
DECLARE @Spec TABLE (
    TestCode NVARCHAR(50), CategoryCode NVARCHAR(50), TestNameAr NVARCHAR(200), TestNameEn NVARCHAR(200),
    UnitCode NVARCHAR(30), NormalLow DECIMAL(18,4), NormalHigh DECIMAL(18,4), CriticalLow DECIMAL(18,4), CriticalHigh DECIMAL(18,4), SortOrder INT);

INSERT INTO @Spec VALUES
 -- Kidney profile
 (N'BLOOD_UREA',      N'KIDNEY_PROFILE', N'يوريا الدم (قبل الجلسة)',        N'Blood Urea (pre-dialysis)', N'mg/dL',  15,    45,    NULL, 200,  1),
 (N'POST_UREA',       N'KIDNEY_PROFILE', N'يوريا الدم بعد الجلسة',          N'Blood Urea (post-dialysis)',N'mg/dL',  NULL,  NULL,  NULL, NULL, 2),
 (N'S_CREATININE',    N'KIDNEY_PROFILE', N'الكرياتينين',                    N'S.Creatinine',              N'mg/dL',  0.6,   1.3,   NULL, NULL, 3),
 (N'URIC_ACID',       N'KIDNEY_PROFILE', N'حمض اليوريك',                    N'Uric Acid',                 N'mg/dL',  3.5,   7.2,   NULL, NULL, 4),
 -- Electrolytes & minerals
 (N'SODIUM',          N'ELECTROLYTES',   N'الصوديوم',                       N'Sodium',                    N'mmol/L', 135,   145,   120,  160,  1),
 (N'POTASSIUM',       N'ELECTROLYTES',   N'البوتاسيوم',                     N'Potassium',                 N'mmol/L', 3.5,   5.1,   2.8,  6.0,  2),
 (N'CHLORIDE',        N'ELECTROLYTES',   N'الكلورايد',                      N'Chloride',                  N'mmol/L', 98,    107,   80,   120,  3),
 (N'BICARBONATE',     N'ELECTROLYTES',   N'البيكربونات',                    N'Bicarbonate',               N'mmol/L', 22,    29,    10,   40,   4),
 (N'CALCIUM',         N'ELECTROLYTES',   N'الكالسيوم',                      N'Calcium',                   N'mg/dL',  8.5,   10.5,  6.5,  13.0, 5),
 (N'PHOSPHORUS',      N'ELECTROLYTES',   N'الفوسفور',                       N'Phosphorus',                N'mg/dL',  2.5,   4.5,   1.0,  9.0,  6),
 (N'MAGNESIUM',       N'ELECTROLYTES',   N'المغنيسيوم',                     N'Magnesium',                 N'mg/dL',  1.7,   2.4,   1.0,  4.7,  7),
 (N'PTH',             N'ELECTROLYTES',   N'هرمون الغدة الجار درقية PTH',    N'PTH',                       N'pg/mL',  15,    65,    NULL, NULL, 8),
 -- Liver function & nutrition
 (N'ALT',             N'LIVER_FUNCTION', N'ALT',                            N'ALT',                       N'U/L',    7,     56,    NULL, NULL, 1),
 (N'AST',             N'LIVER_FUNCTION', N'AST',                            N'AST',                       N'U/L',    10,    40,    NULL, NULL, 2),
 (N'GGT',             N'LIVER_FUNCTION', N'GGT',                            N'GGT',                       N'U/L',    8,     61,    NULL, NULL, 3),
 (N'ALP',             N'LIVER_FUNCTION', N'الفوسفاتيز القلوي ALP',          N'Alkaline Phosphatase',      N'U/L',    44,    147,   NULL, NULL, 4),
 (N'BILIRUBIN',       N'LIVER_FUNCTION', N'البيليروبين الكلي',              N'Bilirubin (total)',         N'mg/dL',  0.3,   1.2,   NULL, 15,   5),
 (N'ALBUMIN',         N'LIVER_FUNCTION', N'الألبومين',                      N'Albumin',                   N'g/dL',   3.5,   5.0,   1.5,  NULL, 6),
 (N'TOTAL_PROTEIN',   N'LIVER_FUNCTION', N'البروتين الكلي',                 N'Total Protein',             N'g/dL',   6.0,   8.3,   NULL, NULL, 7),
 -- CBC
 (N'WBC',             N'CBC',            N'كريات الدم البيضاء',             N'WBC',                       N'10^3/uL',4.0,   11.0,  2.0,  30,   1),
 (N'RBC',             N'CBC',            N'كريات الدم الحمراء',             N'RBC',                       N'10^6/uL',4.2,   5.9,   NULL, NULL, 2),
 (N'HB',              N'CBC',            N'الهيموغلوبين',                   N'Hemoglobin',                N'g/dL',   12.0,  17.5,  7.0,  20.0, 3),
 (N'HEMATOCRIT',      N'CBC',            N'الهيماتوكريت',                   N'Hematocrit',                N'%',      36,    52,    20,   60,   4),
 (N'MCV',             N'CBC',            N'MCV',                            N'MCV',                       N'fL',     80,    100,   NULL, NULL, 5),
 (N'MCH',             N'CBC',            N'MCH',                            N'MCH',                       N'pg',     27,    33,    NULL, NULL, 6),
 (N'PLATELETS',       N'CBC',            N'الصفائح الدموية',                N'Platelets',                 N'10^3/uL',150,   450,   50,   1000, 7),
 -- Iron studies
 (N'S_IRON',          N'IRON_STUDIES',   N'الحديد في الدم',                 N'S.Iron',                    N'ug/dL',  60,    170,   NULL, NULL, 1),
 (N'TIBC',            N'IRON_STUDIES',   N'TIBC',                           N'TIBC',                      N'ug/dL',  250,   450,   NULL, NULL, 2),
 (N'TSAT',            N'IRON_STUDIES',   N'نسبة تشبع الترانسفيرين TSAT',    N'Transferrin Saturation',    N'%',      20,    50,    NULL, NULL, 3),
 (N'FERRITIN',        N'IRON_STUDIES',   N'الفيريتين',                      N'Ferritin',                  N'ng/mL',  30,    400,   NULL, NULL, 4),
 -- Infection serology (anti-HBs is a numeric titre: >= 10 means protected)
 (N'ANTI_HBS',        N'INFECTION',      N'مضادات التهاب الكبد B (Anti-HBs)', N'Anti-HBs',                N'mIU/mL', 10,    NULL,  NULL, NULL, 4),
 -- Diabetes & lipids
 (N'GLUCOSE_RANDOM',  N'DIABETES_LIPIDS',N'سكر الدم العشوائي',              N'Random Blood Glucose',      N'mg/dL',  70,    140,   50,   450,  1),
 (N'GLUCOSE_FASTING', N'DIABETES_LIPIDS',N'سكر الدم الصائم',                N'Fasting Blood Glucose',     N'mg/dL',  70,    100,   50,   450,  2),
 (N'HBA1C',           N'DIABETES_LIPIDS',N'السكر التراكمي HbA1c',           N'HbA1c',                     N'%',      4.0,   5.6,   NULL, NULL, 3),
 (N'CHOLESTEROL',     N'DIABETES_LIPIDS',N'الكوليسترول الكلي',              N'Total Cholesterol',         N'mg/dL',  NULL,  200,   NULL, NULL, 4),
 (N'TRIGLYCERIDES',   N'DIABETES_LIPIDS',N'الدهون الثلاثية',                N'Triglycerides',             N'mg/dL',  NULL,  150,   NULL, NULL, 5),
 (N'LDL',             N'DIABETES_LIPIDS',N'الكوليسترول الضار LDL',          N'LDL Cholesterol',           N'mg/dL',  NULL,  100,   NULL, NULL, 6),
 (N'HDL',             N'DIABETES_LIPIDS',N'الكوليسترول النافع HDL',         N'HDL Cholesterol',           N'mg/dL',  40,    NULL,  NULL, NULL, 7),
 -- Vitamins & inflammation
 (N'VITAMIN_D',       N'VITAMINS_INFLAMMATION', N'فيتامين د (25-OH)',       N'Vitamin D (25-OH)',         N'ng/mL',  30,    100,   NULL, NULL, 1),
 (N'CRP',             N'VITAMINS_INFLAMMATION', N'البروتين التفاعلي CRP',   N'C-Reactive Protein',        N'mg/L',   0,     5,     NULL, NULL, 2);

-- Existing tests: set unit and ranges (names are left as they are).
UPDATE t SET
    t.UnitID       = u.UnitID,
    t.NormalLow    = s.NormalLow,
    t.NormalHigh   = s.NormalHigh,
    t.CriticalLow  = s.CriticalLow,
    t.CriticalHigh = s.CriticalHigh
FROM ref.LabTests t
INNER JOIN @Spec s ON s.TestCode = t.TestCode
LEFT JOIN ref.UnitsOfMeasure u ON u.UnitCode = s.UnitCode;

-- Missing tests: add them.
INSERT INTO ref.LabTests (LabTestCategoryID, TestCode, TestNameAr, TestNameEn, UnitID, NormalLow, NormalHigh, CriticalLow, CriticalHigh,
                          IsNumeric, SortOrder, IsActive, IsComposite, AllowAttachments)
SELECT c.LabTestCategoryID, s.TestCode, s.TestNameAr, s.TestNameEn, u.UnitID, s.NormalLow, s.NormalHigh, s.CriticalLow, s.CriticalHigh,
       1, s.SortOrder, 1, 0, 0
FROM @Spec s
INNER JOIN ref.LabTestCategories c ON c.CategoryCode = s.CategoryCode
LEFT JOIN ref.UnitsOfMeasure u ON u.UnitCode = s.UnitCode
WHERE NOT EXISTS (SELECT 1 FROM ref.LabTests t WHERE t.TestCode = s.TestCode);
GO

/* ---------- 5. Re-flag existing numeric results with the new ranges ----------
   Only plain numeric tests; infection serology and composite tests keep their own flags.
   Runs before the alert trigger is created, so old results do not raise alerts. */
IF OBJECT_ID(N'lab.trg_LabResults_CriticalNotification', N'TR') IS NOT NULL
    DROP TRIGGER lab.trg_LabResults_CriticalNotification;
GO

UPDATE r SET
    r.IsCritical = CASE WHEN (lt.CriticalLow IS NOT NULL AND r.NumericValue < lt.CriticalLow)
                          OR (lt.CriticalHigh IS NOT NULL AND r.NumericValue > lt.CriticalHigh) THEN 1 ELSE 0 END,
    r.IsAbnormal = CASE WHEN (lt.CriticalLow IS NOT NULL AND r.NumericValue < lt.CriticalLow)
                          OR (lt.CriticalHigh IS NOT NULL AND r.NumericValue > lt.CriticalHigh)
                          OR (lt.NormalLow IS NOT NULL AND r.NumericValue < lt.NormalLow)
                          OR (lt.NormalHigh IS NOT NULL AND r.NumericValue > lt.NormalHigh) THEN 1 ELSE 0 END
FROM lab.LabResults r
INNER JOIN ref.LabTests lt ON lt.LabTestID = r.LabTestID
INNER JOIN ref.LabTestCategories c ON c.LabTestCategoryID = lt.LabTestCategoryID
WHERE r.NumericValue IS NOT NULL
  AND lt.IsComposite = 0
  AND c.CategoryCode <> N'INFECTION';
GO

/* ---------- 6. Critical results alert the responsible doctor ----------
   Responsible doctor: the session's doctor, else the patient's primary doctor,
   else the supervising doctor of the patient's group, else the doctor on the patient file. */
CREATE TRIGGER lab.trg_LabResults_CriticalNotification ON lab.LabResults AFTER INSERT, UPDATE AS
BEGIN
    SET NOCOUNT ON;
    INSERT INTO lab.LabCriticalNotifications (LabResultID, PatientID, DoctorStaffID, NotificationText)
    SELECT i.LabResultID,
           i.PatientID,
           COALESCE(ds.ResponsibleDoctorID, pa.DoctorStaffID, tg.SupervisingDoctorID, p.SupervisingDoctorID),
           LEFT(N'نتيجة حرجة: ' + ISNULL(lt.TestNameAr, N'تحليل') + N' = '
                + COALESCE(CONVERT(NVARCHAR(40), CAST(i.NumericValue AS DECIMAL(18,2))), i.TextValue, N'-')
                + ISNULL(N' ' + u.UnitCode, N''), 1000)
    FROM inserted i
    LEFT JOIN deleted d ON d.LabResultID = i.LabResultID
    INNER JOIN core.Patients p ON p.PatientID = i.PatientID
    LEFT JOIN ref.LabTests lt ON lt.LabTestID = i.LabTestID
    LEFT JOIN ref.UnitsOfMeasure u ON u.UnitID = lt.UnitID
    LEFT JOIN dialysis.DialysisSessions ds ON ds.DialysisSessionID = i.DialysisSessionID
    LEFT JOIN dialysis.TreatmentGroups tg ON tg.TreatmentGroupID = p.CurrentTreatmentGroupID
    OUTER APPLY (
        SELECT TOP 1 a.DoctorStaffID
        FROM core.PatientDoctorAssignments a
        WHERE a.PatientID = i.PatientID AND a.IsPrimary = 1 AND a.EndDate IS NULL
        ORDER BY a.PatientDoctorAssignmentID DESC
    ) pa
    WHERE i.IsCritical = 1
      -- new critical result, or the value of a critical result changed
      AND (d.LabResultID IS NULL
           OR ISNULL(d.IsCritical, 0) = 0
           OR ISNULL(d.NumericValue, -999999) <> ISNULL(i.NumericValue, -999999)
           OR ISNULL(d.TextValue, N'') <> ISNULL(i.TextValue, N''))
      -- one open alert per result is enough
      AND NOT EXISTS (SELECT 1 FROM lab.LabCriticalNotifications n
                      WHERE n.LabResultID = i.LabResultID AND n.NotificationStatus = N'OPEN');
END;
GO
