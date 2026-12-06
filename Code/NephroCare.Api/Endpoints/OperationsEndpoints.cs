using System.Data;
using Microsoft.Data.SqlClient;
using NephroCare.Api.Infrastructure;
using NephroCare.Api.Models;
using NephroCare.Api.Security;

namespace NephroCare.Api.Endpoints;

public static class OperationsEndpoints
{
    public static IEndpointRouteBuilder MapOperationsEndpoints(this IEndpointRouteBuilder app)
    {
        var clinical = app.MapGroup("/api/clinical").RequireAuthorization().WithTags("Clinical EMR");
        clinical.MapGet("/patient/{patientId:int}", GetClinicalPatientAsync);
        clinical.MapPost("/visits", CreateVisitAsync);
        clinical.MapPost("/diagnoses", CreateDiagnosisAsync);

        var inventory = app.MapGroup("/api/inventory").RequireAuthorization().WithTags("Inventory");
        inventory.MapGet("/lookups", GetInventoryLookupsAsync);
        inventory.MapGet("/dashboard", GetInventoryDashboardAsync);
        inventory.MapGet("/suppliers", GetSuppliersAsync);
        inventory.MapPost("/suppliers", CreateSupplierAsync);
        inventory.MapPut("/suppliers/{id:int}", UpdateSupplierAsync);
        inventory.MapDelete("/suppliers/{id:int}", DeleteSupplierAsync);
        inventory.MapGet("/items", GetInventoryItemsAsync);
        inventory.MapGet("/items/{id:int}", GetInventoryItemDetailsAsync);
        inventory.MapPost("/items", CreateInventoryItemAsync);
        inventory.MapPut("/items/{id:int}", UpdateInventoryItemAsync);
        inventory.MapDelete("/items/{id:int}", DeleteInventoryItemAsync);
        inventory.MapGet("/audit", GetInventoryAuditLogsAsync);
        // No free-form stock movements: stock changes only through an approved document (receipt, issue, return, transfer, adjustment, disposal).
        inventory.MapGet("/receipts", GetPurchaseReceiptsAsync);
        inventory.MapGet("/receipts/{id:long}", GetPurchaseReceiptDetailsAsync);
        inventory.MapPost("/receipts", CreatePurchaseReceiptAsync);
        inventory.MapPut("/receipts/{id:long}", UpdatePurchaseReceiptAsync);
        inventory.MapDelete("/receipts/{id:long}", DeletePurchaseReceiptAsync);
        inventory.MapPost("/receipts/{id:long}/approve", ApprovePurchaseReceiptAsync);
        inventory.MapPost("/receipts/{id:long}/cancel", CancelPurchaseReceiptAsync);
        inventory.MapGet("/issues", GetIssueVouchersAsync);
        inventory.MapGet("/issues/{id:long}", GetIssueVoucherDetailsAsync);
        inventory.MapPost("/issues", CreateIssueVoucherAsync);
        inventory.MapPut("/issues/{id:long}", UpdateIssueVoucherAsync);
        inventory.MapDelete("/issues/{id:long}", DeleteIssueVoucherAsync);
        inventory.MapPost("/issues/{id:long}/approve", ApproveIssueVoucherAsync);
        inventory.MapPost("/issues/{id:long}/cancel", CancelIssueVoucherAsync);
        inventory.MapGet("/reports", GetInventoryReportsAsync);
        inventory.MapPost("/counts", CreateInventoryCountAsync);

        var machines = app.MapGroup("/api/machines").RequireAuthorization().WithTags("Dialysis Machines");
        machines.MapGet("/lookups", GetMachineLookupsAsync);
        machines.MapGet("/", GetMachinesAsync);
        machines.MapPost("/", CreateMachineAsync);
        machines.MapPut("/{id:int}", UpdateMachineAsync);
        machines.MapPut("/{id:int}/status", ChangeMachineStatusAsync);
        machines.MapGet("/{id:int}/usage", GetMachineUsageAsync);
        machines.MapGet("/reports", GetMachineReportsAsync);

        var pharmacy = app.MapGroup("/api/pharmacy").RequireAuthorization().WithTags("Pharmacy");
        pharmacy.MapGet("/bags", GetMedicationBagsAsync);
        pharmacy.MapGet("/bags/due", GetMedicationBagsDueAsync);
        pharmacy.MapGet("/bags/{id:long}", GetMedicationBagDetailsAsync);
        pharmacy.MapPost("/bags", CreateMedicationBagAsync);
        pharmacy.MapPost("/bag-items", AddMedicationBagItemAsync);
        pharmacy.MapPost("/bags/{id:long}/prepare", PrepareMedicationBagAsync);
        pharmacy.MapPost("/bags/{id:long}/deliver", DeliverMedicationBagAsync);
        pharmacy.MapGet("/bags/{id:long}/receipt", GetMedicationBagReceiptAsync);

        var infection = app.MapGroup("/api/infection").RequireAuthorization().WithTags("Infection Control");
        infection.MapGet("/dashboard", GetInfectionDashboardAsync);
        infection.MapPost("/screenings", CreateInfectionScreeningAsync);

        var reports = app.MapGroup("/api/reports").RequireAuthorization().WithTags("Reports");
        reports.MapGet("/executive", GetExecutiveReportAsync);
        reports.MapGet("/doctors-active", GetDoctorsActiveAsync);
        reports.MapGet("/patient/{patientId:int}/full-file", GetPatientFullFileAsync);

        var archive = app.MapGroup("/api/archive").RequireAuthorization().WithTags("Archive");
        archive.MapGet("/documents", GetArchiveDocumentsAsync);
        archive.MapPost("/documents", CreateArchiveDocumentAsync);
        archive.MapPost("/documents/upload", UploadArchiveDocumentAsync).DisableAntiforgery();

        var audit = app.MapGroup("/api/audit").RequireAuthorization().WithTags("Audit");
        audit.MapGet("/activity", GetUserActivityAsync);

        return app;
    }

