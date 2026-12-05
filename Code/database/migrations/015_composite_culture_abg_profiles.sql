SET NOCOUNT ON;

DECLARE @LabCategoryID INT;
SELECT TOP 1 @LabCategoryID = LabTestCategoryID
FROM ref.LabTestCategories
ORDER BY SortOrder, LabTestCategoryID;

IF @LabCategoryID IS NULL
BEGIN
    INSERT INTO ref.LabTestCategories (CategoryCode, CategoryNameAr, CategoryNameEn, SortOrder, IsActive)
    VALUES (N'GENERAL', N'تحاليل عامة', N'General Laboratory', 1, 1);
    SET @LabCategoryID = SCOPE_IDENTITY();
END

IF NOT EXISTS (SELECT 1 FROM ref.LabTests WHERE TestCode = N'CULTURE_SENSITIVITY')
BEGIN
    INSERT INTO ref.LabTests (LabTestCategoryID, TestCode, TestNameAr, TestNameEn, IsNumeric, SortOrder, IsActive, IsComposite, AllowAttachments)
    VALUES (@LabCategoryID, N'CULTURE_SENSITIVITY', N'زراعة وحساسية المضادات', N'Culture & Sensitivity', 0, 240, 1, 1, 1);
END
ELSE
BEGIN
    UPDATE ref.LabTests
    SET TestNameAr = N'زراعة وحساسية المضادات',
        TestNameEn = N'Culture & Sensitivity',
        IsNumeric = 0,
        IsComposite = 1,
        AllowAttachments = 1,
        IsActive = 1
    WHERE TestCode = N'CULTURE_SENSITIVITY';
END

IF NOT EXISTS (SELECT 1 FROM ref.LabTests WHERE TestCode = N'ABG')
BEGIN
    INSERT INTO ref.LabTests (LabTestCategoryID, TestCode, TestNameAr, TestNameEn, IsNumeric, SortOrder, IsActive, IsComposite, AllowAttachments)
    VALUES (@LabCategoryID, N'ABG', N'غازات الدم الشرياني ABG', N'Arterial Blood Gas', 0, 250, 1, 1, 1);
END
ELSE
BEGIN
    UPDATE ref.LabTests
    SET TestNameAr = N'غازات الدم الشرياني ABG',
        TestNameEn = N'Arterial Blood Gas',
        IsNumeric = 0,
        IsComposite = 1,
        AllowAttachments = 1,
        IsActive = 1
    WHERE TestCode = N'ABG';
END

DECLARE @CultureID INT = (SELECT LabTestID FROM ref.LabTests WHERE TestCode = N'CULTURE_SENSITIVITY');
DECLARE @AbgID INT = (SELECT LabTestID FROM ref.LabTests WHERE TestCode = N'ABG');

DECLARE @Components TABLE
(
    ParentLabTestID INT NOT NULL,
    ComponentCode NVARCHAR(80) NOT NULL,
    ComponentNameAr NVARCHAR(200) NOT NULL,
    ComponentNameEn NVARCHAR(200) NULL,
    DataType NVARCHAR(30) NOT NULL,
    OptionsText NVARCHAR(MAX) NULL,
    NormalLow DECIMAL(18,4) NULL,
    NormalHigh DECIMAL(18,4) NULL,
    CriticalLow DECIMAL(18,4) NULL,
    CriticalHigh DECIMAL(18,4) NULL,
    SortOrder INT NOT NULL,
    IsRequired BIT NOT NULL
);

