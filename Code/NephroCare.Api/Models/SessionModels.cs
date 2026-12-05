namespace NephroCare.Api.Models;

public sealed record SessionLookups(
    IReadOnlyCollection<LookupItem> Patients,
    IReadOnlyCollection<LookupItem> TreatmentGroups,
    IReadOnlyCollection<LookupItem> Doctors,
    IReadOnlyCollection<LookupItem> Nurses,
    IReadOnlyCollection<LookupItem> InfectionTypes,
    IReadOnlyCollection<LookupItem> ShiftTypes,
    IReadOnlyCollection<LookupItem> MedicationRoutes,
    IReadOnlyCollection<LookupItem> InventoryItems,
    IReadOnlyCollection<LookupItem> Machines);

public sealed record SessionListItem(
    long DialysisSessionId,
    string SessionNo,
    int PatientId,
    int? TreatmentGroupId,
    int? MachineId,
    string PatientName,
    string MedicalRecordNo,
    DateOnly SessionDate,
    string? PlannedStartTime,
    string InfectionNameAr,
    string? DoctorName,
    string StatusNameAr,
    string? ScheduledDays);

public sealed record SessionDetails(
    long DialysisSessionId,
    string SessionNo,
    int PatientId,
    int? TreatmentGroupId,
    int? MachineId,
    string PatientName,
    DateOnly SessionDate,
    string? PlannedStartTime,
    int? ShiftTypeId,
    int? ResponsibleDoctorId,
    int? ResponsibleNurseId,
    byte InfectionTypeId,
    byte? WeeklySessionCount,
    string? ScheduledDays,
    string? TreatmentPlanText,
    string? SessionNotes,
    PrescriptionForm Prescription,
    IReadOnlyCollection<SessionMedicationForm> Medications,
    IReadOnlyCollection<SessionReadingForm> Readings);

public sealed record SaveSessionRequest(
    int PatientId,
    int? TreatmentGroupId,
    int? MachineId,
    DateOnly SessionDate,
    string? PlannedStartTime,
    int? ShiftTypeId,
    int? ResponsibleDoctorId,
    int? ResponsibleNurseId,
    byte InfectionTypeId,
    byte? WeeklySessionCount,
    string? ScheduledDays,
    string? TreatmentPlanText,
    string? SessionNotes,
    PrescriptionForm Prescription,
    IReadOnlyCollection<SessionMedicationForm> Medications,
    IReadOnlyCollection<SessionReadingForm> Readings);

public sealed record ReopenSessionRequest(string Reason);
public sealed record SessionTransitionRequest(string? Notes);
/// <summary>Weight (kg) and blood pressure before and after the session. Values left out are not changed.</summary>
public sealed record SessionVitals(decimal? PreWeightKg, int? PreSystolicBp, int? PreDiastolicBp, decimal? PostWeightKg, int? PostSystolicBp, int? PostDiastolicBp);
public sealed record EndSessionRequest(string? Notes, SessionVitals? Vitals);
public sealed record EmergencyStopRequest(string? Reason, SessionVitals? Vitals);
public sealed record BulkApproveRequest(List<long>? SessionIds, string? Notes);

public sealed record PrescriptionForm(
    int? DialysisTimeMinutes,
    string? DialyzerType,
    string? NeedleSize,
    int? BfrMlMin,
    decimal? ObwKg,
    decimal? UfGoalL,
    int? UfRateMlHour,
    decimal? DryWeightKg,
    decimal? TotalHeparinDose,
    decimal? ExtracorporealDose,
    decimal? InfusionDose,
    decimal? TotalHeparinVolumeMl,
    string? ErythropoietinName,
    decimal? ErythropoietinWeeklyDose,
    decimal? ErythropoietinTotalDoseIuKg,
    string? Notes);

public sealed record SessionMedicationForm(
    string MedicationName,
    string? DoseText,
    byte? RouteId,
    string? GivenAt,
    string? Notes,
    int? InventoryItemId,
    decimal? Quantity);

public sealed record SessionReadingForm(
    int? ReadingHourNo,
    string? ReadingTime,
    decimal? BodyWeightKg,
    int? SystolicBp,
    int? DiastolicBp,
    int? BfrMlMin,
    int? Vp,
    int? UfRateMlHour,
    decimal? TemperatureC,
    int? Pulse,
    int? Spo2,
    string? Comments);
