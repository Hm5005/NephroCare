/*
  NephroCare - full database for a NEW installation (schema version 040).
  Generated 2026-12-06 18:04 from [NephroCareSys] by database\tools\generate-install-script.ps1. Do not edit by hand.

  How to use:
    1. Create an EMPTY database with the same collation, then run this script inside it:
         CREATE DATABASE NephroCareSys COLLATE Arabic_100_CI_AI;
       (Arabic_100_CI_AI makes Arabic search ignore diacritics/hamza forms, as the system expects.)
    2. Edit dbo.Tools (archive / photo / backup paths) for this machine.
    3. Run database\setup-app-login.ps1 to create the API login and its settings.
    4. Start the API: it creates the 'admin' user, who must change the default password at first login.
  Existing installations are upgraded with database\migrations instead; do not run this on them.
*/
SET NOCOUNT ON;
GO
IF CONVERT(NVARCHAR(128), DATABASEPROPERTYEX(DB_NAME(), 'Collation')) <> N'Arabic_100_CI_AI'
BEGIN
    RAISERROR(N'Wrong database collation. Create the database with: CREATE DATABASE <name> COLLATE Arabic_100_CI_AI;', 16, 1);
    SET NOEXEC ON;
END
ELSE IF EXISTS (SELECT 1 FROM sys.tables WHERE is_ms_shipped = 0)
BEGIN
    RAISERROR(N'This database is not empty. The install script is only for a new, empty database (use the migrations to upgrade).', 16, 1);
    SET NOEXEC ON;
END
GO
CREATE SCHEMA [admin] AUTHORIZATION [dbo];
GO
CREATE SCHEMA [alert] AUTHORIZATION [dbo];
GO
CREATE SCHEMA [app] AUTHORIZATION [dbo];
GO
CREATE SCHEMA [audit] AUTHORIZATION [dbo];
GO
CREATE SCHEMA [clinical] AUTHORIZATION [dbo];
GO
CREATE SCHEMA [core] AUTHORIZATION [dbo];
GO
CREATE SCHEMA [costing] AUTHORIZATION [dbo];
GO
CREATE SCHEMA [dialysis] AUTHORIZATION [dbo];
GO
CREATE SCHEMA [infection] AUTHORIZATION [dbo];
GO
CREATE SCHEMA [inventory] AUTHORIZATION [dbo];
GO
CREATE SCHEMA [lab] AUTHORIZATION [dbo];
GO
CREATE SCHEMA [ops] AUTHORIZATION [dbo];
GO
CREATE SCHEMA [pharmacy] AUTHORIZATION [dbo];
GO
CREATE SCHEMA [radiology] AUTHORIZATION [dbo];
GO
CREATE SCHEMA [ref] AUTHORIZATION [dbo];
GO
CREATE SCHEMA [reporting] AUTHORIZATION [dbo];
GO
CREATE SCHEMA [scheduling] AUTHORIZATION [dbo];
GO
CREATE SCHEMA [sec] AUTHORIZATION [dbo];
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE TABLE [alert].[AlertRules](
	[AlertRuleID] [int] IDENTITY(1,1) NOT NULL,
	[RuleCode] [nvarchar](100) NOT NULL,
	[RuleNameAr] [nvarchar](200) NOT NULL,
	[RuleNameEn] [nvarchar](200) NULL,
	[ModuleCode] [nvarchar](50) NOT NULL,
	[AlertSeverityID] [tinyint] NOT NULL,
	[ConditionExpression] [nvarchar](1000) NULL,
	[MessageTemplateAr] [nvarchar](1000) NOT NULL,
	[IsActive] [bit] NOT NULL,
 CONSTRAINT [PK_AlertRules] PRIMARY KEY CLUSTERED 
(
	[AlertRuleID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY],
 CONSTRAINT [UQ_AlertRules_Code] UNIQUE NONCLUSTERED 
(
	[RuleCode] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
) ON [PRIMARY]

GO
ALTER TABLE [alert].[AlertRules] ADD  CONSTRAINT [DF_AlertRules_IsActive]  DEFAULT ((1)) FOR [IsActive]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE TABLE [alert].[Alerts](
	[AlertID] [bigint] IDENTITY(1,1) NOT NULL,
	[AlertRuleID] [int] NULL,
	[AlertSeverityID] [tinyint] NOT NULL,
	[ModuleCode] [nvarchar](50) NOT NULL,
	[PatientID] [int] NULL,
	[DialysisSessionID] [bigint] NULL,
	[RelatedEntityName] [nvarchar](100) NULL,
	[RelatedEntityID] [bigint] NULL,
	[AlertTitle] [nvarchar](250) NOT NULL,
	[AlertMessage] [nvarchar](2000) NOT NULL,
	[IsAcknowledged] [bit] NOT NULL,
	[AcknowledgedByUserID] [int] NULL,
	[AcknowledgedAt] [datetime2](0) NULL,
	[CreatedAt] [datetime2](0) NOT NULL,
 CONSTRAINT [PK_Alerts] PRIMARY KEY CLUSTERED 
(
	[AlertID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
) ON [PRIMARY]

GO
CREATE NONCLUSTERED INDEX [IX_Alerts_Open] ON [alert].[Alerts]
(
	[IsAcknowledged] ASC,
	[AlertSeverityID] ASC,
	[CreatedAt] DESC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
GO
ALTER TABLE [alert].[Alerts] ADD  CONSTRAINT [DF_Alerts_IsAcknowledged]  DEFAULT ((0)) FOR [IsAcknowledged]
GO
ALTER TABLE [alert].[Alerts] ADD  CONSTRAINT [DF_Alerts_CreatedAt]  DEFAULT (sysdatetime()) FOR [CreatedAt]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE TABLE [alert].[SystemIntegrationEvents](
	[SystemIntegrationEventID] [bigint] IDENTITY(1,1) NOT NULL,
	[PatientID] [int] NULL,
	[DialysisSessionID] [bigint] NULL,
	[EventSource] [nvarchar](80) NOT NULL,
	[EventType] [nvarchar](80) NOT NULL,
	[EventTitle] [nvarchar](300) NOT NULL,
	[EventDetails] [nvarchar](2000) NULL,
	[SeverityCode] [nvarchar](20) NOT NULL,
	[IsOpen] [bit] NOT NULL,
	[SourceRecordID] [bigint] NULL,
	[CreatedAt] [datetime2](7) NOT NULL,
PRIMARY KEY CLUSTERED 
(
	[SystemIntegrationEventID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
) ON [PRIMARY]

GO
ALTER TABLE [alert].[SystemIntegrationEvents] ADD  CONSTRAINT [DF_SystemIntegrationEvents_Severity]  DEFAULT (N'INFO') FOR [SeverityCode]
GO
ALTER TABLE [alert].[SystemIntegrationEvents] ADD  CONSTRAINT [DF_SystemIntegrationEvents_IsOpen]  DEFAULT ((1)) FOR [IsOpen]
GO
ALTER TABLE [alert].[SystemIntegrationEvents] ADD  CONSTRAINT [DF_SystemIntegrationEvents_CreatedAt]  DEFAULT (sysdatetime()) FOR [CreatedAt]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE TABLE [app].[NumberSequences](
	[SequenceCode] [nvarchar](30) NOT NULL,
	[SequenceYear] [smallint] NOT NULL,
	[Prefix] [nvarchar](20) NOT NULL,
	[NextValue] [bigint] NOT NULL,
	[Padding] [tinyint] NOT NULL,
	[UpdatedAt] [datetime2](0) NOT NULL,
 CONSTRAINT [PK_NumberSequences] PRIMARY KEY CLUSTERED 
(
	[SequenceCode] ASC,
	[SequenceYear] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
) ON [PRIMARY]

GO
ALTER TABLE [app].[NumberSequences] ADD  CONSTRAINT [DF_NumberSequences_NextValue]  DEFAULT ((0)) FOR [NextValue]
GO
ALTER TABLE [app].[NumberSequences] ADD  CONSTRAINT [DF_NumberSequences_Padding]  DEFAULT ((6)) FOR [Padding]
GO
ALTER TABLE [app].[NumberSequences] ADD  CONSTRAINT [DF_NumberSequences_UpdatedAt]  DEFAULT (sysdatetime()) FOR [UpdatedAt]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE TABLE [audit].[AuditLogs](
	[AuditLogID] [bigint] IDENTITY(1,1) NOT NULL,
	[UserID] [int] NULL,
	[ActionName] [nvarchar](100) NOT NULL,
	[EntityName] [nvarchar](150) NULL,
	[EntityID] [nvarchar](100) NULL,
	[OldValue] [nvarchar](max) NULL,
	[NewValue] [nvarchar](max) NULL,
	[IPAddress] [nvarchar](64) NULL,
	[UserAgent] [nvarchar](500) NULL,
	[CreatedAt] [datetime2](0) NOT NULL,
	[ScreenName] [nvarchar](150) NULL,
	[OperationType] [nvarchar](80) NULL,
	[PatientID] [int] NULL,
	[DialysisSessionID] [bigint] NULL,
	[VoucherNo] [nvarchar](50) NULL,
	[Notes] [nvarchar](1000) NULL,
	[WorkstationName] [nvarchar](150) NULL,
	[PatientFileNo] [nvarchar](50) NULL,
	[ReasonText] [nvarchar](1000) NULL,
	[IsSensitive] [bit] NOT NULL,
 CONSTRAINT [PK_AuditLogs] PRIMARY KEY CLUSTERED 
(
	[AuditLogID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
) ON [PRIMARY] TEXTIMAGE_ON [PRIMARY]

GO
SET ANSI_PADDING ON

GO
CREATE NONCLUSTERED INDEX [IX_AuditLogs_Filters] ON [audit].[AuditLogs]
(
	[CreatedAt] ASC,
	[UserID] ASC,
	[PatientID] ASC,
	[DialysisSessionID] ASC
)
INCLUDE ( 	[ActionName],
	[EntityName],
	[EntityID],
	[VoucherNo],
	[ScreenName],
	[OperationType]) WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
GO
SET ANSI_PADDING ON

GO
CREATE NONCLUSTERED INDEX [IX_AuditLogs_Search] ON [audit].[AuditLogs]
(
	[CreatedAt] ASC,
	[UserID] ASC,
	[ActionName] ASC
)
INCLUDE ( 	[EntityName],
	[EntityID],
	[PatientID],
	[DialysisSessionID],
	[VoucherNo]) WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
GO
ALTER TABLE [audit].[AuditLogs] ADD  CONSTRAINT [DF_AuditLogs_CreatedAt]  DEFAULT (sysdatetime()) FOR [CreatedAt]
GO
ALTER TABLE [audit].[AuditLogs] ADD  CONSTRAINT [DF_AuditLogs_IsSensitive]  DEFAULT ((0)) FOR [IsSensitive]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE TABLE [clinical].[CurrentMedications](
	[CurrentMedicationID] [int] IDENTITY(1,1) NOT NULL,
	[PatientID] [int] NOT NULL,
	[MedicationName] [nvarchar](200) NOT NULL,
	[DoseText] [nvarchar](100) NULL,
	[RouteID] [tinyint] NULL,
	[FrequencyText] [nvarchar](100) NULL,
	[StartDate] [date] NULL,
	[EndDate] [date] NULL,
	[PrescribedByStaffID] [int] NULL,
	[Notes] [nvarchar](1000) NULL,
	[IsActive] [bit] NOT NULL,
 CONSTRAINT [PK_CurrentMedications] PRIMARY KEY CLUSTERED 
(
	[CurrentMedicationID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
) ON [PRIMARY]

GO
ALTER TABLE [clinical].[CurrentMedications] ADD  CONSTRAINT [DF_CurrentMedications_IsActive]  DEFAULT ((1)) FOR [IsActive]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE TABLE [clinical].[DoctorClinicalDecisions](
	[DoctorClinicalDecisionID] [bigint] IDENTITY(1,1) NOT NULL,
	[PatientID] [int] NOT NULL,
	[DialysisSessionID] [bigint] NULL,
	[DoctorStaffID] [int] NULL,
	[DecisionType] [nvarchar](50) NOT NULL,
	[DecisionText] [nvarchar](2000) NOT NULL,
	[RelatedLabResultID] [bigint] NULL,
	[RelatedMedicationBagID] [bigint] NULL,
	[RequiresFollowUp] [bit] NOT NULL,
	[FollowUpDate] [date] NULL,
	[CreatedByUserID] [int] NULL,
	[CreatedAt] [datetime2](7) NOT NULL,
PRIMARY KEY CLUSTERED 
(
	[DoctorClinicalDecisionID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
) ON [PRIMARY]

GO
ALTER TABLE [clinical].[DoctorClinicalDecisions] ADD  CONSTRAINT [DF_DoctorClinicalDecisions_RequiresFollowUp]  DEFAULT ((0)) FOR [RequiresFollowUp]
GO
ALTER TABLE [clinical].[DoctorClinicalDecisions] ADD  CONSTRAINT [DF_DoctorClinicalDecisions_CreatedAt]  DEFAULT (sysdatetime()) FOR [CreatedAt]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE TABLE [clinical].[ManagementPlans](
	[ManagementPlanID] [int] IDENTITY(1,1) NOT NULL,
	[PatientID] [int] NOT NULL,
	[MonthlyEvaluationID] [int] NULL,
	[PlanDate] [date] NOT NULL,
	[PlanType] [nvarchar](100) NULL,
	[PlanText] [nvarchar](3000) NOT NULL,
	[PriorityText] [nvarchar](100) NULL,
	[DueDate] [date] NULL,
	[AssignedToStaffID] [int] NULL,
	[StatusText] [nvarchar](100) NOT NULL,
	[ClosedAt] [datetime2](0) NULL,
	[CreatedByUserID] [int] NULL,
	[CreatedAt] [datetime2](0) NOT NULL,
 CONSTRAINT [PK_ManagementPlans] PRIMARY KEY CLUSTERED 
(
	[ManagementPlanID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
) ON [PRIMARY]

GO
ALTER TABLE [clinical].[ManagementPlans] ADD  CONSTRAINT [DF_ManagementPlans_Status]  DEFAULT (N'Open') FOR [StatusText]
GO
ALTER TABLE [clinical].[ManagementPlans] ADD  CONSTRAINT [DF_ManagementPlans_CreatedAt]  DEFAULT (sysdatetime()) FOR [CreatedAt]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE TABLE [clinical].[MonthlyEvaluations](
	[MonthlyEvaluationID] [int] IDENTITY(1,1) NOT NULL,
	[PatientID] [int] NOT NULL,
	[EvaluationMonth] [tinyint] NOT NULL,
	[EvaluationYear] [smallint] NOT NULL,
	[EvaluationDate] [date] NOT NULL,
	[EvaluatingDoctorID] [int] NOT NULL,
	[GeneralExam] [nvarchar](1000) NULL,
	[CardiovascularExam] [nvarchar](1000) NULL,
	[AVFExam] [nvarchar](1000) NULL,
	[RespiratoryExam] [nvarchar](1000) NULL,
	[AbdomenExam] [nvarchar](1000) NULL,
	[CNSExam] [nvarchar](1000) NULL,
	[MusculoskeletalExam] [nvarchar](1000) NULL,
	[PsychologicalStatus] [nvarchar](1000) NULL,
	[BloodTransfusion] [nvarchar](1000) NULL,
	[MedicationChanges] [nvarchar](1000) NULL,
	[Consultations] [nvarchar](1000) NULL,
	[Advice] [nvarchar](1000) NULL,
	[ECGRequired] [bit] NOT NULL,
	[EchoRequired] [bit] NOT NULL,
	[UltrasoundRequired] [bit] NOT NULL,
	[XRayRequired] [bit] NOT NULL,
	[TransplantPlan] [nvarchar](1000) NULL,
	[DoctorNotes] [nvarchar](2000) NULL,
	[ClinicalRiskScore] [decimal](8, 2) NULL,
	[CreatedAt] [datetime2](0) NOT NULL,
	[CreatedByUserID] [int] NULL,
 CONSTRAINT [PK_MonthlyEvaluations] PRIMARY KEY CLUSTERED 
(
	[MonthlyEvaluationID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY],
 CONSTRAINT [UQ_MonthlyEvaluations_Patient_Month] UNIQUE NONCLUSTERED 
(
	[PatientID] ASC,
	[EvaluationYear] ASC,
	[EvaluationMonth] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
) ON [PRIMARY]

GO
ALTER TABLE [clinical].[MonthlyEvaluations] ADD  CONSTRAINT [DF_MonthlyEvaluations_ECG]  DEFAULT ((0)) FOR [ECGRequired]
GO
ALTER TABLE [clinical].[MonthlyEvaluations] ADD  CONSTRAINT [DF_MonthlyEvaluations_Echo]  DEFAULT ((0)) FOR [EchoRequired]
GO
ALTER TABLE [clinical].[MonthlyEvaluations] ADD  CONSTRAINT [DF_MonthlyEvaluations_US]  DEFAULT ((0)) FOR [UltrasoundRequired]
GO
ALTER TABLE [clinical].[MonthlyEvaluations] ADD  CONSTRAINT [DF_MonthlyEvaluations_XRay]  DEFAULT ((0)) FOR [XRayRequired]
GO
ALTER TABLE [clinical].[MonthlyEvaluations] ADD  CONSTRAINT [DF_MonthlyEvaluations_CreatedAt]  DEFAULT (sysdatetime()) FOR [CreatedAt]
GO
ALTER TABLE [clinical].[MonthlyEvaluations]  WITH CHECK ADD  CONSTRAINT [CK_MonthlyEvaluations_Month] CHECK  (([EvaluationMonth]>=(1) AND [EvaluationMonth]<=(12)))
GO
ALTER TABLE [clinical].[MonthlyEvaluations] CHECK CONSTRAINT [CK_MonthlyEvaluations_Month]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE TABLE [clinical].[PatientDiagnoses](
	[PatientDiagnosisID] [int] IDENTITY(1,1) NOT NULL,
	[PatientID] [int] NOT NULL,
	[DiagnosisCode] [nvarchar](50) NULL,
	[DiagnosisName] [nvarchar](250) NOT NULL,
	[DiagnosisType] [nvarchar](50) NULL,
	[DiagnosedAt] [date] NULL,
	[Notes] [nvarchar](1000) NULL,
	[IsActive] [bit] NOT NULL,
	[CreatedByUserID] [int] NULL,
	[CreatedAt] [datetime2](0) NOT NULL,
 CONSTRAINT [PK_PatientDiagnoses] PRIMARY KEY CLUSTERED 
(
	[PatientDiagnosisID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
) ON [PRIMARY]

GO
ALTER TABLE [clinical].[PatientDiagnoses] ADD  CONSTRAINT [DF_PatientDiagnoses_IsActive]  DEFAULT ((1)) FOR [IsActive]
GO
ALTER TABLE [clinical].[PatientDiagnoses] ADD  CONSTRAINT [DF_PatientDiagnoses_CreatedAt]  DEFAULT (sysdatetime()) FOR [CreatedAt]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE TABLE [clinical].[PatientReferrals](
	[PatientReferralID] [bigint] IDENTITY(1,1) NOT NULL,
	[ReferralNo] [nvarchar](50) NOT NULL,
	[PatientID] [int] NOT NULL,
	[FromFacilityID] [int] NULL,
	[ToFacilityID] [int] NOT NULL,
	[ReferralStatusID] [tinyint] NOT NULL,
	[ReferralDate] [datetime2](0) NOT NULL,
	[ReferralReason] [nvarchar](1000) NOT NULL,
	[ClinicalSummary] [nvarchar](max) NULL,
	[EmergencyFlag] [bit] NOT NULL,
	[SentAt] [datetime2](0) NULL,
	[ResponseAt] [datetime2](0) NULL,
	[ResponseNotes] [nvarchar](2000) NULL,
	[CreatedByUserID] [int] NULL,
	[CreatedAt] [datetime2](0) NOT NULL,
 CONSTRAINT [PK_PatientReferrals] PRIMARY KEY CLUSTERED 
(
	[PatientReferralID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY],
 CONSTRAINT [UQ_PatientReferrals_ReferralNo] UNIQUE NONCLUSTERED 
(
	[ReferralNo] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
) ON [PRIMARY] TEXTIMAGE_ON [PRIMARY]

GO
ALTER TABLE [clinical].[PatientReferrals] ADD  CONSTRAINT [DF_PatientReferrals_Status]  DEFAULT ((1)) FOR [ReferralStatusID]
GO
ALTER TABLE [clinical].[PatientReferrals] ADD  CONSTRAINT [DF_PatientReferrals_Emergency]  DEFAULT ((0)) FOR [EmergencyFlag]
GO
ALTER TABLE [clinical].[PatientReferrals] ADD  CONSTRAINT [DF_PatientReferrals_CreatedAt]  DEFAULT (sysdatetime()) FOR [CreatedAt]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE TABLE [clinical].[PatientRiskFlags](
	[PatientRiskFlagID] [bigint] IDENTITY(1,1) NOT NULL,
	[PatientID] [int] NOT NULL,
	[RiskCode] [nvarchar](50) NOT NULL,
	[RiskTitle] [nvarchar](200) NOT NULL,
	[RiskDetails] [nvarchar](1000) NULL,
	[SeverityCode] [nvarchar](20) NOT NULL,
	[SourceType] [nvarchar](50) NULL,
	[SourceRecordID] [bigint] NULL,
	[IsOpen] [bit] NOT NULL,
	[ClosedByUserID] [int] NULL,
	[ClosedAt] [datetime2](7) NULL,
	[CreatedAt] [datetime2](7) NOT NULL,
PRIMARY KEY CLUSTERED 
(
	[PatientRiskFlagID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
) ON [PRIMARY]

GO
ALTER TABLE [clinical].[PatientRiskFlags] ADD  CONSTRAINT [DF_PatientRiskFlags_Severity]  DEFAULT (N'WARNING') FOR [SeverityCode]
GO
ALTER TABLE [clinical].[PatientRiskFlags] ADD  CONSTRAINT [DF_PatientRiskFlags_IsOpen]  DEFAULT ((1)) FOR [IsOpen]
GO
ALTER TABLE [clinical].[PatientRiskFlags] ADD  CONSTRAINT [DF_PatientRiskFlags_CreatedAt]  DEFAULT (sysdatetime()) FOR [CreatedAt]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE TABLE [clinical].[PatientSurgicalHistory](
	[PatientSurgicalHistoryID] [bigint] IDENTITY(1,1) NOT NULL,
	[PatientID] [int] NOT NULL,
	[SurgeryName] [nvarchar](250) NOT NULL,
	[SurgeryDate] [date] NULL,
	[HospitalName] [nvarchar](250) NULL,
	[SurgeonName] [nvarchar](200) NULL,
	[Complications] [nvarchar](1000) NULL,
	[Notes] [nvarchar](1000) NULL,
	[CreatedByUserID] [int] NULL,
	[CreatedAt] [datetime2](0) NOT NULL,
 CONSTRAINT [PK_PatientSurgicalHistory] PRIMARY KEY CLUSTERED 
(
	[PatientSurgicalHistoryID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
) ON [PRIMARY]

GO
ALTER TABLE [clinical].[PatientSurgicalHistory] ADD  CONSTRAINT [DF_PatientSurgicalHistory_CreatedAt]  DEFAULT (sysdatetime()) FOR [CreatedAt]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE TABLE [clinical].[PatientVascularAccess](
	[PatientVascularAccessID] [int] IDENTITY(1,1) NOT NULL,
	[PatientID] [int] NOT NULL,
	[AccessTypeID] [tinyint] NOT NULL,
	[AccessLocation] [nvarchar](150) NULL,
	[CreatedOn] [date] NULL,
	[StatusText] [nvarchar](100) NULL,
	[Notes] [nvarchar](1000) NULL,
	[IsCurrent] [bit] NOT NULL,
 CONSTRAINT [PK_PatientVascularAccess] PRIMARY KEY CLUSTERED 
(
	[PatientVascularAccessID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
) ON [PRIMARY]

GO
ALTER TABLE [clinical].[PatientVascularAccess] ADD  CONSTRAINT [DF_PatientVascularAccess_IsCurrent]  DEFAULT ((1)) FOR [IsCurrent]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE TABLE [clinical].[PatientVisitActions](
	[PatientVisitActionID] [bigint] IDENTITY(1,1) NOT NULL,
	[PatientVisitID] [bigint] NOT NULL,
	[ActionType] [nvarchar](100) NOT NULL,
	[ActionText] [nvarchar](2000) NOT NULL,
	[DueDate] [date] NULL,
	[IsCompleted] [bit] NOT NULL,
	[CompletedAt] [datetime2](0) NULL,
	[CompletedByUserID] [int] NULL,
 CONSTRAINT [PK_PatientVisitActions] PRIMARY KEY CLUSTERED 
(
	[PatientVisitActionID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
) ON [PRIMARY]

GO
ALTER TABLE [clinical].[PatientVisitActions] ADD  CONSTRAINT [DF_PatientVisitActions_IsCompleted]  DEFAULT ((0)) FOR [IsCompleted]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE TABLE [clinical].[PatientVisits](
	[PatientVisitID] [bigint] IDENTITY(1,1) NOT NULL,
	[PatientID] [int] NOT NULL,
	[VisitNo] [nvarchar](50) NOT NULL,
	[VisitDateTime] [datetime2](0) NOT NULL,
	[VisitType] [nvarchar](100) NOT NULL,
	[DepartmentID] [int] NULL,
	[DoctorStaffID] [int] NULL,
	[DialysisSessionID] [bigint] NULL,
	[ChiefComplaint] [nvarchar](1000) NULL,
	[ClinicalFindings] [nvarchar](2000) NULL,
	[DoctorNotes] [nvarchar](2000) NULL,
	[Recommendations] [nvarchar](2000) NULL,
	[NextVisitDate] [date] NULL,
	[CreatedByUserID] [int] NULL,
	[CreatedAt] [datetime2](0) NOT NULL,
 CONSTRAINT [PK_PatientVisits] PRIMARY KEY CLUSTERED 
(
	[PatientVisitID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY],
 CONSTRAINT [UQ_PatientVisits_VisitNo] UNIQUE NONCLUSTERED 
(
	[VisitNo] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
) ON [PRIMARY]

GO
CREATE NONCLUSTERED INDEX [IX_PatientVisits_Patient_Date] ON [clinical].[PatientVisits]
(
	[PatientID] ASC,
	[VisitDateTime] DESC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
GO
ALTER TABLE [clinical].[PatientVisits] ADD  CONSTRAINT [DF_PatientVisits_CreatedAt]  DEFAULT (sysdatetime()) FOR [CreatedAt]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE TABLE [core].[Beds](
	[BedID] [int] IDENTITY(1,1) NOT NULL,
	[RoomID] [int] NOT NULL,
	[BedCode] [nvarchar](50) NOT NULL,
	[BedNameAr] [nvarchar](100) NULL,
	[IsActive] [bit] NOT NULL,
 CONSTRAINT [PK_Beds] PRIMARY KEY CLUSTERED 
(
	[BedID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY],
 CONSTRAINT [UQ_Beds_Room_Code] UNIQUE NONCLUSTERED 
(
	[RoomID] ASC,
	[BedCode] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
) ON [PRIMARY]

GO
ALTER TABLE [core].[Beds] ADD  CONSTRAINT [DF_Beds_IsActive]  DEFAULT ((1)) FOR [IsActive]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE TABLE [core].[Departments](
	[DepartmentID] [int] IDENTITY(1,1) NOT NULL,
	[DepartmentCode] [nvarchar](50) NULL,
	[DepartmentNameAr] [nvarchar](200) NOT NULL,
	[DepartmentNameEn] [nvarchar](200) NULL,
	[ParentDepartmentID] [int] NULL,
	[IsClinical] [bit] NOT NULL,
	[IsActive] [bit] NOT NULL,
	[CreatedAt] [datetime2](0) NOT NULL,
	[UpdatedAt] [datetime2](0) NULL,
 CONSTRAINT [PK_Departments] PRIMARY KEY CLUSTERED 
(
	[DepartmentID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
) ON [PRIMARY]

GO
SET ANSI_PADDING ON

GO
CREATE UNIQUE NONCLUSTERED INDEX [UX_Departments_Code_NotNull] ON [core].[Departments]
(
	[DepartmentCode] ASC
)
WHERE ([DepartmentCode] IS NOT NULL)
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, IGNORE_DUP_KEY = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
GO
ALTER TABLE [core].[Departments] ADD  CONSTRAINT [DF_Departments_IsClinical]  DEFAULT ((0)) FOR [IsClinical]
GO
ALTER TABLE [core].[Departments] ADD  CONSTRAINT [DF_Departments_IsActive]  DEFAULT ((1)) FOR [IsActive]
GO
ALTER TABLE [core].[Departments] ADD  CONSTRAINT [DF_Departments_CreatedAt]  DEFAULT (sysdatetime()) FOR [CreatedAt]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE TABLE [core].[ExternalFacilities](
	[ExternalFacilityID] [int] IDENTITY(1,1) NOT NULL,
	[FacilityCode] [nvarchar](50) NULL,
	[FacilityNameAr] [nvarchar](250) NOT NULL,
	[FacilityNameEn] [nvarchar](250) NULL,
	[FacilityType] [nvarchar](100) NULL,
	[CityName] [nvarchar](150) NULL,
	[PhoneNo] [nvarchar](50) NULL,
	[Email] [nvarchar](150) NULL,
	[AddressText] [nvarchar](500) NULL,
	[IsActive] [bit] NOT NULL,
 CONSTRAINT [PK_ExternalFacilities] PRIMARY KEY CLUSTERED 
(
	[ExternalFacilityID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
) ON [PRIMARY]

GO
SET ANSI_PADDING ON

GO
CREATE UNIQUE NONCLUSTERED INDEX [UX_ExternalFacilities_Code_NotNull] ON [core].[ExternalFacilities]
(
	[FacilityCode] ASC
)
WHERE ([FacilityCode] IS NOT NULL)
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, IGNORE_DUP_KEY = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
GO
ALTER TABLE [core].[ExternalFacilities] ADD  CONSTRAINT [DF_ExternalFacilities_IsActive]  DEFAULT ((1)) FOR [IsActive]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE TABLE [core].[PatientAddressHistory](
	[PatientAddressHistoryID] [bigint] IDENTITY(1,1) NOT NULL,
	[PatientID] [int] NOT NULL,
	[CityID] [int] NULL,
	[CityName] [nvarchar](150) NULL,
	[GeographicRegionID] [int] NULL,
	[RegionName] [nvarchar](150) NULL,
	[AddressText] [nvarchar](500) NULL,
	[DistanceKm] [decimal](10, 2) NULL,
	[SourceFacilityID] [int] NULL,
	[SourceFacilityName] [nvarchar](200) NULL,
	[IsCurrent] [bit] NOT NULL,
	[EffectiveFrom] [date] NOT NULL,
	[EffectiveTo] [date] NULL,
	[Notes] [nvarchar](500) NULL,
	[CreatedByUserID] [int] NULL,
	[CreatedAt] [datetime2](7) NOT NULL,
PRIMARY KEY CLUSTERED 
(
	[PatientAddressHistoryID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
) ON [PRIMARY]

GO
ALTER TABLE [core].[PatientAddressHistory] ADD  CONSTRAINT [DF_PatientAddressHistory_IsCurrent]  DEFAULT ((1)) FOR [IsCurrent]
GO
ALTER TABLE [core].[PatientAddressHistory] ADD  CONSTRAINT [DF_PatientAddressHistory_EffectiveFrom]  DEFAULT (CONVERT([date],getdate())) FOR [EffectiveFrom]
GO
ALTER TABLE [core].[PatientAddressHistory] ADD  CONSTRAINT [DF_PatientAddressHistory_CreatedAt]  DEFAULT (sysdatetime()) FOR [CreatedAt]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE TABLE [core].[PatientAllergies](
	[PatientAllergyID] [int] IDENTITY(1,1) NOT NULL,
	[PatientID] [int] NOT NULL,
	[AllergyName] [nvarchar](200) NOT NULL,
	[ReactionText] [nvarchar](500) NULL,
	[SeverityText] [nvarchar](100) NULL,
	[IsActive] [bit] NOT NULL,
	[CreatedAt] [datetime2](0) NOT NULL,
 CONSTRAINT [PK_PatientAllergies] PRIMARY KEY CLUSTERED 
(
	[PatientAllergyID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
) ON [PRIMARY]

GO
ALTER TABLE [core].[PatientAllergies] ADD  CONSTRAINT [DF_PatientAllergies_IsActive]  DEFAULT ((1)) FOR [IsActive]
GO
ALTER TABLE [core].[PatientAllergies] ADD  CONSTRAINT [DF_PatientAllergies_CreatedAt]  DEFAULT (sysdatetime()) FOR [CreatedAt]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE TABLE [core].[PatientCardScans](
	[PatientCardScanID] [bigint] IDENTITY(1,1) NOT NULL,
	[PatientSmartCardID] [bigint] NULL,
	[PatientID] [int] NOT NULL,
	[ScanPurpose] [nvarchar](100) NOT NULL,
	[DialysisSessionID] [bigint] NULL,
	[IsSuccessful] [bit] NOT NULL,
	[FailureReason] [nvarchar](500) NULL,
	[ScannedByUserID] [int] NULL,
	[ScannedAt] [datetime2](0) NOT NULL,
	[DeviceInfo] [nvarchar](300) NULL,
 CONSTRAINT [PK_PatientCardScans] PRIMARY KEY CLUSTERED 
(
	[PatientCardScanID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
) ON [PRIMARY]

GO
CREATE NONCLUSTERED INDEX [IX_PatientCardScans_Patient] ON [core].[PatientCardScans]
(
	[PatientID] ASC,
	[ScannedAt] DESC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
GO
ALTER TABLE [core].[PatientCardScans] ADD  CONSTRAINT [DF_PatientCardScans_ScannedAt]  DEFAULT (sysdatetime()) FOR [ScannedAt]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE TABLE [core].[PatientComorbidities](
	[PatientComorbidityID] [int] IDENTITY(1,1) NOT NULL,
	[PatientID] [int] NOT NULL,
	[DiseaseName] [nvarchar](200) NOT NULL,
	[DiagnosedAt] [date] NULL,
	[Notes] [nvarchar](1000) NULL,
	[IsActive] [bit] NOT NULL,
 CONSTRAINT [PK_PatientComorbidities] PRIMARY KEY CLUSTERED 
(
	[PatientComorbidityID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
) ON [PRIMARY]

GO
ALTER TABLE [core].[PatientComorbidities] ADD  CONSTRAINT [DF_PatientComorbidities_IsActive]  DEFAULT ((1)) FOR [IsActive]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE TABLE [core].[PatientConsents](
	[PatientConsentID] [bigint] IDENTITY(1,1) NOT NULL,
	[PatientID] [int] NOT NULL,
	[ConsentCode] [nvarchar](50) NULL,
	[ConsentTitle] [nvarchar](200) NOT NULL,
	[ConsentText] [nvarchar](max) NULL,
	[ConsentDate] [date] NOT NULL,
	[ValidUntil] [date] NULL,
	[IsSigned] [bit] NOT NULL,
	[SignedByName] [nvarchar](200) NULL,
	[WitnessName] [nvarchar](200) NULL,
	[PatientDocumentID] [int] NULL,
	[CreatedByUserID] [int] NULL,
	[CreatedAt] [datetime2](0) NOT NULL,
 CONSTRAINT [PK_PatientConsents] PRIMARY KEY CLUSTERED 
(
	[PatientConsentID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
) ON [PRIMARY] TEXTIMAGE_ON [PRIMARY]

GO
ALTER TABLE [core].[PatientConsents] ADD  CONSTRAINT [DF_PatientConsents_IsSigned]  DEFAULT ((0)) FOR [IsSigned]
GO
ALTER TABLE [core].[PatientConsents] ADD  CONSTRAINT [DF_PatientConsents_CreatedAt]  DEFAULT (sysdatetime()) FOR [CreatedAt]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE TABLE [core].[PatientContacts](
	[PatientContactID] [int] IDENTITY(1,1) NOT NULL,
	[PatientID] [int] NOT NULL,
	[ContactName] [nvarchar](200) NOT NULL,
	[Relationship] [nvarchar](100) NULL,
	[MobileNo] [nvarchar](30) NULL,
	[PhoneNo] [nvarchar](30) NULL,
	[AddressText] [nvarchar](500) NULL,
	[IsPrimary] [bit] NOT NULL,
 CONSTRAINT [PK_PatientContacts] PRIMARY KEY CLUSTERED 
(
	[PatientContactID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
) ON [PRIMARY]

GO
ALTER TABLE [core].[PatientContacts] ADD  CONSTRAINT [DF_PatientContacts_IsPrimary]  DEFAULT ((0)) FOR [IsPrimary]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE TABLE [core].[PatientDoctorAssignments](
	[PatientDoctorAssignmentID] [bigint] IDENTITY(1,1) NOT NULL,
	[PatientID] [int] NOT NULL,
	[DoctorStaffID] [int] NOT NULL,
	[AssignmentType] [nvarchar](100) NOT NULL,
	[StartDate] [date] NOT NULL,
	[EndDate] [date] NULL,
	[IsPrimary] [bit] NOT NULL,
	[Notes] [nvarchar](1000) NULL,
	[CreatedByUserID] [int] NULL,
	[CreatedAt] [datetime2](0) NOT NULL,
 CONSTRAINT [PK_PatientDoctorAssignments] PRIMARY KEY CLUSTERED 
(
	[PatientDoctorAssignmentID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
) ON [PRIMARY]

GO
CREATE NONCLUSTERED INDEX [IX_PatientDoctorAssignments_Current] ON [core].[PatientDoctorAssignments]
(
	[PatientID] ASC,
	[DoctorStaffID] ASC,
	[IsPrimary] ASC,
	[EndDate] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
GO
CREATE NONCLUSTERED INDEX [IX_PatientDoctorAssignments_Patient] ON [core].[PatientDoctorAssignments]
(
	[PatientID] ASC,
	[IsPrimary] ASC,
	[StartDate] DESC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
GO
ALTER TABLE [core].[PatientDoctorAssignments] ADD  CONSTRAINT [DF_PatientDoctorAssignments_Type]  DEFAULT (N'PRIMARY') FOR [AssignmentType]
GO
ALTER TABLE [core].[PatientDoctorAssignments] ADD  CONSTRAINT [DF_PatientDoctorAssignments_IsPrimary]  DEFAULT ((1)) FOR [IsPrimary]
GO
ALTER TABLE [core].[PatientDoctorAssignments] ADD  CONSTRAINT [DF_PatientDoctorAssignments_CreatedAt]  DEFAULT (sysdatetime()) FOR [CreatedAt]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE TABLE [core].[PatientDocuments](
	[PatientDocumentID] [int] IDENTITY(1,1) NOT NULL,
	[PatientID] [int] NOT NULL,
	[DocumentTitle] [nvarchar](200) NOT NULL,
	[DocumentType] [nvarchar](100) NULL,
	[FilePath] [nvarchar](500) NOT NULL,
	[FileSizeBytes] [bigint] NULL,
	[UploadedAt] [datetime2](0) NOT NULL,
	[UploadedByUserID] [int] NULL,
	[IsDeleted] [bit] NOT NULL,
	[DocumentTypeID] [int] NULL,
	[DocumentDate] [date] NULL,
	[SearchKeywords] [nvarchar](500) NULL,
	[IsLegalConsent] [bit] NOT NULL,
	[SignedByPatient] [bit] NOT NULL,
	[DocumentCode] [nvarchar](50) NULL,
	[OriginalFileName] [nvarchar](255) NULL,
	[FileExtension] [nvarchar](20) NULL,
	[RelatedEntityName] [nvarchar](100) NULL,
	[RelatedEntityID] [bigint] NULL,
	[PhysicalFilePath] [nvarchar](1000) NULL,
	[IsExternal] [bit] NOT NULL,
	[SourceFacilityName] [nvarchar](300) NULL,
 CONSTRAINT [PK_PatientDocuments] PRIMARY KEY CLUSTERED 
(
	[PatientDocumentID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
) ON [PRIMARY]

GO
CREATE NONCLUSTERED INDEX [IX_PatientDocuments_Patient] ON [core].[PatientDocuments]
(
	[PatientID] ASC,
	[IsDeleted] ASC
)
INCLUDE ( 	[IsExternal],
	[UploadedAt]) WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
GO
ALTER TABLE [core].[PatientDocuments] ADD  CONSTRAINT [DF_PatientDocuments_UploadedAt]  DEFAULT (sysdatetime()) FOR [UploadedAt]
GO
ALTER TABLE [core].[PatientDocuments] ADD  CONSTRAINT [DF_PatientDocuments_IsDeleted]  DEFAULT ((0)) FOR [IsDeleted]
GO
ALTER TABLE [core].[PatientDocuments] ADD  CONSTRAINT [DF_PatientDocuments_IsLegalConsent]  DEFAULT ((0)) FOR [IsLegalConsent]
GO
ALTER TABLE [core].[PatientDocuments] ADD  CONSTRAINT [DF_PatientDocuments_SignedByPatient]  DEFAULT ((0)) FOR [SignedByPatient]
GO
ALTER TABLE [core].[PatientDocuments] ADD  CONSTRAINT [DF_PatientDocuments_IsExternal]  DEFAULT ((0)) FOR [IsExternal]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE TABLE [core].[PatientOutcomeEvents](
	[PatientOutcomeEventID] [bigint] IDENTITY(1,1) NOT NULL,
	[PatientID] [int] NOT NULL,
	[OutcomeType] [nvarchar](50) NOT NULL,
	[OutcomeDate] [datetime2](0) NOT NULL,
	[OutcomePlace] [nvarchar](250) NULL,
	[CauseText] [nvarchar](1000) NULL,
	[DestinationCenterName] [nvarchar](250) NULL,
	[DestinationHospitalName] [nvarchar](250) NULL,
	[LastDialysisSessionID] [bigint] NULL,
	[ResponsibleDoctorID] [int] NULL,
	[LastComplications] [nvarchar](2000) NULL,
	[AdministrativeNotes] [nvarchar](2000) NULL,
	[CreatedAt] [datetime2](0) NOT NULL,
	[CreatedByUserID] [int] NULL,
 CONSTRAINT [PK_PatientOutcomeEvents] PRIMARY KEY CLUSTERED 
(
	[PatientOutcomeEventID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
) ON [PRIMARY]

GO
CREATE NONCLUSTERED INDEX [IX_PatientOutcomeEvents_Patient] ON [core].[PatientOutcomeEvents]
(
	[PatientID] ASC,
	[OutcomeDate] DESC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
GO
ALTER TABLE [core].[PatientOutcomeEvents] ADD  CONSTRAINT [DF_PatientOutcomeEvents_CreatedAt]  DEFAULT (sysdatetime()) FOR [CreatedAt]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE TABLE [core].[PatientReferralSources](
	[PatientReferralSourceID] [bigint] IDENTITY(1,1) NOT NULL,
	[PatientID] [int] NOT NULL,
	[ReferralSourceType] [nvarchar](50) NOT NULL,
	[SourceCityID] [int] NULL,
	[SourceCityName] [nvarchar](150) NULL,
	[SourceFacilityID] [int] NULL,
	[SourceFacilityName] [nvarchar](200) NULL,
	[ReferralDate] [date] NULL,
	[ReferralReason] [nvarchar](500) NULL,
	[IsCurrent] [bit] NOT NULL,
	[CreatedByUserID] [int] NULL,
	[CreatedAt] [datetime2](7) NOT NULL,
PRIMARY KEY CLUSTERED 
(
	[PatientReferralSourceID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
) ON [PRIMARY]

GO
ALTER TABLE [core].[PatientReferralSources] ADD  CONSTRAINT [DF_PatientReferralSources_IsCurrent]  DEFAULT ((1)) FOR [IsCurrent]
GO
ALTER TABLE [core].[PatientReferralSources] ADD  CONSTRAINT [DF_PatientReferralSources_CreatedAt]  DEFAULT (sysdatetime()) FOR [CreatedAt]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE TABLE [core].[Patients](
	[PatientID] [int] IDENTITY(1,1) NOT NULL,
	[MedicalRecordNo] [nvarchar](50) NOT NULL,
	[NationalNo] [nvarchar](50) NULL,
	[FullNameAr] [nvarchar](250) NOT NULL,
	[FullNameEn] [nvarchar](250) NULL,
	[GenderID] [tinyint] NOT NULL,
	[DateOfBirth] [date] NULL,
	[MaritalStatusID] [tinyint] NULL,
	[BloodGroupID] [tinyint] NULL,
	[MobileNo] [nvarchar](30) NULL,
	[PhoneNo] [nvarchar](30) NULL,
	[AddressText] [nvarchar](500) NULL,
	[PhotoPath] [nvarchar](500) NULL,
	[QRCodeValue] [nvarchar](200) NULL,
	[CurrentInfectionTypeID] [tinyint] NOT NULL,
	[PrimaryDepartmentID] [int] NULL,
	[SupervisingDoctorID] [int] NULL,
	[FirstDialysisDate] [date] NULL,
	[RegularDialysisDays] [nvarchar](100) NULL,
	[PreferredShiftTypeID] [tinyint] NULL,
	[PatientStatusID] [tinyint] NOT NULL,
	[IsDeceased] [bit] NOT NULL,
	[DeceasedAt] [datetime2](0) NULL,
	[CreatedAt] [datetime2](0) NOT NULL,
	[CreatedByUserID] [int] NULL,
	[UpdatedAt] [datetime2](0) NULL,
	[UpdatedByUserID] [int] NULL,
	[RowVersion] [timestamp] NOT NULL,
	[GeographicRegionID] [int] NULL,
	[CityName] [nvarchar](150) NULL,
	[IdentityVerifiedAt] [datetime2](0) NULL,
	[IdentityVerifiedByUserID] [int] NULL,
	[NationalityID] [int] NULL,
	[CityID] [int] NULL,
	[ContactPersonName] [nvarchar](200) NULL,
	[EmergencyPhone] [nvarchar](50) NULL,
	[Occupation] [nvarchar](150) NULL,
	[RegistrationDate] [date] NULL,
	[PrimaryDiagnosis] [nvarchar](500) NULL,
	[KidneyFailureCause] [nvarchar](500) NULL,
	[ChronicDiseasesText] [nvarchar](1000) NULL,
	[HasDiabetes] [bit] NOT NULL,
	[HasHypertension] [bit] NOT NULL,
	[HasHeartDisease] [bit] NOT NULL,
	[HasLiverDisease] [bit] NOT NULL,
	[OtherDiseasesText] [nvarchar](1000) NULL,
	[DrugAllergiesText] [nvarchar](1000) NULL,
	[AdditionalMedicalNotes] [nvarchar](2000) NULL,
	[CurrentTreatmentGroupID] [int] NULL,
	[RegistrationNo] [nvarchar](50) NULL,
	[CardLockedAt] [datetime2](0) NULL,
	[CardLockedByUserID] [int] NULL,
 CONSTRAINT [PK_Patients] PRIMARY KEY CLUSTERED 
(
	[PatientID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY],
 CONSTRAINT [UQ_Patients_MRN] UNIQUE NONCLUSTERED 
(
	[MedicalRecordNo] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
) ON [PRIMARY]

GO
SET ANSI_PADDING ON

GO
CREATE NONCLUSTERED INDEX [IX_Patients_Name] ON [core].[Patients]
(
	[FullNameAr] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
GO
SET ANSI_PADDING ON

GO
CREATE NONCLUSTERED INDEX [IX_Patients_Search_Enterprise] ON [core].[Patients]
(
	[PatientStatusID] ASC,
	[CityID] ASC,
	[CurrentTreatmentGroupID] ASC,
	[CurrentInfectionTypeID] ASC
)
INCLUDE ( 	[MedicalRecordNo],
	[RegistrationNo],
	[FullNameAr],
	[NationalNo],
	[MobileNo],
	[SupervisingDoctorID]) WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
GO
SET ANSI_PADDING ON

GO
CREATE NONCLUSTERED INDEX [IX_Patients_SearchCore] ON [core].[Patients]
(
	[PatientStatusID] ASC,
	[CurrentTreatmentGroupID] ASC,
	[CurrentInfectionTypeID] ASC,
	[CityID] ASC
)
INCLUDE ( 	[MedicalRecordNo],
	[RegistrationNo],
	[NationalNo],
	[FullNameAr],
	[MobileNo]) WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
GO
SET ANSI_PADDING ON

GO
CREATE UNIQUE NONCLUSTERED INDEX [UX_Patients_NationalNo_NotNull] ON [core].[Patients]
(
	[NationalNo] ASC
)
WHERE ([NationalNo] IS NOT NULL)
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, IGNORE_DUP_KEY = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
GO
SET ANSI_PADDING ON

GO
CREATE UNIQUE NONCLUSTERED INDEX [UX_Patients_RegistrationNo] ON [core].[Patients]
(
	[RegistrationNo] ASC
)
WHERE ([RegistrationNo] IS NOT NULL)
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, IGNORE_DUP_KEY = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
GO
ALTER TABLE [core].[Patients] ADD  CONSTRAINT [DF_Patients_Infection]  DEFAULT ((1)) FOR [CurrentInfectionTypeID]
GO
ALTER TABLE [core].[Patients] ADD  CONSTRAINT [DF_Patients_Status]  DEFAULT ((1)) FOR [PatientStatusID]
GO
ALTER TABLE [core].[Patients] ADD  CONSTRAINT [DF_Patients_IsDeceased]  DEFAULT ((0)) FOR [IsDeceased]
GO
ALTER TABLE [core].[Patients] ADD  CONSTRAINT [DF_Patients_CreatedAt]  DEFAULT (sysdatetime()) FOR [CreatedAt]
GO
ALTER TABLE [core].[Patients] ADD  CONSTRAINT [DF_Patients_HasDiabetes]  DEFAULT ((0)) FOR [HasDiabetes]
GO
ALTER TABLE [core].[Patients] ADD  CONSTRAINT [DF_Patients_HasHypertension]  DEFAULT ((0)) FOR [HasHypertension]
GO
ALTER TABLE [core].[Patients] ADD  CONSTRAINT [DF_Patients_HasHeartDisease]  DEFAULT ((0)) FOR [HasHeartDisease]
GO
ALTER TABLE [core].[Patients] ADD  CONSTRAINT [DF_Patients_HasLiverDisease]  DEFAULT ((0)) FOR [HasLiverDisease]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE TABLE [core].[PatientSmartCardPrints](
	[PatientSmartCardPrintID] [bigint] IDENTITY(1,1) NOT NULL,
	[PatientSmartCardID] [bigint] NOT NULL,
	[PatientID] [int] NOT NULL,
	[PrintedAt] [datetime2](0) NOT NULL,
	[PrintedByUserID] [int] NULL,
	[PrintReason] [nvarchar](200) NULL,
	[SnapshotJson] [nvarchar](max) NULL,
 CONSTRAINT [PK_PatientSmartCardPrints] PRIMARY KEY CLUSTERED 
(
	[PatientSmartCardPrintID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
) ON [PRIMARY] TEXTIMAGE_ON [PRIMARY]

GO
ALTER TABLE [core].[PatientSmartCardPrints] ADD  CONSTRAINT [DF_PatientSmartCardPrints_PrintedAt]  DEFAULT (sysdatetime()) FOR [PrintedAt]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE TABLE [core].[PatientSmartCards](
	[PatientSmartCardID] [bigint] IDENTITY(1,1) NOT NULL,
	[PatientID] [int] NOT NULL,
	[CardNo] [nvarchar](50) NOT NULL,
	[QRCodeValue] [nvarchar](200) NOT NULL,
	[IssuedAt] [datetime2](0) NOT NULL,
	[IssuedByUserID] [int] NULL,
	[ExpireAt] [datetime2](0) NULL,
	[IsActive] [bit] NOT NULL,
	[DeactivatedAt] [datetime2](0) NULL,
	[DeactivationReason] [nvarchar](500) NULL,
	[PrintCount] [int] NOT NULL,
	[LastPrintedAt] [datetime2](0) NULL,
	[LastPrintedByUserID] [int] NULL,
	[CardSnapshotJson] [nvarchar](max) NULL,
 CONSTRAINT [PK_PatientSmartCards] PRIMARY KEY CLUSTERED 
(
	[PatientSmartCardID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY],
 CONSTRAINT [UQ_PatientSmartCards_CardNo] UNIQUE NONCLUSTERED 
(
	[CardNo] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
) ON [PRIMARY] TEXTIMAGE_ON [PRIMARY]

GO
ALTER TABLE [core].[PatientSmartCards] ADD  CONSTRAINT [DF_PatientSmartCards_IssuedAt]  DEFAULT (sysdatetime()) FOR [IssuedAt]
GO
ALTER TABLE [core].[PatientSmartCards] ADD  CONSTRAINT [DF_PatientSmartCards_IsActive]  DEFAULT ((1)) FOR [IsActive]
GO
ALTER TABLE [core].[PatientSmartCards] ADD  CONSTRAINT [DF_PatientSmartCards_PrintCount]  DEFAULT ((0)) FOR [PrintCount]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE TABLE [core].[PatientStatusHistory](
	[PatientStatusHistoryID] [bigint] IDENTITY(1,1) NOT NULL,
	[PatientID] [int] NOT NULL,
	[OldStatusID] [tinyint] NULL,
	[NewStatusID] [tinyint] NOT NULL,
	[StatusChangedAt] [datetime2](0) NOT NULL,
	[EffectiveDate] [date] NULL,
	[ReasonText] [nvarchar](1000) NULL,
	[ResponsibleDoctorID] [int] NULL,
	[DecisionNotes] [nvarchar](2000) NULL,
	[CreatedByUserID] [int] NULL,
	[RequiresApproval] [bit] NOT NULL,
	[ApprovedByUserID] [int] NULL,
	[ApprovedAt] [datetime2](7) NULL,
	[ApprovalNotes] [nvarchar](500) NULL,
	[AttachmentDocumentID] [int] NULL,
 CONSTRAINT [PK_PatientStatusHistory] PRIMARY KEY CLUSTERED 
(
	[PatientStatusHistoryID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
) ON [PRIMARY]

GO
CREATE NONCLUSTERED INDEX [IX_PatientStatusHistory_Patient] ON [core].[PatientStatusHistory]
(
	[PatientID] ASC,
	[StatusChangedAt] DESC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
GO
ALTER TABLE [core].[PatientStatusHistory] ADD  CONSTRAINT [DF_PatientStatusHistory_ChangedAt]  DEFAULT (sysdatetime()) FOR [StatusChangedAt]
GO
ALTER TABLE [core].[PatientStatusHistory] ADD  CONSTRAINT [DF_PatientStatusHistory_RequiresApproval]  DEFAULT ((0)) FOR [RequiresApproval]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE TABLE [core].[PatientTransferHistory](
	[PatientTransferHistoryID] [bigint] IDENTITY(1,1) NOT NULL,
	[PatientID] [int] NOT NULL,
	[FromDoctorStaffID] [int] NULL,
	[ToDoctorStaffID] [int] NULL,
	[FromTreatmentGroupID] [int] NULL,
	[ToTreatmentGroupID] [int] NULL,
	[TransferDate] [datetime2](7) NOT NULL,
	[TransferReason] [nvarchar](500) NULL,
	[ApprovedByUserID] [int] NULL,
	[ApprovedAt] [datetime2](7) NULL,
	[AttachmentDocumentID] [int] NULL,
	[CreatedByUserID] [int] NULL,
	[CreatedAt] [datetime2](7) NOT NULL,
PRIMARY KEY CLUSTERED 
(
	[PatientTransferHistoryID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
) ON [PRIMARY]

GO
ALTER TABLE [core].[PatientTransferHistory] ADD  CONSTRAINT [DF_PatientTransferHistory_TransferDate]  DEFAULT (sysdatetime()) FOR [TransferDate]
GO
ALTER TABLE [core].[PatientTransferHistory] ADD  CONSTRAINT [DF_PatientTransferHistory_CreatedAt]  DEFAULT (sysdatetime()) FOR [CreatedAt]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE TABLE [core].[Rooms](
	[RoomID] [int] IDENTITY(1,1) NOT NULL,
	[DepartmentID] [int] NOT NULL,
	[RoomCode] [nvarchar](50) NULL,
	[RoomNameAr] [nvarchar](150) NOT NULL,
	[RoomNameEn] [nvarchar](150) NULL,
	[InfectionTypeID] [tinyint] NULL,
	[IsIsolationRoom] [bit] NOT NULL,
	[IsActive] [bit] NOT NULL,
 CONSTRAINT [PK_Rooms] PRIMARY KEY CLUSTERED 
(
	[RoomID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
) ON [PRIMARY]

GO
SET ANSI_PADDING ON

GO
CREATE UNIQUE NONCLUSTERED INDEX [UX_Rooms_Department_Code_NotNull] ON [core].[Rooms]
(
	[DepartmentID] ASC,
	[RoomCode] ASC
)
WHERE ([RoomCode] IS NOT NULL)
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, IGNORE_DUP_KEY = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
GO
ALTER TABLE [core].[Rooms] ADD  CONSTRAINT [DF_Rooms_IsIsolationRoom]  DEFAULT ((0)) FOR [IsIsolationRoom]
GO
ALTER TABLE [core].[Rooms] ADD  CONSTRAINT [DF_Rooms_IsActive]  DEFAULT ((1)) FOR [IsActive]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE TABLE [core].[Staff](
	[StaffID] [int] IDENTITY(1,1) NOT NULL,
	[StaffNo] [nvarchar](50) NULL,
	[FullNameAr] [nvarchar](250) NOT NULL,
	[FullNameEn] [nvarchar](250) NULL,
	[DepartmentID] [int] NULL,
	[JobTitleAr] [nvarchar](150) NULL,
	[JobTitleEn] [nvarchar](150) NULL,
	[MobileNo] [nvarchar](30) NULL,
	[Email] [nvarchar](150) NULL,
	[LicenseNo] [nvarchar](100) NULL,
	[IsDoctor] [bit] NOT NULL,
	[IsNurse] [bit] NOT NULL,
	[IsLabStaff] [bit] NOT NULL,
	[IsPharmacist] [bit] NOT NULL,
	[IsActive] [bit] NOT NULL,
	[CreatedAt] [datetime2](0) NOT NULL,
	[DateOfBirth] [date] NULL,
	[NationalNo] [nvarchar](50) NULL,
	[AddressText] [nvarchar](500) NULL,
	[StaffCategoryID] [tinyint] NOT NULL,
	[StaffAttribute] [nvarchar](100) NULL,
	[AdditionalNotes] [nvarchar](1000) NULL,
	[HiringDate] [date] NULL,
	[JoiningDate] [date] NULL,
	[ContractTypeID] [tinyint] NOT NULL,
	[PracticePermitDate] [date] NULL,
	[SalaryTypeID] [tinyint] NOT NULL,
 CONSTRAINT [PK_Staff] PRIMARY KEY CLUSTERED 
(
	[StaffID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
) ON [PRIMARY]

GO
CREATE NONCLUSTERED INDEX [IX_Staff_Category_Active] ON [core].[Staff]
(
	[StaffCategoryID] ASC,
	[IsActive] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
GO
SET ANSI_PADDING ON

GO
CREATE UNIQUE NONCLUSTERED INDEX [UX_Staff_NationalNo_NotNull] ON [core].[Staff]
(
	[NationalNo] ASC
)
WHERE ([NationalNo] IS NOT NULL)
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, IGNORE_DUP_KEY = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
GO
SET ANSI_PADDING ON

GO
CREATE UNIQUE NONCLUSTERED INDEX [UX_Staff_StaffNo_NotNull] ON [core].[Staff]
(
	[StaffNo] ASC
)
WHERE ([StaffNo] IS NOT NULL)
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, IGNORE_DUP_KEY = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
GO
ALTER TABLE [core].[Staff] ADD  CONSTRAINT [DF_Staff_IsDoctor]  DEFAULT ((0)) FOR [IsDoctor]
GO
ALTER TABLE [core].[Staff] ADD  CONSTRAINT [DF_Staff_IsNurse]  DEFAULT ((0)) FOR [IsNurse]
GO
ALTER TABLE [core].[Staff] ADD  CONSTRAINT [DF_Staff_IsLabStaff]  DEFAULT ((0)) FOR [IsLabStaff]
GO
ALTER TABLE [core].[Staff] ADD  CONSTRAINT [DF_Staff_IsPharmacist]  DEFAULT ((0)) FOR [IsPharmacist]
GO
ALTER TABLE [core].[Staff] ADD  CONSTRAINT [DF_Staff_IsActive]  DEFAULT ((1)) FOR [IsActive]
GO
ALTER TABLE [core].[Staff] ADD  CONSTRAINT [DF_Staff_CreatedAt]  DEFAULT (sysdatetime()) FOR [CreatedAt]
GO
ALTER TABLE [core].[Staff] ADD  CONSTRAINT [DF_Staff_StaffCategory]  DEFAULT ((9)) FOR [StaffCategoryID]
GO
ALTER TABLE [core].[Staff] ADD  CONSTRAINT [DF_Staff_ContractType]  DEFAULT ((1)) FOR [ContractTypeID]
GO
ALTER TABLE [core].[Staff] ADD  CONSTRAINT [DF_Staff_SalaryType]  DEFAULT ((1)) FOR [SalaryTypeID]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE TABLE [core].[StaffQualifications](
	[StaffQualificationID] [int] IDENTITY(1,1) NOT NULL,
	[StaffID] [int] NOT NULL,
	[QualificationName] [nvarchar](250) NOT NULL,
	[InstitutionName] [nvarchar](250) NULL,
	[GraduationYear] [smallint] NULL,
	[CertificatePath] [nvarchar](500) NULL,
	[Notes] [nvarchar](500) NULL,
 CONSTRAINT [PK_StaffQualifications] PRIMARY KEY CLUSTERED 
(
	[StaffQualificationID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
) ON [PRIMARY]

GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE TABLE [core].[StaffSpecialties](
	[StaffSpecialtyID] [int] IDENTITY(1,1) NOT NULL,
	[StaffID] [int] NOT NULL,
	[MedicalSpecialtyID] [int] NOT NULL,
	[IsPrimary] [bit] NOT NULL,
	[Notes] [nvarchar](500) NULL,
 CONSTRAINT [PK_StaffSpecialties] PRIMARY KEY CLUSTERED 
(
	[StaffSpecialtyID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY],
 CONSTRAINT [UQ_StaffSpecialties_Staff_Specialty] UNIQUE NONCLUSTERED 
(
	[StaffID] ASC,
	[MedicalSpecialtyID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
) ON [PRIMARY]

GO
ALTER TABLE [core].[StaffSpecialties] ADD  CONSTRAINT [DF_StaffSpecialties_IsPrimary]  DEFAULT ((0)) FOR [IsPrimary]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE TABLE [core].[StaffWorkingHours](
	[StaffWorkingHourID] [int] IDENTITY(1,1) NOT NULL,
	[StaffID] [int] NOT NULL,
	[WeekDayNo] [tinyint] NOT NULL,
	[ShiftTypeID] [tinyint] NULL,
	[StartTime] [time](0) NOT NULL,
	[EndTime] [time](0) NOT NULL,
	[IsActive] [bit] NOT NULL,
	[Notes] [nvarchar](500) NULL,
 CONSTRAINT [PK_StaffWorkingHours] PRIMARY KEY CLUSTERED 
(
	[StaffWorkingHourID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
) ON [PRIMARY]

GO
ALTER TABLE [core].[StaffWorkingHours] ADD  CONSTRAINT [DF_StaffWorkingHours_IsActive]  DEFAULT ((1)) FOR [IsActive]
GO
ALTER TABLE [core].[StaffWorkingHours]  WITH CHECK ADD  CONSTRAINT [CK_StaffWorkingHours_Day] CHECK  (([WeekDayNo]>=(1) AND [WeekDayNo]<=(7)))
GO
ALTER TABLE [core].[StaffWorkingHours] CHECK CONSTRAINT [CK_StaffWorkingHours_Day]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE TABLE [costing].[OperatingCostRates](
	[OperatingCostRateID] [int] IDENTITY(1,1) NOT NULL,
	[CostCode] [nvarchar](50) NOT NULL,
	[CostNameAr] [nvarchar](200) NOT NULL,
	[CostScope] [nvarchar](50) NOT NULL,
	[UnitCost] [decimal](18, 4) NOT NULL,
	[EffectiveFrom] [date] NOT NULL,
	[EffectiveTo] [date] NULL,
	[IsActive] [bit] NOT NULL,
PRIMARY KEY CLUSTERED 
(
	[OperatingCostRateID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY],
UNIQUE NONCLUSTERED 
(
	[CostCode] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
) ON [PRIMARY]

GO
ALTER TABLE [costing].[OperatingCostRates] ADD  CONSTRAINT [DF_OperatingCostRates_IsActive]  DEFAULT ((1)) FOR [IsActive]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE TABLE [costing].[PatientMonthlyCostSummary](
	[PatientMonthlyCostSummaryID] [bigint] IDENTITY(1,1) NOT NULL,
	[PatientID] [int] NOT NULL,
	[CostYear] [smallint] NOT NULL,
	[CostMonth] [tinyint] NOT NULL,
	[SessionsCount] [int] NOT NULL,
	[MedicationCost] [decimal](18, 4) NOT NULL,
	[ConsumableCost] [decimal](18, 4) NOT NULL,
	[LabCost] [decimal](18, 4) NOT NULL,
	[MachineCost] [decimal](18, 4) NOT NULL,
	[MedicationBagCost] [decimal](18, 4) NOT NULL,
	[TotalCost]  AS (((([MedicationCost]+[ConsumableCost])+[LabCost])+[MachineCost])+[MedicationBagCost]) PERSISTED,
	[CalculatedAt] [datetime2](7) NOT NULL,
PRIMARY KEY CLUSTERED 
(
	[PatientMonthlyCostSummaryID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY],
 CONSTRAINT [UQ_PatientMonthlyCostSummary] UNIQUE NONCLUSTERED 
(
	[PatientID] ASC,
	[CostYear] ASC,
	[CostMonth] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
) ON [PRIMARY]

GO
ALTER TABLE [costing].[PatientMonthlyCostSummary] ADD  CONSTRAINT [DF_PatientMonthlyCostSummary_Sessions]  DEFAULT ((0)) FOR [SessionsCount]
GO
ALTER TABLE [costing].[PatientMonthlyCostSummary] ADD  CONSTRAINT [DF_PatientMonthlyCostSummary_Medication]  DEFAULT ((0)) FOR [MedicationCost]
GO
ALTER TABLE [costing].[PatientMonthlyCostSummary] ADD  CONSTRAINT [DF_PatientMonthlyCostSummary_Consumable]  DEFAULT ((0)) FOR [ConsumableCost]
GO
ALTER TABLE [costing].[PatientMonthlyCostSummary] ADD  CONSTRAINT [DF_PatientMonthlyCostSummary_Lab]  DEFAULT ((0)) FOR [LabCost]
GO
ALTER TABLE [costing].[PatientMonthlyCostSummary] ADD  CONSTRAINT [DF_PatientMonthlyCostSummary_Machine]  DEFAULT ((0)) FOR [MachineCost]
GO
ALTER TABLE [costing].[PatientMonthlyCostSummary] ADD  CONSTRAINT [DF_PatientMonthlyCostSummary_Bag]  DEFAULT ((0)) FOR [MedicationBagCost]
GO
ALTER TABLE [costing].[PatientMonthlyCostSummary] ADD  CONSTRAINT [DF_PatientMonthlyCostSummary_CalculatedAt]  DEFAULT (sysdatetime()) FOR [CalculatedAt]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE TABLE [costing].[SessionCostBreakdown](
	[SessionCostBreakdownID] [bigint] IDENTITY(1,1) NOT NULL,
	[DialysisSessionID] [bigint] NOT NULL,
	[PatientID] [int] NOT NULL,
	[DoctorStaffID] [int] NULL,
	[TreatmentGroupID] [int] NULL,
	[MachineID] [int] NULL,
	[SessionDate] [date] NOT NULL,
	[MedicationCost] [decimal](18, 4) NOT NULL,
	[ConsumableCost] [decimal](18, 4) NOT NULL,
	[LabCost] [decimal](18, 4) NOT NULL,
	[MachineCost] [decimal](18, 4) NOT NULL,
	[OperatingCost] [decimal](18, 4) NOT NULL,
	[TotalCost]  AS (((([MedicationCost]+[ConsumableCost])+[LabCost])+[MachineCost])+[OperatingCost]) PERSISTED,
	[CalculatedAt] [datetime2](7) NOT NULL,
PRIMARY KEY CLUSTERED 
(
	[SessionCostBreakdownID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY],
UNIQUE NONCLUSTERED 
(
	[DialysisSessionID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
) ON [PRIMARY]

GO
ALTER TABLE [costing].[SessionCostBreakdown] ADD  CONSTRAINT [DF_SessionCostBreakdown_Medication]  DEFAULT ((0)) FOR [MedicationCost]
GO
ALTER TABLE [costing].[SessionCostBreakdown] ADD  CONSTRAINT [DF_SessionCostBreakdown_Consumable]  DEFAULT ((0)) FOR [ConsumableCost]
GO
ALTER TABLE [costing].[SessionCostBreakdown] ADD  CONSTRAINT [DF_SessionCostBreakdown_Lab]  DEFAULT ((0)) FOR [LabCost]
GO
ALTER TABLE [costing].[SessionCostBreakdown] ADD  CONSTRAINT [DF_SessionCostBreakdown_Machine]  DEFAULT ((0)) FOR [MachineCost]
GO
ALTER TABLE [costing].[SessionCostBreakdown] ADD  CONSTRAINT [DF_SessionCostBreakdown_Operating]  DEFAULT ((0)) FOR [OperatingCost]
GO
ALTER TABLE [costing].[SessionCostBreakdown] ADD  CONSTRAINT [DF_SessionCostBreakdown_CalculatedAt]  DEFAULT (sysdatetime()) FOR [CalculatedAt]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE TABLE [dbo].[Tools](
	[ToolID] [int] NOT NULL,
	[PhotoPath] [nvarchar](300) NULL,
	[UpdatedAt] [datetime2](0) NULL,
	[UpdatedByUserID] [int] NULL,
	[ArchivePath] [nvarchar](300) NULL,
	[MedicationBagAlertDays] [int] NOT NULL,
 CONSTRAINT [PK_Tools] PRIMARY KEY CLUSTERED 
(
	[ToolID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
) ON [PRIMARY]

GO
ALTER TABLE [dbo].[Tools] ADD  CONSTRAINT [DF_Tools_ID]  DEFAULT ((1)) FOR [ToolID]
GO
ALTER TABLE [dbo].[Tools] ADD  CONSTRAINT [DF_Tools_MedicationBagAlertDays]  DEFAULT ((7)) FOR [MedicationBagAlertDays]
GO
ALTER TABLE [dbo].[Tools]  WITH CHECK ADD  CONSTRAINT [CK_Tools_SingleRow] CHECK  (([ToolID]=(1)))
GO
ALTER TABLE [dbo].[Tools] CHECK CONSTRAINT [CK_Tools_SingleRow]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE TABLE [dialysis].[DailyShiftClosures](
	[DailyShiftClosureID] [bigint] IDENTITY(1,1) NOT NULL,
	[ClosureDate] [date] NOT NULL,
	[ShiftTypeID] [tinyint] NULL,
	[TreatmentGroupID] [int] NULL,
	[TotalScheduled] [int] NOT NULL,
	[TotalPresent] [int] NOT NULL,
	[TotalAbsent] [int] NOT NULL,
	[TotalLate] [int] NOT NULL,
	[TotalCompleted] [int] NOT NULL,
	[Notes] [nvarchar](1000) NULL,
	[ClosedByUserID] [int] NULL,
	[ClosedAt] [datetime2](7) NOT NULL,
PRIMARY KEY CLUSTERED 
(
	[DailyShiftClosureID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY],
 CONSTRAINT [UQ_DailyShiftClosures] UNIQUE NONCLUSTERED 
(
	[ClosureDate] ASC,
	[ShiftTypeID] ASC,
	[TreatmentGroupID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
) ON [PRIMARY]

GO
ALTER TABLE [dialysis].[DailyShiftClosures] ADD  CONSTRAINT [DF_DailyShiftClosures_TotalScheduled]  DEFAULT ((0)) FOR [TotalScheduled]
GO
ALTER TABLE [dialysis].[DailyShiftClosures] ADD  CONSTRAINT [DF_DailyShiftClosures_TotalPresent]  DEFAULT ((0)) FOR [TotalPresent]
GO
ALTER TABLE [dialysis].[DailyShiftClosures] ADD  CONSTRAINT [DF_DailyShiftClosures_TotalAbsent]  DEFAULT ((0)) FOR [TotalAbsent]
GO
ALTER TABLE [dialysis].[DailyShiftClosures] ADD  CONSTRAINT [DF_DailyShiftClosures_TotalLate]  DEFAULT ((0)) FOR [TotalLate]
GO
ALTER TABLE [dialysis].[DailyShiftClosures] ADD  CONSTRAINT [DF_DailyShiftClosures_TotalCompleted]  DEFAULT ((0)) FOR [TotalCompleted]
GO
ALTER TABLE [dialysis].[DailyShiftClosures] ADD  CONSTRAINT [DF_DailyShiftClosures_ClosedAt]  DEFAULT (sysdatetime()) FOR [ClosedAt]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE TABLE [dialysis].[DialysisMachines](
	[MachineID] [int] IDENTITY(1,1) NOT NULL,
	[MachineCode] [nvarchar](50) NOT NULL,
	[MachineName] [nvarchar](150) NULL,
	[SerialNo] [nvarchar](100) NULL,
	[Manufacturer] [nvarchar](150) NULL,
	[ModelName] [nvarchar](150) NULL,
	[RoomID] [int] NULL,
	[InfectionTypeID] [tinyint] NULL,
	[DeviceStatusID] [tinyint] NOT NULL,
	[LastMaintenanceAt] [datetime2](0) NULL,
	[NextMaintenanceAt] [datetime2](0) NULL,
	[IsActive] [bit] NOT NULL,
	[MachineNo] [nvarchar](50) NULL,
	[InternalCode] [nvarchar](50) NULL,
	[SupplyDate] [date] NULL,
	[LocationText] [nvarchar](200) NULL,
	[RoomName] [nvarchar](100) NULL,
	[ShiftTypeID] [tinyint] NULL,
	[DisabledReason] [nvarchar](500) NULL,
	[MaintenanceNotes] [nvarchar](1000) NULL,
	[UpdatedAt] [datetime2](0) NULL,
	[UpdatedByUserID] [int] NULL,
	[CostPerSession] [decimal](18, 4) NULL,
	[HourlyRunningCost] [decimal](18, 4) NULL,
 CONSTRAINT [PK_DialysisMachines] PRIMARY KEY CLUSTERED 
(
	[MachineID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY],
 CONSTRAINT [UQ_DialysisMachines_Code] UNIQUE NONCLUSTERED 
(
	[MachineCode] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
) ON [PRIMARY]

GO
ALTER TABLE [dialysis].[DialysisMachines] ADD  CONSTRAINT [DF_DialysisMachines_Status]  DEFAULT ((1)) FOR [DeviceStatusID]
GO
ALTER TABLE [dialysis].[DialysisMachines] ADD  CONSTRAINT [DF_DialysisMachines_IsActive]  DEFAULT ((1)) FOR [IsActive]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE TABLE [dialysis].[DialysisPrescriptions](
	[DialysisPrescriptionID] [int] IDENTITY(1,1) NOT NULL,
	[PatientID] [int] NOT NULL,
	[PrescriptionDate] [date] NOT NULL,
	[EffectiveFrom] [date] NOT NULL,
	[EffectiveTo] [date] NULL,
	[PrescribingDoctorID] [int] NOT NULL,
	[DialysisTimeMinutes] [int] NULL,
	[DialyzerType] [nvarchar](100) NULL,
	[NeedleSize] [nvarchar](50) NULL,
	[BFR_ML_Min] [int] NULL,
	[OBW_Kg] [decimal](8, 2) NULL,
	[UFGoal_L] [decimal](8, 2) NULL,
	[UFRate_ML_Hour] [int] NULL,
	[DryWeight_Kg] [decimal](8, 2) NULL,
	[TotalHeparinDose] [decimal](12, 2) NULL,
	[ExtracorporealDose] [decimal](12, 2) NULL,
	[InfusionDose] [decimal](12, 2) NULL,
	[TotalHeparinVolumeML] [decimal](12, 2) NULL,
	[ErythropoietinName] [nvarchar](150) NULL,
	[ErythropoietinWeeklyDose] [decimal](12, 2) NULL,
	[ErythropoietinTotalDose_IU_Kg] [decimal](12, 2) NULL,
	[Notes] [nvarchar](2000) NULL,
	[IsApproved] [bit] NOT NULL,
	[ApprovedByDoctorID] [int] NULL,
	[ApprovedAt] [datetime2](0) NULL,
	[ElectronicSignatureHash] [nvarchar](255) NULL,
	[IsActive] [bit] NOT NULL,
	[CreatedAt] [datetime2](0) NOT NULL,
	[CreatedByUserID] [int] NULL,
	[UpdatedAt] [datetime2](0) NULL,
 CONSTRAINT [PK_DialysisPrescriptions] PRIMARY KEY CLUSTERED 
(
	[DialysisPrescriptionID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
) ON [PRIMARY]

GO
ALTER TABLE [dialysis].[DialysisPrescriptions] ADD  CONSTRAINT [DF_DialysisPrescriptions_IsApproved]  DEFAULT ((0)) FOR [IsApproved]
GO
ALTER TABLE [dialysis].[DialysisPrescriptions] ADD  CONSTRAINT [DF_DialysisPrescriptions_IsActive]  DEFAULT ((1)) FOR [IsActive]
GO
ALTER TABLE [dialysis].[DialysisPrescriptions] ADD  CONSTRAINT [DF_DialysisPrescriptions_CreatedAt]  DEFAULT (sysdatetime()) FOR [CreatedAt]
GO
ALTER TABLE [dialysis].[DialysisPrescriptions]  WITH CHECK ADD  CONSTRAINT [CK_DialysisPrescriptions_BFR] CHECK  (([BFR_ML_Min] IS NULL OR [BFR_ML_Min]>=(50) AND [BFR_ML_Min]<=(700)))
GO
ALTER TABLE [dialysis].[DialysisPrescriptions] CHECK CONSTRAINT [CK_DialysisPrescriptions_BFR]
GO
ALTER TABLE [dialysis].[DialysisPrescriptions]  WITH CHECK ADD  CONSTRAINT [CK_DialysisPrescriptions_Time] CHECK  (([DialysisTimeMinutes] IS NULL OR [DialysisTimeMinutes]>=(30) AND [DialysisTimeMinutes]<=(480)))
GO
ALTER TABLE [dialysis].[DialysisPrescriptions] CHECK CONSTRAINT [CK_DialysisPrescriptions_Time]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE TABLE [dialysis].[DialysisSchedules](
	[DialysisScheduleID] [int] IDENTITY(1,1) NOT NULL,
	[PatientID] [int] NOT NULL,
	[ShiftTypeID] [tinyint] NOT NULL,
	[Sunday] [bit] NOT NULL,
	[Monday] [bit] NOT NULL,
	[Tuesday] [bit] NOT NULL,
	[Wednesday] [bit] NOT NULL,
	[Thursday] [bit] NOT NULL,
	[Friday] [bit] NOT NULL,
	[Saturday] [bit] NOT NULL,
	[DefaultMachineID] [int] NULL,
	[DefaultBedID] [int] NULL,
	[StartDate] [date] NOT NULL,
	[EndDate] [date] NULL,
	[IsActive] [bit] NOT NULL,
	[CreatedAt] [datetime2](0) NOT NULL,
 CONSTRAINT [PK_DialysisSchedules] PRIMARY KEY CLUSTERED 
(
	[DialysisScheduleID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
) ON [PRIMARY]

GO
ALTER TABLE [dialysis].[DialysisSchedules] ADD  CONSTRAINT [DF_DialysisSchedules_Sun]  DEFAULT ((0)) FOR [Sunday]
GO
ALTER TABLE [dialysis].[DialysisSchedules] ADD  CONSTRAINT [DF_DialysisSchedules_Mon]  DEFAULT ((0)) FOR [Monday]
GO
ALTER TABLE [dialysis].[DialysisSchedules] ADD  CONSTRAINT [DF_DialysisSchedules_Tue]  DEFAULT ((0)) FOR [Tuesday]
GO
ALTER TABLE [dialysis].[DialysisSchedules] ADD  CONSTRAINT [DF_DialysisSchedules_Wed]  DEFAULT ((0)) FOR [Wednesday]
GO
ALTER TABLE [dialysis].[DialysisSchedules] ADD  CONSTRAINT [DF_DialysisSchedules_Thu]  DEFAULT ((0)) FOR [Thursday]
GO
ALTER TABLE [dialysis].[DialysisSchedules] ADD  CONSTRAINT [DF_DialysisSchedules_Fri]  DEFAULT ((0)) FOR [Friday]
GO
ALTER TABLE [dialysis].[DialysisSchedules] ADD  CONSTRAINT [DF_DialysisSchedules_Sat]  DEFAULT ((0)) FOR [Saturday]
GO
ALTER TABLE [dialysis].[DialysisSchedules] ADD  CONSTRAINT [DF_DialysisSchedules_IsActive]  DEFAULT ((1)) FOR [IsActive]
GO
ALTER TABLE [dialysis].[DialysisSchedules] ADD  CONSTRAINT [DF_DialysisSchedules_CreatedAt]  DEFAULT (sysdatetime()) FOR [CreatedAt]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE TABLE [dialysis].[DialysisSessions](
	[DialysisSessionID] [bigint] IDENTITY(1,1) NOT NULL,
	[SessionNo] [nvarchar](50) NOT NULL,
	[PatientID] [int] NOT NULL,
	[DialysisPrescriptionID] [int] NULL,
	[SessionDate] [date] NOT NULL,
	[ShiftTypeID] [tinyint] NULL,
	[MachineID] [int] NULL,
	[BedID] [int] NULL,
	[ResponsibleDoctorID] [int] NULL,
	[ResponsibleNurseID] [int] NULL,
	[SessionStatusID] [tinyint] NOT NULL,
	[PlannedStartTime] [datetime2](0) NULL,
	[ActualStartTime] [datetime2](0) NULL,
	[ActualEndTime] [datetime2](0) NULL,
	[PreWeight_Kg] [decimal](8, 2) NULL,
	[PostWeight_Kg] [decimal](8, 2) NULL,
	[CalculatedUF_L]  AS (case when [PreWeight_Kg] IS NULL OR [PostWeight_Kg] IS NULL then NULL else [PreWeight_Kg]-[PostWeight_Kg] end),
	[StartSystolicBP] [int] NULL,
	[StartDiastolicBP] [int] NULL,
	[EndSystolicBP] [int] NULL,
	[EndDiastolicBP] [int] NULL,
	[SessionNotes] [nvarchar](2000) NULL,
	[EmergencyOccurred] [bit] NOT NULL,
	[CreatedAt] [datetime2](0) NOT NULL,
	[CreatedByUserID] [int] NULL,
	[ClosedAt] [datetime2](0) NULL,
	[ClosedByUserID] [int] NULL,
	[AttendanceStatusID] [tinyint] NOT NULL,
	[CheckedInAt] [datetime2](0) NULL,
	[CheckedInByUserID] [int] NULL,
	[AbsenceReason] [nvarchar](500) NULL,
	[PatientCardScanID] [bigint] NULL,
	[InfectionTypeID] [tinyint] NOT NULL,
	[WeeklySessionCount] [tinyint] NULL,
	[ScheduledDays] [nvarchar](100) NULL,
	[TreatmentPlanText] [nvarchar](2000) NULL,
	[TreatmentGroupID] [int] NULL,
	[RespiratoryRate] [int] NULL,
	[SPO2] [int] NULL,
	[TMP] [int] NULL,
	[HeparinDose] [decimal](18, 3) NULL,
	[ApprovedAt] [datetime2](0) NULL,
	[ApprovedByDoctorID] [int] NULL,
	[ApprovalRevokedAt] [datetime2](0) NULL,
	[ApprovalRevokedByUserID] [int] NULL,
	[ApprovalRevocationReason] [nvarchar](500) NULL,
	[AttendanceNote] [nvarchar](500) NULL,
	[InventoryCost] [decimal](18, 4) NULL,
	[LabCost] [decimal](18, 4) NULL,
	[MachineCost] [decimal](18, 4) NULL,
	[TotalSessionCost] [decimal](18, 4) NULL,
 CONSTRAINT [PK_DialysisSessions] PRIMARY KEY CLUSTERED 
(
	[DialysisSessionID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY],
 CONSTRAINT [UQ_DialysisSessions_SessionNo] UNIQUE NONCLUSTERED 
(
	[SessionNo] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
) ON [PRIMARY]

GO
CREATE NONCLUSTERED INDEX [IX_DialysisSessions_Attendance] ON [dialysis].[DialysisSessions]
(
	[SessionDate] ASC,
	[AttendanceStatusID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
GO
CREATE NONCLUSTERED INDEX [IX_DialysisSessions_Date_Status] ON [dialysis].[DialysisSessions]
(
	[SessionDate] ASC,
	[SessionStatusID] ASC,
	[ShiftTypeID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
GO
SET ANSI_PADDING ON

GO
CREATE NONCLUSTERED INDEX [IX_DialysisSessions_DatePatientStatus] ON [dialysis].[DialysisSessions]
(
	[SessionDate] ASC,
	[PatientID] ASC,
	[SessionStatusID] ASC,
	[AttendanceStatusID] ASC
)
INCLUDE ( 	[SessionNo],
	[MachineID],
	[ResponsibleDoctorID],
	[TreatmentGroupID]) WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
GO
CREATE NONCLUSTERED INDEX [IX_DialysisSessions_Day_Status] ON [dialysis].[DialysisSessions]
(
	[SessionDate] ASC,
	[SessionStatusID] ASC,
	[AttendanceStatusID] ASC
)
INCLUDE ( 	[PatientID],
	[TreatmentGroupID],
	[MachineID],
	[ResponsibleDoctorID],
	[ShiftTypeID]) WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
GO
CREATE NONCLUSTERED INDEX [IX_DialysisSessions_Patient_Date] ON [dialysis].[DialysisSessions]
(
	[PatientID] ASC,
	[SessionDate] DESC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
GO
CREATE NONCLUSTERED INDEX [IX_DialysisSessions_Today_StateMachine] ON [dialysis].[DialysisSessions]
(
	[SessionDate] ASC,
	[SessionStatusID] ASC,
	[ShiftTypeID] ASC,
	[TreatmentGroupID] ASC
)
INCLUDE ( 	[PatientID],
	[MachineID],
	[BedID],
	[AttendanceStatusID],
	[ResponsibleDoctorID],
	[PlannedStartTime],
	[ActualStartTime],
	[ActualEndTime]) WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
GO
ALTER TABLE [dialysis].[DialysisSessions] ADD  CONSTRAINT [DF_DialysisSessions_Status]  DEFAULT ((1)) FOR [SessionStatusID]
GO
ALTER TABLE [dialysis].[DialysisSessions] ADD  CONSTRAINT [DF_DialysisSessions_Emergency]  DEFAULT ((0)) FOR [EmergencyOccurred]
GO
ALTER TABLE [dialysis].[DialysisSessions] ADD  CONSTRAINT [DF_DialysisSessions_CreatedAt]  DEFAULT (sysdatetime()) FOR [CreatedAt]
GO
ALTER TABLE [dialysis].[DialysisSessions] ADD  CONSTRAINT [DF_DialysisSessions_AttendanceStatus]  DEFAULT ((1)) FOR [AttendanceStatusID]
GO
ALTER TABLE [dialysis].[DialysisSessions] ADD  CONSTRAINT [DF_DialysisSessions_InfectionType]  DEFAULT ((1)) FOR [InfectionTypeID]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE TABLE [dialysis].[MachineUsageLogs](
	[MachineUsageLogID] [bigint] IDENTITY(1,1) NOT NULL,
	[MachineID] [int] NOT NULL,
	[DialysisSessionID] [bigint] NULL,
	[PatientID] [int] NULL,
	[DoctorStaffID] [int] NULL,
	[UsedAt] [datetime2](0) NOT NULL,
	[ReleasedAt] [datetime2](0) NULL,
	[DurationMinutes]  AS (case when [ReleasedAt] IS NULL then NULL else datediff(minute,[UsedAt],[ReleasedAt]) end),
	[OpenedByUserID] [int] NULL,
	[ReleasedByUserID] [int] NULL,
	[StatusAfterSessionID] [tinyint] NULL,
	[Notes] [nvarchar](500) NULL,
 CONSTRAINT [PK_MachineUsageLogs] PRIMARY KEY CLUSTERED 
(
	[MachineUsageLogID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
) ON [PRIMARY]

GO
CREATE NONCLUSTERED INDEX [IX_MachineUsageLogs_Machine_Date] ON [dialysis].[MachineUsageLogs]
(
	[MachineID] ASC,
	[UsedAt] DESC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
GO
ALTER TABLE [dialysis].[MachineUsageLogs] ADD  CONSTRAINT [DF_MachineUsageLogs_UsedAt]  DEFAULT (sysdatetime()) FOR [UsedAt]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE TABLE [dialysis].[PatientDailyAttendance](
	[PatientDailyAttendanceID] [bigint] IDENTITY(1,1) NOT NULL,
	[AttendanceDate] [date] NOT NULL,
	[PatientID] [int] NOT NULL,
	[TreatmentGroupID] [int] NOT NULL,
	[DoctorStaffID] [int] NULL,
	[ShiftTypeID] [tinyint] NULL,
	[PlannedStartTime] [datetime2](7) NULL,
	[PlannedEndTime] [datetime2](7) NULL,
	[AttendanceStatusCode] [nvarchar](30) NOT NULL,
	[DialysisSessionID] [bigint] NULL,
	[AbsenceReason] [nvarchar](500) NULL,
	[AttendanceNote] [nvarchar](500) NULL,
	[MarkedAt] [datetime2](7) NULL,
	[MarkedByUserID] [int] NULL,
	[CreatedAt] [datetime2](7) NOT NULL,
	[CreatedByUserID] [int] NULL,
	[UpdatedAt] [datetime2](7) NULL,
	[UpdatedByUserID] [int] NULL,
 CONSTRAINT [PK_PatientDailyAttendance] PRIMARY KEY CLUSTERED 
(
	[PatientDailyAttendanceID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY],
 CONSTRAINT [UQ_PatientDailyAttendance_DatePatient] UNIQUE NONCLUSTERED 
(
	[AttendanceDate] ASC,
	[PatientID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
) ON [PRIMARY]

GO
SET ANSI_PADDING ON

GO
CREATE NONCLUSTERED INDEX [IX_PatientDailyAttendance_DateStatus] ON [dialysis].[PatientDailyAttendance]
(
	[AttendanceDate] ASC,
	[AttendanceStatusCode] ASC,
	[TreatmentGroupID] ASC,
	[DoctorStaffID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
GO
CREATE NONCLUSTERED INDEX [IX_PatientDailyAttendance_Session] ON [dialysis].[PatientDailyAttendance]
(
	[DialysisSessionID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
GO
ALTER TABLE [dialysis].[PatientDailyAttendance] ADD  CONSTRAINT [DF_PatientDailyAttendance_Status]  DEFAULT (N'PENDING') FOR [AttendanceStatusCode]
GO
ALTER TABLE [dialysis].[PatientDailyAttendance] ADD  CONSTRAINT [DF_PatientDailyAttendance_CreatedAt]  DEFAULT (sysdatetime()) FOR [CreatedAt]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE TABLE [dialysis].[PatientTemporarySessionPlans](
	[PatientTemporarySessionPlanID] [bigint] IDENTITY(1,1) NOT NULL,
	[PatientID] [int] NOT NULL,
	[FromDate] [date] NOT NULL,
	[ToDate] [date] NOT NULL,
	[WeeklySessionCount] [tinyint] NOT NULL,
	[ReasonText] [nvarchar](500) NULL,
	[ApprovedByDoctorID] [int] NULL,
	[ApprovedAt] [datetime2](7) NULL,
	[CreatedByUserID] [int] NULL,
	[CreatedAt] [datetime2](7) NOT NULL,
PRIMARY KEY CLUSTERED 
(
	[PatientTemporarySessionPlanID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
) ON [PRIMARY]

GO
ALTER TABLE [dialysis].[PatientTemporarySessionPlans] ADD  CONSTRAINT [DF_PatientTemporarySessionPlans_CreatedAt]  DEFAULT (sysdatetime()) FOR [CreatedAt]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE TABLE [dialysis].[PatientTreatmentGroupAssignments](
	[PatientTreatmentGroupAssignmentID] [bigint] IDENTITY(1,1) NOT NULL,
	[PatientID] [int] NOT NULL,
	[TreatmentGroupID] [int] NOT NULL,
	[AssignedFrom] [date] NOT NULL,
	[AssignedTo] [date] NULL,
	[IsCurrent] [bit] NOT NULL,
	[Notes] [nvarchar](500) NULL,
	[CreatedAt] [datetime2](0) NOT NULL,
	[CreatedByUserID] [int] NULL,
 CONSTRAINT [PK_PatientTreatmentGroupAssignments] PRIMARY KEY CLUSTERED 
(
	[PatientTreatmentGroupAssignmentID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
) ON [PRIMARY]

GO
CREATE NONCLUSTERED INDEX [IX_PatientTreatmentGroups_Current] ON [dialysis].[PatientTreatmentGroupAssignments]
(
	[PatientID] ASC,
	[IsCurrent] ASC,
	[AssignedFrom] DESC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
GO
ALTER TABLE [dialysis].[PatientTreatmentGroupAssignments] ADD  CONSTRAINT [DF_PatientTreatmentGroupAssignments_From]  DEFAULT (CONVERT([date],getdate())) FOR [AssignedFrom]
GO
ALTER TABLE [dialysis].[PatientTreatmentGroupAssignments] ADD  CONSTRAINT [DF_PatientTreatmentGroupAssignments_Current]  DEFAULT ((1)) FOR [IsCurrent]
GO
ALTER TABLE [dialysis].[PatientTreatmentGroupAssignments] ADD  CONSTRAINT [DF_PatientTreatmentGroupAssignments_CreatedAt]  DEFAULT (sysdatetime()) FOR [CreatedAt]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE TABLE [dialysis].[PrescriptionMedications](
	[PrescriptionMedicationID] [int] IDENTITY(1,1) NOT NULL,
	[DialysisPrescriptionID] [int] NOT NULL,
	[MedicationName] [nvarchar](200) NOT NULL,
	[DoseText] [nvarchar](100) NULL,
	[RouteID] [tinyint] NULL,
	[StartTime] [time](0) NULL,
	[EndTime] [time](0) NULL,
	[Notes] [nvarchar](500) NULL,
	[IsActive] [bit] NOT NULL,
 CONSTRAINT [PK_PrescriptionMedications] PRIMARY KEY CLUSTERED 
(
	[PrescriptionMedicationID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
) ON [PRIMARY]

GO
ALTER TABLE [dialysis].[PrescriptionMedications] ADD  CONSTRAINT [DF_PrescriptionMedications_IsActive]  DEFAULT ((1)) FOR [IsActive]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE TABLE [dialysis].[PrescriptionSymptoms](
	[PrescriptionSymptomID] [int] IDENTITY(1,1) NOT NULL,
	[DialysisPrescriptionID] [int] NOT NULL,
	[Headache] [bit] NOT NULL,
	[Nausea] [bit] NOT NULL,
	[Vomiting] [bit] NOT NULL,
	[Pruritis] [bit] NOT NULL,
	[Cramps] [bit] NOT NULL,
	[PressureDrop] [bit] NOT NULL,
	[Convulsions] [bit] NOT NULL,
	[OtherSymptoms] [nvarchar](1000) NULL,
 CONSTRAINT [PK_PrescriptionSymptoms] PRIMARY KEY CLUSTERED 
(
	[PrescriptionSymptomID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
) ON [PRIMARY]

GO
ALTER TABLE [dialysis].[PrescriptionSymptoms] ADD  CONSTRAINT [DF_PrescriptionSymptoms_Headache]  DEFAULT ((0)) FOR [Headache]
GO
ALTER TABLE [dialysis].[PrescriptionSymptoms] ADD  CONSTRAINT [DF_PrescriptionSymptoms_Nausea]  DEFAULT ((0)) FOR [Nausea]
GO
ALTER TABLE [dialysis].[PrescriptionSymptoms] ADD  CONSTRAINT [DF_PrescriptionSymptoms_Vomiting]  DEFAULT ((0)) FOR [Vomiting]
GO
ALTER TABLE [dialysis].[PrescriptionSymptoms] ADD  CONSTRAINT [DF_PrescriptionSymptoms_Pruritis]  DEFAULT ((0)) FOR [Pruritis]
GO
ALTER TABLE [dialysis].[PrescriptionSymptoms] ADD  CONSTRAINT [DF_PrescriptionSymptoms_Cramps]  DEFAULT ((0)) FOR [Cramps]
GO
ALTER TABLE [dialysis].[PrescriptionSymptoms] ADD  CONSTRAINT [DF_PrescriptionSymptoms_PressureDrop]  DEFAULT ((0)) FOR [PressureDrop]
GO
ALTER TABLE [dialysis].[PrescriptionSymptoms] ADD  CONSTRAINT [DF_PrescriptionSymptoms_Convulsions]  DEFAULT ((0)) FOR [Convulsions]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE TABLE [dialysis].[SessionComplications](
	[SessionComplicationID] [bigint] IDENTITY(1,1) NOT NULL,
	[DialysisSessionID] [bigint] NOT NULL,
	[PatientID] [int] NOT NULL,
	[ComplicationTypeID] [int] NOT NULL,
	[OccurredAt] [datetime2](7) NOT NULL,
	[SeverityID] [tinyint] NULL,
	[DescriptionText] [nvarchar](1000) NULL,
	[ActionTaken] [nvarchar](1000) NULL,
	[DoctorNotified] [bit] NOT NULL,
	[RecordedByUserID] [int] NULL,
	[CreatedAt] [datetime2](7) NOT NULL,
PRIMARY KEY CLUSTERED 
(
	[SessionComplicationID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
) ON [PRIMARY]

GO
ALTER TABLE [dialysis].[SessionComplications] ADD  CONSTRAINT [DF_SessionComplications_OccurredAt]  DEFAULT (sysdatetime()) FOR [OccurredAt]
GO
ALTER TABLE [dialysis].[SessionComplications] ADD  CONSTRAINT [DF_SessionComplications_DoctorNotified]  DEFAULT ((0)) FOR [DoctorNotified]
GO
ALTER TABLE [dialysis].[SessionComplications] ADD  CONSTRAINT [DF_SessionComplications_CreatedAt]  DEFAULT (sysdatetime()) FOR [CreatedAt]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE TABLE [dialysis].[SessionConsumptions](
	[SessionConsumptionID] [bigint] IDENTITY(1,1) NOT NULL,
	[DialysisSessionID] [bigint] NOT NULL,
	[InventoryItemID] [int] NOT NULL,
	[InventoryBatchID] [bigint] NULL,
	[Quantity] [decimal](18, 3) NOT NULL,
	[ConsumedAt] [datetime2](0) NOT NULL,
	[RecordedByUserID] [int] NULL,
 CONSTRAINT [PK_SessionConsumptions] PRIMARY KEY CLUSTERED 
(
	[SessionConsumptionID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
) ON [PRIMARY]

GO
ALTER TABLE [dialysis].[SessionConsumptions] ADD  CONSTRAINT [DF_SessionConsumptions_ConsumedAt]  DEFAULT (sysdatetime()) FOR [ConsumedAt]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE TABLE [dialysis].[SessionEvents](
	[SessionEventID] [bigint] IDENTITY(1,1) NOT NULL,
	[DialysisSessionID] [bigint] NOT NULL,
	[EventTime] [datetime2](0) NOT NULL,
	[EventType] [nvarchar](100) NOT NULL,
	[EventSeverityID] [tinyint] NULL,
	[EventDescription] [nvarchar](2000) NOT NULL,
	[ActionTaken] [nvarchar](2000) NULL,
	[RecordedByUserID] [int] NULL,
 CONSTRAINT [PK_SessionEvents] PRIMARY KEY CLUSTERED 
(
	[SessionEventID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
) ON [PRIMARY]

GO
ALTER TABLE [dialysis].[SessionEvents] ADD  CONSTRAINT [DF_SessionEvents_EventTime]  DEFAULT (sysdatetime()) FOR [EventTime]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE TABLE [dialysis].[SessionMedications](
	[SessionMedicationID] [bigint] IDENTITY(1,1) NOT NULL,
	[DialysisSessionID] [bigint] NOT NULL,
	[MedicationName] [nvarchar](200) NOT NULL,
	[DoseText] [nvarchar](100) NULL,
	[RouteID] [tinyint] NULL,
	[GivenAt] [datetime2](0) NULL,
	[GivenByUserID] [int] NULL,
	[Notes] [nvarchar](1000) NULL,
	[SessionOrderID] [bigint] NULL,
	[MedicationID] [int] NULL,
	[InventoryItemID] [int] NULL,
	[InventoryBatchID] [bigint] NULL,
	[InventoryLocationID] [int] NULL,
	[Quantity] [decimal](18, 3) NULL,
	[UnitID] [int] NULL,
	[StockMovementID] [bigint] NULL,
	[IsFromInventory] [bit] NOT NULL,
 CONSTRAINT [PK_SessionMedications] PRIMARY KEY CLUSTERED 
(
	[SessionMedicationID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
) ON [PRIMARY]

GO
CREATE NONCLUSTERED INDEX [IX_SessionMedications_Inventory] ON [dialysis].[SessionMedications]
(
	[InventoryItemID] ASC,
	[InventoryBatchID] ASC,
	[GivenAt] DESC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
GO
ALTER TABLE [dialysis].[SessionMedications] ADD  CONSTRAINT [DF_SessionMedications_IsFromInventory]  DEFAULT ((0)) FOR [IsFromInventory]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE TABLE [dialysis].[SessionOrders](
	[SessionOrderID] [bigint] IDENTITY(1,1) NOT NULL,
	[DialysisSessionID] [bigint] NOT NULL,
	[PatientID] [int] NOT NULL,
	[SessionOrderTypeID] [tinyint] NOT NULL,
	[SessionOrderStatusID] [tinyint] NOT NULL,
	[OrderNo] [nvarchar](50) NOT NULL,
	[OrderTitle] [nvarchar](250) NOT NULL,
	[OrderPriority] [nvarchar](30) NOT NULL,
	[RelatedEntityName] [nvarchar](100) NULL,
	[RelatedEntityID] [bigint] NULL,
	[RequestedByStaffID] [int] NULL,
	[RequestedByUserID] [int] NULL,
	[RequestedAt] [datetime2](0) NOT NULL,
	[CompletedAt] [datetime2](0) NULL,
	[CancelledAt] [datetime2](0) NULL,
	[CancelReason] [nvarchar](500) NULL,
	[Notes] [nvarchar](1000) NULL,
 CONSTRAINT [PK_SessionOrders] PRIMARY KEY CLUSTERED 
(
	[SessionOrderID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY],
 CONSTRAINT [UQ_SessionOrders_OrderNo] UNIQUE NONCLUSTERED 
(
	[OrderNo] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
) ON [PRIMARY]

GO
CREATE NONCLUSTERED INDEX [IX_SessionOrders_Session_Status] ON [dialysis].[SessionOrders]
(
	[DialysisSessionID] ASC,
	[SessionOrderStatusID] ASC,
	[RequestedAt] DESC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
GO
ALTER TABLE [dialysis].[SessionOrders] ADD  CONSTRAINT [DF_SessionOrders_Status]  DEFAULT ((1)) FOR [SessionOrderStatusID]
GO
ALTER TABLE [dialysis].[SessionOrders] ADD  CONSTRAINT [DF_SessionOrders_Priority]  DEFAULT (N'ROUTINE') FOR [OrderPriority]
GO
ALTER TABLE [dialysis].[SessionOrders] ADD  CONSTRAINT [DF_SessionOrders_RequestedAt]  DEFAULT (sysdatetime()) FOR [RequestedAt]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE TABLE [dialysis].[SessionReadings](
	[SessionReadingID] [bigint] IDENTITY(1,1) NOT NULL,
	[DialysisSessionID] [bigint] NOT NULL,
	[ReadingTime] [datetime2](0) NOT NULL,
	[ReadingHourNo] [int] NULL,
	[BodyWeight_Kg] [decimal](8, 2) NULL,
	[SystolicBP] [int] NULL,
	[DiastolicBP] [int] NULL,
	[BFR_ML_Min] [int] NULL,
	[VP] [int] NULL,
	[UFRate_ML_Hour] [int] NULL,
	[Temperature_C] [decimal](5, 2) NULL,
	[Pulse] [int] NULL,
	[SPO2] [int] NULL,
	[Comments] [nvarchar](1000) NULL,
	[EnteredByUserID] [int] NULL,
	[CreatedAt] [datetime2](0) NOT NULL,
 CONSTRAINT [PK_SessionReadings] PRIMARY KEY CLUSTERED 
(
	[SessionReadingID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
) ON [PRIMARY]

GO
CREATE NONCLUSTERED INDEX [IX_SessionReadings_Session_Time] ON [dialysis].[SessionReadings]
(
	[DialysisSessionID] ASC,
	[ReadingTime] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
GO
ALTER TABLE [dialysis].[SessionReadings] ADD  CONSTRAINT [DF_SessionReadings_CreatedAt]  DEFAULT (sysdatetime()) FOR [CreatedAt]
GO
ALTER TABLE [dialysis].[SessionReadings]  WITH CHECK ADD  CONSTRAINT [CK_SessionReadings_SPO2] CHECK  (([SPO2] IS NULL OR [SPO2]>=(0) AND [SPO2]<=(100)))
GO
ALTER TABLE [dialysis].[SessionReadings] CHECK CONSTRAINT [CK_SessionReadings_SPO2]
GO
ALTER TABLE [dialysis].[SessionReadings]  WITH CHECK ADD  CONSTRAINT [CK_SessionReadings_Temp] CHECK  (([Temperature_C] IS NULL OR [Temperature_C]>=(30) AND [Temperature_C]<=(45)))
GO
ALTER TABLE [dialysis].[SessionReadings] CHECK CONSTRAINT [CK_SessionReadings_Temp]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE TABLE [dialysis].[SessionRescheduleRequests](
	[SessionRescheduleRequestID] [bigint] IDENTITY(1,1) NOT NULL,
	[PatientID] [int] NOT NULL,
	[OriginalDialysisSessionID] [bigint] NULL,
	[OriginalDate] [date] NOT NULL,
	[NewDate] [date] NOT NULL,
	[NewShiftTypeID] [tinyint] NULL,
	[NewMachineID] [int] NULL,
	[RequestReason] [nvarchar](500) NULL,
	[RequestStatus] [nvarchar](30) NOT NULL,
	[ApprovedByUserID] [int] NULL,
	[ApprovedAt] [datetime2](7) NULL,
	[CreatedByUserID] [int] NULL,
	[CreatedAt] [datetime2](7) NOT NULL,
PRIMARY KEY CLUSTERED 
(
	[SessionRescheduleRequestID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
) ON [PRIMARY]

GO
ALTER TABLE [dialysis].[SessionRescheduleRequests] ADD  CONSTRAINT [DF_SessionRescheduleRequests_Status]  DEFAULT (N'DRAFT') FOR [RequestStatus]
GO
ALTER TABLE [dialysis].[SessionRescheduleRequests] ADD  CONSTRAINT [DF_SessionRescheduleRequests_CreatedAt]  DEFAULT (sysdatetime()) FOR [CreatedAt]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE TABLE [dialysis].[TreatmentGroups](
	[TreatmentGroupID] [int] IDENTITY(1,1) NOT NULL,
	[GroupCode] [nvarchar](50) NOT NULL,
	[GroupNameAr] [nvarchar](200) NOT NULL,
	[GroupNameEn] [nvarchar](200) NULL,
	[TreatmentUnitID] [int] NULL,
	[SupervisingDoctorID] [int] NULL,
	[ScheduledDays] [nvarchar](200) NOT NULL,
	[ShiftTypeID] [tinyint] NULL,
	[StartTime] [time](0) NULL,
	[EndTime] [time](0) NULL,
	[MaxPatients] [int] NOT NULL,
	[AvailableMachines] [int] NOT NULL,
	[IsActive] [bit] NOT NULL,
	[CreatedAt] [datetime2](0) NOT NULL,
	[CreatedByUserID] [int] NULL,
	[AllowOverCapacity] [bit] NOT NULL,
	[RequiresIsolationPolicy] [bit] NOT NULL,
	[GroupStartDate] [date] NULL,
 CONSTRAINT [PK_TreatmentGroups] PRIMARY KEY CLUSTERED 
(
	[TreatmentGroupID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY],
 CONSTRAINT [UQ_TreatmentGroups_Code] UNIQUE NONCLUSTERED 
(
	[GroupCode] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
) ON [PRIMARY]

GO
ALTER TABLE [dialysis].[TreatmentGroups] ADD  CONSTRAINT [DF_TreatmentGroups_MaxPatients]  DEFAULT ((0)) FOR [MaxPatients]
GO
ALTER TABLE [dialysis].[TreatmentGroups] ADD  CONSTRAINT [DF_TreatmentGroups_AvailableMachines]  DEFAULT ((0)) FOR [AvailableMachines]
GO
ALTER TABLE [dialysis].[TreatmentGroups] ADD  CONSTRAINT [DF_TreatmentGroups_IsActive]  DEFAULT ((1)) FOR [IsActive]
GO
ALTER TABLE [dialysis].[TreatmentGroups] ADD  CONSTRAINT [DF_TreatmentGroups_CreatedAt]  DEFAULT (sysdatetime()) FOR [CreatedAt]
GO
ALTER TABLE [dialysis].[TreatmentGroups] ADD  CONSTRAINT [DF_TreatmentGroups_AllowOverCapacity]  DEFAULT ((0)) FOR [AllowOverCapacity]
GO
ALTER TABLE [dialysis].[TreatmentGroups] ADD  CONSTRAINT [DF_TreatmentGroups_RequiresIsolationPolicy]  DEFAULT ((0)) FOR [RequiresIsolationPolicy]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE TABLE [dialysis].[TreatmentGroupScheduleExceptions](
	[TreatmentGroupScheduleExceptionID] [bigint] IDENTITY(1,1) NOT NULL,
	[TreatmentGroupID] [int] NOT NULL,
	[ExceptionDate] [date] NOT NULL,
	[ExceptionType] [nvarchar](30) NOT NULL,
	[ReplacementDate] [date] NULL,
	[ReplacementShiftTypeID] [tinyint] NULL,
	[ReasonText] [nvarchar](500) NULL,
	[CreatedByUserID] [int] NULL,
	[CreatedAt] [datetime2](7) NOT NULL,
PRIMARY KEY CLUSTERED 
(
	[TreatmentGroupScheduleExceptionID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
) ON [PRIMARY]

GO
ALTER TABLE [dialysis].[TreatmentGroupScheduleExceptions] ADD  CONSTRAINT [DF_TreatmentGroupScheduleExceptions_CreatedAt]  DEFAULT (sysdatetime()) FOR [CreatedAt]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE TABLE [dialysis].[TreatmentUnits](
	[TreatmentUnitID] [int] IDENTITY(1,1) NOT NULL,
	[UnitCode] [nvarchar](50) NOT NULL,
	[UnitNameAr] [nvarchar](200) NOT NULL,
	[UnitNameEn] [nvarchar](200) NULL,
	[LocationText] [nvarchar](300) NULL,
	[IsActive] [bit] NOT NULL,
 CONSTRAINT [PK_TreatmentUnits] PRIMARY KEY CLUSTERED 
(
	[TreatmentUnitID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY],
 CONSTRAINT [UQ_TreatmentUnits_Code] UNIQUE NONCLUSTERED 
(
	[UnitCode] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
) ON [PRIMARY]

GO
ALTER TABLE [dialysis].[TreatmentUnits] ADD  CONSTRAINT [DF_TreatmentUnits_IsActive]  DEFAULT ((1)) FOR [IsActive]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE TABLE [infection].[InfectionIncidents](
	[InfectionIncidentID] [bigint] IDENTITY(1,1) NOT NULL,
	[PatientID] [int] NULL,
	[MachineID] [int] NULL,
	[RoomID] [int] NULL,
	[IncidentDate] [datetime2](0) NOT NULL,
	[IncidentType] [nvarchar](150) NOT NULL,
	[Description] [nvarchar](2000) NOT NULL,
	[ActionTaken] [nvarchar](2000) NULL,
	[ReportedByUserID] [int] NULL,
	[ClosedAt] [datetime2](0) NULL,
 CONSTRAINT [PK_InfectionIncidents] PRIMARY KEY CLUSTERED 
(
	[InfectionIncidentID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
) ON [PRIMARY]

GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE TABLE [infection].[InfectionIsolationPolicies](
	[InfectionIsolationPolicyID] [int] IDENTITY(1,1) NOT NULL,
	[InfectionTypeID] [tinyint] NOT NULL,
	[RoomID] [int] NULL,
	[MachineID] [int] NULL,
	[TreatmentGroupID] [int] NULL,
	[PolicyNameAr] [nvarchar](200) NOT NULL,
	[PolicyRules] [nvarchar](1000) NULL,
	[IsActive] [bit] NOT NULL,
	[CreatedAt] [datetime2](7) NOT NULL,
PRIMARY KEY CLUSTERED 
(
	[InfectionIsolationPolicyID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
) ON [PRIMARY]

GO
ALTER TABLE [infection].[InfectionIsolationPolicies] ADD  CONSTRAINT [DF_InfectionIsolationPolicies_IsActive]  DEFAULT ((1)) FOR [IsActive]
GO
ALTER TABLE [infection].[InfectionIsolationPolicies] ADD  CONSTRAINT [DF_InfectionIsolationPolicies_CreatedAt]  DEFAULT (sysdatetime()) FOR [CreatedAt]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE TABLE [infection].[InfectionScreenings](
	[InfectionScreeningID] [bigint] IDENTITY(1,1) NOT NULL,
	[PatientID] [int] NOT NULL,
	[ScreeningDate] [date] NOT NULL,
	[HIVResult] [nvarchar](50) NULL,
	[HCVResult] [nvarchar](50) NULL,
	[HBVResult] [nvarchar](50) NULL,
	[Notes] [nvarchar](1000) NULL,
	[EnteredByUserID] [int] NULL,
	[CreatedAt] [datetime2](0) NOT NULL,
	[SourceType] [nvarchar](30) NULL,
	[LabOrderID] [bigint] NULL,
	[LabResultID] [bigint] NULL,
 CONSTRAINT [PK_InfectionScreenings] PRIMARY KEY CLUSTERED 
(
	[InfectionScreeningID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
) ON [PRIMARY]

GO
ALTER TABLE [infection].[InfectionScreenings] ADD  CONSTRAINT [DF_InfectionScreenings_CreatedAt]  DEFAULT (sysdatetime()) FOR [CreatedAt]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE TABLE [infection].[InfectionStatusChangeApprovals](
	[InfectionStatusChangeApprovalID] [bigint] IDENTITY(1,1) NOT NULL,
	[PatientID] [int] NOT NULL,
	[OldInfectionTypeID] [tinyint] NULL,
	[NewInfectionTypeID] [tinyint] NOT NULL,
	[SourceType] [nvarchar](50) NOT NULL,
	[SourceRecordID] [bigint] NULL,
	[ChangeReason] [nvarchar](500) NULL,
	[ApprovalStatus] [nvarchar](30) NOT NULL,
	[RequestedByUserID] [int] NULL,
	[RequestedAt] [datetime2](7) NOT NULL,
	[ApprovedByStaffID] [int] NULL,
	[ApprovedAt] [datetime2](7) NULL,
	[ApprovalNotes] [nvarchar](500) NULL,
PRIMARY KEY CLUSTERED 
(
	[InfectionStatusChangeApprovalID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
) ON [PRIMARY]

GO
ALTER TABLE [infection].[InfectionStatusChangeApprovals] ADD  CONSTRAINT [DF_InfectionStatusChangeApprovals_Status]  DEFAULT (N'PENDING') FOR [ApprovalStatus]
GO
ALTER TABLE [infection].[InfectionStatusChangeApprovals] ADD  CONSTRAINT [DF_InfectionStatusChangeApprovals_RequestedAt]  DEFAULT (sysdatetime()) FOR [RequestedAt]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE TABLE [infection].[PatientInfectionHistory](
	[PatientInfectionHistoryID] [int] IDENTITY(1,1) NOT NULL,
	[PatientID] [int] NOT NULL,
	[InfectionTypeID] [tinyint] NOT NULL,
	[TestDate] [date] NULL,
	[ResultText] [nvarchar](100) NULL,
	[EffectiveFrom] [date] NOT NULL,
	[EffectiveTo] [date] NULL,
	[Notes] [nvarchar](1000) NULL,
	[RecordedByUserID] [int] NULL,
	[RecordedAt] [datetime2](0) NOT NULL,
	[SourceType] [nvarchar](30) NULL,
	[SourceTable] [nvarchar](128) NULL,
	[SourceRecordID] [bigint] NULL,
	[LabOrderID] [bigint] NULL,
	[LabResultID] [bigint] NULL,
	[ChangeReason] [nvarchar](500) NULL,
	[ApprovedByStaffID] [int] NULL,
	[CreatedByUserID] [int] NULL,
 CONSTRAINT [PK_PatientInfectionHistory] PRIMARY KEY CLUSTERED 
(
	[PatientInfectionHistoryID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
) ON [PRIMARY]

GO
CREATE NONCLUSTERED INDEX [IX_PatientInfectionHistory_LabResult] ON [infection].[PatientInfectionHistory]
(
	[PatientID] ASC,
	[LabResultID] ASC,
	[InfectionTypeID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
GO
ALTER TABLE [infection].[PatientInfectionHistory] ADD  CONSTRAINT [DF_PatientInfectionHistory_RecordedAt]  DEFAULT (sysdatetime()) FOR [RecordedAt]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE TABLE [inventory].[DisposalVoucherItems](
	[DisposalVoucherItemID] [bigint] IDENTITY(1,1) NOT NULL,
	[DisposalVoucherID] [bigint] NOT NULL,
	[InventoryItemID] [int] NOT NULL,
	[InventoryBatchID] [bigint] NULL,
	[Quantity] [decimal](18, 3) NOT NULL,
	[UnitCost] [decimal](18, 4) NULL,
	[StockMovementID] [bigint] NULL,
	[Notes] [nvarchar](500) NULL,
PRIMARY KEY CLUSTERED 
(
	[DisposalVoucherItemID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
) ON [PRIMARY]

GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE TABLE [inventory].[DisposalVouchers](
	[DisposalVoucherID] [bigint] IDENTITY(1,1) NOT NULL,
	[DisposalVoucherNo] [nvarchar](50) NOT NULL,
	[InventoryLocationID] [int] NOT NULL,
	[DisposalReasonCode] [nvarchar](50) NOT NULL,
	[DisposalDate] [datetime2](7) NOT NULL,
	[DisposalStatus] [nvarchar](30) NOT NULL,
	[Notes] [nvarchar](1000) NULL,
	[CreatedByUserID] [int] NULL,
	[ApprovedByUserID] [int] NULL,
	[ApprovedAt] [datetime2](7) NULL,
PRIMARY KEY CLUSTERED 
(
	[DisposalVoucherID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY],
UNIQUE NONCLUSTERED 
(
	[DisposalVoucherNo] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
) ON [PRIMARY]

GO
ALTER TABLE [inventory].[DisposalVouchers] ADD  CONSTRAINT [DF_DisposalVouchers_DisposalDate]  DEFAULT (sysdatetime()) FOR [DisposalDate]
GO
ALTER TABLE [inventory].[DisposalVouchers] ADD  CONSTRAINT [DF_DisposalVouchers_Status]  DEFAULT (N'DRAFT') FOR [DisposalStatus]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE TABLE [inventory].[InventoryBatches](
	[InventoryBatchID] [bigint] IDENTITY(1,1) NOT NULL,
	[InventoryItemID] [int] NOT NULL,
	[BatchNo] [nvarchar](100) NULL,
	[ExpiryDate] [date] NULL,
	[ManufactureDate] [date] NULL,
	[UnitCost] [decimal](18, 4) NULL,
	[CreatedAt] [datetime2](0) NOT NULL,
	[LotNo] [nvarchar](100) NULL,
	[ManufacturingDate] [date] NULL,
 CONSTRAINT [PK_InventoryBatches] PRIMARY KEY CLUSTERED 
(
	[InventoryBatchID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
) ON [PRIMARY]

GO
ALTER TABLE [inventory].[InventoryBatches] ADD  CONSTRAINT [DF_InventoryBatches_CreatedAt]  DEFAULT (sysdatetime()) FOR [CreatedAt]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE TABLE [inventory].[InventoryCountItems](
	[InventoryCountItemID] [bigint] IDENTITY(1,1) NOT NULL,
	[InventoryCountID] [bigint] NOT NULL,
	[InventoryItemID] [int] NOT NULL,
	[InventoryBatchID] [bigint] NULL,
	[BookQty] [decimal](18, 3) NOT NULL,
	[CountedQty] [decimal](18, 3) NOT NULL,
	[DifferenceQty]  AS ([CountedQty]-[BookQty]),
	[UnitCost] [decimal](18, 4) NULL,
	[AdjustmentStockMovementID] [bigint] NULL,
	[Notes] [nvarchar](500) NULL,
 CONSTRAINT [PK_InventoryCountItems] PRIMARY KEY CLUSTERED 
(
	[InventoryCountItemID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
) ON [PRIMARY]

GO
ALTER TABLE [inventory].[InventoryCountItems] ADD  CONSTRAINT [DF_InventoryCountItems_BookQty]  DEFAULT ((0)) FOR [BookQty]
GO
ALTER TABLE [inventory].[InventoryCountItems] ADD  CONSTRAINT [DF_InventoryCountItems_CountedQty]  DEFAULT ((0)) FOR [CountedQty]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE TABLE [inventory].[InventoryCounts](
	[InventoryCountID] [bigint] IDENTITY(1,1) NOT NULL,
	[CountNo] [nvarchar](50) NOT NULL,
	[InventoryLocationID] [int] NOT NULL,
	[CountType] [nvarchar](30) NOT NULL,
	[CountDate] [datetime2](0) NOT NULL,
	[CountStatus] [nvarchar](30) NOT NULL,
	[StartedByUserID] [int] NULL,
	[ApprovedByUserID] [int] NULL,
	[ApprovedAt] [datetime2](0) NULL,
	[Notes] [nvarchar](1000) NULL,
	[StockAdjustmentVoucherID] [bigint] NULL,
	[CancelReason] [nvarchar](300) NULL,
 CONSTRAINT [PK_InventoryCounts] PRIMARY KEY CLUSTERED 
(
	[InventoryCountID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY],
 CONSTRAINT [UQ_InventoryCounts_CountNo] UNIQUE NONCLUSTERED 
(
	[CountNo] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
) ON [PRIMARY]

GO
CREATE UNIQUE NONCLUSTERED INDEX [UX_InventoryCounts_OneInProgress] ON [inventory].[InventoryCounts]
(
	[InventoryLocationID] ASC
)
WHERE ([CountStatus]=N'IN_PROGRESS')
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, IGNORE_DUP_KEY = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
GO
ALTER TABLE [inventory].[InventoryCounts] ADD  CONSTRAINT [DF_InventoryCounts_CountDate]  DEFAULT (sysdatetime()) FOR [CountDate]
GO
ALTER TABLE [inventory].[InventoryCounts] ADD  CONSTRAINT [DF_InventoryCounts_Status]  DEFAULT (N'DRAFT') FOR [CountStatus]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE TABLE [inventory].[InventoryItems](
	[InventoryItemID] [int] IDENTITY(1,1) NOT NULL,
	[ItemCode] [nvarchar](50) NOT NULL,
	[ItemNameAr] [nvarchar](200) NOT NULL,
	[ItemNameEn] [nvarchar](200) NULL,
	[ItemCategoryID] [int] NOT NULL,
	[UnitID] [int] NULL,
	[Barcode] [nvarchar](100) NULL,
	[MedicationID] [int] NULL,
	[MinStockQty] [decimal](18, 3) NOT NULL,
	[MaxStockQty] [decimal](18, 3) NULL,
	[IsBatchTracked] [bit] NOT NULL,
	[IsExpiryTracked] [bit] NOT NULL,
	[IsActive] [bit] NOT NULL,
	[DefaultIssueUnitID] [int] NULL,
	[LastPurchasePrice] [decimal](18, 4) NULL,
	[ManufacturerName] [nvarchar](200) NULL,
	[OriginCountry] [nvarchar](100) NULL,
	[ImagePath] [nvarchar](500) NULL,
	[ReorderPointQty] [decimal](18, 3) NULL,
	[ItemTypeCode] [nvarchar](50) NULL,
	[NotesText] [nvarchar](1000) NULL,
 CONSTRAINT [PK_InventoryItems] PRIMARY KEY CLUSTERED 
(
	[InventoryItemID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY],
 CONSTRAINT [UQ_InventoryItems_Code] UNIQUE NONCLUSTERED 
(
	[ItemCode] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
) ON [PRIMARY]

GO
ALTER TABLE [inventory].[InventoryItems] ADD  CONSTRAINT [DF_InventoryItems_MinStock]  DEFAULT ((0)) FOR [MinStockQty]
GO
ALTER TABLE [inventory].[InventoryItems] ADD  CONSTRAINT [DF_InventoryItems_BatchTracked]  DEFAULT ((1)) FOR [IsBatchTracked]
GO
ALTER TABLE [inventory].[InventoryItems] ADD  CONSTRAINT [DF_InventoryItems_ExpiryTracked]  DEFAULT ((1)) FOR [IsExpiryTracked]
GO
ALTER TABLE [inventory].[InventoryItems] ADD  CONSTRAINT [DF_InventoryItems_IsActive]  DEFAULT ((1)) FOR [IsActive]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE TABLE [inventory].[InventoryLocations](
	[InventoryLocationID] [int] IDENTITY(1,1) NOT NULL,
	[LocationCode] [nvarchar](50) NOT NULL,
	[LocationNameAr] [nvarchar](200) NOT NULL,
	[DepartmentID] [int] NULL,
	[IsPharmacy] [bit] NOT NULL,
	[IsActive] [bit] NOT NULL,
	[IsMainStore] [bit] NOT NULL,
 CONSTRAINT [PK_InventoryLocations] PRIMARY KEY CLUSTERED 
(
	[InventoryLocationID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY],
 CONSTRAINT [UQ_InventoryLocations_Code] UNIQUE NONCLUSTERED 
(
	[LocationCode] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
) ON [PRIMARY]

GO
ALTER TABLE [inventory].[InventoryLocations] ADD  CONSTRAINT [DF_InventoryLocations_IsPharmacy]  DEFAULT ((0)) FOR [IsPharmacy]
GO
ALTER TABLE [inventory].[InventoryLocations] ADD  CONSTRAINT [DF_InventoryLocations_IsActive]  DEFAULT ((1)) FOR [IsActive]
GO
ALTER TABLE [inventory].[InventoryLocations] ADD  CONSTRAINT [DF_InventoryLocations_IsMainStore]  DEFAULT ((0)) FOR [IsMainStore]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE TABLE [inventory].[IssueVoucherItems](
	[IssueVoucherItemID] [bigint] IDENTITY(1,1) NOT NULL,
	[IssueVoucherID] [bigint] NOT NULL,
	[InventoryItemID] [int] NOT NULL,
	[InventoryBatchID] [bigint] NULL,
	[DoseText] [nvarchar](100) NULL,
	[Quantity] [decimal](18, 3) NOT NULL,
	[UnitID] [int] NULL,
	[UnitCost] [decimal](18, 4) NULL,
	[StockMovementID] [bigint] NULL,
	[Notes] [nvarchar](500) NULL,
	[BatchNoSnapshot] [nvarchar](100) NULL,
	[LotNoSnapshot] [nvarchar](100) NULL,
	[ExpiryDateSnapshot] [date] NULL,
	[LineTotal]  AS ([Quantity]*isnull([UnitCost],(0))),
 CONSTRAINT [PK_IssueVoucherItems] PRIMARY KEY CLUSTERED 
(
	[IssueVoucherItemID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
) ON [PRIMARY]

GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE TABLE [inventory].[IssueVouchers](
	[IssueVoucherID] [bigint] IDENTITY(1,1) NOT NULL,
	[IssueVoucherNo] [nvarchar](50) NOT NULL,
	[PatientID] [int] NULL,
	[DialysisSessionID] [bigint] NULL,
	[DoctorStaffID] [int] NULL,
	[TreatmentGroupID] [int] NULL,
	[InventoryLocationID] [int] NOT NULL,
	[IssueDate] [datetime2](0) NOT NULL,
	[IssuedByUserID] [int] NULL,
	[Notes] [nvarchar](1000) NULL,
	[IssueTypeCode] [nvarchar](40) NOT NULL,
	[IssueStatus] [nvarchar](30) NOT NULL,
	[ApprovedAt] [datetime2](0) NULL,
	[ApprovedByUserID] [int] NULL,
	[CancelledAt] [datetime2](0) NULL,
	[CancelledByUserID] [int] NULL,
	[CancelReason] [nvarchar](500) NULL,
	[MedicationBagID] [bigint] NULL,
	[TotalCost] [decimal](18, 4) NULL,
	[ReceivedByName] [nvarchar](200) NULL,
	[ReceiverRelationship] [nvarchar](100) NULL,
	[PrescriptionRef] [nvarchar](100) NULL,
 CONSTRAINT [PK_IssueVouchers] PRIMARY KEY CLUSTERED 
(
	[IssueVoucherID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY],
 CONSTRAINT [UQ_IssueVouchers_No] UNIQUE NONCLUSTERED 
(
	[IssueVoucherNo] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
) ON [PRIMARY]

GO
ALTER TABLE [inventory].[IssueVouchers] ADD  CONSTRAINT [DF_IssueVouchers_IssueDate]  DEFAULT (sysdatetime()) FOR [IssueDate]
GO
ALTER TABLE [inventory].[IssueVouchers] ADD  CONSTRAINT [DF_IssueVouchers_Type]  DEFAULT (N'PATIENT') FOR [IssueTypeCode]
GO
ALTER TABLE [inventory].[IssueVouchers] ADD  CONSTRAINT [DF_IssueVouchers_Status]  DEFAULT (N'APPROVED') FOR [IssueStatus]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE TABLE [inventory].[PurchaseReceiptItems](
	[PurchaseReceiptItemID] [bigint] IDENTITY(1,1) NOT NULL,
	[PurchaseReceiptID] [bigint] NOT NULL,
	[InventoryItemID] [int] NOT NULL,
	[InventoryBatchID] [bigint] NULL,
	[Quantity] [decimal](18, 3) NOT NULL,
	[UnitCost] [decimal](18, 4) NULL,
	[ExpiryDate] [date] NULL,
	[StockMovementID] [bigint] NULL,
	[BatchNo] [nvarchar](100) NULL,
	[LotNo] [nvarchar](100) NULL,
	[ManufacturingDate] [date] NULL,
	[Notes] [nvarchar](500) NULL,
	[LineTotal]  AS ([Quantity]*isnull([UnitCost],(0))),
 CONSTRAINT [PK_PurchaseReceiptItems] PRIMARY KEY CLUSTERED 
(
	[PurchaseReceiptItemID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
) ON [PRIMARY]

GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE TABLE [inventory].[PurchaseReceipts](
	[PurchaseReceiptID] [bigint] IDENTITY(1,1) NOT NULL,
	[ReceiptNo] [nvarchar](50) NOT NULL,
	[SupplierID] [int] NULL,
	[InventoryLocationID] [int] NOT NULL,
	[ReceiptDate] [datetime2](0) NOT NULL,
	[InvoiceNo] [nvarchar](100) NULL,
	[TotalCost] [decimal](18, 3) NULL,
	[ReceivedByUserID] [int] NULL,
	[Notes] [nvarchar](1000) NULL,
	[CreatedAt] [datetime2](0) NOT NULL,
	[ReceiptStatus] [nvarchar](30) NOT NULL,
	[ApprovedAt] [datetime2](0) NULL,
	[ApprovedByUserID] [int] NULL,
	[CancelledAt] [datetime2](0) NULL,
	[CancelledByUserID] [int] NULL,
	[CancelReason] [nvarchar](500) NULL,
	[ApprovalNotes] [nvarchar](500) NULL,
 CONSTRAINT [PK_PurchaseReceipts] PRIMARY KEY CLUSTERED 
(
	[PurchaseReceiptID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY],
 CONSTRAINT [UQ_PurchaseReceipts_ReceiptNo] UNIQUE NONCLUSTERED 
(
	[ReceiptNo] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
) ON [PRIMARY]

GO
CREATE NONCLUSTERED INDEX [IX_PurchaseReceipts_Date_Supplier] ON [inventory].[PurchaseReceipts]
(
	[ReceiptDate] DESC,
	[SupplierID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
GO
ALTER TABLE [inventory].[PurchaseReceipts] ADD  CONSTRAINT [DF_PurchaseReceipts_CreatedAt]  DEFAULT (sysdatetime()) FOR [CreatedAt]
GO
ALTER TABLE [inventory].[PurchaseReceipts] ADD  CONSTRAINT [DF_PurchaseReceipts_Status]  DEFAULT (N'APPROVED') FOR [ReceiptStatus]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE TABLE [inventory].[ReturnVoucherItems](
	[ReturnVoucherItemID] [bigint] IDENTITY(1,1) NOT NULL,
	[ReturnVoucherID] [bigint] NOT NULL,
	[InventoryItemID] [int] NOT NULL,
	[InventoryBatchID] [bigint] NULL,
	[Quantity] [decimal](18, 3) NOT NULL,
	[UnitID] [int] NULL,
	[UnitCost] [decimal](18, 4) NULL,
	[Notes] [nvarchar](500) NULL,
	[StockMovementID] [bigint] NULL,
	[SourceIssueVoucherItemID] [bigint] NULL,
PRIMARY KEY CLUSTERED 
(
	[ReturnVoucherItemID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
) ON [PRIMARY]

GO
CREATE NONCLUSTERED INDEX [IX_ReturnVoucherItems_SourceIssueItem] ON [inventory].[ReturnVoucherItems]
(
	[SourceIssueVoucherItemID] ASC
)
WHERE ([SourceIssueVoucherItemID] IS NOT NULL)
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE TABLE [inventory].[ReturnVouchers](
	[ReturnVoucherID] [bigint] IDENTITY(1,1) NOT NULL,
	[ReturnVoucherNo] [nvarchar](50) NOT NULL,
	[ReturnTypeCode] [nvarchar](30) NOT NULL,
	[SupplierID] [int] NULL,
	[PatientID] [int] NULL,
	[DialysisSessionID] [bigint] NULL,
	[InventoryLocationID] [int] NOT NULL,
	[ReturnDate] [datetime2](7) NOT NULL,
	[ReturnStatus] [nvarchar](30) NOT NULL,
	[Notes] [nvarchar](1000) NULL,
	[CreatedByUserID] [int] NULL,
	[ApprovedByUserID] [int] NULL,
	[ApprovedAt] [datetime2](7) NULL,
	[CancelledByUserID] [int] NULL,
	[CancelledAt] [datetime2](7) NULL,
	[CancelReason] [nvarchar](500) NULL,
	[SourceIssueVoucherID] [bigint] NULL,
PRIMARY KEY CLUSTERED 
(
	[ReturnVoucherID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY],
UNIQUE NONCLUSTERED 
(
	[ReturnVoucherNo] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
) ON [PRIMARY]

GO
ALTER TABLE [inventory].[ReturnVouchers] ADD  CONSTRAINT [DF_ReturnVouchers_ReturnDate]  DEFAULT (sysdatetime()) FOR [ReturnDate]
GO
ALTER TABLE [inventory].[ReturnVouchers] ADD  CONSTRAINT [DF_ReturnVouchers_Status]  DEFAULT (N'DRAFT') FOR [ReturnStatus]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE TABLE [inventory].[StockAdjustmentVoucherItems](
	[StockAdjustmentVoucherItemID] [bigint] IDENTITY(1,1) NOT NULL,
	[StockAdjustmentVoucherID] [bigint] NOT NULL,
	[InventoryItemID] [int] NOT NULL,
	[InventoryBatchID] [bigint] NULL,
	[SystemQty] [decimal](18, 3) NULL,
	[PhysicalQty] [decimal](18, 3) NOT NULL,
	[DifferenceQty]  AS (isnull([PhysicalQty],(0))-isnull([SystemQty],(0))) PERSISTED,
	[UnitCost] [decimal](18, 4) NULL,
	[StockMovementID] [bigint] NULL,
	[Notes] [nvarchar](500) NULL,
PRIMARY KEY CLUSTERED 
(
	[StockAdjustmentVoucherItemID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
) ON [PRIMARY]

GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE TABLE [inventory].[StockAdjustmentVouchers](
	[StockAdjustmentVoucherID] [bigint] IDENTITY(1,1) NOT NULL,
	[AdjustmentVoucherNo] [nvarchar](50) NOT NULL,
	[InventoryLocationID] [int] NOT NULL,
	[AdjustmentTypeCode] [nvarchar](30) NOT NULL,
	[AdjustmentDate] [datetime2](7) NOT NULL,
	[AdjustmentStatus] [nvarchar](30) NOT NULL,
	[ReasonText] [nvarchar](1000) NULL,
	[CreatedByUserID] [int] NULL,
	[ApprovedByUserID] [int] NULL,
	[ApprovedAt] [datetime2](7) NULL,
PRIMARY KEY CLUSTERED 
(
	[StockAdjustmentVoucherID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY],
UNIQUE NONCLUSTERED 
(
	[AdjustmentVoucherNo] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
) ON [PRIMARY]

GO
ALTER TABLE [inventory].[StockAdjustmentVouchers] ADD  CONSTRAINT [DF_StockAdjustmentVouchers_AdjustmentDate]  DEFAULT (sysdatetime()) FOR [AdjustmentDate]
GO
ALTER TABLE [inventory].[StockAdjustmentVouchers] ADD  CONSTRAINT [DF_StockAdjustmentVouchers_Status]  DEFAULT (N'DRAFT') FOR [AdjustmentStatus]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE TABLE [inventory].[StockMovements](
	[StockMovementID] [bigint] IDENTITY(1,1) NOT NULL,
	[InventoryItemID] [int] NOT NULL,
	[InventoryBatchID] [bigint] NULL,
	[InventoryLocationID] [int] NOT NULL,
	[MovementDate] [datetime2](0) NOT NULL,
	[MovementType] [nvarchar](50) NOT NULL,
	[QuantityIn] [decimal](18, 3) NOT NULL,
	[QuantityOut] [decimal](18, 3) NOT NULL,
	[UnitCost] [decimal](18, 4) NULL,
	[ReferenceType] [nvarchar](100) NULL,
	[ReferenceID] [bigint] NULL,
	[Notes] [nvarchar](1000) NULL,
	[CreatedByUserID] [int] NULL,
	[SupplierID] [int] NULL,
	[PurchaseReceiptID] [bigint] NULL,
	[PurchaseReceiptItemID] [bigint] NULL,
	[IssueVoucherID] [bigint] NULL,
	[IssueVoucherItemID] [bigint] NULL,
 CONSTRAINT [PK_StockMovements] PRIMARY KEY CLUSTERED 
(
	[StockMovementID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
) ON [PRIMARY]

GO
CREATE NONCLUSTERED INDEX [IX_StockMovements_Balance] ON [inventory].[StockMovements]
(
	[InventoryItemID] ASC,
	[InventoryLocationID] ASC,
	[InventoryBatchID] ASC
)
INCLUDE ( 	[QuantityIn],
	[QuantityOut],
	[UnitCost],
	[MovementDate]) WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
GO
CREATE NONCLUSTERED INDEX [IX_StockMovements_Item_Location_Date] ON [inventory].[StockMovements]
(
	[InventoryItemID] ASC,
	[InventoryLocationID] ASC,
	[MovementDate] DESC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
GO
CREATE NONCLUSTERED INDEX [IX_StockMovements_ItemLocationBatch] ON [inventory].[StockMovements]
(
	[InventoryItemID] ASC,
	[InventoryLocationID] ASC,
	[InventoryBatchID] ASC,
	[MovementDate] ASC
)
INCLUDE ( 	[QuantityIn],
	[QuantityOut],
	[UnitCost]) WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
GO
ALTER TABLE [inventory].[StockMovements] ADD  CONSTRAINT [DF_StockMovements_Date]  DEFAULT (sysdatetime()) FOR [MovementDate]
GO
ALTER TABLE [inventory].[StockMovements] ADD  CONSTRAINT [DF_StockMovements_In]  DEFAULT ((0)) FOR [QuantityIn]
GO
ALTER TABLE [inventory].[StockMovements] ADD  CONSTRAINT [DF_StockMovements_Out]  DEFAULT ((0)) FOR [QuantityOut]
GO
ALTER TABLE [inventory].[StockMovements]  WITH CHECK ADD  CONSTRAINT [CK_StockMovements_Qty] CHECK  (([QuantityIn]>=(0) AND [QuantityOut]>=(0) AND ([QuantityIn]>(0) OR [QuantityOut]>(0))))
GO
ALTER TABLE [inventory].[StockMovements] CHECK CONSTRAINT [CK_StockMovements_Qty]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE TABLE [inventory].[Suppliers](
	[SupplierID] [int] IDENTITY(1,1) NOT NULL,
	[SupplierCode] [nvarchar](50) NULL,
	[SupplierNameAr] [nvarchar](250) NOT NULL,
	[SupplierNameEn] [nvarchar](250) NULL,
	[ContactPerson] [nvarchar](200) NULL,
	[PhoneNo] [nvarchar](50) NULL,
	[Email] [nvarchar](150) NULL,
	[AddressText] [nvarchar](500) NULL,
	[TaxNo] [nvarchar](100) NULL,
	[IsActive] [bit] NOT NULL,
	[LicenseNo] [nvarchar](100) NULL,
 CONSTRAINT [PK_Suppliers] PRIMARY KEY CLUSTERED 
(
	[SupplierID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
) ON [PRIMARY]

GO
SET ANSI_PADDING ON

GO
CREATE UNIQUE NONCLUSTERED INDEX [UX_Suppliers_Code_NotNull] ON [inventory].[Suppliers]
(
	[SupplierCode] ASC
)
WHERE ([SupplierCode] IS NOT NULL)
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, IGNORE_DUP_KEY = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
GO
ALTER TABLE [inventory].[Suppliers] ADD  CONSTRAINT [DF_Suppliers_IsActive]  DEFAULT ((1)) FOR [IsActive]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE TABLE [inventory].[TransferVoucherItems](
	[TransferVoucherItemID] [bigint] IDENTITY(1,1) NOT NULL,
	[TransferVoucherID] [bigint] NOT NULL,
	[InventoryItemID] [int] NOT NULL,
	[InventoryBatchID] [bigint] NULL,
	[Quantity] [decimal](18, 3) NOT NULL,
	[UnitID] [int] NULL,
	[UnitCost] [decimal](18, 4) NULL,
	[OutStockMovementID] [bigint] NULL,
	[InStockMovementID] [bigint] NULL,
	[Notes] [nvarchar](500) NULL,
PRIMARY KEY CLUSTERED 
(
	[TransferVoucherItemID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
) ON [PRIMARY]

GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE TABLE [inventory].[TransferVouchers](
	[TransferVoucherID] [bigint] IDENTITY(1,1) NOT NULL,
	[TransferVoucherNo] [nvarchar](50) NOT NULL,
	[FromLocationID] [int] NOT NULL,
	[ToLocationID] [int] NOT NULL,
	[TransferDate] [datetime2](7) NOT NULL,
	[TransferStatus] [nvarchar](30) NOT NULL,
	[Notes] [nvarchar](1000) NULL,
	[CreatedByUserID] [int] NULL,
	[ApprovedByUserID] [int] NULL,
	[ApprovedAt] [datetime2](7) NULL,
	[CancelledByUserID] [int] NULL,
	[CancelledAt] [datetime2](7) NULL,
	[CancelReason] [nvarchar](500) NULL,
PRIMARY KEY CLUSTERED 
(
	[TransferVoucherID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY],
UNIQUE NONCLUSTERED 
(
	[TransferVoucherNo] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
) ON [PRIMARY]

GO
ALTER TABLE [inventory].[TransferVouchers] ADD  CONSTRAINT [DF_TransferVouchers_TransferDate]  DEFAULT (sysdatetime()) FOR [TransferDate]
GO
ALTER TABLE [inventory].[TransferVouchers] ADD  CONSTRAINT [DF_TransferVouchers_Status]  DEFAULT (N'DRAFT') FOR [TransferStatus]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE TABLE [lab].[LabCriticalNotifications](
	[LabCriticalNotificationID] [bigint] IDENTITY(1,1) NOT NULL,
	[LabResultID] [bigint] NOT NULL,
	[PatientID] [int] NOT NULL,
	[DoctorStaffID] [int] NULL,
	[NotificationStatus] [nvarchar](30) NOT NULL,
	[NotificationText] [nvarchar](1000) NOT NULL,
	[CreatedAt] [datetime2](7) NOT NULL,
	[AcknowledgedByUserID] [int] NULL,
	[AcknowledgedAt] [datetime2](7) NULL,
PRIMARY KEY CLUSTERED 
(
	[LabCriticalNotificationID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
) ON [PRIMARY]

GO
ALTER TABLE [lab].[LabCriticalNotifications] ADD  CONSTRAINT [DF_LabCriticalNotifications_Status]  DEFAULT (N'OPEN') FOR [NotificationStatus]
GO
ALTER TABLE [lab].[LabCriticalNotifications] ADD  CONSTRAINT [DF_LabCriticalNotifications_CreatedAt]  DEFAULT (sysdatetime()) FOR [CreatedAt]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE TABLE [lab].[LabOrders](
	[LabOrderID] [bigint] IDENTITY(1,1) NOT NULL,
	[LabOrderNo] [nvarchar](50) NOT NULL,
	[PatientID] [int] NOT NULL,
	[OrderedByStaffID] [int] NULL,
	[OrderedAt] [datetime2](0) NOT NULL,
	[SampleCollectedAt] [datetime2](0) NULL,
	[ResultedAt] [datetime2](0) NULL,
	[OrderStatus] [nvarchar](50) NOT NULL,
	[ClinicalNotes] [nvarchar](1000) NULL,
	[DialysisSessionID] [bigint] NULL,
	[OrderSource] [nvarchar](50) NOT NULL,
	[PriorityCode] [nvarchar](30) NOT NULL,
	[PatientMedicalRecordNoSnapshot] [nvarchar](50) NULL,
	[PatientNameSnapshot] [nvarchar](250) NULL,
	[RequestedByUserID] [int] NULL,
	[SentToLabAt] [datetime2](0) NULL,
	[ReceivedByLabAt] [datetime2](0) NULL,
	[CancelledAt] [datetime2](0) NULL,
	[CancelReason] [nvarchar](500) NULL,
	[SessionOrderID] [bigint] NULL,
 CONSTRAINT [PK_LabOrders] PRIMARY KEY CLUSTERED 
(
	[LabOrderID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY],
 CONSTRAINT [UQ_LabOrders_No] UNIQUE NONCLUSTERED 
(
	[LabOrderNo] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
) ON [PRIMARY]

GO
CREATE NONCLUSTERED INDEX [IX_LabOrders_Session] ON [lab].[LabOrders]
(
	[DialysisSessionID] ASC,
	[OrderedAt] DESC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
GO
SET ANSI_PADDING ON

GO
CREATE NONCLUSTERED INDEX [IX_LabOrders_Status_Date] ON [lab].[LabOrders]
(
	[OrderStatus] ASC,
	[OrderedAt] ASC
)
INCLUDE ( 	[PatientID],
	[DialysisSessionID],
	[PriorityCode],
	[LabOrderNo]) WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
GO
ALTER TABLE [lab].[LabOrders] ADD  CONSTRAINT [DF_LabOrders_OrderedAt]  DEFAULT (sysdatetime()) FOR [OrderedAt]
GO
ALTER TABLE [lab].[LabOrders] ADD  CONSTRAINT [DF_LabOrders_Status]  DEFAULT (N'Ordered') FOR [OrderStatus]
GO
ALTER TABLE [lab].[LabOrders] ADD  CONSTRAINT [DF_LabOrders_OrderSource]  DEFAULT (N'GENERAL') FOR [OrderSource]
GO
ALTER TABLE [lab].[LabOrders] ADD  CONSTRAINT [DF_LabOrders_Priority]  DEFAULT (N'ROUTINE') FOR [PriorityCode]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE TABLE [lab].[LabOrderTests](
	[LabOrderTestID] [bigint] IDENTITY(1,1) NOT NULL,
	[LabOrderID] [bigint] NOT NULL,
	[LabTestID] [int] NOT NULL,
	[SampleTypeID] [tinyint] NULL,
	[LabSampleID] [bigint] NULL,
	[TestStatus] [nvarchar](50) NOT NULL,
	[SortOrder] [int] NOT NULL,
	[AddedByLabUserID] [int] NULL,
	[AddedByLabAt] [datetime2](0) NULL,
	[CancelledByLabUserID] [int] NULL,
	[CancelledByLabAt] [datetime2](0) NULL,
	[LabActionNotes] [nvarchar](500) NULL,
	[IsAddedByLab] [bit] NOT NULL,
 CONSTRAINT [PK_LabOrderTests] PRIMARY KEY CLUSTERED 
(
	[LabOrderTestID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY],
 CONSTRAINT [UQ_LabOrderTests_Order_Test] UNIQUE NONCLUSTERED 
(
	[LabOrderID] ASC,
	[LabTestID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
) ON [PRIMARY]

GO
ALTER TABLE [lab].[LabOrderTests] ADD  CONSTRAINT [DF_LabOrderTests_Status]  DEFAULT (N'ORDERED') FOR [TestStatus]
GO
ALTER TABLE [lab].[LabOrderTests] ADD  CONSTRAINT [DF_LabOrderTests_Sort]  DEFAULT ((0)) FOR [SortOrder]
GO
ALTER TABLE [lab].[LabOrderTests] ADD  CONSTRAINT [DF_LabOrderTests_IsAddedByLab]  DEFAULT ((0)) FOR [IsAddedByLab]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE TABLE [lab].[LabResultAttachments](
	[LabResultAttachmentID] [bigint] IDENTITY(1,1) NOT NULL,
	[LabResultID] [bigint] NOT NULL,
	[FileName] [nvarchar](255) NOT NULL,
	[FilePath] [nvarchar](1000) NOT NULL,
	[ContentType] [nvarchar](100) NULL,
	[FileSizeBytes] [bigint] NULL,
	[AttachmentNotes] [nvarchar](1000) NULL,
	[UploadedAt] [datetime2](0) NOT NULL,
	[UploadedByUserID] [int] NULL,
 CONSTRAINT [PK_LabResultAttachments] PRIMARY KEY CLUSTERED 
(
	[LabResultAttachmentID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
) ON [PRIMARY]

GO
ALTER TABLE [lab].[LabResultAttachments] ADD  CONSTRAINT [DF_LabResultAttachments_UploadedAt]  DEFAULT (sysdatetime()) FOR [UploadedAt]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE TABLE [lab].[LabResultAuditLog](
	[LabResultAuditLogID] [bigint] IDENTITY(1,1) NOT NULL,
	[LabResultID] [bigint] NOT NULL,
	[LabOrderID] [bigint] NOT NULL,
	[LabOrderTestID] [bigint] NULL,
	[ActionType] [nvarchar](50) NOT NULL,
	[OldValue] [nvarchar](max) NULL,
	[NewValue] [nvarchar](max) NULL,
	[ReasonText] [nvarchar](500) NULL,
	[ActionByUserID] [int] NULL,
	[ActionAt] [datetime2](7) NOT NULL,
PRIMARY KEY CLUSTERED 
(
	[LabResultAuditLogID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
) ON [PRIMARY] TEXTIMAGE_ON [PRIMARY]

GO
ALTER TABLE [lab].[LabResultAuditLog] ADD  CONSTRAINT [DF_LabResultAuditLog_ActionAt]  DEFAULT (sysdatetime()) FOR [ActionAt]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE TABLE [lab].[LabResultComponents](
	[LabResultComponentID] [bigint] IDENTITY(1,1) NOT NULL,
	[LabResultID] [bigint] NOT NULL,
	[LabOrderTestID] [bigint] NULL,
	[LabTestComponentID] [int] NOT NULL,
	[NumericValue] [decimal](18, 4) NULL,
	[TextValue] [nvarchar](1000) NULL,
	[IsCritical] [bit] NOT NULL,
	[IsAbnormal] [bit] NOT NULL,
	[Notes] [nvarchar](1000) NULL,
	[EnteredAt] [datetime2](0) NOT NULL,
	[EnteredByUserID] [int] NULL,
 CONSTRAINT [PK_LabResultComponents] PRIMARY KEY CLUSTERED 
(
	[LabResultComponentID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
) ON [PRIMARY]

GO
ALTER TABLE [lab].[LabResultComponents] ADD  CONSTRAINT [DF_LabResultComponents_IsCritical]  DEFAULT ((0)) FOR [IsCritical]
GO
ALTER TABLE [lab].[LabResultComponents] ADD  CONSTRAINT [DF_LabResultComponents_IsAbnormal]  DEFAULT ((0)) FOR [IsAbnormal]
GO
ALTER TABLE [lab].[LabResultComponents] ADD  CONSTRAINT [DF_LabResultComponents_EnteredAt]  DEFAULT (sysdatetime()) FOR [EnteredAt]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE TABLE [lab].[LabResults](
	[LabResultID] [bigint] IDENTITY(1,1) NOT NULL,
	[LabOrderID] [bigint] NULL,
	[PatientID] [int] NOT NULL,
	[LabTestID] [int] NOT NULL,
	[ResultDate] [date] NOT NULL,
	[NumericValue] [decimal](18, 4) NULL,
	[TextValue] [nvarchar](500) NULL,
	[ResultUnitID] [int] NULL,
	[IsCritical] [bit] NOT NULL,
	[IsAbnormal] [bit] NOT NULL,
	[InterpretationText] [nvarchar](1000) NULL,
	[RecommendationText] [nvarchar](1000) NULL,
	[EnteredByUserID] [int] NULL,
	[EnteredAt] [datetime2](0) NOT NULL,
	[VerifiedByStaffID] [int] NULL,
	[VerifiedAt] [datetime2](0) NULL,
	[DialysisSessionID] [bigint] NULL,
	[LabSampleID] [bigint] NULL,
	[LabOrderTestID] [bigint] NULL,
	[ResultStatus] [nvarchar](50) NOT NULL,
 CONSTRAINT [PK_LabResults] PRIMARY KEY CLUSTERED 
(
	[LabResultID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
) ON [PRIMARY]

GO
SET ANSI_PADDING ON

GO
CREATE NONCLUSTERED INDEX [IX_LabResults_Critical] ON [lab].[LabResults]
(
	[IsCritical] ASC,
	[ResultDate] ASC
)
INCLUDE ( 	[PatientID],
	[LabOrderID],
	[LabTestID],
	[TextValue],
	[ResultStatus]) WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
GO
CREATE NONCLUSTERED INDEX [IX_LabResults_Patient_Test_Date] ON [lab].[LabResults]
(
	[PatientID] ASC,
	[LabTestID] ASC,
	[ResultDate] DESC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
GO
SET ANSI_PADDING ON

GO
CREATE NONCLUSTERED INDEX [IX_LabResults_PatientCritical] ON [lab].[LabResults]
(
	[PatientID] ASC,
	[IsCritical] ASC,
	[ResultDate] ASC
)
INCLUDE ( 	[LabOrderID],
	[LabTestID],
	[TextValue],
	[NumericValue],
	[ResultStatus]) WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
GO
CREATE NONCLUSTERED INDEX [IX_LabResults_Session_Test] ON [lab].[LabResults]
(
	[DialysisSessionID] ASC,
	[LabTestID] ASC,
	[ResultDate] DESC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
GO
ALTER TABLE [lab].[LabResults] ADD  CONSTRAINT [DF_LabResults_IsCritical]  DEFAULT ((0)) FOR [IsCritical]
GO
ALTER TABLE [lab].[LabResults] ADD  CONSTRAINT [DF_LabResults_IsAbnormal]  DEFAULT ((0)) FOR [IsAbnormal]
GO
ALTER TABLE [lab].[LabResults] ADD  CONSTRAINT [DF_LabResults_EnteredAt]  DEFAULT (sysdatetime()) FOR [EnteredAt]
GO
ALTER TABLE [lab].[LabResults] ADD  CONSTRAINT [DF_LabResults_ResultStatus]  DEFAULT (N'DRAFT') FOR [ResultStatus]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE TABLE [lab].[LabSamples](
	[LabSampleID] [bigint] IDENTITY(1,1) NOT NULL,
	[LabOrderID] [bigint] NOT NULL,
	[DialysisSessionID] [bigint] NULL,
	[PatientID] [int] NOT NULL,
	[SampleNo] [nvarchar](50) NOT NULL,
	[SampleBarcode] [nvarchar](100) NULL,
	[SampleTypeID] [tinyint] NOT NULL,
	[SampleStatusID] [tinyint] NOT NULL,
	[CollectedAt] [datetime2](0) NULL,
	[CollectedByUserID] [int] NULL,
	[SentToLabAt] [datetime2](0) NULL,
	[SentByUserID] [int] NULL,
	[ReceivedAt] [datetime2](0) NULL,
	[ReceivedByUserID] [int] NULL,
	[RejectedAt] [datetime2](0) NULL,
	[RejectedByUserID] [int] NULL,
	[RejectionReason] [nvarchar](500) NULL,
	[Notes] [nvarchar](1000) NULL,
	[CreatedAt] [datetime2](0) NOT NULL,
	[CreatedByUserID] [int] NULL,
 CONSTRAINT [PK_LabSamples] PRIMARY KEY CLUSTERED 
(
	[LabSampleID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY],
 CONSTRAINT [UQ_LabSamples_SampleNo] UNIQUE NONCLUSTERED 
(
	[SampleNo] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
) ON [PRIMARY]

GO
CREATE NONCLUSTERED INDEX [IX_LabSamples_Order_Status] ON [lab].[LabSamples]
(
	[LabOrderID] ASC,
	[SampleStatusID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
GO
CREATE NONCLUSTERED INDEX [IX_LabSamples_Patient_Status] ON [lab].[LabSamples]
(
	[PatientID] ASC,
	[SampleStatusID] ASC,
	[CreatedAt] DESC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
GO
ALTER TABLE [lab].[LabSamples] ADD  CONSTRAINT [DF_LabSamples_Status]  DEFAULT ((1)) FOR [SampleStatusID]
GO
ALTER TABLE [lab].[LabSamples] ADD  CONSTRAINT [DF_LabSamples_CreatedAt]  DEFAULT (sysdatetime()) FOR [CreatedAt]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE TABLE [ops].[BackupJobs](
	[BackupJobID] [int] IDENTITY(1,1) NOT NULL,
	[JobName] [nvarchar](150) NOT NULL,
	[BackupType] [nvarchar](50) NOT NULL,
	[ScheduleText] [nvarchar](200) NULL,
	[TargetPath] [nvarchar](500) NOT NULL,
	[IsActive] [bit] NOT NULL,
	[CreatedAt] [datetime2](0) NOT NULL,
 CONSTRAINT [PK_BackupJobs] PRIMARY KEY CLUSTERED 
(
	[BackupJobID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
) ON [PRIMARY]

GO
ALTER TABLE [ops].[BackupJobs] ADD  CONSTRAINT [DF_BackupJobs_IsActive]  DEFAULT ((1)) FOR [IsActive]
GO
ALTER TABLE [ops].[BackupJobs] ADD  CONSTRAINT [DF_BackupJobs_CreatedAt]  DEFAULT (sysdatetime()) FOR [CreatedAt]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE TABLE [ops].[BackupRuns](
	[BackupRunID] [bigint] IDENTITY(1,1) NOT NULL,
	[BackupJobID] [int] NOT NULL,
	[StartedAt] [datetime2](0) NOT NULL,
	[FinishedAt] [datetime2](0) NULL,
	[RunStatus] [nvarchar](50) NOT NULL,
	[BackupFilePath] [nvarchar](500) NULL,
	[FileSizeBytes] [bigint] NULL,
	[ErrorMessage] [nvarchar](2000) NULL,
	[TriggeredByUserID] [int] NULL,
 CONSTRAINT [PK_BackupRuns] PRIMARY KEY CLUSTERED 
(
	[BackupRunID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
) ON [PRIMARY]

GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE TABLE [ops].[DisasterRecoveryPlans](
	[DisasterRecoveryPlanID] [int] IDENTITY(1,1) NOT NULL,
	[PlanNameAr] [nvarchar](200) NOT NULL,
	[BackupFrequencyText] [nvarchar](200) NOT NULL,
	[RestoreTestFrequencyText] [nvarchar](200) NULL,
	[RecoveryPointObjectiveMinutes] [int] NULL,
	[RecoveryTimeObjectiveMinutes] [int] NULL,
	[IsActive] [bit] NOT NULL,
	[Notes] [nvarchar](1000) NULL,
PRIMARY KEY CLUSTERED 
(
	[DisasterRecoveryPlanID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
) ON [PRIMARY]

GO
ALTER TABLE [ops].[DisasterRecoveryPlans] ADD  CONSTRAINT [DF_DisasterRecoveryPlans_IsActive]  DEFAULT ((1)) FOR [IsActive]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE TABLE [ops].[MachineMaintenance](
	[MachineMaintenanceID] [bigint] IDENTITY(1,1) NOT NULL,
	[MachineID] [int] NOT NULL,
	[MaintenanceDate] [datetime2](0) NOT NULL,
	[MaintenanceType] [nvarchar](100) NOT NULL,
	[Description] [nvarchar](2000) NULL,
	[PerformedBy] [nvarchar](200) NULL,
	[NextMaintenanceDate] [datetime2](0) NULL,
	[CostAmount] [decimal](18, 3) NULL,
	[CreatedByUserID] [int] NULL,
	[CreatedAt] [datetime2](0) NOT NULL,
	[MaintenancePlanID] [int] NULL,
	[ResultCode] [nvarchar](30) NOT NULL,
	[SessionsAtMaintenance] [int] NULL,
	[OperatingMinutesAtMaintenance] [int] NULL,
 CONSTRAINT [PK_MachineMaintenance] PRIMARY KEY CLUSTERED 
(
	[MachineMaintenanceID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
) ON [PRIMARY]

GO
CREATE NONCLUSTERED INDEX [IX_MachineMaintenance_Machine] ON [ops].[MachineMaintenance]
(
	[MachineID] ASC,
	[MaintenanceDate] ASC
)
INCLUDE ( 	[MaintenancePlanID]) WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
GO
ALTER TABLE [ops].[MachineMaintenance] ADD  CONSTRAINT [DF_MachineMaintenance_CreatedAt]  DEFAULT (sysdatetime()) FOR [CreatedAt]
GO
ALTER TABLE [ops].[MachineMaintenance] ADD  CONSTRAINT [DF_MachineMaintenance_Result]  DEFAULT (N'OK') FOR [ResultCode]
GO
ALTER TABLE [ops].[MachineMaintenance]  WITH CHECK ADD  CONSTRAINT [CK_MachineMaintenance_Result] CHECK  (([ResultCode]=N'OUT_OF_SERVICE' OR [ResultCode]=N'NEEDS_FOLLOW_UP' OR [ResultCode]=N'OK'))
GO
ALTER TABLE [ops].[MachineMaintenance] CHECK CONSTRAINT [CK_MachineMaintenance_Result]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE TABLE [ops].[MaintenancePlans](
	[MaintenancePlanID] [int] IDENTITY(1,1) NOT NULL,
	[MachineID] [int] NULL,
	[TaskNameAr] [nvarchar](200) NOT NULL,
	[IntervalType] [nvarchar](20) NOT NULL,
	[IntervalValue] [int] NOT NULL,
	[WarnBefore] [int] NULL,
	[Instructions] [nvarchar](2000) NULL,
	[IsActive] [bit] NOT NULL,
	[CreatedAt] [datetime2](0) NOT NULL,
	[CreatedByUserID] [int] NULL,
 CONSTRAINT [PK_MaintenancePlans] PRIMARY KEY CLUSTERED 
(
	[MaintenancePlanID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
) ON [PRIMARY]

GO
ALTER TABLE [ops].[MaintenancePlans] ADD  CONSTRAINT [DF_MaintenancePlans_Active]  DEFAULT ((1)) FOR [IsActive]
GO
ALTER TABLE [ops].[MaintenancePlans] ADD  CONSTRAINT [DF_MaintenancePlans_Created]  DEFAULT (sysdatetime()) FOR [CreatedAt]
GO
ALTER TABLE [ops].[MaintenancePlans]  WITH CHECK ADD  CONSTRAINT [CK_MaintenancePlans_Type] CHECK  (([IntervalType]=N'HOURS' OR [IntervalType]=N'SESSIONS' OR [IntervalType]=N'DAYS'))
GO
ALTER TABLE [ops].[MaintenancePlans] CHECK CONSTRAINT [CK_MaintenancePlans_Type]
GO
ALTER TABLE [ops].[MaintenancePlans]  WITH CHECK ADD  CONSTRAINT [CK_MaintenancePlans_Value] CHECK  (([IntervalValue]>(0)))
GO
ALTER TABLE [ops].[MaintenancePlans] CHECK CONSTRAINT [CK_MaintenancePlans_Value]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE TABLE [ops].[SlowQueryLogs](
	[SlowQueryLogID] [bigint] IDENTITY(1,1) NOT NULL,
	[ScreenName] [nvarchar](150) NULL,
	[QueryName] [nvarchar](150) NULL,
	[DurationMs] [int] NOT NULL,
	[ParametersText] [nvarchar](1000) NULL,
	[LoggedAt] [datetime2](7) NOT NULL,
PRIMARY KEY CLUSTERED 
(
	[SlowQueryLogID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
) ON [PRIMARY]

GO
ALTER TABLE [ops].[SlowQueryLogs] ADD  CONSTRAINT [DF_SlowQueryLogs_LoggedAt]  DEFAULT (sysdatetime()) FOR [LoggedAt]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE TABLE [ops].[StaffAttendance](
	[StaffAttendanceID] [bigint] IDENTITY(1,1) NOT NULL,
	[StaffID] [int] NOT NULL,
	[AttendanceDate] [date] NOT NULL,
	[ShiftTypeID] [tinyint] NULL,
	[CheckInAt] [datetime2](0) NULL,
	[CheckOutAt] [datetime2](0) NULL,
	[Notes] [nvarchar](1000) NULL,
 CONSTRAINT [PK_StaffAttendance] PRIMARY KEY CLUSTERED 
(
	[StaffAttendanceID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
) ON [PRIMARY]

GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE TABLE [ops].[SystemHealthChecks](
	[SystemHealthCheckID] [bigint] IDENTITY(1,1) NOT NULL,
	[CheckCode] [nvarchar](80) NOT NULL,
	[CheckNameAr] [nvarchar](200) NOT NULL,
	[CheckStatus] [nvarchar](30) NOT NULL,
	[Details] [nvarchar](2000) NULL,
	[CheckedAt] [datetime2](7) NOT NULL,
PRIMARY KEY CLUSTERED 
(
	[SystemHealthCheckID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
) ON [PRIMARY]

GO
ALTER TABLE [ops].[SystemHealthChecks] ADD  CONSTRAINT [DF_SystemHealthChecks_CheckedAt]  DEFAULT (sysdatetime()) FOR [CheckedAt]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE TABLE [pharmacy].[MedicationDispensing](
	[MedicationDispensingID] [bigint] IDENTITY(1,1) NOT NULL,
	[PatientID] [int] NOT NULL,
	[MedicationID] [int] NOT NULL,
	[InventoryBatchID] [bigint] NULL,
	[DispensedAt] [datetime2](0) NOT NULL,
	[DoseText] [nvarchar](100) NULL,
	[Quantity] [decimal](18, 3) NOT NULL,
	[RouteID] [tinyint] NULL,
	[DispensedByUserID] [int] NULL,
	[Notes] [nvarchar](1000) NULL,
 CONSTRAINT [PK_MedicationDispensing] PRIMARY KEY CLUSTERED 
(
	[MedicationDispensingID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
) ON [PRIMARY]

GO
ALTER TABLE [pharmacy].[MedicationDispensing] ADD  CONSTRAINT [DF_MedicationDispensing_DispensedAt]  DEFAULT (sysdatetime()) FOR [DispensedAt]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE TABLE [pharmacy].[Medications](
	[MedicationID] [int] IDENTITY(1,1) NOT NULL,
	[MedicationCode] [nvarchar](50) NULL,
	[MedicationNameAr] [nvarchar](200) NOT NULL,
	[MedicationNameEn] [nvarchar](200) NULL,
	[GenericName] [nvarchar](200) NULL,
	[DefaultUnitID] [int] NULL,
	[IsHighAlert] [bit] NOT NULL,
	[IsDialysisMedication] [bit] NOT NULL,
	[IsActive] [bit] NOT NULL,
 CONSTRAINT [PK_Medications] PRIMARY KEY CLUSTERED 
(
	[MedicationID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
) ON [PRIMARY]

GO
SET ANSI_PADDING ON

GO
CREATE UNIQUE NONCLUSTERED INDEX [UX_Medications_Code_NotNull] ON [pharmacy].[Medications]
(
	[MedicationCode] ASC
)
WHERE ([MedicationCode] IS NOT NULL)
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, IGNORE_DUP_KEY = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
GO
ALTER TABLE [pharmacy].[Medications] ADD  CONSTRAINT [DF_Medications_IsHighAlert]  DEFAULT ((0)) FOR [IsHighAlert]
GO
ALTER TABLE [pharmacy].[Medications] ADD  CONSTRAINT [DF_Medications_IsDialysisMedication]  DEFAULT ((0)) FOR [IsDialysisMedication]
GO
ALTER TABLE [pharmacy].[Medications] ADD  CONSTRAINT [DF_Medications_IsActive]  DEFAULT ((1)) FOR [IsActive]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE TABLE [pharmacy].[MonthlyMedicationBagEvents](
	[MedicationBagEventID] [bigint] IDENTITY(1,1) NOT NULL,
	[MedicationBagID] [bigint] NOT NULL,
	[EventType] [nvarchar](100) NOT NULL,
	[EventNotes] [nvarchar](1000) NULL,
	[EventByUserID] [int] NULL,
	[EventAt] [datetime2](0) NOT NULL,
 CONSTRAINT [PK_MonthlyMedicationBagEvents] PRIMARY KEY CLUSTERED 
(
	[MedicationBagEventID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
) ON [PRIMARY]

GO
ALTER TABLE [pharmacy].[MonthlyMedicationBagEvents] ADD  CONSTRAINT [DF_MonthlyMedicationBagEvents_EventAt]  DEFAULT (sysdatetime()) FOR [EventAt]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE TABLE [pharmacy].[MonthlyMedicationBagItems](
	[MedicationBagItemID] [bigint] IDENTITY(1,1) NOT NULL,
	[MedicationBagID] [bigint] NOT NULL,
	[MedicationID] [int] NULL,
	[InventoryItemID] [int] NULL,
	[InventoryBatchID] [bigint] NULL,
	[InventoryLocationID] [int] NULL,
	[RouteID] [tinyint] NULL,
	[DoseText] [nvarchar](100) NULL,
	[FrequencyText] [nvarchar](100) NULL,
	[DaysSupply] [int] NULL,
	[Quantity] [decimal](18, 3) NOT NULL,
	[UnitID] [int] NULL,
	[Instructions] [nvarchar](1000) NULL,
	[StockMovementID] [bigint] NULL,
	[IsPrepared] [bit] NOT NULL,
	[PreparedAt] [datetime2](0) NULL,
	[Notes] [nvarchar](1000) NULL,
	[UnitCost] [decimal](18, 4) NULL,
	[LineTotal]  AS ([Quantity]*isnull([UnitCost],(0))),
	[BatchNoSnapshot] [nvarchar](100) NULL,
	[LotNoSnapshot] [nvarchar](100) NULL,
	[ExpiryDateSnapshot] [date] NULL,
 CONSTRAINT [PK_MonthlyMedicationBagItems] PRIMARY KEY CLUSTERED 
(
	[MedicationBagItemID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
) ON [PRIMARY]

GO
ALTER TABLE [pharmacy].[MonthlyMedicationBagItems] ADD  CONSTRAINT [DF_MonthlyMedicationBagItems_IsPrepared]  DEFAULT ((0)) FOR [IsPrepared]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE TABLE [pharmacy].[MonthlyMedicationBags](
	[MedicationBagID] [bigint] IDENTITY(1,1) NOT NULL,
	[BagNo] [nvarchar](50) NOT NULL,
	[PatientID] [int] NOT NULL,
	[BagYear] [smallint] NOT NULL,
	[BagMonth] [tinyint] NOT NULL,
	[MedicationBagStatusID] [tinyint] NOT NULL,
	[PrescribedByStaffID] [int] NULL,
	[ApprovedByStaffID] [int] NULL,
	[ApprovedAt] [datetime2](0) NULL,
	[PreparedByUserID] [int] NULL,
	[PreparedAt] [datetime2](0) NULL,
	[DispensedByUserID] [int] NULL,
	[DispensedAt] [datetime2](0) NULL,
	[ExpectedPickupDate] [date] NULL,
	[ReceivedByName] [nvarchar](200) NULL,
	[ReceiverRelationship] [nvarchar](100) NULL,
	[ReceiverMobileNo] [nvarchar](30) NULL,
	[Notes] [nvarchar](1000) NULL,
	[CreatedByUserID] [int] NULL,
	[CreatedAt] [datetime2](0) NOT NULL,
	[CancelledAt] [datetime2](0) NULL,
	[CancelReason] [nvarchar](500) NULL,
	[BagTotalCost] [decimal](18, 4) NULL,
	[IssueVoucherID] [bigint] NULL,
	[CurrentDispenseDate] [date] NULL,
	[NextPickupDate] [date] NULL,
	[PickupPrintCount] [int] NOT NULL,
	[PickupPrintedAt] [datetime2](0) NULL,
 CONSTRAINT [PK_MonthlyMedicationBags] PRIMARY KEY CLUSTERED 
(
	[MedicationBagID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY],
 CONSTRAINT [UQ_MonthlyMedicationBags_BagNo] UNIQUE NONCLUSTERED 
(
	[BagNo] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY],
 CONSTRAINT [UQ_MonthlyMedicationBags_Patient_Period] UNIQUE NONCLUSTERED 
(
	[PatientID] ASC,
	[BagYear] ASC,
	[BagMonth] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
) ON [PRIMARY]

GO
CREATE NONCLUSTERED INDEX [IX_MonthlyMedicationBags_Patient] ON [pharmacy].[MonthlyMedicationBags]
(
	[PatientID] ASC,
	[BagYear] DESC,
	[BagMonth] DESC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
GO
CREATE NONCLUSTERED INDEX [IX_MonthlyMedicationBags_Period] ON [pharmacy].[MonthlyMedicationBags]
(
	[BagYear] ASC,
	[BagMonth] ASC,
	[MedicationBagStatusID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
GO
ALTER TABLE [pharmacy].[MonthlyMedicationBags] ADD  CONSTRAINT [DF_MonthlyMedicationBags_Status]  DEFAULT ((1)) FOR [MedicationBagStatusID]
GO
ALTER TABLE [pharmacy].[MonthlyMedicationBags] ADD  CONSTRAINT [DF_MonthlyMedicationBags_CreatedAt]  DEFAULT (sysdatetime()) FOR [CreatedAt]
GO
ALTER TABLE [pharmacy].[MonthlyMedicationBags] ADD  CONSTRAINT [DF_MedicationBags_PrintCount]  DEFAULT ((0)) FOR [PickupPrintCount]
GO
ALTER TABLE [pharmacy].[MonthlyMedicationBags]  WITH CHECK ADD  CONSTRAINT [CK_MonthlyMedicationBags_Month] CHECK  (([BagMonth]>=(1) AND [BagMonth]<=(12)))
GO
ALTER TABLE [pharmacy].[MonthlyMedicationBags] CHECK CONSTRAINT [CK_MonthlyMedicationBags_Month]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE TABLE [pharmacy].[MonthlyMedicationPrescriptionItems](
	[MonthlyMedicationPrescriptionItemID] [bigint] IDENTITY(1,1) NOT NULL,
	[MonthlyMedicationPrescriptionID] [bigint] NOT NULL,
	[MedicationID] [int] NULL,
	[InventoryItemID] [int] NULL,
	[DoseText] [nvarchar](100) NULL,
	[FrequencyText] [nvarchar](100) NULL,
	[DaysSupply] [int] NOT NULL,
	[Quantity] [decimal](18, 3) NOT NULL,
	[UnitID] [int] NULL,
	[Instructions] [nvarchar](500) NULL,
	[IsActive] [bit] NOT NULL,
PRIMARY KEY CLUSTERED 
(
	[MonthlyMedicationPrescriptionItemID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
) ON [PRIMARY]

GO
ALTER TABLE [pharmacy].[MonthlyMedicationPrescriptionItems] ADD  CONSTRAINT [DF_MonthlyMedicationPrescriptionItems_DaysSupply]  DEFAULT ((30)) FOR [DaysSupply]
GO
ALTER TABLE [pharmacy].[MonthlyMedicationPrescriptionItems] ADD  CONSTRAINT [DF_MonthlyMedicationPrescriptionItems_IsActive]  DEFAULT ((1)) FOR [IsActive]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE TABLE [pharmacy].[MonthlyMedicationPrescriptions](
	[MonthlyMedicationPrescriptionID] [bigint] IDENTITY(1,1) NOT NULL,
	[PrescriptionNo] [nvarchar](50) NOT NULL,
	[PatientID] [int] NOT NULL,
	[PrescriptionYear] [smallint] NOT NULL,
	[PrescriptionMonth] [tinyint] NOT NULL,
	[PrescribedByDoctorID] [int] NULL,
	[PrescriptionDate] [date] NOT NULL,
	[PrescriptionStatus] [nvarchar](30) NOT NULL,
	[ApprovedByDoctorID] [int] NULL,
	[ApprovedAt] [datetime2](7) NULL,
	[ConvertedToBagID] [bigint] NULL,
	[Notes] [nvarchar](1000) NULL,
	[CreatedByUserID] [int] NULL,
	[CreatedAt] [datetime2](7) NOT NULL,
PRIMARY KEY CLUSTERED 
(
	[MonthlyMedicationPrescriptionID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY],
UNIQUE NONCLUSTERED 
(
	[PrescriptionNo] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY],
 CONSTRAINT [UQ_MonthlyMedicationPrescriptions] UNIQUE NONCLUSTERED 
(
	[PatientID] ASC,
	[PrescriptionYear] ASC,
	[PrescriptionMonth] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
) ON [PRIMARY]

GO
ALTER TABLE [pharmacy].[MonthlyMedicationPrescriptions] ADD  CONSTRAINT [DF_MonthlyMedicationPrescriptions_Date]  DEFAULT (CONVERT([date],getdate())) FOR [PrescriptionDate]
GO
ALTER TABLE [pharmacy].[MonthlyMedicationPrescriptions] ADD  CONSTRAINT [DF_MonthlyMedicationPrescriptions_Status]  DEFAULT (N'DRAFT') FOR [PrescriptionStatus]
GO
ALTER TABLE [pharmacy].[MonthlyMedicationPrescriptions] ADD  CONSTRAINT [DF_MonthlyMedicationPrescriptions_CreatedAt]  DEFAULT (sysdatetime()) FOR [CreatedAt]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE TABLE [pharmacy].[PrescriptionItems](
	[PrescriptionItemID] [bigint] IDENTITY(1,1) NOT NULL,
	[PrescriptionID] [bigint] NOT NULL,
	[InventoryItemID] [int] NOT NULL,
	[Quantity] [decimal](18, 3) NOT NULL,
	[DoseText] [nvarchar](300) NULL,
	[Notes] [nvarchar](500) NULL,
	[DispensedQty] [decimal](18, 3) NULL,
 CONSTRAINT [PK_PrescriptionItems] PRIMARY KEY CLUSTERED 
(
	[PrescriptionItemID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
) ON [PRIMARY]

GO
CREATE NONCLUSTERED INDEX [IX_PrescriptionItems_Rx] ON [pharmacy].[PrescriptionItems]
(
	[PrescriptionID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
GO
ALTER TABLE [pharmacy].[PrescriptionItems]  WITH CHECK ADD  CONSTRAINT [CK_PrescriptionItems_Qty] CHECK  (([Quantity]>(0)))
GO
ALTER TABLE [pharmacy].[PrescriptionItems] CHECK CONSTRAINT [CK_PrescriptionItems_Qty]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE TABLE [pharmacy].[Prescriptions](
	[PrescriptionID] [bigint] IDENTITY(1,1) NOT NULL,
	[PrescriptionNo] [nvarchar](50) NOT NULL,
	[PatientID] [int] NOT NULL,
	[DoctorStaffID] [int] NOT NULL,
	[PrescriptionDate] [datetime2](0) NOT NULL,
	[PrescriptionStatus] [nvarchar](20) NOT NULL,
	[Notes] [nvarchar](1000) NULL,
	[CreatedByUserID] [int] NULL,
	[IssueVoucherID] [bigint] NULL,
	[DispensedAt] [datetime2](0) NULL,
	[DispensedByUserID] [int] NULL,
	[CancelledAt] [datetime2](0) NULL,
	[CancelledByUserID] [int] NULL,
	[CancelReason] [nvarchar](500) NULL,
 CONSTRAINT [PK_Prescriptions] PRIMARY KEY CLUSTERED 
(
	[PrescriptionID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY],
 CONSTRAINT [UQ_Prescriptions_No] UNIQUE NONCLUSTERED 
(
	[PrescriptionNo] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
) ON [PRIMARY]

GO
CREATE NONCLUSTERED INDEX [IX_Prescriptions_Patient] ON [pharmacy].[Prescriptions]
(
	[PatientID] ASC,
	[PrescriptionDate] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
GO
SET ANSI_PADDING ON

GO
CREATE NONCLUSTERED INDEX [IX_Prescriptions_Status] ON [pharmacy].[Prescriptions]
(
	[PrescriptionStatus] ASC,
	[PrescriptionDate] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
GO
ALTER TABLE [pharmacy].[Prescriptions] ADD  CONSTRAINT [DF_Prescriptions_Date]  DEFAULT (sysdatetime()) FOR [PrescriptionDate]
GO
ALTER TABLE [pharmacy].[Prescriptions] ADD  CONSTRAINT [DF_Prescriptions_Status]  DEFAULT (N'PENDING') FOR [PrescriptionStatus]
GO
ALTER TABLE [pharmacy].[Prescriptions]  WITH CHECK ADD  CONSTRAINT [CK_Prescriptions_Status] CHECK  (([PrescriptionStatus]=N'CANCELLED' OR [PrescriptionStatus]=N'PARTIAL' OR [PrescriptionStatus]=N'DISPENSED' OR [PrescriptionStatus]=N'PENDING'))
GO
ALTER TABLE [pharmacy].[Prescriptions] CHECK CONSTRAINT [CK_Prescriptions_Status]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE TABLE [radiology].[RadiologyOrderExams](
	[RadiologyOrderExamID] [bigint] IDENTITY(1,1) NOT NULL,
	[RadiologyOrderID] [bigint] NOT NULL,
	[RadiologyExamTypeID] [int] NOT NULL,
	[ExamStatus] [nvarchar](50) NOT NULL,
	[Notes] [nvarchar](1000) NULL,
 CONSTRAINT [PK_RadiologyOrderExams] PRIMARY KEY CLUSTERED 
(
	[RadiologyOrderExamID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY],
 CONSTRAINT [UQ_RadiologyOrderExams_Order_Exam] UNIQUE NONCLUSTERED 
(
	[RadiologyOrderID] ASC,
	[RadiologyExamTypeID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
) ON [PRIMARY]

GO
ALTER TABLE [radiology].[RadiologyOrderExams] ADD  CONSTRAINT [DF_RadiologyOrderExams_Status]  DEFAULT (N'ORDERED') FOR [ExamStatus]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE TABLE [radiology].[RadiologyOrders](
	[RadiologyOrderID] [bigint] IDENTITY(1,1) NOT NULL,
	[SessionOrderID] [bigint] NULL,
	[RadiologyOrderNo] [nvarchar](50) NOT NULL,
	[PatientID] [int] NOT NULL,
	[DialysisSessionID] [bigint] NULL,
	[PatientMedicalRecordNoSnapshot] [nvarchar](50) NULL,
	[PatientNameSnapshot] [nvarchar](250) NULL,
	[OrderedByStaffID] [int] NULL,
	[RequestedByUserID] [int] NULL,
	[OrderedAt] [datetime2](0) NOT NULL,
	[PriorityCode] [nvarchar](30) NOT NULL,
	[OrderStatus] [nvarchar](50) NOT NULL,
	[ClinicalNotes] [nvarchar](1000) NULL,
	[PerformedAt] [datetime2](0) NULL,
	[ResultedAt] [datetime2](0) NULL,
	[CancelledAt] [datetime2](0) NULL,
	[CancelReason] [nvarchar](500) NULL,
 CONSTRAINT [PK_RadiologyOrders] PRIMARY KEY CLUSTERED 
(
	[RadiologyOrderID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY],
 CONSTRAINT [UQ_RadiologyOrders_No] UNIQUE NONCLUSTERED 
(
	[RadiologyOrderNo] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
) ON [PRIMARY]

GO
CREATE NONCLUSTERED INDEX [IX_RadiologyOrders_Patient_Date] ON [radiology].[RadiologyOrders]
(
	[PatientID] ASC,
	[OrderedAt] DESC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
GO
CREATE NONCLUSTERED INDEX [IX_RadiologyOrders_Session] ON [radiology].[RadiologyOrders]
(
	[DialysisSessionID] ASC,
	[OrderedAt] DESC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
GO
ALTER TABLE [radiology].[RadiologyOrders] ADD  CONSTRAINT [DF_RadiologyOrders_OrderedAt]  DEFAULT (sysdatetime()) FOR [OrderedAt]
GO
ALTER TABLE [radiology].[RadiologyOrders] ADD  CONSTRAINT [DF_RadiologyOrders_Priority]  DEFAULT (N'ROUTINE') FOR [PriorityCode]
GO
ALTER TABLE [radiology].[RadiologyOrders] ADD  CONSTRAINT [DF_RadiologyOrders_Status]  DEFAULT (N'ORDERED') FOR [OrderStatus]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE TABLE [radiology].[RadiologyResults](
	[RadiologyResultID] [bigint] IDENTITY(1,1) NOT NULL,
	[RadiologyOrderID] [bigint] NOT NULL,
	[RadiologyOrderExamID] [bigint] NULL,
	[PatientID] [int] NOT NULL,
	[DialysisSessionID] [bigint] NULL,
	[ResultDate] [date] NOT NULL,
	[ReportText] [nvarchar](max) NULL,
	[ImpressionText] [nvarchar](2000) NULL,
	[RecommendationText] [nvarchar](2000) NULL,
	[AttachmentPath] [nvarchar](500) NULL,
	[ResultStatus] [nvarchar](50) NOT NULL,
	[EnteredByUserID] [int] NULL,
	[EnteredAt] [datetime2](0) NOT NULL,
	[VerifiedByStaffID] [int] NULL,
	[VerifiedAt] [datetime2](0) NULL,
 CONSTRAINT [PK_RadiologyResults] PRIMARY KEY CLUSTERED 
(
	[RadiologyResultID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
) ON [PRIMARY] TEXTIMAGE_ON [PRIMARY]

GO
ALTER TABLE [radiology].[RadiologyResults] ADD  CONSTRAINT [DF_RadiologyResults_Status]  DEFAULT (N'DRAFT') FOR [ResultStatus]
GO
ALTER TABLE [radiology].[RadiologyResults] ADD  CONSTRAINT [DF_RadiologyResults_EnteredAt]  DEFAULT (sysdatetime()) FOR [EnteredAt]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE TABLE [ref].[AlertSeverities](
	[AlertSeverityID] [tinyint] NOT NULL,
	[SeverityCode] [nvarchar](30) NOT NULL,
	[SeverityNameAr] [nvarchar](100) NOT NULL,
	[SeverityNameEn] [nvarchar](100) NULL,
	[ColorHex] [nvarchar](10) NOT NULL,
	[SortOrder] [int] NOT NULL,
 CONSTRAINT [PK_AlertSeverities] PRIMARY KEY CLUSTERED 
(
	[AlertSeverityID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY],
 CONSTRAINT [UQ_AlertSeverities_Code] UNIQUE NONCLUSTERED 
(
	[SeverityCode] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
) ON [PRIMARY]

GO
ALTER TABLE [ref].[AlertSeverities] ADD  CONSTRAINT [DF_AlertSeverities_Sort]  DEFAULT ((0)) FOR [SortOrder]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE TABLE [ref].[BloodGroups](
	[BloodGroupID] [tinyint] IDENTITY(1,1) NOT NULL,
	[BloodGroupCode] [nvarchar](10) NOT NULL,
	[IsActive] [bit] NOT NULL,
 CONSTRAINT [PK_BloodGroups] PRIMARY KEY CLUSTERED 
(
	[BloodGroupID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY],
 CONSTRAINT [UQ_BloodGroups_Code] UNIQUE NONCLUSTERED 
(
	[BloodGroupCode] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
) ON [PRIMARY]

GO
ALTER TABLE [ref].[BloodGroups] ADD  CONSTRAINT [DF_BloodGroups_IsActive]  DEFAULT ((1)) FOR [IsActive]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE TABLE [ref].[Cities](
	[CityID] [int] IDENTITY(1,1) NOT NULL,
	[CityCode] [nvarchar](30) NOT NULL,
	[CityNameAr] [nvarchar](150) NOT NULL,
	[CityNameEn] [nvarchar](150) NULL,
	[IsActive] [bit] NOT NULL,
 CONSTRAINT [PK_Cities] PRIMARY KEY CLUSTERED 
(
	[CityID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY],
 CONSTRAINT [UQ_Cities_Code] UNIQUE NONCLUSTERED 
(
	[CityCode] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
) ON [PRIMARY]

GO
ALTER TABLE [ref].[Cities] ADD  CONSTRAINT [DF_Cities_IsActive]  DEFAULT ((1)) FOR [IsActive]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE TABLE [ref].[ContractTypes](
	[ContractTypeID] [tinyint] NOT NULL,
	[ContractCode] [nvarchar](50) NOT NULL,
	[ContractNameAr] [nvarchar](100) NOT NULL,
	[ContractNameEn] [nvarchar](100) NULL,
	[IsActive] [bit] NOT NULL,
 CONSTRAINT [PK_ContractTypes] PRIMARY KEY CLUSTERED 
(
	[ContractTypeID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY],
 CONSTRAINT [UQ_ContractTypes_Code] UNIQUE NONCLUSTERED 
(
	[ContractCode] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
) ON [PRIMARY]

GO
ALTER TABLE [ref].[ContractTypes] ADD  CONSTRAINT [DF_ContractTypes_IsActive]  DEFAULT ((1)) FOR [IsActive]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE TABLE [ref].[DeviceStatuses](
	[DeviceStatusID] [tinyint] NOT NULL,
	[StatusCode] [nvarchar](30) NOT NULL,
	[StatusNameAr] [nvarchar](100) NOT NULL,
	[StatusNameEn] [nvarchar](100) NULL,
	[IsAvailableForDialysis] [bit] NOT NULL,
 CONSTRAINT [PK_DeviceStatuses] PRIMARY KEY CLUSTERED 
(
	[DeviceStatusID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY],
 CONSTRAINT [UQ_DeviceStatuses_Code] UNIQUE NONCLUSTERED 
(
	[StatusCode] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
) ON [PRIMARY]

GO
ALTER TABLE [ref].[DeviceStatuses] ADD  CONSTRAINT [DF_DeviceStatuses_Available]  DEFAULT ((0)) FOR [IsAvailableForDialysis]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE TABLE [ref].[DialysisAccessTypes](
	[AccessTypeID] [tinyint] IDENTITY(1,1) NOT NULL,
	[AccessCode] [nvarchar](30) NOT NULL,
	[AccessNameAr] [nvarchar](100) NOT NULL,
	[AccessNameEn] [nvarchar](100) NULL,
	[IsActive] [bit] NOT NULL,
 CONSTRAINT [PK_DialysisAccessTypes] PRIMARY KEY CLUSTERED 
(
	[AccessTypeID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY],
 CONSTRAINT [UQ_DialysisAccessTypes_Code] UNIQUE NONCLUSTERED 
(
	[AccessCode] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
) ON [PRIMARY]

GO
ALTER TABLE [ref].[DialysisAccessTypes] ADD  CONSTRAINT [DF_DialysisAccessTypes_IsActive]  DEFAULT ((1)) FOR [IsActive]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE TABLE [ref].[DialysisSessionStatuses](
	[SessionStatusID] [tinyint] NOT NULL,
	[StatusCode] [nvarchar](30) NOT NULL,
	[StatusNameAr] [nvarchar](100) NOT NULL,
	[StatusNameEn] [nvarchar](100) NULL,
	[IsClosed] [bit] NOT NULL,
	[IsActive] [bit] NOT NULL,
 CONSTRAINT [PK_DialysisSessionStatuses] PRIMARY KEY CLUSTERED 
(
	[SessionStatusID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY],
 CONSTRAINT [UQ_DialysisSessionStatuses_Code] UNIQUE NONCLUSTERED 
(
	[StatusCode] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
) ON [PRIMARY]

GO
ALTER TABLE [ref].[DialysisSessionStatuses] ADD  CONSTRAINT [DF_DialysisSessionStatuses_IsClosed]  DEFAULT ((0)) FOR [IsClosed]
GO
ALTER TABLE [ref].[DialysisSessionStatuses] ADD  CONSTRAINT [DF_DialysisSessionStatuses_IsActive]  DEFAULT ((1)) FOR [IsActive]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE TABLE [ref].[Diseases](
	[DiseaseID] [int] IDENTITY(1,1) NOT NULL,
	[DiseaseCode] [nvarchar](50) NOT NULL,
	[DiseaseNameAr] [nvarchar](200) NOT NULL,
	[DiseaseNameEn] [nvarchar](200) NULL,
	[DiseaseCategory] [nvarchar](80) NULL,
	[IsChronic] [bit] NOT NULL,
	[IsActive] [bit] NOT NULL,
 CONSTRAINT [PK_Diseases] PRIMARY KEY CLUSTERED 
(
	[DiseaseID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY],
 CONSTRAINT [UQ_Diseases_Code] UNIQUE NONCLUSTERED 
(
	[DiseaseCode] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
) ON [PRIMARY]

GO
ALTER TABLE [ref].[Diseases] ADD  CONSTRAINT [DF_Diseases_IsChronic]  DEFAULT ((0)) FOR [IsChronic]
GO
ALTER TABLE [ref].[Diseases] ADD  CONSTRAINT [DF_Diseases_IsActive]  DEFAULT ((1)) FOR [IsActive]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE TABLE [ref].[DocumentTypes](
	[DocumentTypeID] [int] IDENTITY(1,1) NOT NULL,
	[DocumentTypeCode] [nvarchar](50) NOT NULL,
	[DocumentTypeNameAr] [nvarchar](150) NOT NULL,
	[DocumentTypeNameEn] [nvarchar](150) NULL,
	[IsMedical] [bit] NOT NULL,
	[IsLegal] [bit] NOT NULL,
	[IsActive] [bit] NOT NULL,
 CONSTRAINT [PK_DocumentTypes] PRIMARY KEY CLUSTERED 
(
	[DocumentTypeID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY],
 CONSTRAINT [UQ_DocumentTypes_Code] UNIQUE NONCLUSTERED 
(
	[DocumentTypeCode] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
) ON [PRIMARY]

GO
ALTER TABLE [ref].[DocumentTypes] ADD  CONSTRAINT [DF_DocumentTypes_IsMedical]  DEFAULT ((0)) FOR [IsMedical]
GO
ALTER TABLE [ref].[DocumentTypes] ADD  CONSTRAINT [DF_DocumentTypes_IsLegal]  DEFAULT ((0)) FOR [IsLegal]
GO
ALTER TABLE [ref].[DocumentTypes] ADD  CONSTRAINT [DF_DocumentTypes_IsActive]  DEFAULT ((1)) FOR [IsActive]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE TABLE [ref].[Genders](
	[GenderID] [tinyint] NOT NULL,
	[GenderCode] [nvarchar](20) NOT NULL,
	[GenderNameAr] [nvarchar](50) NOT NULL,
	[GenderNameEn] [nvarchar](50) NULL,
	[IsActive] [bit] NOT NULL,
 CONSTRAINT [PK_Genders] PRIMARY KEY CLUSTERED 
(
	[GenderID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY],
 CONSTRAINT [UQ_Genders_Code] UNIQUE NONCLUSTERED 
(
	[GenderCode] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
) ON [PRIMARY]

GO
ALTER TABLE [ref].[Genders] ADD  CONSTRAINT [DF_Genders_IsActive]  DEFAULT ((1)) FOR [IsActive]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE TABLE [ref].[GeographicRegions](
	[GeographicRegionID] [int] IDENTITY(1,1) NOT NULL,
	[RegionCode] [nvarchar](50) NULL,
	[RegionNameAr] [nvarchar](150) NOT NULL,
	[RegionNameEn] [nvarchar](150) NULL,
	[ParentRegionID] [int] NULL,
	[IsActive] [bit] NOT NULL,
 CONSTRAINT [PK_GeographicRegions] PRIMARY KEY CLUSTERED 
(
	[GeographicRegionID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
) ON [PRIMARY]

GO
SET ANSI_PADDING ON

GO
CREATE UNIQUE NONCLUSTERED INDEX [UX_GeographicRegions_Code_NotNull] ON [ref].[GeographicRegions]
(
	[RegionCode] ASC
)
WHERE ([RegionCode] IS NOT NULL)
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, IGNORE_DUP_KEY = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
GO
ALTER TABLE [ref].[GeographicRegions] ADD  CONSTRAINT [DF_GeographicRegions_IsActive]  DEFAULT ((1)) FOR [IsActive]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE TABLE [ref].[InfectionTypes](
	[InfectionTypeID] [tinyint] NOT NULL,
	[InfectionCode] [nvarchar](30) NOT NULL,
	[InfectionNameAr] [nvarchar](100) NOT NULL,
	[InfectionNameEn] [nvarchar](100) NULL,
	[ColorHex] [nvarchar](10) NOT NULL,
	[RequiresIsolation] [bit] NOT NULL,
	[IsActive] [bit] NOT NULL,
 CONSTRAINT [PK_InfectionTypes] PRIMARY KEY CLUSTERED 
(
	[InfectionTypeID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY],
 CONSTRAINT [UQ_InfectionTypes_Code] UNIQUE NONCLUSTERED 
(
	[InfectionCode] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
) ON [PRIMARY]

GO
ALTER TABLE [ref].[InfectionTypes] ADD  CONSTRAINT [DF_InfectionTypes_Color]  DEFAULT (N'#22C55E') FOR [ColorHex]
GO
ALTER TABLE [ref].[InfectionTypes] ADD  CONSTRAINT [DF_InfectionTypes_RequiresIsolation]  DEFAULT ((0)) FOR [RequiresIsolation]
GO
ALTER TABLE [ref].[InfectionTypes] ADD  CONSTRAINT [DF_InfectionTypes_IsActive]  DEFAULT ((1)) FOR [IsActive]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE TABLE [ref].[InventoryItemCategories](
	[ItemCategoryID] [int] IDENTITY(1,1) NOT NULL,
	[CategoryCode] [nvarchar](50) NOT NULL,
	[CategoryNameAr] [nvarchar](150) NOT NULL,
	[CategoryNameEn] [nvarchar](150) NULL,
	[IsMedication] [bit] NOT NULL,
	[IsDialysisConsumable] [bit] NOT NULL,
	[IsActive] [bit] NOT NULL,
 CONSTRAINT [PK_InventoryItemCategories] PRIMARY KEY CLUSTERED 
(
	[ItemCategoryID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY],
 CONSTRAINT [UQ_InventoryItemCategories_Code] UNIQUE NONCLUSTERED 
(
	[CategoryCode] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
) ON [PRIMARY]

GO
ALTER TABLE [ref].[InventoryItemCategories] ADD  CONSTRAINT [DF_InventoryItemCategories_IsMedication]  DEFAULT ((0)) FOR [IsMedication]
GO
ALTER TABLE [ref].[InventoryItemCategories] ADD  CONSTRAINT [DF_InventoryItemCategories_IsConsumable]  DEFAULT ((0)) FOR [IsDialysisConsumable]
GO
ALTER TABLE [ref].[InventoryItemCategories] ADD  CONSTRAINT [DF_InventoryItemCategories_IsActive]  DEFAULT ((1)) FOR [IsActive]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE TABLE [ref].[LabSampleStatuses](
	[SampleStatusID] [tinyint] NOT NULL,
	[StatusCode] [nvarchar](50) NOT NULL,
	[StatusNameAr] [nvarchar](100) NOT NULL,
	[StatusNameEn] [nvarchar](100) NULL,
	[IsFinal] [bit] NOT NULL,
	[SortOrder] [int] NOT NULL,
 CONSTRAINT [PK_LabSampleStatuses] PRIMARY KEY CLUSTERED 
(
	[SampleStatusID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY],
 CONSTRAINT [UQ_LabSampleStatuses_Code] UNIQUE NONCLUSTERED 
(
	[StatusCode] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
) ON [PRIMARY]

GO
ALTER TABLE [ref].[LabSampleStatuses] ADD  CONSTRAINT [DF_LabSampleStatuses_IsFinal]  DEFAULT ((0)) FOR [IsFinal]
GO
ALTER TABLE [ref].[LabSampleStatuses] ADD  CONSTRAINT [DF_LabSampleStatuses_Sort]  DEFAULT ((0)) FOR [SortOrder]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE TABLE [ref].[LabTestCategories](
	[LabTestCategoryID] [int] IDENTITY(1,1) NOT NULL,
	[CategoryCode] [nvarchar](50) NOT NULL,
	[CategoryNameAr] [nvarchar](150) NOT NULL,
	[CategoryNameEn] [nvarchar](150) NULL,
	[SortOrder] [int] NOT NULL,
	[IsActive] [bit] NOT NULL,
 CONSTRAINT [PK_LabTestCategories] PRIMARY KEY CLUSTERED 
(
	[LabTestCategoryID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY],
 CONSTRAINT [UQ_LabTestCategories_Code] UNIQUE NONCLUSTERED 
(
	[CategoryCode] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
) ON [PRIMARY]

GO
ALTER TABLE [ref].[LabTestCategories] ADD  CONSTRAINT [DF_LabTestCategories_Sort]  DEFAULT ((0)) FOR [SortOrder]
GO
ALTER TABLE [ref].[LabTestCategories] ADD  CONSTRAINT [DF_LabTestCategories_IsActive]  DEFAULT ((1)) FOR [IsActive]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE TABLE [ref].[LabTestComponents](
	[LabTestComponentID] [int] IDENTITY(1,1) NOT NULL,
	[ParentLabTestID] [int] NOT NULL,
	[ComponentCode] [nvarchar](80) NOT NULL,
	[ComponentNameAr] [nvarchar](150) NOT NULL,
	[ComponentNameEn] [nvarchar](150) NULL,
	[DataType] [nvarchar](30) NOT NULL,
	[UnitID] [int] NULL,
	[NormalLow] [decimal](18, 4) NULL,
	[NormalHigh] [decimal](18, 4) NULL,
	[CriticalLow] [decimal](18, 4) NULL,
	[CriticalHigh] [decimal](18, 4) NULL,
	[OptionsText] [nvarchar](1000) NULL,
	[SortOrder] [int] NOT NULL,
	[IsRequired] [bit] NOT NULL,
	[IsActive] [bit] NOT NULL,
 CONSTRAINT [PK_LabTestComponents] PRIMARY KEY CLUSTERED 
(
	[LabTestComponentID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY],
 CONSTRAINT [UQ_LabTestComponents_Code] UNIQUE NONCLUSTERED 
(
	[ParentLabTestID] ASC,
	[ComponentCode] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
) ON [PRIMARY]

GO
ALTER TABLE [ref].[LabTestComponents] ADD  CONSTRAINT [DF_LabTestComponents_DataType]  DEFAULT (N'TEXT') FOR [DataType]
GO
ALTER TABLE [ref].[LabTestComponents] ADD  CONSTRAINT [DF_LabTestComponents_Sort]  DEFAULT ((0)) FOR [SortOrder]
GO
ALTER TABLE [ref].[LabTestComponents] ADD  CONSTRAINT [DF_LabTestComponents_Required]  DEFAULT ((0)) FOR [IsRequired]
GO
ALTER TABLE [ref].[LabTestComponents] ADD  CONSTRAINT [DF_LabTestComponents_Active]  DEFAULT ((1)) FOR [IsActive]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE TABLE [ref].[LabTests](
	[LabTestID] [int] IDENTITY(1,1) NOT NULL,
	[LabTestCategoryID] [int] NOT NULL,
	[TestCode] [nvarchar](50) NOT NULL,
	[TestNameAr] [nvarchar](150) NOT NULL,
	[TestNameEn] [nvarchar](150) NULL,
	[UnitID] [int] NULL,
	[NormalLow] [decimal](18, 4) NULL,
	[NormalHigh] [decimal](18, 4) NULL,
	[CriticalLow] [decimal](18, 4) NULL,
	[CriticalHigh] [decimal](18, 4) NULL,
	[IsNumeric] [bit] NOT NULL,
	[SortOrder] [int] NOT NULL,
	[IsActive] [bit] NOT NULL,
	[IsComposite] [bit] NOT NULL,
	[AllowAttachments] [bit] NOT NULL,
	[UnitCost] [decimal](18, 4) NULL,
	[ResultOptionsText] [nvarchar](1000) NULL,
 CONSTRAINT [PK_LabTests] PRIMARY KEY CLUSTERED 
(
	[LabTestID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY],
 CONSTRAINT [UQ_LabTests_Code] UNIQUE NONCLUSTERED 
(
	[TestCode] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
) ON [PRIMARY]

GO
ALTER TABLE [ref].[LabTests] ADD  CONSTRAINT [DF_LabTests_IsNumeric]  DEFAULT ((1)) FOR [IsNumeric]
GO
ALTER TABLE [ref].[LabTests] ADD  CONSTRAINT [DF_LabTests_Sort]  DEFAULT ((0)) FOR [SortOrder]
GO
ALTER TABLE [ref].[LabTests] ADD  CONSTRAINT [DF_LabTests_IsActive]  DEFAULT ((1)) FOR [IsActive]
GO
ALTER TABLE [ref].[LabTests] ADD  CONSTRAINT [DF_LabTests_IsComposite]  DEFAULT ((0)) FOR [IsComposite]
GO
ALTER TABLE [ref].[LabTests] ADD  CONSTRAINT [DF_LabTests_AllowAttachments]  DEFAULT ((0)) FOR [AllowAttachments]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE TABLE [ref].[MaritalStatuses](
	[MaritalStatusID] [tinyint] NOT NULL,
	[StatusNameAr] [nvarchar](50) NOT NULL,
	[StatusNameEn] [nvarchar](50) NULL,
	[IsActive] [bit] NOT NULL,
 CONSTRAINT [PK_MaritalStatuses] PRIMARY KEY CLUSTERED 
(
	[MaritalStatusID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
) ON [PRIMARY]

GO
ALTER TABLE [ref].[MaritalStatuses] ADD  CONSTRAINT [DF_MaritalStatuses_IsActive]  DEFAULT ((1)) FOR [IsActive]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE TABLE [ref].[MedicalSpecialties](
	[MedicalSpecialtyID] [int] IDENTITY(1,1) NOT NULL,
	[SpecialtyCode] [nvarchar](50) NOT NULL,
	[SpecialtyNameAr] [nvarchar](150) NOT NULL,
	[SpecialtyNameEn] [nvarchar](150) NULL,
	[IsActive] [bit] NOT NULL,
 CONSTRAINT [PK_MedicalSpecialties] PRIMARY KEY CLUSTERED 
(
	[MedicalSpecialtyID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY],
 CONSTRAINT [UQ_MedicalSpecialties_Code] UNIQUE NONCLUSTERED 
(
	[SpecialtyCode] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
) ON [PRIMARY]

GO
ALTER TABLE [ref].[MedicalSpecialties] ADD  CONSTRAINT [DF_MedicalSpecialties_IsActive]  DEFAULT ((1)) FOR [IsActive]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE TABLE [ref].[MedicationBagStatuses](
	[MedicationBagStatusID] [tinyint] NOT NULL,
	[StatusCode] [nvarchar](50) NOT NULL,
	[StatusNameAr] [nvarchar](100) NOT NULL,
	[StatusNameEn] [nvarchar](100) NULL,
	[IsFinal] [bit] NOT NULL,
	[SortOrder] [int] NOT NULL,
 CONSTRAINT [PK_MedicationBagStatuses] PRIMARY KEY CLUSTERED 
(
	[MedicationBagStatusID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY],
 CONSTRAINT [UQ_MedicationBagStatuses_Code] UNIQUE NONCLUSTERED 
(
	[StatusCode] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
) ON [PRIMARY]

GO
ALTER TABLE [ref].[MedicationBagStatuses] ADD  CONSTRAINT [DF_MedicationBagStatuses_IsFinal]  DEFAULT ((0)) FOR [IsFinal]
GO
ALTER TABLE [ref].[MedicationBagStatuses] ADD  CONSTRAINT [DF_MedicationBagStatuses_Sort]  DEFAULT ((0)) FOR [SortOrder]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE TABLE [ref].[MedicationRoutes](
	[RouteID] [tinyint] IDENTITY(1,1) NOT NULL,
	[RouteCode] [nvarchar](30) NOT NULL,
	[RouteNameAr] [nvarchar](100) NOT NULL,
	[RouteNameEn] [nvarchar](100) NULL,
	[IsActive] [bit] NOT NULL,
 CONSTRAINT [PK_MedicationRoutes] PRIMARY KEY CLUSTERED 
(
	[RouteID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY],
 CONSTRAINT [UQ_MedicationRoutes_Code] UNIQUE NONCLUSTERED 
(
	[RouteCode] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
) ON [PRIMARY]

GO
ALTER TABLE [ref].[MedicationRoutes] ADD  CONSTRAINT [DF_MedicationRoutes_IsActive]  DEFAULT ((1)) FOR [IsActive]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE TABLE [ref].[Nationalities](
	[NationalityID] [int] IDENTITY(1,1) NOT NULL,
	[NationalityCode] [nvarchar](30) NOT NULL,
	[NationalityNameAr] [nvarchar](150) NOT NULL,
	[NationalityNameEn] [nvarchar](150) NULL,
	[IsActive] [bit] NOT NULL,
 CONSTRAINT [PK_Nationalities] PRIMARY KEY CLUSTERED 
(
	[NationalityID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY],
 CONSTRAINT [UQ_Nationalities_Code] UNIQUE NONCLUSTERED 
(
	[NationalityCode] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
) ON [PRIMARY]

GO
ALTER TABLE [ref].[Nationalities] ADD  CONSTRAINT [DF_Nationalities_IsActive]  DEFAULT ((1)) FOR [IsActive]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE TABLE [ref].[PatientAttendanceStatuses](
	[AttendanceStatusID] [tinyint] NOT NULL,
	[StatusCode] [nvarchar](50) NOT NULL,
	[StatusNameAr] [nvarchar](100) NOT NULL,
	[StatusNameEn] [nvarchar](100) NULL,
	[CountsAsPresent] [bit] NOT NULL,
	[CountsAsAbsent] [bit] NOT NULL,
	[SortOrder] [int] NOT NULL,
 CONSTRAINT [PK_PatientAttendanceStatuses] PRIMARY KEY CLUSTERED 
(
	[AttendanceStatusID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY],
 CONSTRAINT [UQ_PatientAttendanceStatuses_Code] UNIQUE NONCLUSTERED 
(
	[StatusCode] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
) ON [PRIMARY]

GO
ALTER TABLE [ref].[PatientAttendanceStatuses] ADD  CONSTRAINT [DF_PatientAttendanceStatuses_Present]  DEFAULT ((0)) FOR [CountsAsPresent]
GO
ALTER TABLE [ref].[PatientAttendanceStatuses] ADD  CONSTRAINT [DF_PatientAttendanceStatuses_Absent]  DEFAULT ((0)) FOR [CountsAsAbsent]
GO
ALTER TABLE [ref].[PatientAttendanceStatuses] ADD  CONSTRAINT [DF_PatientAttendanceStatuses_Sort]  DEFAULT ((0)) FOR [SortOrder]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE TABLE [ref].[PatientStatuses](
	[PatientStatusID] [tinyint] NOT NULL,
	[StatusCode] [nvarchar](30) NOT NULL,
	[StatusNameAr] [nvarchar](100) NOT NULL,
	[StatusNameEn] [nvarchar](100) NULL,
	[IsActive] [bit] NOT NULL,
 CONSTRAINT [PK_PatientStatuses] PRIMARY KEY CLUSTERED 
(
	[PatientStatusID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY],
 CONSTRAINT [UQ_PatientStatuses_Code] UNIQUE NONCLUSTERED 
(
	[StatusCode] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
) ON [PRIMARY]

GO
ALTER TABLE [ref].[PatientStatuses] ADD  CONSTRAINT [DF_PatientStatuses_IsActive]  DEFAULT ((1)) FOR [IsActive]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE TABLE [ref].[RadiologyExamCategories](
	[RadiologyExamCategoryID] [int] IDENTITY(1,1) NOT NULL,
	[CategoryCode] [nvarchar](50) NOT NULL,
	[CategoryNameAr] [nvarchar](150) NOT NULL,
	[CategoryNameEn] [nvarchar](150) NULL,
	[SortOrder] [int] NOT NULL,
	[IsActive] [bit] NOT NULL,
 CONSTRAINT [PK_RadiologyExamCategories] PRIMARY KEY CLUSTERED 
(
	[RadiologyExamCategoryID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY],
 CONSTRAINT [UQ_RadiologyExamCategories_Code] UNIQUE NONCLUSTERED 
(
	[CategoryCode] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
) ON [PRIMARY]

GO
ALTER TABLE [ref].[RadiologyExamCategories] ADD  CONSTRAINT [DF_RadiologyExamCategories_Sort]  DEFAULT ((0)) FOR [SortOrder]
GO
ALTER TABLE [ref].[RadiologyExamCategories] ADD  CONSTRAINT [DF_RadiologyExamCategories_IsActive]  DEFAULT ((1)) FOR [IsActive]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE TABLE [ref].[RadiologyExamTypes](
	[RadiologyExamTypeID] [int] IDENTITY(1,1) NOT NULL,
	[RadiologyExamCategoryID] [int] NOT NULL,
	[ExamCode] [nvarchar](50) NOT NULL,
	[ExamNameAr] [nvarchar](200) NOT NULL,
	[ExamNameEn] [nvarchar](200) NULL,
	[IsActive] [bit] NOT NULL,
 CONSTRAINT [PK_RadiologyExamTypes] PRIMARY KEY CLUSTERED 
(
	[RadiologyExamTypeID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY],
 CONSTRAINT [UQ_RadiologyExamTypes_Code] UNIQUE NONCLUSTERED 
(
	[ExamCode] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
) ON [PRIMARY]

GO
ALTER TABLE [ref].[RadiologyExamTypes] ADD  CONSTRAINT [DF_RadiologyExamTypes_IsActive]  DEFAULT ((1)) FOR [IsActive]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE TABLE [ref].[ReferralStatuses](
	[ReferralStatusID] [tinyint] NOT NULL,
	[StatusCode] [nvarchar](50) NOT NULL,
	[StatusNameAr] [nvarchar](100) NOT NULL,
	[StatusNameEn] [nvarchar](100) NULL,
	[IsFinal] [bit] NOT NULL,
	[SortOrder] [int] NOT NULL,
 CONSTRAINT [PK_ReferralStatuses] PRIMARY KEY CLUSTERED 
(
	[ReferralStatusID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY],
 CONSTRAINT [UQ_ReferralStatuses_Code] UNIQUE NONCLUSTERED 
(
	[StatusCode] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
) ON [PRIMARY]

GO
ALTER TABLE [ref].[ReferralStatuses] ADD  CONSTRAINT [DF_ReferralStatuses_IsFinal]  DEFAULT ((0)) FOR [IsFinal]
GO
ALTER TABLE [ref].[ReferralStatuses] ADD  CONSTRAINT [DF_ReferralStatuses_Sort]  DEFAULT ((0)) FOR [SortOrder]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE TABLE [ref].[SalaryTypes](
	[SalaryTypeID] [tinyint] NOT NULL,
	[SalaryCode] [nvarchar](50) NOT NULL,
	[SalaryNameAr] [nvarchar](100) NOT NULL,
	[SalaryNameEn] [nvarchar](100) NULL,
	[IsActive] [bit] NOT NULL,
 CONSTRAINT [PK_SalaryTypes] PRIMARY KEY CLUSTERED 
(
	[SalaryTypeID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY],
 CONSTRAINT [UQ_SalaryTypes_Code] UNIQUE NONCLUSTERED 
(
	[SalaryCode] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
) ON [PRIMARY]

GO
ALTER TABLE [ref].[SalaryTypes] ADD  CONSTRAINT [DF_SalaryTypes_IsActive]  DEFAULT ((1)) FOR [IsActive]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE TABLE [ref].[SampleTypes](
	[SampleTypeID] [tinyint] NOT NULL,
	[SampleTypeCode] [nvarchar](50) NOT NULL,
	[SampleTypeNameAr] [nvarchar](100) NOT NULL,
	[SampleTypeNameEn] [nvarchar](100) NULL,
	[DefaultTubeColorAr] [nvarchar](100) NULL,
	[IsActive] [bit] NOT NULL,
 CONSTRAINT [PK_SampleTypes] PRIMARY KEY CLUSTERED 
(
	[SampleTypeID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY],
 CONSTRAINT [UQ_SampleTypes_Code] UNIQUE NONCLUSTERED 
(
	[SampleTypeCode] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
) ON [PRIMARY]

GO
ALTER TABLE [ref].[SampleTypes] ADD  CONSTRAINT [DF_SampleTypes_IsActive]  DEFAULT ((1)) FOR [IsActive]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE TABLE [ref].[SessionComplicationTypes](
	[SessionComplicationTypeID] [int] IDENTITY(1,1) NOT NULL,
	[ComplicationCode] [nvarchar](50) NOT NULL,
	[ComplicationNameAr] [nvarchar](150) NOT NULL,
	[ComplicationNameEn] [nvarchar](150) NULL,
	[DefaultSeverityID] [tinyint] NULL,
	[IsActive] [bit] NOT NULL,
PRIMARY KEY CLUSTERED 
(
	[SessionComplicationTypeID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY],
UNIQUE NONCLUSTERED 
(
	[ComplicationCode] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
) ON [PRIMARY]

GO
ALTER TABLE [ref].[SessionComplicationTypes] ADD  CONSTRAINT [DF_SessionComplicationTypes_IsActive]  DEFAULT ((1)) FOR [IsActive]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE TABLE [ref].[SessionOrderStatuses](
	[SessionOrderStatusID] [tinyint] NOT NULL,
	[StatusCode] [nvarchar](50) NOT NULL,
	[StatusNameAr] [nvarchar](100) NOT NULL,
	[StatusNameEn] [nvarchar](100) NULL,
	[IsFinal] [bit] NOT NULL,
	[SortOrder] [int] NOT NULL,
 CONSTRAINT [PK_SessionOrderStatuses] PRIMARY KEY CLUSTERED 
(
	[SessionOrderStatusID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY],
 CONSTRAINT [UQ_SessionOrderStatuses_Code] UNIQUE NONCLUSTERED 
(
	[StatusCode] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
) ON [PRIMARY]

GO
ALTER TABLE [ref].[SessionOrderStatuses] ADD  CONSTRAINT [DF_SessionOrderStatuses_IsFinal]  DEFAULT ((0)) FOR [IsFinal]
GO
ALTER TABLE [ref].[SessionOrderStatuses] ADD  CONSTRAINT [DF_SessionOrderStatuses_Sort]  DEFAULT ((0)) FOR [SortOrder]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE TABLE [ref].[SessionOrderTypes](
	[SessionOrderTypeID] [tinyint] NOT NULL,
	[OrderTypeCode] [nvarchar](50) NOT NULL,
	[OrderTypeNameAr] [nvarchar](100) NOT NULL,
	[OrderTypeNameEn] [nvarchar](100) NULL,
	[IsActive] [bit] NOT NULL,
 CONSTRAINT [PK_SessionOrderTypes] PRIMARY KEY CLUSTERED 
(
	[SessionOrderTypeID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY],
 CONSTRAINT [UQ_SessionOrderTypes_Code] UNIQUE NONCLUSTERED 
(
	[OrderTypeCode] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
) ON [PRIMARY]

GO
ALTER TABLE [ref].[SessionOrderTypes] ADD  CONSTRAINT [DF_SessionOrderTypes_IsActive]  DEFAULT ((1)) FOR [IsActive]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE TABLE [ref].[ShiftTypes](
	[ShiftTypeID] [tinyint] IDENTITY(1,1) NOT NULL,
	[ShiftCode] [nvarchar](30) NOT NULL,
	[ShiftNameAr] [nvarchar](100) NOT NULL,
	[ShiftNameEn] [nvarchar](100) NULL,
	[DefaultStartTime] [time](0) NULL,
	[DefaultEndTime] [time](0) NULL,
	[SortOrder] [int] NOT NULL,
	[IsActive] [bit] NOT NULL,
 CONSTRAINT [PK_ShiftTypes] PRIMARY KEY CLUSTERED 
(
	[ShiftTypeID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY],
 CONSTRAINT [UQ_ShiftTypes_Code] UNIQUE NONCLUSTERED 
(
	[ShiftCode] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
) ON [PRIMARY]

GO
ALTER TABLE [ref].[ShiftTypes] ADD  CONSTRAINT [DF_ShiftTypes_Sort]  DEFAULT ((0)) FOR [SortOrder]
GO
ALTER TABLE [ref].[ShiftTypes] ADD  CONSTRAINT [DF_ShiftTypes_IsActive]  DEFAULT ((1)) FOR [IsActive]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE TABLE [ref].[StaffCategories](
	[StaffCategoryID] [tinyint] NOT NULL,
	[CategoryCode] [nvarchar](50) NOT NULL,
	[CategoryNameAr] [nvarchar](100) NOT NULL,
	[CategoryNameEn] [nvarchar](100) NULL,
	[IsClinical] [bit] NOT NULL,
	[SortOrder] [int] NOT NULL,
	[IsActive] [bit] NOT NULL,
 CONSTRAINT [PK_StaffCategories] PRIMARY KEY CLUSTERED 
(
	[StaffCategoryID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY],
 CONSTRAINT [UQ_StaffCategories_Code] UNIQUE NONCLUSTERED 
(
	[CategoryCode] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
) ON [PRIMARY]

GO
ALTER TABLE [ref].[StaffCategories] ADD  CONSTRAINT [DF_StaffCategories_IsClinical]  DEFAULT ((0)) FOR [IsClinical]
GO
ALTER TABLE [ref].[StaffCategories] ADD  CONSTRAINT [DF_StaffCategories_Sort]  DEFAULT ((0)) FOR [SortOrder]
GO
ALTER TABLE [ref].[StaffCategories] ADD  CONSTRAINT [DF_StaffCategories_IsActive]  DEFAULT ((1)) FOR [IsActive]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE TABLE [ref].[UnitsOfMeasure](
	[UnitID] [int] IDENTITY(1,1) NOT NULL,
	[UnitCode] [nvarchar](30) NOT NULL,
	[UnitNameAr] [nvarchar](100) NOT NULL,
	[UnitNameEn] [nvarchar](100) NULL,
	[IsActive] [bit] NOT NULL,
 CONSTRAINT [PK_UnitsOfMeasure] PRIMARY KEY CLUSTERED 
(
	[UnitID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY],
 CONSTRAINT [UQ_UnitsOfMeasure_Code] UNIQUE NONCLUSTERED 
(
	[UnitCode] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
) ON [PRIMARY]

GO
ALTER TABLE [ref].[UnitsOfMeasure] ADD  CONSTRAINT [DF_UnitsOfMeasure_IsActive]  DEFAULT ((1)) FOR [IsActive]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE TABLE [reporting].[ReportCatalog](
	[ReportCatalogID] [int] IDENTITY(1,1) NOT NULL,
	[ReportCode] [nvarchar](80) NOT NULL,
	[ReportNameAr] [nvarchar](250) NOT NULL,
	[ModuleCode] [nvarchar](50) NOT NULL,
	[DescriptionAr] [nvarchar](1000) NULL,
	[SupportsPdf] [bit] NOT NULL,
	[SupportsExcel] [bit] NOT NULL,
	[RequiresApproval] [bit] NOT NULL,
	[PermissionCode] [nvarchar](100) NULL,
	[IsActive] [bit] NOT NULL,
PRIMARY KEY CLUSTERED 
(
	[ReportCatalogID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY],
UNIQUE NONCLUSTERED 
(
	[ReportCode] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
) ON [PRIMARY]

GO
ALTER TABLE [reporting].[ReportCatalog] ADD  CONSTRAINT [DF_ReportCatalog_Pdf]  DEFAULT ((1)) FOR [SupportsPdf]
GO
ALTER TABLE [reporting].[ReportCatalog] ADD  CONSTRAINT [DF_ReportCatalog_Excel]  DEFAULT ((1)) FOR [SupportsExcel]
GO
ALTER TABLE [reporting].[ReportCatalog] ADD  CONSTRAINT [DF_ReportCatalog_RequiresApproval]  DEFAULT ((0)) FOR [RequiresApproval]
GO
ALTER TABLE [reporting].[ReportCatalog] ADD  CONSTRAINT [DF_ReportCatalog_IsActive]  DEFAULT ((1)) FOR [IsActive]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE TABLE [reporting].[ReportRunHistory](
	[ReportRunHistoryID] [bigint] IDENTITY(1,1) NOT NULL,
	[ReportCode] [nvarchar](80) NOT NULL,
	[FilterJson] [nvarchar](max) NULL,
	[OutputFormat] [nvarchar](20) NULL,
	[FilePath] [nvarchar](500) NULL,
	[PrintedByUserID] [int] NULL,
	[PrintedAt] [datetime2](7) NOT NULL,
	[ApprovedByUserID] [int] NULL,
	[ApprovedAt] [datetime2](7) NULL,
PRIMARY KEY CLUSTERED 
(
	[ReportRunHistoryID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
) ON [PRIMARY] TEXTIMAGE_ON [PRIMARY]

GO
ALTER TABLE [reporting].[ReportRunHistory] ADD  CONSTRAINT [DF_ReportRunHistory_PrintedAt]  DEFAULT (sysdatetime()) FOR [PrintedAt]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE TABLE [sec].[LoginAttempts](
	[LoginAttemptID] [bigint] IDENTITY(1,1) NOT NULL,
	[LoginName] [nvarchar](100) NOT NULL,
	[UserID] [int] NULL,
	[IsSuccess] [bit] NOT NULL,
	[FailureReason] [nvarchar](200) NULL,
	[IPAddress] [nvarchar](64) NULL,
	[UserAgent] [nvarchar](500) NULL,
	[AttemptedAt] [datetime2](0) NOT NULL,
 CONSTRAINT [PK_LoginAttempts] PRIMARY KEY CLUSTERED 
(
	[LoginAttemptID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
) ON [PRIMARY]

GO
ALTER TABLE [sec].[LoginAttempts] ADD  CONSTRAINT [DF_LoginAttempts_AttemptedAt]  DEFAULT (sysdatetime()) FOR [AttemptedAt]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE TABLE [sec].[PasswordPolicies](
	[PasswordPolicyID] [int] IDENTITY(1,1) NOT NULL,
	[PolicyName] [nvarchar](100) NOT NULL,
	[MinLength] [int] NOT NULL,
	[RequireUpper] [bit] NOT NULL,
	[RequireLower] [bit] NOT NULL,
	[RequireDigit] [bit] NOT NULL,
	[RequireSpecial] [bit] NOT NULL,
	[MaxFailedAttempts] [int] NOT NULL,
	[LockMinutes] [int] NOT NULL,
	[SessionTimeoutMinutes] [int] NOT NULL,
	[IsActive] [bit] NOT NULL,
PRIMARY KEY CLUSTERED 
(
	[PasswordPolicyID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
) ON [PRIMARY]

GO
ALTER TABLE [sec].[PasswordPolicies] ADD  CONSTRAINT [DF_PasswordPolicies_MinLength]  DEFAULT ((6)) FOR [MinLength]
GO
ALTER TABLE [sec].[PasswordPolicies] ADD  CONSTRAINT [DF_PasswordPolicies_Upper]  DEFAULT ((0)) FOR [RequireUpper]
GO
ALTER TABLE [sec].[PasswordPolicies] ADD  CONSTRAINT [DF_PasswordPolicies_Lower]  DEFAULT ((0)) FOR [RequireLower]
GO
ALTER TABLE [sec].[PasswordPolicies] ADD  CONSTRAINT [DF_PasswordPolicies_Digit]  DEFAULT ((0)) FOR [RequireDigit]
GO
ALTER TABLE [sec].[PasswordPolicies] ADD  CONSTRAINT [DF_PasswordPolicies_Special]  DEFAULT ((0)) FOR [RequireSpecial]
GO
ALTER TABLE [sec].[PasswordPolicies] ADD  CONSTRAINT [DF_PasswordPolicies_MaxFailed]  DEFAULT ((5)) FOR [MaxFailedAttempts]
GO
ALTER TABLE [sec].[PasswordPolicies] ADD  CONSTRAINT [DF_PasswordPolicies_Lock]  DEFAULT ((15)) FOR [LockMinutes]
GO
ALTER TABLE [sec].[PasswordPolicies] ADD  CONSTRAINT [DF_PasswordPolicies_Session]  DEFAULT ((60)) FOR [SessionTimeoutMinutes]
GO
ALTER TABLE [sec].[PasswordPolicies] ADD  CONSTRAINT [DF_PasswordPolicies_IsActive]  DEFAULT ((1)) FOR [IsActive]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE TABLE [sec].[Permissions](
	[PermissionID] [int] IDENTITY(1,1) NOT NULL,
	[PermissionCode] [nvarchar](100) NOT NULL,
	[PermissionNameAr] [nvarchar](200) NOT NULL,
	[ModuleCode] [nvarchar](50) NOT NULL,
	[IsActive] [bit] NOT NULL,
	[PermissionNameEn] [nvarchar](200) NULL,
	[OperationType] [nvarchar](50) NOT NULL,
	[DescriptionAr] [nvarchar](500) NULL,
	[RequiresAudit] [bit] NOT NULL,
	[SortOrder] [int] NOT NULL,
 CONSTRAINT [PK_Permissions] PRIMARY KEY CLUSTERED 
(
	[PermissionID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY],
 CONSTRAINT [UQ_Permissions_Code] UNIQUE NONCLUSTERED 
(
	[PermissionCode] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
) ON [PRIMARY]

GO
ALTER TABLE [sec].[Permissions] ADD  CONSTRAINT [DF_Permissions_IsActive]  DEFAULT ((1)) FOR [IsActive]
GO
ALTER TABLE [sec].[Permissions] ADD  CONSTRAINT [DF_Permissions_OperationType]  DEFAULT (N'VIEW') FOR [OperationType]
GO
ALTER TABLE [sec].[Permissions] ADD  CONSTRAINT [DF_Permissions_RequiresAudit]  DEFAULT ((1)) FOR [RequiresAudit]
GO
ALTER TABLE [sec].[Permissions] ADD  CONSTRAINT [DF_Permissions_SortOrder]  DEFAULT ((0)) FOR [SortOrder]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE TABLE [sec].[RolePermissions](
	[RolePermissionID] [int] IDENTITY(1,1) NOT NULL,
	[RoleID] [int] NOT NULL,
	[PermissionID] [int] NOT NULL,
 CONSTRAINT [PK_RolePermissions] PRIMARY KEY CLUSTERED 
(
	[RolePermissionID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY],
 CONSTRAINT [UQ_RolePermissions_Role_Permission] UNIQUE NONCLUSTERED 
(
	[RoleID] ASC,
	[PermissionID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
) ON [PRIMARY]

GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE TABLE [sec].[Roles](
	[RoleID] [int] IDENTITY(1,1) NOT NULL,
	[RoleCode] [nvarchar](50) NOT NULL,
	[RoleNameAr] [nvarchar](150) NOT NULL,
	[RoleNameEn] [nvarchar](150) NULL,
	[IsSystemRole] [bit] NOT NULL,
	[IsActive] [bit] NOT NULL,
 CONSTRAINT [PK_Roles] PRIMARY KEY CLUSTERED 
(
	[RoleID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY],
 CONSTRAINT [UQ_Roles_Code] UNIQUE NONCLUSTERED 
(
	[RoleCode] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
) ON [PRIMARY]

GO
ALTER TABLE [sec].[Roles] ADD  CONSTRAINT [DF_Roles_IsSystem]  DEFAULT ((0)) FOR [IsSystemRole]
GO
ALTER TABLE [sec].[Roles] ADD  CONSTRAINT [DF_Roles_IsActive]  DEFAULT ((1)) FOR [IsActive]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE TABLE [sec].[UserPermissions](
	[UserPermissionID] [int] IDENTITY(1,1) NOT NULL,
	[UserID] [int] NOT NULL,
	[PermissionID] [int] NOT NULL,
	[IsGranted] [bit] NOT NULL,
	[AssignedByUserID] [int] NULL,
	[AssignedAt] [datetime2](7) NOT NULL,
	[Notes] [nvarchar](500) NULL,
 CONSTRAINT [PK_UserPermissions] PRIMARY KEY CLUSTERED 
(
	[UserPermissionID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
) ON [PRIMARY]

GO
CREATE UNIQUE NONCLUSTERED INDEX [UX_UserPermissions_User_Permission] ON [sec].[UserPermissions]
(
	[UserID] ASC,
	[PermissionID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, IGNORE_DUP_KEY = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
GO
ALTER TABLE [sec].[UserPermissions] ADD  CONSTRAINT [DF_UserPermissions_IsGranted]  DEFAULT ((1)) FOR [IsGranted]
GO
ALTER TABLE [sec].[UserPermissions] ADD  CONSTRAINT [DF_UserPermissions_AssignedAt]  DEFAULT (sysdatetime()) FOR [AssignedAt]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE TABLE [sec].[UserRoles](
	[UserRoleID] [int] IDENTITY(1,1) NOT NULL,
	[UserID] [int] NOT NULL,
	[RoleID] [int] NOT NULL,
	[AssignedAt] [datetime2](0) NOT NULL,
	[AssignedByUserID] [int] NULL,
 CONSTRAINT [PK_UserRoles] PRIMARY KEY CLUSTERED 
(
	[UserRoleID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY],
 CONSTRAINT [UQ_UserRoles_User_Role] UNIQUE NONCLUSTERED 
(
	[UserID] ASC,
	[RoleID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
) ON [PRIMARY]

GO
ALTER TABLE [sec].[UserRoles] ADD  CONSTRAINT [DF_UserRoles_AssignedAt]  DEFAULT (sysdatetime()) FOR [AssignedAt]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE TABLE [sec].[Users](
	[UserID] [int] IDENTITY(1,1) NOT NULL,
	[StaffID] [int] NOT NULL,
	[LoginName] [nvarchar](100) NOT NULL,
	[PasswordHash] [nvarchar](255) NOT NULL,
	[DisplayName] [nvarchar](200) NULL,
	[IsActive] [bit] NOT NULL,
	[MustChangePassword] [bit] NOT NULL,
	[FailedLoginCount] [int] NOT NULL,
	[LockedUntil] [datetime2](0) NULL,
	[LastLoginAt] [datetime2](0) NULL,
	[CreatedAt] [datetime2](0) NOT NULL,
 CONSTRAINT [PK_Users] PRIMARY KEY CLUSTERED 
(
	[UserID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY],
 CONSTRAINT [UQ_Users_LoginName] UNIQUE NONCLUSTERED 
(
	[LoginName] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
) ON [PRIMARY]

GO
CREATE UNIQUE NONCLUSTERED INDEX [UX_Users_StaffID] ON [sec].[Users]
(
	[StaffID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, IGNORE_DUP_KEY = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
GO
ALTER TABLE [sec].[Users] ADD  CONSTRAINT [DF_Users_IsActive]  DEFAULT ((1)) FOR [IsActive]
GO
ALTER TABLE [sec].[Users] ADD  CONSTRAINT [DF_Users_MustChange]  DEFAULT ((1)) FOR [MustChangePassword]
GO
ALTER TABLE [sec].[Users] ADD  CONSTRAINT [DF_Users_Failed]  DEFAULT ((0)) FOR [FailedLoginCount]
GO
ALTER TABLE [sec].[Users] ADD  CONSTRAINT [DF_Users_CreatedAt]  DEFAULT (sysdatetime()) FOR [CreatedAt]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE TABLE [sec].[UserSessions](
	[UserSessionID] [uniqueidentifier] NOT NULL,
	[UserID] [int] NOT NULL,
	[TokenHash] [nvarchar](128) NOT NULL,
	[IPAddress] [nvarchar](64) NULL,
	[UserAgent] [nvarchar](500) NULL,
	[CreatedAt] [datetime2](0) NOT NULL,
	[ExpiresAt] [datetime2](0) NOT NULL,
	[RevokedAt] [datetime2](0) NULL,
 CONSTRAINT [PK_UserSessions] PRIMARY KEY CLUSTERED 
(
	[UserSessionID] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
) ON [PRIMARY]

GO
ALTER TABLE [sec].[UserSessions] ADD  CONSTRAINT [DF_UserSessions_CreatedAt]  DEFAULT (sysdatetime()) FOR [CreatedAt]
GO
ALTER TABLE [alert].[AlertRules]  WITH CHECK ADD  CONSTRAINT [FK_AlertRules_Severity] FOREIGN KEY([AlertSeverityID])
REFERENCES [ref].[AlertSeverities] ([AlertSeverityID])
GO
ALTER TABLE [alert].[AlertRules] CHECK CONSTRAINT [FK_AlertRules_Severity]
GO
ALTER TABLE [alert].[Alerts]  WITH CHECK ADD  CONSTRAINT [FK_Alerts_AcknowledgedByUser] FOREIGN KEY([AcknowledgedByUserID])
REFERENCES [sec].[Users] ([UserID])
GO
ALTER TABLE [alert].[Alerts] CHECK CONSTRAINT [FK_Alerts_AcknowledgedByUser]
GO
ALTER TABLE [alert].[Alerts]  WITH CHECK ADD  CONSTRAINT [FK_Alerts_Patient] FOREIGN KEY([PatientID])
REFERENCES [core].[Patients] ([PatientID])
GO
ALTER TABLE [alert].[Alerts] CHECK CONSTRAINT [FK_Alerts_Patient]
GO
ALTER TABLE [alert].[Alerts]  WITH CHECK ADD  CONSTRAINT [FK_Alerts_Rule] FOREIGN KEY([AlertRuleID])
REFERENCES [alert].[AlertRules] ([AlertRuleID])
GO
ALTER TABLE [alert].[Alerts] CHECK CONSTRAINT [FK_Alerts_Rule]
GO
ALTER TABLE [alert].[Alerts]  WITH CHECK ADD  CONSTRAINT [FK_Alerts_Session] FOREIGN KEY([DialysisSessionID])
REFERENCES [dialysis].[DialysisSessions] ([DialysisSessionID])
GO
ALTER TABLE [alert].[Alerts] CHECK CONSTRAINT [FK_Alerts_Session]
GO
ALTER TABLE [alert].[Alerts]  WITH CHECK ADD  CONSTRAINT [FK_Alerts_Severity] FOREIGN KEY([AlertSeverityID])
REFERENCES [ref].[AlertSeverities] ([AlertSeverityID])
GO
ALTER TABLE [alert].[Alerts] CHECK CONSTRAINT [FK_Alerts_Severity]
GO
ALTER TABLE [audit].[AuditLogs]  WITH CHECK ADD  CONSTRAINT [FK_AuditLogs_User] FOREIGN KEY([UserID])
REFERENCES [sec].[Users] ([UserID])
GO
ALTER TABLE [audit].[AuditLogs] CHECK CONSTRAINT [FK_AuditLogs_User]
GO
ALTER TABLE [clinical].[CurrentMedications]  WITH CHECK ADD  CONSTRAINT [FK_CurrentMedications_Patient] FOREIGN KEY([PatientID])
REFERENCES [core].[Patients] ([PatientID])
GO
ALTER TABLE [clinical].[CurrentMedications] CHECK CONSTRAINT [FK_CurrentMedications_Patient]
GO
ALTER TABLE [clinical].[CurrentMedications]  WITH CHECK ADD  CONSTRAINT [FK_CurrentMedications_Route] FOREIGN KEY([RouteID])
REFERENCES [ref].[MedicationRoutes] ([RouteID])
GO
ALTER TABLE [clinical].[CurrentMedications] CHECK CONSTRAINT [FK_CurrentMedications_Route]
GO
ALTER TABLE [clinical].[CurrentMedications]  WITH CHECK ADD  CONSTRAINT [FK_CurrentMedications_Staff] FOREIGN KEY([PrescribedByStaffID])
REFERENCES [core].[Staff] ([StaffID])
GO
ALTER TABLE [clinical].[CurrentMedications] CHECK CONSTRAINT [FK_CurrentMedications_Staff]
GO
ALTER TABLE [clinical].[ManagementPlans]  WITH CHECK ADD  CONSTRAINT [FK_ManagementPlans_AssignedStaff] FOREIGN KEY([AssignedToStaffID])
REFERENCES [core].[Staff] ([StaffID])
GO
ALTER TABLE [clinical].[ManagementPlans] CHECK CONSTRAINT [FK_ManagementPlans_AssignedStaff]
GO
ALTER TABLE [clinical].[ManagementPlans]  WITH CHECK ADD  CONSTRAINT [FK_ManagementPlans_Evaluation] FOREIGN KEY([MonthlyEvaluationID])
REFERENCES [clinical].[MonthlyEvaluations] ([MonthlyEvaluationID])
GO
ALTER TABLE [clinical].[ManagementPlans] CHECK CONSTRAINT [FK_ManagementPlans_Evaluation]
GO
ALTER TABLE [clinical].[ManagementPlans]  WITH CHECK ADD  CONSTRAINT [FK_ManagementPlans_Patient] FOREIGN KEY([PatientID])
REFERENCES [core].[Patients] ([PatientID])
GO
ALTER TABLE [clinical].[ManagementPlans] CHECK CONSTRAINT [FK_ManagementPlans_Patient]
GO
ALTER TABLE [clinical].[MonthlyEvaluations]  WITH CHECK ADD  CONSTRAINT [FK_MonthlyEvaluations_Doctor] FOREIGN KEY([EvaluatingDoctorID])
REFERENCES [core].[Staff] ([StaffID])
GO
ALTER TABLE [clinical].[MonthlyEvaluations] CHECK CONSTRAINT [FK_MonthlyEvaluations_Doctor]
GO
ALTER TABLE [clinical].[MonthlyEvaluations]  WITH CHECK ADD  CONSTRAINT [FK_MonthlyEvaluations_Patient] FOREIGN KEY([PatientID])
REFERENCES [core].[Patients] ([PatientID])
GO
ALTER TABLE [clinical].[MonthlyEvaluations] CHECK CONSTRAINT [FK_MonthlyEvaluations_Patient]
GO
ALTER TABLE [clinical].[PatientDiagnoses]  WITH CHECK ADD  CONSTRAINT [FK_PatientDiagnoses_CreatedByUser] FOREIGN KEY([CreatedByUserID])
REFERENCES [sec].[Users] ([UserID])
GO
ALTER TABLE [clinical].[PatientDiagnoses] CHECK CONSTRAINT [FK_PatientDiagnoses_CreatedByUser]
GO
ALTER TABLE [clinical].[PatientDiagnoses]  WITH CHECK ADD  CONSTRAINT [FK_PatientDiagnoses_Patient] FOREIGN KEY([PatientID])
REFERENCES [core].[Patients] ([PatientID])
GO
ALTER TABLE [clinical].[PatientDiagnoses] CHECK CONSTRAINT [FK_PatientDiagnoses_Patient]
GO
ALTER TABLE [clinical].[PatientReferrals]  WITH CHECK ADD  CONSTRAINT [FK_PatientReferrals_CreatedByUser] FOREIGN KEY([CreatedByUserID])
REFERENCES [sec].[Users] ([UserID])
GO
ALTER TABLE [clinical].[PatientReferrals] CHECK CONSTRAINT [FK_PatientReferrals_CreatedByUser]
GO
ALTER TABLE [clinical].[PatientReferrals]  WITH CHECK ADD  CONSTRAINT [FK_PatientReferrals_FromFacility] FOREIGN KEY([FromFacilityID])
REFERENCES [core].[ExternalFacilities] ([ExternalFacilityID])
GO
ALTER TABLE [clinical].[PatientReferrals] CHECK CONSTRAINT [FK_PatientReferrals_FromFacility]
GO
ALTER TABLE [clinical].[PatientReferrals]  WITH CHECK ADD  CONSTRAINT [FK_PatientReferrals_Patient] FOREIGN KEY([PatientID])
REFERENCES [core].[Patients] ([PatientID])
GO
ALTER TABLE [clinical].[PatientReferrals] CHECK CONSTRAINT [FK_PatientReferrals_Patient]
GO
ALTER TABLE [clinical].[PatientReferrals]  WITH CHECK ADD  CONSTRAINT [FK_PatientReferrals_Status] FOREIGN KEY([ReferralStatusID])
REFERENCES [ref].[ReferralStatuses] ([ReferralStatusID])
GO
ALTER TABLE [clinical].[PatientReferrals] CHECK CONSTRAINT [FK_PatientReferrals_Status]
GO
ALTER TABLE [clinical].[PatientReferrals]  WITH CHECK ADD  CONSTRAINT [FK_PatientReferrals_ToFacility] FOREIGN KEY([ToFacilityID])
REFERENCES [core].[ExternalFacilities] ([ExternalFacilityID])
GO
ALTER TABLE [clinical].[PatientReferrals] CHECK CONSTRAINT [FK_PatientReferrals_ToFacility]
GO
ALTER TABLE [clinical].[PatientSurgicalHistory]  WITH CHECK ADD  CONSTRAINT [FK_PatientSurgicalHistory_CreatedByUser] FOREIGN KEY([CreatedByUserID])
REFERENCES [sec].[Users] ([UserID])
GO
ALTER TABLE [clinical].[PatientSurgicalHistory] CHECK CONSTRAINT [FK_PatientSurgicalHistory_CreatedByUser]
GO
ALTER TABLE [clinical].[PatientSurgicalHistory]  WITH CHECK ADD  CONSTRAINT [FK_PatientSurgicalHistory_Patient] FOREIGN KEY([PatientID])
REFERENCES [core].[Patients] ([PatientID])
GO
ALTER TABLE [clinical].[PatientSurgicalHistory] CHECK CONSTRAINT [FK_PatientSurgicalHistory_Patient]
GO
ALTER TABLE [clinical].[PatientVascularAccess]  WITH CHECK ADD  CONSTRAINT [FK_PatientVascularAccess_Patient] FOREIGN KEY([PatientID])
REFERENCES [core].[Patients] ([PatientID])
GO
ALTER TABLE [clinical].[PatientVascularAccess] CHECK CONSTRAINT [FK_PatientVascularAccess_Patient]
GO
ALTER TABLE [clinical].[PatientVascularAccess]  WITH CHECK ADD  CONSTRAINT [FK_PatientVascularAccess_Type] FOREIGN KEY([AccessTypeID])
REFERENCES [ref].[DialysisAccessTypes] ([AccessTypeID])
GO
ALTER TABLE [clinical].[PatientVascularAccess] CHECK CONSTRAINT [FK_PatientVascularAccess_Type]
GO
ALTER TABLE [clinical].[PatientVisitActions]  WITH CHECK ADD  CONSTRAINT [FK_PatientVisitActions_CompletedByUser] FOREIGN KEY([CompletedByUserID])
REFERENCES [sec].[Users] ([UserID])
GO
ALTER TABLE [clinical].[PatientVisitActions] CHECK CONSTRAINT [FK_PatientVisitActions_CompletedByUser]
GO
ALTER TABLE [clinical].[PatientVisitActions]  WITH CHECK ADD  CONSTRAINT [FK_PatientVisitActions_Visit] FOREIGN KEY([PatientVisitID])
REFERENCES [clinical].[PatientVisits] ([PatientVisitID])
GO
ALTER TABLE [clinical].[PatientVisitActions] CHECK CONSTRAINT [FK_PatientVisitActions_Visit]
GO
ALTER TABLE [clinical].[PatientVisits]  WITH CHECK ADD  CONSTRAINT [FK_PatientVisits_CreatedByUser] FOREIGN KEY([CreatedByUserID])
REFERENCES [sec].[Users] ([UserID])
GO
ALTER TABLE [clinical].[PatientVisits] CHECK CONSTRAINT [FK_PatientVisits_CreatedByUser]
GO
ALTER TABLE [clinical].[PatientVisits]  WITH CHECK ADD  CONSTRAINT [FK_PatientVisits_Department] FOREIGN KEY([DepartmentID])
REFERENCES [core].[Departments] ([DepartmentID])
GO
ALTER TABLE [clinical].[PatientVisits] CHECK CONSTRAINT [FK_PatientVisits_Department]
GO
ALTER TABLE [clinical].[PatientVisits]  WITH CHECK ADD  CONSTRAINT [FK_PatientVisits_Doctor] FOREIGN KEY([DoctorStaffID])
REFERENCES [core].[Staff] ([StaffID])
GO
ALTER TABLE [clinical].[PatientVisits] CHECK CONSTRAINT [FK_PatientVisits_Doctor]
GO
ALTER TABLE [clinical].[PatientVisits]  WITH CHECK ADD  CONSTRAINT [FK_PatientVisits_Patient] FOREIGN KEY([PatientID])
REFERENCES [core].[Patients] ([PatientID])
GO
ALTER TABLE [clinical].[PatientVisits] CHECK CONSTRAINT [FK_PatientVisits_Patient]
GO
ALTER TABLE [clinical].[PatientVisits]  WITH CHECK ADD  CONSTRAINT [FK_PatientVisits_Session] FOREIGN KEY([DialysisSessionID])
REFERENCES [dialysis].[DialysisSessions] ([DialysisSessionID])
GO
ALTER TABLE [clinical].[PatientVisits] CHECK CONSTRAINT [FK_PatientVisits_Session]
GO
ALTER TABLE [core].[Beds]  WITH CHECK ADD  CONSTRAINT [FK_Beds_Room] FOREIGN KEY([RoomID])
REFERENCES [core].[Rooms] ([RoomID])
GO
ALTER TABLE [core].[Beds] CHECK CONSTRAINT [FK_Beds_Room]
GO
ALTER TABLE [core].[Departments]  WITH CHECK ADD  CONSTRAINT [FK_Departments_Parent] FOREIGN KEY([ParentDepartmentID])
REFERENCES [core].[Departments] ([DepartmentID])
GO
ALTER TABLE [core].[Departments] CHECK CONSTRAINT [FK_Departments_Parent]
GO
ALTER TABLE [core].[PatientAllergies]  WITH CHECK ADD  CONSTRAINT [FK_PatientAllergies_Patient] FOREIGN KEY([PatientID])
REFERENCES [core].[Patients] ([PatientID])
GO
ALTER TABLE [core].[PatientAllergies] CHECK CONSTRAINT [FK_PatientAllergies_Patient]
GO
ALTER TABLE [core].[PatientCardScans]  WITH CHECK ADD  CONSTRAINT [FK_PatientCardScans_Card] FOREIGN KEY([PatientSmartCardID])
REFERENCES [core].[PatientSmartCards] ([PatientSmartCardID])
GO
ALTER TABLE [core].[PatientCardScans] CHECK CONSTRAINT [FK_PatientCardScans_Card]
GO
ALTER TABLE [core].[PatientCardScans]  WITH CHECK ADD  CONSTRAINT [FK_PatientCardScans_Patient] FOREIGN KEY([PatientID])
REFERENCES [core].[Patients] ([PatientID])
GO
ALTER TABLE [core].[PatientCardScans] CHECK CONSTRAINT [FK_PatientCardScans_Patient]
GO
ALTER TABLE [core].[PatientCardScans]  WITH CHECK ADD  CONSTRAINT [FK_PatientCardScans_Session] FOREIGN KEY([DialysisSessionID])
REFERENCES [dialysis].[DialysisSessions] ([DialysisSessionID])
GO
ALTER TABLE [core].[PatientCardScans] CHECK CONSTRAINT [FK_PatientCardScans_Session]
GO
ALTER TABLE [core].[PatientCardScans]  WITH CHECK ADD  CONSTRAINT [FK_PatientCardScans_User] FOREIGN KEY([ScannedByUserID])
REFERENCES [sec].[Users] ([UserID])
GO
ALTER TABLE [core].[PatientCardScans] CHECK CONSTRAINT [FK_PatientCardScans_User]
GO
ALTER TABLE [core].[PatientComorbidities]  WITH CHECK ADD  CONSTRAINT [FK_PatientComorbidities_Patient] FOREIGN KEY([PatientID])
REFERENCES [core].[Patients] ([PatientID])
GO
ALTER TABLE [core].[PatientComorbidities] CHECK CONSTRAINT [FK_PatientComorbidities_Patient]
GO
ALTER TABLE [core].[PatientConsents]  WITH CHECK ADD  CONSTRAINT [FK_PatientConsents_CreatedByUser] FOREIGN KEY([CreatedByUserID])
REFERENCES [sec].[Users] ([UserID])
GO
ALTER TABLE [core].[PatientConsents] CHECK CONSTRAINT [FK_PatientConsents_CreatedByUser]
GO
ALTER TABLE [core].[PatientConsents]  WITH CHECK ADD  CONSTRAINT [FK_PatientConsents_Document] FOREIGN KEY([PatientDocumentID])
REFERENCES [core].[PatientDocuments] ([PatientDocumentID])
GO
ALTER TABLE [core].[PatientConsents] CHECK CONSTRAINT [FK_PatientConsents_Document]
GO
ALTER TABLE [core].[PatientConsents]  WITH CHECK ADD  CONSTRAINT [FK_PatientConsents_Patient] FOREIGN KEY([PatientID])
REFERENCES [core].[Patients] ([PatientID])
GO
ALTER TABLE [core].[PatientConsents] CHECK CONSTRAINT [FK_PatientConsents_Patient]
GO
ALTER TABLE [core].[PatientContacts]  WITH CHECK ADD  CONSTRAINT [FK_PatientContacts_Patient] FOREIGN KEY([PatientID])
REFERENCES [core].[Patients] ([PatientID])
GO
ALTER TABLE [core].[PatientContacts] CHECK CONSTRAINT [FK_PatientContacts_Patient]
GO
ALTER TABLE [core].[PatientDoctorAssignments]  WITH CHECK ADD  CONSTRAINT [FK_PatientDoctorAssignments_CreatedByUser] FOREIGN KEY([CreatedByUserID])
REFERENCES [sec].[Users] ([UserID])
GO
ALTER TABLE [core].[PatientDoctorAssignments] CHECK CONSTRAINT [FK_PatientDoctorAssignments_CreatedByUser]
GO
ALTER TABLE [core].[PatientDoctorAssignments]  WITH CHECK ADD  CONSTRAINT [FK_PatientDoctorAssignments_Doctor] FOREIGN KEY([DoctorStaffID])
REFERENCES [core].[Staff] ([StaffID])
GO
ALTER TABLE [core].[PatientDoctorAssignments] CHECK CONSTRAINT [FK_PatientDoctorAssignments_Doctor]
GO
ALTER TABLE [core].[PatientDoctorAssignments]  WITH CHECK ADD  CONSTRAINT [FK_PatientDoctorAssignments_Patient] FOREIGN KEY([PatientID])
REFERENCES [core].[Patients] ([PatientID])
GO
ALTER TABLE [core].[PatientDoctorAssignments] CHECK CONSTRAINT [FK_PatientDoctorAssignments_Patient]
GO
ALTER TABLE [core].[PatientDocuments]  WITH CHECK ADD  CONSTRAINT [FK_PatientDocuments_DocumentType] FOREIGN KEY([DocumentTypeID])
REFERENCES [ref].[DocumentTypes] ([DocumentTypeID])
GO
ALTER TABLE [core].[PatientDocuments] CHECK CONSTRAINT [FK_PatientDocuments_DocumentType]
GO
ALTER TABLE [core].[PatientDocuments]  WITH CHECK ADD  CONSTRAINT [FK_PatientDocuments_Patient] FOREIGN KEY([PatientID])
REFERENCES [core].[Patients] ([PatientID])
GO
ALTER TABLE [core].[PatientDocuments] CHECK CONSTRAINT [FK_PatientDocuments_Patient]
GO
ALTER TABLE [core].[PatientDocuments]  WITH CHECK ADD  CONSTRAINT [FK_PatientDocuments_UploadedByUser] FOREIGN KEY([UploadedByUserID])
REFERENCES [sec].[Users] ([UserID])
GO
ALTER TABLE [core].[PatientDocuments] CHECK CONSTRAINT [FK_PatientDocuments_UploadedByUser]
GO
ALTER TABLE [core].[PatientOutcomeEvents]  WITH CHECK ADD  CONSTRAINT [FK_PatientOutcomeEvents_Doctor] FOREIGN KEY([ResponsibleDoctorID])
REFERENCES [core].[Staff] ([StaffID])
GO
ALTER TABLE [core].[PatientOutcomeEvents] CHECK CONSTRAINT [FK_PatientOutcomeEvents_Doctor]
GO
ALTER TABLE [core].[PatientOutcomeEvents]  WITH CHECK ADD  CONSTRAINT [FK_PatientOutcomeEvents_LastSession] FOREIGN KEY([LastDialysisSessionID])
REFERENCES [dialysis].[DialysisSessions] ([DialysisSessionID])
GO
ALTER TABLE [core].[PatientOutcomeEvents] CHECK CONSTRAINT [FK_PatientOutcomeEvents_LastSession]
GO
ALTER TABLE [core].[PatientOutcomeEvents]  WITH CHECK ADD  CONSTRAINT [FK_PatientOutcomeEvents_Patient] FOREIGN KEY([PatientID])
REFERENCES [core].[Patients] ([PatientID])
GO
ALTER TABLE [core].[PatientOutcomeEvents] CHECK CONSTRAINT [FK_PatientOutcomeEvents_Patient]
GO
ALTER TABLE [core].[PatientOutcomeEvents]  WITH CHECK ADD  CONSTRAINT [FK_PatientOutcomeEvents_User] FOREIGN KEY([CreatedByUserID])
REFERENCES [sec].[Users] ([UserID])
GO
ALTER TABLE [core].[PatientOutcomeEvents] CHECK CONSTRAINT [FK_PatientOutcomeEvents_User]
GO
ALTER TABLE [core].[Patients]  WITH CHECK ADD  CONSTRAINT [FK_Patients_BloodGroup] FOREIGN KEY([BloodGroupID])
REFERENCES [ref].[BloodGroups] ([BloodGroupID])
GO
ALTER TABLE [core].[Patients] CHECK CONSTRAINT [FK_Patients_BloodGroup]
GO
ALTER TABLE [core].[Patients]  WITH CHECK ADD  CONSTRAINT [FK_Patients_CreatedByUser] FOREIGN KEY([CreatedByUserID])
REFERENCES [sec].[Users] ([UserID])
GO
ALTER TABLE [core].[Patients] CHECK CONSTRAINT [FK_Patients_CreatedByUser]
GO
ALTER TABLE [core].[Patients]  WITH CHECK ADD  CONSTRAINT [FK_Patients_Department] FOREIGN KEY([PrimaryDepartmentID])
REFERENCES [core].[Departments] ([DepartmentID])
GO
ALTER TABLE [core].[Patients] CHECK CONSTRAINT [FK_Patients_Department]
GO
ALTER TABLE [core].[Patients]  WITH CHECK ADD  CONSTRAINT [FK_Patients_Doctor] FOREIGN KEY([SupervisingDoctorID])
REFERENCES [core].[Staff] ([StaffID])
GO
ALTER TABLE [core].[Patients] CHECK CONSTRAINT [FK_Patients_Doctor]
GO
ALTER TABLE [core].[Patients]  WITH CHECK ADD  CONSTRAINT [FK_Patients_Gender] FOREIGN KEY([GenderID])
REFERENCES [ref].[Genders] ([GenderID])
GO
ALTER TABLE [core].[Patients] CHECK CONSTRAINT [FK_Patients_Gender]
GO
ALTER TABLE [core].[Patients]  WITH CHECK ADD  CONSTRAINT [FK_Patients_GeographicRegion] FOREIGN KEY([GeographicRegionID])
REFERENCES [ref].[GeographicRegions] ([GeographicRegionID])
GO
ALTER TABLE [core].[Patients] CHECK CONSTRAINT [FK_Patients_GeographicRegion]
GO
ALTER TABLE [core].[Patients]  WITH CHECK ADD  CONSTRAINT [FK_Patients_IdentityVerifiedByUser] FOREIGN KEY([IdentityVerifiedByUserID])
REFERENCES [sec].[Users] ([UserID])
GO
ALTER TABLE [core].[Patients] CHECK CONSTRAINT [FK_Patients_IdentityVerifiedByUser]
GO
ALTER TABLE [core].[Patients]  WITH CHECK ADD  CONSTRAINT [FK_Patients_InfectionType] FOREIGN KEY([CurrentInfectionTypeID])
REFERENCES [ref].[InfectionTypes] ([InfectionTypeID])
GO
ALTER TABLE [core].[Patients] CHECK CONSTRAINT [FK_Patients_InfectionType]
GO
ALTER TABLE [core].[Patients]  WITH CHECK ADD  CONSTRAINT [FK_Patients_MaritalStatus] FOREIGN KEY([MaritalStatusID])
REFERENCES [ref].[MaritalStatuses] ([MaritalStatusID])
GO
ALTER TABLE [core].[Patients] CHECK CONSTRAINT [FK_Patients_MaritalStatus]
GO
ALTER TABLE [core].[Patients]  WITH CHECK ADD  CONSTRAINT [FK_Patients_Shift] FOREIGN KEY([PreferredShiftTypeID])
REFERENCES [ref].[ShiftTypes] ([ShiftTypeID])
GO
ALTER TABLE [core].[Patients] CHECK CONSTRAINT [FK_Patients_Shift]
GO
ALTER TABLE [core].[Patients]  WITH CHECK ADD  CONSTRAINT [FK_Patients_Status] FOREIGN KEY([PatientStatusID])
REFERENCES [ref].[PatientStatuses] ([PatientStatusID])
GO
ALTER TABLE [core].[Patients] CHECK CONSTRAINT [FK_Patients_Status]
GO
ALTER TABLE [core].[Patients]  WITH CHECK ADD  CONSTRAINT [FK_Patients_UpdatedByUser] FOREIGN KEY([UpdatedByUserID])
REFERENCES [sec].[Users] ([UserID])
GO
ALTER TABLE [core].[Patients] CHECK CONSTRAINT [FK_Patients_UpdatedByUser]
GO
ALTER TABLE [core].[PatientSmartCardPrints]  WITH CHECK ADD  CONSTRAINT [FK_PatientSmartCardPrints_Card] FOREIGN KEY([PatientSmartCardID])
REFERENCES [core].[PatientSmartCards] ([PatientSmartCardID])
GO
ALTER TABLE [core].[PatientSmartCardPrints] CHECK CONSTRAINT [FK_PatientSmartCardPrints_Card]
GO
ALTER TABLE [core].[PatientSmartCardPrints]  WITH CHECK ADD  CONSTRAINT [FK_PatientSmartCardPrints_Patient] FOREIGN KEY([PatientID])
REFERENCES [core].[Patients] ([PatientID])
GO
ALTER TABLE [core].[PatientSmartCardPrints] CHECK CONSTRAINT [FK_PatientSmartCardPrints_Patient]
GO
ALTER TABLE [core].[PatientSmartCards]  WITH CHECK ADD  CONSTRAINT [FK_PatientSmartCards_IssuedByUser] FOREIGN KEY([IssuedByUserID])
REFERENCES [sec].[Users] ([UserID])
GO
ALTER TABLE [core].[PatientSmartCards] CHECK CONSTRAINT [FK_PatientSmartCards_IssuedByUser]
GO
ALTER TABLE [core].[PatientSmartCards]  WITH CHECK ADD  CONSTRAINT [FK_PatientSmartCards_Patient] FOREIGN KEY([PatientID])
REFERENCES [core].[Patients] ([PatientID])
GO
ALTER TABLE [core].[PatientSmartCards] CHECK CONSTRAINT [FK_PatientSmartCards_Patient]
GO
ALTER TABLE [core].[PatientStatusHistory]  WITH CHECK ADD  CONSTRAINT [FK_PatientStatusHistory_Doctor] FOREIGN KEY([ResponsibleDoctorID])
REFERENCES [core].[Staff] ([StaffID])
GO
ALTER TABLE [core].[PatientStatusHistory] CHECK CONSTRAINT [FK_PatientStatusHistory_Doctor]
GO
ALTER TABLE [core].[PatientStatusHistory]  WITH CHECK ADD  CONSTRAINT [FK_PatientStatusHistory_NewStatus] FOREIGN KEY([NewStatusID])
REFERENCES [ref].[PatientStatuses] ([PatientStatusID])
GO
ALTER TABLE [core].[PatientStatusHistory] CHECK CONSTRAINT [FK_PatientStatusHistory_NewStatus]
GO
ALTER TABLE [core].[PatientStatusHistory]  WITH CHECK ADD  CONSTRAINT [FK_PatientStatusHistory_OldStatus] FOREIGN KEY([OldStatusID])
REFERENCES [ref].[PatientStatuses] ([PatientStatusID])
GO
ALTER TABLE [core].[PatientStatusHistory] CHECK CONSTRAINT [FK_PatientStatusHistory_OldStatus]
GO
ALTER TABLE [core].[PatientStatusHistory]  WITH CHECK ADD  CONSTRAINT [FK_PatientStatusHistory_Patient] FOREIGN KEY([PatientID])
REFERENCES [core].[Patients] ([PatientID])
GO
ALTER TABLE [core].[PatientStatusHistory] CHECK CONSTRAINT [FK_PatientStatusHistory_Patient]
GO
ALTER TABLE [core].[PatientStatusHistory]  WITH CHECK ADD  CONSTRAINT [FK_PatientStatusHistory_User] FOREIGN KEY([CreatedByUserID])
REFERENCES [sec].[Users] ([UserID])
GO
ALTER TABLE [core].[PatientStatusHistory] CHECK CONSTRAINT [FK_PatientStatusHistory_User]
GO
ALTER TABLE [core].[Rooms]  WITH CHECK ADD  CONSTRAINT [FK_Rooms_Department] FOREIGN KEY([DepartmentID])
REFERENCES [core].[Departments] ([DepartmentID])
GO
ALTER TABLE [core].[Rooms] CHECK CONSTRAINT [FK_Rooms_Department]
GO
ALTER TABLE [core].[Rooms]  WITH CHECK ADD  CONSTRAINT [FK_Rooms_InfectionType] FOREIGN KEY([InfectionTypeID])
REFERENCES [ref].[InfectionTypes] ([InfectionTypeID])
GO
ALTER TABLE [core].[Rooms] CHECK CONSTRAINT [FK_Rooms_InfectionType]
GO
ALTER TABLE [core].[Staff]  WITH CHECK ADD  CONSTRAINT [FK_Staff_ContractType] FOREIGN KEY([ContractTypeID])
REFERENCES [ref].[ContractTypes] ([ContractTypeID])
GO
ALTER TABLE [core].[Staff] CHECK CONSTRAINT [FK_Staff_ContractType]
GO
ALTER TABLE [core].[Staff]  WITH CHECK ADD  CONSTRAINT [FK_Staff_Department] FOREIGN KEY([DepartmentID])
REFERENCES [core].[Departments] ([DepartmentID])
GO
ALTER TABLE [core].[Staff] CHECK CONSTRAINT [FK_Staff_Department]
GO
ALTER TABLE [core].[Staff]  WITH CHECK ADD  CONSTRAINT [FK_Staff_SalaryType] FOREIGN KEY([SalaryTypeID])
REFERENCES [ref].[SalaryTypes] ([SalaryTypeID])
GO
ALTER TABLE [core].[Staff] CHECK CONSTRAINT [FK_Staff_SalaryType]
GO
ALTER TABLE [core].[Staff]  WITH CHECK ADD  CONSTRAINT [FK_Staff_StaffCategory] FOREIGN KEY([StaffCategoryID])
REFERENCES [ref].[StaffCategories] ([StaffCategoryID])
GO
ALTER TABLE [core].[Staff] CHECK CONSTRAINT [FK_Staff_StaffCategory]
GO
ALTER TABLE [core].[StaffQualifications]  WITH CHECK ADD  CONSTRAINT [FK_StaffQualifications_Staff] FOREIGN KEY([StaffID])
REFERENCES [core].[Staff] ([StaffID])
GO
ALTER TABLE [core].[StaffQualifications] CHECK CONSTRAINT [FK_StaffQualifications_Staff]
GO
ALTER TABLE [core].[StaffSpecialties]  WITH CHECK ADD  CONSTRAINT [FK_StaffSpecialties_Specialty] FOREIGN KEY([MedicalSpecialtyID])
REFERENCES [ref].[MedicalSpecialties] ([MedicalSpecialtyID])
GO
ALTER TABLE [core].[StaffSpecialties] CHECK CONSTRAINT [FK_StaffSpecialties_Specialty]
GO
ALTER TABLE [core].[StaffSpecialties]  WITH CHECK ADD  CONSTRAINT [FK_StaffSpecialties_Staff] FOREIGN KEY([StaffID])
REFERENCES [core].[Staff] ([StaffID])
GO
ALTER TABLE [core].[StaffSpecialties] CHECK CONSTRAINT [FK_StaffSpecialties_Staff]
GO
ALTER TABLE [core].[StaffWorkingHours]  WITH CHECK ADD  CONSTRAINT [FK_StaffWorkingHours_Shift] FOREIGN KEY([ShiftTypeID])
REFERENCES [ref].[ShiftTypes] ([ShiftTypeID])
GO
ALTER TABLE [core].[StaffWorkingHours] CHECK CONSTRAINT [FK_StaffWorkingHours_Shift]
GO
ALTER TABLE [core].[StaffWorkingHours]  WITH CHECK ADD  CONSTRAINT [FK_StaffWorkingHours_Staff] FOREIGN KEY([StaffID])
REFERENCES [core].[Staff] ([StaffID])
GO
ALTER TABLE [core].[StaffWorkingHours] CHECK CONSTRAINT [FK_StaffWorkingHours_Staff]
GO
ALTER TABLE [dialysis].[DialysisMachines]  WITH CHECK ADD  CONSTRAINT [FK_DialysisMachines_InfectionType] FOREIGN KEY([InfectionTypeID])
REFERENCES [ref].[InfectionTypes] ([InfectionTypeID])
GO
ALTER TABLE [dialysis].[DialysisMachines] CHECK CONSTRAINT [FK_DialysisMachines_InfectionType]
GO
ALTER TABLE [dialysis].[DialysisMachines]  WITH CHECK ADD  CONSTRAINT [FK_DialysisMachines_Room] FOREIGN KEY([RoomID])
REFERENCES [core].[Rooms] ([RoomID])
GO
ALTER TABLE [dialysis].[DialysisMachines] CHECK CONSTRAINT [FK_DialysisMachines_Room]
GO
ALTER TABLE [dialysis].[DialysisMachines]  WITH CHECK ADD  CONSTRAINT [FK_DialysisMachines_Status] FOREIGN KEY([DeviceStatusID])
REFERENCES [ref].[DeviceStatuses] ([DeviceStatusID])
GO
ALTER TABLE [dialysis].[DialysisMachines] CHECK CONSTRAINT [FK_DialysisMachines_Status]
GO
ALTER TABLE [dialysis].[DialysisPrescriptions]  WITH CHECK ADD  CONSTRAINT [FK_DialysisPrescriptions_ApprovedDoctor] FOREIGN KEY([ApprovedByDoctorID])
REFERENCES [core].[Staff] ([StaffID])
GO
ALTER TABLE [dialysis].[DialysisPrescriptions] CHECK CONSTRAINT [FK_DialysisPrescriptions_ApprovedDoctor]
GO
ALTER TABLE [dialysis].[DialysisPrescriptions]  WITH CHECK ADD  CONSTRAINT [FK_DialysisPrescriptions_CreatedByUser] FOREIGN KEY([CreatedByUserID])
REFERENCES [sec].[Users] ([UserID])
GO
ALTER TABLE [dialysis].[DialysisPrescriptions] CHECK CONSTRAINT [FK_DialysisPrescriptions_CreatedByUser]
GO
ALTER TABLE [dialysis].[DialysisPrescriptions]  WITH CHECK ADD  CONSTRAINT [FK_DialysisPrescriptions_Doctor] FOREIGN KEY([PrescribingDoctorID])
REFERENCES [core].[Staff] ([StaffID])
GO
ALTER TABLE [dialysis].[DialysisPrescriptions] CHECK CONSTRAINT [FK_DialysisPrescriptions_Doctor]
GO
ALTER TABLE [dialysis].[DialysisPrescriptions]  WITH CHECK ADD  CONSTRAINT [FK_DialysisPrescriptions_Patient] FOREIGN KEY([PatientID])
REFERENCES [core].[Patients] ([PatientID])
GO
ALTER TABLE [dialysis].[DialysisPrescriptions] CHECK CONSTRAINT [FK_DialysisPrescriptions_Patient]
GO
ALTER TABLE [dialysis].[DialysisSchedules]  WITH CHECK ADD  CONSTRAINT [FK_DialysisSchedules_Bed] FOREIGN KEY([DefaultBedID])
REFERENCES [core].[Beds] ([BedID])
GO
ALTER TABLE [dialysis].[DialysisSchedules] CHECK CONSTRAINT [FK_DialysisSchedules_Bed]
GO
ALTER TABLE [dialysis].[DialysisSchedules]  WITH CHECK ADD  CONSTRAINT [FK_DialysisSchedules_Machine] FOREIGN KEY([DefaultMachineID])
REFERENCES [dialysis].[DialysisMachines] ([MachineID])
GO
ALTER TABLE [dialysis].[DialysisSchedules] CHECK CONSTRAINT [FK_DialysisSchedules_Machine]
GO
ALTER TABLE [dialysis].[DialysisSchedules]  WITH CHECK ADD  CONSTRAINT [FK_DialysisSchedules_Patient] FOREIGN KEY([PatientID])
REFERENCES [core].[Patients] ([PatientID])
GO
ALTER TABLE [dialysis].[DialysisSchedules] CHECK CONSTRAINT [FK_DialysisSchedules_Patient]
GO
ALTER TABLE [dialysis].[DialysisSchedules]  WITH CHECK ADD  CONSTRAINT [FK_DialysisSchedules_Shift] FOREIGN KEY([ShiftTypeID])
REFERENCES [ref].[ShiftTypes] ([ShiftTypeID])
GO
ALTER TABLE [dialysis].[DialysisSchedules] CHECK CONSTRAINT [FK_DialysisSchedules_Shift]
GO
ALTER TABLE [dialysis].[DialysisSessions]  WITH CHECK ADD  CONSTRAINT [FK_DialysisSessions_AttendanceStatus] FOREIGN KEY([AttendanceStatusID])
REFERENCES [ref].[PatientAttendanceStatuses] ([AttendanceStatusID])
GO
ALTER TABLE [dialysis].[DialysisSessions] CHECK CONSTRAINT [FK_DialysisSessions_AttendanceStatus]
GO
ALTER TABLE [dialysis].[DialysisSessions]  WITH CHECK ADD  CONSTRAINT [FK_DialysisSessions_Bed] FOREIGN KEY([BedID])
REFERENCES [core].[Beds] ([BedID])
GO
ALTER TABLE [dialysis].[DialysisSessions] CHECK CONSTRAINT [FK_DialysisSessions_Bed]
GO
ALTER TABLE [dialysis].[DialysisSessions]  WITH CHECK ADD  CONSTRAINT [FK_DialysisSessions_CheckedInByUser] FOREIGN KEY([CheckedInByUserID])
REFERENCES [sec].[Users] ([UserID])
GO
ALTER TABLE [dialysis].[DialysisSessions] CHECK CONSTRAINT [FK_DialysisSessions_CheckedInByUser]
GO
ALTER TABLE [dialysis].[DialysisSessions]  WITH CHECK ADD  CONSTRAINT [FK_DialysisSessions_ClosedByUser] FOREIGN KEY([ClosedByUserID])
REFERENCES [sec].[Users] ([UserID])
GO
ALTER TABLE [dialysis].[DialysisSessions] CHECK CONSTRAINT [FK_DialysisSessions_ClosedByUser]
GO
ALTER TABLE [dialysis].[DialysisSessions]  WITH CHECK ADD  CONSTRAINT [FK_DialysisSessions_CreatedByUser] FOREIGN KEY([CreatedByUserID])
REFERENCES [sec].[Users] ([UserID])
GO
ALTER TABLE [dialysis].[DialysisSessions] CHECK CONSTRAINT [FK_DialysisSessions_CreatedByUser]
GO
ALTER TABLE [dialysis].[DialysisSessions]  WITH CHECK ADD  CONSTRAINT [FK_DialysisSessions_Doctor] FOREIGN KEY([ResponsibleDoctorID])
REFERENCES [core].[Staff] ([StaffID])
GO
ALTER TABLE [dialysis].[DialysisSessions] CHECK CONSTRAINT [FK_DialysisSessions_Doctor]
GO
ALTER TABLE [dialysis].[DialysisSessions]  WITH CHECK ADD  CONSTRAINT [FK_DialysisSessions_InfectionType] FOREIGN KEY([InfectionTypeID])
REFERENCES [ref].[InfectionTypes] ([InfectionTypeID])
GO
ALTER TABLE [dialysis].[DialysisSessions] CHECK CONSTRAINT [FK_DialysisSessions_InfectionType]
GO
ALTER TABLE [dialysis].[DialysisSessions]  WITH CHECK ADD  CONSTRAINT [FK_DialysisSessions_Machine] FOREIGN KEY([MachineID])
REFERENCES [dialysis].[DialysisMachines] ([MachineID])
GO
ALTER TABLE [dialysis].[DialysisSessions] CHECK CONSTRAINT [FK_DialysisSessions_Machine]
GO
ALTER TABLE [dialysis].[DialysisSessions]  WITH CHECK ADD  CONSTRAINT [FK_DialysisSessions_Nurse] FOREIGN KEY([ResponsibleNurseID])
REFERENCES [core].[Staff] ([StaffID])
GO
ALTER TABLE [dialysis].[DialysisSessions] CHECK CONSTRAINT [FK_DialysisSessions_Nurse]
GO
ALTER TABLE [dialysis].[DialysisSessions]  WITH CHECK ADD  CONSTRAINT [FK_DialysisSessions_Patient] FOREIGN KEY([PatientID])
REFERENCES [core].[Patients] ([PatientID])
GO
ALTER TABLE [dialysis].[DialysisSessions] CHECK CONSTRAINT [FK_DialysisSessions_Patient]
GO
ALTER TABLE [dialysis].[DialysisSessions]  WITH CHECK ADD  CONSTRAINT [FK_DialysisSessions_PatientCardScan] FOREIGN KEY([PatientCardScanID])
REFERENCES [core].[PatientCardScans] ([PatientCardScanID])
GO
ALTER TABLE [dialysis].[DialysisSessions] CHECK CONSTRAINT [FK_DialysisSessions_PatientCardScan]
GO
ALTER TABLE [dialysis].[DialysisSessions]  WITH CHECK ADD  CONSTRAINT [FK_DialysisSessions_Prescription] FOREIGN KEY([DialysisPrescriptionID])
REFERENCES [dialysis].[DialysisPrescriptions] ([DialysisPrescriptionID])
GO
ALTER TABLE [dialysis].[DialysisSessions] CHECK CONSTRAINT [FK_DialysisSessions_Prescription]
GO
ALTER TABLE [dialysis].[DialysisSessions]  WITH CHECK ADD  CONSTRAINT [FK_DialysisSessions_Shift] FOREIGN KEY([ShiftTypeID])
REFERENCES [ref].[ShiftTypes] ([ShiftTypeID])
GO
ALTER TABLE [dialysis].[DialysisSessions] CHECK CONSTRAINT [FK_DialysisSessions_Shift]
GO
ALTER TABLE [dialysis].[DialysisSessions]  WITH CHECK ADD  CONSTRAINT [FK_DialysisSessions_Status] FOREIGN KEY([SessionStatusID])
REFERENCES [ref].[DialysisSessionStatuses] ([SessionStatusID])
GO
ALTER TABLE [dialysis].[DialysisSessions] CHECK CONSTRAINT [FK_DialysisSessions_Status]
GO
ALTER TABLE [dialysis].[MachineUsageLogs]  WITH CHECK ADD  CONSTRAINT [FK_MachineUsageLogs_Machine] FOREIGN KEY([MachineID])
REFERENCES [dialysis].[DialysisMachines] ([MachineID])
GO
ALTER TABLE [dialysis].[MachineUsageLogs] CHECK CONSTRAINT [FK_MachineUsageLogs_Machine]
GO
ALTER TABLE [dialysis].[MachineUsageLogs]  WITH CHECK ADD  CONSTRAINT [FK_MachineUsageLogs_Patient] FOREIGN KEY([PatientID])
REFERENCES [core].[Patients] ([PatientID])
GO
ALTER TABLE [dialysis].[MachineUsageLogs] CHECK CONSTRAINT [FK_MachineUsageLogs_Patient]
GO
ALTER TABLE [dialysis].[MachineUsageLogs]  WITH CHECK ADD  CONSTRAINT [FK_MachineUsageLogs_Session] FOREIGN KEY([DialysisSessionID])
REFERENCES [dialysis].[DialysisSessions] ([DialysisSessionID])
GO
ALTER TABLE [dialysis].[MachineUsageLogs] CHECK CONSTRAINT [FK_MachineUsageLogs_Session]
GO
ALTER TABLE [dialysis].[PatientDailyAttendance]  WITH CHECK ADD  CONSTRAINT [FK_PatientDailyAttendance_Doctor] FOREIGN KEY([DoctorStaffID])
REFERENCES [core].[Staff] ([StaffID])
GO
ALTER TABLE [dialysis].[PatientDailyAttendance] CHECK CONSTRAINT [FK_PatientDailyAttendance_Doctor]
GO
ALTER TABLE [dialysis].[PatientDailyAttendance]  WITH CHECK ADD  CONSTRAINT [FK_PatientDailyAttendance_Group] FOREIGN KEY([TreatmentGroupID])
REFERENCES [dialysis].[TreatmentGroups] ([TreatmentGroupID])
GO
ALTER TABLE [dialysis].[PatientDailyAttendance] CHECK CONSTRAINT [FK_PatientDailyAttendance_Group]
GO
ALTER TABLE [dialysis].[PatientDailyAttendance]  WITH CHECK ADD  CONSTRAINT [FK_PatientDailyAttendance_Patient] FOREIGN KEY([PatientID])
REFERENCES [core].[Patients] ([PatientID])
GO
ALTER TABLE [dialysis].[PatientDailyAttendance] CHECK CONSTRAINT [FK_PatientDailyAttendance_Patient]
GO
ALTER TABLE [dialysis].[PatientDailyAttendance]  WITH CHECK ADD  CONSTRAINT [FK_PatientDailyAttendance_Session] FOREIGN KEY([DialysisSessionID])
REFERENCES [dialysis].[DialysisSessions] ([DialysisSessionID])
GO
ALTER TABLE [dialysis].[PatientDailyAttendance] CHECK CONSTRAINT [FK_PatientDailyAttendance_Session]
GO
ALTER TABLE [dialysis].[PatientTreatmentGroupAssignments]  WITH CHECK ADD  CONSTRAINT [FK_PatientTreatmentGroupAssignments_Group] FOREIGN KEY([TreatmentGroupID])
REFERENCES [dialysis].[TreatmentGroups] ([TreatmentGroupID])
GO
ALTER TABLE [dialysis].[PatientTreatmentGroupAssignments] CHECK CONSTRAINT [FK_PatientTreatmentGroupAssignments_Group]
GO
ALTER TABLE [dialysis].[PatientTreatmentGroupAssignments]  WITH CHECK ADD  CONSTRAINT [FK_PatientTreatmentGroupAssignments_Patient] FOREIGN KEY([PatientID])
REFERENCES [core].[Patients] ([PatientID])
GO
ALTER TABLE [dialysis].[PatientTreatmentGroupAssignments] CHECK CONSTRAINT [FK_PatientTreatmentGroupAssignments_Patient]
GO
ALTER TABLE [dialysis].[PatientTreatmentGroupAssignments]  WITH CHECK ADD  CONSTRAINT [FK_PatientTreatmentGroupAssignments_User] FOREIGN KEY([CreatedByUserID])
REFERENCES [sec].[Users] ([UserID])
GO
ALTER TABLE [dialysis].[PatientTreatmentGroupAssignments] CHECK CONSTRAINT [FK_PatientTreatmentGroupAssignments_User]
GO
ALTER TABLE [dialysis].[PrescriptionMedications]  WITH CHECK ADD  CONSTRAINT [FK_PrescriptionMedications_Prescription] FOREIGN KEY([DialysisPrescriptionID])
REFERENCES [dialysis].[DialysisPrescriptions] ([DialysisPrescriptionID])
GO
ALTER TABLE [dialysis].[PrescriptionMedications] CHECK CONSTRAINT [FK_PrescriptionMedications_Prescription]
GO
ALTER TABLE [dialysis].[PrescriptionMedications]  WITH CHECK ADD  CONSTRAINT [FK_PrescriptionMedications_Route] FOREIGN KEY([RouteID])
REFERENCES [ref].[MedicationRoutes] ([RouteID])
GO
ALTER TABLE [dialysis].[PrescriptionMedications] CHECK CONSTRAINT [FK_PrescriptionMedications_Route]
GO
ALTER TABLE [dialysis].[PrescriptionSymptoms]  WITH CHECK ADD  CONSTRAINT [FK_PrescriptionSymptoms_Prescription] FOREIGN KEY([DialysisPrescriptionID])
REFERENCES [dialysis].[DialysisPrescriptions] ([DialysisPrescriptionID])
GO
ALTER TABLE [dialysis].[PrescriptionSymptoms] CHECK CONSTRAINT [FK_PrescriptionSymptoms_Prescription]
GO
ALTER TABLE [dialysis].[SessionConsumptions]  WITH CHECK ADD  CONSTRAINT [FK_SessionConsumptions_Batch] FOREIGN KEY([InventoryBatchID])
REFERENCES [inventory].[InventoryBatches] ([InventoryBatchID])
GO
ALTER TABLE [dialysis].[SessionConsumptions] CHECK CONSTRAINT [FK_SessionConsumptions_Batch]
GO
ALTER TABLE [dialysis].[SessionConsumptions]  WITH CHECK ADD  CONSTRAINT [FK_SessionConsumptions_Item] FOREIGN KEY([InventoryItemID])
REFERENCES [inventory].[InventoryItems] ([InventoryItemID])
GO
ALTER TABLE [dialysis].[SessionConsumptions] CHECK CONSTRAINT [FK_SessionConsumptions_Item]
GO
ALTER TABLE [dialysis].[SessionConsumptions]  WITH CHECK ADD  CONSTRAINT [FK_SessionConsumptions_RecordedByUser] FOREIGN KEY([RecordedByUserID])
REFERENCES [sec].[Users] ([UserID])
GO
ALTER TABLE [dialysis].[SessionConsumptions] CHECK CONSTRAINT [FK_SessionConsumptions_RecordedByUser]
GO
ALTER TABLE [dialysis].[SessionConsumptions]  WITH CHECK ADD  CONSTRAINT [FK_SessionConsumptions_Session] FOREIGN KEY([DialysisSessionID])
REFERENCES [dialysis].[DialysisSessions] ([DialysisSessionID])
GO
ALTER TABLE [dialysis].[SessionConsumptions] CHECK CONSTRAINT [FK_SessionConsumptions_Session]
GO
ALTER TABLE [dialysis].[SessionEvents]  WITH CHECK ADD  CONSTRAINT [FK_SessionEvents_RecordedByUser] FOREIGN KEY([RecordedByUserID])
REFERENCES [sec].[Users] ([UserID])
GO
ALTER TABLE [dialysis].[SessionEvents] CHECK CONSTRAINT [FK_SessionEvents_RecordedByUser]
GO
ALTER TABLE [dialysis].[SessionEvents]  WITH CHECK ADD  CONSTRAINT [FK_SessionEvents_Session] FOREIGN KEY([DialysisSessionID])
REFERENCES [dialysis].[DialysisSessions] ([DialysisSessionID])
GO
ALTER TABLE [dialysis].[SessionEvents] CHECK CONSTRAINT [FK_SessionEvents_Session]
GO
ALTER TABLE [dialysis].[SessionEvents]  WITH CHECK ADD  CONSTRAINT [FK_SessionEvents_Severity] FOREIGN KEY([EventSeverityID])
REFERENCES [ref].[AlertSeverities] ([AlertSeverityID])
GO
ALTER TABLE [dialysis].[SessionEvents] CHECK CONSTRAINT [FK_SessionEvents_Severity]
GO
ALTER TABLE [dialysis].[SessionMedications]  WITH CHECK ADD  CONSTRAINT [FK_SessionMedications_GivenByUser] FOREIGN KEY([GivenByUserID])
REFERENCES [sec].[Users] ([UserID])
GO
ALTER TABLE [dialysis].[SessionMedications] CHECK CONSTRAINT [FK_SessionMedications_GivenByUser]
GO
ALTER TABLE [dialysis].[SessionMedications]  WITH CHECK ADD  CONSTRAINT [FK_SessionMedications_InventoryBatch] FOREIGN KEY([InventoryBatchID])
REFERENCES [inventory].[InventoryBatches] ([InventoryBatchID])
GO
ALTER TABLE [dialysis].[SessionMedications] CHECK CONSTRAINT [FK_SessionMedications_InventoryBatch]
GO
ALTER TABLE [dialysis].[SessionMedications]  WITH CHECK ADD  CONSTRAINT [FK_SessionMedications_InventoryItem] FOREIGN KEY([InventoryItemID])
REFERENCES [inventory].[InventoryItems] ([InventoryItemID])
GO
ALTER TABLE [dialysis].[SessionMedications] CHECK CONSTRAINT [FK_SessionMedications_InventoryItem]
GO
ALTER TABLE [dialysis].[SessionMedications]  WITH CHECK ADD  CONSTRAINT [FK_SessionMedications_InventoryLocation] FOREIGN KEY([InventoryLocationID])
REFERENCES [inventory].[InventoryLocations] ([InventoryLocationID])
GO
ALTER TABLE [dialysis].[SessionMedications] CHECK CONSTRAINT [FK_SessionMedications_InventoryLocation]
GO
ALTER TABLE [dialysis].[SessionMedications]  WITH CHECK ADD  CONSTRAINT [FK_SessionMedications_Medication] FOREIGN KEY([MedicationID])
REFERENCES [pharmacy].[Medications] ([MedicationID])
GO
ALTER TABLE [dialysis].[SessionMedications] CHECK CONSTRAINT [FK_SessionMedications_Medication]
GO
ALTER TABLE [dialysis].[SessionMedications]  WITH CHECK ADD  CONSTRAINT [FK_SessionMedications_Route] FOREIGN KEY([RouteID])
REFERENCES [ref].[MedicationRoutes] ([RouteID])
GO
ALTER TABLE [dialysis].[SessionMedications] CHECK CONSTRAINT [FK_SessionMedications_Route]
GO
ALTER TABLE [dialysis].[SessionMedications]  WITH CHECK ADD  CONSTRAINT [FK_SessionMedications_Session] FOREIGN KEY([DialysisSessionID])
REFERENCES [dialysis].[DialysisSessions] ([DialysisSessionID])
GO
ALTER TABLE [dialysis].[SessionMedications] CHECK CONSTRAINT [FK_SessionMedications_Session]
GO
ALTER TABLE [dialysis].[SessionMedications]  WITH CHECK ADD  CONSTRAINT [FK_SessionMedications_SessionOrder] FOREIGN KEY([SessionOrderID])
REFERENCES [dialysis].[SessionOrders] ([SessionOrderID])
GO
ALTER TABLE [dialysis].[SessionMedications] CHECK CONSTRAINT [FK_SessionMedications_SessionOrder]
GO
ALTER TABLE [dialysis].[SessionMedications]  WITH CHECK ADD  CONSTRAINT [FK_SessionMedications_StockMovement] FOREIGN KEY([StockMovementID])
REFERENCES [inventory].[StockMovements] ([StockMovementID])
GO
ALTER TABLE [dialysis].[SessionMedications] CHECK CONSTRAINT [FK_SessionMedications_StockMovement]
GO
ALTER TABLE [dialysis].[SessionMedications]  WITH CHECK ADD  CONSTRAINT [FK_SessionMedications_Unit] FOREIGN KEY([UnitID])
REFERENCES [ref].[UnitsOfMeasure] ([UnitID])
GO
ALTER TABLE [dialysis].[SessionMedications] CHECK CONSTRAINT [FK_SessionMedications_Unit]
GO
ALTER TABLE [dialysis].[SessionOrders]  WITH CHECK ADD  CONSTRAINT [FK_SessionOrders_Patient] FOREIGN KEY([PatientID])
REFERENCES [core].[Patients] ([PatientID])
GO
ALTER TABLE [dialysis].[SessionOrders] CHECK CONSTRAINT [FK_SessionOrders_Patient]
GO
ALTER TABLE [dialysis].[SessionOrders]  WITH CHECK ADD  CONSTRAINT [FK_SessionOrders_Session] FOREIGN KEY([DialysisSessionID])
REFERENCES [dialysis].[DialysisSessions] ([DialysisSessionID])
GO
ALTER TABLE [dialysis].[SessionOrders] CHECK CONSTRAINT [FK_SessionOrders_Session]
GO
ALTER TABLE [dialysis].[SessionOrders]  WITH CHECK ADD  CONSTRAINT [FK_SessionOrders_Staff] FOREIGN KEY([RequestedByStaffID])
REFERENCES [core].[Staff] ([StaffID])
GO
ALTER TABLE [dialysis].[SessionOrders] CHECK CONSTRAINT [FK_SessionOrders_Staff]
GO
ALTER TABLE [dialysis].[SessionOrders]  WITH CHECK ADD  CONSTRAINT [FK_SessionOrders_Status] FOREIGN KEY([SessionOrderStatusID])
REFERENCES [ref].[SessionOrderStatuses] ([SessionOrderStatusID])
GO
ALTER TABLE [dialysis].[SessionOrders] CHECK CONSTRAINT [FK_SessionOrders_Status]
GO
ALTER TABLE [dialysis].[SessionOrders]  WITH CHECK ADD  CONSTRAINT [FK_SessionOrders_Type] FOREIGN KEY([SessionOrderTypeID])
REFERENCES [ref].[SessionOrderTypes] ([SessionOrderTypeID])
GO
ALTER TABLE [dialysis].[SessionOrders] CHECK CONSTRAINT [FK_SessionOrders_Type]
GO
ALTER TABLE [dialysis].[SessionOrders]  WITH CHECK ADD  CONSTRAINT [FK_SessionOrders_User] FOREIGN KEY([RequestedByUserID])
REFERENCES [sec].[Users] ([UserID])
GO
ALTER TABLE [dialysis].[SessionOrders] CHECK CONSTRAINT [FK_SessionOrders_User]
GO
ALTER TABLE [dialysis].[SessionReadings]  WITH CHECK ADD  CONSTRAINT [FK_SessionReadings_EnteredByUser] FOREIGN KEY([EnteredByUserID])
REFERENCES [sec].[Users] ([UserID])
GO
ALTER TABLE [dialysis].[SessionReadings] CHECK CONSTRAINT [FK_SessionReadings_EnteredByUser]
GO
ALTER TABLE [dialysis].[SessionReadings]  WITH CHECK ADD  CONSTRAINT [FK_SessionReadings_Session] FOREIGN KEY([DialysisSessionID])
REFERENCES [dialysis].[DialysisSessions] ([DialysisSessionID])
GO
ALTER TABLE [dialysis].[SessionReadings] CHECK CONSTRAINT [FK_SessionReadings_Session]
GO
ALTER TABLE [dialysis].[TreatmentGroups]  WITH CHECK ADD  CONSTRAINT [FK_TreatmentGroups_Doctor] FOREIGN KEY([SupervisingDoctorID])
REFERENCES [core].[Staff] ([StaffID])
GO
ALTER TABLE [dialysis].[TreatmentGroups] CHECK CONSTRAINT [FK_TreatmentGroups_Doctor]
GO
ALTER TABLE [dialysis].[TreatmentGroups]  WITH CHECK ADD  CONSTRAINT [FK_TreatmentGroups_Shift] FOREIGN KEY([ShiftTypeID])
REFERENCES [ref].[ShiftTypes] ([ShiftTypeID])
GO
ALTER TABLE [dialysis].[TreatmentGroups] CHECK CONSTRAINT [FK_TreatmentGroups_Shift]
GO
ALTER TABLE [dialysis].[TreatmentGroups]  WITH CHECK ADD  CONSTRAINT [FK_TreatmentGroups_Unit] FOREIGN KEY([TreatmentUnitID])
REFERENCES [dialysis].[TreatmentUnits] ([TreatmentUnitID])
GO
ALTER TABLE [dialysis].[TreatmentGroups] CHECK CONSTRAINT [FK_TreatmentGroups_Unit]
GO
ALTER TABLE [dialysis].[TreatmentGroups]  WITH CHECK ADD  CONSTRAINT [FK_TreatmentGroups_User] FOREIGN KEY([CreatedByUserID])
REFERENCES [sec].[Users] ([UserID])
GO
ALTER TABLE [dialysis].[TreatmentGroups] CHECK CONSTRAINT [FK_TreatmentGroups_User]
GO
ALTER TABLE [infection].[InfectionIncidents]  WITH CHECK ADD  CONSTRAINT [FK_InfectionIncidents_Machine] FOREIGN KEY([MachineID])
REFERENCES [dialysis].[DialysisMachines] ([MachineID])
GO
ALTER TABLE [infection].[InfectionIncidents] CHECK CONSTRAINT [FK_InfectionIncidents_Machine]
GO
ALTER TABLE [infection].[InfectionIncidents]  WITH CHECK ADD  CONSTRAINT [FK_InfectionIncidents_Patient] FOREIGN KEY([PatientID])
REFERENCES [core].[Patients] ([PatientID])
GO
ALTER TABLE [infection].[InfectionIncidents] CHECK CONSTRAINT [FK_InfectionIncidents_Patient]
GO
ALTER TABLE [infection].[InfectionIncidents]  WITH CHECK ADD  CONSTRAINT [FK_InfectionIncidents_ReportedByUser] FOREIGN KEY([ReportedByUserID])
REFERENCES [sec].[Users] ([UserID])
GO
ALTER TABLE [infection].[InfectionIncidents] CHECK CONSTRAINT [FK_InfectionIncidents_ReportedByUser]
GO
ALTER TABLE [infection].[InfectionIncidents]  WITH CHECK ADD  CONSTRAINT [FK_InfectionIncidents_Room] FOREIGN KEY([RoomID])
REFERENCES [core].[Rooms] ([RoomID])
GO
ALTER TABLE [infection].[InfectionIncidents] CHECK CONSTRAINT [FK_InfectionIncidents_Room]
GO
ALTER TABLE [infection].[InfectionScreenings]  WITH CHECK ADD  CONSTRAINT [FK_InfectionScreenings_EnteredByUser] FOREIGN KEY([EnteredByUserID])
REFERENCES [sec].[Users] ([UserID])
GO
ALTER TABLE [infection].[InfectionScreenings] CHECK CONSTRAINT [FK_InfectionScreenings_EnteredByUser]
GO
ALTER TABLE [infection].[InfectionScreenings]  WITH CHECK ADD  CONSTRAINT [FK_InfectionScreenings_Patient] FOREIGN KEY([PatientID])
REFERENCES [core].[Patients] ([PatientID])
GO
ALTER TABLE [infection].[InfectionScreenings] CHECK CONSTRAINT [FK_InfectionScreenings_Patient]
GO
ALTER TABLE [infection].[PatientInfectionHistory]  WITH CHECK ADD  CONSTRAINT [FK_PatientInfectionHistory_InfectionType] FOREIGN KEY([InfectionTypeID])
REFERENCES [ref].[InfectionTypes] ([InfectionTypeID])
GO
ALTER TABLE [infection].[PatientInfectionHistory] CHECK CONSTRAINT [FK_PatientInfectionHistory_InfectionType]
GO
ALTER TABLE [infection].[PatientInfectionHistory]  WITH CHECK ADD  CONSTRAINT [FK_PatientInfectionHistory_Patient] FOREIGN KEY([PatientID])
REFERENCES [core].[Patients] ([PatientID])
GO
ALTER TABLE [infection].[PatientInfectionHistory] CHECK CONSTRAINT [FK_PatientInfectionHistory_Patient]
GO
ALTER TABLE [infection].[PatientInfectionHistory]  WITH CHECK ADD  CONSTRAINT [FK_PatientInfectionHistory_RecordedByUser] FOREIGN KEY([RecordedByUserID])
REFERENCES [sec].[Users] ([UserID])
GO
ALTER TABLE [infection].[PatientInfectionHistory] CHECK CONSTRAINT [FK_PatientInfectionHistory_RecordedByUser]
GO
ALTER TABLE [inventory].[InventoryBatches]  WITH CHECK ADD  CONSTRAINT [FK_InventoryBatches_Item] FOREIGN KEY([InventoryItemID])
REFERENCES [inventory].[InventoryItems] ([InventoryItemID])
GO
ALTER TABLE [inventory].[InventoryBatches] CHECK CONSTRAINT [FK_InventoryBatches_Item]
GO
ALTER TABLE [inventory].[InventoryCountItems]  WITH CHECK ADD  CONSTRAINT [FK_InventoryCountItems_Batch] FOREIGN KEY([InventoryBatchID])
REFERENCES [inventory].[InventoryBatches] ([InventoryBatchID])
GO
ALTER TABLE [inventory].[InventoryCountItems] CHECK CONSTRAINT [FK_InventoryCountItems_Batch]
GO
ALTER TABLE [inventory].[InventoryCountItems]  WITH CHECK ADD  CONSTRAINT [FK_InventoryCountItems_Count] FOREIGN KEY([InventoryCountID])
REFERENCES [inventory].[InventoryCounts] ([InventoryCountID])
GO
ALTER TABLE [inventory].[InventoryCountItems] CHECK CONSTRAINT [FK_InventoryCountItems_Count]
GO
ALTER TABLE [inventory].[InventoryCountItems]  WITH CHECK ADD  CONSTRAINT [FK_InventoryCountItems_Item] FOREIGN KEY([InventoryItemID])
REFERENCES [inventory].[InventoryItems] ([InventoryItemID])
GO
ALTER TABLE [inventory].[InventoryCountItems] CHECK CONSTRAINT [FK_InventoryCountItems_Item]
GO
ALTER TABLE [inventory].[InventoryCounts]  WITH CHECK ADD  CONSTRAINT [FK_InventoryCounts_Adjustment] FOREIGN KEY([StockAdjustmentVoucherID])
REFERENCES [inventory].[StockAdjustmentVouchers] ([StockAdjustmentVoucherID])
GO
ALTER TABLE [inventory].[InventoryCounts] CHECK CONSTRAINT [FK_InventoryCounts_Adjustment]
GO
ALTER TABLE [inventory].[InventoryCounts]  WITH CHECK ADD  CONSTRAINT [FK_InventoryCounts_Location] FOREIGN KEY([InventoryLocationID])
REFERENCES [inventory].[InventoryLocations] ([InventoryLocationID])
GO
ALTER TABLE [inventory].[InventoryCounts] CHECK CONSTRAINT [FK_InventoryCounts_Location]
GO
ALTER TABLE [inventory].[InventoryItems]  WITH CHECK ADD  CONSTRAINT [FK_InventoryItems_Category] FOREIGN KEY([ItemCategoryID])
REFERENCES [ref].[InventoryItemCategories] ([ItemCategoryID])
GO
ALTER TABLE [inventory].[InventoryItems] CHECK CONSTRAINT [FK_InventoryItems_Category]
GO
ALTER TABLE [inventory].[InventoryItems]  WITH CHECK ADD  CONSTRAINT [FK_InventoryItems_Medication] FOREIGN KEY([MedicationID])
REFERENCES [pharmacy].[Medications] ([MedicationID])
GO
ALTER TABLE [inventory].[InventoryItems] CHECK CONSTRAINT [FK_InventoryItems_Medication]
GO
ALTER TABLE [inventory].[InventoryItems]  WITH CHECK ADD  CONSTRAINT [FK_InventoryItems_Unit] FOREIGN KEY([UnitID])
REFERENCES [ref].[UnitsOfMeasure] ([UnitID])
GO
ALTER TABLE [inventory].[InventoryItems] CHECK CONSTRAINT [FK_InventoryItems_Unit]
GO
ALTER TABLE [inventory].[InventoryLocations]  WITH CHECK ADD  CONSTRAINT [FK_InventoryLocations_Department] FOREIGN KEY([DepartmentID])
REFERENCES [core].[Departments] ([DepartmentID])
GO
ALTER TABLE [inventory].[InventoryLocations] CHECK CONSTRAINT [FK_InventoryLocations_Department]
GO
ALTER TABLE [inventory].[IssueVoucherItems]  WITH CHECK ADD  CONSTRAINT [FK_IssueVoucherItems_Item] FOREIGN KEY([InventoryItemID])
REFERENCES [inventory].[InventoryItems] ([InventoryItemID])
GO
ALTER TABLE [inventory].[IssueVoucherItems] CHECK CONSTRAINT [FK_IssueVoucherItems_Item]
GO
ALTER TABLE [inventory].[IssueVoucherItems]  WITH CHECK ADD  CONSTRAINT [FK_IssueVoucherItems_Voucher] FOREIGN KEY([IssueVoucherID])
REFERENCES [inventory].[IssueVouchers] ([IssueVoucherID])
GO
ALTER TABLE [inventory].[IssueVoucherItems] CHECK CONSTRAINT [FK_IssueVoucherItems_Voucher]
GO
ALTER TABLE [inventory].[IssueVouchers]  WITH CHECK ADD  CONSTRAINT [FK_IssueVouchers_Location] FOREIGN KEY([InventoryLocationID])
REFERENCES [inventory].[InventoryLocations] ([InventoryLocationID])
GO
ALTER TABLE [inventory].[IssueVouchers] CHECK CONSTRAINT [FK_IssueVouchers_Location]
GO
ALTER TABLE [inventory].[IssueVouchers]  WITH CHECK ADD  CONSTRAINT [FK_IssueVouchers_Patient] FOREIGN KEY([PatientID])
REFERENCES [core].[Patients] ([PatientID])
GO
ALTER TABLE [inventory].[IssueVouchers] CHECK CONSTRAINT [FK_IssueVouchers_Patient]
GO
ALTER TABLE [inventory].[IssueVouchers]  WITH CHECK ADD  CONSTRAINT [FK_IssueVouchers_Session] FOREIGN KEY([DialysisSessionID])
REFERENCES [dialysis].[DialysisSessions] ([DialysisSessionID])
GO
ALTER TABLE [inventory].[IssueVouchers] CHECK CONSTRAINT [FK_IssueVouchers_Session]
GO
ALTER TABLE [inventory].[PurchaseReceiptItems]  WITH CHECK ADD  CONSTRAINT [FK_PurchaseReceiptItems_Batch] FOREIGN KEY([InventoryBatchID])
REFERENCES [inventory].[InventoryBatches] ([InventoryBatchID])
GO
ALTER TABLE [inventory].[PurchaseReceiptItems] CHECK CONSTRAINT [FK_PurchaseReceiptItems_Batch]
GO
ALTER TABLE [inventory].[PurchaseReceiptItems]  WITH CHECK ADD  CONSTRAINT [FK_PurchaseReceiptItems_Item] FOREIGN KEY([InventoryItemID])
REFERENCES [inventory].[InventoryItems] ([InventoryItemID])
GO
ALTER TABLE [inventory].[PurchaseReceiptItems] CHECK CONSTRAINT [FK_PurchaseReceiptItems_Item]
GO
ALTER TABLE [inventory].[PurchaseReceiptItems]  WITH CHECK ADD  CONSTRAINT [FK_PurchaseReceiptItems_Receipt] FOREIGN KEY([PurchaseReceiptID])
REFERENCES [inventory].[PurchaseReceipts] ([PurchaseReceiptID])
GO
ALTER TABLE [inventory].[PurchaseReceiptItems] CHECK CONSTRAINT [FK_PurchaseReceiptItems_Receipt]
GO
ALTER TABLE [inventory].[PurchaseReceiptItems]  WITH CHECK ADD  CONSTRAINT [FK_PurchaseReceiptItems_StockMovement] FOREIGN KEY([StockMovementID])
REFERENCES [inventory].[StockMovements] ([StockMovementID])
GO
ALTER TABLE [inventory].[PurchaseReceiptItems] CHECK CONSTRAINT [FK_PurchaseReceiptItems_StockMovement]
GO
ALTER TABLE [inventory].[PurchaseReceipts]  WITH CHECK ADD  CONSTRAINT [FK_PurchaseReceipts_Location] FOREIGN KEY([InventoryLocationID])
REFERENCES [inventory].[InventoryLocations] ([InventoryLocationID])
GO
ALTER TABLE [inventory].[PurchaseReceipts] CHECK CONSTRAINT [FK_PurchaseReceipts_Location]
GO
ALTER TABLE [inventory].[PurchaseReceipts]  WITH CHECK ADD  CONSTRAINT [FK_PurchaseReceipts_ReceivedByUser] FOREIGN KEY([ReceivedByUserID])
REFERENCES [sec].[Users] ([UserID])
GO
ALTER TABLE [inventory].[PurchaseReceipts] CHECK CONSTRAINT [FK_PurchaseReceipts_ReceivedByUser]
GO
ALTER TABLE [inventory].[PurchaseReceipts]  WITH CHECK ADD  CONSTRAINT [FK_PurchaseReceipts_Supplier] FOREIGN KEY([SupplierID])
REFERENCES [inventory].[Suppliers] ([SupplierID])
GO
ALTER TABLE [inventory].[PurchaseReceipts] CHECK CONSTRAINT [FK_PurchaseReceipts_Supplier]
GO
ALTER TABLE [inventory].[ReturnVoucherItems]  WITH CHECK ADD  CONSTRAINT [FK_ReturnVoucherItems_SourceIssueItem] FOREIGN KEY([SourceIssueVoucherItemID])
REFERENCES [inventory].[IssueVoucherItems] ([IssueVoucherItemID])
GO
ALTER TABLE [inventory].[ReturnVoucherItems] CHECK CONSTRAINT [FK_ReturnVoucherItems_SourceIssueItem]
GO
ALTER TABLE [inventory].[ReturnVouchers]  WITH CHECK ADD  CONSTRAINT [FK_ReturnVouchers_SourceIssue] FOREIGN KEY([SourceIssueVoucherID])
REFERENCES [inventory].[IssueVouchers] ([IssueVoucherID])
GO
ALTER TABLE [inventory].[ReturnVouchers] CHECK CONSTRAINT [FK_ReturnVouchers_SourceIssue]
GO
ALTER TABLE [inventory].[StockMovements]  WITH CHECK ADD  CONSTRAINT [FK_StockMovements_Batch] FOREIGN KEY([InventoryBatchID])
REFERENCES [inventory].[InventoryBatches] ([InventoryBatchID])
GO
ALTER TABLE [inventory].[StockMovements] CHECK CONSTRAINT [FK_StockMovements_Batch]
GO
ALTER TABLE [inventory].[StockMovements]  WITH CHECK ADD  CONSTRAINT [FK_StockMovements_CreatedByUser] FOREIGN KEY([CreatedByUserID])
REFERENCES [sec].[Users] ([UserID])
GO
ALTER TABLE [inventory].[StockMovements] CHECK CONSTRAINT [FK_StockMovements_CreatedByUser]
GO
ALTER TABLE [inventory].[StockMovements]  WITH CHECK ADD  CONSTRAINT [FK_StockMovements_IssueVoucher] FOREIGN KEY([IssueVoucherID])
REFERENCES [inventory].[IssueVouchers] ([IssueVoucherID])
GO
ALTER TABLE [inventory].[StockMovements] CHECK CONSTRAINT [FK_StockMovements_IssueVoucher]
GO
ALTER TABLE [inventory].[StockMovements]  WITH CHECK ADD  CONSTRAINT [FK_StockMovements_IssueVoucherItem] FOREIGN KEY([IssueVoucherItemID])
REFERENCES [inventory].[IssueVoucherItems] ([IssueVoucherItemID])
GO
ALTER TABLE [inventory].[StockMovements] CHECK CONSTRAINT [FK_StockMovements_IssueVoucherItem]
GO
ALTER TABLE [inventory].[StockMovements]  WITH CHECK ADD  CONSTRAINT [FK_StockMovements_Item] FOREIGN KEY([InventoryItemID])
REFERENCES [inventory].[InventoryItems] ([InventoryItemID])
GO
ALTER TABLE [inventory].[StockMovements] CHECK CONSTRAINT [FK_StockMovements_Item]
GO
ALTER TABLE [inventory].[StockMovements]  WITH CHECK ADD  CONSTRAINT [FK_StockMovements_Location] FOREIGN KEY([InventoryLocationID])
REFERENCES [inventory].[InventoryLocations] ([InventoryLocationID])
GO
ALTER TABLE [inventory].[StockMovements] CHECK CONSTRAINT [FK_StockMovements_Location]
GO
ALTER TABLE [inventory].[StockMovements]  WITH CHECK ADD  CONSTRAINT [FK_StockMovements_PurchaseReceipt] FOREIGN KEY([PurchaseReceiptID])
REFERENCES [inventory].[PurchaseReceipts] ([PurchaseReceiptID])
GO
ALTER TABLE [inventory].[StockMovements] CHECK CONSTRAINT [FK_StockMovements_PurchaseReceipt]
GO
ALTER TABLE [inventory].[StockMovements]  WITH CHECK ADD  CONSTRAINT [FK_StockMovements_PurchaseReceiptItem] FOREIGN KEY([PurchaseReceiptItemID])
REFERENCES [inventory].[PurchaseReceiptItems] ([PurchaseReceiptItemID])
GO
ALTER TABLE [inventory].[StockMovements] CHECK CONSTRAINT [FK_StockMovements_PurchaseReceiptItem]
GO
ALTER TABLE [inventory].[StockMovements]  WITH CHECK ADD  CONSTRAINT [FK_StockMovements_Supplier] FOREIGN KEY([SupplierID])
REFERENCES [inventory].[Suppliers] ([SupplierID])
GO
ALTER TABLE [inventory].[StockMovements] CHECK CONSTRAINT [FK_StockMovements_Supplier]
GO
ALTER TABLE [lab].[LabOrders]  WITH CHECK ADD  CONSTRAINT [FK_LabOrders_DialysisSession] FOREIGN KEY([DialysisSessionID])
REFERENCES [dialysis].[DialysisSessions] ([DialysisSessionID])
GO
ALTER TABLE [lab].[LabOrders] CHECK CONSTRAINT [FK_LabOrders_DialysisSession]
GO
ALTER TABLE [lab].[LabOrders]  WITH CHECK ADD  CONSTRAINT [FK_LabOrders_Patient] FOREIGN KEY([PatientID])
REFERENCES [core].[Patients] ([PatientID])
GO
ALTER TABLE [lab].[LabOrders] CHECK CONSTRAINT [FK_LabOrders_Patient]
GO
ALTER TABLE [lab].[LabOrders]  WITH CHECK ADD  CONSTRAINT [FK_LabOrders_RequestedByUser] FOREIGN KEY([RequestedByUserID])
REFERENCES [sec].[Users] ([UserID])
GO
ALTER TABLE [lab].[LabOrders] CHECK CONSTRAINT [FK_LabOrders_RequestedByUser]
GO
ALTER TABLE [lab].[LabOrders]  WITH CHECK ADD  CONSTRAINT [FK_LabOrders_SessionOrder] FOREIGN KEY([SessionOrderID])
REFERENCES [dialysis].[SessionOrders] ([SessionOrderID])
GO
ALTER TABLE [lab].[LabOrders] CHECK CONSTRAINT [FK_LabOrders_SessionOrder]
GO
ALTER TABLE [lab].[LabOrders]  WITH CHECK ADD  CONSTRAINT [FK_LabOrders_Staff] FOREIGN KEY([OrderedByStaffID])
REFERENCES [core].[Staff] ([StaffID])
GO
ALTER TABLE [lab].[LabOrders] CHECK CONSTRAINT [FK_LabOrders_Staff]
GO
ALTER TABLE [lab].[LabOrderTests]  WITH CHECK ADD  CONSTRAINT [FK_LabOrderTests_Order] FOREIGN KEY([LabOrderID])
REFERENCES [lab].[LabOrders] ([LabOrderID])
GO
ALTER TABLE [lab].[LabOrderTests] CHECK CONSTRAINT [FK_LabOrderTests_Order]
GO
ALTER TABLE [lab].[LabOrderTests]  WITH CHECK ADD  CONSTRAINT [FK_LabOrderTests_Sample] FOREIGN KEY([LabSampleID])
REFERENCES [lab].[LabSamples] ([LabSampleID])
GO
ALTER TABLE [lab].[LabOrderTests] CHECK CONSTRAINT [FK_LabOrderTests_Sample]
GO
ALTER TABLE [lab].[LabOrderTests]  WITH CHECK ADD  CONSTRAINT [FK_LabOrderTests_SampleType] FOREIGN KEY([SampleTypeID])
REFERENCES [ref].[SampleTypes] ([SampleTypeID])
GO
ALTER TABLE [lab].[LabOrderTests] CHECK CONSTRAINT [FK_LabOrderTests_SampleType]
GO
ALTER TABLE [lab].[LabOrderTests]  WITH CHECK ADD  CONSTRAINT [FK_LabOrderTests_Test] FOREIGN KEY([LabTestID])
REFERENCES [ref].[LabTests] ([LabTestID])
GO
ALTER TABLE [lab].[LabOrderTests] CHECK CONSTRAINT [FK_LabOrderTests_Test]
GO
ALTER TABLE [lab].[LabResultAttachments]  WITH CHECK ADD  CONSTRAINT [FK_LabResultAttachments_Result] FOREIGN KEY([LabResultID])
REFERENCES [lab].[LabResults] ([LabResultID])
GO
ALTER TABLE [lab].[LabResultAttachments] CHECK CONSTRAINT [FK_LabResultAttachments_Result]
GO
ALTER TABLE [lab].[LabResultAttachments]  WITH CHECK ADD  CONSTRAINT [FK_LabResultAttachments_User] FOREIGN KEY([UploadedByUserID])
REFERENCES [sec].[Users] ([UserID])
GO
ALTER TABLE [lab].[LabResultAttachments] CHECK CONSTRAINT [FK_LabResultAttachments_User]
GO
ALTER TABLE [lab].[LabResultComponents]  WITH CHECK ADD  CONSTRAINT [FK_LabResultComponents_Component] FOREIGN KEY([LabTestComponentID])
REFERENCES [ref].[LabTestComponents] ([LabTestComponentID])
GO
ALTER TABLE [lab].[LabResultComponents] CHECK CONSTRAINT [FK_LabResultComponents_Component]
GO
ALTER TABLE [lab].[LabResultComponents]  WITH CHECK ADD  CONSTRAINT [FK_LabResultComponents_OrderTest] FOREIGN KEY([LabOrderTestID])
REFERENCES [lab].[LabOrderTests] ([LabOrderTestID])
GO
ALTER TABLE [lab].[LabResultComponents] CHECK CONSTRAINT [FK_LabResultComponents_OrderTest]
GO
ALTER TABLE [lab].[LabResultComponents]  WITH CHECK ADD  CONSTRAINT [FK_LabResultComponents_Result] FOREIGN KEY([LabResultID])
REFERENCES [lab].[LabResults] ([LabResultID])
GO
ALTER TABLE [lab].[LabResultComponents] CHECK CONSTRAINT [FK_LabResultComponents_Result]
GO
ALTER TABLE [lab].[LabResultComponents]  WITH CHECK ADD  CONSTRAINT [FK_LabResultComponents_User] FOREIGN KEY([EnteredByUserID])
REFERENCES [sec].[Users] ([UserID])
GO
ALTER TABLE [lab].[LabResultComponents] CHECK CONSTRAINT [FK_LabResultComponents_User]
GO
ALTER TABLE [lab].[LabResults]  WITH CHECK ADD  CONSTRAINT [FK_LabResults_DialysisSession] FOREIGN KEY([DialysisSessionID])
REFERENCES [dialysis].[DialysisSessions] ([DialysisSessionID])
GO
ALTER TABLE [lab].[LabResults] CHECK CONSTRAINT [FK_LabResults_DialysisSession]
GO
ALTER TABLE [lab].[LabResults]  WITH CHECK ADD  CONSTRAINT [FK_LabResults_EnteredByUser] FOREIGN KEY([EnteredByUserID])
REFERENCES [sec].[Users] ([UserID])
GO
ALTER TABLE [lab].[LabResults] CHECK CONSTRAINT [FK_LabResults_EnteredByUser]
GO
ALTER TABLE [lab].[LabResults]  WITH CHECK ADD  CONSTRAINT [FK_LabResults_Order] FOREIGN KEY([LabOrderID])
REFERENCES [lab].[LabOrders] ([LabOrderID])
GO
ALTER TABLE [lab].[LabResults] CHECK CONSTRAINT [FK_LabResults_Order]
GO
ALTER TABLE [lab].[LabResults]  WITH CHECK ADD  CONSTRAINT [FK_LabResults_OrderTest] FOREIGN KEY([LabOrderTestID])
REFERENCES [lab].[LabOrderTests] ([LabOrderTestID])
GO
ALTER TABLE [lab].[LabResults] CHECK CONSTRAINT [FK_LabResults_OrderTest]
GO
ALTER TABLE [lab].[LabResults]  WITH CHECK ADD  CONSTRAINT [FK_LabResults_Patient] FOREIGN KEY([PatientID])
REFERENCES [core].[Patients] ([PatientID])
GO
ALTER TABLE [lab].[LabResults] CHECK CONSTRAINT [FK_LabResults_Patient]
GO
ALTER TABLE [lab].[LabResults]  WITH CHECK ADD  CONSTRAINT [FK_LabResults_Sample] FOREIGN KEY([LabSampleID])
REFERENCES [lab].[LabSamples] ([LabSampleID])
GO
ALTER TABLE [lab].[LabResults] CHECK CONSTRAINT [FK_LabResults_Sample]
GO
ALTER TABLE [lab].[LabResults]  WITH CHECK ADD  CONSTRAINT [FK_LabResults_Test] FOREIGN KEY([LabTestID])
REFERENCES [ref].[LabTests] ([LabTestID])
GO
ALTER TABLE [lab].[LabResults] CHECK CONSTRAINT [FK_LabResults_Test]
GO
ALTER TABLE [lab].[LabResults]  WITH CHECK ADD  CONSTRAINT [FK_LabResults_Unit] FOREIGN KEY([ResultUnitID])
REFERENCES [ref].[UnitsOfMeasure] ([UnitID])
GO
ALTER TABLE [lab].[LabResults] CHECK CONSTRAINT [FK_LabResults_Unit]
GO
ALTER TABLE [lab].[LabResults]  WITH CHECK ADD  CONSTRAINT [FK_LabResults_VerifiedStaff] FOREIGN KEY([VerifiedByStaffID])
REFERENCES [core].[Staff] ([StaffID])
GO
ALTER TABLE [lab].[LabResults] CHECK CONSTRAINT [FK_LabResults_VerifiedStaff]
GO
ALTER TABLE [lab].[LabSamples]  WITH CHECK ADD  CONSTRAINT [FK_LabSamples_CollectedByUser] FOREIGN KEY([CollectedByUserID])
REFERENCES [sec].[Users] ([UserID])
GO
ALTER TABLE [lab].[LabSamples] CHECK CONSTRAINT [FK_LabSamples_CollectedByUser]
GO
ALTER TABLE [lab].[LabSamples]  WITH CHECK ADD  CONSTRAINT [FK_LabSamples_CreatedByUser] FOREIGN KEY([CreatedByUserID])
REFERENCES [sec].[Users] ([UserID])
GO
ALTER TABLE [lab].[LabSamples] CHECK CONSTRAINT [FK_LabSamples_CreatedByUser]
GO
ALTER TABLE [lab].[LabSamples]  WITH CHECK ADD  CONSTRAINT [FK_LabSamples_Order] FOREIGN KEY([LabOrderID])
REFERENCES [lab].[LabOrders] ([LabOrderID])
GO
ALTER TABLE [lab].[LabSamples] CHECK CONSTRAINT [FK_LabSamples_Order]
GO
ALTER TABLE [lab].[LabSamples]  WITH CHECK ADD  CONSTRAINT [FK_LabSamples_Patient] FOREIGN KEY([PatientID])
REFERENCES [core].[Patients] ([PatientID])
GO
ALTER TABLE [lab].[LabSamples] CHECK CONSTRAINT [FK_LabSamples_Patient]
GO
ALTER TABLE [lab].[LabSamples]  WITH CHECK ADD  CONSTRAINT [FK_LabSamples_ReceivedByUser] FOREIGN KEY([ReceivedByUserID])
REFERENCES [sec].[Users] ([UserID])
GO
ALTER TABLE [lab].[LabSamples] CHECK CONSTRAINT [FK_LabSamples_ReceivedByUser]
GO
ALTER TABLE [lab].[LabSamples]  WITH CHECK ADD  CONSTRAINT [FK_LabSamples_RejectedByUser] FOREIGN KEY([RejectedByUserID])
REFERENCES [sec].[Users] ([UserID])
GO
ALTER TABLE [lab].[LabSamples] CHECK CONSTRAINT [FK_LabSamples_RejectedByUser]
GO
ALTER TABLE [lab].[LabSamples]  WITH CHECK ADD  CONSTRAINT [FK_LabSamples_SampleType] FOREIGN KEY([SampleTypeID])
REFERENCES [ref].[SampleTypes] ([SampleTypeID])
GO
ALTER TABLE [lab].[LabSamples] CHECK CONSTRAINT [FK_LabSamples_SampleType]
GO
ALTER TABLE [lab].[LabSamples]  WITH CHECK ADD  CONSTRAINT [FK_LabSamples_SentByUser] FOREIGN KEY([SentByUserID])
REFERENCES [sec].[Users] ([UserID])
GO
ALTER TABLE [lab].[LabSamples] CHECK CONSTRAINT [FK_LabSamples_SentByUser]
GO
ALTER TABLE [lab].[LabSamples]  WITH CHECK ADD  CONSTRAINT [FK_LabSamples_Session] FOREIGN KEY([DialysisSessionID])
REFERENCES [dialysis].[DialysisSessions] ([DialysisSessionID])
GO
ALTER TABLE [lab].[LabSamples] CHECK CONSTRAINT [FK_LabSamples_Session]
GO
ALTER TABLE [lab].[LabSamples]  WITH CHECK ADD  CONSTRAINT [FK_LabSamples_Status] FOREIGN KEY([SampleStatusID])
REFERENCES [ref].[LabSampleStatuses] ([SampleStatusID])
GO
ALTER TABLE [lab].[LabSamples] CHECK CONSTRAINT [FK_LabSamples_Status]
GO
ALTER TABLE [ops].[BackupRuns]  WITH CHECK ADD  CONSTRAINT [FK_BackupRuns_Job] FOREIGN KEY([BackupJobID])
REFERENCES [ops].[BackupJobs] ([BackupJobID])
GO
ALTER TABLE [ops].[BackupRuns] CHECK CONSTRAINT [FK_BackupRuns_Job]
GO
ALTER TABLE [ops].[BackupRuns]  WITH CHECK ADD  CONSTRAINT [FK_BackupRuns_TriggeredByUser] FOREIGN KEY([TriggeredByUserID])
REFERENCES [sec].[Users] ([UserID])
GO
ALTER TABLE [ops].[BackupRuns] CHECK CONSTRAINT [FK_BackupRuns_TriggeredByUser]
GO
ALTER TABLE [ops].[MachineMaintenance]  WITH CHECK ADD  CONSTRAINT [FK_MachineMaintenance_CreatedByUser] FOREIGN KEY([CreatedByUserID])
REFERENCES [sec].[Users] ([UserID])
GO
ALTER TABLE [ops].[MachineMaintenance] CHECK CONSTRAINT [FK_MachineMaintenance_CreatedByUser]
GO
ALTER TABLE [ops].[MachineMaintenance]  WITH CHECK ADD  CONSTRAINT [FK_MachineMaintenance_Machine] FOREIGN KEY([MachineID])
REFERENCES [dialysis].[DialysisMachines] ([MachineID])
GO
ALTER TABLE [ops].[MachineMaintenance] CHECK CONSTRAINT [FK_MachineMaintenance_Machine]
GO
ALTER TABLE [ops].[MachineMaintenance]  WITH CHECK ADD  CONSTRAINT [FK_MachineMaintenance_Plan] FOREIGN KEY([MaintenancePlanID])
REFERENCES [ops].[MaintenancePlans] ([MaintenancePlanID])
GO
ALTER TABLE [ops].[MachineMaintenance] CHECK CONSTRAINT [FK_MachineMaintenance_Plan]
GO
ALTER TABLE [ops].[MaintenancePlans]  WITH CHECK ADD  CONSTRAINT [FK_MaintenancePlans_Machine] FOREIGN KEY([MachineID])
REFERENCES [dialysis].[DialysisMachines] ([MachineID])
GO
ALTER TABLE [ops].[MaintenancePlans] CHECK CONSTRAINT [FK_MaintenancePlans_Machine]
GO
ALTER TABLE [ops].[StaffAttendance]  WITH CHECK ADD  CONSTRAINT [FK_StaffAttendance_Shift] FOREIGN KEY([ShiftTypeID])
REFERENCES [ref].[ShiftTypes] ([ShiftTypeID])
GO
ALTER TABLE [ops].[StaffAttendance] CHECK CONSTRAINT [FK_StaffAttendance_Shift]
GO
ALTER TABLE [ops].[StaffAttendance]  WITH CHECK ADD  CONSTRAINT [FK_StaffAttendance_Staff] FOREIGN KEY([StaffID])
REFERENCES [core].[Staff] ([StaffID])
GO
ALTER TABLE [ops].[StaffAttendance] CHECK CONSTRAINT [FK_StaffAttendance_Staff]
GO
ALTER TABLE [pharmacy].[MedicationDispensing]  WITH CHECK ADD  CONSTRAINT [FK_MedicationDispensing_Batch] FOREIGN KEY([InventoryBatchID])
REFERENCES [inventory].[InventoryBatches] ([InventoryBatchID])
GO
ALTER TABLE [pharmacy].[MedicationDispensing] CHECK CONSTRAINT [FK_MedicationDispensing_Batch]
GO
ALTER TABLE [pharmacy].[MedicationDispensing]  WITH CHECK ADD  CONSTRAINT [FK_MedicationDispensing_Medication] FOREIGN KEY([MedicationID])
REFERENCES [pharmacy].[Medications] ([MedicationID])
GO
ALTER TABLE [pharmacy].[MedicationDispensing] CHECK CONSTRAINT [FK_MedicationDispensing_Medication]
GO
ALTER TABLE [pharmacy].[MedicationDispensing]  WITH CHECK ADD  CONSTRAINT [FK_MedicationDispensing_Patient] FOREIGN KEY([PatientID])
REFERENCES [core].[Patients] ([PatientID])
GO
ALTER TABLE [pharmacy].[MedicationDispensing] CHECK CONSTRAINT [FK_MedicationDispensing_Patient]
GO
ALTER TABLE [pharmacy].[MedicationDispensing]  WITH CHECK ADD  CONSTRAINT [FK_MedicationDispensing_Route] FOREIGN KEY([RouteID])
REFERENCES [ref].[MedicationRoutes] ([RouteID])
GO
ALTER TABLE [pharmacy].[MedicationDispensing] CHECK CONSTRAINT [FK_MedicationDispensing_Route]
GO
ALTER TABLE [pharmacy].[Medications]  WITH CHECK ADD  CONSTRAINT [FK_Medications_Unit] FOREIGN KEY([DefaultUnitID])
REFERENCES [ref].[UnitsOfMeasure] ([UnitID])
GO
ALTER TABLE [pharmacy].[Medications] CHECK CONSTRAINT [FK_Medications_Unit]
GO
ALTER TABLE [pharmacy].[MonthlyMedicationBagEvents]  WITH CHECK ADD  CONSTRAINT [FK_MonthlyMedicationBagEvents_Bag] FOREIGN KEY([MedicationBagID])
REFERENCES [pharmacy].[MonthlyMedicationBags] ([MedicationBagID])
GO
ALTER TABLE [pharmacy].[MonthlyMedicationBagEvents] CHECK CONSTRAINT [FK_MonthlyMedicationBagEvents_Bag]
GO
ALTER TABLE [pharmacy].[MonthlyMedicationBagEvents]  WITH CHECK ADD  CONSTRAINT [FK_MonthlyMedicationBagEvents_User] FOREIGN KEY([EventByUserID])
REFERENCES [sec].[Users] ([UserID])
GO
ALTER TABLE [pharmacy].[MonthlyMedicationBagEvents] CHECK CONSTRAINT [FK_MonthlyMedicationBagEvents_User]
GO
ALTER TABLE [pharmacy].[MonthlyMedicationBagItems]  WITH CHECK ADD  CONSTRAINT [FK_MonthlyMedicationBagItems_Bag] FOREIGN KEY([MedicationBagID])
REFERENCES [pharmacy].[MonthlyMedicationBags] ([MedicationBagID])
GO
ALTER TABLE [pharmacy].[MonthlyMedicationBagItems] CHECK CONSTRAINT [FK_MonthlyMedicationBagItems_Bag]
GO
ALTER TABLE [pharmacy].[MonthlyMedicationBagItems]  WITH CHECK ADD  CONSTRAINT [FK_MonthlyMedicationBagItems_Batch] FOREIGN KEY([InventoryBatchID])
REFERENCES [inventory].[InventoryBatches] ([InventoryBatchID])
GO
ALTER TABLE [pharmacy].[MonthlyMedicationBagItems] CHECK CONSTRAINT [FK_MonthlyMedicationBagItems_Batch]
GO
ALTER TABLE [pharmacy].[MonthlyMedicationBagItems]  WITH CHECK ADD  CONSTRAINT [FK_MonthlyMedicationBagItems_Item] FOREIGN KEY([InventoryItemID])
REFERENCES [inventory].[InventoryItems] ([InventoryItemID])
GO
ALTER TABLE [pharmacy].[MonthlyMedicationBagItems] CHECK CONSTRAINT [FK_MonthlyMedicationBagItems_Item]
GO
ALTER TABLE [pharmacy].[MonthlyMedicationBagItems]  WITH CHECK ADD  CONSTRAINT [FK_MonthlyMedicationBagItems_Location] FOREIGN KEY([InventoryLocationID])
REFERENCES [inventory].[InventoryLocations] ([InventoryLocationID])
GO
ALTER TABLE [pharmacy].[MonthlyMedicationBagItems] CHECK CONSTRAINT [FK_MonthlyMedicationBagItems_Location]
GO
ALTER TABLE [pharmacy].[MonthlyMedicationBagItems]  WITH CHECK ADD  CONSTRAINT [FK_MonthlyMedicationBagItems_Medication] FOREIGN KEY([MedicationID])
REFERENCES [pharmacy].[Medications] ([MedicationID])
GO
ALTER TABLE [pharmacy].[MonthlyMedicationBagItems] CHECK CONSTRAINT [FK_MonthlyMedicationBagItems_Medication]
GO
ALTER TABLE [pharmacy].[MonthlyMedicationBagItems]  WITH CHECK ADD  CONSTRAINT [FK_MonthlyMedicationBagItems_Route] FOREIGN KEY([RouteID])
REFERENCES [ref].[MedicationRoutes] ([RouteID])
GO
ALTER TABLE [pharmacy].[MonthlyMedicationBagItems] CHECK CONSTRAINT [FK_MonthlyMedicationBagItems_Route]
GO
ALTER TABLE [pharmacy].[MonthlyMedicationBagItems]  WITH CHECK ADD  CONSTRAINT [FK_MonthlyMedicationBagItems_StockMovement] FOREIGN KEY([StockMovementID])
REFERENCES [inventory].[StockMovements] ([StockMovementID])
GO
ALTER TABLE [pharmacy].[MonthlyMedicationBagItems] CHECK CONSTRAINT [FK_MonthlyMedicationBagItems_StockMovement]
GO
ALTER TABLE [pharmacy].[MonthlyMedicationBagItems]  WITH CHECK ADD  CONSTRAINT [FK_MonthlyMedicationBagItems_Unit] FOREIGN KEY([UnitID])
REFERENCES [ref].[UnitsOfMeasure] ([UnitID])
GO
ALTER TABLE [pharmacy].[MonthlyMedicationBagItems] CHECK CONSTRAINT [FK_MonthlyMedicationBagItems_Unit]
GO
ALTER TABLE [pharmacy].[MonthlyMedicationBags]  WITH CHECK ADD  CONSTRAINT [FK_MonthlyMedicationBags_ApprovedBy] FOREIGN KEY([ApprovedByStaffID])
REFERENCES [core].[Staff] ([StaffID])
GO
ALTER TABLE [pharmacy].[MonthlyMedicationBags] CHECK CONSTRAINT [FK_MonthlyMedicationBags_ApprovedBy]
GO
ALTER TABLE [pharmacy].[MonthlyMedicationBags]  WITH CHECK ADD  CONSTRAINT [FK_MonthlyMedicationBags_CreatedBy] FOREIGN KEY([CreatedByUserID])
REFERENCES [sec].[Users] ([UserID])
GO
ALTER TABLE [pharmacy].[MonthlyMedicationBags] CHECK CONSTRAINT [FK_MonthlyMedicationBags_CreatedBy]
GO
ALTER TABLE [pharmacy].[MonthlyMedicationBags]  WITH CHECK ADD  CONSTRAINT [FK_MonthlyMedicationBags_DispensedBy] FOREIGN KEY([DispensedByUserID])
REFERENCES [sec].[Users] ([UserID])
GO
ALTER TABLE [pharmacy].[MonthlyMedicationBags] CHECK CONSTRAINT [FK_MonthlyMedicationBags_DispensedBy]
GO
ALTER TABLE [pharmacy].[MonthlyMedicationBags]  WITH CHECK ADD  CONSTRAINT [FK_MonthlyMedicationBags_Patient] FOREIGN KEY([PatientID])
REFERENCES [core].[Patients] ([PatientID])
GO
ALTER TABLE [pharmacy].[MonthlyMedicationBags] CHECK CONSTRAINT [FK_MonthlyMedicationBags_Patient]
GO
ALTER TABLE [pharmacy].[MonthlyMedicationBags]  WITH CHECK ADD  CONSTRAINT [FK_MonthlyMedicationBags_PreparedBy] FOREIGN KEY([PreparedByUserID])
REFERENCES [sec].[Users] ([UserID])
GO
ALTER TABLE [pharmacy].[MonthlyMedicationBags] CHECK CONSTRAINT [FK_MonthlyMedicationBags_PreparedBy]
GO
ALTER TABLE [pharmacy].[MonthlyMedicationBags]  WITH CHECK ADD  CONSTRAINT [FK_MonthlyMedicationBags_PrescribedBy] FOREIGN KEY([PrescribedByStaffID])
REFERENCES [core].[Staff] ([StaffID])
GO
ALTER TABLE [pharmacy].[MonthlyMedicationBags] CHECK CONSTRAINT [FK_MonthlyMedicationBags_PrescribedBy]
GO
ALTER TABLE [pharmacy].[MonthlyMedicationBags]  WITH CHECK ADD  CONSTRAINT [FK_MonthlyMedicationBags_Status] FOREIGN KEY([MedicationBagStatusID])
REFERENCES [ref].[MedicationBagStatuses] ([MedicationBagStatusID])
GO
ALTER TABLE [pharmacy].[MonthlyMedicationBags] CHECK CONSTRAINT [FK_MonthlyMedicationBags_Status]
GO
ALTER TABLE [pharmacy].[PrescriptionItems]  WITH CHECK ADD  CONSTRAINT [FK_PrescriptionItems_Item] FOREIGN KEY([InventoryItemID])
REFERENCES [inventory].[InventoryItems] ([InventoryItemID])
GO
ALTER TABLE [pharmacy].[PrescriptionItems] CHECK CONSTRAINT [FK_PrescriptionItems_Item]
GO
ALTER TABLE [pharmacy].[PrescriptionItems]  WITH CHECK ADD  CONSTRAINT [FK_PrescriptionItems_Rx] FOREIGN KEY([PrescriptionID])
REFERENCES [pharmacy].[Prescriptions] ([PrescriptionID])
GO
ALTER TABLE [pharmacy].[PrescriptionItems] CHECK CONSTRAINT [FK_PrescriptionItems_Rx]
GO
ALTER TABLE [pharmacy].[Prescriptions]  WITH CHECK ADD  CONSTRAINT [FK_Prescriptions_Doctor] FOREIGN KEY([DoctorStaffID])
REFERENCES [core].[Staff] ([StaffID])
GO
ALTER TABLE [pharmacy].[Prescriptions] CHECK CONSTRAINT [FK_Prescriptions_Doctor]
GO
ALTER TABLE [pharmacy].[Prescriptions]  WITH CHECK ADD  CONSTRAINT [FK_Prescriptions_Issue] FOREIGN KEY([IssueVoucherID])
REFERENCES [inventory].[IssueVouchers] ([IssueVoucherID])
GO
ALTER TABLE [pharmacy].[Prescriptions] CHECK CONSTRAINT [FK_Prescriptions_Issue]
GO
ALTER TABLE [pharmacy].[Prescriptions]  WITH CHECK ADD  CONSTRAINT [FK_Prescriptions_Patient] FOREIGN KEY([PatientID])
REFERENCES [core].[Patients] ([PatientID])
GO
ALTER TABLE [pharmacy].[Prescriptions] CHECK CONSTRAINT [FK_Prescriptions_Patient]
GO
ALTER TABLE [radiology].[RadiologyOrderExams]  WITH CHECK ADD  CONSTRAINT [FK_RadiologyOrderExams_ExamType] FOREIGN KEY([RadiologyExamTypeID])
REFERENCES [ref].[RadiologyExamTypes] ([RadiologyExamTypeID])
GO
ALTER TABLE [radiology].[RadiologyOrderExams] CHECK CONSTRAINT [FK_RadiologyOrderExams_ExamType]
GO
ALTER TABLE [radiology].[RadiologyOrderExams]  WITH CHECK ADD  CONSTRAINT [FK_RadiologyOrderExams_Order] FOREIGN KEY([RadiologyOrderID])
REFERENCES [radiology].[RadiologyOrders] ([RadiologyOrderID])
GO
ALTER TABLE [radiology].[RadiologyOrderExams] CHECK CONSTRAINT [FK_RadiologyOrderExams_Order]
GO
ALTER TABLE [radiology].[RadiologyOrders]  WITH CHECK ADD  CONSTRAINT [FK_RadiologyOrders_DialysisSession] FOREIGN KEY([DialysisSessionID])
REFERENCES [dialysis].[DialysisSessions] ([DialysisSessionID])
GO
ALTER TABLE [radiology].[RadiologyOrders] CHECK CONSTRAINT [FK_RadiologyOrders_DialysisSession]
GO
ALTER TABLE [radiology].[RadiologyOrders]  WITH CHECK ADD  CONSTRAINT [FK_RadiologyOrders_Patient] FOREIGN KEY([PatientID])
REFERENCES [core].[Patients] ([PatientID])
GO
ALTER TABLE [radiology].[RadiologyOrders] CHECK CONSTRAINT [FK_RadiologyOrders_Patient]
GO
ALTER TABLE [radiology].[RadiologyOrders]  WITH CHECK ADD  CONSTRAINT [FK_RadiologyOrders_SessionOrder] FOREIGN KEY([SessionOrderID])
REFERENCES [dialysis].[SessionOrders] ([SessionOrderID])
GO
ALTER TABLE [radiology].[RadiologyOrders] CHECK CONSTRAINT [FK_RadiologyOrders_SessionOrder]
GO
ALTER TABLE [radiology].[RadiologyOrders]  WITH CHECK ADD  CONSTRAINT [FK_RadiologyOrders_Staff] FOREIGN KEY([OrderedByStaffID])
REFERENCES [core].[Staff] ([StaffID])
GO
ALTER TABLE [radiology].[RadiologyOrders] CHECK CONSTRAINT [FK_RadiologyOrders_Staff]
GO
ALTER TABLE [radiology].[RadiologyOrders]  WITH CHECK ADD  CONSTRAINT [FK_RadiologyOrders_User] FOREIGN KEY([RequestedByUserID])
REFERENCES [sec].[Users] ([UserID])
GO
ALTER TABLE [radiology].[RadiologyOrders] CHECK CONSTRAINT [FK_RadiologyOrders_User]
GO
ALTER TABLE [radiology].[RadiologyResults]  WITH CHECK ADD  CONSTRAINT [FK_RadiologyResults_DialysisSession] FOREIGN KEY([DialysisSessionID])
REFERENCES [dialysis].[DialysisSessions] ([DialysisSessionID])
GO
ALTER TABLE [radiology].[RadiologyResults] CHECK CONSTRAINT [FK_RadiologyResults_DialysisSession]
GO
ALTER TABLE [radiology].[RadiologyResults]  WITH CHECK ADD  CONSTRAINT [FK_RadiologyResults_EnteredByUser] FOREIGN KEY([EnteredByUserID])
REFERENCES [sec].[Users] ([UserID])
GO
ALTER TABLE [radiology].[RadiologyResults] CHECK CONSTRAINT [FK_RadiologyResults_EnteredByUser]
GO
ALTER TABLE [radiology].[RadiologyResults]  WITH CHECK ADD  CONSTRAINT [FK_RadiologyResults_Order] FOREIGN KEY([RadiologyOrderID])
REFERENCES [radiology].[RadiologyOrders] ([RadiologyOrderID])
GO
ALTER TABLE [radiology].[RadiologyResults] CHECK CONSTRAINT [FK_RadiologyResults_Order]
GO
ALTER TABLE [radiology].[RadiologyResults]  WITH CHECK ADD  CONSTRAINT [FK_RadiologyResults_OrderExam] FOREIGN KEY([RadiologyOrderExamID])
REFERENCES [radiology].[RadiologyOrderExams] ([RadiologyOrderExamID])
GO
ALTER TABLE [radiology].[RadiologyResults] CHECK CONSTRAINT [FK_RadiologyResults_OrderExam]
GO
ALTER TABLE [radiology].[RadiologyResults]  WITH CHECK ADD  CONSTRAINT [FK_RadiologyResults_Patient] FOREIGN KEY([PatientID])
REFERENCES [core].[Patients] ([PatientID])
GO
ALTER TABLE [radiology].[RadiologyResults] CHECK CONSTRAINT [FK_RadiologyResults_Patient]
GO
ALTER TABLE [radiology].[RadiologyResults]  WITH CHECK ADD  CONSTRAINT [FK_RadiologyResults_VerifiedByStaff] FOREIGN KEY([VerifiedByStaffID])
REFERENCES [core].[Staff] ([StaffID])
GO
ALTER TABLE [radiology].[RadiologyResults] CHECK CONSTRAINT [FK_RadiologyResults_VerifiedByStaff]
GO
ALTER TABLE [ref].[GeographicRegions]  WITH CHECK ADD  CONSTRAINT [FK_GeographicRegions_Parent] FOREIGN KEY([ParentRegionID])
REFERENCES [ref].[GeographicRegions] ([GeographicRegionID])
GO
ALTER TABLE [ref].[GeographicRegions] CHECK CONSTRAINT [FK_GeographicRegions_Parent]
GO
ALTER TABLE [ref].[LabTestComponents]  WITH CHECK ADD  CONSTRAINT [FK_LabTestComponents_Parent] FOREIGN KEY([ParentLabTestID])
REFERENCES [ref].[LabTests] ([LabTestID])
GO
ALTER TABLE [ref].[LabTestComponents] CHECK CONSTRAINT [FK_LabTestComponents_Parent]
GO
ALTER TABLE [ref].[LabTestComponents]  WITH CHECK ADD  CONSTRAINT [FK_LabTestComponents_Unit] FOREIGN KEY([UnitID])
REFERENCES [ref].[UnitsOfMeasure] ([UnitID])
GO
ALTER TABLE [ref].[LabTestComponents] CHECK CONSTRAINT [FK_LabTestComponents_Unit]
GO
ALTER TABLE [ref].[LabTests]  WITH CHECK ADD  CONSTRAINT [FK_LabTests_Category] FOREIGN KEY([LabTestCategoryID])
REFERENCES [ref].[LabTestCategories] ([LabTestCategoryID])
GO
ALTER TABLE [ref].[LabTests] CHECK CONSTRAINT [FK_LabTests_Category]
GO
ALTER TABLE [ref].[LabTests]  WITH CHECK ADD  CONSTRAINT [FK_LabTests_Unit] FOREIGN KEY([UnitID])
REFERENCES [ref].[UnitsOfMeasure] ([UnitID])
GO
ALTER TABLE [ref].[LabTests] CHECK CONSTRAINT [FK_LabTests_Unit]
GO
ALTER TABLE [ref].[RadiologyExamTypes]  WITH CHECK ADD  CONSTRAINT [FK_RadiologyExamTypes_Category] FOREIGN KEY([RadiologyExamCategoryID])
REFERENCES [ref].[RadiologyExamCategories] ([RadiologyExamCategoryID])
GO
ALTER TABLE [ref].[RadiologyExamTypes] CHECK CONSTRAINT [FK_RadiologyExamTypes_Category]
GO
ALTER TABLE [sec].[LoginAttempts]  WITH CHECK ADD  CONSTRAINT [FK_LoginAttempts_User] FOREIGN KEY([UserID])
REFERENCES [sec].[Users] ([UserID])
GO
ALTER TABLE [sec].[LoginAttempts] CHECK CONSTRAINT [FK_LoginAttempts_User]
GO
ALTER TABLE [sec].[RolePermissions]  WITH CHECK ADD  CONSTRAINT [FK_RolePermissions_Permission] FOREIGN KEY([PermissionID])
REFERENCES [sec].[Permissions] ([PermissionID])
GO
ALTER TABLE [sec].[RolePermissions] CHECK CONSTRAINT [FK_RolePermissions_Permission]
GO
ALTER TABLE [sec].[RolePermissions]  WITH CHECK ADD  CONSTRAINT [FK_RolePermissions_Role] FOREIGN KEY([RoleID])
REFERENCES [sec].[Roles] ([RoleID])
GO
ALTER TABLE [sec].[RolePermissions] CHECK CONSTRAINT [FK_RolePermissions_Role]
GO
ALTER TABLE [sec].[UserPermissions]  WITH CHECK ADD  CONSTRAINT [FK_UserPermissions_AssignedBy] FOREIGN KEY([AssignedByUserID])
REFERENCES [sec].[Users] ([UserID])
GO
ALTER TABLE [sec].[UserPermissions] CHECK CONSTRAINT [FK_UserPermissions_AssignedBy]
GO
ALTER TABLE [sec].[UserPermissions]  WITH CHECK ADD  CONSTRAINT [FK_UserPermissions_Permissions] FOREIGN KEY([PermissionID])
REFERENCES [sec].[Permissions] ([PermissionID])
GO
ALTER TABLE [sec].[UserPermissions] CHECK CONSTRAINT [FK_UserPermissions_Permissions]
GO
ALTER TABLE [sec].[UserPermissions]  WITH CHECK ADD  CONSTRAINT [FK_UserPermissions_Users] FOREIGN KEY([UserID])
REFERENCES [sec].[Users] ([UserID])
GO
ALTER TABLE [sec].[UserPermissions] CHECK CONSTRAINT [FK_UserPermissions_Users]
GO
ALTER TABLE [sec].[UserRoles]  WITH CHECK ADD  CONSTRAINT [FK_UserRoles_AssignedByUser] FOREIGN KEY([AssignedByUserID])
REFERENCES [sec].[Users] ([UserID])
GO
ALTER TABLE [sec].[UserRoles] CHECK CONSTRAINT [FK_UserRoles_AssignedByUser]
GO
ALTER TABLE [sec].[UserRoles]  WITH CHECK ADD  CONSTRAINT [FK_UserRoles_Role] FOREIGN KEY([RoleID])
REFERENCES [sec].[Roles] ([RoleID])
GO
ALTER TABLE [sec].[UserRoles] CHECK CONSTRAINT [FK_UserRoles_Role]
GO
ALTER TABLE [sec].[UserRoles]  WITH CHECK ADD  CONSTRAINT [FK_UserRoles_User] FOREIGN KEY([UserID])
REFERENCES [sec].[Users] ([UserID])
GO
ALTER TABLE [sec].[UserRoles] CHECK CONSTRAINT [FK_UserRoles_User]
GO
ALTER TABLE [sec].[Users]  WITH CHECK ADD  CONSTRAINT [FK_Users_Staff] FOREIGN KEY([StaffID])
REFERENCES [core].[Staff] ([StaffID])
GO
ALTER TABLE [sec].[Users] CHECK CONSTRAINT [FK_Users_Staff]
GO
ALTER TABLE [sec].[UserSessions]  WITH CHECK ADD  CONSTRAINT [FK_UserSessions_User] FOREIGN KEY([UserID])
REFERENCES [sec].[Users] ([UserID])
GO
ALTER TABLE [sec].[UserSessions] CHECK CONSTRAINT [FK_UserSessions_User]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE VIEW inventory.vw_SessionInventoryCost
AS
SELECT
    v.DialysisSessionID,
    v.PatientID,
    v.DoctorStaffID,
    v.TreatmentGroupID,
    SUM(i.Quantity * ISNULL(i.UnitCost, 0)) AS InventoryCost
FROM inventory.IssueVouchers v
INNER JOIN inventory.IssueVoucherItems i ON i.IssueVoucherID = v.IssueVoucherID
WHERE v.DialysisSessionID IS NOT NULL
GROUP BY v.DialysisSessionID, v.PatientID, v.DoctorStaffID, v.TreatmentGroupID;

GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE VIEW dialysis.vw_SessionCostSummary
AS
SELECT
    ds.DialysisSessionID,
    ds.SessionNo,
    ds.PatientID,
    p.FullNameAr AS PatientName,
    p.MedicalRecordNo,
    ds.ResponsibleDoctorID,
    doc.FullNameAr AS DoctorName,
    ds.TreatmentGroupID,
    tg.GroupNameAr,
    ds.MachineID,
    m.MachineCode,
    ds.SessionDate,
    ISNULL(ic.InventoryCost, 0) AS InventoryCost,
    ISNULL(lc.LabCost, 0) AS LabCost,
    ISNULL(COALESCE(ds.MachineCost, m.CostPerSession), 0) AS MachineCost,
    ISNULL(ic.InventoryCost, 0) + ISNULL(lc.LabCost, 0) + ISNULL(COALESCE(ds.MachineCost, m.CostPerSession), 0) AS TotalSessionCost
FROM dialysis.DialysisSessions ds
INNER JOIN core.Patients p ON p.PatientID = ds.PatientID
LEFT JOIN core.Staff doc ON doc.StaffID = ds.ResponsibleDoctorID
LEFT JOIN dialysis.TreatmentGroups tg ON tg.TreatmentGroupID = ds.TreatmentGroupID
LEFT JOIN dialysis.DialysisMachines m ON m.MachineID = ds.MachineID
LEFT JOIN inventory.vw_SessionInventoryCost ic ON ic.DialysisSessionID = ds.DialysisSessionID
LEFT JOIN (
    SELECT o.DialysisSessionID, SUM(ISNULL(lt.UnitCost, 0)) AS LabCost
    FROM lab.LabOrders o
    INNER JOIN lab.LabOrderTests ot ON ot.LabOrderID = o.LabOrderID AND ot.TestStatus <> N'CANCELLED'
    INNER JOIN ref.LabTests lt ON lt.LabTestID = ot.LabTestID
    WHERE o.DialysisSessionID IS NOT NULL AND o.OrderStatus <> N'CANCELLED'
    GROUP BY o.DialysisSessionID
) lc ON lc.DialysisSessionID = ds.DialysisSessionID;

GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE VIEW inventory.vw_CurrentStock
AS
SELECT
    i.InventoryItemID,
    i.ItemCode,
    i.ItemNameAr,
    i.ItemNameEn,
    i.ItemTypeCode,
    c.CategoryNameAr,
    u.UnitNameAr,
    l.InventoryLocationID,
    l.LocationNameAr,
    b.InventoryBatchID,
    b.BatchNo,
    b.LotNo,
    b.ManufacturingDate,
    b.ExpiryDate,
    ISNULL(SUM(sm.QuantityIn - sm.QuantityOut), 0) AS CurrentQty,
    ISNULL(MAX(COALESCE(sm.UnitCost, b.UnitCost, i.LastPurchasePrice)), 0) AS LastUnitCost,
    ISNULL(SUM(sm.QuantityIn - sm.QuantityOut), 0) * ISNULL(MAX(COALESCE(sm.UnitCost, b.UnitCost, i.LastPurchasePrice)), 0) AS StockValue,
    i.MinStockQty,
    i.MaxStockQty,
    i.ReorderPointQty,
    CASE WHEN i.MinStockQty IS NOT NULL AND ISNULL(SUM(sm.QuantityIn - sm.QuantityOut), 0) <= i.MinStockQty THEN 1 ELSE 0 END AS IsLowStock,
    CASE WHEN ISNULL(SUM(sm.QuantityIn - sm.QuantityOut), 0) <= 0 THEN 1 ELSE 0 END AS IsOutOfStock,
    CASE WHEN b.ExpiryDate IS NOT NULL AND b.ExpiryDate < CONVERT(date, GETDATE()) THEN 1 ELSE 0 END AS IsExpired,
    CASE WHEN b.ExpiryDate IS NOT NULL AND b.ExpiryDate >= CONVERT(date, GETDATE()) AND b.ExpiryDate <= DATEADD(day, 90, CONVERT(date, GETDATE())) THEN 1 ELSE 0 END AS IsExpiringSoon
FROM inventory.InventoryItems i
LEFT JOIN ref.InventoryItemCategories c ON c.ItemCategoryID = i.ItemCategoryID
LEFT JOIN ref.UnitsOfMeasure u ON u.UnitID = i.UnitID
LEFT JOIN inventory.StockMovements sm ON sm.InventoryItemID = i.InventoryItemID
LEFT JOIN inventory.InventoryLocations l ON l.InventoryLocationID = sm.InventoryLocationID
LEFT JOIN inventory.InventoryBatches b ON b.InventoryBatchID = sm.InventoryBatchID
WHERE i.IsActive = 1
GROUP BY i.InventoryItemID, i.ItemCode, i.ItemNameAr, i.ItemNameEn, i.ItemTypeCode, c.CategoryNameAr, u.UnitNameAr,
         l.InventoryLocationID, l.LocationNameAr, b.InventoryBatchID, b.BatchNo, b.LotNo, b.ManufacturingDate, b.ExpiryDate,
         i.MinStockQty, i.MaxStockQty, i.ReorderPointQty;

GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO

    CREATE VIEW lab.vwPatientLabTimeline
    AS
    SELECT
        r.LabResultID,
        r.PatientID,
        p.MedicalRecordNo,
        p.FullNameAr AS PatientName,
        r.DialysisSessionID,
        ds.SessionNo,
        ds.SessionDate,
        r.LabOrderID,
        o.LabOrderNo,
        r.LabSampleID,
        s.SampleNo,
        lt.LabTestID,
        lt.TestCode,
        lt.TestNameAr,
        c.CategoryCode,
        c.CategoryNameAr,
        r.ResultDate,
        r.NumericValue,
        r.TextValue,
        u.UnitCode,
        r.IsCritical,
        r.IsAbnormal,
        r.ResultStatus,
        r.InterpretationText,
        r.RecommendationText,
        r.EnteredAt,
        r.VerifiedAt
    FROM lab.LabResults r
    INNER JOIN core.Patients p ON p.PatientID = r.PatientID
    INNER JOIN ref.LabTests lt ON lt.LabTestID = r.LabTestID
    INNER JOIN ref.LabTestCategories c ON c.LabTestCategoryID = lt.LabTestCategoryID
    LEFT JOIN ref.UnitsOfMeasure u ON u.UnitID = r.ResultUnitID
    LEFT JOIN lab.LabOrders o ON o.LabOrderID = r.LabOrderID
    LEFT JOIN lab.LabSamples s ON s.LabSampleID = r.LabSampleID
    LEFT JOIN dialysis.DialysisSessions ds ON ds.DialysisSessionID = r.DialysisSessionID;
    
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO

CREATE VIEW reporting.vw_DailySessions AS
SELECT ds.DialysisSessionID, ds.SessionNo, ds.SessionDate, ds.PlannedStartTime, ds.ActualStartTime, ds.ActualEndTime,
       p.PatientID, p.MedicalRecordNo, p.FullNameAr AS PatientName, p.CityName,
       doc.FullNameAr AS DoctorName, tg.GroupNameAr, sh.ShiftNameAr, st.StatusNameAr AS SessionStatus,
       ast.StatusNameAr AS AttendanceStatus, it.InfectionNameAr, m.MachineCode,
       ds.InventoryCost, ds.LabCost, ds.MachineCost, ds.TotalSessionCost
FROM dialysis.DialysisSessions ds
INNER JOIN core.Patients p ON p.PatientID=ds.PatientID
LEFT JOIN core.Staff doc ON doc.StaffID=ds.ResponsibleDoctorID
LEFT JOIN dialysis.TreatmentGroups tg ON tg.TreatmentGroupID=ds.TreatmentGroupID
LEFT JOIN ref.ShiftTypes sh ON sh.ShiftTypeID=ds.ShiftTypeID
LEFT JOIN ref.DialysisSessionStatuses st ON st.SessionStatusID=ds.SessionStatusID
LEFT JOIN ref.PatientAttendanceStatuses ast ON ast.AttendanceStatusID=ds.AttendanceStatusID
LEFT JOIN ref.InfectionTypes it ON it.InfectionTypeID=ds.InfectionTypeID
LEFT JOIN dialysis.DialysisMachines m ON m.MachineID=ds.MachineID;

GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO

CREATE VIEW reporting.vw_ExecutiveMonthlyKpis AS
SELECT YEAR(GETDATE()) AS KpiYear, MONTH(GETDATE()) AS KpiMonth,
       (SELECT COUNT(*) FROM core.Patients WHERE PatientStatusID IN (1,5,6)) AS ActivePatients,
       (SELECT COUNT(*) FROM dialysis.DialysisSessions WHERE SessionDate >= DATEADD(day,-30,CONVERT(date,GETDATE()))) AS SessionsLast30Days,
       (SELECT COUNT(*) FROM lab.LabResults WHERE IsCritical=1 AND ResultDate >= DATEADD(day,-30,CONVERT(date,GETDATE()))) AS CriticalLabsLast30Days,
       (SELECT COUNT(*) FROM core.Patients WHERE CurrentInfectionTypeID<>1 AND PatientStatusID IN (1,5,6)) AS InfectionPatients,
       (SELECT COUNT(*) FROM dialysis.DialysisMachines WHERE DeviceStatusID NOT IN (1,6)) AS StoppedMachines,
       (SELECT ISNULL(SUM(TotalCost),0) FROM costing.SessionCostBreakdown WHERE SessionDate >= DATEADD(day,-30,CONVERT(date,GETDATE()))) AS SessionCostLast30Days;

GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO

CREATE VIEW reporting.vw_InventoryForecast AS
SELECT i.InventoryItemID, i.ItemCode, i.ItemNameAr, i.ItemTypeCode, c.CategoryNameAr,
       ISNULL(SUM(sm.QuantityIn-sm.QuantityOut),0) AS CurrentQty,
       i.MinStockQty, i.ReorderPointQty,
       CASE WHEN i.MinStockQty IS NOT NULL AND ISNULL(SUM(sm.QuantityIn-sm.QuantityOut),0) <= i.MinStockQty THEN 1 ELSE 0 END AS IsLowStock,
       MAX(b.ExpiryDate) AS LatestExpiryDate,
       MIN(CASE WHEN b.ExpiryDate >= CONVERT(date,GETDATE()) THEN b.ExpiryDate END) AS NearestExpiryDate
FROM inventory.InventoryItems i
LEFT JOIN ref.InventoryItemCategories c ON c.ItemCategoryID=i.ItemCategoryID
LEFT JOIN inventory.StockMovements sm ON sm.InventoryItemID=i.InventoryItemID
LEFT JOIN inventory.InventoryBatches b ON b.InventoryBatchID=sm.InventoryBatchID
GROUP BY i.InventoryItemID, i.ItemCode, i.ItemNameAr, i.ItemTypeCode, c.CategoryNameAr, i.MinStockQty, i.ReorderPointQty;

GO
-- ===== Setup data =====
EXEC sp_MSforeachtable 'ALTER TABLE ? NOCHECK CONSTRAINT ALL';
GO
INSERT [ref].[AlertSeverities] ([AlertSeverityID], [SeverityCode], [SeverityNameAr], [SeverityNameEn], [ColorHex], [SortOrder]) VALUES (1, N'INFO', N'معلومة', N'Info', N'#2563EB', 1)
GO
INSERT [ref].[AlertSeverities] ([AlertSeverityID], [SeverityCode], [SeverityNameAr], [SeverityNameEn], [ColorHex], [SortOrder]) VALUES (2, N'WARNING', N'تنبيه', N'Warning', N'#F59E0B', 2)
GO
INSERT [ref].[AlertSeverities] ([AlertSeverityID], [SeverityCode], [SeverityNameAr], [SeverityNameEn], [ColorHex], [SortOrder]) VALUES (3, N'CRITICAL', N'حرج', N'Critical', N'#EF4444', 3)
GO
INSERT [ref].[AlertSeverities] ([AlertSeverityID], [SeverityCode], [SeverityNameAr], [SeverityNameEn], [ColorHex], [SortOrder]) VALUES (4, N'EMERGENCY', N'طارئ', N'Emergency', N'#7F1D1D', 4)
GO
SET IDENTITY_INSERT [ref].[BloodGroups] ON 

GO
INSERT [ref].[BloodGroups] ([BloodGroupID], [BloodGroupCode], [IsActive]) VALUES (1, N'A+', 1)
GO
INSERT [ref].[BloodGroups] ([BloodGroupID], [BloodGroupCode], [IsActive]) VALUES (2, N'A-', 1)
GO
INSERT [ref].[BloodGroups] ([BloodGroupID], [BloodGroupCode], [IsActive]) VALUES (3, N'B+', 1)
GO
INSERT [ref].[BloodGroups] ([BloodGroupID], [BloodGroupCode], [IsActive]) VALUES (4, N'B-', 1)
GO
INSERT [ref].[BloodGroups] ([BloodGroupID], [BloodGroupCode], [IsActive]) VALUES (5, N'AB+', 1)
GO
INSERT [ref].[BloodGroups] ([BloodGroupID], [BloodGroupCode], [IsActive]) VALUES (6, N'AB-', 1)
GO
INSERT [ref].[BloodGroups] ([BloodGroupID], [BloodGroupCode], [IsActive]) VALUES (7, N'O+', 1)
GO
INSERT [ref].[BloodGroups] ([BloodGroupID], [BloodGroupCode], [IsActive]) VALUES (8, N'O-', 1)
GO
SET IDENTITY_INSERT [ref].[BloodGroups] OFF
GO
SET IDENTITY_INSERT [ref].[Cities] ON 

GO
INSERT [ref].[Cities] ([CityID], [CityCode], [CityNameAr], [CityNameEn], [IsActive]) VALUES (1, N'AJDABIYA', N'اجدابيا', N'Ajdabiya', 1)
GO
SET IDENTITY_INSERT [ref].[Cities] OFF
GO
INSERT [ref].[ContractTypes] ([ContractTypeID], [ContractCode], [ContractNameAr], [ContractNameEn], [IsActive]) VALUES (1, N'APPOINTMENT', N'تعيين', N'Appointment', 1)
GO
INSERT [ref].[ContractTypes] ([ContractTypeID], [ContractCode], [ContractNameAr], [ContractNameEn], [IsActive]) VALUES (2, N'CONTRACT', N'عقد', N'Contract', 1)
GO
INSERT [ref].[ContractTypes] ([ContractTypeID], [ContractCode], [ContractNameAr], [ContractNameEn], [IsActive]) VALUES (3, N'COLLABORATOR', N'متعاون', N'Collaborator', 1)
GO
INSERT [ref].[ContractTypes] ([ContractTypeID], [ContractCode], [ContractNameAr], [ContractNameEn], [IsActive]) VALUES (4, N'TEMPORARY', N'مؤقت', N'Temporary', 1)
GO
INSERT [ref].[ContractTypes] ([ContractTypeID], [ContractCode], [ContractNameAr], [ContractNameEn], [IsActive]) VALUES (5, N'OTHER', N'أخرى', N'Other', 1)
GO
INSERT [ref].[DeviceStatuses] ([DeviceStatusID], [StatusCode], [StatusNameAr], [StatusNameEn], [IsAvailableForDialysis]) VALUES (1, N'AVAILABLE', N'شاغر / صالح للاستخدام', N'Available', 1)
GO
INSERT [ref].[DeviceStatuses] ([DeviceStatusID], [StatusCode], [StatusNameAr], [StatusNameEn], [IsAvailableForDialysis]) VALUES (2, N'IN_USE', N'مشغول', N'Busy', 0)
GO
INSERT [ref].[DeviceStatuses] ([DeviceStatusID], [StatusCode], [StatusNameAr], [StatusNameEn], [IsAvailableForDialysis]) VALUES (3, N'MAINTENANCE', N'تحت الصيانة', N'Under Maintenance', 0)
GO
INSERT [ref].[DeviceStatuses] ([DeviceStatusID], [StatusCode], [StatusNameAr], [StatusNameEn], [IsAvailableForDialysis]) VALUES (4, N'OUT_OF_SERVICE', N'خارج الخدمة', N'Out of Service', 0)
GO
INSERT [ref].[DeviceStatuses] ([DeviceStatusID], [StatusCode], [StatusNameAr], [StatusNameEn], [IsAvailableForDialysis]) VALUES (5, N'INACTIVE', N'غير نشط', N'Inactive', 0)
GO
INSERT [ref].[DialysisSessionStatuses] ([SessionStatusID], [StatusCode], [StatusNameAr], [StatusNameEn], [IsClosed], [IsActive]) VALUES (1, N'PLANNED', N'بانتظار الحضور', N'Waiting Attendance', 0, 1)
GO
INSERT [ref].[DialysisSessionStatuses] ([SessionStatusID], [StatusCode], [StatusNameAr], [StatusNameEn], [IsClosed], [IsActive]) VALUES (2, N'IN_PROGRESS', N'قيد المتابعة', N'Under Monitoring', 0, 1)
GO
INSERT [ref].[DialysisSessionStatuses] ([SessionStatusID], [StatusCode], [StatusNameAr], [StatusNameEn], [IsClosed], [IsActive]) VALUES (3, N'COMPLETED', N'مغلقة', N'Closed', 1, 1)
GO
INSERT [ref].[DialysisSessionStatuses] ([SessionStatusID], [StatusCode], [StatusNameAr], [StatusNameEn], [IsClosed], [IsActive]) VALUES (4, N'CANCELLED', N'ملغاة', N'Cancelled', 1, 1)
GO
INSERT [ref].[DialysisSessionStatuses] ([SessionStatusID], [StatusCode], [StatusNameAr], [StatusNameEn], [IsClosed], [IsActive]) VALUES (5, N'EMERGENCY_STOP', N'إيقاف طارئ', N'Emergency Stop', 1, 1)
GO
INSERT [ref].[DialysisSessionStatuses] ([SessionStatusID], [StatusCode], [StatusNameAr], [StatusNameEn], [IsClosed], [IsActive]) VALUES (6, N'OPEN', N'مفتوحة', N'Open', 0, 1)
GO
INSERT [ref].[DialysisSessionStatuses] ([SessionStatusID], [StatusCode], [StatusNameAr], [StatusNameEn], [IsClosed], [IsActive]) VALUES (7, N'WAITING_DOCTOR_APPROVAL', N'بانتظار اعتماد الطبيب', N'Waiting Doctor Approval', 0, 1)
GO
INSERT [ref].[DialysisSessionStatuses] ([SessionStatusID], [StatusCode], [StatusNameAr], [StatusNameEn], [IsClosed], [IsActive]) VALUES (8, N'APPROVED', N'منتهية', N'Ended', 1, 1)
GO
INSERT [ref].[DialysisSessionStatuses] ([SessionStatusID], [StatusCode], [StatusNameAr], [StatusNameEn], [IsClosed], [IsActive]) VALUES (9, N'ABSENT', N'غياب', N'Absent', 1, 1)
GO
SET IDENTITY_INSERT [ref].[Diseases] ON 

GO
INSERT [ref].[Diseases] ([DiseaseID], [DiseaseCode], [DiseaseNameAr], [DiseaseNameEn], [DiseaseCategory], [IsChronic], [IsActive]) VALUES (1, N'DIABETES', N'السكري', N'Diabetes', N'CHRONIC', 1, 1)
GO
INSERT [ref].[Diseases] ([DiseaseID], [DiseaseCode], [DiseaseNameAr], [DiseaseNameEn], [DiseaseCategory], [IsChronic], [IsActive]) VALUES (2, N'HYPERTENSION', N'ارتفاع ضغط الدم', N'Hypertension', N'CHRONIC', 1, 1)
GO
INSERT [ref].[Diseases] ([DiseaseID], [DiseaseCode], [DiseaseNameAr], [DiseaseNameEn], [DiseaseCategory], [IsChronic], [IsActive]) VALUES (3, N'HEART_DISEASE', N'أمراض القلب', N'Heart Disease', N'CHRONIC', 1, 1)
GO
INSERT [ref].[Diseases] ([DiseaseID], [DiseaseCode], [DiseaseNameAr], [DiseaseNameEn], [DiseaseCategory], [IsChronic], [IsActive]) VALUES (4, N'LIVER_DISEASE', N'أمراض الكبد', N'Liver Disease', N'CHRONIC', 1, 1)
GO
SET IDENTITY_INSERT [ref].[Diseases] OFF
GO
SET IDENTITY_INSERT [ref].[DocumentTypes] ON 

GO
INSERT [ref].[DocumentTypes] ([DocumentTypeID], [DocumentTypeCode], [DocumentTypeNameAr], [DocumentTypeNameEn], [IsMedical], [IsLegal], [IsActive]) VALUES (1, N'MEDICAL_REPORT', N'تقرير طبي', N'Medical Report', 1, 0, 1)
GO
INSERT [ref].[DocumentTypes] ([DocumentTypeID], [DocumentTypeCode], [DocumentTypeNameAr], [DocumentTypeNameEn], [IsMedical], [IsLegal], [IsActive]) VALUES (2, N'LAB_REPORT', N'تقرير معمل', N'Lab Report', 1, 0, 1)
GO
INSERT [ref].[DocumentTypes] ([DocumentTypeID], [DocumentTypeCode], [DocumentTypeNameAr], [DocumentTypeNameEn], [IsMedical], [IsLegal], [IsActive]) VALUES (3, N'RADIOLOGY_REPORT', N'تقرير أشعة', N'Radiology Report', 1, 0, 1)
GO
INSERT [ref].[DocumentTypes] ([DocumentTypeID], [DocumentTypeCode], [DocumentTypeNameAr], [DocumentTypeNameEn], [IsMedical], [IsLegal], [IsActive]) VALUES (4, N'CONSENT', N'موافقة قانونية', N'Consent', 0, 1, 1)
GO
INSERT [ref].[DocumentTypes] ([DocumentTypeID], [DocumentTypeCode], [DocumentTypeNameAr], [DocumentTypeNameEn], [IsMedical], [IsLegal], [IsActive]) VALUES (5, N'IDENTITY', N'إثبات هوية', N'Identity Document', 0, 1, 1)
GO
INSERT [ref].[DocumentTypes] ([DocumentTypeID], [DocumentTypeCode], [DocumentTypeNameAr], [DocumentTypeNameEn], [IsMedical], [IsLegal], [IsActive]) VALUES (6, N'REFERRAL', N'تحويل طبي', N'Referral', 1, 0, 1)
GO
INSERT [ref].[DocumentTypes] ([DocumentTypeID], [DocumentTypeCode], [DocumentTypeNameAr], [DocumentTypeNameEn], [IsMedical], [IsLegal], [IsActive]) VALUES (7, N'OTHER', N'أخرى', N'Other', 0, 0, 1)
GO
SET IDENTITY_INSERT [ref].[DocumentTypes] OFF
GO
INSERT [ref].[Genders] ([GenderID], [GenderCode], [GenderNameAr], [GenderNameEn], [IsActive]) VALUES (1, N'MALE', N'ذكر', N'Male', 1)
GO
INSERT [ref].[Genders] ([GenderID], [GenderCode], [GenderNameAr], [GenderNameEn], [IsActive]) VALUES (2, N'FEMALE', N'أنثى', N'Female', 1)
GO
INSERT [ref].[InfectionTypes] ([InfectionTypeID], [InfectionCode], [InfectionNameAr], [InfectionNameEn], [ColorHex], [RequiresIsolation], [IsActive]) VALUES (1, N'NEGATIVE', N'سلبي', N'Negative', N'#22C55E', 0, 1)
GO
INSERT [ref].[InfectionTypes] ([InfectionTypeID], [InfectionCode], [InfectionNameAr], [InfectionNameEn], [ColorHex], [RequiresIsolation], [IsActive]) VALUES (2, N'HBV_POSITIVE', N'التهاب كبدي B', N'HBV Positive', N'#F59E0B', 1, 1)
GO
INSERT [ref].[InfectionTypes] ([InfectionTypeID], [InfectionCode], [InfectionNameAr], [InfectionNameEn], [ColorHex], [RequiresIsolation], [IsActive]) VALUES (3, N'HCV_POSITIVE', N'التهاب كبدي C', N'HCV Positive', N'#EF4444', 1, 1)
GO
INSERT [ref].[InfectionTypes] ([InfectionTypeID], [InfectionCode], [InfectionNameAr], [InfectionNameEn], [ColorHex], [RequiresIsolation], [IsActive]) VALUES (4, N'HIV_POSITIVE', N'فيروس HIV', N'HIV Positive', N'#7C3AED', 1, 1)
GO
SET IDENTITY_INSERT [ref].[InventoryItemCategories] ON 

GO
INSERT [ref].[InventoryItemCategories] ([ItemCategoryID], [CategoryCode], [CategoryNameAr], [CategoryNameEn], [IsMedication], [IsDialysisConsumable], [IsActive]) VALUES (1, N'MEDICATION', N'أدوية', N'Medication', 1, 0, 1)
GO
INSERT [ref].[InventoryItemCategories] ([ItemCategoryID], [CategoryCode], [CategoryNameAr], [CategoryNameEn], [IsMedication], [IsDialysisConsumable], [IsActive]) VALUES (2, N'DIALYSIS_CONSUMABLE', N'مستهلكات الغسيل', N'Dialysis consumable', 0, 1, 1)
GO
INSERT [ref].[InventoryItemCategories] ([ItemCategoryID], [CategoryCode], [CategoryNameAr], [CategoryNameEn], [IsMedication], [IsDialysisConsumable], [IsActive]) VALUES (3, N'LAB_SUPPLY', N'مستلزمات المختبر', N'Lab supply', 0, 0, 1)
GO
SET IDENTITY_INSERT [ref].[InventoryItemCategories] OFF
GO
INSERT [ref].[LabSampleStatuses] ([SampleStatusID], [StatusCode], [StatusNameAr], [StatusNameEn], [IsFinal], [SortOrder]) VALUES (1, N'REQUESTED', N'مطلوبة', N'Requested', 0, 1)
GO
INSERT [ref].[LabSampleStatuses] ([SampleStatusID], [StatusCode], [StatusNameAr], [StatusNameEn], [IsFinal], [SortOrder]) VALUES (2, N'COLLECTED', N'تم أخذ العينة', N'Collected', 0, 2)
GO
INSERT [ref].[LabSampleStatuses] ([SampleStatusID], [StatusCode], [StatusNameAr], [StatusNameEn], [IsFinal], [SortOrder]) VALUES (3, N'SENT_TO_LAB', N'مرسلة للمعمل', N'Sent to Lab', 0, 3)
GO
INSERT [ref].[LabSampleStatuses] ([SampleStatusID], [StatusCode], [StatusNameAr], [StatusNameEn], [IsFinal], [SortOrder]) VALUES (4, N'RECEIVED_BY_LAB', N'استلمها المعمل', N'Received by Lab', 0, 4)
GO
INSERT [ref].[LabSampleStatuses] ([SampleStatusID], [StatusCode], [StatusNameAr], [StatusNameEn], [IsFinal], [SortOrder]) VALUES (5, N'REJECTED', N'مرفوضة', N'Rejected', 1, 5)
GO
INSERT [ref].[LabSampleStatuses] ([SampleStatusID], [StatusCode], [StatusNameAr], [StatusNameEn], [IsFinal], [SortOrder]) VALUES (6, N'RESULTED', N'تم إدخال النتائج', N'Resulted', 1, 6)
GO
INSERT [ref].[LabSampleStatuses] ([SampleStatusID], [StatusCode], [StatusNameAr], [StatusNameEn], [IsFinal], [SortOrder]) VALUES (7, N'CANCELLED', N'ملغاة', N'Cancelled', 1, 7)
GO
SET IDENTITY_INSERT [ref].[LabTestCategories] ON 

GO
INSERT [ref].[LabTestCategories] ([LabTestCategoryID], [CategoryCode], [CategoryNameAr], [CategoryNameEn], [SortOrder], [IsActive]) VALUES (1, N'KIDNEY_PROFILE', N'وظائف الكلى', N'Kidney Profile', 1, 1)
GO
INSERT [ref].[LabTestCategories] ([LabTestCategoryID], [CategoryCode], [CategoryNameAr], [CategoryNameEn], [SortOrder], [IsActive]) VALUES (2, N'ELECTROLYTES', N'الأملاح', N'Electrolytes', 2, 1)
GO
INSERT [ref].[LabTestCategories] ([LabTestCategoryID], [CategoryCode], [CategoryNameAr], [CategoryNameEn], [SortOrder], [IsActive]) VALUES (3, N'LIVER_FUNCTION', N'وظائف الكبد', N'Liver Function', 3, 1)
GO
INSERT [ref].[LabTestCategories] ([LabTestCategoryID], [CategoryCode], [CategoryNameAr], [CategoryNameEn], [SortOrder], [IsActive]) VALUES (4, N'CBC', N'صورة الدم', N'CBC', 4, 1)
GO
INSERT [ref].[LabTestCategories] ([LabTestCategoryID], [CategoryCode], [CategoryNameAr], [CategoryNameEn], [SortOrder], [IsActive]) VALUES (5, N'INFECTION', N'العدوى', N'Infection', 5, 1)
GO
INSERT [ref].[LabTestCategories] ([LabTestCategoryID], [CategoryCode], [CategoryNameAr], [CategoryNameEn], [SortOrder], [IsActive]) VALUES (6, N'IRON_STUDIES', N'دراسات الحديد', N'Iron Studies', 6, 1)
GO
INSERT [ref].[LabTestCategories] ([LabTestCategoryID], [CategoryCode], [CategoryNameAr], [CategoryNameEn], [SortOrder], [IsActive]) VALUES (7, N'DIABETES_LIPIDS', N'السكر والدهون', N'Diabetes & Lipids', 7, 1)
GO
INSERT [ref].[LabTestCategories] ([LabTestCategoryID], [CategoryCode], [CategoryNameAr], [CategoryNameEn], [SortOrder], [IsActive]) VALUES (8, N'VITAMINS_INFLAMMATION', N'الفيتامينات والالتهاب', N'Vitamins & Inflammation', 8, 1)
GO
SET IDENTITY_INSERT [ref].[LabTestCategories] OFF
GO
SET IDENTITY_INSERT [ref].[LabTestComponents] ON 

GO
INSERT [ref].[LabTestComponents] ([LabTestComponentID], [ParentLabTestID], [ComponentCode], [ComponentNameAr], [ComponentNameEn], [DataType], [UnitID], [NormalLow], [NormalHigh], [CriticalLow], [CriticalHigh], [OptionsText], [SortOrder], [IsRequired], [IsActive]) VALUES (1, 26, N'COLOR', N'Color', NULL, N'OPTION', NULL, NULL, NULL, NULL, NULL, N'Pale Yellow|Yellow|Dark Yellow|Amber|Red|Brown|Other', 10, 1, 1)
GO
INSERT [ref].[LabTestComponents] ([LabTestComponentID], [ParentLabTestID], [ComponentCode], [ComponentNameAr], [ComponentNameEn], [DataType], [UnitID], [NormalLow], [NormalHigh], [CriticalLow], [CriticalHigh], [OptionsText], [SortOrder], [IsRequired], [IsActive]) VALUES (2, 26, N'APPEARANCE', N'Appearance', NULL, N'OPTION', NULL, NULL, NULL, NULL, NULL, N'Clear|Slightly Turbid|Turbid|Cloudy|Bloody', 20, 1, 1)
GO
INSERT [ref].[LabTestComponents] ([LabTestComponentID], [ParentLabTestID], [ComponentCode], [ComponentNameAr], [ComponentNameEn], [DataType], [UnitID], [NormalLow], [NormalHigh], [CriticalLow], [CriticalHigh], [OptionsText], [SortOrder], [IsRequired], [IsActive]) VALUES (3, 26, N'PH', N'Reaction / pH', NULL, N'NUMERIC', NULL, CAST(4.5000 AS Decimal(18, 4)), CAST(8.0000 AS Decimal(18, 4)), NULL, NULL, NULL, 40, 1, 1)
GO
INSERT [ref].[LabTestComponents] ([LabTestComponentID], [ParentLabTestID], [ComponentCode], [ComponentNameAr], [ComponentNameEn], [DataType], [UnitID], [NormalLow], [NormalHigh], [CriticalLow], [CriticalHigh], [OptionsText], [SortOrder], [IsRequired], [IsActive]) VALUES (4, 26, N'PROTEIN', N'Protein / Albumin', NULL, N'OPTION', NULL, NULL, NULL, NULL, NULL, N'Negative|Trace|+|++|+++|++++', 110, 0, 1)
GO
INSERT [ref].[LabTestComponents] ([LabTestComponentID], [ParentLabTestID], [ComponentCode], [ComponentNameAr], [ComponentNameEn], [DataType], [UnitID], [NormalLow], [NormalHigh], [CriticalLow], [CriticalHigh], [OptionsText], [SortOrder], [IsRequired], [IsActive]) VALUES (5, 26, N'SUGAR', N'Glucose / Sugar', NULL, N'OPTION', NULL, NULL, NULL, NULL, NULL, N'Negative|Trace|+|++|+++|++++', 120, 0, 1)
GO
INSERT [ref].[LabTestComponents] ([LabTestComponentID], [ParentLabTestID], [ComponentCode], [ComponentNameAr], [ComponentNameEn], [DataType], [UnitID], [NormalLow], [NormalHigh], [CriticalLow], [CriticalHigh], [OptionsText], [SortOrder], [IsRequired], [IsActive]) VALUES (6, 26, N'RBC', N'RBC', NULL, N'TEXT', NULL, NULL, NULL, NULL, NULL, NULL, 210, 0, 1)
GO
INSERT [ref].[LabTestComponents] ([LabTestComponentID], [ParentLabTestID], [ComponentCode], [ComponentNameAr], [ComponentNameEn], [DataType], [UnitID], [NormalLow], [NormalHigh], [CriticalLow], [CriticalHigh], [OptionsText], [SortOrder], [IsRequired], [IsActive]) VALUES (7, 26, N'WBC', N'Pus Cells / WBC', NULL, N'TEXT', NULL, NULL, NULL, NULL, NULL, NULL, 200, 0, 1)
GO
INSERT [ref].[LabTestComponents] ([LabTestComponentID], [ParentLabTestID], [ComponentCode], [ComponentNameAr], [ComponentNameEn], [DataType], [UnitID], [NormalLow], [NormalHigh], [CriticalLow], [CriticalHigh], [OptionsText], [SortOrder], [IsRequired], [IsActive]) VALUES (8, 26, N'CASTS', N'Casts', NULL, N'TEXT', NULL, NULL, NULL, NULL, NULL, NULL, 230, 0, 1)
GO
INSERT [ref].[LabTestComponents] ([LabTestComponentID], [ParentLabTestID], [ComponentCode], [ComponentNameAr], [ComponentNameEn], [DataType], [UnitID], [NormalLow], [NormalHigh], [CriticalLow], [CriticalHigh], [OptionsText], [SortOrder], [IsRequired], [IsActive]) VALUES (9, 26, N'CRYSTALS', N'Crystals', NULL, N'TEXT', NULL, NULL, NULL, NULL, NULL, NULL, 240, 0, 1)
GO
INSERT [ref].[LabTestComponents] ([LabTestComponentID], [ParentLabTestID], [ComponentCode], [ComponentNameAr], [ComponentNameEn], [DataType], [UnitID], [NormalLow], [NormalHigh], [CriticalLow], [CriticalHigh], [OptionsText], [SortOrder], [IsRequired], [IsActive]) VALUES (10, 26, N'ORGANISM', N'Organism', NULL, N'TEXT', NULL, NULL, NULL, NULL, NULL, NULL, 310, 0, 1)
GO
INSERT [ref].[LabTestComponents] ([LabTestComponentID], [ParentLabTestID], [ComponentCode], [ComponentNameAr], [ComponentNameEn], [DataType], [UnitID], [NormalLow], [NormalHigh], [CriticalLow], [CriticalHigh], [OptionsText], [SortOrder], [IsRequired], [IsActive]) VALUES (11, 26, N'CULTURE_RESULT', N'Culture Result', NULL, N'OPTION', NULL, NULL, NULL, NULL, NULL, N'No Growth|Insignificant Growth|Significant Growth|Mixed Growth|Contaminated Sample', 330, 0, 1)
GO
INSERT [ref].[LabTestComponents] ([LabTestComponentID], [ParentLabTestID], [ComponentCode], [ComponentNameAr], [ComponentNameEn], [DataType], [UnitID], [NormalLow], [NormalHigh], [CriticalLow], [CriticalHigh], [OptionsText], [SortOrder], [IsRequired], [IsActive]) VALUES (12, 26, N'SENSITIVITY', N'Sensitivity', NULL, N'TEXT', NULL, NULL, NULL, NULL, NULL, NULL, 350, 0, 1)
GO
INSERT [ref].[LabTestComponents] ([LabTestComponentID], [ParentLabTestID], [ComponentCode], [ComponentNameAr], [ComponentNameEn], [DataType], [UnitID], [NormalLow], [NormalHigh], [CriticalLow], [CriticalHigh], [OptionsText], [SortOrder], [IsRequired], [IsActive]) VALUES (13, 27, N'SPECIMEN', N'العينة', NULL, N'TEXT', NULL, NULL, NULL, NULL, NULL, NULL, 1, 0, 1)
GO
INSERT [ref].[LabTestComponents] ([LabTestComponentID], [ParentLabTestID], [ComponentCode], [ComponentNameAr], [ComponentNameEn], [DataType], [UnitID], [NormalLow], [NormalHigh], [CriticalLow], [CriticalHigh], [OptionsText], [SortOrder], [IsRequired], [IsActive]) VALUES (14, 27, N'ORGANISM', N'الكائن', NULL, N'TEXT', NULL, NULL, NULL, NULL, NULL, NULL, 2, 0, 1)
GO
INSERT [ref].[LabTestComponents] ([LabTestComponentID], [ParentLabTestID], [ComponentCode], [ComponentNameAr], [ComponentNameEn], [DataType], [UnitID], [NormalLow], [NormalHigh], [CriticalLow], [CriticalHigh], [OptionsText], [SortOrder], [IsRequired], [IsActive]) VALUES (15, 27, N'COLONY_COUNT', N'عدد المستعمرات', N'Colony Count', N'TEXT', NULL, NULL, NULL, NULL, NULL, NULL, 140, 0, 1)
GO
INSERT [ref].[LabTestComponents] ([LabTestComponentID], [ParentLabTestID], [ComponentCode], [ComponentNameAr], [ComponentNameEn], [DataType], [UnitID], [NormalLow], [NormalHigh], [CriticalLow], [CriticalHigh], [OptionsText], [SortOrder], [IsRequired], [IsActive]) VALUES (16, 27, N'SENSITIVITY', N'الحساسية', NULL, N'TEXT', NULL, NULL, NULL, NULL, NULL, NULL, 4, 0, 1)
GO
INSERT [ref].[LabTestComponents] ([LabTestComponentID], [ParentLabTestID], [ComponentCode], [ComponentNameAr], [ComponentNameEn], [DataType], [UnitID], [NormalLow], [NormalHigh], [CriticalLow], [CriticalHigh], [OptionsText], [SortOrder], [IsRequired], [IsActive]) VALUES (17, 27, N'RESISTANCE', N'المقاومة', NULL, N'TEXT', NULL, NULL, NULL, NULL, NULL, NULL, 5, 0, 1)
GO
INSERT [ref].[LabTestComponents] ([LabTestComponentID], [ParentLabTestID], [ComponentCode], [ComponentNameAr], [ComponentNameEn], [DataType], [UnitID], [NormalLow], [NormalHigh], [CriticalLow], [CriticalHigh], [OptionsText], [SortOrder], [IsRequired], [IsActive]) VALUES (18, 27, N'REMARKS', N'ملاحظات', NULL, N'TEXT', NULL, NULL, NULL, NULL, NULL, NULL, 6, 0, 1)
GO
INSERT [ref].[LabTestComponents] ([LabTestComponentID], [ParentLabTestID], [ComponentCode], [ComponentNameAr], [ComponentNameEn], [DataType], [UnitID], [NormalLow], [NormalHigh], [CriticalLow], [CriticalHigh], [OptionsText], [SortOrder], [IsRequired], [IsActive]) VALUES (19, 28, N'PH', N'pH', N'pH', N'NUMERIC', NULL, CAST(7.3500 AS Decimal(18, 4)), CAST(7.4500 AS Decimal(18, 4)), CAST(7.2000 AS Decimal(18, 4)), CAST(7.6000 AS Decimal(18, 4)), NULL, 10, 1, 1)
GO
INSERT [ref].[LabTestComponents] ([LabTestComponentID], [ParentLabTestID], [ComponentCode], [ComponentNameAr], [ComponentNameEn], [DataType], [UnitID], [NormalLow], [NormalHigh], [CriticalLow], [CriticalHigh], [OptionsText], [SortOrder], [IsRequired], [IsActive]) VALUES (20, 28, N'PCO2', N'PCO2', NULL, N'NUMERIC', NULL, NULL, NULL, NULL, NULL, NULL, 2, 0, 1)
GO
INSERT [ref].[LabTestComponents] ([LabTestComponentID], [ParentLabTestID], [ComponentCode], [ComponentNameAr], [ComponentNameEn], [DataType], [UnitID], [NormalLow], [NormalHigh], [CriticalLow], [CriticalHigh], [OptionsText], [SortOrder], [IsRequired], [IsActive]) VALUES (21, 28, N'PO2', N'PO2', NULL, N'NUMERIC', NULL, NULL, NULL, NULL, NULL, NULL, 3, 0, 1)
GO
INSERT [ref].[LabTestComponents] ([LabTestComponentID], [ParentLabTestID], [ComponentCode], [ComponentNameAr], [ComponentNameEn], [DataType], [UnitID], [NormalLow], [NormalHigh], [CriticalLow], [CriticalHigh], [OptionsText], [SortOrder], [IsRequired], [IsActive]) VALUES (22, 28, N'HCO3', N'HCO3', N'HCO3', N'NUMERIC', NULL, CAST(22.0000 AS Decimal(18, 4)), CAST(26.0000 AS Decimal(18, 4)), CAST(10.0000 AS Decimal(18, 4)), CAST(40.0000 AS Decimal(18, 4)), NULL, 40, 1, 1)
GO
INSERT [ref].[LabTestComponents] ([LabTestComponentID], [ParentLabTestID], [ComponentCode], [ComponentNameAr], [ComponentNameEn], [DataType], [UnitID], [NormalLow], [NormalHigh], [CriticalLow], [CriticalHigh], [OptionsText], [SortOrder], [IsRequired], [IsActive]) VALUES (23, 28, N'BE', N'Base Excess', NULL, N'NUMERIC', NULL, NULL, NULL, NULL, NULL, NULL, 5, 0, 1)
GO
INSERT [ref].[LabTestComponents] ([LabTestComponentID], [ParentLabTestID], [ComponentCode], [ComponentNameAr], [ComponentNameEn], [DataType], [UnitID], [NormalLow], [NormalHigh], [CriticalLow], [CriticalHigh], [OptionsText], [SortOrder], [IsRequired], [IsActive]) VALUES (24, 28, N'SAO2', N'SaO2', N'SaO2', N'NUMERIC', NULL, CAST(95.0000 AS Decimal(18, 4)), CAST(100.0000 AS Decimal(18, 4)), CAST(85.0000 AS Decimal(18, 4)), NULL, NULL, 60, 0, 1)
GO
INSERT [ref].[LabTestComponents] ([LabTestComponentID], [ParentLabTestID], [ComponentCode], [ComponentNameAr], [ComponentNameEn], [DataType], [UnitID], [NormalLow], [NormalHigh], [CriticalLow], [CriticalHigh], [OptionsText], [SortOrder], [IsRequired], [IsActive]) VALUES (25, 26, N'AMORPHOUS_DEPOSITS', N'Amorphous Deposits', NULL, N'TEXT', NULL, NULL, NULL, NULL, NULL, NULL, 290, 0, 1)
GO
INSERT [ref].[LabTestComponents] ([LabTestComponentID], [ParentLabTestID], [ComponentCode], [ComponentNameAr], [ComponentNameEn], [DataType], [UnitID], [NormalLow], [NormalHigh], [CriticalLow], [CriticalHigh], [OptionsText], [SortOrder], [IsRequired], [IsActive]) VALUES (26, 26, N'ANTIBIOTIC_TABLE', N'Antibiotic Sensitivity Table', NULL, N'TEXT', NULL, NULL, NULL, NULL, NULL, NULL, 340, 0, 1)
GO
INSERT [ref].[LabTestComponents] ([LabTestComponentID], [ParentLabTestID], [ComponentCode], [ComponentNameAr], [ComponentNameEn], [DataType], [UnitID], [NormalLow], [NormalHigh], [CriticalLow], [CriticalHigh], [OptionsText], [SortOrder], [IsRequired], [IsActive]) VALUES (27, 26, N'BACTERIA', N'Bacteria', NULL, N'OPTION', NULL, NULL, NULL, NULL, NULL, N'Nil|Few|Moderate|Many', 250, 0, 1)
GO
INSERT [ref].[LabTestComponents] ([LabTestComponentID], [ParentLabTestID], [ComponentCode], [ComponentNameAr], [ComponentNameEn], [DataType], [UnitID], [NormalLow], [NormalHigh], [CriticalLow], [CriticalHigh], [OptionsText], [SortOrder], [IsRequired], [IsActive]) VALUES (28, 26, N'BILIRUBIN', N'Bilirubin', NULL, N'OPTION', NULL, NULL, NULL, NULL, NULL, N'Negative|Trace|+|++|+++|++++', 140, 0, 1)
GO
INSERT [ref].[LabTestComponents] ([LabTestComponentID], [ParentLabTestID], [ComponentCode], [ComponentNameAr], [ComponentNameEn], [DataType], [UnitID], [NormalLow], [NormalHigh], [CriticalLow], [CriticalHigh], [OptionsText], [SortOrder], [IsRequired], [IsActive]) VALUES (29, 26, N'BLOOD_HB', N'Blood / Hemoglobin', NULL, N'OPTION', NULL, NULL, NULL, NULL, NULL, N'Negative|Trace|+|++|+++|++++', 150, 0, 1)
GO
INSERT [ref].[LabTestComponents] ([LabTestComponentID], [ParentLabTestID], [ComponentCode], [ComponentNameAr], [ComponentNameEn], [DataType], [UnitID], [NormalLow], [NormalHigh], [CriticalLow], [CriticalHigh], [OptionsText], [SortOrder], [IsRequired], [IsActive]) VALUES (30, 26, N'CLINICAL_INTERPRETATION', N'Clinical Interpretation', NULL, N'TEXT', NULL, NULL, NULL, NULL, NULL, NULL, 400, 0, 1)
GO
INSERT [ref].[LabTestComponents] ([LabTestComponentID], [ParentLabTestID], [ComponentCode], [ComponentNameAr], [ComponentNameEn], [DataType], [UnitID], [NormalLow], [NormalHigh], [CriticalLow], [CriticalHigh], [OptionsText], [SortOrder], [IsRequired], [IsActive]) VALUES (31, 26, N'COLONY_COUNT', N'Colony Count', NULL, N'TEXT', NULL, NULL, NULL, NULL, NULL, NULL, 320, 0, 1)
GO
INSERT [ref].[LabTestComponents] ([LabTestComponentID], [ParentLabTestID], [ComponentCode], [ComponentNameAr], [ComponentNameEn], [DataType], [UnitID], [NormalLow], [NormalHigh], [CriticalLow], [CriticalHigh], [OptionsText], [SortOrder], [IsRequired], [IsActive]) VALUES (32, 26, N'DOCTOR_NOTES', N'Doctor Notes', NULL, N'TEXT', NULL, NULL, NULL, NULL, NULL, NULL, 420, 0, 1)
GO
INSERT [ref].[LabTestComponents] ([LabTestComponentID], [ParentLabTestID], [ComponentCode], [ComponentNameAr], [ComponentNameEn], [DataType], [UnitID], [NormalLow], [NormalHigh], [CriticalLow], [CriticalHigh], [OptionsText], [SortOrder], [IsRequired], [IsActive]) VALUES (33, 26, N'EPITHELIAL_CELLS', N'Epithelial Cells', NULL, N'TEXT', NULL, NULL, NULL, NULL, NULL, NULL, 220, 0, 1)
GO
INSERT [ref].[LabTestComponents] ([LabTestComponentID], [ParentLabTestID], [ComponentCode], [ComponentNameAr], [ComponentNameEn], [DataType], [UnitID], [NormalLow], [NormalHigh], [CriticalLow], [CriticalHigh], [OptionsText], [SortOrder], [IsRequired], [IsActive]) VALUES (34, 26, N'KETONE', N'Ketone Bodies', NULL, N'OPTION', NULL, NULL, NULL, NULL, NULL, N'Negative|Trace|+|++|+++|++++', 130, 0, 1)
GO
INSERT [ref].[LabTestComponents] ([LabTestComponentID], [ParentLabTestID], [ComponentCode], [ComponentNameAr], [ComponentNameEn], [DataType], [UnitID], [NormalLow], [NormalHigh], [CriticalLow], [CriticalHigh], [OptionsText], [SortOrder], [IsRequired], [IsActive]) VALUES (35, 26, N'LAB_TECH_NOTES', N'Lab Technician Notes', NULL, N'TEXT', NULL, NULL, NULL, NULL, NULL, NULL, 410, 0, 1)
GO
INSERT [ref].[LabTestComponents] ([LabTestComponentID], [ParentLabTestID], [ComponentCode], [ComponentNameAr], [ComponentNameEn], [DataType], [UnitID], [NormalLow], [NormalHigh], [CriticalLow], [CriticalHigh], [OptionsText], [SortOrder], [IsRequired], [IsActive]) VALUES (36, 26, N'LEUKOCYTE_ESTERASE', N'Leukocyte Esterase', NULL, N'OPTION', NULL, NULL, NULL, NULL, NULL, N'Negative|Trace|+|++|+++|++++', 170, 0, 1)
GO
INSERT [ref].[LabTestComponents] ([LabTestComponentID], [ParentLabTestID], [ComponentCode], [ComponentNameAr], [ComponentNameEn], [DataType], [UnitID], [NormalLow], [NormalHigh], [CriticalLow], [CriticalHigh], [OptionsText], [SortOrder], [IsRequired], [IsActive]) VALUES (37, 26, N'MUCUS', N'Mucus', NULL, N'OPTION', NULL, NULL, NULL, NULL, NULL, N'Nil|Few|Moderate|Many', 280, 0, 1)
GO
INSERT [ref].[LabTestComponents] ([LabTestComponentID], [ParentLabTestID], [ComponentCode], [ComponentNameAr], [ComponentNameEn], [DataType], [UnitID], [NormalLow], [NormalHigh], [CriticalLow], [CriticalHigh], [OptionsText], [SortOrder], [IsRequired], [IsActive]) VALUES (38, 26, N'NITRITE', N'Nitrite', NULL, N'OPTION', NULL, NULL, NULL, NULL, NULL, N'Negative|Positive', 160, 0, 1)
GO
INSERT [ref].[LabTestComponents] ([LabTestComponentID], [ParentLabTestID], [ComponentCode], [ComponentNameAr], [ComponentNameEn], [DataType], [UnitID], [NormalLow], [NormalHigh], [CriticalLow], [CriticalHigh], [OptionsText], [SortOrder], [IsRequired], [IsActive]) VALUES (39, 26, N'PARASITES', N'Parasites', NULL, N'TEXT', NULL, NULL, NULL, NULL, NULL, NULL, 270, 0, 1)
GO
INSERT [ref].[LabTestComponents] ([LabTestComponentID], [ParentLabTestID], [ComponentCode], [ComponentNameAr], [ComponentNameEn], [DataType], [UnitID], [NormalLow], [NormalHigh], [CriticalLow], [CriticalHigh], [OptionsText], [SortOrder], [IsRequired], [IsActive]) VALUES (40, 26, N'RECOMMENDATIONS', N'Recommendations', NULL, N'TEXT', NULL, NULL, NULL, NULL, NULL, NULL, 430, 0, 1)
GO
INSERT [ref].[LabTestComponents] ([LabTestComponentID], [ParentLabTestID], [ComponentCode], [ComponentNameAr], [ComponentNameEn], [DataType], [UnitID], [NormalLow], [NormalHigh], [CriticalLow], [CriticalHigh], [OptionsText], [SortOrder], [IsRequired], [IsActive]) VALUES (41, 26, N'RESISTANCE', N'Resistance', NULL, N'TEXT', NULL, NULL, NULL, NULL, NULL, NULL, 360, 0, 1)
GO
INSERT [ref].[LabTestComponents] ([LabTestComponentID], [ParentLabTestID], [ComponentCode], [ComponentNameAr], [ComponentNameEn], [DataType], [UnitID], [NormalLow], [NormalHigh], [CriticalLow], [CriticalHigh], [OptionsText], [SortOrder], [IsRequired], [IsActive]) VALUES (42, 26, N'SPECIFIC_GRAVITY', N'Specific Gravity', NULL, N'NUMERIC', NULL, CAST(1.0050 AS Decimal(18, 4)), CAST(1.0300 AS Decimal(18, 4)), NULL, NULL, NULL, 30, 1, 1)
GO
INSERT [ref].[LabTestComponents] ([LabTestComponentID], [ParentLabTestID], [ComponentCode], [ComponentNameAr], [ComponentNameEn], [DataType], [UnitID], [NormalLow], [NormalHigh], [CriticalLow], [CriticalHigh], [OptionsText], [SortOrder], [IsRequired], [IsActive]) VALUES (43, 26, N'YEAST_CELLS', N'Yeast Cells', NULL, N'OPTION', NULL, NULL, NULL, NULL, NULL, N'Nil|Few|Moderate|Many', 260, 0, 1)
GO
INSERT [ref].[LabTestComponents] ([LabTestComponentID], [ParentLabTestID], [ComponentCode], [ComponentNameAr], [ComponentNameEn], [DataType], [UnitID], [NormalLow], [NormalHigh], [CriticalLow], [CriticalHigh], [OptionsText], [SortOrder], [IsRequired], [IsActive]) VALUES (44, 27, N'SPECIMEN_TYPE', N'نوع العينة', N'Specimen Type', N'OPTION', NULL, NULL, NULL, NULL, NULL, N'Urine|Blood|Sputum|Wound Swab|Catheter Tip|Fluid|Other', 10, 1, 1)
GO
INSERT [ref].[LabTestComponents] ([LabTestComponentID], [ParentLabTestID], [ComponentCode], [ComponentNameAr], [ComponentNameEn], [DataType], [UnitID], [NormalLow], [NormalHigh], [CriticalLow], [CriticalHigh], [OptionsText], [SortOrder], [IsRequired], [IsActive]) VALUES (45, 27, N'SAMPLE_DATE', N'تاريخ العينة', N'Sample Date', N'TEXT', NULL, NULL, NULL, NULL, NULL, NULL, 20, 1, 1)
GO
INSERT [ref].[LabTestComponents] ([LabTestComponentID], [ParentLabTestID], [ComponentCode], [ComponentNameAr], [ComponentNameEn], [DataType], [UnitID], [NormalLow], [NormalHigh], [CriticalLow], [CriticalHigh], [OptionsText], [SortOrder], [IsRequired], [IsActive]) VALUES (46, 27, N'COLLECTION_TIME', N'وقت السحب', N'Collection Time', N'TEXT', NULL, NULL, NULL, NULL, NULL, NULL, 30, 0, 1)
GO
INSERT [ref].[LabTestComponents] ([LabTestComponentID], [ParentLabTestID], [ComponentCode], [ComponentNameAr], [ComponentNameEn], [DataType], [UnitID], [NormalLow], [NormalHigh], [CriticalLow], [CriticalHigh], [OptionsText], [SortOrder], [IsRequired], [IsActive]) VALUES (47, 27, N'SAMPLE_SOURCE', N'مصدر العينة', N'Sample Source', N'TEXT', NULL, NULL, NULL, NULL, NULL, NULL, 40, 0, 1)
GO
INSERT [ref].[LabTestComponents] ([LabTestComponentID], [ParentLabTestID], [ComponentCode], [ComponentNameAr], [ComponentNameEn], [DataType], [UnitID], [NormalLow], [NormalHigh], [CriticalLow], [CriticalHigh], [OptionsText], [SortOrder], [IsRequired], [IsActive]) VALUES (48, 27, N'CLINICAL_NOTES', N'ملاحظات سريرية', N'Clinical Notes', N'TEXTAREA', NULL, NULL, NULL, NULL, NULL, NULL, 50, 0, 1)
GO
INSERT [ref].[LabTestComponents] ([LabTestComponentID], [ParentLabTestID], [ComponentCode], [ComponentNameAr], [ComponentNameEn], [DataType], [UnitID], [NormalLow], [NormalHigh], [CriticalLow], [CriticalHigh], [OptionsText], [SortOrder], [IsRequired], [IsActive]) VALUES (49, 27, N'CULTURE_RESULT', N'نتيجة الزراعة', N'Culture Result', N'OPTION', NULL, NULL, NULL, NULL, NULL, N'No Growth|Growth Detected|Mixed Growth|Contaminated Sample', 100, 1, 1)
GO
INSERT [ref].[LabTestComponents] ([LabTestComponentID], [ParentLabTestID], [ComponentCode], [ComponentNameAr], [ComponentNameEn], [DataType], [UnitID], [NormalLow], [NormalHigh], [CriticalLow], [CriticalHigh], [OptionsText], [SortOrder], [IsRequired], [IsActive]) VALUES (50, 27, N'GROWTH_STATUS', N'حالة النمو', N'Growth Status', N'OPTION', NULL, NULL, NULL, NULL, NULL, N'No Growth|Scanty|Light|Moderate|Heavy', 110, 0, 1)
GO
INSERT [ref].[LabTestComponents] ([LabTestComponentID], [ParentLabTestID], [ComponentCode], [ComponentNameAr], [ComponentNameEn], [DataType], [UnitID], [NormalLow], [NormalHigh], [CriticalLow], [CriticalHigh], [OptionsText], [SortOrder], [IsRequired], [IsActive]) VALUES (51, 27, N'ORGANISM_ISOLATED', N'الكائن المعزول', N'Organism Isolated', N'TEXT', NULL, NULL, NULL, NULL, NULL, NULL, 120, 0, 1)
GO
INSERT [ref].[LabTestComponents] ([LabTestComponentID], [ParentLabTestID], [ComponentCode], [ComponentNameAr], [ComponentNameEn], [DataType], [UnitID], [NormalLow], [NormalHigh], [CriticalLow], [CriticalHigh], [OptionsText], [SortOrder], [IsRequired], [IsActive]) VALUES (52, 27, N'ORGANISM_TABLE', N'جدول الكائنات', N'Organisms Table', N'JSON', NULL, NULL, NULL, NULL, NULL, NULL, 130, 0, 1)
GO
INSERT [ref].[LabTestComponents] ([LabTestComponentID], [ParentLabTestID], [ComponentCode], [ComponentNameAr], [ComponentNameEn], [DataType], [UnitID], [NormalLow], [NormalHigh], [CriticalLow], [CriticalHigh], [OptionsText], [SortOrder], [IsRequired], [IsActive]) VALUES (53, 27, N'GRAM_STAIN', N'صبغة جرام', N'Gram Stain', N'TEXT', NULL, NULL, NULL, NULL, NULL, NULL, 150, 0, 1)
GO
INSERT [ref].[LabTestComponents] ([LabTestComponentID], [ParentLabTestID], [ComponentCode], [ComponentNameAr], [ComponentNameEn], [DataType], [UnitID], [NormalLow], [NormalHigh], [CriticalLow], [CriticalHigh], [OptionsText], [SortOrder], [IsRequired], [IsActive]) VALUES (54, 27, N'COMMENTS', N'تعليقات المختبر', N'Comments', N'TEXTAREA', NULL, NULL, NULL, NULL, NULL, NULL, 160, 0, 1)
GO
INSERT [ref].[LabTestComponents] ([LabTestComponentID], [ParentLabTestID], [ComponentCode], [ComponentNameAr], [ComponentNameEn], [DataType], [UnitID], [NormalLow], [NormalHigh], [CriticalLow], [CriticalHigh], [OptionsText], [SortOrder], [IsRequired], [IsActive]) VALUES (55, 27, N'ANTIBIOTIC_TABLE', N'حساسية المضادات', N'Antibiotic Sensitivity Table', N'JSON', NULL, NULL, NULL, NULL, NULL, NULL, 200, 0, 1)
GO
INSERT [ref].[LabTestComponents] ([LabTestComponentID], [ParentLabTestID], [ComponentCode], [ComponentNameAr], [ComponentNameEn], [DataType], [UnitID], [NormalLow], [NormalHigh], [CriticalLow], [CriticalHigh], [OptionsText], [SortOrder], [IsRequired], [IsActive]) VALUES (56, 27, N'CLINICAL_INTERPRETATION', N'التفسير السريري', N'Clinical Interpretation', N'TEXTAREA', NULL, NULL, NULL, NULL, NULL, NULL, 300, 0, 1)
GO
INSERT [ref].[LabTestComponents] ([LabTestComponentID], [ParentLabTestID], [ComponentCode], [ComponentNameAr], [ComponentNameEn], [DataType], [UnitID], [NormalLow], [NormalHigh], [CriticalLow], [CriticalHigh], [OptionsText], [SortOrder], [IsRequired], [IsActive]) VALUES (57, 27, N'RECOMMENDATIONS', N'التوصيات', N'Recommendations', N'TEXTAREA', NULL, NULL, NULL, NULL, NULL, NULL, 310, 0, 1)
GO
INSERT [ref].[LabTestComponents] ([LabTestComponentID], [ParentLabTestID], [ComponentCode], [ComponentNameAr], [ComponentNameEn], [DataType], [UnitID], [NormalLow], [NormalHigh], [CriticalLow], [CriticalHigh], [OptionsText], [SortOrder], [IsRequired], [IsActive]) VALUES (58, 28, N'PACO2', N'PaCO2', N'PaCO2', N'NUMERIC', NULL, CAST(35.0000 AS Decimal(18, 4)), CAST(45.0000 AS Decimal(18, 4)), CAST(20.0000 AS Decimal(18, 4)), CAST(70.0000 AS Decimal(18, 4)), NULL, 20, 1, 1)
GO
INSERT [ref].[LabTestComponents] ([LabTestComponentID], [ParentLabTestID], [ComponentCode], [ComponentNameAr], [ComponentNameEn], [DataType], [UnitID], [NormalLow], [NormalHigh], [CriticalLow], [CriticalHigh], [OptionsText], [SortOrder], [IsRequired], [IsActive]) VALUES (59, 28, N'PAO2', N'PaO2', N'PaO2', N'NUMERIC', NULL, CAST(80.0000 AS Decimal(18, 4)), CAST(100.0000 AS Decimal(18, 4)), CAST(50.0000 AS Decimal(18, 4)), NULL, NULL, 30, 1, 1)
GO
INSERT [ref].[LabTestComponents] ([LabTestComponentID], [ParentLabTestID], [ComponentCode], [ComponentNameAr], [ComponentNameEn], [DataType], [UnitID], [NormalLow], [NormalHigh], [CriticalLow], [CriticalHigh], [OptionsText], [SortOrder], [IsRequired], [IsActive]) VALUES (60, 28, N'BASE_EXCESS', N'BE / Base Excess', N'Base Excess', N'NUMERIC', NULL, CAST(-2.0000 AS Decimal(18, 4)), CAST(2.0000 AS Decimal(18, 4)), CAST(-10.0000 AS Decimal(18, 4)), CAST(10.0000 AS Decimal(18, 4)), NULL, 50, 0, 1)
GO
INSERT [ref].[LabTestComponents] ([LabTestComponentID], [ParentLabTestID], [ComponentCode], [ComponentNameAr], [ComponentNameEn], [DataType], [UnitID], [NormalLow], [NormalHigh], [CriticalLow], [CriticalHigh], [OptionsText], [SortOrder], [IsRequired], [IsActive]) VALUES (61, 28, N'LACTATE', N'Lactate', N'Lactate', N'NUMERIC', NULL, CAST(0.5000 AS Decimal(18, 4)), CAST(2.2000 AS Decimal(18, 4)), NULL, CAST(4.0000 AS Decimal(18, 4)), NULL, 70, 0, 1)
GO
INSERT [ref].[LabTestComponents] ([LabTestComponentID], [ParentLabTestID], [ComponentCode], [ComponentNameAr], [ComponentNameEn], [DataType], [UnitID], [NormalLow], [NormalHigh], [CriticalLow], [CriticalHigh], [OptionsText], [SortOrder], [IsRequired], [IsActive]) VALUES (62, 28, N'NA', N'Na', N'Sodium', N'NUMERIC', NULL, CAST(135.0000 AS Decimal(18, 4)), CAST(145.0000 AS Decimal(18, 4)), CAST(120.0000 AS Decimal(18, 4)), CAST(160.0000 AS Decimal(18, 4)), NULL, 80, 0, 1)
GO
INSERT [ref].[LabTestComponents] ([LabTestComponentID], [ParentLabTestID], [ComponentCode], [ComponentNameAr], [ComponentNameEn], [DataType], [UnitID], [NormalLow], [NormalHigh], [CriticalLow], [CriticalHigh], [OptionsText], [SortOrder], [IsRequired], [IsActive]) VALUES (63, 28, N'K', N'K', N'Potassium', N'NUMERIC', NULL, CAST(3.5000 AS Decimal(18, 4)), CAST(5.1000 AS Decimal(18, 4)), CAST(2.5000 AS Decimal(18, 4)), CAST(6.5000 AS Decimal(18, 4)), NULL, 90, 0, 1)
GO
INSERT [ref].[LabTestComponents] ([LabTestComponentID], [ParentLabTestID], [ComponentCode], [ComponentNameAr], [ComponentNameEn], [DataType], [UnitID], [NormalLow], [NormalHigh], [CriticalLow], [CriticalHigh], [OptionsText], [SortOrder], [IsRequired], [IsActive]) VALUES (64, 28, N'CA', N'Ca', N'Calcium', N'NUMERIC', NULL, CAST(1.1200 AS Decimal(18, 4)), CAST(1.3200 AS Decimal(18, 4)), CAST(0.8000 AS Decimal(18, 4)), CAST(1.6000 AS Decimal(18, 4)), NULL, 100, 0, 1)
GO
INSERT [ref].[LabTestComponents] ([LabTestComponentID], [ParentLabTestID], [ComponentCode], [ComponentNameAr], [ComponentNameEn], [DataType], [UnitID], [NormalLow], [NormalHigh], [CriticalLow], [CriticalHigh], [OptionsText], [SortOrder], [IsRequired], [IsActive]) VALUES (65, 28, N'CL', N'Cl', N'Chloride', N'NUMERIC', NULL, CAST(98.0000 AS Decimal(18, 4)), CAST(107.0000 AS Decimal(18, 4)), CAST(80.0000 AS Decimal(18, 4)), CAST(120.0000 AS Decimal(18, 4)), NULL, 110, 0, 1)
GO
INSERT [ref].[LabTestComponents] ([LabTestComponentID], [ParentLabTestID], [ComponentCode], [ComponentNameAr], [ComponentNameEn], [DataType], [UnitID], [NormalLow], [NormalHigh], [CriticalLow], [CriticalHigh], [OptionsText], [SortOrder], [IsRequired], [IsActive]) VALUES (66, 28, N'GLUCOSE', N'Glucose', N'Glucose', N'NUMERIC', NULL, CAST(70.0000 AS Decimal(18, 4)), CAST(140.0000 AS Decimal(18, 4)), CAST(40.0000 AS Decimal(18, 4)), CAST(400.0000 AS Decimal(18, 4)), NULL, 120, 0, 1)
GO
INSERT [ref].[LabTestComponents] ([LabTestComponentID], [ParentLabTestID], [ComponentCode], [ComponentNameAr], [ComponentNameEn], [DataType], [UnitID], [NormalLow], [NormalHigh], [CriticalLow], [CriticalHigh], [OptionsText], [SortOrder], [IsRequired], [IsActive]) VALUES (67, 28, N'TEMPERATURE', N'Temperature', N'Temperature', N'NUMERIC', NULL, CAST(36.0000 AS Decimal(18, 4)), CAST(37.5000 AS Decimal(18, 4)), CAST(34.0000 AS Decimal(18, 4)), CAST(40.0000 AS Decimal(18, 4)), NULL, 130, 0, 1)
GO
INSERT [ref].[LabTestComponents] ([LabTestComponentID], [ParentLabTestID], [ComponentCode], [ComponentNameAr], [ComponentNameEn], [DataType], [UnitID], [NormalLow], [NormalHigh], [CriticalLow], [CriticalHigh], [OptionsText], [SortOrder], [IsRequired], [IsActive]) VALUES (68, 28, N'FIO2', N'FiO2', N'FiO2', N'NUMERIC', NULL, NULL, NULL, NULL, NULL, NULL, 140, 0, 1)
GO
INSERT [ref].[LabTestComponents] ([LabTestComponentID], [ParentLabTestID], [ComponentCode], [ComponentNameAr], [ComponentNameEn], [DataType], [UnitID], [NormalLow], [NormalHigh], [CriticalLow], [CriticalHigh], [OptionsText], [SortOrder], [IsRequired], [IsActive]) VALUES (69, 28, N'O2_FLOW', N'O2 Flow', N'O2 Flow', N'NUMERIC', NULL, NULL, NULL, NULL, NULL, NULL, 150, 0, 1)
GO
INSERT [ref].[LabTestComponents] ([LabTestComponentID], [ParentLabTestID], [ComponentCode], [ComponentNameAr], [ComponentNameEn], [DataType], [UnitID], [NormalLow], [NormalHigh], [CriticalLow], [CriticalHigh], [OptionsText], [SortOrder], [IsRequired], [IsActive]) VALUES (70, 28, N'SAMPLE_TYPE', N'نوع العينة', N'Sample Type', N'OPTION', NULL, NULL, NULL, NULL, NULL, N'Arterial|Venous|Capillary', 160, 1, 1)
GO
INSERT [ref].[LabTestComponents] ([LabTestComponentID], [ParentLabTestID], [ComponentCode], [ComponentNameAr], [ComponentNameEn], [DataType], [UnitID], [NormalLow], [NormalHigh], [CriticalLow], [CriticalHigh], [OptionsText], [SortOrder], [IsRequired], [IsActive]) VALUES (71, 28, N'INTERPRETATION', N'تفسير مبدئي', N'Preliminary Interpretation', N'TEXTAREA', NULL, NULL, NULL, NULL, NULL, NULL, 300, 0, 1)
GO
INSERT [ref].[LabTestComponents] ([LabTestComponentID], [ParentLabTestID], [ComponentCode], [ComponentNameAr], [ComponentNameEn], [DataType], [UnitID], [NormalLow], [NormalHigh], [CriticalLow], [CriticalHigh], [OptionsText], [SortOrder], [IsRequired], [IsActive]) VALUES (72, 28, N'RECOMMENDATIONS', N'التوصيات', N'Recommendations', N'TEXTAREA', NULL, NULL, NULL, NULL, NULL, NULL, 310, 0, 1)
GO
SET IDENTITY_INSERT [ref].[LabTestComponents] OFF
GO
SET IDENTITY_INSERT [ref].[LabTests] ON 

GO
INSERT [ref].[LabTests] ([LabTestID], [LabTestCategoryID], [TestCode], [TestNameAr], [TestNameEn], [UnitID], [NormalLow], [NormalHigh], [CriticalLow], [CriticalHigh], [IsNumeric], [SortOrder], [IsActive], [IsComposite], [AllowAttachments], [UnitCost], [ResultOptionsText]) VALUES (1, 1, N'BLOOD_UREA', N'اليوريا', N'Blood Urea', 10, CAST(15.0000 AS Decimal(18, 4)), CAST(45.0000 AS Decimal(18, 4)), NULL, CAST(200.0000 AS Decimal(18, 4)), 1, 1, 1, 0, 0, NULL, NULL)
GO
INSERT [ref].[LabTests] ([LabTestID], [LabTestCategoryID], [TestCode], [TestNameAr], [TestNameEn], [UnitID], [NormalLow], [NormalHigh], [CriticalLow], [CriticalHigh], [IsNumeric], [SortOrder], [IsActive], [IsComposite], [AllowAttachments], [UnitCost], [ResultOptionsText]) VALUES (2, 1, N'S_CREATININE', N'الكرياتينين', N'S.Creatinine', 10, CAST(0.6000 AS Decimal(18, 4)), CAST(1.3000 AS Decimal(18, 4)), NULL, NULL, 1, 2, 1, 0, 0, NULL, NULL)
GO
INSERT [ref].[LabTests] ([LabTestID], [LabTestCategoryID], [TestCode], [TestNameAr], [TestNameEn], [UnitID], [NormalLow], [NormalHigh], [CriticalLow], [CriticalHigh], [IsNumeric], [SortOrder], [IsActive], [IsComposite], [AllowAttachments], [UnitCost], [ResultOptionsText]) VALUES (3, 1, N'URIC_ACID', N'حمض اليوريك', N'Uric Acid', 10, CAST(3.5000 AS Decimal(18, 4)), CAST(7.2000 AS Decimal(18, 4)), NULL, NULL, 1, 3, 1, 0, 0, NULL, NULL)
GO
INSERT [ref].[LabTests] ([LabTestID], [LabTestCategoryID], [TestCode], [TestNameAr], [TestNameEn], [UnitID], [NormalLow], [NormalHigh], [CriticalLow], [CriticalHigh], [IsNumeric], [SortOrder], [IsActive], [IsComposite], [AllowAttachments], [UnitCost], [ResultOptionsText]) VALUES (4, 2, N'SODIUM', N'الصوديوم', N'Sodium', 9, CAST(135.0000 AS Decimal(18, 4)), CAST(145.0000 AS Decimal(18, 4)), CAST(120.0000 AS Decimal(18, 4)), CAST(160.0000 AS Decimal(18, 4)), 1, 1, 1, 0, 0, NULL, NULL)
GO
INSERT [ref].[LabTests] ([LabTestID], [LabTestCategoryID], [TestCode], [TestNameAr], [TestNameEn], [UnitID], [NormalLow], [NormalHigh], [CriticalLow], [CriticalHigh], [IsNumeric], [SortOrder], [IsActive], [IsComposite], [AllowAttachments], [UnitCost], [ResultOptionsText]) VALUES (5, 2, N'POTASSIUM', N'البوتاسيوم', N'Potassium', 9, CAST(3.5000 AS Decimal(18, 4)), CAST(5.1000 AS Decimal(18, 4)), CAST(2.8000 AS Decimal(18, 4)), CAST(6.0000 AS Decimal(18, 4)), 1, 2, 1, 0, 0, NULL, NULL)
GO
INSERT [ref].[LabTests] ([LabTestID], [LabTestCategoryID], [TestCode], [TestNameAr], [TestNameEn], [UnitID], [NormalLow], [NormalHigh], [CriticalLow], [CriticalHigh], [IsNumeric], [SortOrder], [IsActive], [IsComposite], [AllowAttachments], [UnitCost], [ResultOptionsText]) VALUES (6, 2, N'CHLORIDE', N'الكلوريد', N'Chloride', 9, CAST(98.0000 AS Decimal(18, 4)), CAST(107.0000 AS Decimal(18, 4)), CAST(80.0000 AS Decimal(18, 4)), CAST(120.0000 AS Decimal(18, 4)), 1, 3, 1, 0, 0, NULL, NULL)
GO
INSERT [ref].[LabTests] ([LabTestID], [LabTestCategoryID], [TestCode], [TestNameAr], [TestNameEn], [UnitID], [NormalLow], [NormalHigh], [CriticalLow], [CriticalHigh], [IsNumeric], [SortOrder], [IsActive], [IsComposite], [AllowAttachments], [UnitCost], [ResultOptionsText]) VALUES (7, 2, N'CALCIUM', N'الكالسيوم', N'Calcium', 10, CAST(8.5000 AS Decimal(18, 4)), CAST(10.5000 AS Decimal(18, 4)), CAST(6.5000 AS Decimal(18, 4)), CAST(13.0000 AS Decimal(18, 4)), 1, 4, 1, 0, 0, NULL, NULL)
GO
INSERT [ref].[LabTests] ([LabTestID], [LabTestCategoryID], [TestCode], [TestNameAr], [TestNameEn], [UnitID], [NormalLow], [NormalHigh], [CriticalLow], [CriticalHigh], [IsNumeric], [SortOrder], [IsActive], [IsComposite], [AllowAttachments], [UnitCost], [ResultOptionsText]) VALUES (8, 2, N'PHOSPHORUS', N'الفوسفور', N'Phosphorus', 10, CAST(2.5000 AS Decimal(18, 4)), CAST(4.5000 AS Decimal(18, 4)), CAST(1.0000 AS Decimal(18, 4)), CAST(9.0000 AS Decimal(18, 4)), 1, 5, 1, 0, 0, NULL, NULL)
GO
INSERT [ref].[LabTests] ([LabTestID], [LabTestCategoryID], [TestCode], [TestNameAr], [TestNameEn], [UnitID], [NormalLow], [NormalHigh], [CriticalLow], [CriticalHigh], [IsNumeric], [SortOrder], [IsActive], [IsComposite], [AllowAttachments], [UnitCost], [ResultOptionsText]) VALUES (9, 2, N'PTH', N'هرمون جار الدرقية', N'PTH', 13, CAST(15.0000 AS Decimal(18, 4)), CAST(65.0000 AS Decimal(18, 4)), NULL, NULL, 1, 6, 1, 0, 0, NULL, NULL)
GO
INSERT [ref].[LabTests] ([LabTestID], [LabTestCategoryID], [TestCode], [TestNameAr], [TestNameEn], [UnitID], [NormalLow], [NormalHigh], [CriticalLow], [CriticalHigh], [IsNumeric], [SortOrder], [IsActive], [IsComposite], [AllowAttachments], [UnitCost], [ResultOptionsText]) VALUES (10, 3, N'ALT', N'ALT', N'ALT', 12, CAST(7.0000 AS Decimal(18, 4)), CAST(56.0000 AS Decimal(18, 4)), NULL, NULL, 1, 1, 1, 0, 0, NULL, NULL)
GO
INSERT [ref].[LabTests] ([LabTestID], [LabTestCategoryID], [TestCode], [TestNameAr], [TestNameEn], [UnitID], [NormalLow], [NormalHigh], [CriticalLow], [CriticalHigh], [IsNumeric], [SortOrder], [IsActive], [IsComposite], [AllowAttachments], [UnitCost], [ResultOptionsText]) VALUES (11, 3, N'AST', N'AST', N'AST', 12, CAST(10.0000 AS Decimal(18, 4)), CAST(40.0000 AS Decimal(18, 4)), NULL, NULL, 1, 2, 1, 0, 0, NULL, NULL)
GO
INSERT [ref].[LabTests] ([LabTestID], [LabTestCategoryID], [TestCode], [TestNameAr], [TestNameEn], [UnitID], [NormalLow], [NormalHigh], [CriticalLow], [CriticalHigh], [IsNumeric], [SortOrder], [IsActive], [IsComposite], [AllowAttachments], [UnitCost], [ResultOptionsText]) VALUES (12, 3, N'GGT', N'GGT', N'GGT', 12, CAST(8.0000 AS Decimal(18, 4)), CAST(61.0000 AS Decimal(18, 4)), NULL, NULL, 1, 3, 1, 0, 0, NULL, NULL)
GO
INSERT [ref].[LabTests] ([LabTestID], [LabTestCategoryID], [TestCode], [TestNameAr], [TestNameEn], [UnitID], [NormalLow], [NormalHigh], [CriticalLow], [CriticalHigh], [IsNumeric], [SortOrder], [IsActive], [IsComposite], [AllowAttachments], [UnitCost], [ResultOptionsText]) VALUES (13, 3, N'BILIRUBIN', N'البيليروبين', N'Bilirubin', 10, CAST(0.3000 AS Decimal(18, 4)), CAST(1.2000 AS Decimal(18, 4)), NULL, CAST(15.0000 AS Decimal(18, 4)), 1, 4, 1, 0, 0, NULL, NULL)
GO
INSERT [ref].[LabTests] ([LabTestID], [LabTestCategoryID], [TestCode], [TestNameAr], [TestNameEn], [UnitID], [NormalLow], [NormalHigh], [CriticalLow], [CriticalHigh], [IsNumeric], [SortOrder], [IsActive], [IsComposite], [AllowAttachments], [UnitCost], [ResultOptionsText]) VALUES (14, 4, N'WBC', N'كريات الدم البيضاء', N'WBC', 19, CAST(4.0000 AS Decimal(18, 4)), CAST(11.0000 AS Decimal(18, 4)), CAST(2.0000 AS Decimal(18, 4)), CAST(30.0000 AS Decimal(18, 4)), 1, 1, 1, 0, 0, NULL, NULL)
GO
INSERT [ref].[LabTests] ([LabTestID], [LabTestCategoryID], [TestCode], [TestNameAr], [TestNameEn], [UnitID], [NormalLow], [NormalHigh], [CriticalLow], [CriticalHigh], [IsNumeric], [SortOrder], [IsActive], [IsComposite], [AllowAttachments], [UnitCost], [ResultOptionsText]) VALUES (15, 4, N'RBC', N'كريات الدم الحمراء', N'RBC', 20, CAST(4.2000 AS Decimal(18, 4)), CAST(5.9000 AS Decimal(18, 4)), NULL, NULL, 1, 2, 1, 0, 0, NULL, NULL)
GO
INSERT [ref].[LabTests] ([LabTestID], [LabTestCategoryID], [TestCode], [TestNameAr], [TestNameEn], [UnitID], [NormalLow], [NormalHigh], [CriticalLow], [CriticalHigh], [IsNumeric], [SortOrder], [IsActive], [IsComposite], [AllowAttachments], [UnitCost], [ResultOptionsText]) VALUES (16, 4, N'HB', N'الهيموجلوبين', N'HB', 11, CAST(12.0000 AS Decimal(18, 4)), CAST(17.5000 AS Decimal(18, 4)), CAST(7.0000 AS Decimal(18, 4)), CAST(20.0000 AS Decimal(18, 4)), 1, 3, 1, 0, 0, NULL, NULL)
GO
INSERT [ref].[LabTests] ([LabTestID], [LabTestCategoryID], [TestCode], [TestNameAr], [TestNameEn], [UnitID], [NormalLow], [NormalHigh], [CriticalLow], [CriticalHigh], [IsNumeric], [SortOrder], [IsActive], [IsComposite], [AllowAttachments], [UnitCost], [ResultOptionsText]) VALUES (17, 4, N'HEMATOCRIT', N'الهيماتوكريت', N'Hematocrit', 16, CAST(36.0000 AS Decimal(18, 4)), CAST(52.0000 AS Decimal(18, 4)), CAST(20.0000 AS Decimal(18, 4)), CAST(60.0000 AS Decimal(18, 4)), 1, 4, 1, 0, 0, NULL, NULL)
GO
INSERT [ref].[LabTests] ([LabTestID], [LabTestCategoryID], [TestCode], [TestNameAr], [TestNameEn], [UnitID], [NormalLow], [NormalHigh], [CriticalLow], [CriticalHigh], [IsNumeric], [SortOrder], [IsActive], [IsComposite], [AllowAttachments], [UnitCost], [ResultOptionsText]) VALUES (18, 4, N'MCV', N'MCV', N'MCV', 17, CAST(80.0000 AS Decimal(18, 4)), CAST(100.0000 AS Decimal(18, 4)), NULL, NULL, 1, 5, 1, 0, 0, NULL, NULL)
GO
INSERT [ref].[LabTests] ([LabTestID], [LabTestCategoryID], [TestCode], [TestNameAr], [TestNameEn], [UnitID], [NormalLow], [NormalHigh], [CriticalLow], [CriticalHigh], [IsNumeric], [SortOrder], [IsActive], [IsComposite], [AllowAttachments], [UnitCost], [ResultOptionsText]) VALUES (19, 4, N'MCH', N'MCH', N'MCH', 18, CAST(27.0000 AS Decimal(18, 4)), CAST(33.0000 AS Decimal(18, 4)), NULL, NULL, 1, 6, 1, 0, 0, NULL, NULL)
GO
INSERT [ref].[LabTests] ([LabTestID], [LabTestCategoryID], [TestCode], [TestNameAr], [TestNameEn], [UnitID], [NormalLow], [NormalHigh], [CriticalLow], [CriticalHigh], [IsNumeric], [SortOrder], [IsActive], [IsComposite], [AllowAttachments], [UnitCost], [ResultOptionsText]) VALUES (20, 4, N'PLATELETS', N'الصفائح', N'Platelets', 19, CAST(150.0000 AS Decimal(18, 4)), CAST(450.0000 AS Decimal(18, 4)), CAST(50.0000 AS Decimal(18, 4)), CAST(1000.0000 AS Decimal(18, 4)), 1, 7, 1, 0, 0, NULL, NULL)
GO
INSERT [ref].[LabTests] ([LabTestID], [LabTestCategoryID], [TestCode], [TestNameAr], [TestNameEn], [UnitID], [NormalLow], [NormalHigh], [CriticalLow], [CriticalHigh], [IsNumeric], [SortOrder], [IsActive], [IsComposite], [AllowAttachments], [UnitCost], [ResultOptionsText]) VALUES (21, 5, N'HIV', N'HIV', N'HIV', NULL, NULL, NULL, NULL, NULL, 0, 1, 1, 0, 0, NULL, N'Negative|Positive|Reactive|Non Reactive|Indeterminate')
GO
INSERT [ref].[LabTests] ([LabTestID], [LabTestCategoryID], [TestCode], [TestNameAr], [TestNameEn], [UnitID], [NormalLow], [NormalHigh], [CriticalLow], [CriticalHigh], [IsNumeric], [SortOrder], [IsActive], [IsComposite], [AllowAttachments], [UnitCost], [ResultOptionsText]) VALUES (22, 5, N'HCV', N'HCV', N'HCV', NULL, NULL, NULL, NULL, NULL, 0, 2, 1, 0, 0, NULL, N'Negative|Positive|Reactive|Non Reactive|Indeterminate')
GO
INSERT [ref].[LabTests] ([LabTestID], [LabTestCategoryID], [TestCode], [TestNameAr], [TestNameEn], [UnitID], [NormalLow], [NormalHigh], [CriticalLow], [CriticalHigh], [IsNumeric], [SortOrder], [IsActive], [IsComposite], [AllowAttachments], [UnitCost], [ResultOptionsText]) VALUES (23, 5, N'HBV', N'HBV', N'HBV', NULL, NULL, NULL, NULL, NULL, 0, 3, 1, 0, 0, NULL, N'Negative|Positive|Reactive|Non Reactive|Indeterminate')
GO
INSERT [ref].[LabTests] ([LabTestID], [LabTestCategoryID], [TestCode], [TestNameAr], [TestNameEn], [UnitID], [NormalLow], [NormalHigh], [CriticalLow], [CriticalHigh], [IsNumeric], [SortOrder], [IsActive], [IsComposite], [AllowAttachments], [UnitCost], [ResultOptionsText]) VALUES (24, 6, N'TIBC', N'TIBC', N'TIBC', 15, CAST(250.0000 AS Decimal(18, 4)), CAST(450.0000 AS Decimal(18, 4)), NULL, NULL, 1, 1, 1, 0, 0, NULL, NULL)
GO
INSERT [ref].[LabTests] ([LabTestID], [LabTestCategoryID], [TestCode], [TestNameAr], [TestNameEn], [UnitID], [NormalLow], [NormalHigh], [CriticalLow], [CriticalHigh], [IsNumeric], [SortOrder], [IsActive], [IsComposite], [AllowAttachments], [UnitCost], [ResultOptionsText]) VALUES (25, 6, N'S_IRON', N'حديد الدم', N'S.Iron', 15, CAST(60.0000 AS Decimal(18, 4)), CAST(170.0000 AS Decimal(18, 4)), NULL, NULL, 1, 2, 1, 0, 0, NULL, NULL)
GO
INSERT [ref].[LabTests] ([LabTestID], [LabTestCategoryID], [TestCode], [TestNameAr], [TestNameEn], [UnitID], [NormalLow], [NormalHigh], [CriticalLow], [CriticalHigh], [IsNumeric], [SortOrder], [IsActive], [IsComposite], [AllowAttachments], [UnitCost], [ResultOptionsText]) VALUES (26, 5, N'URINE_ES', N'Urine E/S', N'Urine E/S', NULL, NULL, NULL, NULL, NULL, 0, 300, 1, 1, 1, NULL, NULL)
GO
INSERT [ref].[LabTests] ([LabTestID], [LabTestCategoryID], [TestCode], [TestNameAr], [TestNameEn], [UnitID], [NormalLow], [NormalHigh], [CriticalLow], [CriticalHigh], [IsNumeric], [SortOrder], [IsActive], [IsComposite], [AllowAttachments], [UnitCost], [ResultOptionsText]) VALUES (27, 5, N'CULTURE_SENSITIVITY', N'زراعة وحساسية المضادات', N'Culture & Sensitivity', NULL, NULL, NULL, NULL, NULL, 0, 310, 1, 1, 1, NULL, NULL)
GO
INSERT [ref].[LabTests] ([LabTestID], [LabTestCategoryID], [TestCode], [TestNameAr], [TestNameEn], [UnitID], [NormalLow], [NormalHigh], [CriticalLow], [CriticalHigh], [IsNumeric], [SortOrder], [IsActive], [IsComposite], [AllowAttachments], [UnitCost], [ResultOptionsText]) VALUES (28, 2, N'ABG', N'غازات الدم الشرياني ABG', N'Arterial Blood Gas', NULL, NULL, NULL, NULL, NULL, 0, 320, 1, 1, 1, NULL, NULL)
GO
INSERT [ref].[LabTests] ([LabTestID], [LabTestCategoryID], [TestCode], [TestNameAr], [TestNameEn], [UnitID], [NormalLow], [NormalHigh], [CriticalLow], [CriticalHigh], [IsNumeric], [SortOrder], [IsActive], [IsComposite], [AllowAttachments], [UnitCost], [ResultOptionsText]) VALUES (29, 1, N'POST_UREA', N'يوريا الدم بعد الجلسة', N'Blood Urea (post-dialysis)', 10, NULL, NULL, NULL, NULL, 1, 2, 1, 0, 0, NULL, NULL)
GO
INSERT [ref].[LabTests] ([LabTestID], [LabTestCategoryID], [TestCode], [TestNameAr], [TestNameEn], [UnitID], [NormalLow], [NormalHigh], [CriticalLow], [CriticalHigh], [IsNumeric], [SortOrder], [IsActive], [IsComposite], [AllowAttachments], [UnitCost], [ResultOptionsText]) VALUES (30, 2, N'BICARBONATE', N'البيكربونات', N'Bicarbonate', 9, CAST(22.0000 AS Decimal(18, 4)), CAST(29.0000 AS Decimal(18, 4)), CAST(10.0000 AS Decimal(18, 4)), CAST(40.0000 AS Decimal(18, 4)), 1, 4, 1, 0, 0, NULL, NULL)
GO
INSERT [ref].[LabTests] ([LabTestID], [LabTestCategoryID], [TestCode], [TestNameAr], [TestNameEn], [UnitID], [NormalLow], [NormalHigh], [CriticalLow], [CriticalHigh], [IsNumeric], [SortOrder], [IsActive], [IsComposite], [AllowAttachments], [UnitCost], [ResultOptionsText]) VALUES (31, 2, N'MAGNESIUM', N'المغنيسيوم', N'Magnesium', 10, CAST(1.7000 AS Decimal(18, 4)), CAST(2.4000 AS Decimal(18, 4)), CAST(1.0000 AS Decimal(18, 4)), CAST(4.7000 AS Decimal(18, 4)), 1, 7, 1, 0, 0, NULL, NULL)
GO
INSERT [ref].[LabTests] ([LabTestID], [LabTestCategoryID], [TestCode], [TestNameAr], [TestNameEn], [UnitID], [NormalLow], [NormalHigh], [CriticalLow], [CriticalHigh], [IsNumeric], [SortOrder], [IsActive], [IsComposite], [AllowAttachments], [UnitCost], [ResultOptionsText]) VALUES (32, 3, N'ALP', N'الفوسفاتيز القلوي ALP', N'Alkaline Phosphatase', 12, CAST(44.0000 AS Decimal(18, 4)), CAST(147.0000 AS Decimal(18, 4)), NULL, NULL, 1, 4, 1, 0, 0, NULL, NULL)
GO
INSERT [ref].[LabTests] ([LabTestID], [LabTestCategoryID], [TestCode], [TestNameAr], [TestNameEn], [UnitID], [NormalLow], [NormalHigh], [CriticalLow], [CriticalHigh], [IsNumeric], [SortOrder], [IsActive], [IsComposite], [AllowAttachments], [UnitCost], [ResultOptionsText]) VALUES (33, 3, N'ALBUMIN', N'الألبومين', N'Albumin', 11, CAST(3.5000 AS Decimal(18, 4)), CAST(5.0000 AS Decimal(18, 4)), CAST(1.5000 AS Decimal(18, 4)), NULL, 1, 6, 1, 0, 0, NULL, NULL)
GO
INSERT [ref].[LabTests] ([LabTestID], [LabTestCategoryID], [TestCode], [TestNameAr], [TestNameEn], [UnitID], [NormalLow], [NormalHigh], [CriticalLow], [CriticalHigh], [IsNumeric], [SortOrder], [IsActive], [IsComposite], [AllowAttachments], [UnitCost], [ResultOptionsText]) VALUES (34, 3, N'TOTAL_PROTEIN', N'البروتين الكلي', N'Total Protein', 11, CAST(6.0000 AS Decimal(18, 4)), CAST(8.3000 AS Decimal(18, 4)), NULL, NULL, 1, 7, 1, 0, 0, NULL, NULL)
GO
INSERT [ref].[LabTests] ([LabTestID], [LabTestCategoryID], [TestCode], [TestNameAr], [TestNameEn], [UnitID], [NormalLow], [NormalHigh], [CriticalLow], [CriticalHigh], [IsNumeric], [SortOrder], [IsActive], [IsComposite], [AllowAttachments], [UnitCost], [ResultOptionsText]) VALUES (35, 6, N'TSAT', N'نسبة تشبع الترانسفيرين TSAT', N'Transferrin Saturation', 16, CAST(20.0000 AS Decimal(18, 4)), CAST(50.0000 AS Decimal(18, 4)), NULL, NULL, 1, 3, 1, 0, 0, NULL, NULL)
GO
INSERT [ref].[LabTests] ([LabTestID], [LabTestCategoryID], [TestCode], [TestNameAr], [TestNameEn], [UnitID], [NormalLow], [NormalHigh], [CriticalLow], [CriticalHigh], [IsNumeric], [SortOrder], [IsActive], [IsComposite], [AllowAttachments], [UnitCost], [ResultOptionsText]) VALUES (36, 6, N'FERRITIN', N'الفيريتين', N'Ferritin', 14, CAST(30.0000 AS Decimal(18, 4)), CAST(400.0000 AS Decimal(18, 4)), NULL, NULL, 1, 4, 1, 0, 0, NULL, NULL)
GO
INSERT [ref].[LabTests] ([LabTestID], [LabTestCategoryID], [TestCode], [TestNameAr], [TestNameEn], [UnitID], [NormalLow], [NormalHigh], [CriticalLow], [CriticalHigh], [IsNumeric], [SortOrder], [IsActive], [IsComposite], [AllowAttachments], [UnitCost], [ResultOptionsText]) VALUES (37, 5, N'ANTI_HBS', N'مضادات التهاب الكبد B (Anti-HBs)', N'Anti-HBs', 21, CAST(10.0000 AS Decimal(18, 4)), NULL, NULL, NULL, 1, 4, 1, 0, 0, NULL, NULL)
GO
INSERT [ref].[LabTests] ([LabTestID], [LabTestCategoryID], [TestCode], [TestNameAr], [TestNameEn], [UnitID], [NormalLow], [NormalHigh], [CriticalLow], [CriticalHigh], [IsNumeric], [SortOrder], [IsActive], [IsComposite], [AllowAttachments], [UnitCost], [ResultOptionsText]) VALUES (38, 7, N'GLUCOSE_RANDOM', N'سكر الدم العشوائي', N'Random Blood Glucose', 10, CAST(70.0000 AS Decimal(18, 4)), CAST(140.0000 AS Decimal(18, 4)), CAST(50.0000 AS Decimal(18, 4)), CAST(450.0000 AS Decimal(18, 4)), 1, 1, 1, 0, 0, NULL, NULL)
GO
INSERT [ref].[LabTests] ([LabTestID], [LabTestCategoryID], [TestCode], [TestNameAr], [TestNameEn], [UnitID], [NormalLow], [NormalHigh], [CriticalLow], [CriticalHigh], [IsNumeric], [SortOrder], [IsActive], [IsComposite], [AllowAttachments], [UnitCost], [ResultOptionsText]) VALUES (39, 7, N'GLUCOSE_FASTING', N'سكر الدم الصائم', N'Fasting Blood Glucose', 10, CAST(70.0000 AS Decimal(18, 4)), CAST(100.0000 AS Decimal(18, 4)), CAST(50.0000 AS Decimal(18, 4)), CAST(450.0000 AS Decimal(18, 4)), 1, 2, 1, 0, 0, NULL, NULL)
GO
INSERT [ref].[LabTests] ([LabTestID], [LabTestCategoryID], [TestCode], [TestNameAr], [TestNameEn], [UnitID], [NormalLow], [NormalHigh], [CriticalLow], [CriticalHigh], [IsNumeric], [SortOrder], [IsActive], [IsComposite], [AllowAttachments], [UnitCost], [ResultOptionsText]) VALUES (40, 7, N'HBA1C', N'السكر التراكمي HbA1c', N'HbA1c', 16, CAST(4.0000 AS Decimal(18, 4)), CAST(5.6000 AS Decimal(18, 4)), NULL, NULL, 1, 3, 1, 0, 0, NULL, NULL)
GO
INSERT [ref].[LabTests] ([LabTestID], [LabTestCategoryID], [TestCode], [TestNameAr], [TestNameEn], [UnitID], [NormalLow], [NormalHigh], [CriticalLow], [CriticalHigh], [IsNumeric], [SortOrder], [IsActive], [IsComposite], [AllowAttachments], [UnitCost], [ResultOptionsText]) VALUES (41, 7, N'CHOLESTEROL', N'الكوليسترول الكلي', N'Total Cholesterol', 10, NULL, CAST(200.0000 AS Decimal(18, 4)), NULL, NULL, 1, 4, 1, 0, 0, NULL, NULL)
GO
INSERT [ref].[LabTests] ([LabTestID], [LabTestCategoryID], [TestCode], [TestNameAr], [TestNameEn], [UnitID], [NormalLow], [NormalHigh], [CriticalLow], [CriticalHigh], [IsNumeric], [SortOrder], [IsActive], [IsComposite], [AllowAttachments], [UnitCost], [ResultOptionsText]) VALUES (42, 7, N'TRIGLYCERIDES', N'الدهون الثلاثية', N'Triglycerides', 10, NULL, CAST(150.0000 AS Decimal(18, 4)), NULL, NULL, 1, 5, 1, 0, 0, NULL, NULL)
GO
INSERT [ref].[LabTests] ([LabTestID], [LabTestCategoryID], [TestCode], [TestNameAr], [TestNameEn], [UnitID], [NormalLow], [NormalHigh], [CriticalLow], [CriticalHigh], [IsNumeric], [SortOrder], [IsActive], [IsComposite], [AllowAttachments], [UnitCost], [ResultOptionsText]) VALUES (43, 7, N'LDL', N'الكوليسترول الضار LDL', N'LDL Cholesterol', 10, NULL, CAST(100.0000 AS Decimal(18, 4)), NULL, NULL, 1, 6, 1, 0, 0, NULL, NULL)
GO
INSERT [ref].[LabTests] ([LabTestID], [LabTestCategoryID], [TestCode], [TestNameAr], [TestNameEn], [UnitID], [NormalLow], [NormalHigh], [CriticalLow], [CriticalHigh], [IsNumeric], [SortOrder], [IsActive], [IsComposite], [AllowAttachments], [UnitCost], [ResultOptionsText]) VALUES (44, 7, N'HDL', N'الكوليسترول النافع HDL', N'HDL Cholesterol', 10, CAST(40.0000 AS Decimal(18, 4)), NULL, NULL, NULL, 1, 7, 1, 0, 0, NULL, NULL)
GO
INSERT [ref].[LabTests] ([LabTestID], [LabTestCategoryID], [TestCode], [TestNameAr], [TestNameEn], [UnitID], [NormalLow], [NormalHigh], [CriticalLow], [CriticalHigh], [IsNumeric], [SortOrder], [IsActive], [IsComposite], [AllowAttachments], [UnitCost], [ResultOptionsText]) VALUES (45, 8, N'VITAMIN_D', N'فيتامين د (25-OH)', N'Vitamin D (25-OH)', 14, CAST(30.0000 AS Decimal(18, 4)), CAST(100.0000 AS Decimal(18, 4)), NULL, NULL, 1, 1, 1, 0, 0, NULL, NULL)
GO
INSERT [ref].[LabTests] ([LabTestID], [LabTestCategoryID], [TestCode], [TestNameAr], [TestNameEn], [UnitID], [NormalLow], [NormalHigh], [CriticalLow], [CriticalHigh], [IsNumeric], [SortOrder], [IsActive], [IsComposite], [AllowAttachments], [UnitCost], [ResultOptionsText]) VALUES (46, 8, N'CRP', N'البروتين التفاعلي CRP', N'C-Reactive Protein', 22, CAST(0.0000 AS Decimal(18, 4)), CAST(5.0000 AS Decimal(18, 4)), NULL, NULL, 1, 2, 1, 0, 0, NULL, NULL)
GO
SET IDENTITY_INSERT [ref].[LabTests] OFF
GO
INSERT [ref].[MaritalStatuses] ([MaritalStatusID], [StatusNameAr], [StatusNameEn], [IsActive]) VALUES (1, N'أعزب', N'Single', 1)
GO
INSERT [ref].[MaritalStatuses] ([MaritalStatusID], [StatusNameAr], [StatusNameEn], [IsActive]) VALUES (2, N'متزوج', N'Married', 1)
GO
INSERT [ref].[MaritalStatuses] ([MaritalStatusID], [StatusNameAr], [StatusNameEn], [IsActive]) VALUES (3, N'مطلق', N'Divorced', 1)
GO
INSERT [ref].[MaritalStatuses] ([MaritalStatusID], [StatusNameAr], [StatusNameEn], [IsActive]) VALUES (4, N'أرمل', N'Widowed', 1)
GO
SET IDENTITY_INSERT [ref].[MedicalSpecialties] ON 

GO
INSERT [ref].[MedicalSpecialties] ([MedicalSpecialtyID], [SpecialtyCode], [SpecialtyNameAr], [SpecialtyNameEn], [IsActive]) VALUES (1, N'NEPHROLOGY', N'أمراض الكلى', N'Nephrology', 1)
GO
INSERT [ref].[MedicalSpecialties] ([MedicalSpecialtyID], [SpecialtyCode], [SpecialtyNameAr], [SpecialtyNameEn], [IsActive]) VALUES (2, N'DIALYSIS', N'الغسيل الكلوي', N'Dialysis', 1)
GO
INSERT [ref].[MedicalSpecialties] ([MedicalSpecialtyID], [SpecialtyCode], [SpecialtyNameAr], [SpecialtyNameEn], [IsActive]) VALUES (3, N'INTERNAL_MEDICINE', N'باطنة', N'Internal Medicine', 1)
GO
INSERT [ref].[MedicalSpecialties] ([MedicalSpecialtyID], [SpecialtyCode], [SpecialtyNameAr], [SpecialtyNameEn], [IsActive]) VALUES (4, N'CARDIOLOGY', N'قلب', N'Cardiology', 1)
GO
INSERT [ref].[MedicalSpecialties] ([MedicalSpecialtyID], [SpecialtyCode], [SpecialtyNameAr], [SpecialtyNameEn], [IsActive]) VALUES (5, N'INFECTIOUS_DISEASE', N'أمراض معدية', N'Infectious Disease', 1)
GO
INSERT [ref].[MedicalSpecialties] ([MedicalSpecialtyID], [SpecialtyCode], [SpecialtyNameAr], [SpecialtyNameEn], [IsActive]) VALUES (6, N'RADIOLOGY', N'أشعة', N'Radiology', 1)
GO
INSERT [ref].[MedicalSpecialties] ([MedicalSpecialtyID], [SpecialtyCode], [SpecialtyNameAr], [SpecialtyNameEn], [IsActive]) VALUES (7, N'LAB_MEDICINE', N'طب المختبرات', N'Laboratory Medicine', 1)
GO
INSERT [ref].[MedicalSpecialties] ([MedicalSpecialtyID], [SpecialtyCode], [SpecialtyNameAr], [SpecialtyNameEn], [IsActive]) VALUES (8, N'OTHER', N'أخرى', N'Other', 1)
GO
SET IDENTITY_INSERT [ref].[MedicalSpecialties] OFF
GO
INSERT [ref].[MedicationBagStatuses] ([MedicationBagStatusID], [StatusCode], [StatusNameAr], [StatusNameEn], [IsFinal], [SortOrder]) VALUES (1, N'DRAFT', N'قيد التجهيز', N'Draft', 0, 1)
GO
INSERT [ref].[MedicationBagStatuses] ([MedicationBagStatusID], [StatusCode], [StatusNameAr], [StatusNameEn], [IsFinal], [SortOrder]) VALUES (2, N'APPROVED', N'معتمدة من الطبيب', N'Approved', 0, 2)
GO
INSERT [ref].[MedicationBagStatuses] ([MedicationBagStatusID], [StatusCode], [StatusNameAr], [StatusNameEn], [IsFinal], [SortOrder]) VALUES (3, N'PREPARED', N'تم تجهيزها', N'Prepared', 0, 3)
GO
INSERT [ref].[MedicationBagStatuses] ([MedicationBagStatusID], [StatusCode], [StatusNameAr], [StatusNameEn], [IsFinal], [SortOrder]) VALUES (4, N'DISPENSED', N'تم التسليم', N'Dispensed', 1, 4)
GO
INSERT [ref].[MedicationBagStatuses] ([MedicationBagStatusID], [StatusCode], [StatusNameAr], [StatusNameEn], [IsFinal], [SortOrder]) VALUES (5, N'CANCELLED', N'ملغاة', N'Cancelled', 1, 5)
GO
SET IDENTITY_INSERT [ref].[MedicationRoutes] ON 

GO
INSERT [ref].[MedicationRoutes] ([RouteID], [RouteCode], [RouteNameAr], [RouteNameEn], [IsActive]) VALUES (1, N'IV', N'وريدي', N'Intravenous', 1)
GO
INSERT [ref].[MedicationRoutes] ([RouteID], [RouteCode], [RouteNameAr], [RouteNameEn], [IsActive]) VALUES (2, N'PO', N'عن طريق الفم', N'Oral', 1)
GO
INSERT [ref].[MedicationRoutes] ([RouteID], [RouteCode], [RouteNameAr], [RouteNameEn], [IsActive]) VALUES (3, N'SC', N'تحت الجلد', N'Subcutaneous', 1)
GO
INSERT [ref].[MedicationRoutes] ([RouteID], [RouteCode], [RouteNameAr], [RouteNameEn], [IsActive]) VALUES (4, N'IM', N'عضلي', N'Intramuscular', 1)
GO
INSERT [ref].[MedicationRoutes] ([RouteID], [RouteCode], [RouteNameAr], [RouteNameEn], [IsActive]) VALUES (5, N'DIALYSIS_LINE', N'عبر خط الغسيل', N'Dialysis Line', 1)
GO
SET IDENTITY_INSERT [ref].[MedicationRoutes] OFF
GO
SET IDENTITY_INSERT [ref].[Nationalities] ON 

GO
INSERT [ref].[Nationalities] ([NationalityID], [NationalityCode], [NationalityNameAr], [NationalityNameEn], [IsActive]) VALUES (1, N'LY', N'ليبي', N'Libyan', 1)
GO
SET IDENTITY_INSERT [ref].[Nationalities] OFF
GO
INSERT [ref].[PatientAttendanceStatuses] ([AttendanceStatusID], [StatusCode], [StatusNameAr], [StatusNameEn], [CountsAsPresent], [CountsAsAbsent], [SortOrder]) VALUES (1, N'SCHEDULED', N'غير نشط / مجدول', N'Scheduled', 0, 0, 1)
GO
INSERT [ref].[PatientAttendanceStatuses] ([AttendanceStatusID], [StatusCode], [StatusNameAr], [StatusNameEn], [CountsAsPresent], [CountsAsAbsent], [SortOrder]) VALUES (2, N'CHECKED_IN', N'حضر', N'Checked In', 1, 0, 2)
GO
INSERT [ref].[PatientAttendanceStatuses] ([AttendanceStatusID], [StatusCode], [StatusNameAr], [StatusNameEn], [CountsAsPresent], [CountsAsAbsent], [SortOrder]) VALUES (3, N'COMPLETED', N'أكمل الجلسة', N'Completed', 1, 0, 3)
GO
INSERT [ref].[PatientAttendanceStatuses] ([AttendanceStatusID], [StatusCode], [StatusNameAr], [StatusNameEn], [CountsAsPresent], [CountsAsAbsent], [SortOrder]) VALUES (4, N'ABSENT_EXCUSED', N'غائب بعذر', N'Absent Excused', 0, 1, 4)
GO
INSERT [ref].[PatientAttendanceStatuses] ([AttendanceStatusID], [StatusCode], [StatusNameAr], [StatusNameEn], [CountsAsPresent], [CountsAsAbsent], [SortOrder]) VALUES (5, N'ABSENT_UNEXCUSED', N'غائب بدون عذر', N'Absent Unexcused', 0, 1, 5)
GO
INSERT [ref].[PatientAttendanceStatuses] ([AttendanceStatusID], [StatusCode], [StatusNameAr], [StatusNameEn], [CountsAsPresent], [CountsAsAbsent], [SortOrder]) VALUES (6, N'CANCELLED_BY_CENTER', N'ملغاة / أعيدت جدولتها', N'Cancelled by Center', 0, 0, 6)
GO
INSERT [ref].[PatientAttendanceStatuses] ([AttendanceStatusID], [StatusCode], [StatusNameAr], [StatusNameEn], [CountsAsPresent], [CountsAsAbsent], [SortOrder]) VALUES (7, N'EMERGENCY', N'جلسة طارئة', N'Emergency', 1, 0, 7)
GO
INSERT [ref].[PatientStatuses] ([PatientStatusID], [StatusCode], [StatusNameAr], [StatusNameEn], [IsActive]) VALUES (1, N'ACTIVE', N'نشط', N'Active', 1)
GO
INSERT [ref].[PatientStatuses] ([PatientStatusID], [StatusCode], [StatusNameAr], [StatusNameEn], [IsActive]) VALUES (2, N'INACTIVE', N'غير نشط', N'Inactive', 1)
GO
INSERT [ref].[PatientStatuses] ([PatientStatusID], [StatusCode], [StatusNameAr], [StatusNameEn], [IsActive]) VALUES (3, N'TRANSFERRED', N'انتقال إلى مركز غسيل آخر', N'Transferred', 1)
GO
INSERT [ref].[PatientStatuses] ([PatientStatusID], [StatusCode], [StatusNameAr], [StatusNameEn], [IsActive]) VALUES (4, N'DECEASED', N'وفاة', N'Deceased', 1)
GO
INSERT [ref].[PatientStatuses] ([PatientStatusID], [StatusCode], [StatusNameAr], [StatusNameEn], [IsActive]) VALUES (5, N'ON_TREATMENT', N'مستمر بالعلاج', N'On Treatment', 1)
GO
INSERT [ref].[PatientStatuses] ([PatientStatusID], [StatusCode], [StatusNameAr], [StatusNameEn], [IsActive]) VALUES (6, N'REGULAR', N'منتظم في الجلسات', N'Regular', 1)
GO
INSERT [ref].[PatientStatuses] ([PatientStatusID], [StatusCode], [StatusNameAr], [StatusNameEn], [IsActive]) VALUES (7, N'TEMP_STOPPED', N'متوقف مؤقتا', N'Temporarily Stopped', 1)
GO
INSERT [ref].[PatientStatuses] ([PatientStatusID], [StatusCode], [StatusNameAr], [StatusNameEn], [IsActive]) VALUES (8, N'ABSENT', N'متغيب', N'Absent', 1)
GO
INSERT [ref].[PatientStatuses] ([PatientStatusID], [StatusCode], [StatusNameAr], [StatusNameEn], [IsActive]) VALUES (9, N'IMPROVED', N'انتهى العلاج بتحسن', N'Improved', 1)
GO
INSERT [ref].[PatientStatuses] ([PatientStatusID], [StatusCode], [StatusNameAr], [StatusNameEn], [IsActive]) VALUES (10, N'TRANSPLANTED', N'زراعة كلى', N'Kidney Transplant', 1)
GO
INSERT [ref].[PatientStatuses] ([PatientStatusID], [StatusCode], [StatusNameAr], [StatusNameEn], [IsActive]) VALUES (11, N'HOSPITAL_REFERRAL', N'تحويل لمستشفى آخر', N'Hospital Referral', 1)
GO
SET IDENTITY_INSERT [ref].[RadiologyExamCategories] ON 

GO
INSERT [ref].[RadiologyExamCategories] ([RadiologyExamCategoryID], [CategoryCode], [CategoryNameAr], [CategoryNameEn], [SortOrder], [IsActive]) VALUES (1, N'XRAY', N'الأشعة السينية', N'X-Ray', 1, 1)
GO
INSERT [ref].[RadiologyExamCategories] ([RadiologyExamCategoryID], [CategoryCode], [CategoryNameAr], [CategoryNameEn], [SortOrder], [IsActive]) VALUES (2, N'ULTRASOUND', N'الموجات فوق الصوتية', N'Ultrasound', 2, 1)
GO
INSERT [ref].[RadiologyExamCategories] ([RadiologyExamCategoryID], [CategoryCode], [CategoryNameAr], [CategoryNameEn], [SortOrder], [IsActive]) VALUES (3, N'ECHO', N'الإيكو', N'Echo', 3, 1)
GO
INSERT [ref].[RadiologyExamCategories] ([RadiologyExamCategoryID], [CategoryCode], [CategoryNameAr], [CategoryNameEn], [SortOrder], [IsActive]) VALUES (4, N'ECG', N'تخطيط القلب', N'ECG', 4, 1)
GO
INSERT [ref].[RadiologyExamCategories] ([RadiologyExamCategoryID], [CategoryCode], [CategoryNameAr], [CategoryNameEn], [SortOrder], [IsActive]) VALUES (5, N'OTHER', N'أخرى', N'Other', 99, 1)
GO
SET IDENTITY_INSERT [ref].[RadiologyExamCategories] OFF
GO
SET IDENTITY_INSERT [ref].[RadiologyExamTypes] ON 

GO
INSERT [ref].[RadiologyExamTypes] ([RadiologyExamTypeID], [RadiologyExamCategoryID], [ExamCode], [ExamNameAr], [ExamNameEn], [IsActive]) VALUES (1, 1, N'XRAY_CHEST', N'أشعة صدر', N'Chest X-Ray', 1)
GO
INSERT [ref].[RadiologyExamTypes] ([RadiologyExamTypeID], [RadiologyExamCategoryID], [ExamCode], [ExamNameAr], [ExamNameEn], [IsActive]) VALUES (2, 1, N'XRAY_ABDOMEN', N'أشعة بطن', N'Abdomen X-Ray', 1)
GO
INSERT [ref].[RadiologyExamTypes] ([RadiologyExamTypeID], [RadiologyExamCategoryID], [ExamCode], [ExamNameAr], [ExamNameEn], [IsActive]) VALUES (3, 2, N'US_ABDOMEN', N'سونار بطن', N'Abdominal Ultrasound', 1)
GO
INSERT [ref].[RadiologyExamTypes] ([RadiologyExamTypeID], [RadiologyExamCategoryID], [ExamCode], [ExamNameAr], [ExamNameEn], [IsActive]) VALUES (4, 2, N'US_KIDNEY', N'سونار كلى', N'Kidney Ultrasound', 1)
GO
INSERT [ref].[RadiologyExamTypes] ([RadiologyExamTypeID], [RadiologyExamCategoryID], [ExamCode], [ExamNameAr], [ExamNameEn], [IsActive]) VALUES (5, 3, N'ECHO_HEART', N'إيكو القلب', N'Echocardiography', 1)
GO
INSERT [ref].[RadiologyExamTypes] ([RadiologyExamTypeID], [RadiologyExamCategoryID], [ExamCode], [ExamNameAr], [ExamNameEn], [IsActive]) VALUES (6, 4, N'ECG_12_LEAD', N'تخطيط قلب', N'12 Lead ECG', 1)
GO
SET IDENTITY_INSERT [ref].[RadiologyExamTypes] OFF
GO
INSERT [ref].[ReferralStatuses] ([ReferralStatusID], [StatusCode], [StatusNameAr], [StatusNameEn], [IsFinal], [SortOrder]) VALUES (1, N'DRAFT', N'مسودة', N'Draft', 0, 1)
GO
INSERT [ref].[ReferralStatuses] ([ReferralStatusID], [StatusCode], [StatusNameAr], [StatusNameEn], [IsFinal], [SortOrder]) VALUES (2, N'SENT', N'مرسل', N'Sent', 0, 2)
GO
INSERT [ref].[ReferralStatuses] ([ReferralStatusID], [StatusCode], [StatusNameAr], [StatusNameEn], [IsFinal], [SortOrder]) VALUES (3, N'ACCEPTED', N'مقبول', N'Accepted', 0, 3)
GO
INSERT [ref].[ReferralStatuses] ([ReferralStatusID], [StatusCode], [StatusNameAr], [StatusNameEn], [IsFinal], [SortOrder]) VALUES (4, N'REJECTED', N'مرفوض', N'Rejected', 1, 4)
GO
INSERT [ref].[ReferralStatuses] ([ReferralStatusID], [StatusCode], [StatusNameAr], [StatusNameEn], [IsFinal], [SortOrder]) VALUES (5, N'COMPLETED', N'مكتمل', N'Completed', 1, 5)
GO
INSERT [ref].[ReferralStatuses] ([ReferralStatusID], [StatusCode], [StatusNameAr], [StatusNameEn], [IsFinal], [SortOrder]) VALUES (6, N'CANCELLED', N'ملغى', N'Cancelled', 1, 6)
GO
INSERT [ref].[SalaryTypes] ([SalaryTypeID], [SalaryCode], [SalaryNameAr], [SalaryNameEn], [IsActive]) VALUES (1, N'FIXED', N'مرتب ثابت', N'Fixed Salary', 1)
GO
INSERT [ref].[SalaryTypes] ([SalaryTypeID], [SalaryCode], [SalaryNameAr], [SalaryNameEn], [IsActive]) VALUES (2, N'HOURLY', N'بنظام الساعات', N'Hourly', 1)
GO
INSERT [ref].[SalaryTypes] ([SalaryTypeID], [SalaryCode], [SalaryNameAr], [SalaryNameEn], [IsActive]) VALUES (3, N'SHIFT_BASED', N'حسب الورديات', N'Shift Based', 1)
GO
INSERT [ref].[SalaryTypes] ([SalaryTypeID], [SalaryCode], [SalaryNameAr], [SalaryNameEn], [IsActive]) VALUES (4, N'OTHER', N'أخرى', N'Other', 1)
GO
INSERT [ref].[SampleTypes] ([SampleTypeID], [SampleTypeCode], [SampleTypeNameAr], [SampleTypeNameEn], [DefaultTubeColorAr], [IsActive]) VALUES (1, N'BLOOD_SERUM', N'دم - مصل', N'Blood Serum', N'أصفر', 1)
GO
INSERT [ref].[SampleTypes] ([SampleTypeID], [SampleTypeCode], [SampleTypeNameAr], [SampleTypeNameEn], [DefaultTubeColorAr], [IsActive]) VALUES (2, N'BLOOD_EDTA', N'دم - EDTA', N'Blood EDTA', N'بنفسجي', 1)
GO
INSERT [ref].[SampleTypes] ([SampleTypeID], [SampleTypeCode], [SampleTypeNameAr], [SampleTypeNameEn], [DefaultTubeColorAr], [IsActive]) VALUES (3, N'BLOOD_CITRATE', N'دم - سترات', N'Blood Citrate', N'أزرق', 1)
GO
INSERT [ref].[SampleTypes] ([SampleTypeID], [SampleTypeCode], [SampleTypeNameAr], [SampleTypeNameEn], [DefaultTubeColorAr], [IsActive]) VALUES (4, N'PLASMA', N'بلازما', N'Plasma', NULL, 1)
GO
INSERT [ref].[SampleTypes] ([SampleTypeID], [SampleTypeCode], [SampleTypeNameAr], [SampleTypeNameEn], [DefaultTubeColorAr], [IsActive]) VALUES (5, N'URINE', N'بول', N'Urine', NULL, 1)
GO
INSERT [ref].[SampleTypes] ([SampleTypeID], [SampleTypeCode], [SampleTypeNameAr], [SampleTypeNameEn], [DefaultTubeColorAr], [IsActive]) VALUES (6, N'SWAB', N'مسحة', N'Swab', NULL, 1)
GO
INSERT [ref].[SampleTypes] ([SampleTypeID], [SampleTypeCode], [SampleTypeNameAr], [SampleTypeNameEn], [DefaultTubeColorAr], [IsActive]) VALUES (7, N'OTHER', N'أخرى', N'Other', NULL, 1)
GO
SET IDENTITY_INSERT [ref].[SessionComplicationTypes] ON 

GO
INSERT [ref].[SessionComplicationTypes] ([SessionComplicationTypeID], [ComplicationCode], [ComplicationNameAr], [ComplicationNameEn], [DefaultSeverityID], [IsActive]) VALUES (1, N'HYPOTENSION', N'هبوط ضغط', N'Hypotension', NULL, 1)
GO
INSERT [ref].[SessionComplicationTypes] ([SessionComplicationTypeID], [ComplicationCode], [ComplicationNameAr], [ComplicationNameEn], [DefaultSeverityID], [IsActive]) VALUES (2, N'CONVULSIONS', N'تشنجات', N'Convulsions', NULL, 1)
GO
INSERT [ref].[SessionComplicationTypes] ([SessionComplicationTypeID], [ComplicationCode], [ComplicationNameAr], [ComplicationNameEn], [DefaultSeverityID], [IsActive]) VALUES (3, N'BLEEDING', N'نزيف', N'Bleeding', NULL, 1)
GO
INSERT [ref].[SessionComplicationTypes] ([SessionComplicationTypeID], [ComplicationCode], [ComplicationNameAr], [ComplicationNameEn], [DefaultSeverityID], [IsActive]) VALUES (4, N'DYSPNEA', N'ضيق تنفس', N'Dyspnea', NULL, 1)
GO
INSERT [ref].[SessionComplicationTypes] ([SessionComplicationTypeID], [ComplicationCode], [ComplicationNameAr], [ComplicationNameEn], [DefaultSeverityID], [IsActive]) VALUES (5, N'EMERGENCY_STOP', N'توقف الجلسة', N'Emergency Stop', NULL, 1)
GO
INSERT [ref].[SessionComplicationTypes] ([SessionComplicationTypeID], [ComplicationCode], [ComplicationNameAr], [ComplicationNameEn], [DefaultSeverityID], [IsActive]) VALUES (6, N'EMERGENCY_INTERVENTION', N'تدخل طارئ', N'Emergency Intervention', NULL, 1)
GO
INSERT [ref].[SessionComplicationTypes] ([SessionComplicationTypeID], [ComplicationCode], [ComplicationNameAr], [ComplicationNameEn], [DefaultSeverityID], [IsActive]) VALUES (7, N'CRAMPS', N'تقلصات', N'Cramps', NULL, 1)
GO
INSERT [ref].[SessionComplicationTypes] ([SessionComplicationTypeID], [ComplicationCode], [ComplicationNameAr], [ComplicationNameEn], [DefaultSeverityID], [IsActive]) VALUES (8, N'CHEST_PAIN', N'ألم صدر', N'Chest Pain', NULL, 1)
GO
SET IDENTITY_INSERT [ref].[SessionComplicationTypes] OFF
GO
INSERT [ref].[SessionOrderStatuses] ([SessionOrderStatusID], [StatusCode], [StatusNameAr], [StatusNameEn], [IsFinal], [SortOrder]) VALUES (1, N'REQUESTED', N'مطلوب', N'Requested', 0, 1)
GO
INSERT [ref].[SessionOrderStatuses] ([SessionOrderStatusID], [StatusCode], [StatusNameAr], [StatusNameEn], [IsFinal], [SortOrder]) VALUES (2, N'IN_PROGRESS', N'قيد التنفيذ', N'In Progress', 0, 2)
GO
INSERT [ref].[SessionOrderStatuses] ([SessionOrderStatusID], [StatusCode], [StatusNameAr], [StatusNameEn], [IsFinal], [SortOrder]) VALUES (3, N'COMPLETED', N'مكتمل', N'Completed', 1, 3)
GO
INSERT [ref].[SessionOrderStatuses] ([SessionOrderStatusID], [StatusCode], [StatusNameAr], [StatusNameEn], [IsFinal], [SortOrder]) VALUES (4, N'CANCELLED', N'ملغى', N'Cancelled', 1, 4)
GO
INSERT [ref].[SessionOrderStatuses] ([SessionOrderStatusID], [StatusCode], [StatusNameAr], [StatusNameEn], [IsFinal], [SortOrder]) VALUES (5, N'REJECTED', N'مرفوض', N'Rejected', 1, 5)
GO
INSERT [ref].[SessionOrderTypes] ([SessionOrderTypeID], [OrderTypeCode], [OrderTypeNameAr], [OrderTypeNameEn], [IsActive]) VALUES (1, N'LAB', N'تحاليل', N'Laboratory', 1)
GO
INSERT [ref].[SessionOrderTypes] ([SessionOrderTypeID], [OrderTypeCode], [OrderTypeNameAr], [OrderTypeNameEn], [IsActive]) VALUES (2, N'RADIOLOGY', N'أشعة', N'Radiology', 1)
GO
INSERT [ref].[SessionOrderTypes] ([SessionOrderTypeID], [OrderTypeCode], [OrderTypeNameAr], [OrderTypeNameEn], [IsActive]) VALUES (3, N'MEDICATION', N'دواء أثناء الجلسة', N'Session Medication', 1)
GO
INSERT [ref].[SessionOrderTypes] ([SessionOrderTypeID], [OrderTypeCode], [OrderTypeNameAr], [OrderTypeNameEn], [IsActive]) VALUES (4, N'PROCEDURE', N'إجراء طبي', N'Procedure', 1)
GO
INSERT [ref].[SessionOrderTypes] ([SessionOrderTypeID], [OrderTypeCode], [OrderTypeNameAr], [OrderTypeNameEn], [IsActive]) VALUES (5, N'OTHER', N'أخرى', N'Other', 1)
GO
SET IDENTITY_INSERT [ref].[ShiftTypes] ON 

GO
INSERT [ref].[ShiftTypes] ([ShiftTypeID], [ShiftCode], [ShiftNameAr], [ShiftNameEn], [DefaultStartTime], [DefaultEndTime], [SortOrder], [IsActive]) VALUES (1, N'MORNING', N'الفترة الصباحية', N'Morning', CAST(N'07:00:00' AS Time), CAST(N'11:00:00' AS Time), 1, 1)
GO
INSERT [ref].[ShiftTypes] ([ShiftTypeID], [ShiftCode], [ShiftNameAr], [ShiftNameEn], [DefaultStartTime], [DefaultEndTime], [SortOrder], [IsActive]) VALUES (2, N'MIDDAY', N'فترة الظهيرة', N'Midday', CAST(N'11:30:00' AS Time), CAST(N'15:30:00' AS Time), 2, 1)
GO
INSERT [ref].[ShiftTypes] ([ShiftTypeID], [ShiftCode], [ShiftNameAr], [ShiftNameEn], [DefaultStartTime], [DefaultEndTime], [SortOrder], [IsActive]) VALUES (3, N'EVENING', N'الفترة المسائية', N'Evening', CAST(N'16:00:00' AS Time), CAST(N'20:00:00' AS Time), 3, 1)
GO
SET IDENTITY_INSERT [ref].[ShiftTypes] OFF
GO
INSERT [ref].[StaffCategories] ([StaffCategoryID], [CategoryCode], [CategoryNameAr], [CategoryNameEn], [IsClinical], [SortOrder], [IsActive]) VALUES (1, N'DOCTOR', N'طبيب', N'Doctor', 1, 1, 1)
GO
INSERT [ref].[StaffCategories] ([StaffCategoryID], [CategoryCode], [CategoryNameAr], [CategoryNameEn], [IsClinical], [SortOrder], [IsActive]) VALUES (2, N'NURSE', N'ممرض', N'Nurse', 1, 2, 1)
GO
INSERT [ref].[StaffCategories] ([StaffCategoryID], [CategoryCode], [CategoryNameAr], [CategoryNameEn], [IsClinical], [SortOrder], [IsActive]) VALUES (3, N'PARAMEDIC', N'مسعف', N'Paramedic', 1, 3, 1)
GO
INSERT [ref].[StaffCategories] ([StaffCategoryID], [CategoryCode], [CategoryNameAr], [CategoryNameEn], [IsClinical], [SortOrder], [IsActive]) VALUES (4, N'ADMINISTRATIVE', N'إداري', N'Administrative', 0, 4, 1)
GO
INSERT [ref].[StaffCategories] ([StaffCategoryID], [CategoryCode], [CategoryNameAr], [CategoryNameEn], [IsClinical], [SortOrder], [IsActive]) VALUES (5, N'LAB_TECHNICIAN', N'فني تحاليل', N'Lab Technician', 1, 5, 1)
GO
INSERT [ref].[StaffCategories] ([StaffCategoryID], [CategoryCode], [CategoryNameAr], [CategoryNameEn], [IsClinical], [SortOrder], [IsActive]) VALUES (6, N'RADIOLOGY_TECHNICIAN', N'فني أشعة', N'Radiology Technician', 1, 6, 1)
GO
INSERT [ref].[StaffCategories] ([StaffCategoryID], [CategoryCode], [CategoryNameAr], [CategoryNameEn], [IsClinical], [SortOrder], [IsActive]) VALUES (7, N'STORE_MANAGER', N'مسؤول مخزن', N'Store Manager', 0, 7, 1)
GO
INSERT [ref].[StaffCategories] ([StaffCategoryID], [CategoryCode], [CategoryNameAr], [CategoryNameEn], [IsClinical], [SortOrder], [IsActive]) VALUES (8, N'RECEPTION', N'استعلامات', N'Reception', 0, 8, 1)
GO
INSERT [ref].[StaffCategories] ([StaffCategoryID], [CategoryCode], [CategoryNameAr], [CategoryNameEn], [IsClinical], [SortOrder], [IsActive]) VALUES (9, N'OTHER', N'أخرى', N'Other', 0, 99, 1)
GO
SET IDENTITY_INSERT [ref].[UnitsOfMeasure] ON 

GO
INSERT [ref].[UnitsOfMeasure] ([UnitID], [UnitCode], [UnitNameAr], [UnitNameEn], [IsActive]) VALUES (1, N'mg', N'ملجم', N'mg', 1)
GO
INSERT [ref].[UnitsOfMeasure] ([UnitID], [UnitCode], [UnitNameAr], [UnitNameEn], [IsActive]) VALUES (2, N'g', N'جرام', N'g', 1)
GO
INSERT [ref].[UnitsOfMeasure] ([UnitID], [UnitCode], [UnitNameAr], [UnitNameEn], [IsActive]) VALUES (3, N'ml', N'مل', N'ml', 1)
GO
INSERT [ref].[UnitsOfMeasure] ([UnitID], [UnitCode], [UnitNameAr], [UnitNameEn], [IsActive]) VALUES (4, N'L', N'لتر', N'L', 1)
GO
INSERT [ref].[UnitsOfMeasure] ([UnitID], [UnitCode], [UnitNameAr], [UnitNameEn], [IsActive]) VALUES (5, N'IU', N'وحدة دولية', N'IU', 1)
GO
INSERT [ref].[UnitsOfMeasure] ([UnitID], [UnitCode], [UnitNameAr], [UnitNameEn], [IsActive]) VALUES (6, N'tab', N'قرص', N'Tablet', 1)
GO
INSERT [ref].[UnitsOfMeasure] ([UnitID], [UnitCode], [UnitNameAr], [UnitNameEn], [IsActive]) VALUES (7, N'vial', N'فيال', N'Vial', 1)
GO
INSERT [ref].[UnitsOfMeasure] ([UnitID], [UnitCode], [UnitNameAr], [UnitNameEn], [IsActive]) VALUES (8, N'pcs', N'قطعة', N'Pieces', 1)
GO
INSERT [ref].[UnitsOfMeasure] ([UnitID], [UnitCode], [UnitNameAr], [UnitNameEn], [IsActive]) VALUES (9, N'mmol/L', N'مليمول/لتر', N'mmol/L', 1)
GO
INSERT [ref].[UnitsOfMeasure] ([UnitID], [UnitCode], [UnitNameAr], [UnitNameEn], [IsActive]) VALUES (10, N'mg/dL', N'ملجم/ديسيلتر', N'mg/dL', 1)
GO
INSERT [ref].[UnitsOfMeasure] ([UnitID], [UnitCode], [UnitNameAr], [UnitNameEn], [IsActive]) VALUES (11, N'g/dL', N'جرام/ديسيلتر', N'g/dL', 1)
GO
INSERT [ref].[UnitsOfMeasure] ([UnitID], [UnitCode], [UnitNameAr], [UnitNameEn], [IsActive]) VALUES (12, N'U/L', N'وحدة/لتر', N'Units per litre', 1)
GO
INSERT [ref].[UnitsOfMeasure] ([UnitID], [UnitCode], [UnitNameAr], [UnitNameEn], [IsActive]) VALUES (13, N'pg/mL', N'بيكوغرام/مل', N'Picograms per millilitre', 1)
GO
INSERT [ref].[UnitsOfMeasure] ([UnitID], [UnitCode], [UnitNameAr], [UnitNameEn], [IsActive]) VALUES (14, N'ng/mL', N'نانوغرام/مل', N'Nanograms per millilitre', 1)
GO
INSERT [ref].[UnitsOfMeasure] ([UnitID], [UnitCode], [UnitNameAr], [UnitNameEn], [IsActive]) VALUES (15, N'ug/dL', N'ميكروغرام/ديسيلتر', N'Micrograms per decilitre', 1)
GO
INSERT [ref].[UnitsOfMeasure] ([UnitID], [UnitCode], [UnitNameAr], [UnitNameEn], [IsActive]) VALUES (16, N'%', N'نسبة مئوية', N'Percent', 1)
GO
INSERT [ref].[UnitsOfMeasure] ([UnitID], [UnitCode], [UnitNameAr], [UnitNameEn], [IsActive]) VALUES (17, N'fL', N'فيمتولتر', N'Femtolitre', 1)
GO
INSERT [ref].[UnitsOfMeasure] ([UnitID], [UnitCode], [UnitNameAr], [UnitNameEn], [IsActive]) VALUES (18, N'pg', N'بيكوغرام', N'Picograms', 1)
GO
INSERT [ref].[UnitsOfMeasure] ([UnitID], [UnitCode], [UnitNameAr], [UnitNameEn], [IsActive]) VALUES (19, N'10^3/uL', N'ألف/ميكرولتر', N'Thousand per microlitre', 1)
GO
INSERT [ref].[UnitsOfMeasure] ([UnitID], [UnitCode], [UnitNameAr], [UnitNameEn], [IsActive]) VALUES (20, N'10^6/uL', N'مليون/ميكرولتر', N'Million per microlitre', 1)
GO
INSERT [ref].[UnitsOfMeasure] ([UnitID], [UnitCode], [UnitNameAr], [UnitNameEn], [IsActive]) VALUES (21, N'mIU/mL', N'ملي وحدة دولية/مل', N'Milli-international units per millilitre', 1)
GO
INSERT [ref].[UnitsOfMeasure] ([UnitID], [UnitCode], [UnitNameAr], [UnitNameEn], [IsActive]) VALUES (22, N'mg/L', N'ملغم/لتر', N'Milligrams per litre', 1)
GO
SET IDENTITY_INSERT [ref].[UnitsOfMeasure] OFF
GO
SET IDENTITY_INSERT [sec].[PasswordPolicies] ON 

GO
INSERT [sec].[PasswordPolicies] ([PasswordPolicyID], [PolicyName], [MinLength], [RequireUpper], [RequireLower], [RequireDigit], [RequireSpecial], [MaxFailedAttempts], [LockMinutes], [SessionTimeoutMinutes], [IsActive]) VALUES (1, N'السياسة الافتراضية', 6, 0, 0, 0, 0, 5, 15, 60, 1)
GO
SET IDENTITY_INSERT [sec].[PasswordPolicies] OFF
GO
SET IDENTITY_INSERT [sec].[Permissions] ON 

GO
INSERT [sec].[Permissions] ([PermissionID], [PermissionCode], [PermissionNameAr], [ModuleCode], [IsActive], [PermissionNameEn], [OperationType], [DescriptionAr], [RequiresAudit], [SortOrder]) VALUES (195, N'ALERT.MANAGE', N'إدارة التنبيهات', N'ALERT', 1, N'Manage alerts', N'MANAGE', N'تأكيد التنبيهات وإدارة قواعدها.', 1, 1410)
GO
INSERT [sec].[Permissions] ([PermissionID], [PermissionCode], [PermissionNameAr], [ModuleCode], [IsActive], [PermissionNameEn], [OperationType], [DescriptionAr], [RequiresAudit], [SortOrder]) VALUES (196, N'ALERT.VIEW', N'عرض التنبيهات', N'ALERT', 1, N'View alerts', N'VIEW', N'عرض التنبيهات الطبية والتشغيلية.', 0, 1400)
GO
INSERT [sec].[Permissions] ([PermissionID], [PermissionCode], [PermissionNameAr], [ModuleCode], [IsActive], [PermissionNameEn], [OperationType], [DescriptionAr], [RequiresAudit], [SortOrder]) VALUES (197, N'AUDIT.VIEW', N'عرض سجل التدقيق', N'AUDIT', 1, N'View audit log', N'VIEW', N'عرض سجل العمليات والتدقيق.', 0, 1500)
GO
INSERT [sec].[Permissions] ([PermissionID], [PermissionCode], [PermissionNameAr], [ModuleCode], [IsActive], [PermissionNameEn], [OperationType], [DescriptionAr], [RequiresAudit], [SortOrder]) VALUES (198, N'DASHBOARD.VIEW', N'عرض لوحة التحكم', N'DASHBOARD', 1, N'View dashboard', N'VIEW', N'عرض المؤشرات والتنبيهات العامة.', 0, 10)
GO
INSERT [sec].[Permissions] ([PermissionID], [PermissionCode], [PermissionNameAr], [ModuleCode], [IsActive], [PermissionNameEn], [OperationType], [DescriptionAr], [RequiresAudit], [SortOrder]) VALUES (199, N'DEVICE.MANAGE', N'إدارة الأجهزة والصيانة', N'DEVICE', 1, N'Manage devices', N'MANAGE', N'إدارة الأجهزة والحالة والصيانة.', 1, 1210)
GO
INSERT [sec].[Permissions] ([PermissionID], [PermissionCode], [PermissionNameAr], [ModuleCode], [IsActive], [PermissionNameEn], [OperationType], [DescriptionAr], [RequiresAudit], [SortOrder]) VALUES (200, N'DEVICE.VIEW', N'عرض الأجهزة', N'DEVICE', 1, N'View devices', N'VIEW', N'عرض أجهزة الغسيل وحالاتها.', 0, 1200)
GO
INSERT [sec].[Permissions] ([PermissionID], [PermissionCode], [PermissionNameAr], [ModuleCode], [IsActive], [PermissionNameEn], [OperationType], [DescriptionAr], [RequiresAudit], [SortOrder]) VALUES (201, N'EMR.MANAGE', N'إدارة الملف الطبي', N'EMR', 1, N'Manage EMR', N'MANAGE', N'تسجيل التشخيصات والزيارات والخطط والتحويلات.', 1, 410)
GO
INSERT [sec].[Permissions] ([PermissionID], [PermissionCode], [PermissionNameAr], [ModuleCode], [IsActive], [PermissionNameEn], [OperationType], [DescriptionAr], [RequiresAudit], [SortOrder]) VALUES (202, N'EMR.VIEW', N'عرض الملف الطبي', N'EMR', 1, N'View EMR', N'VIEW', N'عرض الملف الطبي والزيارات والتشخيصات.', 0, 400)
GO
INSERT [sec].[Permissions] ([PermissionID], [PermissionCode], [PermissionNameAr], [ModuleCode], [IsActive], [PermissionNameEn], [OperationType], [DescriptionAr], [RequiresAudit], [SortOrder]) VALUES (203, N'INFECTION.MANAGE', N'إدارة مكافحة العدوى', N'INFECTION', 1, N'Manage infection control', N'MANAGE', N'إدارة التصنيف والعزل والحوادث.', 1, 910)
GO
INSERT [sec].[Permissions] ([PermissionID], [PermissionCode], [PermissionNameAr], [ModuleCode], [IsActive], [PermissionNameEn], [OperationType], [DescriptionAr], [RequiresAudit], [SortOrder]) VALUES (204, N'INFECTION.VIEW', N'عرض مكافحة العدوى', N'INFECTION', 1, N'View infection control', N'VIEW', N'عرض حالات العدوى ولوحاتها.', 0, 900)
GO
INSERT [sec].[Permissions] ([PermissionID], [PermissionCode], [PermissionNameAr], [ModuleCode], [IsActive], [PermissionNameEn], [OperationType], [DescriptionAr], [RequiresAudit], [SortOrder]) VALUES (205, N'INVENTORY.MANAGE', N'إدارة المخزون', N'INVENTORY', 1, N'Manage inventory', N'MANAGE', N'إدارة الأصناف والدفعات والموردين.', 1, 1110)
GO
INSERT [sec].[Permissions] ([PermissionID], [PermissionCode], [PermissionNameAr], [ModuleCode], [IsActive], [PermissionNameEn], [OperationType], [DescriptionAr], [RequiresAudit], [SortOrder]) VALUES (206, N'INVENTORY.STOCK', N'حركات المخزون', N'INVENTORY', 1, N'Stock movements', N'MANAGE', N'توريد وصرف وتسوية ونقل المخزون.', 1, 1120)
GO
INSERT [sec].[Permissions] ([PermissionID], [PermissionCode], [PermissionNameAr], [ModuleCode], [IsActive], [PermissionNameEn], [OperationType], [DescriptionAr], [RequiresAudit], [SortOrder]) VALUES (207, N'INVENTORY.VIEW', N'عرض المخزون', N'INVENTORY', 1, N'View inventory', N'VIEW', N'عرض الأرصدة والحركات والتنبيهات.', 0, 1100)
GO
INSERT [sec].[Permissions] ([PermissionID], [PermissionCode], [PermissionNameAr], [ModuleCode], [IsActive], [PermissionNameEn], [OperationType], [DescriptionAr], [RequiresAudit], [SortOrder]) VALUES (208, N'LAB.MANAGE', N'إدارة المختبر', N'LAB', 1, N'Manage lab', N'MANAGE', N'إدارة طلبات التحاليل والعينات.', 1, 710)
GO
INSERT [sec].[Permissions] ([PermissionID], [PermissionCode], [PermissionNameAr], [ModuleCode], [IsActive], [PermissionNameEn], [OperationType], [DescriptionAr], [RequiresAudit], [SortOrder]) VALUES (209, N'LAB.RESULTS', N'إدخال واعتماد نتائج المختبر', N'LAB', 1, N'Manage lab results', N'APPROVE', N'إدخال وتعديل واعتماد نتائج التحاليل.', 1, 720)
GO
INSERT [sec].[Permissions] ([PermissionID], [PermissionCode], [PermissionNameAr], [ModuleCode], [IsActive], [PermissionNameEn], [OperationType], [DescriptionAr], [RequiresAudit], [SortOrder]) VALUES (210, N'LAB.VIEW', N'عرض المختبر', N'LAB', 1, N'View lab', N'VIEW', N'عرض طلبات ونتائج التحاليل.', 0, 700)
GO
INSERT [sec].[Permissions] ([PermissionID], [PermissionCode], [PermissionNameAr], [ModuleCode], [IsActive], [PermissionNameEn], [OperationType], [DescriptionAr], [RequiresAudit], [SortOrder]) VALUES (211, N'PATIENT.ARCHIVE', N'أرشفة مستندات المرضى', N'PATIENT', 1, N'Patient archive', N'MANAGE', N'رفع وإدارة مستندات وموافقات المرضى.', 1, 120)
GO
INSERT [sec].[Permissions] ([PermissionID], [PermissionCode], [PermissionNameAr], [ModuleCode], [IsActive], [PermissionNameEn], [OperationType], [DescriptionAr], [RequiresAudit], [SortOrder]) VALUES (212, N'PATIENT.CARD', N'إدارة البطاقة الذكية', N'PATIENT', 1, N'Manage smart card', N'MANAGE', N'إصدار ومسح بطاقة المريض و QR.', 1, 130)
GO
INSERT [sec].[Permissions] ([PermissionID], [PermissionCode], [PermissionNameAr], [ModuleCode], [IsActive], [PermissionNameEn], [OperationType], [DescriptionAr], [RequiresAudit], [SortOrder]) VALUES (213, N'PATIENT.MANAGE', N'إدارة المرضى', N'PATIENT', 1, N'Manage patients', N'MANAGE', N'إضافة وتعديل بيانات المرضى وجهات الاتصال.', 1, 110)
GO
INSERT [sec].[Permissions] ([PermissionID], [PermissionCode], [PermissionNameAr], [ModuleCode], [IsActive], [PermissionNameEn], [OperationType], [DescriptionAr], [RequiresAudit], [SortOrder]) VALUES (214, N'PATIENT.VIEW', N'عرض المرضى', N'PATIENT', 1, N'View patients', N'VIEW', N'عرض بيانات المرضى والبطاقة المختصرة.', 0, 100)
GO
INSERT [sec].[Permissions] ([PermissionID], [PermissionCode], [PermissionNameAr], [ModuleCode], [IsActive], [PermissionNameEn], [OperationType], [DescriptionAr], [RequiresAudit], [SortOrder]) VALUES (215, N'PHARMACY.APPROVE_BAG', N'اعتماد شنطة الدواء الشهرية', N'PHARMACY', 1, N'Approve medication bag', N'APPROVE', N'اعتماد شنطة الدواء الشهرية من الطبيب.', 1, 1020)
GO
INSERT [sec].[Permissions] ([PermissionID], [PermissionCode], [PermissionNameAr], [ModuleCode], [IsActive], [PermissionNameEn], [OperationType], [DescriptionAr], [RequiresAudit], [SortOrder]) VALUES (216, N'PHARMACY.MANAGE', N'إدارة الصيدلية', N'PHARMACY', 1, N'Manage pharmacy', N'MANAGE', N'إدارة الأدوية والصرف وشنط الدواء الشهرية.', 1, 1010)
GO
INSERT [sec].[Permissions] ([PermissionID], [PermissionCode], [PermissionNameAr], [ModuleCode], [IsActive], [PermissionNameEn], [OperationType], [DescriptionAr], [RequiresAudit], [SortOrder]) VALUES (217, N'PHARMACY.VIEW', N'عرض الصيدلية', N'PHARMACY', 1, N'View pharmacy', N'VIEW', N'عرض الأدوية وعمليات الصرف.', 0, 1000)
GO
INSERT [sec].[Permissions] ([PermissionID], [PermissionCode], [PermissionNameAr], [ModuleCode], [IsActive], [PermissionNameEn], [OperationType], [DescriptionAr], [RequiresAudit], [SortOrder]) VALUES (218, N'PRESCRIPTION.APPROVE', N'اعتماد وصفات الغسيل', N'PRESCRIPTION', 1, N'Approve prescriptions', N'APPROVE', N'اعتماد وتوقيع وصفات الغسيل.', 1, 520)
GO
INSERT [sec].[Permissions] ([PermissionID], [PermissionCode], [PermissionNameAr], [ModuleCode], [IsActive], [PermissionNameEn], [OperationType], [DescriptionAr], [RequiresAudit], [SortOrder]) VALUES (219, N'PRESCRIPTION.MANAGE', N'إدارة وصفات الغسيل', N'PRESCRIPTION', 1, N'Manage prescriptions', N'MANAGE', N'إنشاء وتعديل وصفات الغسيل والأدوية والأعراض.', 1, 510)
GO
INSERT [sec].[Permissions] ([PermissionID], [PermissionCode], [PermissionNameAr], [ModuleCode], [IsActive], [PermissionNameEn], [OperationType], [DescriptionAr], [RequiresAudit], [SortOrder]) VALUES (220, N'PRESCRIPTION.VIEW', N'عرض وصفات الغسيل', N'PRESCRIPTION', 1, N'View prescriptions', N'VIEW', N'عرض وصفات الغسيل الحالية والسابقة.', 0, 500)
GO
INSERT [sec].[Permissions] ([PermissionID], [PermissionCode], [PermissionNameAr], [ModuleCode], [IsActive], [PermissionNameEn], [OperationType], [DescriptionAr], [RequiresAudit], [SortOrder]) VALUES (221, N'RADIOLOGY.MANAGE', N'إدارة الأشعة', N'RADIOLOGY', 1, N'Manage radiology', N'MANAGE', N'إدارة طلبات ونتائج الأشعة.', 1, 810)
GO
INSERT [sec].[Permissions] ([PermissionID], [PermissionCode], [PermissionNameAr], [ModuleCode], [IsActive], [PermissionNameEn], [OperationType], [DescriptionAr], [RequiresAudit], [SortOrder]) VALUES (222, N'RADIOLOGY.VIEW', N'عرض الأشعة', N'RADIOLOGY', 1, N'View radiology', N'VIEW', N'عرض طلبات ونتائج الأشعة.', 0, 800)
GO
INSERT [sec].[Permissions] ([PermissionID], [PermissionCode], [PermissionNameAr], [ModuleCode], [IsActive], [PermissionNameEn], [OperationType], [DescriptionAr], [RequiresAudit], [SortOrder]) VALUES (223, N'REPORT.EXPORT', N'تصدير التقارير', N'REPORT', 1, N'Export reports', N'EXPORT', N'تصدير التقارير إلى PDF أو Excel.', 1, 1310)
GO
INSERT [sec].[Permissions] ([PermissionID], [PermissionCode], [PermissionNameAr], [ModuleCode], [IsActive], [PermissionNameEn], [OperationType], [DescriptionAr], [RequiresAudit], [SortOrder]) VALUES (224, N'REPORT.VIEW', N'عرض التقارير', N'REPORT', 1, N'View reports', N'VIEW', N'عرض التقارير الطبية والإدارية.', 0, 1300)
GO
INSERT [sec].[Permissions] ([PermissionID], [PermissionCode], [PermissionNameAr], [ModuleCode], [IsActive], [PermissionNameEn], [OperationType], [DescriptionAr], [RequiresAudit], [SortOrder]) VALUES (225, N'SECURITY.MANAGE', N'إدارة المستخدمين والصلاحيات', N'SECURITY', 1, N'Manage users and permissions', N'MANAGE', N'إدارة المستخدمين والأدوار وربط الصلاحيات.', 1, 310)
GO
INSERT [sec].[Permissions] ([PermissionID], [PermissionCode], [PermissionNameAr], [ModuleCode], [IsActive], [PermissionNameEn], [OperationType], [DescriptionAr], [RequiresAudit], [SortOrder]) VALUES (226, N'SECURITY.VIEW', N'عرض المستخدمين والصلاحيات', N'SECURITY', 1, N'View users and permissions', N'VIEW', N'عرض المستخدمين والأدوار والصلاحيات.', 0, 300)
GO
INSERT [sec].[Permissions] ([PermissionID], [PermissionCode], [PermissionNameAr], [ModuleCode], [IsActive], [PermissionNameEn], [OperationType], [DescriptionAr], [RequiresAudit], [SortOrder]) VALUES (227, N'SESSION.ATTENDANCE', N'حضور وغياب الجلسات', N'SESSION', 1, N'Session attendance', N'MANAGE', N'تسجيل حضور وغياب المرضى عن جلسات الغسيل.', 1, 640)
GO
INSERT [sec].[Permissions] ([PermissionID], [PermissionCode], [PermissionNameAr], [ModuleCode], [IsActive], [PermissionNameEn], [OperationType], [DescriptionAr], [RequiresAudit], [SortOrder]) VALUES (228, N'SESSION.MANAGE', N'إدارة جلسات الغسيل', N'SESSION', 1, N'Manage sessions', N'MANAGE', N'إنشاء وبدء وإغلاق وإلغاء الجلسات.', 1, 610)
GO
INSERT [sec].[Permissions] ([PermissionID], [PermissionCode], [PermissionNameAr], [ModuleCode], [IsActive], [PermissionNameEn], [OperationType], [DescriptionAr], [RequiresAudit], [SortOrder]) VALUES (229, N'SESSION.MONITOR', N'متابعة قراءات الجلسة', N'SESSION', 1, N'Monitor session', N'MANAGE', N'تسجيل القراءات والأحداث والطوارئ أثناء الجلسة.', 1, 620)
GO
INSERT [sec].[Permissions] ([PermissionID], [PermissionCode], [PermissionNameAr], [ModuleCode], [IsActive], [PermissionNameEn], [OperationType], [DescriptionAr], [RequiresAudit], [SortOrder]) VALUES (230, N'SESSION.ORDERS', N'إدارة طلبات الجلسة', N'SESSION', 1, N'Manage session orders', N'MANAGE', N'طلبات التحاليل والأشعة والأدوية والإجراءات داخل الجلسة.', 1, 630)
GO
INSERT [sec].[Permissions] ([PermissionID], [PermissionCode], [PermissionNameAr], [ModuleCode], [IsActive], [PermissionNameEn], [OperationType], [DescriptionAr], [RequiresAudit], [SortOrder]) VALUES (231, N'SESSION.VIEW', N'عرض جلسات الغسيل', N'SESSION', 1, N'View sessions', N'VIEW', N'عرض جلسات الغسيل اليومية والسابقة.', 0, 600)
GO
INSERT [sec].[Permissions] ([PermissionID], [PermissionCode], [PermissionNameAr], [ModuleCode], [IsActive], [PermissionNameEn], [OperationType], [DescriptionAr], [RequiresAudit], [SortOrder]) VALUES (232, N'STAFF.MANAGE', N'إدارة الموظفين', N'STAFF', 1, N'Manage staff', N'MANAGE', N'إضافة وتعديل الموظفين والتخصصات وساعات العمل.', 1, 210)
GO
INSERT [sec].[Permissions] ([PermissionID], [PermissionCode], [PermissionNameAr], [ModuleCode], [IsActive], [PermissionNameEn], [OperationType], [DescriptionAr], [RequiresAudit], [SortOrder]) VALUES (233, N'STAFF.VIEW', N'عرض الموظفين', N'STAFF', 1, N'View staff', N'VIEW', N'عرض بيانات الكوادر والموظفين.', 0, 200)
GO
INSERT [sec].[Permissions] ([PermissionID], [PermissionCode], [PermissionNameAr], [ModuleCode], [IsActive], [PermissionNameEn], [OperationType], [DescriptionAr], [RequiresAudit], [SortOrder]) VALUES (234, N'SYSTEM.BACKUP', N'النسخ الاحتياطي', N'SYSTEM', 1, N'Backup management', N'MANAGE', N'إدارة ومتابعة النسخ الاحتياطي.', 1, 1610)
GO
INSERT [sec].[Permissions] ([PermissionID], [PermissionCode], [PermissionNameAr], [ModuleCode], [IsActive], [PermissionNameEn], [OperationType], [DescriptionAr], [RequiresAudit], [SortOrder]) VALUES (235, N'SYSTEM.SETTINGS', N'إعدادات النظام', N'SYSTEM', 1, N'System settings', N'MANAGE', N'إدارة الإعدادات والقوائم المرجعية والجهات الخارجية.', 1, 1600)
GO
INSERT [sec].[Permissions] ([PermissionID], [PermissionCode], [PermissionNameAr], [ModuleCode], [IsActive], [PermissionNameEn], [OperationType], [DescriptionAr], [RequiresAudit], [SortOrder]) VALUES (236, N'DOCTOR.WORKSPACE', N'مساحة الطبيب', N'DOCTOR', 1, N'Doctor workspace', N'VIEW', N'عرض مرضى الطبيب وجلسات اليوم والتحاليل المعلقة والحرجة.', 0, 145)
GO
INSERT [sec].[Permissions] ([PermissionID], [PermissionCode], [PermissionNameAr], [ModuleCode], [IsActive], [PermissionNameEn], [OperationType], [DescriptionAr], [RequiresAudit], [SortOrder]) VALUES (237, N'PATIENT.VIEW.ALL', N'عرض جميع المرضى', N'PATIENT', 1, N'View all patients', N'VIEW', N'السماح بعرض مرضى كل الأطباء عند الحاجة الإدارية أو الإشرافية.', 0, 146)
GO
INSERT [sec].[Permissions] ([PermissionID], [PermissionCode], [PermissionNameAr], [ModuleCode], [IsActive], [PermissionNameEn], [OperationType], [DescriptionAr], [RequiresAudit], [SortOrder]) VALUES (238, N'SESSION.APPROVE', N'اعتماد وإغلاق الجلسات', N'SESSION', 1, N'Approve dialysis sessions', N'APPROVE', N'اعتماد الجلسة ومنع تعديلها.', 1, 380)
GO
INSERT [sec].[Permissions] ([PermissionID], [PermissionCode], [PermissionNameAr], [ModuleCode], [IsActive], [PermissionNameEn], [OperationType], [DescriptionAr], [RequiresAudit], [SortOrder]) VALUES (239, N'LAB.ORDER.ADJUST', N'تعديل طلبات التحاليل من المختبر', N'LAB', 1, N'Adjust lab orders', N'UPDATE', N'إضافة أو إلغاء تحليل من شاشة المختبر.', 1, 470)
GO
INSERT [sec].[Permissions] ([PermissionID], [PermissionCode], [PermissionNameAr], [ModuleCode], [IsActive], [PermissionNameEn], [OperationType], [DescriptionAr], [RequiresAudit], [SortOrder]) VALUES (240, N'MANAGEMENT.DOCTORS', N'متابعة أداء الأطباء', N'REPORT', 1, N'Doctor performance monitor', N'VIEW', N'متابعة الأطباء والحالات النشطة.', 0, 720)
GO
INSERT [sec].[Permissions] ([PermissionID], [PermissionCode], [PermissionNameAr], [ModuleCode], [IsActive], [PermissionNameEn], [OperationType], [DescriptionAr], [RequiresAudit], [SortOrder]) VALUES (241, N'PATIENT.SEARCH.ADVANCED', N'البحث المتقدم عن المرضى', N'PATIENT', 1, N'Advanced patient search', N'VIEW', N'استخدام فلاتر البحث المتقدم.', 0, 215)
GO
INSERT [sec].[Permissions] ([PermissionID], [PermissionCode], [PermissionNameAr], [ModuleCode], [IsActive], [PermissionNameEn], [OperationType], [DescriptionAr], [RequiresAudit], [SortOrder]) VALUES (242, N'MACHINE.VIEW', N'عرض أجهزة الغسيل', N'DEVICE', 1, N'View dialysis machines', N'VIEW', N'عرض أجهزة الغسيل وسجل الاستخدام.', 0, 610)
GO
INSERT [sec].[Permissions] ([PermissionID], [PermissionCode], [PermissionNameAr], [ModuleCode], [IsActive], [PermissionNameEn], [OperationType], [DescriptionAr], [RequiresAudit], [SortOrder]) VALUES (243, N'MACHINE.MANAGE', N'إدارة أجهزة الغسيل', N'DEVICE', 1, N'Manage dialysis machines', N'UPDATE', N'إضافة وتعديل وتعطيل أجهزة الغسيل.', 1, 620)
GO
INSERT [sec].[Permissions] ([PermissionID], [PermissionCode], [PermissionNameAr], [ModuleCode], [IsActive], [PermissionNameEn], [OperationType], [DescriptionAr], [RequiresAudit], [SortOrder]) VALUES (244, N'INVENTORY.RECEIPTS', N'فواتير توريد المخزون', N'INVENTORY', 1, N'Inventory receipts', N'CREATE', N'إدارة فواتير التوريد والدفعات.', 1, 520)
GO
INSERT [sec].[Permissions] ([PermissionID], [PermissionCode], [PermissionNameAr], [ModuleCode], [IsActive], [PermissionNameEn], [OperationType], [DescriptionAr], [RequiresAudit], [SortOrder]) VALUES (245, N'INVENTORY.ISSUES', N'فواتير صرف المخزون', N'INVENTORY', 1, N'Inventory issue vouchers', N'CREATE', N'إدارة فواتير الصرف والخصم من المخزون.', 1, 530)
GO
INSERT [sec].[Permissions] ([PermissionID], [PermissionCode], [PermissionNameAr], [ModuleCode], [IsActive], [PermissionNameEn], [OperationType], [DescriptionAr], [RequiresAudit], [SortOrder]) VALUES (246, N'INVENTORY.COUNT', N'إدارة الجرد والتسويات', N'INVENTORY', 1, N'Inventory count and adjustments', N'MANAGE', N'إنشاء واعتماد الجرد والتسويات المخزنية.', 1, 540)
GO
INSERT [sec].[Permissions] ([PermissionID], [PermissionCode], [PermissionNameAr], [ModuleCode], [IsActive], [PermissionNameEn], [OperationType], [DescriptionAr], [RequiresAudit], [SortOrder]) VALUES (247, N'INVENTORY.REPORTS', N'تقارير المخزون والتكاليف', N'INVENTORY', 1, N'Inventory and costing reports', N'VIEW', N'تقارير استهلاك المرضى والجلسات والأطباء والأجهزة.', 0, 550)
GO
INSERT [sec].[Permissions] ([PermissionID], [PermissionCode], [PermissionNameAr], [ModuleCode], [IsActive], [PermissionNameEn], [OperationType], [DescriptionAr], [RequiresAudit], [SortOrder]) VALUES (248, N'INVENTORY.ITEM.CREATE', N'إضافة صنف', N'INVENTORY', 1, N'INVENTORY.ITEM.CREATE', N'CREATE', N'إضافة صنف', 1, 551)
GO
INSERT [sec].[Permissions] ([PermissionID], [PermissionCode], [PermissionNameAr], [ModuleCode], [IsActive], [PermissionNameEn], [OperationType], [DescriptionAr], [RequiresAudit], [SortOrder]) VALUES (249, N'INVENTORY.ITEM.UPDATE', N'تعديل صنف', N'INVENTORY', 1, N'INVENTORY.ITEM.UPDATE', N'UPDATE', N'تعديل صنف', 1, 552)
GO
INSERT [sec].[Permissions] ([PermissionID], [PermissionCode], [PermissionNameAr], [ModuleCode], [IsActive], [PermissionNameEn], [OperationType], [DescriptionAr], [RequiresAudit], [SortOrder]) VALUES (250, N'INVENTORY.ITEM.DELETE', N'حذف صنف', N'INVENTORY', 1, N'INVENTORY.ITEM.DELETE', N'DELETE', N'حذف صنف', 1, 553)
GO
INSERT [sec].[Permissions] ([PermissionID], [PermissionCode], [PermissionNameAr], [ModuleCode], [IsActive], [PermissionNameEn], [OperationType], [DescriptionAr], [RequiresAudit], [SortOrder]) VALUES (251, N'INVENTORY.RECEIPT.APPROVE', N'اعتماد فاتورة توريد', N'INVENTORY', 1, N'INVENTORY.RECEIPT.APPROVE', N'APPROVE', N'اعتماد فاتورة توريد', 1, 554)
GO
INSERT [sec].[Permissions] ([PermissionID], [PermissionCode], [PermissionNameAr], [ModuleCode], [IsActive], [PermissionNameEn], [OperationType], [DescriptionAr], [RequiresAudit], [SortOrder]) VALUES (252, N'INVENTORY.RECEIPT.CANCEL', N'إلغاء فاتورة توريد', N'INVENTORY', 1, N'INVENTORY.RECEIPT.CANCEL', N'CANCEL', N'إلغاء فاتورة توريد', 1, 555)
GO
INSERT [sec].[Permissions] ([PermissionID], [PermissionCode], [PermissionNameAr], [ModuleCode], [IsActive], [PermissionNameEn], [OperationType], [DescriptionAr], [RequiresAudit], [SortOrder]) VALUES (253, N'INVENTORY.ISSUE.APPROVE', N'اعتماد فاتورة صرف', N'INVENTORY', 1, N'INVENTORY.ISSUE.APPROVE', N'APPROVE', N'اعتماد فاتورة صرف', 1, 556)
GO
INSERT [sec].[Permissions] ([PermissionID], [PermissionCode], [PermissionNameAr], [ModuleCode], [IsActive], [PermissionNameEn], [OperationType], [DescriptionAr], [RequiresAudit], [SortOrder]) VALUES (254, N'INVENTORY.ISSUE.CANCEL', N'إلغاء فاتورة صرف', N'INVENTORY', 1, N'INVENTORY.ISSUE.CANCEL', N'CANCEL', N'إلغاء فاتورة صرف', 1, 557)
GO
INSERT [sec].[Permissions] ([PermissionID], [PermissionCode], [PermissionNameAr], [ModuleCode], [IsActive], [PermissionNameEn], [OperationType], [DescriptionAr], [RequiresAudit], [SortOrder]) VALUES (255, N'PHARMACY.BAG.PREPARE', N'تجهيز شنطة دواء', N'PHARMACY', 1, N'PHARMACY.BAG.PREPARE', N'UPDATE', N'تجهيز شنطة دواء', 1, 558)
GO
INSERT [sec].[Permissions] ([PermissionID], [PermissionCode], [PermissionNameAr], [ModuleCode], [IsActive], [PermissionNameEn], [OperationType], [DescriptionAr], [RequiresAudit], [SortOrder]) VALUES (256, N'PHARMACY.BAG.DELIVER', N'تسليم شنطة دواء', N'PHARMACY', 1, N'PHARMACY.BAG.DELIVER', N'APPROVE', N'تسليم شنطة دواء', 1, 559)
GO
INSERT [sec].[Permissions] ([PermissionID], [PermissionCode], [PermissionNameAr], [ModuleCode], [IsActive], [PermissionNameEn], [OperationType], [DescriptionAr], [RequiresAudit], [SortOrder]) VALUES (257, N'PHARMACY.BAG.COST', N'عرض تكلفة شنطة الدواء', N'PHARMACY', 1, N'PHARMACY.BAG.COST', N'VIEW', N'عرض تكلفة شنطة الدواء', 1, 560)
GO
INSERT [sec].[Permissions] ([PermissionID], [PermissionCode], [PermissionNameAr], [ModuleCode], [IsActive], [PermissionNameEn], [OperationType], [DescriptionAr], [RequiresAudit], [SortOrder]) VALUES (258, N'PHARMACY.BAG.PRINT', N'طباعة ورقة استلام الشنطة', N'PHARMACY', 1, N'PHARMACY.BAG.PRINT', N'PRINT', N'طباعة ورقة استلام الشنطة', 1, 561)
GO
INSERT [sec].[Permissions] ([PermissionID], [PermissionCode], [PermissionNameAr], [ModuleCode], [IsActive], [PermissionNameEn], [OperationType], [DescriptionAr], [RequiresAudit], [SortOrder]) VALUES (259, N'ARCHIVE.MANAGE', N'إدارة الأرشفة', N'ARCHIVE', 1, N'ARCHIVE.MANAGE', N'MANAGE', N'إدارة الأرشفة', 1, 650)
GO
INSERT [sec].[Permissions] ([PermissionID], [PermissionCode], [PermissionNameAr], [ModuleCode], [IsActive], [PermissionNameEn], [OperationType], [DescriptionAr], [RequiresAudit], [SortOrder]) VALUES (260, N'ARCHIVE.UPLOAD', N'رفع مستند', N'ARCHIVE', 1, N'ARCHIVE.UPLOAD', N'CREATE', N'رفع مستند', 1, 651)
GO
INSERT [sec].[Permissions] ([PermissionID], [PermissionCode], [PermissionNameAr], [ModuleCode], [IsActive], [PermissionNameEn], [OperationType], [DescriptionAr], [RequiresAudit], [SortOrder]) VALUES (261, N'ARCHIVE.OPEN', N'فتح مستند', N'ARCHIVE', 1, N'ARCHIVE.OPEN', N'VIEW', N'فتح مستند', 1, 652)
GO
INSERT [sec].[Permissions] ([PermissionID], [PermissionCode], [PermissionNameAr], [ModuleCode], [IsActive], [PermissionNameEn], [OperationType], [DescriptionAr], [RequiresAudit], [SortOrder]) VALUES (262, N'ARCHIVE.DELETE', N'حذف مستند', N'ARCHIVE', 1, N'ARCHIVE.DELETE', N'DELETE', N'حذف مستند', 1, 653)
GO
INSERT [sec].[Permissions] ([PermissionID], [PermissionCode], [PermissionNameAr], [ModuleCode], [IsActive], [PermissionNameEn], [OperationType], [DescriptionAr], [RequiresAudit], [SortOrder]) VALUES (263, N'INFECTION.CHANGE', N'تغيير حالة العدوى', N'INFECTION', 1, N'INFECTION.CHANGE', N'UPDATE', N'تغيير حالة العدوى', 1, 654)
GO
INSERT [sec].[Permissions] ([PermissionID], [PermissionCode], [PermissionNameAr], [ModuleCode], [IsActive], [PermissionNameEn], [OperationType], [DescriptionAr], [RequiresAudit], [SortOrder]) VALUES (264, N'INFECTION.APPROVE', N'اعتماد تغيير حالة العدوى', N'INFECTION', 1, N'INFECTION.APPROVE', N'APPROVE', N'اعتماد تغيير حالة العدوى', 1, 655)
GO
INSERT [sec].[Permissions] ([PermissionID], [PermissionCode], [PermissionNameAr], [ModuleCode], [IsActive], [PermissionNameEn], [OperationType], [DescriptionAr], [RequiresAudit], [SortOrder]) VALUES (265, N'PATIENT.PRINT_FULL', N'طباعة ملف المريض الكامل', N'PATIENT', 1, N'PATIENT.PRINT_FULL', N'PRINT', N'طباعة ملف المريض الكامل', 1, 657)
GO
INSERT [sec].[Permissions] ([PermissionID], [PermissionCode], [PermissionNameAr], [ModuleCode], [IsActive], [PermissionNameEn], [OperationType], [DescriptionAr], [RequiresAudit], [SortOrder]) VALUES (266, N'PATIENT.COST.VIEW', N'عرض تكلفة علاج المريض', N'PATIENT', 1, N'PATIENT.COST.VIEW', N'VIEW', N'عرض تكلفة علاج المريض', 1, 658)
GO
INSERT [sec].[Permissions] ([PermissionID], [PermissionCode], [PermissionNameAr], [ModuleCode], [IsActive], [PermissionNameEn], [OperationType], [DescriptionAr], [RequiresAudit], [SortOrder]) VALUES (267, N'PATIENT.STATUS.CHANGE', N'تغيير حالة المريض', N'PATIENT', 1, N'PATIENT.STATUS.CHANGE', N'UPDATE', N'تغيير حالة المريض', 1, 900)
GO
INSERT [sec].[Permissions] ([PermissionID], [PermissionCode], [PermissionNameAr], [ModuleCode], [IsActive], [PermissionNameEn], [OperationType], [DescriptionAr], [RequiresAudit], [SortOrder]) VALUES (268, N'PATIENT.STATUS.APPROVE', N'اعتماد تغيير حالة المريض', N'PATIENT', 1, N'PATIENT.STATUS.APPROVE', N'APPROVE', N'اعتماد تغيير حالة المريض', 1, 900)
GO
INSERT [sec].[Permissions] ([PermissionID], [PermissionCode], [PermissionNameAr], [ModuleCode], [IsActive], [PermissionNameEn], [OperationType], [DescriptionAr], [RequiresAudit], [SortOrder]) VALUES (269, N'PATIENT.TRANSFER', N'نقل المريض بين الأطباء والمجموعات', N'PATIENT', 1, N'PATIENT.TRANSFER', N'UPDATE', N'نقل المريض بين الأطباء والمجموعات', 1, 900)
GO
INSERT [sec].[Permissions] ([PermissionID], [PermissionCode], [PermissionNameAr], [ModuleCode], [IsActive], [PermissionNameEn], [OperationType], [DescriptionAr], [RequiresAudit], [SortOrder]) VALUES (270, N'SESSION.TODAY', N'إدارة جلسات اليوم', N'SESSION', 1, N'SESSION.TODAY', N'VIEW', N'إدارة جلسات اليوم', 1, 900)
GO
INSERT [sec].[Permissions] ([PermissionID], [PermissionCode], [PermissionNameAr], [ModuleCode], [IsActive], [PermissionNameEn], [OperationType], [DescriptionAr], [RequiresAudit], [SortOrder]) VALUES (271, N'SESSION.COMPLICATIONS', N'تسجيل مضاعفات الجلسة', N'SESSION', 1, N'SESSION.COMPLICATIONS', N'CREATE', N'تسجيل مضاعفات الجلسة', 1, 900)
GO
INSERT [sec].[Permissions] ([PermissionID], [PermissionCode], [PermissionNameAr], [ModuleCode], [IsActive], [PermissionNameEn], [OperationType], [DescriptionAr], [RequiresAudit], [SortOrder]) VALUES (272, N'SESSION.SHIFT_CLOSE', N'إغلاق وردية الجلسات', N'SESSION', 1, N'SESSION.SHIFT_CLOSE', N'APPROVE', N'إغلاق وردية الجلسات', 1, 900)
GO
INSERT [sec].[Permissions] ([PermissionID], [PermissionCode], [PermissionNameAr], [ModuleCode], [IsActive], [PermissionNameEn], [OperationType], [DescriptionAr], [RequiresAudit], [SortOrder]) VALUES (273, N'SCHEDULING.MANAGE', N'إدارة الجدولة والمجموعات العلاجية', N'SCHEDULING', 1, N'SCHEDULING.MANAGE', N'MANAGE', N'إدارة الجدولة والمجموعات العلاجية', 1, 900)
GO
INSERT [sec].[Permissions] ([PermissionID], [PermissionCode], [PermissionNameAr], [ModuleCode], [IsActive], [PermissionNameEn], [OperationType], [DescriptionAr], [RequiresAudit], [SortOrder]) VALUES (274, N'INVENTORY.RETURN', N'إدارة مرتجعات المخزون', N'INVENTORY', 1, N'INVENTORY.RETURN', N'MANAGE', N'إدارة مرتجعات المخزون', 1, 900)
GO
INSERT [sec].[Permissions] ([PermissionID], [PermissionCode], [PermissionNameAr], [ModuleCode], [IsActive], [PermissionNameEn], [OperationType], [DescriptionAr], [RequiresAudit], [SortOrder]) VALUES (275, N'INVENTORY.TRANSFER', N'إدارة تحويلات المخزون', N'INVENTORY', 1, N'INVENTORY.TRANSFER', N'MANAGE', N'إدارة تحويلات المخزون', 1, 900)
GO
INSERT [sec].[Permissions] ([PermissionID], [PermissionCode], [PermissionNameAr], [ModuleCode], [IsActive], [PermissionNameEn], [OperationType], [DescriptionAr], [RequiresAudit], [SortOrder]) VALUES (276, N'INVENTORY.ADJUST', N'إدارة تسويات المخزون', N'INVENTORY', 1, N'INVENTORY.ADJUST', N'APPROVE', N'إدارة تسويات المخزون', 1, 900)
GO
INSERT [sec].[Permissions] ([PermissionID], [PermissionCode], [PermissionNameAr], [ModuleCode], [IsActive], [PermissionNameEn], [OperationType], [DescriptionAr], [RequiresAudit], [SortOrder]) VALUES (277, N'INVENTORY.DISPOSAL', N'إدارة إهلاك الأصناف', N'INVENTORY', 1, N'INVENTORY.DISPOSAL', N'APPROVE', N'إدارة إهلاك الأصناف', 1, 900)
GO
INSERT [sec].[Permissions] ([PermissionID], [PermissionCode], [PermissionNameAr], [ModuleCode], [IsActive], [PermissionNameEn], [OperationType], [DescriptionAr], [RequiresAudit], [SortOrder]) VALUES (278, N'PHARMACY.MONTHLY_PRESCRIPTION', N'إدارة الوصفة الشهرية', N'PHARMACY', 1, N'PHARMACY.MONTHLY_PRESCRIPTION', N'MANAGE', N'إدارة الوصفة الشهرية', 1, 900)
GO
INSERT [sec].[Permissions] ([PermissionID], [PermissionCode], [PermissionNameAr], [ModuleCode], [IsActive], [PermissionNameEn], [OperationType], [DescriptionAr], [RequiresAudit], [SortOrder]) VALUES (279, N'LAB.SAMPLE.MANAGE', N'إدارة عينات المختبر', N'LAB', 1, N'LAB.SAMPLE.MANAGE', N'MANAGE', N'إدارة عينات المختبر', 1, 900)
GO
INSERT [sec].[Permissions] ([PermissionID], [PermissionCode], [PermissionNameAr], [ModuleCode], [IsActive], [PermissionNameEn], [OperationType], [DescriptionAr], [RequiresAudit], [SortOrder]) VALUES (280, N'LAB.RESULT.AUDIT', N'مراجعة سجل تعديل نتائج المختبر', N'LAB', 1, N'LAB.RESULT.AUDIT', N'VIEW', N'مراجعة سجل تعديل نتائج المختبر', 1, 900)
GO
INSERT [sec].[Permissions] ([PermissionID], [PermissionCode], [PermissionNameAr], [ModuleCode], [IsActive], [PermissionNameEn], [OperationType], [DescriptionAr], [RequiresAudit], [SortOrder]) VALUES (281, N'INFECTION.APPROVAL', N'اعتماد تغييرات مكافحة العدوى', N'INFECTION', 1, N'INFECTION.APPROVAL', N'APPROVE', N'اعتماد تغييرات مكافحة العدوى', 1, 900)
GO
INSERT [sec].[Permissions] ([PermissionID], [PermissionCode], [PermissionNameAr], [ModuleCode], [IsActive], [PermissionNameEn], [OperationType], [DescriptionAr], [RequiresAudit], [SortOrder]) VALUES (282, N'COSTING.VIEW', N'عرض التكلفة التشغيلية', N'COSTING', 1, N'COSTING.VIEW', N'VIEW', N'عرض التكلفة التشغيلية', 1, 900)
GO
INSERT [sec].[Permissions] ([PermissionID], [PermissionCode], [PermissionNameAr], [ModuleCode], [IsActive], [PermissionNameEn], [OperationType], [DescriptionAr], [RequiresAudit], [SortOrder]) VALUES (283, N'COSTING.MANAGE', N'إدارة معدلات التكلفة', N'COSTING', 1, N'COSTING.MANAGE', N'MANAGE', N'إدارة معدلات التكلفة', 1, 900)
GO
INSERT [sec].[Permissions] ([PermissionID], [PermissionCode], [PermissionNameAr], [ModuleCode], [IsActive], [PermissionNameEn], [OperationType], [DescriptionAr], [RequiresAudit], [SortOrder]) VALUES (284, N'REPORT.EXECUTIVE', N'التقارير التنفيذية العليا', N'REPORT', 1, N'REPORT.EXECUTIVE', N'VIEW', N'التقارير التنفيذية العليا', 1, 900)
GO
INSERT [sec].[Permissions] ([PermissionID], [PermissionCode], [PermissionNameAr], [ModuleCode], [IsActive], [PermissionNameEn], [OperationType], [DescriptionAr], [RequiresAudit], [SortOrder]) VALUES (285, N'SYSTEM.HEALTH', N'مراقبة صحة النظام', N'SYSTEM', 1, N'SYSTEM.HEALTH', N'VIEW', N'مراقبة صحة النظام', 1, 900)
GO
INSERT [sec].[Permissions] ([PermissionID], [PermissionCode], [PermissionNameAr], [ModuleCode], [IsActive], [PermissionNameEn], [OperationType], [DescriptionAr], [RequiresAudit], [SortOrder]) VALUES (286, N'SYSTEM.DR', N'إدارة خطة النسخ والاستعادة', N'SYSTEM', 1, N'SYSTEM.DR', N'MANAGE', N'إدارة خطة النسخ والاستعادة', 1, 900)
GO
INSERT [sec].[Permissions] ([PermissionID], [PermissionCode], [PermissionNameAr], [ModuleCode], [IsActive], [PermissionNameEn], [OperationType], [DescriptionAr], [RequiresAudit], [SortOrder]) VALUES (287, N'SESSION.NURSING', N'تسجيل قراءات التمريض أثناء الجلسة', N'SESSION', 1, N'Record nursing dialysis readings', N'CREATE', NULL, 1, 35)
GO
INSERT [sec].[Permissions] ([PermissionID], [PermissionCode], [PermissionNameAr], [ModuleCode], [IsActive], [PermissionNameEn], [OperationType], [DescriptionAr], [RequiresAudit], [SortOrder]) VALUES (288, N'PHARMACY.REQUEST', N'طلب تحميل أدوية من المخزن للصيدلية', N'PHARMACY', 1, N'Request stock from the main store', N'CREATE', NULL, 1, 960)
GO
INSERT [sec].[Permissions] ([PermissionID], [PermissionCode], [PermissionNameAr], [ModuleCode], [IsActive], [PermissionNameEn], [OperationType], [DescriptionAr], [RequiresAudit], [SortOrder]) VALUES (289, N'LAB.RESULT.APPROVE', N'اعتماد نتائج التحاليل', N'LAB', 1, N'Approve lab results', N'APPROVE', NULL, 1, 640)
GO
INSERT [sec].[Permissions] ([PermissionID], [PermissionCode], [PermissionNameAr], [ModuleCode], [IsActive], [PermissionNameEn], [OperationType], [DescriptionAr], [RequiresAudit], [SortOrder]) VALUES (290, N'LAB.RESULT.EDIT_APPROVED', N'تعديل نتيجة تحليل معتمدة', N'LAB', 1, N'Correct an approved lab result', N'UPDATE', NULL, 1, 645)
GO
INSERT [sec].[Permissions] ([PermissionID], [PermissionCode], [PermissionNameAr], [ModuleCode], [IsActive], [PermissionNameEn], [OperationType], [DescriptionAr], [RequiresAudit], [SortOrder]) VALUES (291, N'PHARMACY.DISPENSE', N'صرف دواء مباشر من الصيدلية بوصفة', N'PHARMACY', 1, N'Direct dispense from the pharmacy', N'CREATE', NULL, 1, 965)
GO
INSERT [sec].[Permissions] ([PermissionID], [PermissionCode], [PermissionNameAr], [ModuleCode], [IsActive], [PermissionNameEn], [OperationType], [DescriptionAr], [RequiresAudit], [SortOrder]) VALUES (292, N'PHARMACY.PRESCRIBE', N'كتابة وصفة إلكترونية للصيدلية', N'PHARMACY', 1, N'Write an electronic prescription', N'CREATE', NULL, 1, 966)
GO
INSERT [sec].[Permissions] ([PermissionID], [PermissionCode], [PermissionNameAr], [ModuleCode], [IsActive], [PermissionNameEn], [OperationType], [DescriptionAr], [RequiresAudit], [SortOrder]) VALUES (293, N'MACHINE.MAINTENANCE', N'تسجيل صيانة الأجهزة وإدارة برنامج الصيانة', N'MACHINE', 1, N'Record machine maintenance and manage plans', N'UPDATE', NULL, 1, 1210)
GO
SET IDENTITY_INSERT [sec].[Permissions] OFF
GO
SET IDENTITY_INSERT [sec].[RolePermissions] ON 

GO
INSERT [sec].[RolePermissions] ([RolePermissionID], [RoleID], [PermissionID]) VALUES (473, 1, 195)
GO
INSERT [sec].[RolePermissions] ([RolePermissionID], [RoleID], [PermissionID]) VALUES (474, 1, 196)
GO
INSERT [sec].[RolePermissions] ([RolePermissionID], [RoleID], [PermissionID]) VALUES (475, 1, 197)
GO
INSERT [sec].[RolePermissions] ([RolePermissionID], [RoleID], [PermissionID]) VALUES (476, 1, 198)
GO
INSERT [sec].[RolePermissions] ([RolePermissionID], [RoleID], [PermissionID]) VALUES (477, 1, 199)
GO
INSERT [sec].[RolePermissions] ([RolePermissionID], [RoleID], [PermissionID]) VALUES (478, 1, 200)
GO
INSERT [sec].[RolePermissions] ([RolePermissionID], [RoleID], [PermissionID]) VALUES (479, 1, 201)
GO
INSERT [sec].[RolePermissions] ([RolePermissionID], [RoleID], [PermissionID]) VALUES (480, 1, 202)
GO
INSERT [sec].[RolePermissions] ([RolePermissionID], [RoleID], [PermissionID]) VALUES (481, 1, 203)
GO
INSERT [sec].[RolePermissions] ([RolePermissionID], [RoleID], [PermissionID]) VALUES (482, 1, 204)
GO
INSERT [sec].[RolePermissions] ([RolePermissionID], [RoleID], [PermissionID]) VALUES (483, 1, 205)
GO
INSERT [sec].[RolePermissions] ([RolePermissionID], [RoleID], [PermissionID]) VALUES (484, 1, 206)
GO
INSERT [sec].[RolePermissions] ([RolePermissionID], [RoleID], [PermissionID]) VALUES (485, 1, 207)
GO
INSERT [sec].[RolePermissions] ([RolePermissionID], [RoleID], [PermissionID]) VALUES (486, 1, 208)
GO
INSERT [sec].[RolePermissions] ([RolePermissionID], [RoleID], [PermissionID]) VALUES (487, 1, 209)
GO
INSERT [sec].[RolePermissions] ([RolePermissionID], [RoleID], [PermissionID]) VALUES (488, 1, 210)
GO
INSERT [sec].[RolePermissions] ([RolePermissionID], [RoleID], [PermissionID]) VALUES (489, 1, 211)
GO
INSERT [sec].[RolePermissions] ([RolePermissionID], [RoleID], [PermissionID]) VALUES (490, 1, 212)
GO
INSERT [sec].[RolePermissions] ([RolePermissionID], [RoleID], [PermissionID]) VALUES (491, 1, 213)
GO
INSERT [sec].[RolePermissions] ([RolePermissionID], [RoleID], [PermissionID]) VALUES (492, 1, 214)
GO
INSERT [sec].[RolePermissions] ([RolePermissionID], [RoleID], [PermissionID]) VALUES (493, 1, 215)
GO
INSERT [sec].[RolePermissions] ([RolePermissionID], [RoleID], [PermissionID]) VALUES (494, 1, 216)
GO
INSERT [sec].[RolePermissions] ([RolePermissionID], [RoleID], [PermissionID]) VALUES (495, 1, 217)
GO
INSERT [sec].[RolePermissions] ([RolePermissionID], [RoleID], [PermissionID]) VALUES (496, 1, 218)
GO
INSERT [sec].[RolePermissions] ([RolePermissionID], [RoleID], [PermissionID]) VALUES (497, 1, 219)
GO
INSERT [sec].[RolePermissions] ([RolePermissionID], [RoleID], [PermissionID]) VALUES (498, 1, 220)
GO
INSERT [sec].[RolePermissions] ([RolePermissionID], [RoleID], [PermissionID]) VALUES (499, 1, 221)
GO
INSERT [sec].[RolePermissions] ([RolePermissionID], [RoleID], [PermissionID]) VALUES (500, 1, 222)
GO
INSERT [sec].[RolePermissions] ([RolePermissionID], [RoleID], [PermissionID]) VALUES (501, 1, 223)
GO
INSERT [sec].[RolePermissions] ([RolePermissionID], [RoleID], [PermissionID]) VALUES (502, 1, 224)
GO
INSERT [sec].[RolePermissions] ([RolePermissionID], [RoleID], [PermissionID]) VALUES (503, 1, 225)
GO
INSERT [sec].[RolePermissions] ([RolePermissionID], [RoleID], [PermissionID]) VALUES (504, 1, 226)
GO
INSERT [sec].[RolePermissions] ([RolePermissionID], [RoleID], [PermissionID]) VALUES (505, 1, 227)
GO
INSERT [sec].[RolePermissions] ([RolePermissionID], [RoleID], [PermissionID]) VALUES (506, 1, 228)
GO
INSERT [sec].[RolePermissions] ([RolePermissionID], [RoleID], [PermissionID]) VALUES (507, 1, 229)
GO
INSERT [sec].[RolePermissions] ([RolePermissionID], [RoleID], [PermissionID]) VALUES (508, 1, 230)
GO
INSERT [sec].[RolePermissions] ([RolePermissionID], [RoleID], [PermissionID]) VALUES (509, 1, 231)
GO
INSERT [sec].[RolePermissions] ([RolePermissionID], [RoleID], [PermissionID]) VALUES (510, 1, 232)
GO
INSERT [sec].[RolePermissions] ([RolePermissionID], [RoleID], [PermissionID]) VALUES (511, 1, 233)
GO
INSERT [sec].[RolePermissions] ([RolePermissionID], [RoleID], [PermissionID]) VALUES (512, 1, 234)
GO
INSERT [sec].[RolePermissions] ([RolePermissionID], [RoleID], [PermissionID]) VALUES (513, 1, 235)
GO
INSERT [sec].[RolePermissions] ([RolePermissionID], [RoleID], [PermissionID]) VALUES (600, 1, 236)
GO
INSERT [sec].[RolePermissions] ([RolePermissionID], [RoleID], [PermissionID]) VALUES (602, 1, 237)
GO
INSERT [sec].[RolePermissions] ([RolePermissionID], [RoleID], [PermissionID]) VALUES (608, 1, 238)
GO
INSERT [sec].[RolePermissions] ([RolePermissionID], [RoleID], [PermissionID]) VALUES (605, 1, 239)
GO
INSERT [sec].[RolePermissions] ([RolePermissionID], [RoleID], [PermissionID]) VALUES (606, 1, 240)
GO
INSERT [sec].[RolePermissions] ([RolePermissionID], [RoleID], [PermissionID]) VALUES (607, 1, 241)
GO
INSERT [sec].[RolePermissions] ([RolePermissionID], [RoleID], [PermissionID]) VALUES (617, 1, 242)
GO
INSERT [sec].[RolePermissions] ([RolePermissionID], [RoleID], [PermissionID]) VALUES (616, 1, 243)
GO
INSERT [sec].[RolePermissions] ([RolePermissionID], [RoleID], [PermissionID]) VALUES (615, 1, 244)
GO
INSERT [sec].[RolePermissions] ([RolePermissionID], [RoleID], [PermissionID]) VALUES (614, 1, 245)
GO
INSERT [sec].[RolePermissions] ([RolePermissionID], [RoleID], [PermissionID]) VALUES (626, 1, 246)
GO
INSERT [sec].[RolePermissions] ([RolePermissionID], [RoleID], [PermissionID]) VALUES (629, 1, 247)
GO
INSERT [sec].[RolePermissions] ([RolePermissionID], [RoleID], [PermissionID]) VALUES (640, 1, 248)
GO
INSERT [sec].[RolePermissions] ([RolePermissionID], [RoleID], [PermissionID]) VALUES (642, 1, 249)
GO
INSERT [sec].[RolePermissions] ([RolePermissionID], [RoleID], [PermissionID]) VALUES (641, 1, 250)
GO
INSERT [sec].[RolePermissions] ([RolePermissionID], [RoleID], [PermissionID]) VALUES (643, 1, 251)
GO
INSERT [sec].[RolePermissions] ([RolePermissionID], [RoleID], [PermissionID]) VALUES (644, 1, 252)
GO
INSERT [sec].[RolePermissions] ([RolePermissionID], [RoleID], [PermissionID]) VALUES (638, 1, 253)
GO
INSERT [sec].[RolePermissions] ([RolePermissionID], [RoleID], [PermissionID]) VALUES (639, 1, 254)
GO
INSERT [sec].[RolePermissions] ([RolePermissionID], [RoleID], [PermissionID]) VALUES (649, 1, 255)
GO
INSERT [sec].[RolePermissions] ([RolePermissionID], [RoleID], [PermissionID]) VALUES (648, 1, 256)
GO
INSERT [sec].[RolePermissions] ([RolePermissionID], [RoleID], [PermissionID]) VALUES (647, 1, 257)
GO
INSERT [sec].[RolePermissions] ([RolePermissionID], [RoleID], [PermissionID]) VALUES (650, 1, 258)
GO
INSERT [sec].[RolePermissions] ([RolePermissionID], [RoleID], [PermissionID]) VALUES (633, 1, 259)
GO
INSERT [sec].[RolePermissions] ([RolePermissionID], [RoleID], [PermissionID]) VALUES (635, 1, 260)
GO
INSERT [sec].[RolePermissions] ([RolePermissionID], [RoleID], [PermissionID]) VALUES (634, 1, 261)
GO
INSERT [sec].[RolePermissions] ([RolePermissionID], [RoleID], [PermissionID]) VALUES (632, 1, 262)
GO
INSERT [sec].[RolePermissions] ([RolePermissionID], [RoleID], [PermissionID]) VALUES (637, 1, 263)
GO
INSERT [sec].[RolePermissions] ([RolePermissionID], [RoleID], [PermissionID]) VALUES (636, 1, 264)
GO
INSERT [sec].[RolePermissions] ([RolePermissionID], [RoleID], [PermissionID]) VALUES (646, 1, 265)
GO
INSERT [sec].[RolePermissions] ([RolePermissionID], [RoleID], [PermissionID]) VALUES (645, 1, 266)
GO
INSERT [sec].[RolePermissions] ([RolePermissionID], [RoleID], [PermissionID]) VALUES (651, 1, 267)
GO
INSERT [sec].[RolePermissions] ([RolePermissionID], [RoleID], [PermissionID]) VALUES (652, 1, 268)
GO
INSERT [sec].[RolePermissions] ([RolePermissionID], [RoleID], [PermissionID]) VALUES (653, 1, 269)
GO
INSERT [sec].[RolePermissions] ([RolePermissionID], [RoleID], [PermissionID]) VALUES (654, 1, 270)
GO
INSERT [sec].[RolePermissions] ([RolePermissionID], [RoleID], [PermissionID]) VALUES (655, 1, 271)
GO
INSERT [sec].[RolePermissions] ([RolePermissionID], [RoleID], [PermissionID]) VALUES (656, 1, 272)
GO
INSERT [sec].[RolePermissions] ([RolePermissionID], [RoleID], [PermissionID]) VALUES (657, 1, 273)
GO
INSERT [sec].[RolePermissions] ([RolePermissionID], [RoleID], [PermissionID]) VALUES (658, 1, 274)
GO
INSERT [sec].[RolePermissions] ([RolePermissionID], [RoleID], [PermissionID]) VALUES (659, 1, 275)
GO
INSERT [sec].[RolePermissions] ([RolePermissionID], [RoleID], [PermissionID]) VALUES (660, 1, 276)
GO
INSERT [sec].[RolePermissions] ([RolePermissionID], [RoleID], [PermissionID]) VALUES (661, 1, 277)
GO
INSERT [sec].[RolePermissions] ([RolePermissionID], [RoleID], [PermissionID]) VALUES (662, 1, 278)
GO
INSERT [sec].[RolePermissions] ([RolePermissionID], [RoleID], [PermissionID]) VALUES (663, 1, 279)
GO
INSERT [sec].[RolePermissions] ([RolePermissionID], [RoleID], [PermissionID]) VALUES (664, 1, 280)
GO
INSERT [sec].[RolePermissions] ([RolePermissionID], [RoleID], [PermissionID]) VALUES (665, 1, 281)
GO
INSERT [sec].[RolePermissions] ([RolePermissionID], [RoleID], [PermissionID]) VALUES (666, 1, 282)
GO
INSERT [sec].[RolePermissions] ([RolePermissionID], [RoleID], [PermissionID]) VALUES (667, 1, 283)
GO
INSERT [sec].[RolePermissions] ([RolePermissionID], [RoleID], [PermissionID]) VALUES (668, 1, 284)
GO
INSERT [sec].[RolePermissions] ([RolePermissionID], [RoleID], [PermissionID]) VALUES (669, 1, 285)
GO
INSERT [sec].[RolePermissions] ([RolePermissionID], [RoleID], [PermissionID]) VALUES (670, 1, 286)
GO
INSERT [sec].[RolePermissions] ([RolePermissionID], [RoleID], [PermissionID]) VALUES (691, 1, 287)
GO
INSERT [sec].[RolePermissions] ([RolePermissionID], [RoleID], [PermissionID]) VALUES (718, 1, 288)
GO
INSERT [sec].[RolePermissions] ([RolePermissionID], [RoleID], [PermissionID]) VALUES (719, 1, 289)
GO
INSERT [sec].[RolePermissions] ([RolePermissionID], [RoleID], [PermissionID]) VALUES (720, 1, 290)
GO
INSERT [sec].[RolePermissions] ([RolePermissionID], [RoleID], [PermissionID]) VALUES (721, 1, 291)
GO
INSERT [sec].[RolePermissions] ([RolePermissionID], [RoleID], [PermissionID]) VALUES (723, 1, 292)
GO
INSERT [sec].[RolePermissions] ([RolePermissionID], [RoleID], [PermissionID]) VALUES (725, 1, 293)
GO
INSERT [sec].[RolePermissions] ([RolePermissionID], [RoleID], [PermissionID]) VALUES (514, 2, 196)
GO
INSERT [sec].[RolePermissions] ([RolePermissionID], [RoleID], [PermissionID]) VALUES (515, 2, 198)
GO
INSERT [sec].[RolePermissions] ([RolePermissionID], [RoleID], [PermissionID]) VALUES (516, 2, 201)
GO
INSERT [sec].[RolePermissions] ([RolePermissionID], [RoleID], [PermissionID]) VALUES (517, 2, 202)
GO
INSERT [sec].[RolePermissions] ([RolePermissionID], [RoleID], [PermissionID]) VALUES (518, 2, 204)
GO
INSERT [sec].[RolePermissions] ([RolePermissionID], [RoleID], [PermissionID]) VALUES (519, 2, 210)
GO
INSERT [sec].[RolePermissions] ([RolePermissionID], [RoleID], [PermissionID]) VALUES (520, 2, 214)
GO
INSERT [sec].[RolePermissions] ([RolePermissionID], [RoleID], [PermissionID]) VALUES (521, 2, 215)
GO
INSERT [sec].[RolePermissions] ([RolePermissionID], [RoleID], [PermissionID]) VALUES (522, 2, 218)
GO
INSERT [sec].[RolePermissions] ([RolePermissionID], [RoleID], [PermissionID]) VALUES (523, 2, 219)
GO
INSERT [sec].[RolePermissions] ([RolePermissionID], [RoleID], [PermissionID]) VALUES (524, 2, 220)
GO
INSERT [sec].[RolePermissions] ([RolePermissionID], [RoleID], [PermissionID]) VALUES (525, 2, 222)
GO
INSERT [sec].[RolePermissions] ([RolePermissionID], [RoleID], [PermissionID]) VALUES (526, 2, 224)
GO
INSERT [sec].[RolePermissions] ([RolePermissionID], [RoleID], [PermissionID]) VALUES (527, 2, 230)
GO
INSERT [sec].[RolePermissions] ([RolePermissionID], [RoleID], [PermissionID]) VALUES (528, 2, 231)
GO
INSERT [sec].[RolePermissions] ([RolePermissionID], [RoleID], [PermissionID]) VALUES (604, 2, 236)
GO
INSERT [sec].[RolePermissions] ([RolePermissionID], [RoleID], [PermissionID]) VALUES (610, 2, 238)
GO
INSERT [sec].[RolePermissions] ([RolePermissionID], [RoleID], [PermissionID]) VALUES (609, 2, 241)
GO
INSERT [sec].[RolePermissions] ([RolePermissionID], [RoleID], [PermissionID]) VALUES (683, 2, 267)
GO
INSERT [sec].[RolePermissions] ([RolePermissionID], [RoleID], [PermissionID]) VALUES (686, 2, 270)
GO
INSERT [sec].[RolePermissions] ([RolePermissionID], [RoleID], [PermissionID]) VALUES (685, 2, 271)
GO
INSERT [sec].[RolePermissions] ([RolePermissionID], [RoleID], [PermissionID]) VALUES (684, 2, 278)
GO
INSERT [sec].[RolePermissions] ([RolePermissionID], [RoleID], [PermissionID]) VALUES (682, 2, 282)
GO
INSERT [sec].[RolePermissions] ([RolePermissionID], [RoleID], [PermissionID]) VALUES (724, 2, 292)
GO
INSERT [sec].[RolePermissions] ([RolePermissionID], [RoleID], [PermissionID]) VALUES (559, 3, 196)
GO
INSERT [sec].[RolePermissions] ([RolePermissionID], [RoleID], [PermissionID]) VALUES (560, 3, 198)
GO
INSERT [sec].[RolePermissions] ([RolePermissionID], [RoleID], [PermissionID]) VALUES (561, 3, 202)
GO
INSERT [sec].[RolePermissions] ([RolePermissionID], [RoleID], [PermissionID]) VALUES (562, 3, 210)
GO
INSERT [sec].[RolePermissions] ([RolePermissionID], [RoleID], [PermissionID]) VALUES (563, 3, 212)
GO
INSERT [sec].[RolePermissions] ([RolePermissionID], [RoleID], [PermissionID]) VALUES (564, 3, 214)
GO
INSERT [sec].[RolePermissions] ([RolePermissionID], [RoleID], [PermissionID]) VALUES (565, 3, 220)
GO
INSERT [sec].[RolePermissions] ([RolePermissionID], [RoleID], [PermissionID]) VALUES (566, 3, 222)
GO
INSERT [sec].[RolePermissions] ([RolePermissionID], [RoleID], [PermissionID]) VALUES (567, 3, 227)
GO
INSERT [sec].[RolePermissions] ([RolePermissionID], [RoleID], [PermissionID]) VALUES (568, 3, 228)
GO
INSERT [sec].[RolePermissions] ([RolePermissionID], [RoleID], [PermissionID]) VALUES (569, 3, 229)
GO
INSERT [sec].[RolePermissions] ([RolePermissionID], [RoleID], [PermissionID]) VALUES (570, 3, 230)
GO
INSERT [sec].[RolePermissions] ([RolePermissionID], [RoleID], [PermissionID]) VALUES (571, 3, 231)
GO
INSERT [sec].[RolePermissions] ([RolePermissionID], [RoleID], [PermissionID]) VALUES (538, 4, 196)
GO
INSERT [sec].[RolePermissions] ([RolePermissionID], [RoleID], [PermissionID]) VALUES (539, 4, 198)
GO
INSERT [sec].[RolePermissions] ([RolePermissionID], [RoleID], [PermissionID]) VALUES (540, 4, 208)
GO
INSERT [sec].[RolePermissions] ([RolePermissionID], [RoleID], [PermissionID]) VALUES (541, 4, 209)
GO
INSERT [sec].[RolePermissions] ([RolePermissionID], [RoleID], [PermissionID]) VALUES (542, 4, 210)
GO
INSERT [sec].[RolePermissions] ([RolePermissionID], [RoleID], [PermissionID]) VALUES (543, 4, 214)
GO
INSERT [sec].[RolePermissions] ([RolePermissionID], [RoleID], [PermissionID]) VALUES (544, 4, 224)
GO
INSERT [sec].[RolePermissions] ([RolePermissionID], [RoleID], [PermissionID]) VALUES (611, 4, 239)
GO
INSERT [sec].[RolePermissions] ([RolePermissionID], [RoleID], [PermissionID]) VALUES (688, 4, 279)
GO
INSERT [sec].[RolePermissions] ([RolePermissionID], [RoleID], [PermissionID]) VALUES (687, 4, 280)
GO
INSERT [sec].[RolePermissions] ([RolePermissionID], [RoleID], [PermissionID]) VALUES (717, 4, 289)
GO
INSERT [sec].[RolePermissions] ([RolePermissionID], [RoleID], [PermissionID]) VALUES (572, 5, 196)
GO
INSERT [sec].[RolePermissions] ([RolePermissionID], [RoleID], [PermissionID]) VALUES (573, 5, 198)
GO
INSERT [sec].[RolePermissions] ([RolePermissionID], [RoleID], [PermissionID]) VALUES (576, 5, 212)
GO
INSERT [sec].[RolePermissions] ([RolePermissionID], [RoleID], [PermissionID]) VALUES (577, 5, 214)
GO
INSERT [sec].[RolePermissions] ([RolePermissionID], [RoleID], [PermissionID]) VALUES (578, 5, 216)
GO
INSERT [sec].[RolePermissions] ([RolePermissionID], [RoleID], [PermissionID]) VALUES (579, 5, 217)
GO
INSERT [sec].[RolePermissions] ([RolePermissionID], [RoleID], [PermissionID]) VALUES (580, 5, 224)
GO
INSERT [sec].[RolePermissions] ([RolePermissionID], [RoleID], [PermissionID]) VALUES (712, 5, 255)
GO
INSERT [sec].[RolePermissions] ([RolePermissionID], [RoleID], [PermissionID]) VALUES (713, 5, 256)
GO
INSERT [sec].[RolePermissions] ([RolePermissionID], [RoleID], [PermissionID]) VALUES (714, 5, 257)
GO
INSERT [sec].[RolePermissions] ([RolePermissionID], [RoleID], [PermissionID]) VALUES (715, 5, 258)
GO
INSERT [sec].[RolePermissions] ([RolePermissionID], [RoleID], [PermissionID]) VALUES (689, 5, 278)
GO
INSERT [sec].[RolePermissions] ([RolePermissionID], [RoleID], [PermissionID]) VALUES (716, 5, 288)
GO
INSERT [sec].[RolePermissions] ([RolePermissionID], [RoleID], [PermissionID]) VALUES (722, 5, 291)
GO
INSERT [sec].[RolePermissions] ([RolePermissionID], [RoleID], [PermissionID]) VALUES (581, 6, 196)
GO
INSERT [sec].[RolePermissions] ([RolePermissionID], [RoleID], [PermissionID]) VALUES (582, 6, 198)
GO
INSERT [sec].[RolePermissions] ([RolePermissionID], [RoleID], [PermissionID]) VALUES (583, 6, 211)
GO
INSERT [sec].[RolePermissions] ([RolePermissionID], [RoleID], [PermissionID]) VALUES (584, 6, 212)
GO
INSERT [sec].[RolePermissions] ([RolePermissionID], [RoleID], [PermissionID]) VALUES (585, 6, 213)
GO
INSERT [sec].[RolePermissions] ([RolePermissionID], [RoleID], [PermissionID]) VALUES (586, 6, 214)
GO
INSERT [sec].[RolePermissions] ([RolePermissionID], [RoleID], [PermissionID]) VALUES (587, 6, 227)
GO
INSERT [sec].[RolePermissions] ([RolePermissionID], [RoleID], [PermissionID]) VALUES (588, 6, 231)
GO
INSERT [sec].[RolePermissions] ([RolePermissionID], [RoleID], [PermissionID]) VALUES (529, 7, 196)
GO
INSERT [sec].[RolePermissions] ([RolePermissionID], [RoleID], [PermissionID]) VALUES (530, 7, 198)
GO
INSERT [sec].[RolePermissions] ([RolePermissionID], [RoleID], [PermissionID]) VALUES (531, 7, 202)
GO
INSERT [sec].[RolePermissions] ([RolePermissionID], [RoleID], [PermissionID]) VALUES (532, 7, 203)
GO
INSERT [sec].[RolePermissions] ([RolePermissionID], [RoleID], [PermissionID]) VALUES (533, 7, 204)
GO
INSERT [sec].[RolePermissions] ([RolePermissionID], [RoleID], [PermissionID]) VALUES (534, 7, 210)
GO
INSERT [sec].[RolePermissions] ([RolePermissionID], [RoleID], [PermissionID]) VALUES (535, 7, 214)
GO
INSERT [sec].[RolePermissions] ([RolePermissionID], [RoleID], [PermissionID]) VALUES (536, 7, 224)
GO
INSERT [sec].[RolePermissions] ([RolePermissionID], [RoleID], [PermissionID]) VALUES (537, 7, 231)
GO
INSERT [sec].[RolePermissions] ([RolePermissionID], [RoleID], [PermissionID]) VALUES (690, 7, 281)
GO
INSERT [sec].[RolePermissions] ([RolePermissionID], [RoleID], [PermissionID]) VALUES (545, 8, 196)
GO
INSERT [sec].[RolePermissions] ([RolePermissionID], [RoleID], [PermissionID]) VALUES (546, 8, 197)
GO
INSERT [sec].[RolePermissions] ([RolePermissionID], [RoleID], [PermissionID]) VALUES (547, 8, 198)
GO
INSERT [sec].[RolePermissions] ([RolePermissionID], [RoleID], [PermissionID]) VALUES (548, 8, 200)
GO
INSERT [sec].[RolePermissions] ([RolePermissionID], [RoleID], [PermissionID]) VALUES (549, 8, 204)
GO
INSERT [sec].[RolePermissions] ([RolePermissionID], [RoleID], [PermissionID]) VALUES (550, 8, 207)
GO
INSERT [sec].[RolePermissions] ([RolePermissionID], [RoleID], [PermissionID]) VALUES (551, 8, 210)
GO
INSERT [sec].[RolePermissions] ([RolePermissionID], [RoleID], [PermissionID]) VALUES (552, 8, 214)
GO
INSERT [sec].[RolePermissions] ([RolePermissionID], [RoleID], [PermissionID]) VALUES (553, 8, 217)
GO
INSERT [sec].[RolePermissions] ([RolePermissionID], [RoleID], [PermissionID]) VALUES (554, 8, 222)
GO
INSERT [sec].[RolePermissions] ([RolePermissionID], [RoleID], [PermissionID]) VALUES (555, 8, 223)
GO
INSERT [sec].[RolePermissions] ([RolePermissionID], [RoleID], [PermissionID]) VALUES (556, 8, 224)
GO
INSERT [sec].[RolePermissions] ([RolePermissionID], [RoleID], [PermissionID]) VALUES (557, 8, 231)
GO
INSERT [sec].[RolePermissions] ([RolePermissionID], [RoleID], [PermissionID]) VALUES (558, 8, 233)
GO
INSERT [sec].[RolePermissions] ([RolePermissionID], [RoleID], [PermissionID]) VALUES (601, 8, 236)
GO
INSERT [sec].[RolePermissions] ([RolePermissionID], [RoleID], [PermissionID]) VALUES (603, 8, 237)
GO
INSERT [sec].[RolePermissions] ([RolePermissionID], [RoleID], [PermissionID]) VALUES (612, 8, 240)
GO
INSERT [sec].[RolePermissions] ([RolePermissionID], [RoleID], [PermissionID]) VALUES (613, 8, 241)
GO
INSERT [sec].[RolePermissions] ([RolePermissionID], [RoleID], [PermissionID]) VALUES (620, 8, 242)
GO
INSERT [sec].[RolePermissions] ([RolePermissionID], [RoleID], [PermissionID]) VALUES (618, 8, 243)
GO
INSERT [sec].[RolePermissions] ([RolePermissionID], [RoleID], [PermissionID]) VALUES (624, 8, 244)
GO
INSERT [sec].[RolePermissions] ([RolePermissionID], [RoleID], [PermissionID]) VALUES (622, 8, 245)
GO
INSERT [sec].[RolePermissions] ([RolePermissionID], [RoleID], [PermissionID]) VALUES (627, 8, 246)
GO
INSERT [sec].[RolePermissions] ([RolePermissionID], [RoleID], [PermissionID]) VALUES (630, 8, 247)
GO
INSERT [sec].[RolePermissions] ([RolePermissionID], [RoleID], [PermissionID]) VALUES (671, 8, 268)
GO
INSERT [sec].[RolePermissions] ([RolePermissionID], [RoleID], [PermissionID]) VALUES (672, 8, 269)
GO
INSERT [sec].[RolePermissions] ([RolePermissionID], [RoleID], [PermissionID]) VALUES (673, 8, 270)
GO
INSERT [sec].[RolePermissions] ([RolePermissionID], [RoleID], [PermissionID]) VALUES (674, 8, 272)
GO
INSERT [sec].[RolePermissions] ([RolePermissionID], [RoleID], [PermissionID]) VALUES (675, 8, 274)
GO
INSERT [sec].[RolePermissions] ([RolePermissionID], [RoleID], [PermissionID]) VALUES (676, 8, 275)
GO
INSERT [sec].[RolePermissions] ([RolePermissionID], [RoleID], [PermissionID]) VALUES (677, 8, 276)
GO
INSERT [sec].[RolePermissions] ([RolePermissionID], [RoleID], [PermissionID]) VALUES (678, 8, 277)
GO
INSERT [sec].[RolePermissions] ([RolePermissionID], [RoleID], [PermissionID]) VALUES (679, 8, 282)
GO
INSERT [sec].[RolePermissions] ([RolePermissionID], [RoleID], [PermissionID]) VALUES (680, 8, 284)
GO
INSERT [sec].[RolePermissions] ([RolePermissionID], [RoleID], [PermissionID]) VALUES (681, 8, 285)
GO
INSERT [sec].[RolePermissions] ([RolePermissionID], [RoleID], [PermissionID]) VALUES (589, 9, 195)
GO
INSERT [sec].[RolePermissions] ([RolePermissionID], [RoleID], [PermissionID]) VALUES (590, 9, 196)
GO
INSERT [sec].[RolePermissions] ([RolePermissionID], [RoleID], [PermissionID]) VALUES (591, 9, 197)
GO
INSERT [sec].[RolePermissions] ([RolePermissionID], [RoleID], [PermissionID]) VALUES (592, 9, 198)
GO
INSERT [sec].[RolePermissions] ([RolePermissionID], [RoleID], [PermissionID]) VALUES (593, 9, 199)
GO
INSERT [sec].[RolePermissions] ([RolePermissionID], [RoleID], [PermissionID]) VALUES (594, 9, 200)
GO
INSERT [sec].[RolePermissions] ([RolePermissionID], [RoleID], [PermissionID]) VALUES (595, 9, 225)
GO
INSERT [sec].[RolePermissions] ([RolePermissionID], [RoleID], [PermissionID]) VALUES (596, 9, 226)
GO
INSERT [sec].[RolePermissions] ([RolePermissionID], [RoleID], [PermissionID]) VALUES (597, 9, 233)
GO
INSERT [sec].[RolePermissions] ([RolePermissionID], [RoleID], [PermissionID]) VALUES (598, 9, 234)
GO
INSERT [sec].[RolePermissions] ([RolePermissionID], [RoleID], [PermissionID]) VALUES (599, 9, 235)
GO
INSERT [sec].[RolePermissions] ([RolePermissionID], [RoleID], [PermissionID]) VALUES (621, 9, 242)
GO
INSERT [sec].[RolePermissions] ([RolePermissionID], [RoleID], [PermissionID]) VALUES (619, 9, 243)
GO
INSERT [sec].[RolePermissions] ([RolePermissionID], [RoleID], [PermissionID]) VALUES (726, 9, 293)
GO
INSERT [sec].[RolePermissions] ([RolePermissionID], [RoleID], [PermissionID]) VALUES (692, 10, 196)
GO
INSERT [sec].[RolePermissions] ([RolePermissionID], [RoleID], [PermissionID]) VALUES (693, 10, 198)
GO
INSERT [sec].[RolePermissions] ([RolePermissionID], [RoleID], [PermissionID]) VALUES (694, 10, 205)
GO
INSERT [sec].[RolePermissions] ([RolePermissionID], [RoleID], [PermissionID]) VALUES (695, 10, 206)
GO
INSERT [sec].[RolePermissions] ([RolePermissionID], [RoleID], [PermissionID]) VALUES (696, 10, 207)
GO
INSERT [sec].[RolePermissions] ([RolePermissionID], [RoleID], [PermissionID]) VALUES (697, 10, 244)
GO
INSERT [sec].[RolePermissions] ([RolePermissionID], [RoleID], [PermissionID]) VALUES (698, 10, 245)
GO
INSERT [sec].[RolePermissions] ([RolePermissionID], [RoleID], [PermissionID]) VALUES (699, 10, 246)
GO
INSERT [sec].[RolePermissions] ([RolePermissionID], [RoleID], [PermissionID]) VALUES (700, 10, 247)
GO
INSERT [sec].[RolePermissions] ([RolePermissionID], [RoleID], [PermissionID]) VALUES (701, 10, 248)
GO
INSERT [sec].[RolePermissions] ([RolePermissionID], [RoleID], [PermissionID]) VALUES (702, 10, 249)
GO
INSERT [sec].[RolePermissions] ([RolePermissionID], [RoleID], [PermissionID]) VALUES (703, 10, 250)
GO
INSERT [sec].[RolePermissions] ([RolePermissionID], [RoleID], [PermissionID]) VALUES (704, 10, 251)
GO
INSERT [sec].[RolePermissions] ([RolePermissionID], [RoleID], [PermissionID]) VALUES (705, 10, 252)
GO
INSERT [sec].[RolePermissions] ([RolePermissionID], [RoleID], [PermissionID]) VALUES (706, 10, 253)
GO
INSERT [sec].[RolePermissions] ([RolePermissionID], [RoleID], [PermissionID]) VALUES (707, 10, 254)
GO
INSERT [sec].[RolePermissions] ([RolePermissionID], [RoleID], [PermissionID]) VALUES (708, 10, 274)
GO
INSERT [sec].[RolePermissions] ([RolePermissionID], [RoleID], [PermissionID]) VALUES (709, 10, 275)
GO
INSERT [sec].[RolePermissions] ([RolePermissionID], [RoleID], [PermissionID]) VALUES (710, 10, 276)
GO
INSERT [sec].[RolePermissions] ([RolePermissionID], [RoleID], [PermissionID]) VALUES (711, 10, 277)
GO
SET IDENTITY_INSERT [sec].[RolePermissions] OFF
GO
SET IDENTITY_INSERT [sec].[Roles] ON 

GO
INSERT [sec].[Roles] ([RoleID], [RoleCode], [RoleNameAr], [RoleNameEn], [IsSystemRole], [IsActive]) VALUES (1, N'ADMIN', N'مدير النظام', N'Admin', 1, 1)
GO
INSERT [sec].[Roles] ([RoleID], [RoleCode], [RoleNameAr], [RoleNameEn], [IsSystemRole], [IsActive]) VALUES (2, N'DOCTOR', N'طبيب', N'Doctor', 1, 1)
GO
INSERT [sec].[Roles] ([RoleID], [RoleCode], [RoleNameAr], [RoleNameEn], [IsSystemRole], [IsActive]) VALUES (3, N'NURSE', N'تمريض', N'Nurse', 1, 1)
GO
INSERT [sec].[Roles] ([RoleID], [RoleCode], [RoleNameAr], [RoleNameEn], [IsSystemRole], [IsActive]) VALUES (4, N'LAB', N'المختبر', N'Lab', 1, 1)
GO
INSERT [sec].[Roles] ([RoleID], [RoleCode], [RoleNameAr], [RoleNameEn], [IsSystemRole], [IsActive]) VALUES (5, N'PHARMACY', N'الصيدلية', N'Pharmacy', 1, 1)
GO
INSERT [sec].[Roles] ([RoleID], [RoleCode], [RoleNameAr], [RoleNameEn], [IsSystemRole], [IsActive]) VALUES (6, N'RECEPTION', N'التسجيل', N'Reception', 1, 1)
GO
INSERT [sec].[Roles] ([RoleID], [RoleCode], [RoleNameAr], [RoleNameEn], [IsSystemRole], [IsActive]) VALUES (7, N'INFECTION_CONTROL', N'مكافحة العدوى', N'Infection Control', 1, 1)
GO
INSERT [sec].[Roles] ([RoleID], [RoleCode], [RoleNameAr], [RoleNameEn], [IsSystemRole], [IsActive]) VALUES (8, N'MANAGEMENT', N'الإدارة', N'Management', 1, 1)
GO
INSERT [sec].[Roles] ([RoleID], [RoleCode], [RoleNameAr], [RoleNameEn], [IsSystemRole], [IsActive]) VALUES (9, N'TECH_SUPPORT', N'الدعم الفني', N'Technical Support', 1, 1)
GO
INSERT [sec].[Roles] ([RoleID], [RoleCode], [RoleNameAr], [RoleNameEn], [IsSystemRole], [IsActive]) VALUES (10, N'STOREKEEPER', N'أمين المخزن', N'Store keeper', 1, 1)
GO
SET IDENTITY_INSERT [sec].[Roles] OFF
GO
SET IDENTITY_INSERT [alert].[AlertRules] ON 

GO
INSERT [alert].[AlertRules] ([AlertRuleID], [RuleCode], [RuleNameAr], [RuleNameEn], [ModuleCode], [AlertSeverityID], [ConditionExpression], [MessageTemplateAr], [IsActive]) VALUES (1, N'LOW_SPO2', N'انخفاض الأكسجين أثناء الجلسة', NULL, N'DIALYSIS', 3, N'SPO2 < 92', N'انخفاض تشبع الأكسجين للمريض أثناء جلسة الغسيل.', 1)
GO
INSERT [alert].[AlertRules] ([AlertRuleID], [RuleCode], [RuleNameAr], [RuleNameEn], [ModuleCode], [AlertSeverityID], [ConditionExpression], [MessageTemplateAr], [IsActive]) VALUES (2, N'LOW_BP', N'انخفاض الضغط أثناء الجلسة', NULL, N'DIALYSIS', 3, N'SystolicBP < 90', N'انخفاض ضغط الدم أثناء جلسة الغسيل.', 1)
GO
INSERT [alert].[AlertRules] ([AlertRuleID], [RuleCode], [RuleNameAr], [RuleNameEn], [ModuleCode], [AlertSeverityID], [ConditionExpression], [MessageTemplateAr], [IsActive]) VALUES (3, N'HIGH_POTASSIUM', N'ارتفاع البوتاسيوم', NULL, N'LAB', 3, N'Potassium >= 6', N'قيمة البوتاسيوم حرجة وتحتاج مراجعة طبية.', 1)
GO
INSERT [alert].[AlertRules] ([AlertRuleID], [RuleCode], [RuleNameAr], [RuleNameEn], [ModuleCode], [AlertSeverityID], [ConditionExpression], [MessageTemplateAr], [IsActive]) VALUES (4, N'INFECTION_MACHINE_CONFLICT', N'تعارض عدوى مع جهاز', NULL, N'INFECTION', 4, N'Patient infection != machine isolation', N'يوجد تعارض بين حالة العدوى والجهاز/الغرفة المحددة.', 1)
GO
INSERT [alert].[AlertRules] ([AlertRuleID], [RuleCode], [RuleNameAr], [RuleNameEn], [ModuleCode], [AlertSeverityID], [ConditionExpression], [MessageTemplateAr], [IsActive]) VALUES (5, N'LOW_STOCK', N'نقص مخزون', NULL, N'INVENTORY', 2, N'Qty <= MinStock', N'الصنف وصل إلى الحد الأدنى للمخزون.', 1)
GO
SET IDENTITY_INSERT [alert].[AlertRules] OFF
GO
SET IDENTITY_INSERT [reporting].[ReportCatalog] ON 

GO
INSERT [reporting].[ReportCatalog] ([ReportCatalogID], [ReportCode], [ReportNameAr], [ModuleCode], [DescriptionAr], [SupportsPdf], [SupportsExcel], [RequiresApproval], [PermissionCode], [IsActive]) VALUES (1, N'DAILY_SESSIONS', N'تقرير الجلسات اليومي', N'DIALYSIS', N'الجلسات حسب التاريخ والوردية والطبيب والمجموعة', 1, 1, 0, N'REPORT.VIEW', 1)
GO
INSERT [reporting].[ReportCatalog] ([ReportCatalogID], [ReportCode], [ReportNameAr], [ModuleCode], [DescriptionAr], [SupportsPdf], [SupportsExcel], [RequiresApproval], [PermissionCode], [IsActive]) VALUES (2, N'ABSENCE_REPORT', N'تقرير الغياب', N'DIALYSIS', N'غياب المرضى حسب الفترة والطبيب والمدينة', 1, 1, 0, N'REPORT.VIEW', 1)
GO
INSERT [reporting].[ReportCatalog] ([ReportCatalogID], [ReportCode], [ReportNameAr], [ModuleCode], [DescriptionAr], [SupportsPdf], [SupportsExcel], [RequiresApproval], [PermissionCode], [IsActive]) VALUES (3, N'PATIENTS_BY_CITY', N'المرضى حسب المدينة', N'EMR', N'إحصاء المرضى حسب المدن والمناطق', 1, 1, 0, N'REPORT.VIEW', 1)
GO
INSERT [reporting].[ReportCatalog] ([ReportCatalogID], [ReportCode], [ReportNameAr], [ModuleCode], [DescriptionAr], [SupportsPdf], [SupportsExcel], [RequiresApproval], [PermissionCode], [IsActive]) VALUES (4, N'INFECTION_MONTHLY', N'تقرير مكافحة العدوى الشهري', N'INFECTION', N'HBV/HCV/HIV والحالات الجديدة والسلبية', 1, 1, 0, N'REPORT.VIEW', 1)
GO
INSERT [reporting].[ReportCatalog] ([ReportCatalogID], [ReportCode], [ReportNameAr], [ModuleCode], [DescriptionAr], [SupportsPdf], [SupportsExcel], [RequiresApproval], [PermissionCode], [IsActive]) VALUES (5, N'INVENTORY_STOCK', N'تقرير رصيد المخزون', N'INVENTORY', N'الرصيد حسب الصنف والمخزن والتشغيلة', 1, 1, 0, N'INVENTORY.REPORTS', 1)
GO
INSERT [reporting].[ReportCatalog] ([ReportCatalogID], [ReportCode], [ReportNameAr], [ModuleCode], [DescriptionAr], [SupportsPdf], [SupportsExcel], [RequiresApproval], [PermissionCode], [IsActive]) VALUES (6, N'COST_EXECUTIVE', N'تقرير التكلفة التنفيذي', N'COSTING', N'تكلفة المريض والجلسة والجهاز والطبيب', 1, 1, 0, N'PATIENT.COST.VIEW', 1)
GO
INSERT [reporting].[ReportCatalog] ([ReportCatalogID], [ReportCode], [ReportNameAr], [ModuleCode], [DescriptionAr], [SupportsPdf], [SupportsExcel], [RequiresApproval], [PermissionCode], [IsActive]) VALUES (7, N'MACHINE_USAGE', N'تقرير الأجهزة والصيانة', N'MACHINES', N'ساعات تشغيل الأجهزة وعدد الجلسات والصيانة القادمة', 1, 1, 0, N'MACHINE.VIEW', 1)
GO
INSERT [reporting].[ReportCatalog] ([ReportCatalogID], [ReportCode], [ReportNameAr], [ModuleCode], [DescriptionAr], [SupportsPdf], [SupportsExcel], [RequiresApproval], [PermissionCode], [IsActive]) VALUES (8, N'MEDICATION_BAGS', N'تقرير شنط الأدوية', N'PHARMACY', N'الشنط المسلمة والمتأخرة والتكلفة الشهرية', 1, 1, 0, N'PHARMACY.VIEW', 1)
GO
SET IDENTITY_INSERT [reporting].[ReportCatalog] OFF
GO
INSERT [dbo].[Tools] ([ToolID], [PhotoPath], [UpdatedAt], [UpdatedByUserID], [ArchivePath], [MedicationBagAlertDays]) VALUES (1, N'D:\MySystems\NephroCare System\PatientPhotos', CAST(N'2026-05-31T19:49:55.0000000' AS DateTime2), NULL, N'D:\MySystems\NephroCare System\Archive', 7)
GO
EXEC sp_MSforeachtable 'ALTER TABLE ? WITH CHECK CHECK CONSTRAINT ALL';
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO

CREATE TRIGGER [dialysis].[trg_DialysisSessions_ApprovalCosting]
ON [dialysis].[DialysisSessions]
AFTER UPDATE
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @ApprovedSessions TABLE
    (
        DialysisSessionID BIGINT NOT NULL,
        PatientID INT NOT NULL,
        ResponsibleDoctorID INT NULL,
        TreatmentGroupID INT NULL,
        MachineID INT NULL,
        SessionDate DATE NOT NULL,
        ClosedByUserID INT NULL
    );

    DECLARE @Costs TABLE
    (
        DialysisSessionID BIGINT NOT NULL,
        PatientID INT NOT NULL,
        ResponsibleDoctorID INT NULL,
        TreatmentGroupID INT NULL,
        MachineID INT NULL,
        SessionDate DATE NOT NULL,
        MedicationCost DECIMAL(18,4) NOT NULL,
        ConsumableCost DECIMAL(18,4) NOT NULL,
        LabCost DECIMAL(18,4) NOT NULL,
        MachineCost DECIMAL(18,4) NOT NULL,
        OperatingCost DECIMAL(18,4) NOT NULL
    );

    INSERT INTO @ApprovedSessions (DialysisSessionID, PatientID, ResponsibleDoctorID, TreatmentGroupID, MachineID, SessionDate, ClosedByUserID)
    SELECT i.DialysisSessionID, i.PatientID, i.ResponsibleDoctorID, i.TreatmentGroupID,
           i.MachineID, i.SessionDate, i.ClosedByUserID
    FROM inserted i
    INNER JOIN deleted d ON d.DialysisSessionID = i.DialysisSessionID
    WHERE i.SessionStatusID = 8
      AND ISNULL(d.SessionStatusID, 0) <> 8;

    INSERT INTO @Costs
    (DialysisSessionID, PatientID, ResponsibleDoctorID, TreatmentGroupID, MachineID, SessionDate,
     MedicationCost, ConsumableCost, LabCost, MachineCost, OperatingCost)
    SELECT s.DialysisSessionID, s.PatientID, s.ResponsibleDoctorID, s.TreatmentGroupID,
               s.MachineID, s.SessionDate,
               ISNULL((
                    SELECT SUM(CASE WHEN ISNULL(ii.ItemTypeCode, N'') IN (N'MEDICATION', N'DRUG') THEN vi.Quantity * ISNULL(vi.UnitCost, 0) ELSE 0 END)
                    FROM inventory.IssueVouchers v
                    INNER JOIN inventory.IssueVoucherItems vi ON vi.IssueVoucherID = v.IssueVoucherID
                    INNER JOIN inventory.InventoryItems ii ON ii.InventoryItemID = vi.InventoryItemID
                    WHERE v.DialysisSessionID = s.DialysisSessionID AND v.IssueStatus = N'APPROVED'
               ), 0) AS MedicationCost,
               ISNULL((
                    SELECT SUM(CASE WHEN ISNULL(ii.ItemTypeCode, N'') NOT IN (N'MEDICATION', N'DRUG') THEN vi.Quantity * ISNULL(vi.UnitCost, 0) ELSE 0 END)
                    FROM inventory.IssueVouchers v
                    INNER JOIN inventory.IssueVoucherItems vi ON vi.IssueVoucherID = v.IssueVoucherID
                    INNER JOIN inventory.InventoryItems ii ON ii.InventoryItemID = vi.InventoryItemID
                    WHERE v.DialysisSessionID = s.DialysisSessionID AND v.IssueStatus = N'APPROVED'
               ), 0) AS ConsumableCost,
               ISNULL((
                    SELECT SUM(ISNULL(lt.UnitCost, 0))
                    FROM lab.LabOrders lo
                    INNER JOIN lab.LabOrderTests lot ON lot.LabOrderID = lo.LabOrderID AND lot.TestStatus <> N'CANCELLED'
                    INNER JOIN ref.LabTests lt ON lt.LabTestID = lot.LabTestID
                    WHERE lo.DialysisSessionID = s.DialysisSessionID AND lo.OrderStatus <> N'CANCELLED'
               ), 0) AS LabCost,
               ISNULL((SELECT TOP 1 CostPerSession FROM dialysis.DialysisMachines WHERE MachineID = s.MachineID), 0) AS MachineCost,
               ISNULL((SELECT MAX(UnitCost) FROM costing.OperatingCostRates WHERE IsActive = 1 AND CostScope IN (N'SESSION', N'OVERHEAD')), 0) AS OperatingCost
        FROM @ApprovedSessions s;

    MERGE costing.SessionCostBreakdown AS target
    USING @Costs AS src
       ON target.DialysisSessionID = src.DialysisSessionID
    WHEN MATCHED THEN
        UPDATE SET
            PatientID = src.PatientID,
            DoctorStaffID = src.ResponsibleDoctorID,
            TreatmentGroupID = src.TreatmentGroupID,
            MachineID = src.MachineID,
            SessionDate = src.SessionDate,
            MedicationCost = src.MedicationCost,
            ConsumableCost = src.ConsumableCost,
            LabCost = src.LabCost,
            MachineCost = src.MachineCost,
            OperatingCost = src.OperatingCost,
            CalculatedAt = SYSDATETIME()
    WHEN NOT MATCHED THEN
        INSERT (DialysisSessionID, PatientID, DoctorStaffID, TreatmentGroupID, MachineID, SessionDate,
                MedicationCost, ConsumableCost, LabCost, MachineCost, OperatingCost)
        VALUES (src.DialysisSessionID, src.PatientID, src.ResponsibleDoctorID, src.TreatmentGroupID, src.MachineID, src.SessionDate,
                src.MedicationCost, src.ConsumableCost, src.LabCost, src.MachineCost, src.OperatingCost);

    UPDATE ds
    SET InventoryCost = c.MedicationCost + c.ConsumableCost,
        LabCost = c.LabCost,
        MachineCost = c.MachineCost,
        TotalSessionCost = c.MedicationCost + c.ConsumableCost + c.LabCost + c.MachineCost + c.OperatingCost,
        ActualEndTime = ISNULL(ds.ActualEndTime, SYSDATETIME()),
        ClosedAt = ISNULL(ds.ClosedAt, SYSDATETIME())
    FROM dialysis.DialysisSessions ds
    INNER JOIN @Costs c ON c.DialysisSessionID = ds.DialysisSessionID;

    UPDATE logu
    SET ReleasedAt = ISNULL(logu.ReleasedAt, SYSDATETIME()),
        ReleasedByUserID = COALESCE(logu.ReleasedByUserID, a.ClosedByUserID),
        StatusAfterSessionID = 1,
        Notes = COALESCE(logu.Notes + N' - ', N'') + N'إغلاق تلقائي بعد اعتماد الجلسة'
    FROM dialysis.MachineUsageLogs logu
    INNER JOIN @ApprovedSessions a ON a.DialysisSessionID = logu.DialysisSessionID
    WHERE logu.ReleasedAt IS NULL;

    UPDATE m
    SET DeviceStatusID = 1,
        UpdatedAt = SYSDATETIME(),
        UpdatedByUserID = COALESCE(a.ClosedByUserID, m.UpdatedByUserID)
    FROM dialysis.DialysisMachines m
    INNER JOIN @ApprovedSessions a ON a.MachineID = m.MachineID
    WHERE m.DeviceStatusID = 2;

    MERGE costing.PatientMonthlyCostSummary AS target
    USING (
        SELECT PatientID, YEAR(SessionDate) AS CostYear, MONTH(SessionDate) AS CostMonth,
               COUNT(*) AS SessionsCount,
               SUM(MedicationCost) AS MedicationCost,
               SUM(ConsumableCost) AS ConsumableCost,
               SUM(LabCost) AS LabCost,
               SUM(MachineCost) AS MachineCost,
               CAST(0 AS DECIMAL(18,4)) AS MedicationBagCost,
               SUM(TotalCost) AS TotalCost
        FROM costing.SessionCostBreakdown
        WHERE PatientID IN (SELECT PatientID FROM @ApprovedSessions)
        GROUP BY PatientID, YEAR(SessionDate), MONTH(SessionDate)
    ) AS src
       ON target.PatientID = src.PatientID AND target.CostYear = src.CostYear AND target.CostMonth = src.CostMonth
    WHEN MATCHED THEN
        UPDATE SET SessionsCount = src.SessionsCount,
                   MedicationCost = src.MedicationCost,
                   ConsumableCost = src.ConsumableCost,
                   LabCost = src.LabCost,
                   MachineCost = src.MachineCost,
                   MedicationBagCost = src.MedicationBagCost,
                   CalculatedAt = SYSDATETIME()
    WHEN NOT MATCHED THEN
        INSERT (PatientID, CostYear, CostMonth, SessionsCount, MedicationCost, ConsumableCost, LabCost, MachineCost, MedicationBagCost)
        VALUES (src.PatientID, src.CostYear, src.CostMonth, src.SessionsCount, src.MedicationCost, src.ConsumableCost, src.LabCost, src.MachineCost, src.MedicationBagCost);
END;

GO
ALTER TABLE [dialysis].[DialysisSessions] ENABLE TRIGGER [trg_DialysisSessions_ApprovalCosting]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO

CREATE TRIGGER [dialysis].[trg_DialysisSessions_AttendanceAlerts]
ON [dialysis].[DialysisSessions]
AFTER INSERT, UPDATE
AS
BEGIN
    SET NOCOUNT ON;

    INSERT INTO alert.SystemIntegrationEvents
    (PatientID, DialysisSessionID, EventSource, EventType, EventTitle, EventDetails, SeverityCode, IsOpen, SourceRecordID)
    SELECT i.PatientID, i.DialysisSessionID, N'DIALYSIS', N'PATIENT_ABSENCE',
           N'غياب مريض عن جلسة غسيل',
           N'تم تسجيل غياب المريض عن الجلسة رقم ' + ISNULL(i.SessionNo, N''),
           CASE WHEN i.AttendanceStatusID = 5 THEN N'HIGH' ELSE N'MEDIUM' END,
           1, i.DialysisSessionID
    FROM inserted i
    LEFT JOIN deleted d ON d.DialysisSessionID = i.DialysisSessionID
    WHERE i.AttendanceStatusID IN (4,5)
      AND ISNULL(d.AttendanceStatusID, 0) <> i.AttendanceStatusID
      AND NOT EXISTS (
          SELECT 1 FROM alert.SystemIntegrationEvents e
          WHERE e.EventSource = N'DIALYSIS'
            AND e.EventType = N'PATIENT_ABSENCE'
            AND e.SourceRecordID = i.DialysisSessionID
      );
END;

GO
ALTER TABLE [dialysis].[DialysisSessions] ENABLE TRIGGER [trg_DialysisSessions_AttendanceAlerts]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
CREATE TRIGGER [dialysis].[trg_BlockSessionMedicationsAfterApproval] ON [dialysis].[SessionMedications] AFTER INSERT, UPDATE, DELETE AS
BEGIN
    IF EXISTS (
        SELECT 1
        FROM (
            SELECT DialysisSessionID FROM inserted
            UNION
            SELECT DialysisSessionID FROM deleted
        ) x
        INNER JOIN dialysis.DialysisSessions ds ON ds.DialysisSessionID = x.DialysisSessionID
        WHERE ds.SessionStatusID <> 6
    )
    BEGIN
        RAISERROR(N'لا يمكن إدخال أو تعديل أدوية الجلسة إلا إذا كانت حالة الجلسة مفتوحة.', 16, 1);
        ROLLBACK TRANSACTION;
        RETURN;
    END
END;

GO
ALTER TABLE [dialysis].[SessionMedications] ENABLE TRIGGER [trg_BlockSessionMedicationsAfterApproval]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
CREATE TRIGGER [dialysis].[trg_BlockSessionReadingsAfterApproval] ON [dialysis].[SessionReadings] AFTER INSERT, UPDATE, DELETE AS
BEGIN
    IF EXISTS (
        SELECT 1
        FROM (
            SELECT DialysisSessionID FROM inserted
            UNION
            SELECT DialysisSessionID FROM deleted
        ) x
        INNER JOIN dialysis.DialysisSessions ds ON ds.DialysisSessionID = x.DialysisSessionID
        WHERE ds.SessionStatusID <> 6
    )
    BEGIN
        RAISERROR(N'لا يمكن إدخال أو تعديل قراءات التمريض إلا إذا كانت حالة الجلسة مفتوحة.', 16, 1);
        ROLLBACK TRANSACTION;
        RETURN;
    END
END;

GO
ALTER TABLE [dialysis].[SessionReadings] ENABLE TRIGGER [trg_BlockSessionReadingsAfterApproval]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
CREATE TRIGGER [inventory].[trg_BlockIssueVouchersAfterSessionApproval] ON [inventory].[IssueVouchers] AFTER INSERT, UPDATE, DELETE AS
BEGIN
    IF EXISTS (
        SELECT 1
        FROM (
            SELECT DialysisSessionID FROM inserted WHERE DialysisSessionID IS NOT NULL
            UNION
            SELECT DialysisSessionID FROM deleted WHERE DialysisSessionID IS NOT NULL
        ) x
        INNER JOIN dialysis.DialysisSessions ds ON ds.DialysisSessionID = x.DialysisSessionID
        WHERE ds.SessionStatusID <> 6
    )
    BEGIN
        RAISERROR(N'لا يمكن إنشاء أو تعديل صرف مخزني مرتبط بجلسة إلا إذا كانت حالة الجلسة مفتوحة.', 16, 1);
        ROLLBACK TRANSACTION;
        RETURN;
    END
END;

GO
ALTER TABLE [inventory].[IssueVouchers] ENABLE TRIGGER [trg_BlockIssueVouchersAfterSessionApproval]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE TRIGGER [inventory].[trg_StockMovements_CountFreeze] ON [inventory].[StockMovements] AFTER INSERT AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @Msg NVARCHAR(400);
    SELECT TOP 1 @Msg = N'المخزن «' + l.LocationNameAr + N'» تحت الجرد (' + c.CountNo + N'): الحركة موقوفة حتى اعتماد الجرد أو إلغائه.'
    FROM inserted i
    INNER JOIN inventory.InventoryCounts c ON c.InventoryLocationID = i.InventoryLocationID AND c.CountStatus = N'IN_PROGRESS'
    INNER JOIN inventory.InventoryLocations l ON l.InventoryLocationID = i.InventoryLocationID;
    IF @Msg IS NOT NULL
    BEGIN
        RAISERROR(@Msg, 16, 1);
        ROLLBACK TRANSACTION;
        RETURN;
    END
END;

GO
ALTER TABLE [inventory].[StockMovements] ENABLE TRIGGER [trg_StockMovements_CountFreeze]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO

CREATE TRIGGER [lab].[trg_BlockLabOrdersAfterSessionApproval] ON [lab].[LabOrders] AFTER INSERT, UPDATE, DELETE AS
BEGIN
    IF (
        NOT EXISTS (SELECT 1 FROM deleted)
        OR UPDATE(DialysisSessionID)
    )
    AND EXISTS (
        SELECT 1
        FROM inserted i
        INNER JOIN dialysis.DialysisSessions ds ON ds.DialysisSessionID = i.DialysisSessionID
        WHERE i.DialysisSessionID IS NOT NULL
          AND ds.SessionStatusID <> 6
    )
    BEGIN
        RAISERROR(N'لا يمكن ربط طلب تحليل بجلسة إلا إذا كانت حالة الجلسة مفتوحة.', 16, 1);
        ROLLBACK TRANSACTION;
        RETURN;
    END

    IF NOT EXISTS (SELECT 1 FROM inserted)
       AND EXISTS (
        SELECT 1
        FROM deleted d
        INNER JOIN dialysis.DialysisSessions ds ON ds.DialysisSessionID = d.DialysisSessionID
        WHERE d.DialysisSessionID IS NOT NULL
          AND ds.SessionStatusID IN (8, 9, 4)
    )
    BEGIN
        RAISERROR(N'لا يمكن حذف طلب تحليل مرتبط بجلسة مكتملة أو غياب أو ملغاة.', 16, 1);
        ROLLBACK TRANSACTION;
        RETURN;
    END
END;

GO
ALTER TABLE [lab].[LabOrders] ENABLE TRIGGER [trg_BlockLabOrdersAfterSessionApproval]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO

/* ---------- 6. Critical results alert the responsible doctor ----------
   Responsible doctor: the session's doctor, else the patient's primary doctor,
   else the supervising doctor of the patient's group, else the doctor on the patient file. */
CREATE TRIGGER [lab].[trg_LabResults_CriticalNotification] ON [lab].[LabResults] AFTER INSERT, UPDATE AS
BEGIN
    SET NOCOUNT ON;
    INSERT INTO lab.LabCriticalNotifications (LabResultID, PatientID, DoctorStaffID, NotificationText)
    SELECT i.LabResultID,
           i.PatientID,
           COALESCE(ds.ResponsibleDoctorID, pa.DoctorStaffID, tg.SupervisingDoctorID, p.SupervisingDoctorID),
           LEFT(N'نتيجة حرجة: ' + ISNULL(lt.TestNameAr, N'تحليل') + N' = '
                + COALESCE(CONVERT(NVARCHAR(40), CAST(i.NumericValue AS DECIMAL(18,2))), i.TextValue, N'-')
                + ISNULL(N' ' + u.UnitCode, N''), 1000)
    FROM inserted i
    LEFT JOIN deleted d ON d.LabResultID = i.LabResultID
    INNER JOIN core.Patients p ON p.PatientID = i.PatientID
    LEFT JOIN ref.LabTests lt ON lt.LabTestID = i.LabTestID
    LEFT JOIN ref.UnitsOfMeasure u ON u.UnitID = lt.UnitID
    LEFT JOIN dialysis.DialysisSessions ds ON ds.DialysisSessionID = i.DialysisSessionID
    LEFT JOIN dialysis.TreatmentGroups tg ON tg.TreatmentGroupID = p.CurrentTreatmentGroupID
    OUTER APPLY (
        SELECT TOP 1 a.DoctorStaffID
        FROM core.PatientDoctorAssignments a
        WHERE a.PatientID = i.PatientID AND a.IsPrimary = 1 AND a.EndDate IS NULL
        ORDER BY a.PatientDoctorAssignmentID DESC
    ) pa
    WHERE i.IsCritical = 1
      -- new critical result, or the value of a critical result changed
      AND (d.LabResultID IS NULL
           OR ISNULL(d.IsCritical, 0) = 0
           OR ISNULL(d.NumericValue, -999999) <> ISNULL(i.NumericValue, -999999)
           OR ISNULL(d.TextValue, N'') <> ISNULL(i.TextValue, N''))
      -- one open alert per result is enough
      AND NOT EXISTS (SELECT 1 FROM lab.LabCriticalNotifications n
                      WHERE n.LabResultID = i.LabResultID AND n.NotificationStatus = N'OPEN');
END;

GO
ALTER TABLE [lab].[LabResults] ENABLE TRIGGER [trg_LabResults_CriticalNotification]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO

CREATE TRIGGER [lab].[trg_LabResults_PositiveInfectionSync]
ON [lab].[LabResults]
AFTER INSERT, UPDATE
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @Resolved TABLE
    (
        LabResultID BIGINT NOT NULL,
        LabOrderID BIGINT NULL,
        PatientID INT NOT NULL,
        DialysisSessionID BIGINT NULL,
        TextValue NVARCHAR(500) NULL,
        TestCode NVARCHAR(50) NOT NULL,
        InfectionCode NVARCHAR(50) NOT NULL,
        InfectionTypeID TINYINT NOT NULL
    );

    INSERT INTO @Resolved (LabResultID, LabOrderID, PatientID, DialysisSessionID, TextValue, TestCode, InfectionCode, InfectionTypeID)
    SELECT p.LabResultID, p.LabOrderID, p.PatientID, p.DialysisSessionID, p.TextValue, p.TestCode, p.InfectionCode, it.InfectionTypeID
    FROM
    (
        SELECT i.LabResultID, i.LabOrderID, i.PatientID, i.DialysisSessionID, i.TextValue,
               lt.TestCode,
               CASE
                   WHEN UPPER(lt.TestCode) LIKE N'%HIV%' THEN N'HIV_POSITIVE'
                   WHEN UPPER(lt.TestCode) LIKE N'%HBV%' OR UPPER(lt.TestCode) LIKE N'%HBSAG%' THEN N'HBV_POSITIVE'
                   WHEN UPPER(lt.TestCode) LIKE N'%HCV%' THEN N'HCV_POSITIVE'
               END AS InfectionCode
        FROM inserted i
        INNER JOIN ref.LabTests lt ON lt.LabTestID = i.LabTestID
        WHERE (
              UPPER(ISNULL(i.TextValue, N'')) LIKE N'%POSITIVE%'
           OR ISNULL(i.TextValue, N'') LIKE N'%موجب%'
           OR ISNULL(i.TextValue, N'') LIKE N'%+%'
        )
          AND (
              UPPER(lt.TestCode) LIKE N'%HIV%'
           OR UPPER(lt.TestCode) LIKE N'%HBV%'
           OR UPPER(lt.TestCode) LIKE N'%HBSAG%'
           OR UPPER(lt.TestCode) LIKE N'%HCV%'
          )
    ) p
    INNER JOIN ref.InfectionTypes it ON it.InfectionCode = p.InfectionCode
    WHERE p.InfectionCode IS NOT NULL;

    UPDATE cp
    SET CurrentInfectionTypeID = r.InfectionTypeID,
        UpdatedAt = SYSDATETIME()
    FROM core.Patients cp
    INNER JOIN @Resolved r ON r.PatientID = cp.PatientID;

    INSERT INTO infection.PatientInfectionHistory
    (PatientID, InfectionTypeID, TestDate, ResultText, EffectiveFrom, Notes, RecordedByUserID, SourceType,
     SourceTable, SourceRecordID, LabOrderID, LabResultID, ChangeReason, CreatedByUserID)
    SELECT r.PatientID, r.InfectionTypeID, CONVERT(date, GETDATE()), r.TextValue, CONVERT(date, GETDATE()),
           N'تحديث تلقائي من نتيجة مختبر موجبة', NULL, N'LAB_RESULT',
           N'lab.LabResults', r.LabResultID, r.LabOrderID, r.LabResultID,
           N'نتيجة عدوى موجبة', NULL
    FROM @Resolved r
    WHERE NOT EXISTS (
        SELECT 1 FROM infection.PatientInfectionHistory h
        WHERE h.LabResultID = r.LabResultID
    );

    INSERT INTO alert.SystemIntegrationEvents
    (PatientID, DialysisSessionID, EventSource, EventType, EventTitle, EventDetails, SeverityCode, IsOpen, SourceRecordID)
    SELECT r.PatientID, r.DialysisSessionID, N'LAB', N'POSITIVE_INFECTION',
           N'نتيجة عدوى موجبة',
           N'تم اعتماد أو حفظ نتيجة موجبة لتحليل ' + r.TestCode + N': ' + ISNULL(r.TextValue, N''),
           N'CRITICAL', 1, r.LabResultID
    FROM @Resolved r
    WHERE NOT EXISTS (
        SELECT 1 FROM alert.SystemIntegrationEvents e
        WHERE e.EventSource = N'LAB'
          AND e.EventType = N'POSITIVE_INFECTION'
          AND e.SourceRecordID = r.LabResultID
    );
END;

GO
ALTER TABLE [lab].[LabResults] ENABLE TRIGGER [trg_LabResults_PositiveInfectionSync]
GO
-- Defaults a new installation starts with that live in operational tables (not copied from the reference
-- database, which holds the center's own data). Appended to 001_full_schema.sql by generate-install-script.ps1.

-- 040: periodic maintenance plans for all machines; the center edits or stops them from the machines screen.
IF NOT EXISTS (SELECT 1 FROM ops.MaintenancePlans)
    INSERT INTO ops.MaintenancePlans (MachineID, TaskNameAr, IntervalType, IntervalValue, WarnBefore, Instructions)
    VALUES
     (NULL, N'صيانة وقائية شهرية', N'DAYS', 30, 5, N'فحص التسريب، الحساسات، المضخات، وإنذارات الجهاز.'),
     (NULL, N'تغيير الفلاتر', N'HOURS', 500, 50, N'تغيير فلاتر الماء والسوائل حسب ساعات التشغيل.'),
     (NULL, N'معايرة سنوية من الشركة', N'DAYS', 365, 30, N'معايرة الموصلية والحرارة والضغط وإصدار شهادة.');
GO

IF OBJECT_ID(N'app.SchemaVersion', N'U') IS NULL
    CREATE TABLE app.SchemaVersion (Version NVARCHAR(20) NOT NULL, AppliedAt DATETIME2 NOT NULL CONSTRAINT DF_SchemaVersion_AppliedAt DEFAULT (SYSDATETIME()), Note NVARCHAR(200) NULL);
INSERT INTO app.SchemaVersion (Version, Note) VALUES (N'040', N'New installation from 001_full_schema.sql');
GO