INSERT INTO @Components
(ParentLabTestID, ComponentCode, ComponentNameAr, ComponentNameEn, DataType, OptionsText, NormalLow, NormalHigh, CriticalLow, CriticalHigh, SortOrder, IsRequired)
VALUES
(@CultureID, N'SPECIMEN_TYPE', N'نوع العينة', N'Specimen Type', N'OPTION', N'Urine|Blood|Sputum|Wound Swab|Catheter Tip|Fluid|Other', NULL, NULL, NULL, NULL, 10, 1),
(@CultureID, N'SAMPLE_DATE', N'تاريخ العينة', N'Sample Date', N'TEXT', NULL, NULL, NULL, NULL, NULL, 20, 1),
(@CultureID, N'COLLECTION_TIME', N'وقت السحب', N'Collection Time', N'TEXT', NULL, NULL, NULL, NULL, NULL, 30, 0),
(@CultureID, N'SAMPLE_SOURCE', N'مصدر العينة', N'Sample Source', N'TEXT', NULL, NULL, NULL, NULL, NULL, 40, 0),
(@CultureID, N'CLINICAL_NOTES', N'ملاحظات سريرية', N'Clinical Notes', N'TEXTAREA', NULL, NULL, NULL, NULL, NULL, 50, 0),
(@CultureID, N'CULTURE_RESULT', N'نتيجة الزراعة', N'Culture Result', N'OPTION', N'No Growth|Growth Detected|Mixed Growth|Contaminated Sample', NULL, NULL, NULL, NULL, 100, 1),
(@CultureID, N'GROWTH_STATUS', N'حالة النمو', N'Growth Status', N'OPTION', N'No Growth|Scanty|Light|Moderate|Heavy', NULL, NULL, NULL, NULL, 110, 0),
(@CultureID, N'ORGANISM_ISOLATED', N'الكائن المعزول', N'Organism Isolated', N'TEXT', NULL, NULL, NULL, NULL, NULL, 120, 0),
(@CultureID, N'ORGANISM_TABLE', N'جدول الكائنات', N'Organisms Table', N'JSON', NULL, NULL, NULL, NULL, NULL, 130, 0),
(@CultureID, N'COLONY_COUNT', N'عدد المستعمرات', N'Colony Count', N'TEXT', NULL, NULL, NULL, NULL, NULL, 140, 0),
(@CultureID, N'GRAM_STAIN', N'صبغة جرام', N'Gram Stain', N'TEXT', NULL, NULL, NULL, NULL, NULL, 150, 0),
(@CultureID, N'COMMENTS', N'تعليقات المختبر', N'Comments', N'TEXTAREA', NULL, NULL, NULL, NULL, NULL, 160, 0),
(@CultureID, N'ANTIBIOTIC_TABLE', N'حساسية المضادات', N'Antibiotic Sensitivity Table', N'JSON', NULL, NULL, NULL, NULL, NULL, 200, 0),
(@CultureID, N'CLINICAL_INTERPRETATION', N'التفسير السريري', N'Clinical Interpretation', N'TEXTAREA', NULL, NULL, NULL, NULL, NULL, 300, 0),
(@CultureID, N'RECOMMENDATIONS', N'التوصيات', N'Recommendations', N'TEXTAREA', NULL, NULL, NULL, NULL, NULL, 310, 0),

