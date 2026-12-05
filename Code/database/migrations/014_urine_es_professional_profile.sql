/*
  NephroCareSys Migration 014
  Expand Urine E/S composite profile for professional LIS result entry.
*/

USE [NephroCareSys];
GO

SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

DECLARE @UrineES INT = (SELECT LabTestID FROM ref.LabTests WHERE TestCode = N'URINE_ES');

IF @UrineES IS NOT NULL
BEGIN
    UPDATE ref.LabTests
    SET IsComposite = 1, AllowAttachments = 1, TestNameAr = N'Urine E/S'
    WHERE LabTestID = @UrineES;

    UPDATE ref.LabTestComponents SET ComponentNameAr = N'Color', DataType = N'OPTION', OptionsText = N'Pale Yellow|Yellow|Dark Yellow|Amber|Red|Brown|Other', IsRequired = 1, SortOrder = 10 WHERE ParentLabTestID = @UrineES AND ComponentCode = N'COLOR';
    UPDATE ref.LabTestComponents SET ComponentNameAr = N'Appearance', DataType = N'OPTION', OptionsText = N'Clear|Slightly Turbid|Turbid|Cloudy|Bloody', IsRequired = 1, SortOrder = 20 WHERE ParentLabTestID = @UrineES AND ComponentCode = N'APPEARANCE';
    UPDATE ref.LabTestComponents SET ComponentNameAr = N'Reaction / pH', DataType = N'NUMERIC', NormalLow = 4.5000, NormalHigh = 8.0000, IsRequired = 1, SortOrder = 40 WHERE ParentLabTestID = @UrineES AND ComponentCode = N'PH';
    UPDATE ref.LabTestComponents SET ComponentNameAr = N'Protein / Albumin', DataType = N'OPTION', OptionsText = N'Negative|Trace|+|++|+++|++++', SortOrder = 110 WHERE ParentLabTestID = @UrineES AND ComponentCode = N'PROTEIN';
    UPDATE ref.LabTestComponents SET ComponentNameAr = N'Glucose / Sugar', DataType = N'OPTION', OptionsText = N'Negative|Trace|+|++|+++|++++', SortOrder = 120 WHERE ParentLabTestID = @UrineES AND ComponentCode = N'SUGAR';
    UPDATE ref.LabTestComponents SET ComponentNameAr = N'RBC', DataType = N'TEXT', SortOrder = 210 WHERE ParentLabTestID = @UrineES AND ComponentCode = N'RBC';
    UPDATE ref.LabTestComponents SET ComponentNameAr = N'Pus Cells / WBC', DataType = N'TEXT', SortOrder = 200 WHERE ParentLabTestID = @UrineES AND ComponentCode = N'WBC';
    UPDATE ref.LabTestComponents SET ComponentNameAr = N'Casts', DataType = N'TEXT', SortOrder = 230 WHERE ParentLabTestID = @UrineES AND ComponentCode = N'CASTS';
    UPDATE ref.LabTestComponents SET ComponentNameAr = N'Crystals', DataType = N'TEXT', SortOrder = 240 WHERE ParentLabTestID = @UrineES AND ComponentCode = N'CRYSTALS';
    UPDATE ref.LabTestComponents SET ComponentNameAr = N'Organism', DataType = N'TEXT', SortOrder = 310 WHERE ParentLabTestID = @UrineES AND ComponentCode = N'ORGANISM';
    UPDATE ref.LabTestComponents SET ComponentNameAr = N'Culture Result', DataType = N'OPTION', OptionsText = N'No Growth|Insignificant Growth|Significant Growth|Mixed Growth|Contaminated Sample', SortOrder = 330 WHERE ParentLabTestID = @UrineES AND ComponentCode = N'CULTURE_RESULT';
    UPDATE ref.LabTestComponents SET ComponentNameAr = N'Sensitivity', DataType = N'TEXT', SortOrder = 350 WHERE ParentLabTestID = @UrineES AND ComponentCode = N'SENSITIVITY';

    MERGE ref.LabTestComponents AS target
    USING (VALUES
        (N'SPECIFIC_GRAVITY', N'Specific Gravity', N'NUMERIC', NULL, 1.0050, 1.0300, NULL, NULL, 30, 1),
        (N'KETONE', N'Ketone Bodies', N'OPTION', N'Negative|Trace|+|++|+++|++++', NULL, NULL, NULL, NULL, 130, 0),
        (N'BILIRUBIN', N'Bilirubin', N'OPTION', N'Negative|Trace|+|++|+++|++++', NULL, NULL, NULL, NULL, 140, 0),
        (N'BLOOD_HB', N'Blood / Hemoglobin', N'OPTION', N'Negative|Trace|+|++|+++|++++', NULL, NULL, NULL, NULL, 150, 0),
        (N'NITRITE', N'Nitrite', N'OPTION', N'Negative|Positive', NULL, NULL, NULL, NULL, 160, 0),
        (N'LEUKOCYTE_ESTERASE', N'Leukocyte Esterase', N'OPTION', N'Negative|Trace|+|++|+++|++++', NULL, NULL, NULL, NULL, 170, 0),
        (N'EPITHELIAL_CELLS', N'Epithelial Cells', N'TEXT', NULL, NULL, NULL, NULL, NULL, 220, 0),
        (N'BACTERIA', N'Bacteria', N'OPTION', N'Nil|Few|Moderate|Many', NULL, NULL, NULL, NULL, 250, 0),
        (N'YEAST_CELLS', N'Yeast Cells', N'OPTION', N'Nil|Few|Moderate|Many', NULL, NULL, NULL, NULL, 260, 0),
        (N'PARASITES', N'Parasites', N'TEXT', NULL, NULL, NULL, NULL, NULL, 270, 0),
        (N'MUCUS', N'Mucus', N'OPTION', N'Nil|Few|Moderate|Many', NULL, NULL, NULL, NULL, 280, 0),
        (N'AMORPHOUS_DEPOSITS', N'Amorphous Deposits', N'TEXT', NULL, NULL, NULL, NULL, NULL, 290, 0),
        (N'COLONY_COUNT', N'Colony Count', N'TEXT', NULL, NULL, NULL, NULL, NULL, 320, 0),
        (N'ANTIBIOTIC_TABLE', N'Antibiotic Sensitivity Table', N'TEXT', NULL, NULL, NULL, NULL, NULL, 340, 0),
        (N'RESISTANCE', N'Resistance', N'TEXT', NULL, NULL, NULL, NULL, NULL, 360, 0),
        (N'CLINICAL_INTERPRETATION', N'Clinical Interpretation', N'TEXT', NULL, NULL, NULL, NULL, NULL, 400, 0),
        (N'LAB_TECH_NOTES', N'Lab Technician Notes', N'TEXT', NULL, NULL, NULL, NULL, NULL, 410, 0),
        (N'DOCTOR_NOTES', N'Doctor Notes', N'TEXT', NULL, NULL, NULL, NULL, NULL, 420, 0),
        (N'RECOMMENDATIONS', N'Recommendations', N'TEXT', NULL, NULL, NULL, NULL, NULL, 430, 0)
    ) AS source (ComponentCode, ComponentNameAr, DataType, OptionsText, NormalLow, NormalHigh, CriticalLow, CriticalHigh, SortOrder, IsRequired)
    ON target.ParentLabTestID = @UrineES AND target.ComponentCode = source.ComponentCode
    WHEN MATCHED THEN UPDATE SET
        ComponentNameAr = source.ComponentNameAr,
        DataType = source.DataType,
        OptionsText = source.OptionsText,
        NormalLow = source.NormalLow,
        NormalHigh = source.NormalHigh,
        CriticalLow = source.CriticalLow,
        CriticalHigh = source.CriticalHigh,
        SortOrder = source.SortOrder,
        IsRequired = source.IsRequired,
        IsActive = 1
    WHEN NOT MATCHED THEN
        INSERT (ParentLabTestID, ComponentCode, ComponentNameAr, DataType, OptionsText, NormalLow, NormalHigh, CriticalLow, CriticalHigh, SortOrder, IsRequired, IsActive)
        VALUES (@UrineES, source.ComponentCode, source.ComponentNameAr, source.DataType, source.OptionsText, source.NormalLow, source.NormalHigh, source.CriticalLow, source.CriticalHigh, source.SortOrder, source.IsRequired, 1);
END
GO

PRINT N'Migration 014 completed: professional Urine E/S profile prepared.';
GO
