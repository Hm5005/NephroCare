namespace NephroCare.Api.Infrastructure;

/// <summary>
/// Shared SQL fragments for statistics, so every report counts the same thing the same way.
/// </summary>
public static class ReportingSql
{
    /// <summary>
    /// Every recorded absence, as a derived table: use it as <c>FROM (ReportingSql.Absences) ab</c>.
    /// Since group-based daily attendance (migration 031) an absence is stored in
    /// dialysis.PatientDailyAttendance and usually has no session; older absences live on the session.
    /// Both are included, and a session absence is skipped when the same patient/day is already in the attendance table.
    /// Columns: PatientID, AbsenceDate, AbsenceCode (ABSENT_EXCUSED / ABSENT_UNEXCUSED), AbsenceReason,
    ///          TreatmentGroupID, DoctorStaffID, ShiftTypeID, DialysisSessionID.
    /// </summary>
    public const string Absences = @"
SELECT da.PatientID,
       da.AttendanceDate AS AbsenceDate,
       CASE WHEN da.AttendanceStatusCode = N'ABSENT_EXCUSED' THEN N'ABSENT_EXCUSED' ELSE N'ABSENT_UNEXCUSED' END AS AbsenceCode,
       COALESCE(da.AbsenceReason, da.AttendanceNote) AS AbsenceReason,
       da.TreatmentGroupID,
       da.DoctorStaffID,
       CAST(da.ShiftTypeID AS int) AS ShiftTypeID,
       da.DialysisSessionID
FROM dialysis.PatientDailyAttendance da
WHERE da.AttendanceStatusCode IN (N'ABSENT', N'ABSENT_EXCUSED', N'ABSENT_UNEXCUSED')
UNION ALL
SELECT ds.PatientID,
       ds.SessionDate,
       CASE WHEN ast.StatusCode = N'ABSENT_EXCUSED' THEN N'ABSENT_EXCUSED' ELSE N'ABSENT_UNEXCUSED' END,
       ds.AbsenceReason,
       ds.TreatmentGroupID,
       ds.ResponsibleDoctorID,
       CAST(ds.ShiftTypeID AS int),
       ds.DialysisSessionID
FROM dialysis.DialysisSessions ds
LEFT JOIN ref.PatientAttendanceStatuses ast ON ast.AttendanceStatusID = ds.AttendanceStatusID
LEFT JOIN ref.DialysisSessionStatuses sst ON sst.SessionStatusID = ds.SessionStatusID
WHERE (ast.StatusCode IN (N'ABSENT_EXCUSED', N'ABSENT_UNEXCUSED') OR sst.StatusCode = N'ABSENT')
  AND NOT EXISTS (
      SELECT 1 FROM dialysis.PatientDailyAttendance da2
      WHERE da2.PatientID = ds.PatientID
        AND da2.AttendanceDate = ds.SessionDate
        AND da2.AttendanceStatusCode IN (N'ABSENT', N'ABSENT_EXCUSED', N'ABSENT_UNEXCUSED'))";
}
