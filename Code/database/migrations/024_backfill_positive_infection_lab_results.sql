SET NOCOUNT ON;
SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;

;WITH PositiveResults AS
(
    SELECT
        r.LabResultID,
        r.LabOrderID,
        r.PatientID,
        r.TextValue,
        lt.TestCode,
        lt.TestNameAr,
        it.InfectionTypeID,
        CASE
            WHEN UPPER(ISNULL(lt.TestCode,N'')) LIKE N'%HIV%' OR UPPER(ISNULL(lt.TestNameAr,N'')) LIKE N'%HIV%' THEN 1
            WHEN UPPER(ISNULL(lt.TestCode,N'')) LIKE N'%HBV%' OR UPPER(ISNULL(lt.TestCode,N'')) LIKE N'%HBSAG%' OR UPPER(ISNULL(lt.TestNameAr,N'')) LIKE N'%HBV%' THEN 2
            WHEN UPPER(ISNULL(lt.TestCode,N'')) LIKE N'%HCV%' OR UPPER(ISNULL(lt.TestNameAr,N'')) LIKE N'%HCV%' THEN 3
            ELSE 99
        END AS PriorityNo,
        r.ResultDate,
        r.EnteredByUserID,
        r.VerifiedByStaffID
    FROM lab.LabResults r
    INNER JOIN ref.LabTests lt ON lt.LabTestID = r.LabTestID
    INNER JOIN ref.InfectionTypes it ON it.InfectionCode =
        CASE
            WHEN UPPER(ISNULL(lt.TestCode,N'')) LIKE N'%HIV%' OR UPPER(ISNULL(lt.TestNameAr,N'')) LIKE N'%HIV%' THEN N'HIV_POSITIVE'
            WHEN UPPER(ISNULL(lt.TestCode,N'')) LIKE N'%HBV%' OR UPPER(ISNULL(lt.TestCode,N'')) LIKE N'%HBSAG%' OR UPPER(ISNULL(lt.TestNameAr,N'')) LIKE N'%HBV%' THEN N'HBV_POSITIVE'
            WHEN UPPER(ISNULL(lt.TestCode,N'')) LIKE N'%HCV%' OR UPPER(ISNULL(lt.TestNameAr,N'')) LIKE N'%HCV%' THEN N'HCV_POSITIVE'
        END
    WHERE r.TextValue IS NOT NULL
      AND (
          UPPER(ISNULL(lt.TestCode,N'')) LIKE N'%HIV%'
          OR UPPER(ISNULL(lt.TestCode,N'')) LIKE N'%HCV%'
          OR UPPER(ISNULL(lt.TestCode,N'')) LIKE N'%HBV%'
          OR UPPER(ISNULL(lt.TestCode,N'')) LIKE N'%HBSAG%'
          OR UPPER(ISNULL(lt.TestNameAr,N'')) LIKE N'%HIV%'
          OR UPPER(ISNULL(lt.TestNameAr,N'')) LIKE N'%HCV%'
          OR UPPER(ISNULL(lt.TestNameAr,N'')) LIKE N'%HBV%'
      )
      AND (
          UPPER(r.TextValue) LIKE N'%POSITIVE%'
          OR UPPER(r.TextValue) LIKE N'%REACTIVE%'
          OR UPPER(r.TextValue) LIKE N'%DETECTED%'
          OR r.TextValue LIKE N'%موجب%'
          OR r.TextValue LIKE N'%إيجابي%'
          OR r.TextValue LIKE N'%ايجابي%'
          OR r.TextValue = N'+'
      )
      AND UPPER(r.TextValue) NOT LIKE N'%NEGATIVE%'
      AND UPPER(r.TextValue) NOT LIKE N'%NON%REACTIVE%'
      AND UPPER(r.TextValue) NOT LIKE N'%NOT%DETECTED%'
)
UPDATE r
SET IsCritical = 1,
    IsAbnormal = 1
FROM lab.LabResults r
INNER JOIN PositiveResults pr ON pr.LabResultID = r.LabResultID;

