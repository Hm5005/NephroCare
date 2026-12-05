namespace NephroCare.Api.Models;

public sealed record ClinicalVisitInput(
    int PatientId,
    DateTime VisitDateTime,
    string? VisitType,
    int? DoctorStaffId,
    long? DialysisSessionId,
    string? ChiefComplaint,
    string? ClinicalFindings,
    string? DoctorNotes,
    string? Recommendations,
    DateTime? NextVisitDate);

public sealed record DiagnosisInput(
    int PatientId,
    string DiagnosisName,
    string? DiagnosisCode,
    string? DiagnosisType,
    DateTime? DiagnosedAt,
    string? Notes);

public sealed record InventoryItemInput(
    string? ItemCode,
    string ItemNameAr,
    string? ItemNameEn,
    int ItemCategoryId,
    int UnitId,
    string? Barcode,
    string? ManufacturerName,
    string? OriginCountry,
    string? ImagePath,
    string? ItemTypeCode,
    int? MedicationId,
    decimal? MinStockQty,
    decimal? MaxStockQty,
    decimal? ReorderPointQty,
    string? NotesText,
    bool IsBatchTracked,
    bool IsExpiryTracked);

public sealed record SupplierInput(
    string SupplierNameAr,
    string? PhoneNo,
    string? AddressText,
    string? LicenseNo,
    string? Email,
    string? Notes);

public sealed record PurchaseReceiptInput(
    int? SupplierId,
    int InventoryLocationId,
    DateTime? ReceiptDate,
    string? InvoiceNo,
    string? Notes,
    IReadOnlyCollection<PurchaseReceiptItemInput> Items);

public sealed record PurchaseReceiptItemInput(
    int InventoryItemId,
    decimal Quantity,
    decimal? UnitCost,
    string? BatchNo,
    string? LotNo,
    DateTime? ManufacturingDate,
    DateTime? ExpiryDate,
    string? Notes);

public sealed record IssueVoucherInput(
    string? IssueTypeCode,
    int? PatientId,
    long? DialysisSessionId,
    int? DoctorStaffId,
    int? TreatmentGroupId,
    int InventoryLocationId,
    string? Notes,
    IReadOnlyCollection<IssueVoucherItemInput> Items);

public sealed record IssueVoucherItemInput(
    int InventoryItemId,
    long? InventoryBatchId,
    string? DoseText,
    decimal Quantity,
    int? UnitId,
    decimal? UnitCost,
    string? Notes);

public sealed record ApprovalInput(string? Notes);

public sealed record CancelInput(string? Reason);

public sealed record DialysisMachineInput(
    string MachineCode,
    string? MachineNo,
    string? MachineName,
    string? InternalCode,
    string? Manufacturer,
    string? ModelName,
    string? SerialNo,
    DateTime? SupplyDate,
    DateTime? LastMaintenanceAt,
    DateTime? NextMaintenanceAt,
    string? LocationText,
    string? RoomName,
    byte? ShiftTypeId,
    byte DeviceStatusId,
    bool IsActive,
    string? DisabledReason,
    string? MaintenanceNotes);

public sealed record MachineStatusInput(
    byte DeviceStatusId,
    string? DisabledReason,
    string? MaintenanceNotes);

public sealed record StockMovementInput(
    int InventoryItemId,
    long? InventoryBatchId,
    int InventoryLocationId,
    string MovementType,
    decimal Quantity,
    decimal? UnitCost,
    string? ReferenceType,
    string? Notes,
    int? SupplierId,
    string? BatchNo,
    string? LotNo,
    DateTime? ManufacturingDate,
    DateTime? ExpiryDate);

public sealed record InventoryCountInput(
    int InventoryLocationId,
    string CountType,
    string? Notes,
    IReadOnlyCollection<InventoryCountItemInput> Items);

public sealed record InventoryCountItemInput(
    int InventoryItemId,
    long? InventoryBatchId,
    decimal BookQty,
    decimal CountedQty,
    decimal? UnitCost,
    string? Notes);

public sealed record MedicationBagInput(
    int PatientId,
    short BagYear,
    byte BagMonth,
    int? PrescribedByStaffId,
    DateTime? ExpectedPickupDate,
    string? Notes);

public sealed record MedicationBagItemInput(
    long MedicationBagId,
    int? MedicationId,
    int? InventoryItemId,
    int? InventoryLocationId,
    byte? RouteId,
    string? DoseText,
    string? FrequencyText,
    int? DaysSupply,
    decimal Quantity,
    int? UnitId,
    string? Instructions,
    string? Notes);

public sealed record MedicationBagPrepareInput(int InventoryLocationId, string? Notes);

public sealed record MedicationBagDeliverInput(
    string? ReceivedByName,
    string? ReceiverRelationship,
    string? ReceiverMobileNo,
    DateTime? DispensedAt,
    string? Notes);

public sealed record InfectionScreeningInput(
    int PatientId,
    DateTime ScreeningDate,
    string? HivResult,
    string? HcvResult,
    string? HbvResult,
    long? LabOrderId,
    long? LabResultId,
    string? SourceType,
    int? ApprovedByStaffId,
    string? Notes);

public sealed record ArchiveDocumentInput(
    int PatientId,
    string DocumentTitle,
    string? DocumentType,
    string? FilePath,
    string? OriginalFileName,
    string? FileExtension,
    string? RelatedEntityName,
    long? RelatedEntityId,
    DateTime? DocumentDate,
    string? SearchKeywords,
    bool IsLegalConsent,
    bool SignedByPatient);
