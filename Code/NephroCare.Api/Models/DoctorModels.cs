namespace NephroCare.Api.Models;

public sealed record DoctorWorkspaceSummary(
    int AssignedPatients,
    int TodaySessions,
    int PendingLabOrders,
    int CriticalLabResults,
    int AbsentPatients);

public sealed record DoctorPatientItem(
    int PatientId,
    string MedicalRecordNo,
    string FullNameAr,
    string? MobileNo,
    string PatientStatusNameAr,
    string? DoctorName,
    DateTime? AssignedFrom);

public sealed record DoctorSessionItem(
    long DialysisSessionId,
    string SessionNo,
    int PatientId,
    string PatientName,
    string MedicalRecordNo,
    DateTime SessionDate,
    string? PlannedStartTime,
    string StatusNameAr,
    string? InfectionNameAr);

public sealed record DoctorLabOrderItem(
    long LabOrderId,
    string LabOrderNo,
    int PatientId,
    string PatientName,
    string MedicalRecordNo,
    string? SessionNo,
    DateTime OrderedAt,
    string OrderStatus,
    string PriorityCode,
    int TestCount);

public sealed record DoctorCriticalLabItem(
    long LabResultId,
    int PatientId,
    string PatientName,
    string MedicalRecordNo,
    string TestNameAr,
    decimal? NumericValue,
    string? TextValue,
    DateTime ResultDate,
    string ResultStatus);

public sealed record DoctorWorkspaceResponse(
    DoctorWorkspaceSummary Summary,
    IReadOnlyCollection<DoctorPatientItem> Patients,
    IReadOnlyCollection<DoctorSessionItem> TodaySessions,
    IReadOnlyCollection<DoctorLabOrderItem> PendingLabOrders,
    IReadOnlyCollection<DoctorCriticalLabItem> CriticalLabResults);

public sealed record DoctorClinicalDashboard(
    DoctorClinicalPatientHeader Patient,
    DoctorClinicalSession? CurrentSession,
    DoctorClinicalPrescription? Prescription,
    IReadOnlyCollection<DoctorClinicalLabResult> LatestLabs,
    DoctorClinicalMonthlyEvaluation? MonthlyEvaluation,
    IReadOnlyCollection<DoctorClinicalTimelineItem> Timeline,
    IReadOnlyCollection<DoctorClinicalAlert> Alerts,
    DoctorClinicalAnalytics Analytics);

public sealed record DoctorClinicalPatientHeader(
    int PatientId,
    string MedicalRecordNo,
    string FullNameAr,
    string? PhotoPath,
    int? Age,
    string? Gender,
    string? MobileNo,
    string? PatientStatus,
    string? InfectionStatus,
    string? ScheduledDays,
    string? PreferredShift,
    string? DoctorName,
    string? FirstDialysisDate,
    int TreatmentDays,
    string? LastSessionDate,
    string? QrCode,
    string? MachineName,
    string? RoomName);

public sealed record DoctorClinicalSession(
    long DialysisSessionId,
    string SessionNo,
    string SessionDate,
    string? StatusName,
    bool IsOpen,
    bool IsLocked,
    string? PlannedStartTime,
    string? ActualStartTime,
    string? ActualEndTime,
    int DialysisTimeMinutes,
    int ElapsedMinutes,
    int RemainingMinutes,
    int ProgressPercent,
    decimal? PreWeightKg,
    decimal? PostWeightKg,
    decimal? UfGoalL,
    decimal? UfRemovedL,
    int? BfrMlMin,
    int? UfRateMlHour,
    int? LatestSystolicBp,
    int? LatestDiastolicBp,
    int? Pulse,
    int? Spo2,
    decimal? TemperatureC,
    int? Vp,
    IReadOnlyCollection<DoctorClinicalReading> Readings,
    IReadOnlyCollection<DoctorClinicalMedication> Medications,
    bool IsAwaitingApproval = false);

public sealed record DoctorClinicalReading(
    string? ReadingTime,
    int? ReadingHourNo,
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

public sealed record DoctorClinicalMedication(
    string MedicationName,
    string? DoseText,
    string? RouteName,
    string? GivenAt,
    string? Notes);

public sealed record DoctorClinicalPrescription(
    int? DialysisTimeMinutes,
    string? DialyzerType,
    string? NeedleSize,
    int? BfrMlMin,
    decimal? UfGoalL,
    int? UfRateMlHour,
    decimal? DryWeightKg,
    decimal? TotalHeparinDose,
    decimal? ExtracorporealDose,
    decimal? InfusionDose,
    decimal? TotalHeparinVolumeMl,
    string? ErythropoietinName,
    decimal? ErythropoietinWeeklyDose,
    bool IsApproved,
    string? Notes);

public sealed record DoctorClinicalLabResult(
    string TestCode,
    string TestNameAr,
    string? ResultDate,
    decimal? NumericValue,
    string? TextValue,
    bool IsCritical,
    bool IsAbnormal,
    string? ResultStatus,
    string? InterpretationText,
    string Category);

public sealed record DoctorClinicalMonthlyEvaluation(
    string EvaluationDate,
    string? GeneralExam,
    string? CardiovascularExam,
    string? AvfExam,
    string? RespiratoryExam,
    string? CnsExam,
    string? PsychologicalStatus,
    string? MusculoskeletalExam,
    string? DoctorNotes,
    decimal? ClinicalRiskScore);

public sealed record DoctorClinicalTimelineItem(
    string EventAt,
    string EventType,
    string Title,
    string? Details,
    string Severity);

public sealed record DoctorClinicalAlert(
    string AlertType,
    string Title,
    string Details,
    string Severity);

public sealed record DoctorClinicalAnalytics(
    int SessionsLast30Days,
    int MissedSessions,
    int CriticalLabs,
    decimal? AverageUf,
    decimal? AverageSystolicBp,
    decimal? AverageDiastolicBp,
    decimal AdherencePercent);