    private static async Task<IResult> GetClinicalPatientAsync(HttpContext ctx, Db db, int patientId)
    {
        if (!ctx.User.HasPermission("EMR.VIEW")) return PermissionExtensions.ForbiddenArabic();
        await using var conn = db.CreateConnection();
        await conn.OpenAsync();

        return Results.Ok(new
        {
            success = true,
            data = new
            {
                diagnoses = await QueryRowsAsync(conn, @"
SELECT TOP 20 PatientDiagnosisID, DiagnosisName, DiagnosisType, DiagnosedAt, Notes, IsActive
FROM clinical.PatientDiagnoses
WHERE PatientID = @PatientID
ORDER BY DiagnosedAt DESC, PatientDiagnosisID DESC", patientId),
                visits = await QueryRowsAsync(conn, @"
SELECT TOP 20 v.PatientVisitID, v.VisitNo, v.VisitDateTime, v.VisitType, d.FullNameAr AS DoctorName,
       v.ChiefComplaint, v.ClinicalFindings, v.DoctorNotes, v.Recommendations, v.NextVisitDate
FROM clinical.PatientVisits v
LEFT JOIN core.Staff d ON d.StaffID = v.DoctorStaffID
WHERE v.PatientID = @PatientID
ORDER BY v.VisitDateTime DESC", patientId),
                currentMedications = await QueryRowsAsync(conn, @"
SELECT TOP 30 CurrentMedicationID, MedicationName, DoseText, FrequencyText, StartDate, EndDate, Notes, IsActive
FROM clinical.CurrentMedications
WHERE PatientID = @PatientID
ORDER BY IsActive DESC, StartDate DESC", patientId),
                documents = await QueryRowsAsync(conn, @"
SELECT TOP 30 PatientDocumentID, DocumentTitle, DocumentType, FilePath, DocumentDate, UploadedAt, SearchKeywords, IsLegalConsent, SignedByPatient
FROM core.PatientDocuments
WHERE PatientID = @PatientID AND IsDeleted = 0
ORDER BY UploadedAt DESC", patientId)
            }
        });
    }

    private static async Task<IResult> CreateVisitAsync(HttpContext ctx, Db db, ClinicalVisitInput input)
    {
        if (!ctx.User.HasPermission("EMR.MANAGE")) return PermissionExtensions.ForbiddenArabic();
        if (input.PatientId <= 0) return Results.BadRequest(new { success = false, message = "اختيار المريض مطلوب" });

        await using var conn = db.CreateConnection();
        await conn.OpenAsync();
        await using var cmd = conn.CreateCommand();
        cmd.CommandText = @"
DECLARE @VisitNo NVARCHAR(50) = N'V' + FORMAT(SYSDATETIME(), N'yyyyMMddHHmmss');
INSERT INTO clinical.PatientVisits
(PatientID, VisitNo, VisitDateTime, VisitType, DoctorStaffID, DialysisSessionID, ChiefComplaint, ClinicalFindings, DoctorNotes, Recommendations, NextVisitDate, CreatedByUserID)
OUTPUT INSERTED.PatientVisitID
VALUES
(@PatientID, @VisitNo, @VisitDateTime, @VisitType, @DoctorStaffID, @DialysisSessionID, @ChiefComplaint, @ClinicalFindings, @DoctorNotes, @Recommendations, @NextVisitDate, @UserID);";
        Add(cmd, "@PatientID", input.PatientId);
        Add(cmd, "@VisitDateTime", input.VisitDateTime == default ? DateTime.Now : input.VisitDateTime);
        Add(cmd, "@VisitType", input.VisitType ?? "FOLLOW_UP");
        Add(cmd, "@DoctorStaffID", input.DoctorStaffId);
        Add(cmd, "@DialysisSessionID", input.DialysisSessionId);
        Add(cmd, "@ChiefComplaint", input.ChiefComplaint);
        Add(cmd, "@ClinicalFindings", input.ClinicalFindings);
        Add(cmd, "@DoctorNotes", input.DoctorNotes);
        Add(cmd, "@Recommendations", input.Recommendations);
        Add(cmd, "@NextVisitDate", input.NextVisitDate);
        Add(cmd, "@UserID", GetUserId(ctx));
        var id = Convert.ToInt64(await cmd.ExecuteScalarAsync());
        return Results.Ok(new { success = true, message = "تم حفظ الزيارة السريرية", data = new { patientVisitId = id } });
    }

    private static async Task<IResult> CreateDiagnosisAsync(HttpContext ctx, Db db, DiagnosisInput input)
    {
        if (!ctx.User.HasPermission("EMR.MANAGE")) return PermissionExtensions.ForbiddenArabic();
        if (input.PatientId <= 0 || string.IsNullOrWhiteSpace(input.DiagnosisName))
            return Results.BadRequest(new { success = false, message = "المريض واسم التشخيص مطلوبان" });

        await using var conn = db.CreateConnection();
        await conn.OpenAsync();
        await using var cmd = conn.CreateCommand();
        cmd.CommandText = @"
INSERT INTO clinical.PatientDiagnoses
(PatientID, DiagnosisCode, DiagnosisName, DiagnosisType, DiagnosedAt, Notes, IsActive, CreatedByUserID)
OUTPUT INSERTED.PatientDiagnosisID
VALUES (@PatientID, @DiagnosisCode, @DiagnosisName, @DiagnosisType, @DiagnosedAt, @Notes, 1, @UserID);";
        Add(cmd, "@PatientID", input.PatientId);
        Add(cmd, "@DiagnosisCode", input.DiagnosisCode);
        Add(cmd, "@DiagnosisName", input.DiagnosisName.Trim());
        Add(cmd, "@DiagnosisType", input.DiagnosisType ?? "PRIMARY");
        Add(cmd, "@DiagnosedAt", input.DiagnosedAt ?? DateTime.Today);
        Add(cmd, "@Notes", input.Notes);
        Add(cmd, "@UserID", GetUserId(ctx));
        var id = Convert.ToInt32(await cmd.ExecuteScalarAsync());
        return Results.Ok(new { success = true, message = "تم حفظ التشخيص", data = new { patientDiagnosisId = id } });
    }

    private static async Task<IResult> GetInventoryLookupsAsync(HttpContext ctx, Db db)
    {
        if (!ctx.User.HasPermission("INVENTORY.VIEW") && !ctx.User.HasPermission("PHARMACY.VIEW")) return PermissionExtensions.ForbiddenArabic();
        await using var conn = db.CreateConnection();
        await conn.OpenAsync();
        return Results.Ok(new
        {
            success = true,
            data = new
            {
                categories = await LookupAsync(conn, "SELECT ItemCategoryID, CategoryCode, CategoryNameAr FROM ref.InventoryItemCategories WHERE IsActive = 1 ORDER BY CategoryNameAr"),
                units = await LookupAsync(conn, "SELECT UnitID, UnitCode, UnitNameAr FROM ref.UnitsOfMeasure WHERE IsActive = 1 ORDER BY UnitID"),
                locations = await LookupAsync(conn, "SELECT InventoryLocationID, LocationCode, LocationNameAr FROM inventory.InventoryLocations WHERE IsActive = 1 ORDER BY LocationNameAr"),
                mainStoreLocations = await LookupAsync(conn, "SELECT InventoryLocationID, LocationCode, LocationNameAr FROM inventory.InventoryLocations WHERE IsActive = 1 AND IsMainStore = 1 ORDER BY LocationNameAr"),
                pharmacyLocations = await LookupAsync(conn, "SELECT InventoryLocationID, LocationCode, LocationNameAr FROM inventory.InventoryLocations WHERE IsActive = 1 AND IsPharmacy = 1 ORDER BY LocationNameAr"),
                storeLocations = await LookupAsync(conn, "SELECT InventoryLocationID, LocationCode, LocationNameAr FROM inventory.InventoryLocations WHERE IsActive = 1 AND IsPharmacy = 0 ORDER BY IsMainStore DESC, LocationNameAr"),
                suppliers = await LookupAsync(conn, "SELECT SupplierID, ISNULL(SupplierCode, N''), SupplierNameAr FROM inventory.Suppliers WHERE IsActive = 1 ORDER BY SupplierNameAr"),
                medications = await LookupAsync(conn, "SELECT MedicationID, ISNULL(MedicationCode, N''), MedicationNameAr FROM pharmacy.Medications WHERE IsActive = 1 ORDER BY MedicationNameAr"),
                patients = await LookupAsync(conn, "SELECT PatientID, MedicalRecordNo, FullNameAr FROM core.Patients WHERE PatientStatusID <> 2 ORDER BY FullNameAr")
            }
        });
    }

    private static async Task<IResult> GetSuppliersAsync(HttpContext ctx, Db db, string? search)
    {
        if (!ctx.User.HasPermission("INVENTORY.VIEW")) return PermissionExtensions.ForbiddenArabic();
        await using var conn = db.CreateConnection();
        await conn.OpenAsync();
        await using var cmd = conn.CreateCommand();
        cmd.CommandText = @"
SELECT TOP 200 SupplierID, SupplierCode, SupplierNameAr, PhoneNo, AddressText, LicenseNo, Email, TaxNo, IsActive
FROM inventory.Suppliers
WHERE (@Search IS NULL OR SupplierNameAr LIKE @Like OR PhoneNo LIKE @Like OR LicenseNo LIKE @Like)
ORDER BY SupplierNameAr;";
        Add(cmd, "@Search", string.IsNullOrWhiteSpace(search) ? null : search.Trim());
        Add(cmd, "@Like", $"%{search?.Trim()}%");
        return Results.Ok(new { success = true, data = await ReadRowsAsync(cmd) });
    }

    private static async Task<IResult> CreateSupplierAsync(HttpContext ctx, Db db, SupplierInput input)
    {
        if (!ctx.User.HasPermission("INVENTORY.MANAGE")) return PermissionExtensions.ForbiddenArabic();
        if (string.IsNullOrWhiteSpace(input.SupplierNameAr)) return Results.BadRequest(new { success = false, message = "اسم المورد مطلوب" });
        await using var conn = db.CreateConnection();
        await conn.OpenAsync();
        await using var cmd = conn.CreateCommand();
        cmd.CommandText = @"
INSERT INTO inventory.Suppliers (SupplierCode, SupplierNameAr, PhoneNo, AddressText, LicenseNo, Email, TaxNo, IsActive)
OUTPUT INSERTED.SupplierID
VALUES (@Code, @Name, @Phone, @Address, @LicenseNo, @Email, @Notes, 1);";
        Add(cmd, "@Code", await Numbering.NextAsync(conn, "SUPPLIER"));
        Add(cmd, "@Name", input.SupplierNameAr.Trim());
        Add(cmd, "@Phone", input.PhoneNo);
        Add(cmd, "@Address", input.AddressText);
        Add(cmd, "@LicenseNo", input.LicenseNo);
        Add(cmd, "@Email", input.Email);
        Add(cmd, "@Notes", input.Notes);
        var id = Convert.ToInt32(await cmd.ExecuteScalarAsync());
        return Results.Ok(new { success = true, message = "تم حفظ المورد", data = new { supplierId = id } });
    }

    private static async Task<IResult> UpdateSupplierAsync(HttpContext ctx, Db db, int id, SupplierInput input)
    {
        if (!ctx.User.HasPermission("INVENTORY.MANAGE")) return PermissionExtensions.ForbiddenArabic();
        if (string.IsNullOrWhiteSpace(input.SupplierNameAr)) return Results.BadRequest(new { success = false, message = "اسم المورد مطلوب" });
        await using var conn = db.CreateConnection();
        await conn.OpenAsync();
        await using var cmd = conn.CreateCommand();
        cmd.CommandText = @"
UPDATE inventory.Suppliers
SET SupplierNameAr = @Name,
    PhoneNo = @Phone,
    AddressText = @Address,
    LicenseNo = @LicenseNo,
    Email = @Email,
    TaxNo = @Notes
WHERE SupplierID = @ID;";
        Add(cmd, "@Name", input.SupplierNameAr.Trim());
        Add(cmd, "@Phone", input.PhoneNo);
        Add(cmd, "@Address", input.AddressText);
        Add(cmd, "@LicenseNo", input.LicenseNo);
        Add(cmd, "@Email", input.Email);
        Add(cmd, "@Notes", input.Notes);
        Add(cmd, "@ID", id);
        var affected = await cmd.ExecuteNonQueryAsync();
        if (affected == 0) return Results.NotFound(new { success = false, message = "المورد غير موجود" });

        await AuditWriter.WriteAsync(conn, ctx, "UPDATE_SUPPLIER", "inventory.Suppliers", id.ToString(), null, input.SupplierNameAr.Trim());
        return Results.Ok(new { success = true, message = "تم تعديل بيانات المورد بنجاح" });
    }

    private static async Task<IResult> DeleteSupplierAsync(HttpContext ctx, Db db, int id)
    {
        if (!ctx.User.HasPermission("INVENTORY.MANAGE")) return PermissionExtensions.ForbiddenArabic();
        await using var conn = db.CreateConnection();
        await conn.OpenAsync();

        await using var checkCmd = conn.CreateCommand();
        checkCmd.CommandText = @"
SELECT 
    (SELECT COUNT(*) FROM inventory.PurchaseReceipts WHERE SupplierID = @ID) +
    (SELECT COUNT(*) FROM inventory.StockMovements WHERE SupplierID = @ID) +
    (SELECT COUNT(*) FROM inventory.ReturnVouchers WHERE SupplierID = @ID);";
        Add(checkCmd, "@ID", id);
        var refCount = Convert.ToInt32(await checkCmd.ExecuteScalarAsync());

        await using var cmd = conn.CreateCommand();
        if (refCount > 0)
        {
            cmd.CommandText = "UPDATE inventory.Suppliers SET IsActive = 0 WHERE SupplierID = @ID;";
            Add(cmd, "@ID", id);
            await cmd.ExecuteNonQueryAsync();
            await AuditWriter.WriteAsync(conn, ctx, "DEACTIVATE_SUPPLIER", "inventory.Suppliers", id.ToString(), null, "Deactivated due to existing records");
            return Results.Ok(new { success = true, message = "تم تعطيل وأرشفة المورد بنجاح لوجود فواتير ومعاملات سابقة مرتبطة به" });
        }
        else
        {
            cmd.CommandText = "DELETE FROM inventory.Suppliers WHERE SupplierID = @ID;";
            Add(cmd, "@ID", id);
            var affected = await cmd.ExecuteNonQueryAsync();
            if (affected == 0) return Results.NotFound(new { success = false, message = "المورد غير موجود" });
            await AuditWriter.WriteAsync(conn, ctx, "DELETE_SUPPLIER", "inventory.Suppliers", id.ToString(), null, "Hard delete");
            return Results.Ok(new { success = true, message = "تم حذف المورد نهائياً بنجاح" });
        }
    }


    private static async Task<IResult> GetInventoryItemsAsync(HttpContext ctx, Db db, string? search, string? itemType, int? categoryId, int? locationId, string? batchNo, bool? lowStock, bool? expired, bool? expiringSoon, bool? usedInBags, bool? usedInSessions)
    {
        if (!ctx.User.HasPermission("INVENTORY.VIEW")) return PermissionExtensions.ForbiddenArabic();
        await using var conn = db.CreateConnection();
        await conn.OpenAsync();
        await using var cmd = conn.CreateCommand();
        cmd.CommandText = @"
SELECT TOP 300 i.InventoryItemID, i.ItemCode, i.ItemNameAr, i.ItemNameEn, i.ItemTypeCode, c.CategoryNameAr, u.UnitNameAr, i.Barcode,
       i.ManufacturerName, i.OriginCountry, i.MinStockQty, i.MaxStockQty, i.ReorderPointQty, i.LastPurchasePrice,
       ISNULL(SUM(sm.QuantityIn - sm.QuantityOut), 0) AS CurrentQty,
       CASE WHEN i.MinStockQty IS NOT NULL AND ISNULL(SUM(sm.QuantityIn - sm.QuantityOut), 0) <= i.MinStockQty THEN 1 ELSE 0 END AS IsLowStock,
       i.IsBatchTracked, i.IsExpiryTracked, i.IsActive
FROM inventory.InventoryItems i
LEFT JOIN ref.InventoryItemCategories c ON c.ItemCategoryID = i.ItemCategoryID
LEFT JOIN ref.UnitsOfMeasure u ON u.UnitID = i.UnitID
-- One item definition; the stores list shows store stock only (the pharmacy shows its own in the pharmacy section).
LEFT JOIN inventory.StockMovements sm ON sm.InventoryItemID = i.InventoryItemID
     AND sm.InventoryLocationID IN (SELECT InventoryLocationID FROM inventory.InventoryLocations WHERE IsPharmacy = 0)
LEFT JOIN inventory.InventoryBatches b ON b.InventoryBatchID = sm.InventoryBatchID
WHERE (@Search IS NULL OR i.ItemNameAr LIKE @Like OR i.ItemNameEn LIKE @Like OR i.ItemCode LIKE @Like OR i.Barcode LIKE @Like OR i.ManufacturerName LIKE @Like OR i.OriginCountry LIKE @Like)
  AND (@ItemType IS NULL OR i.ItemTypeCode = @ItemType)
  AND (@CategoryID IS NULL OR i.ItemCategoryID = @CategoryID)
  AND (@LocationID IS NULL OR sm.InventoryLocationID = @LocationID)
  AND (@BatchNo IS NULL OR b.BatchNo LIKE @BatchLike OR b.LotNo LIKE @BatchLike)
  AND (@UsedInBags IS NULL OR EXISTS (SELECT 1 FROM pharmacy.MonthlyMedicationBagItems mbi WHERE mbi.InventoryItemID = i.InventoryItemID))
  AND (@UsedInSessions IS NULL OR EXISTS (SELECT 1 FROM inventory.IssueVoucherItems ivi INNER JOIN inventory.IssueVouchers iv ON iv.IssueVoucherID = ivi.IssueVoucherID WHERE ivi.InventoryItemID = i.InventoryItemID AND iv.DialysisSessionID IS NOT NULL))
GROUP BY i.InventoryItemID, i.ItemCode, i.ItemNameAr, i.ItemNameEn, i.ItemTypeCode, c.CategoryNameAr, u.UnitNameAr, i.Barcode,
         i.ManufacturerName, i.OriginCountry, i.MinStockQty, i.MaxStockQty, i.ReorderPointQty, i.LastPurchasePrice, i.IsBatchTracked, i.IsExpiryTracked, i.IsActive
HAVING (@LowStock IS NULL OR CASE WHEN i.MinStockQty IS NOT NULL AND ISNULL(SUM(sm.QuantityIn - sm.QuantityOut), 0) <= i.MinStockQty THEN 1 ELSE 0 END = 1)
   AND (@Expired IS NULL OR MAX(CASE WHEN b.ExpiryDate IS NOT NULL AND b.ExpiryDate < CONVERT(date, GETDATE()) THEN 1 ELSE 0 END) = 1)
   AND (@ExpiringSoon IS NULL OR MAX(CASE WHEN b.ExpiryDate IS NOT NULL AND b.ExpiryDate >= CONVERT(date, GETDATE()) AND b.ExpiryDate <= DATEADD(day, 90, CONVERT(date, GETDATE())) THEN 1 ELSE 0 END) = 1)
ORDER BY IsLowStock DESC, i.ItemNameAr;";
        Add(cmd, "@Search", string.IsNullOrWhiteSpace(search) ? null : search.Trim());
        Add(cmd, "@Like", $"%{search?.Trim()}%");
        Add(cmd, "@ItemType", string.IsNullOrWhiteSpace(itemType) ? null : itemType.Trim());
        Add(cmd, "@CategoryID", categoryId);
        Add(cmd, "@LocationID", locationId);
        Add(cmd, "@BatchNo", string.IsNullOrWhiteSpace(batchNo) ? null : batchNo.Trim());
        Add(cmd, "@BatchLike", $"%{batchNo?.Trim()}%");
        Add(cmd, "@LowStock", lowStock == true ? 1 : null);
        Add(cmd, "@Expired", expired == true ? 1 : null);
        Add(cmd, "@ExpiringSoon", expiringSoon == true ? 1 : null);
        Add(cmd, "@UsedInBags", usedInBags == true ? 1 : null);
        Add(cmd, "@UsedInSessions", usedInSessions == true ? 1 : null);
        return Results.Ok(new { success = true, data = await ReadRowsAsync(cmd) });
    }

    private static async Task<IResult> GetInventoryDashboardAsync(HttpContext ctx, Db db)
    {
        if (!ctx.User.HasPermission("INVENTORY.VIEW")) return PermissionExtensions.ForbiddenArabic();
        await using var conn = db.CreateConnection();
        await conn.OpenAsync();
        return Results.Ok(new
        {
            success = true,
            data = new
            {
                kpis = await QueryRowsAsync(conn, @"
SELECT COUNT(DISTINCT InventoryItemID) AS ItemCount,
       SUM(StockValue) AS StockValue,
       SUM(CASE WHEN IsLowStock = 1 THEN 1 ELSE 0 END) AS LowStockItems,
       SUM(CASE WHEN IsExpired = 1 THEN 1 ELSE 0 END) AS ExpiredBatches,
       SUM(CASE WHEN IsExpiringSoon = 1 THEN 1 ELSE 0 END) AS ExpiringSoonBatches
FROM inventory.vw_CurrentStock", null),
                items = await QueryRowsAsync(conn, @"
SELECT TOP 200 InventoryItemID, ItemCode, ItemNameAr, ItemTypeCode, CategoryNameAr, UnitNameAr, LocationNameAr,
       CurrentQty, MinStockQty, ReorderPointQty, StockValue, IsLowStock, IsOutOfStock
FROM inventory.vw_CurrentStock
ORDER BY IsOutOfStock DESC, IsLowStock DESC, ItemNameAr", null),
                expiringBatches = await QueryRowsAsync(conn, @"
SELECT TOP 50 InventoryBatchID, ItemNameAr, BatchNo, LotNo, ExpiryDate, CurrentQty, LastUnitCost, StockValue, IsExpired
FROM inventory.vw_CurrentStock
WHERE ExpiryDate IS NOT NULL AND ExpiryDate <= DATEADD(day, 90, CONVERT(date, GETDATE())) AND CurrentQty > 0
ORDER BY ExpiryDate", null),
                recentMovements = await QueryRowsAsync(conn, @"
SELECT TOP 50 sm.StockMovementID, i.ItemNameAr, l.LocationNameAr, sm.MovementDate, sm.MovementType, sm.QuantityIn, sm.QuantityOut, sm.UnitCost, sm.Notes
FROM inventory.StockMovements sm
INNER JOIN inventory.InventoryItems i ON i.InventoryItemID = sm.InventoryItemID
LEFT JOIN inventory.InventoryLocations l ON l.InventoryLocationID = sm.InventoryLocationID
ORDER BY sm.MovementDate DESC", null)
            }
        });
    }

    private static async Task<IResult> CreateInventoryItemAsync(HttpContext ctx, Db db, InventoryItemInput input)
    {
        if (!ctx.User.HasPermission("INVENTORY.MANAGE")) return PermissionExtensions.ForbiddenArabic();
        if (string.IsNullOrWhiteSpace(input.ItemNameAr)) return Results.BadRequest(new { success = false, message = "اسم الصنف مطلوب" });

        await using var conn = db.CreateConnection();
        await conn.OpenAsync();
        await using var cmd = conn.CreateCommand();
        cmd.CommandText = @"
INSERT INTO inventory.InventoryItems
(ItemCode, ItemNameAr, ItemNameEn, ItemCategoryID, UnitID, Barcode, ManufacturerName, OriginCountry, ImagePath, ItemTypeCode, MedicationID, MinStockQty, MaxStockQty, ReorderPointQty, NotesText, IsBatchTracked, IsExpiryTracked, IsActive)
OUTPUT INSERTED.InventoryItemID
VALUES (@ItemCode, @ItemNameAr, @ItemNameEn, @ItemCategoryID, @UnitID, @Barcode, @ManufacturerName, @OriginCountry, @ImagePath, @ItemTypeCode, @MedicationID, @MinStockQty, @MaxStockQty, @ReorderPointQty, @NotesText, @IsBatchTracked, @IsExpiryTracked, 1);";
        Add(cmd, "@ItemCode", string.IsNullOrWhiteSpace(input.ItemCode) ? await Numbering.NextAsync(conn, "ITEM") : input.ItemCode);
        Add(cmd, "@ItemNameAr", input.ItemNameAr.Trim());
        Add(cmd, "@ItemNameEn", input.ItemNameEn);
        Add(cmd, "@ItemCategoryID", input.ItemCategoryId);
        Add(cmd, "@UnitID", input.UnitId);
        Add(cmd, "@Barcode", input.Barcode);
        Add(cmd, "@ManufacturerName", input.ManufacturerName);
        Add(cmd, "@OriginCountry", input.OriginCountry);
        Add(cmd, "@ImagePath", input.ImagePath);
        Add(cmd, "@ItemTypeCode", input.ItemTypeCode);
        Add(cmd, "@MedicationID", input.MedicationId);
        Add(cmd, "@MinStockQty", input.MinStockQty);
        Add(cmd, "@MaxStockQty", input.MaxStockQty);
        Add(cmd, "@ReorderPointQty", input.ReorderPointQty);
        Add(cmd, "@NotesText", input.NotesText);
        Add(cmd, "@IsBatchTracked", input.IsBatchTracked);
        Add(cmd, "@IsExpiryTracked", input.IsExpiryTracked);
        var id = Convert.ToInt32(await cmd.ExecuteScalarAsync());
        return Results.Ok(new { success = true, message = "تم حفظ صنف المخزون", data = new { inventoryItemId = id } });
    }

    private static async Task<IResult> GetInventoryItemDetailsAsync(HttpContext ctx, Db db, int id)
    {
        if (!ctx.User.HasPermission("INVENTORY.VIEW")) return PermissionExtensions.ForbiddenArabic();
        await using var conn = db.CreateConnection();
        await conn.OpenAsync();
        await using var cmd = conn.CreateCommand();
        cmd.CommandText = @"
SELECT TOP 1 i.*, c.CategoryNameAr, u.UnitNameAr
FROM inventory.InventoryItems i
LEFT JOIN ref.InventoryItemCategories c ON c.ItemCategoryID = i.ItemCategoryID
LEFT JOIN ref.UnitsOfMeasure u ON u.UnitID = i.UnitID
WHERE i.InventoryItemID = @ID;";
        Add(cmd, "@ID", id);
        var rows = await ReadRowsAsync(cmd);
        var row = rows.FirstOrDefault();
        if (row is null) return Results.NotFound(new { success = false, message = "الصنف غير موجود" });
        return Results.Ok(new { success = true, data = row });
    }

    private static async Task<IResult> UpdateInventoryItemAsync(HttpContext ctx, Db db, int id, InventoryItemInput input)
    {
        if (!ctx.User.HasPermission("INVENTORY.MANAGE")) return PermissionExtensions.ForbiddenArabic();
        if (string.IsNullOrWhiteSpace(input.ItemNameAr)) return Results.BadRequest(new { success = false, message = "اسم الصنف مطلوب" });

        await using var conn = db.CreateConnection();
        await conn.OpenAsync();
        await using var cmd = conn.CreateCommand();
        cmd.CommandText = @"
UPDATE inventory.InventoryItems
SET ItemCode = @ItemCode,
    ItemNameAr = @ItemNameAr,
    ItemNameEn = @ItemNameEn,
    ItemCategoryID = @ItemCategoryID,
    UnitID = @UnitID,
    Barcode = @Barcode,
    ManufacturerName = @ManufacturerName,
    OriginCountry = @OriginCountry,
    ImagePath = @ImagePath,
    ItemTypeCode = @ItemTypeCode,
    MedicationID = @MedicationID,
    MinStockQty = @MinStockQty,
    MaxStockQty = @MaxStockQty,
    ReorderPointQty = @ReorderPointQty,
    NotesText = @NotesText,
    IsBatchTracked = @IsBatchTracked,
    IsExpiryTracked = @IsExpiryTracked
WHERE InventoryItemID = @ID;";
        Add(cmd, "@ItemCode", input.ItemCode);
        Add(cmd, "@ItemNameAr", input.ItemNameAr.Trim());
        Add(cmd, "@ItemNameEn", input.ItemNameEn);
        Add(cmd, "@ItemCategoryID", input.ItemCategoryId);
        Add(cmd, "@UnitID", input.UnitId);
        Add(cmd, "@Barcode", input.Barcode);
        Add(cmd, "@ManufacturerName", input.ManufacturerName);
        Add(cmd, "@OriginCountry", input.OriginCountry);
        Add(cmd, "@ImagePath", input.ImagePath);
        Add(cmd, "@ItemTypeCode", input.ItemTypeCode);
        Add(cmd, "@MedicationID", input.MedicationId);
        Add(cmd, "@MinStockQty", input.MinStockQty);
        Add(cmd, "@MaxStockQty", input.MaxStockQty);
        Add(cmd, "@ReorderPointQty", input.ReorderPointQty);
        Add(cmd, "@NotesText", input.NotesText);
        Add(cmd, "@IsBatchTracked", input.IsBatchTracked);
        Add(cmd, "@IsExpiryTracked", input.IsExpiryTracked);
        Add(cmd, "@ID", id);
        var affected = await cmd.ExecuteNonQueryAsync();
        if (affected == 0) return Results.NotFound(new { success = false, message = "الصنف غير موجود" });

        await AuditWriter.WriteAsync(conn, ctx, "UPDATE_ITEM", "inventory.InventoryItems", id.ToString(), null, input.ItemNameAr.Trim());
        return Results.Ok(new { success = true, message = "تم تعديل بيانات الصنف بنجاح" });
    }

    private static async Task<IResult> DeleteInventoryItemAsync(HttpContext ctx, Db db, int id)
    {
        if (!ctx.User.HasPermission("INVENTORY.MANAGE")) return PermissionExtensions.ForbiddenArabic();
        await using var conn = db.CreateConnection();
        await conn.OpenAsync();

        await using var checkCmd = conn.CreateCommand();
        checkCmd.CommandText = @"
SELECT 
    (SELECT COUNT(*) FROM inventory.StockMovements WHERE InventoryItemID = @ID) +
    (SELECT COUNT(*) FROM inventory.PurchaseReceiptItems WHERE InventoryItemID = @ID) +
    (SELECT COUNT(*) FROM inventory.IssueVoucherItems WHERE InventoryItemID = @ID) +
    (SELECT COUNT(*) FROM inventory.ReturnVoucherItems WHERE InventoryItemID = @ID) +
    (SELECT COUNT(*) FROM inventory.TransferVoucherItems WHERE InventoryItemID = @ID) +
    (SELECT COUNT(*) FROM inventory.StockAdjustmentVoucherItems WHERE InventoryItemID = @ID) +
    (SELECT COUNT(*) FROM inventory.DisposalVoucherItems WHERE InventoryItemID = @ID);";
        Add(checkCmd, "@ID", id);
        var refCount = Convert.ToInt32(await checkCmd.ExecuteScalarAsync());

        await using var cmd = conn.CreateCommand();
        if (refCount > 0)
        {
            cmd.CommandText = "UPDATE inventory.InventoryItems SET IsActive = 0 WHERE InventoryItemID = @ID;";
            Add(cmd, "@ID", id);
            await cmd.ExecuteNonQueryAsync();
            await AuditWriter.WriteAsync(conn, ctx, "DEACTIVATE_ITEM", "inventory.InventoryItems", id.ToString(), null, "Deactivated due to existing transactions");
            return Results.Ok(new { success = true, message = "تم أرشفة وتعطيل الصنف بنجاح لوجود حركات مخزنية سابقة مرتبطة به" });
        }
        else
        {
            cmd.CommandText = "DELETE FROM inventory.InventoryItems WHERE InventoryItemID = @ID;";
            Add(cmd, "@ID", id);
            var affected = await cmd.ExecuteNonQueryAsync();
            if (affected == 0) return Results.NotFound(new { success = false, message = "الصنف غير موجود" });
            await AuditWriter.WriteAsync(conn, ctx, "DELETE_ITEM", "inventory.InventoryItems", id.ToString(), null, "Hard delete");
            return Results.Ok(new { success = true, message = "تم حذف الصنف نهائياً بنجاح" });
        }
    }

    private static async Task<IResult> GetInventoryAuditLogsAsync(HttpContext ctx, Db db)
    {
        if (!ctx.User.HasPermission("INVENTORY.VIEW")) return PermissionExtensions.ForbiddenArabic();
        await using var conn = db.CreateConnection();
        await conn.OpenAsync();
        await using var cmd = conn.CreateCommand();
        cmd.CommandText = @"
SELECT TOP 150 
    a.AuditLogID, a.ActionName, a.EntityName, a.EntityID, a.OldValue, a.NewValue, a.CreatedAt,
    ISNULL(u.DisplayName, u.LoginName) AS UserName
FROM audit.AuditLogs a
LEFT JOIN sec.Users u ON u.UserID = a.UserID
WHERE a.EntityName LIKE 'inventory.%'
ORDER BY a.CreatedAt DESC;";
        return Results.Ok(new { success = true, data = await ReadRowsAsync(cmd) });
    }


    private static async Task<IResult> GetPurchaseReceiptsAsync(HttpContext ctx, Db db)
    {
        if (!ctx.User.HasPermission("INVENTORY.RECEIPTS") && !ctx.User.HasPermission("INVENTORY.VIEW")) return PermissionExtensions.ForbiddenArabic();
        await using var conn = db.CreateConnection();
        await conn.OpenAsync();
        return Results.Ok(new { success = true, data = await QueryRowsAsync(conn, @"
SELECT TOP 150 r.PurchaseReceiptID, r.ReceiptNo, r.ReceiptStatus, s.SupplierNameAr, l.LocationNameAr, r.ReceiptDate, r.InvoiceNo, r.TotalCost, u.DisplayName AS ReceivedBy, r.ApprovedAt, r.CancelledAt
FROM inventory.PurchaseReceipts r
LEFT JOIN inventory.Suppliers s ON s.SupplierID = r.SupplierID
INNER JOIN inventory.InventoryLocations l ON l.InventoryLocationID = r.InventoryLocationID
LEFT JOIN sec.Users u ON u.UserID = r.ReceivedByUserID
ORDER BY r.ReceiptDate DESC", null) });
    }

    private static async Task<IResult> GetPurchaseReceiptDetailsAsync(HttpContext ctx, Db db, long id)
    {
        if (!ctx.User.HasPermission("INVENTORY.RECEIPTS") && !ctx.User.HasPermission("INVENTORY.VIEW")) return PermissionExtensions.ForbiddenArabic();
        await using var conn = db.CreateConnection();
        await conn.OpenAsync();
        var head = (await QueryRowsByIdAsync(conn, @"
SELECT TOP 1 r.PurchaseReceiptID, r.ReceiptNo, r.ReceiptStatus, s.SupplierNameAr, s.PhoneNo AS SupplierPhone,
       l.LocationNameAr, r.ReceiptDate, r.InvoiceNo, r.TotalCost, r.Notes, u.DisplayName AS ReceivedBy,
       appr.DisplayName AS ApprovedBy, r.ApprovedAt, r.CancelledAt, r.CancelReason
FROM inventory.PurchaseReceipts r
LEFT JOIN inventory.Suppliers s ON s.SupplierID = r.SupplierID
INNER JOIN inventory.InventoryLocations l ON l.InventoryLocationID = r.InventoryLocationID
LEFT JOIN sec.Users u ON u.UserID = r.ReceivedByUserID
LEFT JOIN sec.Users appr ON appr.UserID = r.ApprovedByUserID
WHERE r.PurchaseReceiptID = @ID", id)).FirstOrDefault();

        if (head is null) return Results.NotFound(new { success = false, message = "فاتورة التوريد غير موجودة" });

        var items = await QueryRowsByIdAsync(conn, @"
SELECT i.PurchaseReceiptItemID, i.InventoryItemID, itm.ItemCode, itm.ItemNameAr, itm.ItemNameEn,
       u.UnitNameAr, i.Quantity, i.UnitCost, (i.Quantity * ISNULL(i.UnitCost, 0)) AS LineTotal,
       i.BatchNo, i.LotNo, i.ManufacturingDate, i.ExpiryDate, i.Notes
FROM inventory.PurchaseReceiptItems i
INNER JOIN inventory.InventoryItems itm ON itm.InventoryItemID = i.InventoryItemID
LEFT JOIN ref.UnitsOfMeasure u ON u.UnitID = itm.UnitID
WHERE i.PurchaseReceiptID = @ID
ORDER BY i.PurchaseReceiptItemID ASC", id);

        return Results.Ok(new { success = true, data = new { header = head, items } });
    }

    /// <summary>
    /// Every rule a supplier receipt must meet, checked on save and again on approval. All problems are
    /// reported together, each with its line number, instead of dropping bad lines silently.
    /// </summary>
    private static async Task<PurchaseReceiptInput?> LoadReceiptAsInputAsync(SqlConnection conn, SqlTransaction tx, long id)
    {
        await using var cmd = conn.CreateCommand();
        cmd.Transaction = tx;
        cmd.CommandText = @"
SELECT r.SupplierID, r.InventoryLocationID, r.ReceiptDate, r.InvoiceNo, r.Notes,
       i.InventoryItemID, i.Quantity, i.UnitCost, i.BatchNo, i.LotNo, i.ManufacturingDate, i.ExpiryDate, i.Notes AS LineNotes
FROM inventory.PurchaseReceipts r
LEFT JOIN inventory.PurchaseReceiptItems i ON i.PurchaseReceiptID = r.PurchaseReceiptID
WHERE r.PurchaseReceiptID = @ID
ORDER BY i.PurchaseReceiptItemID;";
        Add(cmd, "@ID", id);
        var rows = await ReadRowsAsync(cmd);
        if (rows.Count == 0) return null;
        var h = rows.First();
        var items = rows.Where(r => r["inventoryItemID"] is not null).Select(r => new PurchaseReceiptItemInput(
            Convert.ToInt32(r["inventoryItemID"]), Convert.ToDecimal(r["quantity"]),
            r["unitCost"] is null ? null : Convert.ToDecimal(r["unitCost"]),
            r["batchNo"] as string, r["lotNo"] as string,
            r["manufacturingDate"] as DateTime?, r["expiryDate"] as DateTime?, r["lineNotes"] as string)).ToList();
        return new PurchaseReceiptInput(
            h["supplierID"] is null ? null : Convert.ToInt32(h["supplierID"]),
            Convert.ToInt32(h["inventoryLocationID"]), h["receiptDate"] as DateTime?, h["invoiceNo"] as string, h["notes"] as string, items);
    }

    private static async Task<string?> ValidateReceiptAsync(SqlConnection conn, SqlTransaction tx, PurchaseReceiptInput input, long? receiptId)
    {
        var errors = new List<string>();
        if (input.SupplierId is not > 0) errors.Add("اختر المورد.");
        else if (await ScalarAsync<int>(conn, tx, "SELECT COUNT(*) FROM inventory.Suppliers WHERE SupplierID=@ID AND IsActive=1", input.SupplierId) == 0)
            errors.Add("المورد المختار غير موجود أو موقوف.");
        if (input.InventoryLocationId <= 0) errors.Add("اختر المخزن المستلم.");
        else if (await ScalarAsync<int>(conn, tx, "SELECT COUNT(*) FROM inventory.InventoryLocations WHERE InventoryLocationID=@ID AND IsActive=1", input.InventoryLocationId) == 0)
            errors.Add("المخزن المختار غير موجود أو موقوف.");
        else if (await ScalarAsync<int>(conn, tx, "SELECT COUNT(*) FROM inventory.InventoryLocations WHERE InventoryLocationID=@ID AND IsMainStore=1", input.InventoryLocationId) == 0)
            errors.Add("التوريد من الموردين يدخل المخزن الرئيسي فقط. الصيدلية والأقسام تحمل منه بسند تحويل.");
        var invoiceNo = input.InvoiceNo?.Trim();
        if (string.IsNullOrWhiteSpace(invoiceNo)) errors.Add("رقم فاتورة المورد مطلوب.");
        else if (input.SupplierId is > 0)
        {
            await using var dup = conn.CreateCommand();
            dup.Transaction = tx;
            dup.CommandText = @"
SELECT TOP 1 ReceiptNo FROM inventory.PurchaseReceipts
WHERE SupplierID=@SupplierID AND LTRIM(RTRIM(InvoiceNo))=@InvoiceNo AND ReceiptStatus<>N'CANCELLED' AND (@ID IS NULL OR PurchaseReceiptID<>@ID);";
            Add(dup, "@SupplierID", input.SupplierId);
            Add(dup, "@InvoiceNo", invoiceNo);
            Add(dup, "@ID", receiptId);
            if (await dup.ExecuteScalarAsync() is string other)
                errors.Add($"فاتورة المورد رقم {invoiceNo} مسجلة مسبقًا في التوريد {other}.");
        }

        var lines = input.Items?.ToList() ?? [];
        if (lines.Count == 0) errors.Add("أضف صنفًا واحدًا على الأقل.");
        var today = DateTime.Today;
        for (var i = 0; i < lines.Count; i++)
        {
            var l = lines[i];
            var n = i + 1;
            if (l.InventoryItemId <= 0) { errors.Add($"السطر {n}: اختر الصنف."); continue; }
            await using var item = conn.CreateCommand();
            item.Transaction = tx;
            item.CommandText = "SELECT ItemNameAr, IsBatchTracked, IsExpiryTracked, IsActive FROM inventory.InventoryItems WHERE InventoryItemID=@ID;";
            Add(item, "@ID", l.InventoryItemId);
            string name; bool batchTracked, expiryTracked, active;
            await using (var r = await item.ExecuteReaderAsync())
            {
                if (!await r.ReadAsync()) { errors.Add($"السطر {n}: الصنف غير موجود."); continue; }
                name = r.GetString(0); batchTracked = r.GetBoolean(1); expiryTracked = r.GetBoolean(2); active = r.GetBoolean(3);
            }
            var label = $"السطر {n} ({name})";
            if (!active) errors.Add($"{label}: الصنف موقوف.");
            if (l.Quantity <= 0) errors.Add($"{label}: الكمية يجب أن تكون أكبر من صفر.");
            if (l.UnitCost is not > 0) errors.Add($"{label}: سعر الوحدة مطلوب.");
            if (batchTracked && string.IsNullOrWhiteSpace(l.BatchNo)) errors.Add($"{label}: رقم التشغيلة مطلوب.");
            if (expiryTracked && l.ExpiryDate is null) errors.Add($"{label}: تاريخ الصلاحية مطلوب.");
            if (l.ExpiryDate is { } exp && exp.Date <= today) errors.Add($"{label}: الصنف منتهي الصلاحية ({exp:yyyy-MM-dd}) ولا يجوز توريده.");
            if (l.ManufacturingDate is { } mfg && mfg.Date > today) errors.Add($"{label}: تاريخ الإنتاج في المستقبل.");
            if (l.ManufacturingDate is { } m2 && l.ExpiryDate is { } e2 && m2.Date >= e2.Date) errors.Add($"{label}: تاريخ الإنتاج بعد تاريخ الصلاحية.");
            if (!string.IsNullOrWhiteSpace(l.BatchNo) && l.ExpiryDate is { } e3)
            {
                // The same batch number of the same item cannot carry two expiry dates.
                await using var b = conn.CreateCommand();
                b.Transaction = tx;
                b.CommandText = "SELECT TOP 1 ExpiryDate FROM inventory.InventoryBatches WHERE InventoryItemID=@ItemID AND BatchNo=@BatchNo AND ISNULL(LotNo,N'')=ISNULL(@LotNo,N'') AND ExpiryDate IS NOT NULL;";
                Add(b, "@ItemID", l.InventoryItemId);
                Add(b, "@BatchNo", l.BatchNo.Trim());
                Add(b, "@LotNo", l.LotNo);
                if (await b.ExecuteScalarAsync() is DateTime known && known.Date != e3.Date)
                    errors.Add($"{label}: التشغيلة {l.BatchNo} مسجلة سابقًا بتاريخ صلاحية {known:yyyy-MM-dd}.");
            }
        }
        var duplicateLines = lines.Where(l => l.InventoryItemId > 0)
            .GroupBy(l => (l.InventoryItemId, Batch: (l.BatchNo ?? "").Trim(), Lot: (l.LotNo ?? "").Trim()))
            .Where(g => g.Count() > 1).ToList();
        if (duplicateLines.Count > 0) errors.Add("يوجد صنف مكرر بنفس التشغيلة في أكثر من سطر؛ اجمع الكمية في سطر واحد.");
        return errors.Count == 0 ? null : string.Join("\n", errors);
    }

    private static async Task<IResult> CreatePurchaseReceiptAsync(HttpContext ctx, Db db, PurchaseReceiptInput input)
    {
        if (!ctx.User.HasPermission("INVENTORY.RECEIPTS")) return PermissionExtensions.ForbiddenArabic();
        await using var conn = db.CreateConnection();
        await conn.OpenAsync();
        await using var tx = await conn.BeginTransactionAsync();
        try
        {
            if (await ValidateReceiptAsync(conn, (SqlTransaction)tx, input, null) is { } invalid)
                return Results.BadRequest(new { success = false, message = invalid });
            var receiptNo = await Numbering.NextAsync(conn, "RECEIPT", (SqlTransaction)tx);
            decimal total = input.Items.Sum(x => x.Quantity * (x.UnitCost ?? 0));
            await using var head = conn.CreateCommand();
            head.Transaction = (SqlTransaction)tx;
            head.CommandText = @"
INSERT INTO inventory.PurchaseReceipts (ReceiptNo, SupplierID, InventoryLocationID, ReceiptDate, InvoiceNo, TotalCost, ReceivedByUserID, Notes, ReceiptStatus)
OUTPUT INSERTED.PurchaseReceiptID
VALUES (@ReceiptNo, @SupplierID, @LocationID, @ReceiptDate, @InvoiceNo, @TotalCost, @UserID, @Notes, N'DRAFT');";
            Add(head, "@ReceiptNo", receiptNo);
            Add(head, "@SupplierID", input.SupplierId);
            Add(head, "@LocationID", input.InventoryLocationId);
            Add(head, "@ReceiptDate", input.ReceiptDate ?? DateTime.Now);
            Add(head, "@InvoiceNo", input.InvoiceNo?.Trim());
            Add(head, "@TotalCost", total);
            Add(head, "@UserID", GetUserId(ctx));
            Add(head, "@Notes", input.Notes);
            var receiptId = Convert.ToInt64(await head.ExecuteScalarAsync());

            foreach (var item in input.Items)
            {
                await using var line = conn.CreateCommand();
                line.Transaction = (SqlTransaction)tx;
                line.CommandText = @"
INSERT INTO inventory.PurchaseReceiptItems (PurchaseReceiptID, InventoryItemID, InventoryBatchID, Quantity, UnitCost, ExpiryDate, BatchNo, LotNo, ManufacturingDate, Notes)
VALUES (@ReceiptID, @ItemID, NULL, @Qty, @Cost, @Expiry, @BatchNo, @LotNo, @ManufacturingDate, @Notes);";
                Add(line, "@ReceiptID", receiptId);
                Add(line, "@ItemID", item.InventoryItemId);
                Add(line, "@Qty", item.Quantity);
                Add(line, "@Cost", item.UnitCost);
                Add(line, "@Expiry", item.ExpiryDate);
                Add(line, "@BatchNo", item.BatchNo);
                Add(line, "@LotNo", item.LotNo);
                Add(line, "@ManufacturingDate", item.ManufacturingDate);
                Add(line, "@Notes", item.Notes);
                await line.ExecuteNonQueryAsync();
            }

            await AuditWriter.WriteAsync(conn, ctx, "CREATE_RECEIPT_DRAFT", "inventory.PurchaseReceipts", receiptId.ToString(), null, receiptNo, (SqlTransaction)tx);
            await tx.CommitAsync();
            return Results.Ok(new { success = true, message = "تم حفظ فاتورة التوريد كمسودة ولم يتم تحديث الرصيد قبل الاعتماد", data = new { purchaseReceiptId = receiptId, receiptNo } });
        }
        catch
        {
            await tx.RollbackAsync();
            throw;
        }
    }

    private static async Task<IResult> ApprovePurchaseReceiptAsync(HttpContext ctx, Db db, long id, ApprovalInput input)
    {
        if (!ctx.User.HasPermission("INVENTORY.RECEIPT.APPROVE") && !ctx.User.HasPermission("INVENTORY.RECEIPTS")) return PermissionExtensions.ForbiddenArabic();
        await using var conn = db.CreateConnection();
        await conn.OpenAsync();
        await using var tx = await conn.BeginTransactionAsync();
        try
        {
            var status = await StockLedger.LockStatusAsync(conn, (SqlTransaction)tx, "inventory.PurchaseReceipts", "ReceiptStatus", "PurchaseReceiptID", id);
            if (status is null) return Results.NotFound(new { success = false, message = "فاتورة التوريد غير موجودة" });
            if (status == "APPROVED") return Results.BadRequest(new { success = false, message = "الفاتورة معتمدة مسبقًا" });
            if (status == "CANCELLED") return Results.BadRequest(new { success = false, message = "لا يمكن اعتماد فاتورة ملغاة" });
            // Same rules as on save, checked again now: older drafts, an item stopped or a batch expired since.
            if (await LoadReceiptAsInputAsync(conn, (SqlTransaction)tx, id) is { } stored
                && await ValidateReceiptAsync(conn, (SqlTransaction)tx, stored, id) is { } invalid)
                return Results.BadRequest(new { success = false, message = "لا يمكن اعتماد الفاتورة قبل تصحيحها: " + Environment.NewLine + invalid });

            await using var lines = conn.CreateCommand();
            lines.Transaction = (SqlTransaction)tx;
            lines.CommandText = @"
SELECT r.SupplierID, r.InventoryLocationID, r.Notes, i.PurchaseReceiptItemID, i.InventoryItemID, i.Quantity, i.UnitCost, i.BatchNo, i.LotNo, i.ManufacturingDate, i.ExpiryDate, i.Notes AS LineNotes
FROM inventory.PurchaseReceipts r
INNER JOIN inventory.PurchaseReceiptItems i ON i.PurchaseReceiptID = r.PurchaseReceiptID
WHERE r.PurchaseReceiptID = @ID;";
            Add(lines, "@ID", id);
            var rows = await ReadRowsAsync(lines);
            foreach (var row in rows)
            {
                var itemId = Convert.ToInt32(row["inventoryItemID"]);
                var qty = Convert.ToDecimal(row["quantity"]);
                var cost = row["unitCost"] is null ? (decimal?)null : Convert.ToDecimal(row["unitCost"]);
                var supplierId = row["supplierID"] is null ? (int?)null : Convert.ToInt32(row["supplierID"]);
                var locationId = Convert.ToInt32(row["inventoryLocationID"]);
                var lineId = Convert.ToInt64(row["purchaseReceiptItemID"]);
                var batchId = await EnsureBatchAsync(conn, (SqlTransaction)tx, new StockMovementInput(itemId, null, locationId, "IN", qty, cost, "RECEIPT", Convert.ToString(row["lineNotes"] ?? row["notes"]), supplierId, Convert.ToString(row["batchNo"]), Convert.ToString(row["lotNo"]), row["manufacturingDate"] as DateTime?, row["expiryDate"] as DateTime?));

                await using var mov = conn.CreateCommand();
                mov.Transaction = (SqlTransaction)tx;
                mov.CommandText = @"
INSERT INTO inventory.StockMovements
(InventoryItemID, InventoryBatchID, InventoryLocationID, MovementDate, MovementType, QuantityIn, QuantityOut, UnitCost, ReferenceType, ReferenceID, Notes, CreatedByUserID, SupplierID, PurchaseReceiptID, PurchaseReceiptItemID)
OUTPUT INSERTED.StockMovementID
VALUES (@ItemID, @BatchID, @LocationID, SYSDATETIME(), N'RECEIPT', @Qty, 0, @Cost, N'PURCHASE_RECEIPT', @ReceiptID, @Notes, @UserID, @SupplierID, @ReceiptID, @LineID);";
                Add(mov, "@ItemID", itemId);
                Add(mov, "@BatchID", batchId);
                Add(mov, "@LocationID", locationId);
                Add(mov, "@Qty", qty);
                Add(mov, "@Cost", cost);
                Add(mov, "@ReceiptID", id);
                Add(mov, "@LineID", lineId);
                Add(mov, "@Notes", row["lineNotes"] ?? row["notes"]);
                Add(mov, "@UserID", GetUserId(ctx));
                Add(mov, "@SupplierID", supplierId);
                var movementId = Convert.ToInt64(await mov.ExecuteScalarAsync());

                await using var updateLine = conn.CreateCommand();
                updateLine.Transaction = (SqlTransaction)tx;
                updateLine.CommandText = "UPDATE inventory.PurchaseReceiptItems SET InventoryBatchID=@BatchID, StockMovementID=@MovementID WHERE PurchaseReceiptItemID=@LineID;";
                Add(updateLine, "@BatchID", batchId);
                Add(updateLine, "@MovementID", movementId);
                Add(updateLine, "@LineID", lineId);
                await updateLine.ExecuteNonQueryAsync();
            }

            await using var update = conn.CreateCommand();
            update.Transaction = (SqlTransaction)tx;
            update.CommandText = "UPDATE inventory.PurchaseReceipts SET ReceiptStatus=N'APPROVED', ApprovedAt=SYSDATETIME(), ApprovedByUserID=@UserID, ApprovalNotes=@Notes WHERE PurchaseReceiptID=@ID;";
            Add(update, "@UserID", GetUserId(ctx));
            Add(update, "@Notes", input.Notes);
            Add(update, "@ID", id);
            await update.ExecuteNonQueryAsync();
            await AuditWriter.WriteAsync(conn, ctx, "APPROVE_RECEIPT", "inventory.PurchaseReceipts", id.ToString(), status, "APPROVED", (SqlTransaction)tx);
            await tx.CommitAsync();
            return Results.Ok(new { success = true, message = "تم اعتماد فاتورة التوريد وتحديث الرصيد" });
        }
        catch
        {
            await tx.RollbackAsync();
            throw;
        }
    }

    private static async Task<IResult> CancelPurchaseReceiptAsync(HttpContext ctx, Db db, long id, CancelInput input)
    {
        if (!ctx.User.HasPermission("INVENTORY.RECEIPT.CANCEL") && !ctx.User.HasPermission("INVENTORY.RECEIPTS")) return PermissionExtensions.ForbiddenArabic();
        await using var conn = db.CreateConnection();
        await conn.OpenAsync();
        await using var cmd = conn.CreateCommand();
        cmd.CommandText = @"
UPDATE inventory.PurchaseReceipts
SET ReceiptStatus=N'CANCELLED', CancelledAt=SYSDATETIME(), CancelledByUserID=@UserID, CancelReason=@Reason
WHERE PurchaseReceiptID=@ID AND ReceiptStatus=N'DRAFT';";
        Add(cmd, "@UserID", GetUserId(ctx));
        Add(cmd, "@Reason", input.Reason);
        Add(cmd, "@ID", id);
        var affected = await cmd.ExecuteNonQueryAsync();
        return affected == 0
            ? Results.BadRequest(new { success = false, message = "لا يمكن إلغاء الفاتورة إلا إذا كانت مسودة" })
            : Results.Ok(new { success = true, message = "تم إلغاء فاتورة التوريد" });
    }

    private static async Task<IResult> UpdatePurchaseReceiptAsync(HttpContext ctx, Db db, long id, PurchaseReceiptInput input)
    {
        if (!ctx.User.HasPermission("INVENTORY.RECEIPTS")) return PermissionExtensions.ForbiddenArabic();
        await using var conn = db.CreateConnection();
        await conn.OpenAsync();
        await using var tx = await conn.BeginTransactionAsync();
        try
        {
            var status = await StockLedger.LockStatusAsync(conn, (SqlTransaction)tx, "inventory.PurchaseReceipts", "ReceiptStatus", "PurchaseReceiptID", id);
            if (status is null) return Results.NotFound(new { success = false, message = "فاتورة التوريد غير موجودة" });
            if (status != "DRAFT") return Results.BadRequest(new { success = false, message = "لا يمكن تعديل الفاتورة إلا إذا كانت مسودة" });
            if (await ValidateReceiptAsync(conn, (SqlTransaction)tx, input, id) is { } invalid)
                return Results.BadRequest(new { success = false, message = invalid });

            decimal total = input.Items.Sum(x => x.Quantity * (x.UnitCost ?? 0));
            await using var head = conn.CreateCommand();
            head.Transaction = (SqlTransaction)tx;
            head.CommandText = @"
UPDATE inventory.PurchaseReceipts
SET SupplierID = @SupplierID,
    InventoryLocationID = @LocationID,
    ReceiptDate = @ReceiptDate,
    InvoiceNo = @InvoiceNo,
    TotalCost = @TotalCost,
    Notes = @Notes
WHERE PurchaseReceiptID = @ID AND ReceiptStatus = N'DRAFT';";
            Add(head, "@SupplierID", input.SupplierId);
            Add(head, "@LocationID", input.InventoryLocationId);
            Add(head, "@ReceiptDate", input.ReceiptDate ?? DateTime.Now);
            Add(head, "@InvoiceNo", input.InvoiceNo?.Trim());
            Add(head, "@TotalCost", total);
            Add(head, "@Notes", input.Notes);
            Add(head, "@ID", id);
            await head.ExecuteNonQueryAsync();

            await using var del = conn.CreateCommand();
            del.Transaction = (SqlTransaction)tx;
            del.CommandText = "DELETE FROM inventory.PurchaseReceiptItems WHERE PurchaseReceiptID = @ID;";
            Add(del, "@ID", id);
            await del.ExecuteNonQueryAsync();

            foreach (var item in input.Items)
            {
                await using var line = conn.CreateCommand();
                line.Transaction = (SqlTransaction)tx;
                line.CommandText = @"
INSERT INTO inventory.PurchaseReceiptItems (PurchaseReceiptID, InventoryItemID, InventoryBatchID, Quantity, UnitCost, ExpiryDate, BatchNo, LotNo, ManufacturingDate, Notes)
VALUES (@ReceiptID, @ItemID, NULL, @Qty, @Cost, @Expiry, @BatchNo, @LotNo, @ManufacturingDate, @Notes);";
                Add(line, "@ReceiptID", id);
                Add(line, "@ItemID", item.InventoryItemId);
                Add(line, "@Qty", item.Quantity);
                Add(line, "@Cost", item.UnitCost);
                Add(line, "@Expiry", item.ExpiryDate);
                Add(line, "@BatchNo", item.BatchNo);
                Add(line, "@LotNo", item.LotNo);
                Add(line, "@ManufacturingDate", item.ManufacturingDate);
                Add(line, "@Notes", item.Notes);
                await line.ExecuteNonQueryAsync();
            }

            await AuditWriter.WriteAsync(conn, ctx, "UPDATE_RECEIPT_DRAFT", "inventory.PurchaseReceipts", id.ToString(), null, "Update Receipt #" + id, (SqlTransaction)tx);
            await tx.CommitAsync();
            return Results.Ok(new { success = true, message = "تم تعديل فاتورة التوريد بنجاح" });
        }
        catch
        {
            await tx.RollbackAsync();
            throw;
        }
    }

    private static async Task<IResult> DeletePurchaseReceiptAsync(HttpContext ctx, Db db, long id)
    {
        if (!ctx.User.HasPermission("INVENTORY.RECEIPTS")) return PermissionExtensions.ForbiddenArabic();
        await using var conn = db.CreateConnection();
        await conn.OpenAsync();
        await using var tx = await conn.BeginTransactionAsync();
        try
        {
            var status = await StockLedger.LockStatusAsync(conn, (SqlTransaction)tx, "inventory.PurchaseReceipts", "ReceiptStatus", "PurchaseReceiptID", id);
            if (status is null) return Results.NotFound(new { success = false, message = "فاتورة التوريد غير موجودة" });
            if (status != "DRAFT") return Results.BadRequest(new { success = false, message = "لا يمكن حذف الفاتورة لأنها معتمدة أو ملغاة، الحذف متاح للمسودات فقط" });

            await using var delItems = conn.CreateCommand();
            delItems.Transaction = (SqlTransaction)tx;
            delItems.CommandText = "DELETE FROM inventory.PurchaseReceiptItems WHERE PurchaseReceiptID = @ID;";
            Add(delItems, "@ID", id);
            await delItems.ExecuteNonQueryAsync();

            await using var delHead = conn.CreateCommand();
            delHead.Transaction = (SqlTransaction)tx;
            delHead.CommandText = "DELETE FROM inventory.PurchaseReceipts WHERE PurchaseReceiptID = @ID AND ReceiptStatus = N'DRAFT';";
            Add(delHead, "@ID", id);
            await delHead.ExecuteNonQueryAsync();

            await AuditWriter.WriteAsync(conn, ctx, "DELETE_RECEIPT_DRAFT", "inventory.PurchaseReceipts", id.ToString(), null, "Delete Receipt #" + id, (SqlTransaction)tx);
            await tx.CommitAsync();
            return Results.Ok(new { success = true, message = "تم حذف فاتورة التوريد بنجاح" });
        }
        catch
        {
            await tx.RollbackAsync();
            throw;
        }
    }

    private static async Task<IResult> GetIssueVouchersAsync(HttpContext ctx, Db db)
    {
        if (!ctx.User.HasPermission("INVENTORY.ISSUES") && !ctx.User.HasPermission("INVENTORY.VIEW")) return PermissionExtensions.ForbiddenArabic();
        await using var conn = db.CreateConnection();
        await conn.OpenAsync();
        return Results.Ok(new { success = true, data = await QueryRowsAsync(conn, @"
SELECT TOP 150 v.IssueVoucherID, v.IssueVoucherNo, p.FullNameAr AS PatientName, p.MedicalRecordNo,
       ds.SessionNo, doc.FullNameAr AS DoctorName, tg.GroupNameAr, l.LocationNameAr, v.IssueDate,
       v.IssueTypeCode, v.IssueStatus, v.ApprovedAt, v.CancelledAt, SUM(i.Quantity * ISNULL(i.UnitCost,0)) AS TotalCost
FROM inventory.IssueVouchers v
LEFT JOIN inventory.IssueVoucherItems i ON i.IssueVoucherID = v.IssueVoucherID
LEFT JOIN core.Patients p ON p.PatientID = v.PatientID
LEFT JOIN dialysis.DialysisSessions ds ON ds.DialysisSessionID = v.DialysisSessionID
LEFT JOIN core.Staff doc ON doc.StaffID = v.DoctorStaffID
LEFT JOIN dialysis.TreatmentGroups tg ON tg.TreatmentGroupID = v.TreatmentGroupID
LEFT JOIN inventory.InventoryLocations l ON l.InventoryLocationID = v.InventoryLocationID
GROUP BY v.IssueVoucherID, v.IssueVoucherNo, p.FullNameAr, p.MedicalRecordNo, ds.SessionNo, doc.FullNameAr, tg.GroupNameAr, l.LocationNameAr, v.IssueDate, v.IssueTypeCode, v.IssueStatus, v.ApprovedAt, v.CancelledAt
ORDER BY v.IssueDate DESC", null) });
    }

    private static async Task<IResult> GetIssueVoucherDetailsAsync(HttpContext ctx, Db db, long id)
    {
        if (!ctx.User.HasPermission("INVENTORY.ISSUES") && !ctx.User.HasPermission("INVENTORY.VIEW")) return PermissionExtensions.ForbiddenArabic();
        await using var conn = db.CreateConnection();
        await conn.OpenAsync();
        var head = (await QueryRowsByIdAsync(conn, @"
SELECT TOP 1 v.IssueVoucherID, v.IssueVoucherNo, v.IssueTypeCode, v.IssueStatus,
       p.FullNameAr AS PatientName, p.MedicalRecordNo, p.NationalNo,
       ds.SessionNo, ds.SessionDate, doc.FullNameAr AS DoctorName, tg.GroupNameAr,
       l.LocationNameAr, v.IssueDate, v.Notes, u.DisplayName AS IssuedBy,
       appr.DisplayName AS ApprovedBy, v.ApprovedAt, v.CancelledAt, v.CancelReason
FROM inventory.IssueVouchers v
LEFT JOIN core.Patients p ON p.PatientID = v.PatientID
LEFT JOIN dialysis.DialysisSessions ds ON ds.DialysisSessionID = v.DialysisSessionID
LEFT JOIN core.Staff doc ON doc.StaffID = v.DoctorStaffID
LEFT JOIN dialysis.TreatmentGroups tg ON tg.TreatmentGroupID = v.TreatmentGroupID
INNER JOIN inventory.InventoryLocations l ON l.InventoryLocationID = v.InventoryLocationID
LEFT JOIN sec.Users u ON u.UserID = v.IssuedByUserID
LEFT JOIN sec.Users appr ON appr.UserID = v.ApprovedByUserID
WHERE v.IssueVoucherID = @ID", id)).FirstOrDefault();

        if (head is null) return Results.NotFound(new { success = false, message = "إذن الصرف غير موجود" });

        var items = await QueryRowsByIdAsync(conn, @"
SELECT i.IssueVoucherItemID, i.InventoryItemID, itm.ItemCode, itm.ItemNameAr,
       u.UnitNameAr, i.Quantity, i.DoseText, i.UnitCost, (i.Quantity * ISNULL(i.UnitCost, 0)) AS LineTotal,
       i.BatchNoSnapshot AS BatchNo, i.LotNoSnapshot AS LotNo, i.ExpiryDateSnapshot AS ExpiryDate, i.Notes
FROM inventory.IssueVoucherItems i
INNER JOIN inventory.InventoryItems itm ON itm.InventoryItemID = i.InventoryItemID
LEFT JOIN ref.UnitsOfMeasure u ON u.UnitID = itm.UnitID
WHERE i.IssueVoucherID = @ID
ORDER BY i.IssueVoucherItemID ASC", id);

        return Results.Ok(new { success = true, data = new { header = head, items } });
    }

    private static async Task<IResult> CreateIssueVoucherAsync(HttpContext ctx, Db db, IssueVoucherInput input)
    {
        if (!ctx.User.HasPermission("INVENTORY.ISSUES")) return PermissionExtensions.ForbiddenArabic();
        if (input.InventoryLocationId <= 0 || input.Items.Count == 0) return Results.BadRequest(new { success = false, message = "المخزن والأصناف مطلوبة" });
        await using var conn = db.CreateConnection();
        await conn.OpenAsync();
        await using var tx = await conn.BeginTransactionAsync();
        try
        {
            if (input.DialysisSessionId.HasValue)
                await EnsureSessionOpenForIssueAsync(conn, (SqlTransaction)tx, input.DialysisSessionId.Value);
            var issueNo = await Numbering.NextAsync(conn, "ISSUE_VOUCHER", (SqlTransaction)tx);
            var id = await CreateIssueVoucherDraftCoreAsync(conn, (SqlTransaction)tx, ctx, input, issueNo, input.IssueTypeCode ?? "PATIENT", null);
            await tx.CommitAsync();
            return Results.Ok(new { success = true, message = "تم حفظ فاتورة الصرف كمسودة ولم يتم خصم المخزون قبل الاعتماد", data = new { issueVoucherId = id, issueNo } });
        }
        catch (InvalidOperationException ex)
        {
            await tx.RollbackAsync();
            return Results.BadRequest(new { success = false, message = ex.Message });
        }
        catch
        {
            await tx.RollbackAsync();
            throw;
        }
    }

    private static async Task<IResult> ApproveIssueVoucherAsync(HttpContext ctx, Db db, long id, ApprovalInput input)
    {
        if (!ctx.User.HasPermission("INVENTORY.ISSUE.APPROVE") && !ctx.User.HasPermission("INVENTORY.ISSUES")) return PermissionExtensions.ForbiddenArabic();
        await using var conn = db.CreateConnection();
        await conn.OpenAsync();
        await using var tx = await conn.BeginTransactionAsync();
        try
        {
            await ApproveIssueVoucherCoreAsync(conn, (SqlTransaction)tx, ctx, id, input.Notes);
            await tx.CommitAsync();
            return Results.Ok(new { success = true, message = "تم اعتماد فاتورة الصرف وخصم المخزون بنظام FEFO" });
        }
        catch (InvalidOperationException ex)
        {
            await tx.RollbackAsync();
            return Results.BadRequest(new { success = false, message = ex.Message });
        }
        catch
        {
            await tx.RollbackAsync();
            throw;
        }
    }

    private static async Task<IResult> CancelIssueVoucherAsync(HttpContext ctx, Db db, long id, CancelInput input)
    {
        if (!ctx.User.HasPermission("INVENTORY.ISSUE.CANCEL") && !ctx.User.HasPermission("INVENTORY.ISSUES")) return PermissionExtensions.ForbiddenArabic();
        await using var conn = db.CreateConnection();
        await conn.OpenAsync();
        await using var cmd = conn.CreateCommand();
        cmd.CommandText = @"
UPDATE inventory.IssueVouchers
SET IssueStatus=N'CANCELLED', CancelledAt=SYSDATETIME(), CancelledByUserID=@UserID, CancelReason=@Reason
WHERE IssueVoucherID=@ID AND IssueStatus=N'DRAFT';";
        Add(cmd, "@UserID", GetUserId(ctx));
        Add(cmd, "@Reason", input.Reason);
        Add(cmd, "@ID", id);
        var affected = await cmd.ExecuteNonQueryAsync();
        return affected == 0
            ? Results.BadRequest(new { success = false, message = "لا يمكن إلغاء الفاتورة إلا إذا كانت مسودة" })
            : Results.Ok(new { success = true, message = "تم إلغاء فاتورة الصرف" });
    }

    private static async Task<IResult> UpdateIssueVoucherAsync(HttpContext ctx, Db db, long id, IssueVoucherInput input)
    {
        if (!ctx.User.HasPermission("INVENTORY.ISSUES")) return PermissionExtensions.ForbiddenArabic();
        if (input.InventoryLocationId <= 0 || input.Items.Count == 0) return Results.BadRequest(new { success = false, message = "المخزن والأصناف مطلوبة" });
        await using var conn = db.CreateConnection();
        await conn.OpenAsync();
        await using var tx = await conn.BeginTransactionAsync();
        try
        {
            var status = await ScalarAsync<string?>(conn, (SqlTransaction)tx, "SELECT IssueStatus FROM inventory.IssueVouchers WHERE IssueVoucherID=@ID", id);
            if (status is null) return Results.NotFound(new { success = false, message = "إذن الصرف غير موجود" });
            if (status != "DRAFT") return Results.BadRequest(new { success = false, message = "لا يمكن تعديل إذن الصرف إلا إذا كان مسودة" });

            if (input.DialysisSessionId.HasValue)
                await EnsureSessionOpenForIssueAsync(conn, (SqlTransaction)tx, input.DialysisSessionId.Value);

            await using var head = conn.CreateCommand();
            head.Transaction = (SqlTransaction)tx;
            head.CommandText = @"
UPDATE inventory.IssueVouchers
SET PatientID = @PatientID,
    DialysisSessionID = @SessionID,
    DoctorStaffID = @DoctorID,
    TreatmentGroupID = @GroupID,
    InventoryLocationID = @LocationID,
    Notes = @Notes
WHERE IssueVoucherID = @ID AND IssueStatus = N'DRAFT';";
            Add(head, "@PatientID", input.PatientId);
            Add(head, "@SessionID", input.DialysisSessionId);
            Add(head, "@DoctorID", input.DoctorStaffId);
            Add(head, "@GroupID", input.TreatmentGroupId);
            Add(head, "@LocationID", input.InventoryLocationId);
            Add(head, "@Notes", input.Notes);
            Add(head, "@ID", id);
            await head.ExecuteNonQueryAsync();

            await using var del = conn.CreateCommand();
            del.Transaction = (SqlTransaction)tx;
            del.CommandText = "DELETE FROM inventory.IssueVoucherItems WHERE IssueVoucherID = @ID;";
            Add(del, "@ID", id);
            await del.ExecuteNonQueryAsync();

            foreach (var item in input.Items.Where(x => x.InventoryItemId > 0 && x.Quantity > 0))
            {
                await using var line = conn.CreateCommand();
                line.Transaction = (SqlTransaction)tx;
                line.CommandText = @"
INSERT INTO inventory.IssueVoucherItems
(IssueVoucherID, InventoryItemID, InventoryBatchID, DoseText, Quantity, UnitID, UnitCost, Notes)
VALUES (@IssueID, @ItemID, @BatchID, @DoseText, @Qty, @UnitID, @UnitCost, @Notes);";
                Add(line, "@IssueID", id);
                Add(line, "@ItemID", item.InventoryItemId);
                Add(line, "@BatchID", item.InventoryBatchId);
                Add(line, "@DoseText", item.DoseText);
                Add(line, "@Qty", item.Quantity);
                Add(line, "@UnitID", item.UnitId);
                Add(line, "@UnitCost", item.UnitCost);
                Add(line, "@Notes", item.Notes);
                await line.ExecuteNonQueryAsync();
            }

            await AuditWriter.WriteAsync(conn, ctx, "UPDATE_ISSUE_DRAFT", "inventory.IssueVouchers", id.ToString(), null, "Update Issue #" + id, (SqlTransaction)tx);
            await tx.CommitAsync();
            return Results.Ok(new { success = true, message = "تم تعديل إذن الصرف بنجاح" });
        }
        catch (InvalidOperationException ex)
        {
            await tx.RollbackAsync();
            return Results.BadRequest(new { success = false, message = ex.Message });
        }
        catch
        {
            await tx.RollbackAsync();
            throw;
        }
    }

    private static async Task<IResult> DeleteIssueVoucherAsync(HttpContext ctx, Db db, long id)
    {
        if (!ctx.User.HasPermission("INVENTORY.ISSUES")) return PermissionExtensions.ForbiddenArabic();
        await using var conn = db.CreateConnection();
        await conn.OpenAsync();
        await using var tx = await conn.BeginTransactionAsync();
        try
        {
            var status = await ScalarAsync<string?>(conn, (SqlTransaction)tx, "SELECT IssueStatus FROM inventory.IssueVouchers WHERE IssueVoucherID=@ID", id);
            if (status is null) return Results.NotFound(new { success = false, message = "إذن الصرف غير موجود" });
            if (status != "DRAFT") return Results.BadRequest(new { success = false, message = "لا يمكن حذف إذن الصرف لأنه معتمد أو ملغي، الحذف متاح للمسودات فقط" });

            await using var delItems = conn.CreateCommand();
            delItems.Transaction = (SqlTransaction)tx;
            delItems.CommandText = "DELETE FROM inventory.IssueVoucherItems WHERE IssueVoucherID = @ID;";
            Add(delItems, "@ID", id);
            await delItems.ExecuteNonQueryAsync();

            await using var delHead = conn.CreateCommand();
            delHead.Transaction = (SqlTransaction)tx;
            delHead.CommandText = "DELETE FROM inventory.IssueVouchers WHERE IssueVoucherID = @ID AND IssueStatus = N'DRAFT';";
            Add(delHead, "@ID", id);
            await delHead.ExecuteNonQueryAsync();

            await AuditWriter.WriteAsync(conn, ctx, "DELETE_ISSUE_DRAFT", "inventory.IssueVouchers", id.ToString(), null, "Delete Issue #" + id, (SqlTransaction)tx);
            await tx.CommitAsync();
            return Results.Ok(new { success = true, message = "تم حذف إذن الصرف بنجاح" });
        }
        catch
        {
            await tx.RollbackAsync();
            throw;
        }
    }

    private static async Task<IResult> GetInventoryReportsAsync(HttpContext ctx, Db db, DateOnly? from, DateOnly? to)
    {
        if (!ctx.User.HasPermission("INVENTORY.REPORTS") && !ctx.User.HasPermission("INVENTORY.VIEW")) return PermissionExtensions.ForbiddenArabic();
        var fromDate = (from ?? DateOnly.FromDateTime(DateTime.Today.AddMonths(-1))).ToDateTime(TimeOnly.MinValue);
        var toDate = (to ?? DateOnly.FromDateTime(DateTime.Today)).ToDateTime(TimeOnly.MaxValue);
        await using var conn = db.CreateConnection();
        await conn.OpenAsync();
        return Results.Ok(new
        {
            success = true,
            data = new
            {
                stock = await QueryRowsAsync(conn, @"SELECT TOP 300 ItemCode, ItemNameAr, ItemTypeCode, CategoryNameAr, LocationNameAr, BatchNo, LotNo, ExpiryDate, CurrentQty, StockValue, IsLowStock, IsExpired, IsExpiringSoon FROM inventory.vw_CurrentStock ORDER BY IsExpired DESC, IsLowStock DESC, ItemNameAr", null),
                patientConsumption = await QueryRowsAsync(conn, @"
SELECT TOP 200 p.PatientID, p.MedicalRecordNo, p.FullNameAr AS PatientName, i.ItemNameAr,
       SUM(ii.Quantity) AS TotalQty, SUM(ii.Quantity * ISNULL(ii.UnitCost,0)) AS TotalCost
FROM inventory.IssueVoucherItems ii
INNER JOIN inventory.IssueVouchers v ON v.IssueVoucherID = ii.IssueVoucherID
INNER JOIN inventory.InventoryItems i ON i.InventoryItemID = ii.InventoryItemID
LEFT JOIN core.Patients p ON p.PatientID = v.PatientID
WHERE v.IssueDate BETWEEN @From AND @To
  AND v.IssueStatus = N'APPROVED'
GROUP BY p.PatientID, p.MedicalRecordNo, p.FullNameAr, i.ItemNameAr
ORDER BY TotalCost DESC", fromDate, toDate),
                sessionCosts = await QueryRowsAsync(conn, @"
SELECT TOP 200 SessionNo, PatientName, MedicalRecordNo, DoctorName, GroupNameAr, MachineCode, SessionDate,
       InventoryCost, LabCost, MachineCost, TotalSessionCost
FROM dialysis.vw_SessionCostSummary
WHERE SessionDate BETWEEN CONVERT(date,@From) AND CONVERT(date,@To)
ORDER BY SessionDate DESC, TotalSessionCost DESC", fromDate, toDate),
                doctorConsumption = await QueryRowsAsync(conn, @"
SELECT TOP 200 doc.FullNameAr AS DoctorName, COUNT(DISTINCT v.PatientID) AS PatientCount, COUNT(DISTINCT v.DialysisSessionID) AS SessionCount,
       SUM(ii.Quantity * ISNULL(ii.UnitCost,0)) AS TotalInventoryCost
FROM inventory.IssueVouchers v
INNER JOIN inventory.IssueVoucherItems ii ON ii.IssueVoucherID = v.IssueVoucherID
LEFT JOIN core.Staff doc ON doc.StaffID = v.DoctorStaffID
WHERE v.IssueDate BETWEEN @From AND @To
  AND v.IssueStatus = N'APPROVED'
GROUP BY doc.FullNameAr
ORDER BY TotalInventoryCost DESC", fromDate, toDate),
                machineConsumption = await QueryRowsAsync(conn, @"
SELECT TOP 200 m.MachineCode, m.MachineName, COUNT(DISTINCT ds.DialysisSessionID) AS SessionCount,
       SUM(ii.Quantity) AS TotalQty, SUM(ii.Quantity * ISNULL(ii.UnitCost,0)) AS ConsumablesCost
FROM dialysis.DialysisSessions ds
INNER JOIN dialysis.DialysisMachines m ON m.MachineID = ds.MachineID
LEFT JOIN inventory.IssueVouchers v ON v.DialysisSessionID = ds.DialysisSessionID AND v.IssueStatus = N'APPROVED'
LEFT JOIN inventory.IssueVoucherItems ii ON ii.IssueVoucherID = v.IssueVoucherID
WHERE ds.SessionDate BETWEEN CONVERT(date,@From) AND CONVERT(date,@To)
GROUP BY m.MachineCode, m.MachineName
ORDER BY ConsumablesCost DESC", fromDate, toDate),
                topConsumedItems = await QueryRowsAsync(conn, @"
SELECT TOP 20 i.ItemNameAr, SUM(ii.Quantity) AS TotalQty, SUM(ii.Quantity * ISNULL(ii.UnitCost,0)) AS TotalCost
FROM inventory.IssueVoucherItems ii
INNER JOIN inventory.IssueVouchers v ON v.IssueVoucherID = ii.IssueVoucherID
INNER JOIN inventory.InventoryItems i ON i.InventoryItemID = ii.InventoryItemID
WHERE v.IssueDate BETWEEN @From AND @To
  AND v.IssueStatus = N'APPROVED'
GROUP BY i.ItemNameAr
ORDER BY TotalQty DESC", fromDate, toDate)
            }
        });
    }

    private static async Task<IResult> CreateInventoryCountAsync(HttpContext ctx, Db db, InventoryCountInput input)
    {
        if (!ctx.User.HasPermission("INVENTORY.COUNT")) return PermissionExtensions.ForbiddenArabic();
        if (input.InventoryLocationId <= 0 || input.Items.Count == 0) return Results.BadRequest(new { success = false, message = "المخزن وبنود الجرد مطلوبة" });
        await using var conn = db.CreateConnection();
        await conn.OpenAsync();
        await using var tx = await conn.BeginTransactionAsync();
        try
        {
            var countNo = await Numbering.NextAsync(conn, "INV_COUNT", (SqlTransaction)tx);
            await using var head = conn.CreateCommand();
            head.Transaction = (SqlTransaction)tx;
            head.CommandText = @"
INSERT INTO inventory.InventoryCounts (CountNo, InventoryLocationID, CountType, CountStatus, StartedByUserID, Notes)
OUTPUT INSERTED.InventoryCountID
VALUES (@CountNo, @LocationID, @CountType, N'DRAFT', @UserID, @Notes);";
            Add(head, "@CountNo", countNo);
            Add(head, "@LocationID", input.InventoryLocationId);
            Add(head, "@CountType", string.IsNullOrWhiteSpace(input.CountType) ? "PERIODIC" : input.CountType);
            Add(head, "@UserID", GetUserId(ctx));
            Add(head, "@Notes", input.Notes);
            var countId = Convert.ToInt64(await head.ExecuteScalarAsync());

            foreach (var item in input.Items.Where(x => x.InventoryItemId > 0))
            {
                await using var line = conn.CreateCommand();
                line.Transaction = (SqlTransaction)tx;
                line.CommandText = @"
INSERT INTO inventory.InventoryCountItems (InventoryCountID, InventoryItemID, InventoryBatchID, BookQty, CountedQty, UnitCost, Notes)
VALUES (@CountID, @ItemID, @BatchID, @BookQty, @CountedQty, @UnitCost, @Notes);";
                Add(line, "@CountID", countId);
                Add(line, "@ItemID", item.InventoryItemId);
                Add(line, "@BatchID", item.InventoryBatchId);
                Add(line, "@BookQty", item.BookQty);
                Add(line, "@CountedQty", item.CountedQty);
                Add(line, "@UnitCost", item.UnitCost);
                Add(line, "@Notes", item.Notes);
                await line.ExecuteNonQueryAsync();
            }

            await tx.CommitAsync();
            return Results.Ok(new { success = true, message = "تم حفظ الجرد", data = new { inventoryCountId = countId, countNo } });
        }
        catch
        {
            await tx.RollbackAsync();
            throw;
        }
    }

    private static async Task<long> CreateIssueVoucherDraftCoreAsync(SqlConnection conn, SqlTransaction tx, HttpContext ctx, IssueVoucherInput input, string issueNo, string issueTypeCode, long? medicationBagId)
    {
        await using var head = conn.CreateCommand();
        head.Transaction = tx;
        head.CommandText = @"
DECLARE @NewIssues TABLE (IssueVoucherID BIGINT);

INSERT INTO inventory.IssueVouchers
(IssueVoucherNo, IssueTypeCode, IssueStatus, PatientID, DialysisSessionID, DoctorStaffID, TreatmentGroupID, InventoryLocationID, IssueDate, IssuedByUserID, Notes, MedicationBagID)
OUTPUT INSERTED.IssueVoucherID INTO @NewIssues
VALUES (@IssueNo, @IssueTypeCode, N'DRAFT', @PatientID, @SessionID, @DoctorID, @GroupID, @LocationID, SYSDATETIME(), @UserID, @Notes, @MedicationBagID);

SELECT TOP 1 IssueVoucherID FROM @NewIssues;";
        Add(head, "@IssueNo", issueNo);
        Add(head, "@IssueTypeCode", issueTypeCode);
        Add(head, "@PatientID", input.PatientId);
        Add(head, "@SessionID", input.DialysisSessionId);
        Add(head, "@DoctorID", input.DoctorStaffId);
        Add(head, "@GroupID", input.TreatmentGroupId);
        Add(head, "@LocationID", input.InventoryLocationId);
        Add(head, "@UserID", GetUserId(ctx));
        Add(head, "@Notes", input.Notes);
        Add(head, "@MedicationBagID", medicationBagId);
        var issueId = Convert.ToInt64(await head.ExecuteScalarAsync());

        foreach (var item in input.Items.Where(x => x.InventoryItemId > 0 && x.Quantity > 0))
        {
            await using var line = conn.CreateCommand();
            line.Transaction = tx;
            line.CommandText = @"
INSERT INTO inventory.IssueVoucherItems
(IssueVoucherID, InventoryItemID, InventoryBatchID, DoseText, Quantity, UnitID, UnitCost, Notes)
VALUES (@IssueID, @ItemID, @BatchID, @DoseText, @Qty, @UnitID, @UnitCost, @Notes);";
            Add(line, "@IssueID", issueId);
            Add(line, "@ItemID", item.InventoryItemId);
            Add(line, "@BatchID", item.InventoryBatchId);
            Add(line, "@DoseText", item.DoseText);
            Add(line, "@Qty", item.Quantity);
            Add(line, "@UnitID", item.UnitId);
            Add(line, "@UnitCost", item.UnitCost);
            Add(line, "@Notes", item.Notes);
            await line.ExecuteNonQueryAsync();
        }

        await AuditWriter.WriteAsync(conn, ctx, "CREATE_ISSUE_DRAFT", "inventory.IssueVouchers", issueId.ToString(), null, issueNo, tx);
        return issueId;
    }

    private static async Task ApproveIssueVoucherCoreAsync(SqlConnection conn, SqlTransaction tx, HttpContext ctx, long issueId, string? notes)
    {
        // Row lock: a second approval of the same voucher waits here, then sees APPROVED and stops.
        var status = await StockLedger.LockStatusAsync(conn, tx, "inventory.IssueVouchers", "IssueStatus", "IssueVoucherID", issueId);
        if (status is null) throw new BusinessRuleException("فاتورة الصرف غير موجودة");
        if (status == "APPROVED") throw new BusinessRuleException("فاتورة الصرف معتمدة مسبقًا");
        if (status == "CANCELLED") throw new BusinessRuleException("لا يمكن اعتماد فاتورة ملغاة");
        var sessionId = await ScalarAsync<long?>(conn, tx, "SELECT DialysisSessionID FROM inventory.IssueVouchers WHERE IssueVoucherID=@ID", issueId);
        if (sessionId.HasValue)
            await EnsureSessionOpenForIssueAsync(conn, tx, sessionId.Value);
        // A bag delivery spends the stock that bag reserved at preparation.
        var bagId = await ScalarAsync<long?>(conn, tx, "SELECT MedicationBagID FROM inventory.IssueVouchers WHERE IssueVoucherID=@ID", issueId);

        await using var lines = conn.CreateCommand();
        lines.Transaction = tx;
        lines.CommandText = @"
SELECT v.InventoryLocationID, v.Notes AS VoucherNotes, i.IssueVoucherItemID, i.InventoryItemID, i.InventoryBatchID, i.DoseText, i.Quantity, i.UnitID, i.UnitCost, i.Notes AS LineNotes
FROM inventory.IssueVouchers v
INNER JOIN inventory.IssueVoucherItems i ON i.IssueVoucherID = v.IssueVoucherID
WHERE v.IssueVoucherID = @ID;";
        Add(lines, "@ID", issueId);
        var rows = await ReadRowsAsync(lines);
        if (rows.Count == 0) throw new BusinessRuleException("لا توجد أصناف في فاتورة الصرف");
        // Stock lock: nobody else can spend these items in this store until this transaction ends.
        await StockLedger.LockAsync(conn, tx, rows.Select(r => (Convert.ToInt32(r["inventoryItemID"]), Convert.ToInt32(r["inventoryLocationID"]))));

        decimal total = 0;
        foreach (var row in rows)
        {
            var itemId = Convert.ToInt32(row["inventoryItemID"]);
            var locationId = Convert.ToInt32(row["inventoryLocationID"]);
            var qty = Convert.ToDecimal(row["quantity"]);
            var lineId = Convert.ToInt64(row["issueVoucherItemID"]);
            var chosenBatch = row["inventoryBatchID"] is null ? (long?)null : Convert.ToInt64(row["inventoryBatchID"]);
            var presetCost = row["unitCost"] is null ? (decimal?)null : Convert.ToDecimal(row["unitCost"]);
            // FEFO across as many batches as needed; each extra batch becomes its own line.
            var takes = await StockLedger.TakeAsync(conn, tx, itemId, locationId, chosenBatch, qty, bagId);
            for (var i = 0; i < takes.Count; i++)
            {
                var take = takes[i];
                var takeLineId = i == 0 ? lineId : await StockLedger.CopyLineAsync(conn, tx, "inventory.IssueVoucherItems", "IssueVoucherItemID", lineId, "Quantity", take.Quantity, take.BatchId);
                var unitCost = chosenBatch.HasValue && presetCost.HasValue ? presetCost : take.UnitCost;
                total += take.Quantity * (unitCost ?? 0);

                await using var movement = conn.CreateCommand();
                movement.Transaction = tx;
                movement.CommandText = @"
INSERT INTO inventory.StockMovements
(InventoryItemID, InventoryBatchID, InventoryLocationID, MovementDate, MovementType, QuantityIn, QuantityOut, UnitCost, ReferenceType, ReferenceID, Notes, CreatedByUserID, IssueVoucherID, IssueVoucherItemID)
OUTPUT INSERTED.StockMovementID
VALUES (@ItemID, @BatchID, @LocationID, SYSDATETIME(), N'ISSUE', 0, @Qty, @UnitCost, N'ISSUE_VOUCHER', @IssueID, @Notes, @UserID, @IssueID, @LineID);";
                Add(movement, "@ItemID", itemId);
                Add(movement, "@BatchID", take.BatchId);
                Add(movement, "@LocationID", locationId);
                Add(movement, "@Qty", take.Quantity);
                Add(movement, "@UnitCost", unitCost);
                Add(movement, "@IssueID", issueId);
                Add(movement, "@LineID", takeLineId);
                Add(movement, "@Notes", row["lineNotes"] ?? row["voucherNotes"] ?? notes);
                Add(movement, "@UserID", GetUserId(ctx));
                var movementId = Convert.ToInt64(await movement.ExecuteScalarAsync());

                await using var updateLine = conn.CreateCommand();
                updateLine.Transaction = tx;
                updateLine.CommandText = @"
UPDATE i
SET InventoryBatchID=@BatchID, Quantity=@Qty, UnitCost=@UnitCost, StockMovementID=@MovementID,
    BatchNoSnapshot=b.BatchNo, LotNoSnapshot=b.LotNo, ExpiryDateSnapshot=b.ExpiryDate
FROM inventory.IssueVoucherItems i
LEFT JOIN inventory.InventoryBatches b ON b.InventoryBatchID=@BatchID
WHERE i.IssueVoucherItemID=@LineID;";
                Add(updateLine, "@BatchID", take.BatchId);
                Add(updateLine, "@Qty", take.Quantity);
                Add(updateLine, "@UnitCost", unitCost);
                Add(updateLine, "@MovementID", movementId);
                Add(updateLine, "@LineID", takeLineId);
                await updateLine.ExecuteNonQueryAsync();
            }
        }

        await using var update = conn.CreateCommand();
        update.Transaction = tx;
        update.CommandText = @"
UPDATE inventory.IssueVouchers
SET IssueStatus=N'APPROVED', ApprovedAt=SYSDATETIME(), ApprovedByUserID=@UserID, TotalCost=@TotalCost
WHERE IssueVoucherID=@ID;";
        Add(update, "@UserID", GetUserId(ctx));
        Add(update, "@TotalCost", total);
        Add(update, "@ID", issueId);
        await update.ExecuteNonQueryAsync();
        await AuditWriter.WriteAsync(conn, ctx, "APPROVE_ISSUE", "inventory.IssueVouchers", issueId.ToString(), status, "APPROVED", tx);
    }

    private static async Task EnsureSessionOpenForIssueAsync(SqlConnection conn, SqlTransaction tx, long sessionId)
    {
        var status = await ScalarAsync<string?>(conn, tx, @"
SELECT st.StatusCode
FROM dialysis.DialysisSessions ds
INNER JOIN ref.DialysisSessionStatuses st ON st.SessionStatusID = ds.SessionStatusID
WHERE ds.DialysisSessionID=@ID;", sessionId);
        if (status is null) throw new InvalidOperationException("الجلسة المرتبطة بفاتورة الصرف غير موجودة");
        if (!status.Equals("OPEN", StringComparison.OrdinalIgnoreCase))
            throw new InvalidOperationException("لا يمكن إنشاء أو اعتماد صرف أدوية/مستهلكات لجلسة غير مفتوحة. افتح الجلسة أولًا، أو أعد فتحها بصلاحية إذا كان التعديل مبررًا.");
    }

    private static async Task<IResult> GetMachineLookupsAsync(HttpContext ctx, Db db)
    {
        if (!ctx.User.HasPermission("MACHINE.VIEW") && !ctx.User.HasPermission("DEVICE.VIEW")) return PermissionExtensions.ForbiddenArabic();
        await using var conn = db.CreateConnection();
        await conn.OpenAsync();
        return Results.Ok(new
        {
            success = true,
            data = new
            {
                statuses = await LookupAsync(conn, "SELECT DeviceStatusID, StatusCode, StatusNameAr FROM ref.DeviceStatuses ORDER BY DeviceStatusID"),
                shifts = await LookupAsync(conn, "SELECT ShiftTypeID, ShiftCode, ShiftNameAr FROM ref.ShiftTypes WHERE IsActive=1 ORDER BY SortOrder"),
                availableMachines = await LookupAsync(conn, "SELECT MachineID, MachineCode, ISNULL(MachineName, MachineCode) FROM dialysis.DialysisMachines WHERE IsActive = 1 AND DeviceStatusID = 1 ORDER BY MachineCode")
            }
        });
    }

    private static async Task<IResult> GetMachinesAsync(HttpContext ctx, Db db, string? search)
    {
        if (!ctx.User.HasPermission("MACHINE.VIEW") && !ctx.User.HasPermission("DEVICE.VIEW")) return PermissionExtensions.ForbiddenArabic();
        await using var conn = db.CreateConnection();
        await conn.OpenAsync();
        await using var cmd = conn.CreateCommand();
        cmd.CommandText = @"
SELECT TOP 300 m.MachineID, m.MachineNo, m.MachineCode, m.InternalCode, m.MachineName, m.Manufacturer, m.ModelName,
       m.SerialNo, m.SupplyDate, m.LastMaintenanceAt, m.NextMaintenanceAt, m.LocationText, m.RoomName,
       sh.ShiftNameAr, st.StatusNameAr, st.StatusCode, m.IsActive, m.DisabledReason, m.MaintenanceNotes,
       CASE WHEN m.NextMaintenanceAt IS NOT NULL AND m.NextMaintenanceAt <= DATEADD(day, 14, SYSDATETIME()) THEN 1 ELSE 0 END AS MaintenanceDueSoon
FROM dialysis.DialysisMachines m
INNER JOIN ref.DeviceStatuses st ON st.DeviceStatusID = m.DeviceStatusID
LEFT JOIN ref.ShiftTypes sh ON sh.ShiftTypeID = m.ShiftTypeID
WHERE (@Search IS NULL OR m.MachineCode LIKE @Like OR m.MachineName LIKE @Like OR m.SerialNo LIKE @Like OR m.RoomName LIKE @Like)
ORDER BY st.IsAvailableForDialysis DESC, m.MachineCode;";
        Add(cmd, "@Search", string.IsNullOrWhiteSpace(search) ? null : search.Trim());
        Add(cmd, "@Like", $"%{search?.Trim()}%");
        return Results.Ok(new { success = true, data = await ReadRowsAsync(cmd) });
    }

    private static async Task<IResult> CreateMachineAsync(HttpContext ctx, Db db, DialysisMachineInput input)
    {
        if (!ctx.User.HasPermission("MACHINE.MANAGE") && !ctx.User.HasPermission("DEVICE.MANAGE")) return PermissionExtensions.ForbiddenArabic();
        if (string.IsNullOrWhiteSpace(input.MachineCode)) return Results.BadRequest(new { success = false, message = "كود الجهاز مطلوب" });
        await using var conn = db.CreateConnection();
        await conn.OpenAsync();
        await using var cmd = conn.CreateCommand();
        cmd.CommandText = @"
INSERT INTO dialysis.DialysisMachines
(MachineCode, MachineNo, InternalCode, MachineName, SerialNo, Manufacturer, ModelName, SupplyDate, LocationText, RoomName, ShiftTypeID, DeviceStatusID, LastMaintenanceAt, NextMaintenanceAt, IsActive, DisabledReason, MaintenanceNotes, UpdatedAt, UpdatedByUserID)
OUTPUT INSERTED.MachineID
VALUES (@MachineCode, @MachineNo, @InternalCode, @MachineName, @SerialNo, @Manufacturer, @ModelName, @SupplyDate, @LocationText, @RoomName, @ShiftTypeID, @StatusID, @LastMaintenance, @NextMaintenance, @IsActive, @DisabledReason, @MaintenanceNotes, SYSDATETIME(), @UserID);";
        AddMachineParams(cmd, input, GetUserId(ctx));
        var id = Convert.ToInt32(await cmd.ExecuteScalarAsync());
        return Results.Ok(new { success = true, message = "تم حفظ جهاز الغسيل", data = new { machineId = id } });
    }

    private static async Task<IResult> UpdateMachineAsync(HttpContext ctx, Db db, int id, DialysisMachineInput input)
    {
        if (!ctx.User.HasPermission("MACHINE.MANAGE") && !ctx.User.HasPermission("DEVICE.MANAGE")) return PermissionExtensions.ForbiddenArabic();
        await using var conn = db.CreateConnection();
        await conn.OpenAsync();
        await using var cmd = conn.CreateCommand();
        cmd.CommandText = @"
UPDATE dialysis.DialysisMachines
SET MachineCode=@MachineCode, MachineNo=@MachineNo, InternalCode=@InternalCode, MachineName=@MachineName,
    SerialNo=@SerialNo, Manufacturer=@Manufacturer, ModelName=@ModelName, SupplyDate=@SupplyDate,
    LocationText=@LocationText, RoomName=@RoomName, ShiftTypeID=@ShiftTypeID, DeviceStatusID=@StatusID,
    LastMaintenanceAt=@LastMaintenance, NextMaintenanceAt=@NextMaintenance, IsActive=@IsActive,
    DisabledReason=@DisabledReason, MaintenanceNotes=@MaintenanceNotes, UpdatedAt=SYSDATETIME(), UpdatedByUserID=@UserID
WHERE MachineID=@MachineID;";
        AddMachineParams(cmd, input, GetUserId(ctx));
        Add(cmd, "@MachineID", id);
        var affected = await cmd.ExecuteNonQueryAsync();
        return affected == 0 ? Results.NotFound(new { success = false, message = "الجهاز غير موجود" }) : Results.Ok(new { success = true, message = "تم تحديث بيانات الجهاز" });
    }

    private static async Task<IResult> ChangeMachineStatusAsync(HttpContext ctx, Db db, int id, MachineStatusInput input)
    {
        if (!ctx.User.HasPermission("MACHINE.MANAGE") && !ctx.User.HasPermission("DEVICE.MANAGE")) return PermissionExtensions.ForbiddenArabic();
        await using var conn = db.CreateConnection();
        await conn.OpenAsync();
        await using var cmd = conn.CreateCommand();
        cmd.CommandText = @"
UPDATE dialysis.DialysisMachines
SET DeviceStatusID=@StatusID,
    IsActive = CASE WHEN @StatusID IN (4,5) THEN 0 ELSE IsActive END,
    DisabledReason=@DisabledReason,
    MaintenanceNotes=@MaintenanceNotes,
    UpdatedAt=SYSDATETIME(),
    UpdatedByUserID=@UserID
WHERE MachineID=@MachineID;";
        Add(cmd, "@MachineID", id);
        Add(cmd, "@StatusID", input.DeviceStatusId);
        Add(cmd, "@DisabledReason", input.DisabledReason);
        Add(cmd, "@MaintenanceNotes", input.MaintenanceNotes);
        Add(cmd, "@UserID", GetUserId(ctx));
        var affected = await cmd.ExecuteNonQueryAsync();
        return affected == 0 ? Results.NotFound(new { success = false, message = "الجهاز غير موجود" }) : Results.Ok(new { success = true, message = "تم تغيير حالة الجهاز" });
    }

    private static async Task<IResult> GetMachineUsageAsync(HttpContext ctx, Db db, int id)
    {
        if (!ctx.User.HasPermission("MACHINE.VIEW") && !ctx.User.HasPermission("DEVICE.VIEW")) return PermissionExtensions.ForbiddenArabic();
        await using var conn = db.CreateConnection();
        await conn.OpenAsync();
        await using var cmd = conn.CreateCommand();
        cmd.CommandText = @"
SELECT TOP 200 u.MachineUsageLogID, m.MachineCode, ds.SessionNo, p.FullNameAr AS PatientName, doc.FullNameAr AS DoctorName,
       ds.SessionDate, u.UsedAt, u.ReleasedAt, u.DurationMinutes, opener.DisplayName AS OpenedBy, st.StatusNameAr AS StatusAfterSession, u.Notes
FROM dialysis.MachineUsageLogs u
INNER JOIN dialysis.DialysisMachines m ON m.MachineID = u.MachineID
LEFT JOIN dialysis.DialysisSessions ds ON ds.DialysisSessionID = u.DialysisSessionID
LEFT JOIN core.Patients p ON p.PatientID = u.PatientID
LEFT JOIN core.Staff doc ON doc.StaffID = u.DoctorStaffID
LEFT JOIN sec.Users opener ON opener.UserID = u.OpenedByUserID
LEFT JOIN ref.DeviceStatuses st ON st.DeviceStatusID = u.StatusAfterSessionID
WHERE u.MachineID = @MachineID
ORDER BY u.UsedAt DESC;";
        Add(cmd, "@MachineID", id);
        return Results.Ok(new { success = true, data = await ReadRowsAsync(cmd) });
    }

    private static async Task<IResult> GetMachineReportsAsync(HttpContext ctx, Db db)
    {
        if (!ctx.User.HasPermission("MACHINE.VIEW") && !ctx.User.HasPermission("DEVICE.VIEW")) return PermissionExtensions.ForbiddenArabic();
        await using var conn = db.CreateConnection();
        await conn.OpenAsync();
        return Results.Ok(new
        {
            success = true,
            data = new
            {
                active = await QueryRowsAsync(conn, "SELECT m.MachineCode, m.MachineName, st.StatusNameAr, m.RoomName FROM dialysis.DialysisMachines m INNER JOIN ref.DeviceStatuses st ON st.DeviceStatusID=m.DeviceStatusID WHERE m.IsActive=1 AND m.DeviceStatusID=1 ORDER BY m.MachineCode", null),
                busy = await QueryRowsAsync(conn, "SELECT m.MachineCode, m.MachineName, ds.SessionNo, p.FullNameAr AS PatientName FROM dialysis.DialysisMachines m LEFT JOIN dialysis.DialysisSessions ds ON ds.MachineID=m.MachineID AND ds.SessionStatusID IN (2,6,7) LEFT JOIN core.Patients p ON p.PatientID=ds.PatientID WHERE m.DeviceStatusID=2 ORDER BY m.MachineCode", null),
                stopped = await QueryRowsAsync(conn, "SELECT m.MachineCode, m.MachineName, st.StatusNameAr, m.DisabledReason, m.MaintenanceNotes FROM dialysis.DialysisMachines m INNER JOIN ref.DeviceStatuses st ON st.DeviceStatusID=m.DeviceStatusID WHERE m.DeviceStatusID IN (3,4,5) OR m.IsActive=0 ORDER BY m.MachineCode", null),
                usage = await QueryRowsAsync(conn, @"SELECT m.MachineCode, m.MachineName, COUNT(u.MachineUsageLogID) AS SessionCount, SUM(ISNULL(u.DurationMinutes,0)) AS OperatingMinutes
FROM dialysis.DialysisMachines m LEFT JOIN dialysis.MachineUsageLogs u ON u.MachineID=m.MachineID
GROUP BY m.MachineCode, m.MachineName ORDER BY OperatingMinutes DESC", null),
                maintenanceDue = await QueryRowsAsync(conn, "SELECT MachineCode, MachineName, LastMaintenanceAt, NextMaintenanceAt, MaintenanceNotes FROM dialysis.DialysisMachines WHERE NextMaintenanceAt IS NOT NULL AND NextMaintenanceAt <= DATEADD(day,30,SYSDATETIME()) ORDER BY NextMaintenanceAt", null)
            }
        });
    }

    private static async Task<IResult> GetMedicationBagsAsync(HttpContext ctx, Db db, int? year, int? month, string? search)
    {
        if (!ctx.User.HasPermission("PHARMACY.VIEW")) return PermissionExtensions.ForbiddenArabic();
        await using var conn = db.CreateConnection();
        await conn.OpenAsync();
        await using var cmd = conn.CreateCommand();
        cmd.CommandText = @"
SELECT TOP 200 b.MedicationBagID, b.BagNo, p.FullNameAr AS PatientName, p.MedicalRecordNo, p.MobileNo,
       doc.FullNameAr AS DoctorName, b.BagYear, b.BagMonth, s.StatusNameAr, s.StatusCode, b.CurrentDispenseDate,
       COALESCE(b.NextPickupDate, b.ExpectedPickupDate) AS NextPickupDate, b.PreparedAt, b.DispensedAt,
       b.BagTotalCost, COUNT(i.MedicationBagItemID) AS ItemCount
FROM pharmacy.MonthlyMedicationBags b
INNER JOIN core.Patients p ON p.PatientID = b.PatientID
INNER JOIN ref.MedicationBagStatuses s ON s.MedicationBagStatusID = b.MedicationBagStatusID
LEFT JOIN core.Staff doc ON doc.StaffID = b.PrescribedByStaffID
LEFT JOIN pharmacy.MonthlyMedicationBagItems i ON i.MedicationBagID = b.MedicationBagID
WHERE (@Year IS NULL OR b.BagYear = @Year)
  AND (@Month IS NULL OR b.BagMonth = @Month)
  AND (@Search IS NULL OR p.FullNameAr LIKE @Like OR p.MedicalRecordNo LIKE @Like OR b.BagNo LIKE @Like)
GROUP BY b.MedicationBagID, b.BagNo, p.FullNameAr, p.MedicalRecordNo, p.MobileNo, doc.FullNameAr, b.BagYear, b.BagMonth,
         s.StatusNameAr, s.StatusCode, b.CurrentDispenseDate, b.NextPickupDate, b.ExpectedPickupDate, b.PreparedAt, b.DispensedAt, b.BagTotalCost
ORDER BY b.BagYear DESC, b.BagMonth DESC, b.MedicationBagID DESC;";
        Add(cmd, "@Year", year);
        Add(cmd, "@Month", month);
        Add(cmd, "@Search", string.IsNullOrWhiteSpace(search) ? null : search.Trim());
        Add(cmd, "@Like", $"%{search?.Trim()}%");
        return Results.Ok(new { success = true, data = await ReadRowsAsync(cmd) });
    }

    private static async Task<IResult> GetMedicationBagsDueAsync(HttpContext ctx, Db db, int? days)
    {
        if (!ctx.User.HasPermission("PHARMACY.VIEW")) return PermissionExtensions.ForbiddenArabic();
        await using var conn = db.CreateConnection();
        await conn.OpenAsync();
        var alertDays = days ?? await ScalarAsync<int>(conn, null, "SELECT TOP 1 MedicationBagAlertDays FROM dbo.Tools WHERE ToolID=1", null);
        await using var cmd = conn.CreateCommand();
        cmd.CommandText = @"
SELECT b.MedicationBagID, b.BagNo, p.FullNameAr AS PatientName, p.MedicalRecordNo, p.MobileNo,
       doc.FullNameAr AS DoctorName, b.DispensedAt AS LastDispenseDate,
       COALESCE(b.NextPickupDate, b.ExpectedPickupDate) AS NextPickupDate,
       DATEDIFF(day, CONVERT(date, GETDATE()), COALESCE(b.NextPickupDate, b.ExpectedPickupDate)) AS DaysRemaining,
       s.StatusNameAr
FROM pharmacy.MonthlyMedicationBags b
INNER JOIN core.Patients p ON p.PatientID = b.PatientID
INNER JOIN ref.MedicationBagStatuses s ON s.MedicationBagStatusID = b.MedicationBagStatusID
LEFT JOIN core.Staff doc ON doc.StaffID = b.PrescribedByStaffID
WHERE COALESCE(b.NextPickupDate, b.ExpectedPickupDate) IS NOT NULL
  AND DATEDIFF(day, CONVERT(date, GETDATE()), COALESCE(b.NextPickupDate, b.ExpectedPickupDate)) BETWEEN 0 AND @Days
ORDER BY NextPickupDate, p.FullNameAr;";
        Add(cmd, "@Days", alertDays);
        return Results.Ok(new { success = true, data = await ReadRowsAsync(cmd) });
    }

    private static async Task<IResult> GetMedicationBagDetailsAsync(HttpContext ctx, Db db, long id)
    {
        if (!ctx.User.HasPermission("PHARMACY.VIEW")) return PermissionExtensions.ForbiddenArabic();
        await using var conn = db.CreateConnection();
        await conn.OpenAsync();
        return Results.Ok(new
        {
            success = true,
            data = new
            {
                header = await QueryRowsByIdAsync(conn, @"
SELECT TOP 1 b.MedicationBagID, b.BagNo, p.PatientID, p.FullNameAr AS PatientName, p.MedicalRecordNo, p.NationalNo,
       doc.FullNameAr AS DoctorName, b.BagYear, b.BagMonth, s.StatusNameAr, s.StatusCode, b.CurrentDispenseDate,
       COALESCE(b.NextPickupDate, b.ExpectedPickupDate) AS NextPickupDate, b.BagTotalCost, b.ReceivedByName, b.ReceiverMobileNo, b.Notes
FROM pharmacy.MonthlyMedicationBags b
INNER JOIN core.Patients p ON p.PatientID = b.PatientID
INNER JOIN ref.MedicationBagStatuses s ON s.MedicationBagStatusID = b.MedicationBagStatusID
LEFT JOIN core.Staff doc ON doc.StaffID = b.PrescribedByStaffID
WHERE b.MedicationBagID = @ID", id),
                items = await QueryRowsByIdAsync(conn, @"
SELECT bi.MedicationBagItemID, i.ItemCode, COALESCE(i.ItemNameAr, m.MedicationNameAr) AS ItemNameAr,
       bi.DoseText, bi.FrequencyText, bi.DaysSupply, bi.Quantity, u.UnitNameAr,
       bi.UnitCost, bi.LineTotal, bi.BatchNoSnapshot, bi.LotNoSnapshot, bi.ExpiryDateSnapshot, bi.IsPrepared, bi.Instructions
FROM pharmacy.MonthlyMedicationBagItems bi
LEFT JOIN inventory.InventoryItems i ON i.InventoryItemID = bi.InventoryItemID
LEFT JOIN pharmacy.Medications m ON m.MedicationID = bi.MedicationID
LEFT JOIN ref.UnitsOfMeasure u ON u.UnitID = bi.UnitID
WHERE bi.MedicationBagID = @ID
ORDER BY bi.MedicationBagItemID", id)
            }
        });
    }

    private static async Task<IResult> CreateMedicationBagAsync(HttpContext ctx, Db db, MedicationBagInput input)
    {
        if (!ctx.User.HasPermission("PHARMACY.MANAGE")) return PermissionExtensions.ForbiddenArabic();
        if (input.PatientId <= 0) return Results.BadRequest(new { success = false, message = "اختيار المريض مطلوب" });
        await using var conn = db.CreateConnection();
        await conn.OpenAsync();
        var bagYear = input.BagYear == 0 ? DateTime.Today.Year : input.BagYear;
        var bagMonth = input.BagMonth == 0 ? DateTime.Today.Month : input.BagMonth;
        await using var existsCmd = conn.CreateCommand();
        existsCmd.CommandText = @"
SELECT COUNT(1)
FROM pharmacy.MonthlyMedicationBags
WHERE PatientID=@PatientID
  AND BagYear=@Year
  AND BagMonth=@Month
  AND MedicationBagStatusID NOT IN (SELECT MedicationBagStatusID FROM ref.MedicationBagStatuses WHERE StatusCode=N'CANCELLED');";
        Add(existsCmd, "@PatientID", input.PatientId);
        Add(existsCmd, "@Year", bagYear);
        Add(existsCmd, "@Month", bagMonth);
        var existing = Convert.ToInt32(await existsCmd.ExecuteScalarAsync() ?? 0);
        if (existing > 0) return Results.BadRequest(new { success = false, message = "توجد شنطة دواء لهذا المريض في نفس الشهر. لا يمكن التكرار إلا بإلغاء الشنطة السابقة أو استخدام صلاحية استثنائية." });
        var bagNo = await Numbering.NextAsync(conn, "MED_BAG");
        await using var cmd = conn.CreateCommand();
        cmd.CommandText = @"
INSERT INTO pharmacy.MonthlyMedicationBags
(BagNo, PatientID, BagYear, BagMonth, MedicationBagStatusID, PrescribedByStaffID, ExpectedPickupDate, CurrentDispenseDate, NextPickupDate, Notes, CreatedByUserID)
OUTPUT INSERTED.MedicationBagID
VALUES (@BagNo, @PatientID, @BagYear, @BagMonth, 1, @PrescribedByStaffID, @ExpectedPickupDate, @ExpectedPickupDate, DATEADD(month, 1, @ExpectedPickupDate), @Notes, @UserID);";
        Add(cmd, "@BagNo", bagNo);
        Add(cmd, "@PatientID", input.PatientId);
        Add(cmd, "@BagYear", bagYear);
        Add(cmd, "@BagMonth", bagMonth);
        Add(cmd, "@PrescribedByStaffID", input.PrescribedByStaffId);
        Add(cmd, "@ExpectedPickupDate", input.ExpectedPickupDate);
        Add(cmd, "@Notes", input.Notes);
        Add(cmd, "@UserID", GetUserId(ctx));
        var id = Convert.ToInt64(await cmd.ExecuteScalarAsync());
        return Results.Ok(new { success = true, message = "تم إنشاء شنطة الدواء الشهرية", data = new { medicationBagId = id } });
    }

    private static async Task<IResult> AddMedicationBagItemAsync(HttpContext ctx, Db db, MedicationBagItemInput input)
    {
        if (!ctx.User.HasPermission("PHARMACY.MANAGE")) return PermissionExtensions.ForbiddenArabic();
        if (input.MedicationBagId <= 0 || input.InventoryItemId is null or <= 0 || input.Quantity <= 0)
            return Results.BadRequest(new { success = false, message = "اختيار الشنطة والصنف والكمية مطلوب قبل الإضافة" });
        await using var conn = db.CreateConnection();
        await conn.OpenAsync();
        var status = await ScalarAsync<string?>(conn, null, @"
SELECT s.StatusCode
FROM pharmacy.MonthlyMedicationBags b
INNER JOIN ref.MedicationBagStatuses s ON s.MedicationBagStatusID=b.MedicationBagStatusID
WHERE b.MedicationBagID=@ID;", input.MedicationBagId);
        if (status is null) return Results.NotFound(new { success = false, message = "شنطة الدواء غير موجودة" });
        if (!status.Equals("DRAFT", StringComparison.OrdinalIgnoreCase) && !status.Equals("APPROVED", StringComparison.OrdinalIgnoreCase))
            return Results.BadRequest(new { success = false, message = "لا يمكن إضافة أصناف بعد تجهيز أو تسليم الشنطة. أعدها لمسودة بصلاحية إدارية إذا كان التعديل مبررًا." });
        // Medication bags are prepared and dispensed from the pharmacy stock only.
        var pharmacyLocation = await StockLedger.PharmacyLocationAsync(conn, null);
        await using var cmd = conn.CreateCommand();
        cmd.CommandText = @"
INSERT INTO pharmacy.MonthlyMedicationBagItems
(MedicationBagID, MedicationID, InventoryItemID, InventoryLocationID, RouteID, DoseText, FrequencyText, DaysSupply, Quantity, UnitID, UnitCost, Instructions, Notes)
OUTPUT INSERTED.MedicationBagItemID
VALUES (@MedicationBagID, @MedicationID, @InventoryItemID, @InventoryLocationID, @RouteID, @DoseText, @FrequencyText, @DaysSupply, @Quantity, @UnitID,
        (SELECT TOP 1 LastPurchasePrice FROM inventory.InventoryItems WHERE InventoryItemID=@InventoryItemID), @Instructions, @Notes);";
        Add(cmd, "@MedicationBagID", input.MedicationBagId);
        Add(cmd, "@MedicationID", input.MedicationId);
        Add(cmd, "@InventoryItemID", input.InventoryItemId);
        Add(cmd, "@InventoryLocationID", pharmacyLocation);
        Add(cmd, "@RouteID", input.RouteId);
        Add(cmd, "@DoseText", input.DoseText);
        Add(cmd, "@FrequencyText", input.FrequencyText);
        Add(cmd, "@DaysSupply", input.DaysSupply);
        Add(cmd, "@Quantity", input.Quantity);
        Add(cmd, "@UnitID", input.UnitId);
        Add(cmd, "@Instructions", input.Instructions);
        Add(cmd, "@Notes", input.Notes);
        var id = Convert.ToInt64(await cmd.ExecuteScalarAsync());
        return Results.Ok(new { success = true, message = "تمت إضافة دواء إلى الشنطة", data = new { medicationBagItemId = id } });
    }


    private static async Task<IResult> PrepareMedicationBagAsync(HttpContext ctx, Db db, long id, MedicationBagPrepareInput input)
    {
        if (!ctx.User.HasPermission("PHARMACY.BAG.PREPARE") && !ctx.User.HasPermission("PHARMACY.MANAGE")) return PermissionExtensions.ForbiddenArabic();
        await using var conn = db.CreateConnection();
        await conn.OpenAsync();
        await using var tx = await conn.BeginTransactionAsync();
        try
        {
            var status = await ScalarAsync<string?>(conn, (SqlTransaction)tx, @"
SELECT s.StatusCode
FROM pharmacy.MonthlyMedicationBags b
INNER JOIN ref.MedicationBagStatuses s ON s.MedicationBagStatusID=b.MedicationBagStatusID
WHERE b.MedicationBagID=@ID;", id);
            if (status is null) throw new InvalidOperationException("شنطة الدواء غير موجودة");
            if (status.Equals("DISPENSED", StringComparison.OrdinalIgnoreCase) || status.Equals("DELIVERED", StringComparison.OrdinalIgnoreCase) || status.Equals("CANCELLED", StringComparison.OrdinalIgnoreCase))
                throw new InvalidOperationException("لا يمكن تجهيز شنطة تم تسليمها أو إلغاؤها.");

            var items = await QueryRowsByIdAsync(conn, (SqlTransaction)tx, @"
SELECT MedicationBagItemID, InventoryItemID, InventoryLocationID, InventoryBatchID, Quantity, UnitID, Notes
FROM pharmacy.MonthlyMedicationBagItems
WHERE MedicationBagID=@ID AND InventoryItemID IS NOT NULL AND Quantity > 0;", id);
            if (items.Count == 0) throw new InvalidOperationException("لا توجد أصناف مخزنية داخل الشنطة لتجهيزها.");
            var pharmacyLocation = await StockLedger.PharmacyLocationAsync(conn, (SqlTransaction)tx);

            foreach (var row in items)
            {
                var lineId = Convert.ToInt64(row["medicationBagItemID"]);
                var itemId = Convert.ToInt32(row["inventoryItemID"]);
                var locationId = pharmacyLocation;
                var qty = Convert.ToDecimal(row["quantity"]);
                await StockLedger.LockAsync(conn, (SqlTransaction)tx, itemId, locationId);
                // Checks the free usable balance of the pharmacy (FEFO across batches, expired and other bags' reservations
                // excluded). Once the bag is PREPARED its quantity stays reserved until delivery.
                var takes = await StockLedger.TakeAsync(conn, (SqlTransaction)tx, itemId, locationId, null, qty, id);
                long? batchId = takes[0].BatchId;
                var unitCost = takes[0].UnitCost;

                await using var lineUpdate = conn.CreateCommand();
                lineUpdate.Transaction = (SqlTransaction)tx;
                lineUpdate.CommandText = @"
UPDATE bi
SET InventoryLocationID=@LocationID,
    InventoryBatchID=@BatchID,
    UnitCost=COALESCE(@UnitCost, bi.UnitCost),
    BatchNoSnapshot=b.BatchNo,
    LotNoSnapshot=b.LotNo,
    ExpiryDateSnapshot=b.ExpiryDate,
    IsPrepared=1,
    PreparedAt=SYSDATETIME()
FROM pharmacy.MonthlyMedicationBagItems bi
LEFT JOIN inventory.InventoryBatches b ON b.InventoryBatchID=@BatchID
WHERE bi.MedicationBagItemID=@LineID;";
                Add(lineUpdate, "@LocationID", locationId);
                Add(lineUpdate, "@BatchID", batchId);
                Add(lineUpdate, "@UnitCost", unitCost);
                Add(lineUpdate, "@LineID", lineId);
                await lineUpdate.ExecuteNonQueryAsync();
            }

            await using var cmd = conn.CreateCommand();
            cmd.Transaction = (SqlTransaction)tx;
            cmd.CommandText = @"
UPDATE pharmacy.MonthlyMedicationBags
SET MedicationBagStatusID = ISNULL((SELECT TOP 1 MedicationBagStatusID FROM ref.MedicationBagStatuses WHERE StatusCode IN (N'READY', N'PREPARED') ORDER BY MedicationBagStatusID), MedicationBagStatusID),
    PreparedByUserID = @UserID,
    PreparedAt = SYSDATETIME(),
    BagTotalCost = (SELECT SUM(Quantity * ISNULL(UnitCost,0)) FROM pharmacy.MonthlyMedicationBagItems WHERE MedicationBagID=@BagID)
WHERE MedicationBagID = @BagID;";
            Add(cmd, "@BagID", id);
            Add(cmd, "@UserID", GetUserId(ctx));
            await cmd.ExecuteNonQueryAsync();
            await AuditWriter.WriteAsync(conn, ctx, "PREPARE_MEDICATION_BAG", "pharmacy.MonthlyMedicationBags", id.ToString(), null, input.Notes, (SqlTransaction)tx);
            await tx.CommitAsync();
            return Results.Ok(new { success = true, message = "تم تجهيز شنطة الدواء وأصبحت جاهزة للاستلام" });
        }
        catch (InvalidOperationException ex)
        {
            await tx.RollbackAsync();
            return Results.BadRequest(new { success = false, message = ex.Message });
        }
        catch
        {
            await tx.RollbackAsync();
            throw;
        }
    }

    private static async Task<IResult> DeliverMedicationBagAsync(HttpContext ctx, Db db, long id, MedicationBagDeliverInput input)
    {
        if (!ctx.User.HasPermission("PHARMACY.BAG.DELIVER") && !ctx.User.HasPermission("PHARMACY.MANAGE")) return PermissionExtensions.ForbiddenArabic();
        await using var conn = db.CreateConnection();
        await conn.OpenAsync();
        await using var tx = await conn.BeginTransactionAsync();
        try
        {
            await using var header = conn.CreateCommand();
            header.Transaction = (SqlTransaction)tx;
            header.CommandText = @"
SELECT TOP 1 b.PatientID, b.PrescribedByStaffID, p.CurrentTreatmentGroupID, s.StatusCode
FROM pharmacy.MonthlyMedicationBags b
INNER JOIN core.Patients p ON p.PatientID = b.PatientID
INNER JOIN ref.MedicationBagStatuses s ON s.MedicationBagStatusID=b.MedicationBagStatusID
WHERE b.MedicationBagID = @BagID
GROUP BY b.PatientID, b.PrescribedByStaffID, p.CurrentTreatmentGroupID, s.StatusCode;";
            Add(header, "@BagID", id);
            var rows = await ReadRowsAsync(header);
            var bag = rows.FirstOrDefault();
            if (bag is null) return Results.NotFound(new { success = false, message = "شنطة الدواء غير موجودة" });
            var statusCode = Convert.ToString(bag["statusCode"]) ?? "";
            if (!statusCode.Equals("PREPARED", StringComparison.OrdinalIgnoreCase) && !statusCode.Equals("READY", StringComparison.OrdinalIgnoreCase))
                throw new InvalidOperationException("يجب تجهيز الشنطة والتأكد من الرصيد قبل التسليم.");

            await using var itemsCmd = conn.CreateCommand();
            itemsCmd.Transaction = (SqlTransaction)tx;
            itemsCmd.CommandText = @"
SELECT InventoryItemID, InventoryLocationID, Quantity, UnitID, DoseText, Notes
FROM pharmacy.MonthlyMedicationBagItems
WHERE MedicationBagID = @BagID AND InventoryItemID IS NOT NULL AND Quantity > 0;";
            Add(itemsCmd, "@BagID", id);
            var itemRows = await ReadRowsAsync(itemsCmd);
            if (itemRows.Count == 0) throw new InvalidOperationException("لا توجد أصناف مخزنية داخل الشنطة.");
            if (itemRows.Any(r => r["inventoryLocationID"] is null || Convert.ToInt32(r["inventoryLocationID"]) <= 0))
                throw new InvalidOperationException("يجب تجهيز الشنطة وتحديد المخزن على كل صنف قبل التسليم.");

            var issueIds = new List<long>();
            var issueNos = new List<string>();
            foreach (var group in itemRows.GroupBy(r => Convert.ToInt32(r["inventoryLocationID"])))
            {
                var issueItems = group.Select(r => new IssueVoucherItemInput(
                    Convert.ToInt32(r["inventoryItemID"]),
                    null,
                    Convert.ToString(r["doseText"]),
                    Convert.ToDecimal(r["quantity"]),
                    r["unitID"] is null ? null : Convert.ToInt32(r["unitID"]),
                    null,
                    Convert.ToString(r["notes"]))).ToArray();

                var issueInput = new IssueVoucherInput(
                    "MEDICATION_BAG",
                    Convert.ToInt32(bag["patientID"]),
                    null,
                    bag["prescribedByStaffID"] is null ? null : Convert.ToInt32(bag["prescribedByStaffID"]),
                    bag["currentTreatmentGroupID"] is null ? null : Convert.ToInt32(bag["currentTreatmentGroupID"]),
                    group.Key,
                    $"صرف شنطة دواء رقم {id}",
                    issueItems);
                var issueNo = await Numbering.NextAsync(conn, "ISSUE_VOUCHER", (SqlTransaction)tx);
                var issueId = await CreateIssueVoucherDraftCoreAsync(conn, (SqlTransaction)tx, ctx, issueInput, issueNo, "MEDICATION_BAG", id);
                await ApproveIssueVoucherCoreAsync(conn, (SqlTransaction)tx, ctx, issueId, input.Notes);
                issueIds.Add(issueId);
                issueNos.Add(issueNo);

                await using var updateItems = conn.CreateCommand();
                updateItems.Transaction = (SqlTransaction)tx;
                updateItems.CommandText = @"
UPDATE bi
SET InventoryBatchID = ii.InventoryBatchID,
    UnitCost = ii.UnitCost,
    StockMovementID = ii.StockMovementID,
    BatchNoSnapshot = ii.BatchNoSnapshot,
    LotNoSnapshot = ii.LotNoSnapshot,
    ExpiryDateSnapshot = ii.ExpiryDateSnapshot
FROM pharmacy.MonthlyMedicationBagItems bi
INNER JOIN inventory.IssueVoucherItems ii ON ii.IssueVoucherID = @IssueID AND ii.InventoryItemID = bi.InventoryItemID
WHERE bi.MedicationBagID = @BagID
  AND bi.InventoryLocationID = @LocationID;";
                Add(updateItems, "@IssueID", issueId);
                Add(updateItems, "@BagID", id);
                Add(updateItems, "@LocationID", group.Key);
                await updateItems.ExecuteNonQueryAsync();
            }

            await using var update = conn.CreateCommand();
            update.Transaction = (SqlTransaction)tx;
            update.CommandText = @"
UPDATE pharmacy.MonthlyMedicationBags
SET MedicationBagStatusID = ISNULL((SELECT TOP 1 MedicationBagStatusID FROM ref.MedicationBagStatuses WHERE StatusCode IN (N'DISPENSED', N'DELIVERED') ORDER BY MedicationBagStatusID), MedicationBagStatusID),
    DispensedByUserID = @UserID,
    DispensedAt = COALESCE(@DispensedAt, SYSDATETIME()),
    CurrentDispenseDate = CONVERT(date, COALESCE(@DispensedAt, SYSDATETIME())),
    NextPickupDate = DATEADD(month, 1, CONVERT(date, COALESCE(@DispensedAt, SYSDATETIME()))),
    ExpectedPickupDate = DATEADD(month, 1, CONVERT(date, COALESCE(@DispensedAt, SYSDATETIME()))),
    ReceivedByName = @ReceivedByName,
    ReceiverRelationship = @ReceiverRelationship,
    ReceiverMobileNo = @ReceiverMobileNo,
    IssueVoucherID = @IssueID,
    BagTotalCost = (SELECT SUM(Quantity * ISNULL(UnitCost,0)) FROM pharmacy.MonthlyMedicationBagItems WHERE MedicationBagID=@BagID),
    Notes = COALESCE(@Notes, Notes)
WHERE MedicationBagID=@BagID;";
            Add(update, "@UserID", GetUserId(ctx));
            Add(update, "@DispensedAt", input.DispensedAt);
            Add(update, "@ReceivedByName", input.ReceivedByName);
            Add(update, "@ReceiverRelationship", input.ReceiverRelationship);
            Add(update, "@ReceiverMobileNo", input.ReceiverMobileNo);
            Add(update, "@IssueID", issueIds.FirstOrDefault());
            Add(update, "@BagID", id);
            Add(update, "@Notes", input.Notes);
            await update.ExecuteNonQueryAsync();

            var voucherNotes = string.Join(",", issueNos);
            await AuditWriter.WriteAsync(conn, ctx, "DELIVER_MEDICATION_BAG", "pharmacy.MonthlyMedicationBags", id.ToString(), null, voucherNotes, (SqlTransaction)tx);
            await tx.CommitAsync();
            return Results.Ok(new { success = true, message = "تم تسليم شنطة الدواء وخصم الأصناف من المخزون", data = new { issueVoucherIds = issueIds, issueNos } });
        }
        catch (InvalidOperationException ex)
        {
            await tx.RollbackAsync();
            return Results.BadRequest(new { success = false, message = ex.Message });
        }
        catch
        {
            await tx.RollbackAsync();
            throw;
        }
    }

    private static async Task<IResult> GetMedicationBagReceiptAsync(HttpContext ctx, Db db, long id)
    {
        if (!ctx.User.HasPermission("PHARMACY.BAG.PRINT") && !ctx.User.HasPermission("PHARMACY.VIEW")) return PermissionExtensions.ForbiddenArabic();
        await using var conn = db.CreateConnection();
        await conn.OpenAsync();
        await using var print = conn.CreateCommand();
        print.CommandText = "UPDATE pharmacy.MonthlyMedicationBags SET PickupPrintCount = PickupPrintCount + 1, PickupPrintedAt = SYSDATETIME() WHERE MedicationBagID=@ID;";
        Add(print, "@ID", id);
        await print.ExecuteNonQueryAsync();
        return await GetMedicationBagDetailsAsync(ctx, db, id);
    }
    private static async Task<IResult> GetInfectionDashboardAsync(HttpContext ctx, Db db)
    {
        if (!ctx.User.HasPermission("INFECTION.VIEW")) return PermissionExtensions.ForbiddenArabic();
        await using var conn = db.CreateConnection();
        await conn.OpenAsync();
        return Results.Ok(new
        {
            success = true,
            data = new
            {
                byType = await QueryRowsAsync(conn, @"
SELECT it.InfectionNameAr, COUNT(DISTINCT ds.PatientID) AS PatientCount
FROM dialysis.DialysisSessions ds
INNER JOIN ref.InfectionTypes it ON it.InfectionTypeID = ds.InfectionTypeID
WHERE ds.SessionDate >= DATEADD(day, -30, CONVERT(date, GETDATE()))
GROUP BY it.InfectionNameAr
ORDER BY PatientCount DESC", null),
                screenings = await QueryRowsAsync(conn, @"
SELECT TOP 80 s.InfectionScreeningID, p.FullNameAr, p.MedicalRecordNo, s.ScreeningDate, s.HIVResult, s.HCVResult, s.HBVResult, s.Notes
FROM infection.InfectionScreenings s
INNER JOIN core.Patients p ON p.PatientID = s.PatientID
ORDER BY s.ScreeningDate DESC, s.InfectionScreeningID DESC", null)
            }
        });
    }

    private static async Task<IResult> CreateInfectionScreeningAsync(HttpContext ctx, Db db, InfectionScreeningInput input)
    {
        if (!ctx.User.HasPermission("INFECTION.MANAGE")) return PermissionExtensions.ForbiddenArabic();
        await using var conn = db.CreateConnection();
        await conn.OpenAsync();
        await using var tx = await conn.BeginTransactionAsync();
        await using var cmd = conn.CreateCommand();
        cmd.Transaction = (SqlTransaction)tx;
        cmd.CommandText = @"
INSERT INTO infection.InfectionScreenings
(PatientID, ScreeningDate, HIVResult, HCVResult, HBVResult, Notes, EnteredByUserID, SourceType, LabOrderID, LabResultID)
OUTPUT INSERTED.InfectionScreeningID
VALUES (@PatientID, @ScreeningDate, @HIVResult, @HCVResult, @HBVResult, @Notes, @UserID, @SourceType, @LabOrderID, @LabResultID);";
        Add(cmd, "@PatientID", input.PatientId);
        Add(cmd, "@ScreeningDate", input.ScreeningDate == default ? DateTime.Today : input.ScreeningDate);
        Add(cmd, "@HIVResult", input.HivResult);
        Add(cmd, "@HCVResult", input.HcvResult);
        Add(cmd, "@HBVResult", input.HbvResult);
        Add(cmd, "@Notes", input.Notes);
        Add(cmd, "@UserID", GetUserId(ctx));
        Add(cmd, "@SourceType", input.SourceType ?? "MANUAL");
        Add(cmd, "@LabOrderID", input.LabOrderId);
        Add(cmd, "@LabResultID", input.LabResultId);
        var id = Convert.ToInt64(await cmd.ExecuteScalarAsync());
        await UpdatePatientInfectionFromScreeningAsync(conn, (SqlTransaction)tx, ctx, input, id);
        await tx.CommitAsync();
        return Results.Ok(new { success = true, message = "تم حفظ فحص العدوى", data = new { infectionScreeningId = id } });
    }

    private static async Task<IResult> GetExecutiveReportAsync(HttpContext ctx, Db db)
    {
        if (!ctx.User.HasPermission("REPORT.VIEW")) return PermissionExtensions.ForbiddenArabic();
        await using var conn = db.CreateConnection();
        await conn.OpenAsync();
        return Results.Ok(new
        {
            success = true,
            data = new
            {
                population = await QueryRowsAsync(conn, @"
SELECT g.GenderNameAr, COUNT(*) AS PatientCount
FROM core.Patients p INNER JOIN ref.Genders g ON g.GenderID = p.GenderID
WHERE p.PatientStatusID <> 2
GROUP BY g.GenderNameAr", null),
                sessionMonthly = await QueryRowsAsync(conn, @"
SELECT YEAR(SessionDate) AS SessionYear, MONTH(SessionDate) AS SessionMonth, COUNT(*) AS SessionCount
FROM dialysis.DialysisSessions
WHERE SessionDate >= DATEADD(month, -12, CONVERT(date, GETDATE())) AND SessionStatusID <> 4
GROUP BY YEAR(SessionDate), MONTH(SessionDate)
ORDER BY SessionYear DESC, SessionMonth DESC", null),
                pharmacyCost = await QueryRowsAsync(conn, @"
SELECT TOP 20 i.ItemNameAr, SUM(sm.QuantityOut) AS QuantityOut, SUM(sm.QuantityOut * ISNULL(sm.UnitCost, 0)) AS TotalCost
FROM inventory.StockMovements sm
INNER JOIN inventory.InventoryItems i ON i.InventoryItemID = sm.InventoryItemID
WHERE sm.QuantityOut > 0 AND sm.MovementDate >= DATEADD(month, -12, GETDATE())
GROUP BY i.ItemNameAr
ORDER BY TotalCost DESC", null),
                labCritical = await QueryRowsAsync(conn, @"
SELECT TOP 20 lt.TestNameAr, COUNT(*) AS CriticalCount
FROM lab.LabResults r
INNER JOIN ref.LabTests lt ON lt.LabTestID = r.LabTestID
WHERE r.IsCritical = 1 AND r.ResultDate >= DATEADD(month, -12, CONVERT(date, GETDATE()))
GROUP BY lt.TestNameAr
ORDER BY CriticalCount DESC", null)
            }
        });
    }

    private static async Task<IResult> GetDoctorsActiveAsync(HttpContext ctx, Db db)
    {
        if (!ctx.User.HasPermission("MANAGEMENT.DOCTORS") && !ctx.User.HasPermission("REPORT.VIEW")) return PermissionExtensions.ForbiddenArabic();
        await using var conn = db.CreateConnection();
        await conn.OpenAsync();
        await using var cmd = conn.CreateCommand();
        cmd.CommandText = @"
SELECT d.StaffID, d.FullNameAr AS DoctorName,
       COUNT(DISTINCT p.PatientID) AS PatientCount,
       COUNT(DISTINCT CASE WHEN ds.SessionStatusID IN (2,6,7) THEN ds.DialysisSessionID END) AS ActiveSessions,
       (SELECT COUNT(DISTINCT ab.PatientID)
          FROM (" + ReportingSql.Absences + @") ab
          INNER JOIN core.Patients ap ON ap.PatientID = ab.PatientID AND ap.PatientStatusID = 1
          INNER JOIN dialysis.TreatmentGroups atg ON atg.TreatmentGroupID = ap.CurrentTreatmentGroupID AND atg.IsActive = 1
          WHERE atg.SupervisingDoctorID = d.StaffID
            AND ab.AbsenceDate >= DATEADD(day, -30, CONVERT(date, GETDATE()))) AS AbsentPatients,
       COUNT(DISTINCT lo.LabOrderID) AS LabOrders,
       COUNT(DISTINCT CASE WHEN lr.IsCritical = 1 THEN lr.LabResultID END) AS CriticalLabs,
       COUNT(DISTINCT CASE WHEN ds.SessionStatusID = 8 THEN ds.DialysisSessionID END) AS ApprovedSessions,
       COUNT(DISTINCT CASE WHEN ds.SessionStatusID IN (2,6,7) THEN ds.DialysisSessionID END) AS OpenSessions
FROM core.Staff d
LEFT JOIN dialysis.TreatmentGroups tg ON tg.SupervisingDoctorID = d.StaffID AND tg.IsActive = 1
LEFT JOIN core.Patients p ON p.CurrentTreatmentGroupID = tg.TreatmentGroupID AND p.PatientStatusID = 1
LEFT JOIN dialysis.DialysisSessions ds ON ds.PatientID = p.PatientID AND ds.SessionDate >= DATEADD(day, -30, CONVERT(date, GETDATE()))
LEFT JOIN lab.LabOrders lo ON lo.DialysisSessionID = ds.DialysisSessionID AND lo.OrderStatus NOT IN (N'CANCELLED')
LEFT JOIN lab.LabResults lr ON lr.LabOrderID = lo.LabOrderID
WHERE d.IsActive = 1 AND d.IsDoctor = 1
GROUP BY d.StaffID, d.FullNameAr
ORDER BY PatientCount DESC, DoctorName;";
        return Results.Ok(new { success = true, data = await ReadRowsAsync(cmd) });
    }

    private static async Task<IResult> GetArchiveDocumentsAsync(HttpContext ctx, Db db, string? search)
    {
        if (!ctx.User.HasPermission("PATIENT.ARCHIVE") && !ctx.User.HasPermission("ARCHIVE.OPEN")) return PermissionExtensions.ForbiddenArabic();
        await using var conn = db.CreateConnection();
        await conn.OpenAsync();
        await using var cmd = conn.CreateCommand();
        cmd.CommandText = @"
SELECT TOP 200 d.PatientDocumentID, d.DocumentCode, p.FullNameAr, p.MedicalRecordNo, d.DocumentTitle, d.DocumentType,
       COALESCE(d.PhysicalFilePath, d.FilePath) AS FilePath, d.OriginalFileName, d.FileExtension, d.DocumentDate, d.UploadedAt, d.SearchKeywords, d.IsLegalConsent, d.SignedByPatient
FROM core.PatientDocuments d
INNER JOIN core.Patients p ON p.PatientID = d.PatientID
WHERE d.IsDeleted = 0
  AND (@Search IS NULL OR p.FullNameAr LIKE @Like OR p.MedicalRecordNo LIKE @Like OR d.DocumentTitle LIKE @Like OR d.SearchKeywords LIKE @Like OR d.DocumentCode LIKE @Like)
ORDER BY d.UploadedAt DESC;";
        Add(cmd, "@Search", string.IsNullOrWhiteSpace(search) ? null : search.Trim());
        Add(cmd, "@Like", $"%{search?.Trim()}%");
        return Results.Ok(new { success = true, data = await ReadRowsAsync(cmd) });
    }

    private static async Task<IResult> CreateArchiveDocumentAsync(HttpContext ctx, Db db, ArchiveDocumentInput input)
    {
        if (!ctx.User.HasPermission("ARCHIVE.UPLOAD") && !ctx.User.HasPermission("PATIENT.ARCHIVE")) return PermissionExtensions.ForbiddenArabic();
        await using var conn = db.CreateConnection();
        await conn.OpenAsync();
        var documentCode = await Numbering.NextAsync(conn, "DOCUMENT");
        var archiveRoot = await ScalarAsync<string?>(conn, null, "SELECT TOP 1 ArchivePath FROM dbo.Tools WHERE ToolID=1", null) ?? @"D:\MySystems\NephroCare System\Archive";
        var patientFileNo = await ScalarAsync<string?>(conn, null, "SELECT MedicalRecordNo FROM core.Patients WHERE PatientID=@ID", input.PatientId) ?? input.PatientId.ToString();
        var documentType = string.IsNullOrWhiteSpace(input.DocumentType) ? "MEDICAL_REPORT" : input.DocumentType.Trim();
        var folder = ArchivePaths.Under(archiveRoot, "Patients", SanitizePathPart(patientFileNo), DateTime.Today.Year.ToString(), SanitizePathPart(documentType));
        Directory.CreateDirectory(folder);
        var originalFileName = string.IsNullOrWhiteSpace(input.OriginalFileName) ? $"{documentCode}.txt" : input.OriginalFileName.Trim();
        var extension = ArchivePaths.AllowedExtension(originalFileName) ?? ArchivePaths.AllowedExtension("x" + input.FileExtension) ?? ".txt";
        // The client-supplied FilePath is ignored on purpose: the server always decides where files live.
        var physicalPath = Path.Combine(folder, $"{documentCode}{extension}");

        await using var cmd = conn.CreateCommand();
        cmd.CommandText = @"
INSERT INTO core.PatientDocuments
(PatientID, DocumentCode, DocumentTitle, DocumentType, FilePath, PhysicalFilePath, OriginalFileName, FileExtension, RelatedEntityName, RelatedEntityID, DocumentDate, SearchKeywords, IsLegalConsent, SignedByPatient, UploadedByUserID)
OUTPUT INSERTED.PatientDocumentID
VALUES (@PatientID, @DocumentCode, @DocumentTitle, @DocumentType, @FilePath, @PhysicalFilePath, @OriginalFileName, @FileExtension, @RelatedEntityName, @RelatedEntityID, @DocumentDate, @SearchKeywords, @IsLegalConsent, @SignedByPatient, @UserID);";
        Add(cmd, "@PatientID", input.PatientId);
        Add(cmd, "@DocumentCode", documentCode);
        Add(cmd, "@DocumentTitle", input.DocumentTitle);
        Add(cmd, "@DocumentType", documentType);
        Add(cmd, "@FilePath", physicalPath);
        Add(cmd, "@PhysicalFilePath", physicalPath);
        Add(cmd, "@OriginalFileName", originalFileName);
        Add(cmd, "@FileExtension", extension);
        Add(cmd, "@RelatedEntityName", input.RelatedEntityName);
        Add(cmd, "@RelatedEntityID", input.RelatedEntityId);
        Add(cmd, "@DocumentDate", input.DocumentDate);
        Add(cmd, "@SearchKeywords", input.SearchKeywords);
        Add(cmd, "@IsLegalConsent", input.IsLegalConsent);
        Add(cmd, "@SignedByPatient", input.SignedByPatient);
        Add(cmd, "@UserID", GetUserId(ctx));
        var id = Convert.ToInt32(await cmd.ExecuteScalarAsync());
        await AuditWriter.WriteAsync(conn, ctx, "ARCHIVE_DOCUMENT", "core.PatientDocuments", id.ToString(), null, physicalPath);
        return Results.Ok(new { success = true, message = "تمت أرشفة المستند في المسار المنظم", data = new { patientDocumentId = id, documentCode, physicalPath } });
    }
    private static async Task<IResult> UploadArchiveDocumentAsync(HttpContext ctx, Db db)
    {
        if (!ctx.User.HasPermission("ARCHIVE.UPLOAD") && !ctx.User.HasPermission("PATIENT.ARCHIVE"))
            return PermissionExtensions.ForbiddenArabic();
        if (!ctx.Request.HasFormContentType)
            return Results.BadRequest(new { success = false, message = "يجب إرسال الملف بصيغة multipart/form-data" });

        var form = await ctx.Request.ReadFormAsync();
        if (!int.TryParse(form["patientId"], out var patientId) || patientId <= 0)
            return Results.BadRequest(new { success = false, message = "يجب اختيار المريض قبل رفع المستند" });

        var file = form.Files.GetFile("file");
        if (file is null || file.Length == 0)
            return Results.BadRequest(new { success = false, message = "اختيار الملف مطلوب" });
        if (file.Length > ArchivePaths.MaxUploadBytes)
            return Results.BadRequest(new { success = false, message = "حجم الملف أكبر من الحد المسموح (25 ميجابايت)" });

        await using var conn = db.CreateConnection();
        await conn.OpenAsync();

        var patient = await LoadPatientArchiveInfoAsync(conn, patientId);
        if (patient.Count == 0)
            return Results.NotFound(new { success = false, message = "المريض غير موجود" });

        var archiveRoot = await ScalarAsync<string?>(conn, null, "SELECT TOP 1 ArchivePath FROM dbo.Tools ORDER BY ToolID", null);
        if (string.IsNullOrWhiteSpace(archiveRoot))
            return Results.BadRequest(new { success = false, message = "مسار الأرشفة غير محدد في جدول Tools.ArchivePath" });

        var documentCode = await Numbering.NextAsync(conn, "DOCUMENT");
        var patientFileNo = Convert.ToString(patient["medicalRecordNo"]) ?? patientId.ToString();
        var patientName = Convert.ToString(patient["fullNameAr"]) ?? "";
        var documentType = string.IsNullOrWhiteSpace(form["documentType"]) ? "مستندات المريض" : Convert.ToString(form["documentType"])!.Trim();
        var title = string.IsNullOrWhiteSpace(form["documentTitle"]) ? Path.GetFileNameWithoutExtension(file.FileName) : Convert.ToString(form["documentTitle"])!.Trim();
        var extension = Path.GetExtension(file.FileName).ToLowerInvariant();
        var allowedExtensions = new HashSet<string>(StringComparer.OrdinalIgnoreCase)
        {
            ".pdf", ".png", ".jpg", ".jpeg", ".bmp", ".tif", ".tiff", ".doc", ".docx", ".xls", ".xlsx", ".txt", ".dcm"
        };
        if (string.IsNullOrWhiteSpace(extension) || !allowedExtensions.Contains(extension))
            return Results.BadRequest(new { success = false, message = "صيغة الملف غير مدعومة. يرجى اختيار ملف PDF أو صورة أو مستند طبي." });
        var folder = ArchivePaths.Under(archiveRoot, "Patients", SanitizePathPart(patientFileNo), DateTime.Today.Year.ToString(), SanitizePathPart(documentType));
        Directory.CreateDirectory(folder);

        var physicalPath = Path.Combine(folder, $"{documentCode}{extension}");
        await using (var stream = File.Create(physicalPath))
        {
            await file.CopyToAsync(stream);
        }

        await using var cmd = conn.CreateCommand();
        cmd.CommandText = @"
INSERT INTO core.PatientDocuments
(PatientID, DocumentCode, DocumentTitle, DocumentType, FilePath, FileSizeBytes, UploadedByUserID,
 DocumentDate, SearchKeywords, IsLegalConsent, SignedByPatient, OriginalFileName, FileExtension, PhysicalFilePath)
OUTPUT INSERTED.PatientDocumentID
VALUES (@PatientID, @DocumentCode, @DocumentTitle, @DocumentType, @FilePath, @FileSizeBytes, @UserID,
        CONVERT(date, GETDATE()), @SearchKeywords, @IsLegalConsent, @SignedByPatient, @OriginalFileName, @FileExtension, @PhysicalFilePath);";
        Add(cmd, "@PatientID", patientId);
        Add(cmd, "@DocumentCode", documentCode);
        Add(cmd, "@DocumentTitle", title);
        Add(cmd, "@DocumentType", documentType);
        Add(cmd, "@FilePath", physicalPath);
        Add(cmd, "@FileSizeBytes", file.Length);
        Add(cmd, "@UserID", GetUserId(ctx));
        Add(cmd, "@SearchKeywords", $"{patientFileNo} {patientName} {documentType} {title}");
        Add(cmd, "@IsLegalConsent", ToBool(form["isLegalConsent"]));
        Add(cmd, "@SignedByPatient", ToBool(form["signedByPatient"]));
        Add(cmd, "@OriginalFileName", file.FileName);
        Add(cmd, "@FileExtension", extension);
        Add(cmd, "@PhysicalFilePath", physicalPath);
        var id = Convert.ToInt32(await cmd.ExecuteScalarAsync());
        await AuditWriter.WriteAsync(conn, ctx, "UPLOAD_ARCHIVE_DOCUMENT", "core.PatientDocuments", id.ToString(), null, physicalPath);
        return Results.Ok(new { success = true, message = "تم رفع المستند وأرشفته داخل ملف المريض", data = new { patientDocumentId = id, documentCode, physicalPath } });
    }

    private static async Task<Dictionary<string, object?>> LoadPatientArchiveInfoAsync(SqlConnection conn, int patientId)
    {
        await using var cmd = conn.CreateCommand();
        cmd.CommandText = "SELECT MedicalRecordNo, FullNameAr FROM core.Patients WHERE PatientID=@PatientID;";
        Add(cmd, "@PatientID", patientId);
        var rows = await ReadRowsAsync(cmd);
        return rows.FirstOrDefault() ?? [];
    }

    private static bool ToBool(string? value)
        => bool.TryParse(value, out var parsed) && parsed;

    private static async Task UpdatePatientInfectionFromScreeningAsync(SqlConnection conn, SqlTransaction tx, HttpContext ctx, InfectionScreeningInput input, long screeningId)
    {
        static bool IsPositive(string? value) =>
            !string.IsNullOrWhiteSpace(value) &&
            (value.Contains("POS", StringComparison.OrdinalIgnoreCase) || value.Contains("موجب", StringComparison.OrdinalIgnoreCase) || value.Contains("+", StringComparison.OrdinalIgnoreCase));

        var code = IsPositive(input.HivResult) ? "HIV_POSITIVE"
            : IsPositive(input.HbvResult) ? "HBV_POSITIVE"
            : IsPositive(input.HcvResult) ? "HCV_POSITIVE"
            : "NEGATIVE";

        await using var find = conn.CreateCommand();
        find.Transaction = tx;
        find.CommandText = "SELECT TOP 1 InfectionTypeID FROM ref.InfectionTypes WHERE InfectionCode=@Code;";
        Add(find, "@Code", code);
        var infectionTypeId = Convert.ToByte(await find.ExecuteScalarAsync() ?? 1);

        await using var update = conn.CreateCommand();
        update.Transaction = tx;
        update.CommandText = "UPDATE core.Patients SET CurrentInfectionTypeID=@TypeID WHERE PatientID=@PatientID;";
        Add(update, "@TypeID", infectionTypeId);
        Add(update, "@PatientID", input.PatientId);
        await update.ExecuteNonQueryAsync();

        await using var history = conn.CreateCommand();
        history.Transaction = tx;
        history.CommandText = @"
INSERT INTO infection.PatientInfectionHistory
(PatientID, InfectionTypeID, EffectiveFrom, SourceType, SourceTable, SourceRecordID, LabOrderID, LabResultID, ResultText, ChangeReason, ApprovedByStaffID, CreatedByUserID)
VALUES (@PatientID, @TypeID, SYSDATETIME(), @SourceType, N'infection.InfectionScreenings', @ScreeningID, @LabOrderID, @LabResultID, @ResultText, @Reason, @ApprovedByStaffID, @UserID);";
        Add(history, "@PatientID", input.PatientId);
        Add(history, "@TypeID", infectionTypeId);
        Add(history, "@SourceType", input.SourceType ?? "MANUAL");
        Add(history, "@ScreeningID", screeningId);
        Add(history, "@LabOrderID", input.LabOrderId);
        Add(history, "@LabResultID", input.LabResultId);
        Add(history, "@ResultText", $"HIV={input.HivResult}; HBV={input.HbvResult}; HCV={input.HcvResult}");
        Add(history, "@Reason", input.Notes);
        Add(history, "@ApprovedByStaffID", input.ApprovedByStaffId);
        Add(history, "@UserID", GetUserId(ctx));
        await history.ExecuteNonQueryAsync();

        await AuditWriter.WriteAsync(conn, ctx, "CHANGE_INFECTION_STATUS", "core.Patients", input.PatientId.ToString(), null, code, tx);
    }

    private static async Task<IResult> GetPatientFullFileAsync(HttpContext ctx, Db db, int patientId, DateOnly? from, DateOnly? to)
    {
        if (!ctx.User.HasPermission("PATIENT.PRINT_FULL") && !ctx.User.HasPermission("EMR.VIEW")) return PermissionExtensions.ForbiddenArabic();
        var fromDate = (from ?? DateOnly.FromDateTime(DateTime.Today.AddYears(-20))).ToDateTime(TimeOnly.MinValue);
        var toDate = (to ?? DateOnly.FromDateTime(DateTime.Today)).ToDateTime(TimeOnly.MaxValue);
        await using var conn = db.CreateConnection();
        await conn.OpenAsync();
        await AuditWriter.WriteAsync(conn, ctx, "PRINT_PATIENT_FULL_FILE", "core.Patients", patientId.ToString(), null, $"{fromDate:yyyy-MM-dd}..{toDate:yyyy-MM-dd}");
        return Results.Ok(new
        {
            success = true,
            data = new
            {
                patient = await QueryRowsAsync(conn, @"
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
WHERE p.PatientID=@PatientID", patientId),
                sessions = await QueryRowsAsync(conn, @"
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
ORDER BY ds.SessionDate DESC", patientId, fromDate, toDate),
                inventory = await QueryRowsAsync(conn, @"
SELECT v.IssueVoucherNo, v.IssueTypeCode, v.IssueDate, ds.SessionNo, doc.FullNameAr AS DoctorName, i.ItemCode, i.ItemNameAr, vi.Quantity, u.UnitNameAr
FROM inventory.IssueVouchers v
INNER JOIN inventory.IssueVoucherItems vi ON vi.IssueVoucherID=v.IssueVoucherID
INNER JOIN inventory.InventoryItems i ON i.InventoryItemID=vi.InventoryItemID
LEFT JOIN ref.UnitsOfMeasure u ON u.UnitID=vi.UnitID
LEFT JOIN dialysis.DialysisSessions ds ON ds.DialysisSessionID=v.DialysisSessionID
LEFT JOIN core.Staff doc ON doc.StaffID=v.DoctorStaffID
WHERE v.PatientID=@PatientID AND v.IssueDate BETWEEN @From AND @To AND v.IssueStatus=N'APPROVED'
ORDER BY v.IssueDate DESC", patientId, fromDate, toDate),
                bags = await QueryRowsAsync(conn, @"
SELECT b.BagNo, b.CurrentDispenseDate, COALESCE(b.NextPickupDate,b.ExpectedPickupDate) AS NextPickupDate, s.StatusNameAr, i.ItemNameAr, bi.Quantity, u.UnitNameAr
FROM pharmacy.MonthlyMedicationBags b
LEFT JOIN ref.MedicationBagStatuses s ON s.MedicationBagStatusID=b.MedicationBagStatusID
LEFT JOIN pharmacy.MonthlyMedicationBagItems bi ON bi.MedicationBagID=b.MedicationBagID
LEFT JOIN inventory.InventoryItems i ON i.InventoryItemID=bi.InventoryItemID
LEFT JOIN ref.UnitsOfMeasure u ON u.UnitID=bi.UnitID
WHERE b.PatientID=@PatientID
ORDER BY b.BagYear DESC, b.BagMonth DESC", patientId),
                labs = await QueryRowsAsync(conn, @"
SELECT o.LabOrderNo, o.OrderedAt, lt.TestNameAr, r.NumericValue, r.TextValue, r.IsCritical, r.ResultDate
FROM lab.LabOrders o
LEFT JOIN lab.LabOrderTests ot ON ot.LabOrderID=o.LabOrderID
LEFT JOIN ref.LabTests lt ON lt.LabTestID=ot.LabTestID
LEFT JOIN lab.LabResults r ON r.LabOrderTestID=ot.LabOrderTestID
WHERE o.PatientID=@PatientID AND o.OrderedAt BETWEEN @From AND @To
ORDER BY o.OrderedAt DESC", patientId, fromDate, toDate),
                infection = await QueryRowsAsync(conn, @"
SELECT COALESCE(h.EffectiveFrom, h.TestDate, h.RecordedAt) AS StatusDate, it.InfectionNameAr, N'سجل عدوى' AS SourceType, h.ResultText, h.Notes AS ChangeReason
FROM infection.PatientInfectionHistory h
INNER JOIN ref.InfectionTypes it ON it.InfectionTypeID=h.InfectionTypeID
WHERE h.PatientID=@PatientID
ORDER BY COALESCE(h.EffectiveFrom, h.TestDate, h.RecordedAt) DESC", patientId),
                documents = await QueryRowsAsync(conn, @"
SELECT DocumentCode, DocumentTitle, DocumentType, COALESCE(PhysicalFilePath, FilePath) AS FilePath, UploadedAt
FROM core.PatientDocuments
WHERE PatientID=@PatientID AND IsDeleted=0
ORDER BY UploadedAt DESC", patientId)
            }
        });
    }

    private static async Task<IResult> GetUserActivityAsync(HttpContext ctx, Db db, int? userId, DateOnly? from, DateOnly? to, string? screen, string? operation, int? patientId, long? sessionId, string? voucherNo)
    {
        if (!ctx.User.HasPermission("AUDIT.VIEW")) return PermissionExtensions.ForbiddenArabic();
        var fromDate = (from ?? DateOnly.FromDateTime(DateTime.Today.AddDays(-7))).ToDateTime(TimeOnly.MinValue);
        var toDate = (to ?? DateOnly.FromDateTime(DateTime.Today)).ToDateTime(TimeOnly.MaxValue);
        await using var conn = db.CreateConnection();
        await conn.OpenAsync();
        await using var cmd = conn.CreateCommand();
        cmd.CommandText = @"
SELECT TOP 500 a.AuditLogID, u.LoginName, u.DisplayName, a.CreatedAt, a.ScreenName, a.ActionName, a.OperationType,
       a.EntityName, a.EntityID, a.PatientID, a.DialysisSessionID, a.VoucherNo, a.IPAddress, a.Notes
FROM audit.AuditLogs a
LEFT JOIN sec.Users u ON u.UserID=a.UserID
WHERE a.CreatedAt BETWEEN @From AND @To
  AND (@UserID IS NULL OR a.UserID=@UserID)
  AND (@Screen IS NULL OR a.ScreenName LIKE @ScreenLike)
  AND (@Operation IS NULL OR a.ActionName LIKE @OperationLike OR a.OperationType LIKE @OperationLike)
  AND (@PatientID IS NULL OR a.PatientID=@PatientID OR a.EntityID=CONVERT(NVARCHAR(50),@PatientID))
  AND (@SessionID IS NULL OR a.DialysisSessionID=@SessionID)
  AND (@VoucherNo IS NULL OR a.VoucherNo LIKE @VoucherLike OR a.EntityID LIKE @VoucherLike)
ORDER BY a.CreatedAt DESC;";
        Add(cmd, "@From", fromDate);
        Add(cmd, "@To", toDate);
        Add(cmd, "@UserID", userId);
        Add(cmd, "@Screen", string.IsNullOrWhiteSpace(screen) ? null : screen.Trim());
        Add(cmd, "@ScreenLike", $"%{screen?.Trim()}%");
        Add(cmd, "@Operation", string.IsNullOrWhiteSpace(operation) ? null : operation.Trim());
        Add(cmd, "@OperationLike", $"%{operation?.Trim()}%");
        Add(cmd, "@PatientID", patientId);
        Add(cmd, "@SessionID", sessionId);
        Add(cmd, "@VoucherNo", string.IsNullOrWhiteSpace(voucherNo) ? null : voucherNo.Trim());
        Add(cmd, "@VoucherLike", $"%{voucherNo?.Trim()}%");
        return Results.Ok(new { success = true, data = await ReadRowsAsync(cmd) });
    }

    private static void AddMachineParams(SqlCommand cmd, DialysisMachineInput input, int userId)
    {
        Add(cmd, "@MachineCode", input.MachineCode.Trim());
        Add(cmd, "@MachineNo", input.MachineNo);
        Add(cmd, "@InternalCode", input.InternalCode);
        Add(cmd, "@MachineName", input.MachineName);
        Add(cmd, "@SerialNo", input.SerialNo);
        Add(cmd, "@Manufacturer", input.Manufacturer);
        Add(cmd, "@ModelName", input.ModelName);
        Add(cmd, "@SupplyDate", input.SupplyDate?.Date);
        Add(cmd, "@LocationText", input.LocationText);
        Add(cmd, "@RoomName", input.RoomName);
        Add(cmd, "@ShiftTypeID", input.ShiftTypeId);
        Add(cmd, "@StatusID", input.DeviceStatusId == 0 ? 1 : input.DeviceStatusId);
        Add(cmd, "@LastMaintenance", input.LastMaintenanceAt);
        Add(cmd, "@NextMaintenance", input.NextMaintenanceAt);
        Add(cmd, "@IsActive", input.IsActive);
        Add(cmd, "@DisabledReason", input.DisabledReason);
        Add(cmd, "@MaintenanceNotes", input.MaintenanceNotes);
        Add(cmd, "@UserID", userId);
    }

    private static async Task<long> EnsureBatchAsync(SqlConnection conn, SqlTransaction tx, StockMovementInput input)
    {
        await using var find = conn.CreateCommand();
        find.Transaction = tx;
        find.CommandText = "SELECT TOP 1 InventoryBatchID FROM inventory.InventoryBatches WHERE InventoryItemID = @ItemID AND BatchNo = @BatchNo AND ISNULL(LotNo,N'') = ISNULL(@LotNo,N'');";
        Add(find, "@ItemID", input.InventoryItemId);
        Add(find, "@BatchNo", input.BatchNo);
        Add(find, "@LotNo", input.LotNo);
        var existing = await find.ExecuteScalarAsync();
        if (existing is not null && existing != DBNull.Value) return Convert.ToInt64(existing);

        await using var insert = conn.CreateCommand();
        insert.Transaction = tx;
        insert.CommandText = @"
INSERT INTO inventory.InventoryBatches (InventoryItemID, BatchNo, LotNo, ManufacturingDate, ExpiryDate, UnitCost)
OUTPUT INSERTED.InventoryBatchID
VALUES (@InventoryItemID, @BatchNo, @LotNo, @ManufacturingDate, @ExpiryDate, @UnitCost);";
        Add(insert, "@InventoryItemID", input.InventoryItemId);
        Add(insert, "@BatchNo", input.BatchNo);
        Add(insert, "@LotNo", input.LotNo);
        Add(insert, "@ManufacturingDate", input.ManufacturingDate);
        Add(insert, "@ExpiryDate", input.ExpiryDate);
        Add(insert, "@UnitCost", input.UnitCost);
        return Convert.ToInt64(await insert.ExecuteScalarAsync());
    }

    private static async Task<IReadOnlyCollection<LookupItem>> LookupAsync(SqlConnection conn, string sql)
    {
        var result = new List<LookupItem>();
        await using var cmd = conn.CreateCommand();
        cmd.CommandText = sql;
        await using var reader = await cmd.ExecuteReaderAsync();
        while (await reader.ReadAsync())
            result.Add(new LookupItem(Convert.ToInt32(reader.GetValue(0)), reader.IsDBNull(1) ? "" : reader.GetString(1), reader.GetString(2)));
        return result;
    }

    private static async Task<IReadOnlyCollection<Dictionary<string, object?>>> QueryRowsAsync(SqlConnection conn, string sql, int? patientId)
    {
        await using var cmd = conn.CreateCommand();
        cmd.CommandText = sql;
        if (patientId.HasValue) Add(cmd, "@PatientID", patientId.Value);
        return await ReadRowsAsync(cmd);
    }

    private static async Task<IReadOnlyCollection<Dictionary<string, object?>>> QueryRowsByIdAsync(SqlConnection conn, string sql, long id)
    {
        await using var cmd = conn.CreateCommand();
        cmd.CommandText = sql;
        Add(cmd, "@ID", id);
        return await ReadRowsAsync(cmd);
    }

    private static async Task<IReadOnlyCollection<Dictionary<string, object?>>> QueryRowsByIdAsync(SqlConnection conn, SqlTransaction tx, string sql, long id)
    {
        await using var cmd = conn.CreateCommand();
        cmd.Transaction = tx;
        cmd.CommandText = sql;
        Add(cmd, "@ID", id);
        return await ReadRowsAsync(cmd);
    }

    private static async Task<IReadOnlyCollection<Dictionary<string, object?>>> QueryRowsAsync(SqlConnection conn, string sql, DateTime from, DateTime to)
    {
        await using var cmd = conn.CreateCommand();
        cmd.CommandText = sql;
        Add(cmd, "@From", from);
        Add(cmd, "@To", to);
        return await ReadRowsAsync(cmd);
    }

    private static async Task<IReadOnlyCollection<Dictionary<string, object?>>> QueryRowsAsync(SqlConnection conn, string sql, int patientId, DateTime from, DateTime to)
    {
        await using var cmd = conn.CreateCommand();
        cmd.CommandText = sql;
        Add(cmd, "@PatientID", patientId);
        Add(cmd, "@From", from);
        Add(cmd, "@To", to);
        return await ReadRowsAsync(cmd);
    }

    private static async Task<T?> ScalarAsync<T>(SqlConnection conn, SqlTransaction? tx, string sql, object? id)
    {
        await using var cmd = conn.CreateCommand();
        cmd.Transaction = tx;
        cmd.CommandText = sql;
        if (id is not null) Add(cmd, "@ID", id);
        var value = await cmd.ExecuteScalarAsync();
        if (value is null or DBNull) return default;
        return (T)Convert.ChangeType(value, Nullable.GetUnderlyingType(typeof(T)) ?? typeof(T));
    }

    private static async Task<IReadOnlyCollection<Dictionary<string, object?>>> ReadRowsAsync(SqlCommand cmd)
    {
        var result = new List<Dictionary<string, object?>>();
        await using var reader = await cmd.ExecuteReaderAsync();
        while (await reader.ReadAsync())
        {
            var row = new Dictionary<string, object?>(StringComparer.OrdinalIgnoreCase);
            for (var i = 0; i < reader.FieldCount; i++)
                row[ToCamel(reader.GetName(i))] = reader.IsDBNull(i) ? null : reader.GetValue(i);
            result.Add(row);
        }
        return result;
    }

    private static string ToCamel(string value) => string.IsNullOrEmpty(value) ? value : char.ToLowerInvariant(value[0]) + value[1..];

    private static string SanitizePathPart(string value) => ArchivePaths.SafePart(value, "_");

    private static void Add(SqlCommand cmd, string name, object? value)
    {
        cmd.Parameters.AddWithValue(name, value ?? DBNull.Value);
    }

    private static int GetUserId(HttpContext ctx)
    {
        return int.Parse(ctx.User.FindFirst("sub")?.Value ?? ctx.User.FindFirst(System.Security.Claims.ClaimTypes.NameIdentifier)?.Value ?? "0");
    }
}
