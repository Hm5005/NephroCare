namespace NephroCare.Api.Models;

public sealed record LabLookups(
    IReadOnlyCollection<LabTestItem> Tests,
    IReadOnlyCollection<LookupItem> SampleTypes,
    IReadOnlyCollection<LookupItem> ActiveSessions);

public sealed record LabTestItem(
    int LabTestId,
    string TestCode,
    string TestNameAr,
    string CategoryNameAr,
    bool IsNumeric,
    bool IsComposite,
    decimal? NormalLow,
    decimal? NormalHigh,
    decimal? CriticalLow,
    decimal? CriticalHigh);

public sealed record LabOrderListItem(
    long LabOrderId,
    string LabOrderNo,
    string PatientName,
    string? MedicalRecordNo,
    string? SessionNo,
    DateTime OrderedAt,
    string OrderStatus,
    string PriorityCode,
    int TestCount,
    int ResultedCount);

public sealed record LabOrderDetails(
    long LabOrderId,
    string LabOrderNo,
    int PatientId,
    string PatientName,
    string? MedicalRecordNo,
    long? DialysisSessionId,
    string? SessionNo,
    DateTime OrderedAt,
    string OrderStatus,
    string PriorityCode,
    string? ClinicalNotes,
    IReadOnlyCollection<LabOrderTestDetails> Tests);

public sealed record LabOrderTestDetails(
    long LabOrderTestId,
    int LabTestId,
    string TestCode,
    string TestNameAr,
    bool IsNumeric,
    decimal? NormalLow,
    decimal? NormalHigh,
    decimal? CriticalLow,
    decimal? CriticalHigh,
    long? LabResultId,
    decimal? NumericValue,
    string? TextValue,
    bool IsCritical,
    bool IsAbnormal,
    string ResultStatus,
    string? InterpretationText,
    string? RecommendationText,
    string? UnitCode = null);

public sealed record LabComponentDefinition(
    int LabTestComponentId,
    string ComponentCode,
    string ComponentNameAr,
    string DataType,
    string? OptionsText,
    decimal? NormalLow,
    decimal? NormalHigh,
    decimal? CriticalLow,
    decimal? CriticalHigh,
    int SortOrder,
    bool IsRequired,
    decimal? NumericValue,
    string? TextValue,
    bool IsCritical,
    bool IsAbnormal,
    string? Notes);

public sealed record UrineEsHeader(
    long LabOrderId,
    long LabOrderTestId,
    long? LabResultId,
    int PatientId,
    string PatientName,
    string? FileNo,
    int? Age,
    string? Gender,
    string? DoctorName,
    DateTime OrderedAt,
    DateTime? ResultDate,
    DateTime? SessionDate,
    string? DialysisShift,
    string? InfectionStatus,
    string? QrCode,
    string OrderStatus,
    string ResultStatus);

public sealed record UrineEsResultResponse(
    UrineEsHeader Header,
    IReadOnlyCollection<LabComponentDefinition> Components,
    IReadOnlyCollection<UrineEsPreviousResult> PreviousResults);

public sealed record UrineEsPreviousResult(
    DateTime ResultDate,
    string? Summary,
    bool IsCritical,
    bool IsAbnormal);

public sealed record SaveUrineEsRequest(
    string? ResultStatus,
    string? InterpretationText,
    string? RecommendationText,
    IReadOnlyCollection<SaveLabComponentValue> Components,
    string? EditReason = null);

public sealed record SaveLabComponentValue(
    int LabTestComponentId,
    decimal? NumericValue,
    string? TextValue,
    string? Notes);

public sealed record SaveLabOrderRequest(
    long DialysisSessionId,
    string? PriorityCode,
    string? ClinicalNotes,
    IReadOnlyCollection<int> LabTestIds);

public sealed record LabOrderAdjustRequest(
    int LabTestId,
    byte? SampleTypeId,
    string? PriorityCode,
    string? ClinicalNotes,
    string? Notes);

public sealed record SaveLabResultsRequest(IReadOnlyCollection<LabResultInput> Results, string? EditReason = null);

public sealed record LabResultInput(
    long LabOrderTestId,
    decimal? NumericValue,
    string? TextValue,
    string? InterpretationText,
    string? RecommendationText);

public sealed record LabOfficialReport(
    LabOfficialReportHeader Header,
    IReadOnlyCollection<LabOfficialReportTest> Tests);

public sealed record LabOfficialReportHeader(
    long LabOrderId,
    string LabOrderNo,
    string PatientName,
    string? MedicalRecordNo,
    int? Age,
    string? Gender,
    string? DoctorName,
    string? SessionNo,
    DateTime OrderedAt,
    DateTime? SessionDate,
    string? DialysisShift,
    string? InfectionStatus,
    string? ClinicalNotes);

public sealed record LabOfficialReportTest(
    long LabOrderTestId,
    string TestCode,
    string TestNameAr,
    bool IsComposite,
    string ResultStatus,
    DateTime? ResultDate,
    decimal? NumericValue,
    string? TextValue,
    bool IsCritical,
    bool IsAbnormal,
    string? InterpretationText,
    string? RecommendationText,
    string? EnteredByName,
    DateTime? EnteredAt,
    string? VerifiedByName,
    DateTime? VerifiedAt,
    IReadOnlyCollection<LabOfficialReportComponent> Components);

public sealed record LabOfficialReportComponent(
    string ComponentCode,
    string ComponentNameAr,
    string? ValueText,
    decimal? NumericValue,
    string? NormalRange,
    string? CriticalRange,
    bool IsCritical,
    bool IsAbnormal,
    string? Notes);