;WITH PositiveResults AS
(
    SELECT r.LabResultID, r.LabOrderID, r.PatientID, r.TextValue, lt.TestCode, lt.TestNameAr,
           r.EnteredByUserID,
           CASE
               WHEN UPPER(ISNULL(lt.TestCode,N'')) LIKE N'%HIV%' OR UPPER(ISNULL(lt.TestNameAr,N'')) LIKE N'%HIV%' THEN N'HIV_POSITIVE'
               WHEN UPPER(ISNULL(lt.TestCode,N'')) LIKE N'%HBV%' OR UPPER(ISNULL(lt.TestCode,N'')) LIKE N'%HBSAG%' OR UPPER(ISNULL(lt.TestNameAr,N'')) LIKE N'%HBV%' THEN N'HBV_POSITIVE'
               WHEN UPPER(ISNULL(lt.TestCode,N'')) LIKE N'%HCV%' OR UPPER(ISNULL(lt.TestNameAr,N'')) LIKE N'%HCV%' THEN N'HCV_POSITIVE'
           END AS InfectionCode
    FROM lab.LabResults r
    INNER JOIN ref.LabTests lt ON lt.LabTestID = r.LabTestID
    WHERE r.TextValue IS NOT NULL
      AND (
          UPPER(ISNULL(lt.TestCode,N'')) LIKE N'%HIV%' OR UPPER(ISNULL(lt.TestCode,N'')) LIKE N'%HCV%'
          OR UPPER(ISNULL(lt.TestCode,N'')) LIKE N'%HBV%' OR UPPER(ISNULL(lt.TestCode,N'')) LIKE N'%HBSAG%'
          OR UPPER(ISNULL(lt.TestNameAr,N'')) LIKE N'%HIV%' OR UPPER(ISNULL(lt.TestNameAr,N'')) LIKE N'%HCV%' OR UPPER(ISNULL(lt.TestNameAr,N'')) LIKE N'%HBV%'
      )
      AND (
          UPPER(r.TextValue) LIKE N'%POSITIVE%' OR UPPER(r.TextValue) LIKE N'%REACTIVE%' OR UPPER(r.TextValue) LIKE N'%DETECTED%'
          OR r.TextValue LIKE N'%موجب%' OR r.TextValue LIKE N'%إيجابي%' OR r.TextValue LIKE N'%ايجابي%' OR r.TextValue = N'+'
      )
      AND UPPER(r.TextValue) NOT LIKE N'%NEGATIVE%' AND UPPER(r.TextValue) NOT LIKE N'%NON%REACTIVE%' AND UPPER(r.TextValue) NOT LIKE N'%NOT%DETECTED%'
)
INSERT INTO infection.InfectionScreenings
(PatientID, ScreeningDate, HIVResult, HCVResult, HBVResult, Notes, EnteredByUserID, SourceType, LabOrderID, LabResultID)
SELECT pr.PatientID, CONVERT(date, GETDATE()),
       CASE WHEN pr.InfectionCode=N'HIV_POSITIVE' THEN pr.TextValue ELSE NULL END,
       CASE WHEN pr.InfectionCode=N'HCV_POSITIVE' THEN pr.TextValue ELSE NULL END,
       CASE WHEN pr.InfectionCode=N'HBV_POSITIVE' THEN pr.TextValue ELSE NULL END,
       N'تحديث تلقائي من نتيجة مختبر إيجابية', pr.EnteredByUserID, N'LAB_RESULT', pr.LabOrderID, pr.LabResultID
FROM PositiveResults pr
WHERE NOT EXISTS (SELECT 1 FROM infection.InfectionScreenings s WHERE s.LabResultID = pr.LabResultID);

;WITH PositiveResults AS
(
    SELECT r.LabResultID, r.LabOrderID, r.PatientID, r.TextValue, lt.TestCode, lt.TestNameAr,
           it.InfectionTypeID, r.ResultDate, r.EnteredByUserID, r.VerifiedByStaffID
    FROM lab.LabResults r
    INNER JOIN ref.LabTests lt ON lt.LabTestID = r.LabTestID
    INNER JOIN ref.InfectionTypes it ON it.InfectionCode =
        CASE
            WHEN UPPER(ISNULL(lt.TestCode,N'')) LIKE N'%HIV%' OR UPPER(ISNULL(lt.TestNameAr,N'')) LIKE N'%HIV%' THEN N'HIV_POSITIVE'
            WHEN UPPER(ISNULL(lt.TestCode,N'')) LIKE N'%HBV%' OR UPPER(ISNULL(lt.TestCode,N'')) LIKE N'%HBSAG%' OR UPPER(ISNULL(lt.TestNameAr,N'')) LIKE N'%HBV%' THEN N'HBV_POSITIVE'
            WHEN UPPER(ISNULL(lt.TestCode,N'')) LIKE N'%HCV%' OR UPPER(ISNULL(lt.TestNameAr,N'')) LIKE N'%HCV%' THEN N'HCV_POSITIVE'
        END
    WHERE r.TextValue IS NOT NULL
      AND (
          UPPER(ISNULL(lt.TestCode,N'')) LIKE N'%HIV%' OR UPPER(ISNULL(lt.TestCode,N'')) LIKE N'%HCV%'
          OR UPPER(ISNULL(lt.TestCode,N'')) LIKE N'%HBV%' OR UPPER(ISNULL(lt.TestCode,N'')) LIKE N'%HBSAG%'
          OR UPPER(ISNULL(lt.TestNameAr,N'')) LIKE N'%HIV%' OR UPPER(ISNULL(lt.TestNameAr,N'')) LIKE N'%HCV%' OR UPPER(ISNULL(lt.TestNameAr,N'')) LIKE N'%HBV%'
      )
      AND (
          UPPER(r.TextValue) LIKE N'%POSITIVE%' OR UPPER(r.TextValue) LIKE N'%REACTIVE%' OR UPPER(r.TextValue) LIKE N'%DETECTED%'
          OR r.TextValue LIKE N'%موجب%' OR r.TextValue LIKE N'%إيجابي%' OR r.TextValue LIKE N'%ايجابي%' OR r.TextValue = N'+'
      )
      AND UPPER(r.TextValue) NOT LIKE N'%NEGATIVE%' AND UPPER(r.TextValue) NOT LIKE N'%NON%REACTIVE%' AND UPPER(r.TextValue) NOT LIKE N'%NOT%DETECTED%'
)
INSERT INTO infection.PatientInfectionHistory
(PatientID, InfectionTypeID, TestDate, ResultText, EffectiveFrom, Notes, RecordedByUserID, SourceType, SourceTable, SourceRecordID, LabOrderID, LabResultID, ChangeReason, ApprovedByStaffID, CreatedByUserID)
SELECT pr.PatientID, pr.InfectionTypeID, ISNULL(pr.ResultDate, CONVERT(date, GETDATE())), pr.TestCode + N'=' + pr.TextValue,
       ISNULL(pr.ResultDate, CONVERT(date, GETDATE())),
       N'LabOrderID=' + CONVERT(NVARCHAR(30), pr.LabOrderID) + N'; LabResultID=' + CONVERT(NVARCHAR(30), pr.LabResultID),
       pr.EnteredByUserID, N'LAB_RESULT', N'lab.LabResults', pr.LabResultID, pr.LabOrderID, pr.LabResultID,
       N'تحديث تلقائي من نتيجة مختبر إيجابية', pr.VerifiedByStaffID, pr.EnteredByUserID