(@AbgID, N'PH', N'pH', N'pH', N'NUMERIC', NULL, 7.3500, 7.4500, 7.2000, 7.6000, 10, 1),
(@AbgID, N'PACO2', N'PaCO2', N'PaCO2', N'NUMERIC', NULL, 35.0000, 45.0000, 20.0000, 70.0000, 20, 1),
(@AbgID, N'PAO2', N'PaO2', N'PaO2', N'NUMERIC', NULL, 80.0000, 100.0000, 50.0000, NULL, 30, 1),
(@AbgID, N'HCO3', N'HCO3', N'HCO3', N'NUMERIC', NULL, 22.0000, 26.0000, 10.0000, 40.0000, 40, 1),
(@AbgID, N'BASE_EXCESS', N'BE / Base Excess', N'Base Excess', N'NUMERIC', NULL, -2.0000, 2.0000, -10.0000, 10.0000, 50, 0),
(@AbgID, N'SAO2', N'SaO2', N'SaO2', N'NUMERIC', NULL, 95.0000, 100.0000, 85.0000, NULL, 60, 0),
(@AbgID, N'LACTATE', N'Lactate', N'Lactate', N'NUMERIC', NULL, 0.5000, 2.2000, NULL, 4.0000, 70, 0),
(@AbgID, N'NA', N'Na', N'Sodium', N'NUMERIC', NULL, 135.0000, 145.0000, 120.0000, 160.0000, 80, 0),
(@AbgID, N'K', N'K', N'Potassium', N'NUMERIC', NULL, 3.5000, 5.1000, 2.5000, 6.5000, 90, 0),
(@AbgID, N'CA', N'Ca', N'Calcium', N'NUMERIC', NULL, 1.1200, 1.3200, 0.8000, 1.6000, 100, 0),
(@AbgID, N'CL', N'Cl', N'Chloride', N'NUMERIC', NULL, 98.0000, 107.0000, 80.0000, 120.0000, 110, 0),
(@AbgID, N'GLUCOSE', N'Glucose', N'Glucose', N'NUMERIC', NULL, 70.0000, 140.0000, 40.0000, 400.0000, 120, 0),
(@AbgID, N'TEMPERATURE', N'Temperature', N'Temperature', N'NUMERIC', NULL, 36.0000, 37.5000, 34.0000, 40.0000, 130, 0),
(@AbgID, N'FIO2', N'FiO2', N'FiO2', N'NUMERIC', NULL, NULL, NULL, NULL, NULL, 140, 0),
(@AbgID, N'O2_FLOW', N'O2 Flow', N'O2 Flow', N'NUMERIC', NULL, NULL, NULL, NULL, NULL, 150, 0),
(@AbgID, N'SAMPLE_TYPE', N'نوع العينة', N'Sample Type', N'OPTION', N'Arterial|Venous|Capillary', NULL, NULL, NULL, NULL, 160, 1),
(@AbgID, N'INTERPRETATION', N'تفسير مبدئي', N'Preliminary Interpretation', N'TEXTAREA', NULL, NULL, NULL, NULL, NULL, 300, 0),
(@AbgID, N'RECOMMENDATIONS', N'التوصيات', N'Recommendations', N'TEXTAREA', NULL, NULL, NULL, NULL, NULL, 310, 0);

UPDATE c
SET c.ComponentNameAr = src.ComponentNameAr,
    c.ComponentNameEn = src.ComponentNameEn,
    c.DataType = src.DataType,
    c.OptionsText = src.OptionsText,
    c.NormalLow = src.NormalLow,
    c.NormalHigh = src.NormalHigh,
    c.CriticalLow = src.CriticalLow,
    c.CriticalHigh = src.CriticalHigh,
    c.SortOrder = src.SortOrder,
    c.IsRequired = src.IsRequired,
    c.IsActive = 1
FROM ref.LabTestComponents c
INNER JOIN @Components src ON src.ParentLabTestID = c.ParentLabTestID AND src.ComponentCode = c.ComponentCode;

INSERT INTO ref.LabTestComponents
(ParentLabTestID, ComponentCode, ComponentNameAr, ComponentNameEn, DataType, OptionsText, NormalLow, NormalHigh, CriticalLow, CriticalHigh, SortOrder, IsRequired, IsActive)
SELECT src.ParentLabTestID, src.ComponentCode, src.ComponentNameAr, src.ComponentNameEn, src.DataType, src.OptionsText,
       src.NormalLow, src.NormalHigh, src.CriticalLow, src.CriticalHigh, src.SortOrder, src.IsRequired, 1
FROM @Components src
WHERE NOT EXISTS (
    SELECT 1
    FROM ref.LabTestComponents c
    WHERE c.ParentLabTestID = src.ParentLabTestID
      AND c.ComponentCode = src.ComponentCode
);

UPDATE sec.Permissions
SET PermissionNameAr = N'إدخال واعتماد نتائج المختبر'
WHERE PermissionCode = N'LAB.RESULTS';

PRINT N'Composite laboratory profiles Culture & Sensitivity and ABG are ready.';
