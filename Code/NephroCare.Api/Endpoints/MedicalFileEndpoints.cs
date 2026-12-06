using Microsoft.Data.SqlClient;
using NephroCare.Api.Infrastructure;
using NephroCare.Api.Security;

namespace NephroCare.Api.Endpoints;

/// <summary>
/// The patient's medical file as one page: each section is returned only when the user's permissions
/// allow it, so the tabs a user sees (and prints) match what the user may read.
/// </summary>
public static class MedicalFileEndpoints
{
    public static IEndpointRouteBuilder MapMedicalFileEndpoints(this IEndpointRouteBuilder app)
    {
        app.MapGet("/api/patients/{patientId:int}/medical-file", GetAsync).RequireAuthorization().WithTags("Patients");
        return app;
    }

    private static bool Any(HttpContext ctx, params string[] codes) => codes.Any(ctx.User.HasPermission);

    private static async Task<IResult> GetAsync(HttpContext ctx, Db db, int patientId, bool? print)
    {
        if (!ctx.User.HasPermission("PATIENT.VIEW")) return PermissionExtensions.ForbiddenArabic();
        var fromDate = DateTime.Today.AddYears(-20);
        var toDate = DateTime.Today.AddDays(1).AddTicks(-1);
        await using var conn = db.CreateConnection();
        await conn.OpenAsync();
        if (!await PatientEndpoints.CanAccessPatientAsync(conn, ctx, patientId))
        {
            await AuditWriter.WriteAsync(conn, ctx, "UNAUTHORIZED_MEDICAL_FILE_ACCESS", "core.Patients", patientId.ToString(), null, "رفض فتح ملف مريض خارج مجموعة الطبيب");
            return PermissionExtensions.ForbiddenArabic();
        }
        var data = new Dictionary<string, object>();
        var patient = await RowsAsync(conn, @"
SELECT TOP 1 p.PatientID, p.MedicalRecordNo, p.RegistrationNo, p.NationalNo, p.FullNameAr, p.FullNameEn,
       g.GenderNameAr, n.NationalityNameAr, COALESCE(c.CityNameAr, p.CityName) AS CityNameAr, p.AddressText, p.MobileNo, p.ContactPersonName, p.EmergencyPhone,
       doc.FullNameAr AS DoctorName, tg.GroupNameAr, ps.StatusNameAr AS PatientStatus, it.InfectionNameAr AS InfectionStatus, p.RegistrationDate
FROM core.Patients p
LEFT JOIN ref.Genders g ON g.GenderID=p.GenderID
LEFT JOIN ref.Nationalities n ON n.NationalityID=p.NationalityID
LEFT JOIN ref.Cities c ON c.CityID=p.CityID
LEFT JOIN dialysis.TreatmentGroups tg ON tg.TreatmentGroupID=p.CurrentTreatmentGroupID
LEFT JOIN core.Staff doc ON doc.StaffID=COALESCE(tg.SupervisingDoctorID,p.SupervisingDoctorID)
LEFT JOIN ref.PatientStatuses ps ON ps.PatientStatusID=p.PatientStatusID
LEFT JOIN ref.InfectionTypes it ON it.InfectionTypeID=p.CurrentInfectionTypeID
WHERE p.PatientID=@PatientID", patientId, fromDate, toDate);
        if (patient.Count == 0) return Results.NotFound(new { success = false, message = "المريض غير موجود" });
        data["patient"] = patient;
        if (Any(ctx, "SESSION.VIEW", "DOCTOR.WORKSPACE"))
            data["sessions"] = await RowsAsync(conn, @"
SELECT ds.SessionNo, ds.SessionDate, ds.ActualStartTime, ds.ActualEndTime, st.StatusNameAr, m.MachineCode, doc.FullNameAr AS DoctorName,
       ds.PreWeight_Kg, ds.PostWeight_Kg,
       CONCAT(ds.StartSystolicBP, '/', ds.StartDiastolicBP) AS PreBloodPressure,
       CONCAT(ds.EndSystolicBP, '/', ds.EndDiastolicBP) AS PostBloodPressure,
       ds.SessionNotes
FROM dialysis.DialysisSessions ds
LEFT JOIN ref.DialysisSessionStatuses st ON st.SessionStatusID=ds.SessionStatusID
LEFT JOIN dialysis.DialysisMachines m ON m.MachineID=ds.MachineID
LEFT JOIN core.Staff doc ON doc.StaffID=ds.ResponsibleDoctorID
WHERE ds.PatientID=@PatientID AND ds.SessionDate BETWEEN CONVERT(date,@From) AND CONVERT(date,@To)
ORDER BY ds.SessionDate DESC", patientId, fromDate, toDate);
        if (Any(ctx, "LAB.VIEW", "DOCTOR.WORKSPACE"))
            data["labs"] = await RowsAsync(conn, @"
SELECT o.LabOrderNo, o.OrderedAt, lt.TestNameAr, r.NumericValue, r.TextValue, r.IsCritical, r.ResultDate
FROM lab.LabOrders o
LEFT JOIN lab.LabOrderTests ot ON ot.LabOrderID=o.LabOrderID
LEFT JOIN ref.LabTests lt ON lt.LabTestID=ot.LabTestID
LEFT JOIN lab.LabResults r ON r.LabOrderTestID=ot.LabOrderTestID
WHERE o.PatientID=@PatientID AND o.OrderedAt BETWEEN @From AND @To
ORDER BY o.OrderedAt DESC", patientId, fromDate, toDate);
        if (Any(ctx, "PHARMACY.VIEW", "INVENTORY.VIEW", "DOCTOR.WORKSPACE"))
        {
            data["medications"] = await RowsAsync(conn, @"
SELECT v.IssueVoucherNo, v.IssueTypeCode, v.IssueDate, ds.SessionNo, doc.FullNameAr AS DoctorName, i.ItemCode, i.ItemNameAr, vi.Quantity, u.UnitNameAr
FROM inventory.IssueVouchers v
INNER JOIN inventory.IssueVoucherItems vi ON vi.IssueVoucherID=v.IssueVoucherID
INNER JOIN inventory.InventoryItems i ON i.InventoryItemID=vi.InventoryItemID
LEFT JOIN ref.UnitsOfMeasure u ON u.UnitID=vi.UnitID
LEFT JOIN dialysis.DialysisSessions ds ON ds.DialysisSessionID=v.DialysisSessionID
LEFT JOIN core.Staff doc ON doc.StaffID=v.DoctorStaffID
WHERE v.PatientID=@PatientID AND v.IssueDate BETWEEN @From AND @To AND v.IssueStatus=N'APPROVED'
ORDER BY v.IssueDate DESC", patientId, fromDate, toDate);
            data["bags"] = await RowsAsync(conn, @"
SELECT b.BagNo, b.CurrentDispenseDate, COALESCE(b.NextPickupDate,b.ExpectedPickupDate) AS NextPickupDate, s.StatusNameAr, i.ItemNameAr, bi.Quantity, u.UnitNameAr
FROM pharmacy.MonthlyMedicationBags b
LEFT JOIN ref.MedicationBagStatuses s ON s.MedicationBagStatusID=b.MedicationBagStatusID
LEFT JOIN pharmacy.MonthlyMedicationBagItems bi ON bi.MedicationBagID=b.MedicationBagID
LEFT JOIN inventory.InventoryItems i ON i.InventoryItemID=bi.InventoryItemID
LEFT JOIN ref.UnitsOfMeasure u ON u.UnitID=bi.UnitID
WHERE b.PatientID=@PatientID
ORDER BY b.BagYear DESC, b.BagMonth DESC", patientId, fromDate, toDate);
        }
        if (Any(ctx, "INFECTION.VIEW", "INFECTION.MANAGE", "DOCTOR.WORKSPACE"))
            data["infection"] = await RowsAsync(conn, @"
SELECT COALESCE(h.EffectiveFrom, h.TestDate, h.RecordedAt) AS StatusDate, it.InfectionNameAr, N'سجل عدوى' AS SourceType, h.ResultText, h.Notes AS ChangeReason
FROM infection.PatientInfectionHistory h
INNER JOIN ref.InfectionTypes it ON it.InfectionTypeID=h.InfectionTypeID
WHERE h.PatientID=@PatientID
ORDER BY COALESCE(h.EffectiveFrom, h.TestDate, h.RecordedAt) DESC", patientId, fromDate, toDate);
        if (Any(ctx, "ARCHIVE.OPEN", "PATIENT.ARCHIVE"))
            data["documents"] = await RowsAsync(conn, @"
SELECT PatientDocumentID, DocumentCode, DocumentTitle, DocumentType, DocumentDate, IsExternal, SourceFacilityName, COALESCE(PhysicalFilePath, FilePath) AS FilePath, UploadedAt
FROM core.PatientDocuments
WHERE PatientID=@PatientID AND IsDeleted=0
ORDER BY UploadedAt DESC", patientId, fromDate, toDate);
        if (print == true)
            await AuditWriter.WriteAsync(conn, ctx, "PRINT_PATIENT_MEDICAL_FILE", "core.Patients", patientId.ToString(), null, string.Join(",", data.Keys));
        else
            await AuditWriter.WriteAsync(conn, ctx, "OPEN_PATIENT_MEDICAL_FILE", "core.Patients", patientId.ToString(), null, string.Join(",", data.Keys));
        return Results.Ok(new { success = true, data });
    }

    private static async Task<List<Dictionary<string, object?>>> RowsAsync(SqlConnection conn, string sql, int patientId, DateTime from, DateTime to)
    {
        await using var cmd = conn.CreateCommand();
        cmd.CommandText = sql;
        cmd.Parameters.AddWithValue("@PatientID", patientId);
        if (sql.Contains("@From")) cmd.Parameters.AddWithValue("@From", from);
        if (sql.Contains("@To")) cmd.Parameters.AddWithValue("@To", to);
        var rows = new List<Dictionary<string, object?>>();
        await using var reader = await cmd.ExecuteReaderAsync();
        while (await reader.ReadAsync())
        {
            var row = new Dictionary<string, object?>();
            for (var i = 0; i < reader.FieldCount; i++)
            {
                var name = reader.GetName(i);
                row[char.ToLowerInvariant(name[0]) + name[1..]] = reader.IsDBNull(i) ? null : reader.GetValue(i);
            }
            rows.Add(row);
        }
        return rows;
    }
}