FROM PositiveResults pr
WHERE NOT EXISTS (
    SELECT 1 FROM infection.PatientInfectionHistory h
    WHERE h.PatientID = pr.PatientID AND h.LabResultID = pr.LabResultID AND h.InfectionTypeID = pr.InfectionTypeID
);

;WITH PositiveResults AS
(
    SELECT r.PatientID, it.InfectionTypeID,
           CASE
               WHEN UPPER(ISNULL(lt.TestCode,N'')) LIKE N'%HIV%' OR UPPER(ISNULL(lt.TestNameAr,N'')) LIKE N'%HIV%' THEN 1
               WHEN UPPER(ISNULL(lt.TestCode,N'')) LIKE N'%HBV%' OR UPPER(ISNULL(lt.TestCode,N'')) LIKE N'%HBSAG%' OR UPPER(ISNULL(lt.TestNameAr,N'')) LIKE N'%HBV%' THEN 2
               WHEN UPPER(ISNULL(lt.TestCode,N'')) LIKE N'%HCV%' OR UPPER(ISNULL(lt.TestNameAr,N'')) LIKE N'%HCV%' THEN 3
               ELSE 99
           END AS PriorityNo
    FROM lab.LabResults r
    INNER JOIN ref.LabTests lt ON lt.LabTestID = r.LabTestID
    INNER JOIN ref.InfectionTypes it ON it.InfectionCode =
        CASE
            WHEN UPPER(ISNULL(lt.TestCode,N'')) LIKE N'%HIV%' OR UPPER(ISNULL(lt.TestNameAr,N'')) LIKE N'%HIV%' THEN N'HIV_POSITIVE'
            WHEN UPPER(ISNULL(lt.TestCode,N'')) LIKE N'%HBV%' OR UPPER(ISNULL(lt.TestCode,N'')) LIKE N'%HBSAG%' OR UPPER(ISNULL(lt.TestNameAr,N'')) LIKE N'%HBV%' THEN N'HBV_POSITIVE'
            WHEN UPPER(ISNULL(lt.TestCode,N'')) LIKE N'%HCV%' OR UPPER(ISNULL(lt.TestNameAr,N'')) LIKE N'%HCV%' THEN N'HCV_POSITIVE'
        END
    WHERE r.TextValue IS NOT NULL
      AND (
          UPPER(r.TextValue) LIKE N'%POSITIVE%' OR UPPER(r.TextValue) LIKE N'%REACTIVE%' OR UPPER(r.TextValue) LIKE N'%DETECTED%'
          OR r.TextValue LIKE N'%موجب%' OR r.TextValue LIKE N'%إيجابي%' OR r.TextValue LIKE N'%ايجابي%' OR r.TextValue = N'+'
      )
      AND UPPER(r.TextValue) NOT LIKE N'%NEGATIVE%' AND UPPER(r.TextValue) NOT LIKE N'%NON%REACTIVE%' AND UPPER(r.TextValue) NOT LIKE N'%NOT%DETECTED%'
),
Ranked AS
(
    SELECT PatientID, InfectionTypeID, ROW_NUMBER() OVER (PARTITION BY PatientID ORDER BY PriorityNo) AS rn
    FROM PositiveResults
)
UPDATE p
SET CurrentInfectionTypeID = r.InfectionTypeID
FROM core.Patients p
INNER JOIN Ranked r ON r.PatientID = p.PatientID AND r.rn = 1;
