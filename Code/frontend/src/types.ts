export type AuthUser = {
  userId: number
  staffId: number
  loginName: string
  displayName: string
  staffName: string
  roles: string[]
  mustChangePassword?: boolean
}

export type AuthState = {
  token: string
  user: AuthUser
  permissions: string[]
}

export type DashboardSummary = {
  activePatients: number
  todaySessions: number
  machines: number
  stoppedMachines: number
  criticalLabs: number
  openAlerts: number
  infectionPatients: number
  overdueOpenSessions?: number
  openSessionsToday?: number
  completedToday?: number
  absentToday?: number
  completedMonth?: number
  absentMonth?: number
  criticalMonth?: number
  criticalReviewedMonth?: number
}

export type PatientListItem = {
  patientId: number
  medicalRecordNo: string
  registrationNo?: string
  fullNameAr: string
  nationalNo?: string
  genderNameAr: string
  patientStatusNameAr: string
  mobileNo?: string
  cityName?: string
  nationalityNameAr?: string
  treatmentGroupNameAr?: string
  doctorName?: string
  infectionNameAr?: string
}

export type PatientSearchFilters = {
  search: string
  fileNo: string
  registrationNo: string
  nationalNo: string
  phone: string
  city: string
  nationality: string
  gender: string
  doctor: string
  doctorId: string
  treatmentGroup: string
  patientStatus: string
  infection: string
  infectionPositive: boolean
}

export type DashboardDrilldown = {
  patients?: Partial<PatientSearchFilters>
  sessionsDate?: string
  labCriticalOnly?: boolean
  storesScreen?: 'dashboard' | 'itemForm' | 'items' | 'suppliers' | 'receipts' | 'issues' | 'returns' | 'transfers' | 'adjustments' | 'disposals' | 'movements' | 'alerts' | 'reports'
  machinesReport?: 'stopped'
}

export type StoreItemFilters = {
  search: string
  itemType: string
  categoryId: number | ''
  locationId: number | ''
  batchNo: string
  lowStock: boolean
  expired: boolean
  expiringSoon: boolean
  usedInBags: boolean
  usedInSessions: boolean
}

export type PatientDetails = {
  patientId: number
  medicalRecordNo: string
  registrationNo?: string
  fullNameAr: string
  fullNameEn?: string
  nationalNo?: string
  genderId: number
  dateOfBirth?: string
  mobileNo?: string
  phoneNo?: string
  addressText?: string
  cityName?: string
  cityId?: number
  nationalityId?: number
  bloodGroupId?: number
  maritalStatusId?: number
  contactPersonName?: string
  emergencyPhone?: string
  occupation?: string
  registrationDate?: string
  primaryDiagnosis?: string
  kidneyFailureCause?: string
  chronicDiseasesText?: string
  hasDiabetes: boolean
  hasHypertension: boolean
  hasHeartDisease: boolean
  hasLiverDisease: boolean
  otherDiseasesText?: string
  drugAllergiesText?: string
  additionalMedicalNotes?: string
  currentTreatmentGroupId?: number
  patientStatusId: number
  qrCodeValue?: string
  photoPath?: string
}

export type PatientForm = {
  medicalRecordNo: string
  registrationNo: string
  fullNameAr: string
  fullNameEn: string
  nationalNo: string
  genderId: number
  dateOfBirth: string
  mobileNo: string
  phoneNo: string
  addressText: string
  cityName: string
  cityId: number | ''
  nationalityId: number | ''
  bloodGroupId: number | ''
  maritalStatusId: number | ''
  contactPersonName: string
  emergencyPhone: string
  occupation: string
  registrationDate: string
  primaryDiagnosis: string
  kidneyFailureCause: string
  chronicDiseasesText: string
  hasDiabetes: boolean
  hasHypertension: boolean
  hasHeartDisease: boolean
  hasLiverDisease: boolean
  otherDiseasesText: string
  drugAllergiesText: string
  additionalMedicalNotes: string
  currentTreatmentGroupId: number | ''
  patientStatusId: number
}

export type Page = 'dashboard' | 'enterprise' | 'doctor' | 'nursing' | 'patients' | 'patientForm' | 'patientTimeline' | 'patientFile' | 'sessions' | 'sessionForm' | 'schedule' | 'lab' | 'labForm' | 'labCatalog' | 'patientRegistry' | 'staff' | 'users' | 'operations' | 'machines' | 'stores' | 'pharmacy' | 'medbags' | 'additions'

export type LookupItem = {
  id: number
  code: string
  name: string
}

export type PatientLookups = {
  doctors?: LookupItem[]
  nationalities: LookupItem[]
  cities: LookupItem[]
  bloodGroups: LookupItem[]
  maritalStatuses: LookupItem[]
  treatmentGroups: LookupItem[]
  patientStatuses: LookupItem[]
}

type RoleLookupItem = {
  roleId: number
  roleCode: string
  roleNameAr: string
}

export type PermissionLookupItem = {
  permissionId: number
  permissionCode: string
  permissionNameAr: string
  moduleCode?: string
  operationType?: string
}

export type StaffLookups = {
  staffCategories: LookupItem[]
  contractTypes: LookupItem[]
  salaryTypes: LookupItem[]
  departments: LookupItem[]
  roles: RoleLookupItem[]
}

export type StaffListItem = {
  staffId: number
  staffNo?: string
  fullNameAr: string
  nationalNo?: string
  mobileNo?: string
  jobTitleAr?: string
  staffCategoryNameAr: string
  departmentNameAr?: string
  isActive: boolean
  hasUser: boolean
}

export type StaffDetails = {
  staffId: number
  staffNo?: string
  fullNameAr: string
  dateOfBirth?: string
  nationalNo?: string
  addressText?: string
  jobTitleAr?: string
  staffAttribute?: string
  mobileNo?: string
  email?: string
  additionalNotes?: string
  hiringDate?: string
  joiningDate?: string
  practicePermitDate?: string
  staffCategoryId: number
  contractTypeId: number
  salaryTypeId: number
  departmentId?: number
  isActive: boolean
}

export type StaffForm = {
  staffNo: string
  fullNameAr: string
  dateOfBirth: string
  nationalNo: string
  addressText: string
  jobTitleAr: string
  staffAttribute: string
  mobileNo: string
  email: string
  additionalNotes: string
  hiringDate: string
  joiningDate: string
  practicePermitDate: string
  staffCategoryId: number
  contractTypeId: number
  salaryTypeId: number
  departmentId: number | ''
  isActive: boolean
}

export type UserListItem = {
  userId: number
  staffId: number
  loginName: string
  displayName: string
  staffName: string
  staffCategoryNameAr?: string
  isActive: boolean
  mustChangePassword: boolean
  lastLoginAt?: string
  roles: string[]
  directPermissions: string[]
  effectivePermissions: string[]
}

export type UserForm = {
  userId?: number
  staffId: number | ''
  loginName: string
  password: string
  displayName: string
  isActive: boolean
  mustChangePassword: boolean
  roleIds: number[]
  permissionIds: number[]
}

export type SessionLookupData = {
  patients: LookupItem[]
  treatmentGroups: LookupItem[]
  doctors: LookupItem[]
  nurses: LookupItem[]
  infectionTypes: LookupItem[]
  shiftTypes: LookupItem[]
  medicationRoutes: LookupItem[]
  inventoryItems: LookupItem[]
  machines: LookupItem[]
}

export type SessionListItem = {
  dialysisSessionId: number
  sessionNo: string
  patientId: number
  treatmentGroupId?: number
  machineId?: number
  patientName: string
  medicalRecordNo: string
  sessionDate: string
  plannedStartTime?: string
  infectionNameAr: string
  doctorName?: string
  statusNameAr: string
  scheduledDays?: string
}

export type PrescriptionForm = {
  dialysisTimeMinutes: number | ''
  dialyzerType: string
  needleSize: string
  bfrMlMin: number | ''
  obwKg: number | ''
  ufGoalL: number | ''
  ufRateMlHour: number | ''
  dryWeightKg: number | ''
  totalHeparinDose: number | ''
  extracorporealDose: number | ''
  infusionDose: number | ''
  totalHeparinVolumeMl: number | ''
  erythropoietinName: string
  erythropoietinWeeklyDose: number | ''
  erythropoietinTotalDoseIuKg: number | ''
  notes: string
}

export type SessionMedicationForm = {
  medicationName: string
  doseText: string
  routeId: number | ''
  givenAt: string
  notes: string
  inventoryItemId: number | ''
  quantity: number | ''
}

export type SessionReadingForm = {
  readingHourNo: number | ''
  readingTime: string
  bodyWeightKg: number | ''
  systolicBp: number | ''
  diastolicBp: number | ''
  bfrMlMin: number | ''
  vp: number | ''
  ufRateMlHour: number | ''
  temperatureC: number | ''
  pulse: number | ''
  spo2: number | ''
  comments: string
}

export type SessionFormState = {
  patientId: number | ''
  treatmentGroupId: number | ''
  machineId: number | ''
  sessionDate: string
  plannedStartTime: string
  shiftTypeId: number | ''
  responsibleDoctorId: number | ''
  responsibleNurseId: number | ''
  infectionTypeId: number
  weeklySessionCount: number | ''
  scheduledDays: string[]
  treatmentPlanText: string
  sessionNotes: string
  prescription: PrescriptionForm
  medications: SessionMedicationForm[]
  readings: SessionReadingForm[]
}

export type SessionDetailsResponse = {
  dialysisSessionId: number
  sessionNo: string
  patientId: number
  treatmentGroupId?: number
  machineId?: number
  patientName: string
  sessionDate: string
  plannedStartTime?: string
  shiftTypeId?: number
  responsibleDoctorId?: number
  responsibleNurseId?: number
  infectionTypeId: number
  weeklySessionCount?: number
  scheduledDays?: string
  treatmentPlanText?: string
  sessionNotes?: string
  prescription?: Partial<Record<keyof PrescriptionForm, string | number | null>>
  medications?: Array<Partial<Record<keyof SessionMedicationForm, string | number | null>>>
  readings?: Array<Partial<Record<keyof SessionReadingForm, string | number | null>>>
}

export type SessionOperationsResponse = {
  summary: ApiRow
  readings: ApiRow[]
  complications: ApiRow[]
  labOrders: ApiRow[]
  issues: ApiRow[]
  doctorActions: ApiRow[]
  events: ApiRow[]
}

type LabTestItem = {
  labTestId: number
  testCode: string
  testNameAr: string
  categoryNameAr: string
  isNumeric: boolean
  isComposite: boolean
  normalLow?: number
  normalHigh?: number
  criticalLow?: number
  criticalHigh?: number
}

export type LabLookups = {
  tests: LabTestItem[]
  sampleTypes: LookupItem[]
  activeSessions: LookupItem[]
}

export type LabOrderListItem = {
  labOrderId: number
  labOrderNo: string
  patientName: string
  medicalRecordNo?: string
  sessionNo?: string
  orderedAt: string
  orderStatus: string
  priorityCode: string
  testCount: number
  resultedCount: number
}

export type LabOrderTestDetails = {
  labOrderTestId: number
  labTestId: number
  testCode: string
  testNameAr: string
  isNumeric: boolean
  normalLow?: number
  normalHigh?: number
  criticalLow?: number
  criticalHigh?: number
  numericValue?: number
  textValue?: string
  isCritical: boolean
  isAbnormal: boolean
  resultStatus: string
  interpretationText?: string
  recommendationText?: string
  unitCode?: string
}

export type LabOrderDetails = {
  labOrderId: number
  labOrderNo: string
  patientId?: number
  patientName: string
  medicalRecordNo?: string
  dialysisSessionId?: number
  sessionNo?: string
  orderedAt: string
  orderStatus: string
  priorityCode: string
  clinicalNotes?: string
  tests: LabOrderTestDetails[]
}

export type UrineComponent = {
  labTestComponentId: number
  componentCode: string
  componentNameAr: string
  dataType: string
  optionsText?: string
  normalLow?: number
  normalHigh?: number
  criticalLow?: number
  criticalHigh?: number
  sortOrder: number
  isRequired: boolean
  numericValue?: number
  textValue?: string
  isCritical: boolean
  isAbnormal: boolean
  notes?: string
}

export type UrineEsResult = {
  header: {
    labOrderId: number
    labOrderTestId: number
    labResultId?: number
    patientId: number
    patientName: string
    fileNo?: string
    age?: number
    gender?: string
    doctorName?: string
    orderedAt: string
    resultDate?: string
    sessionDate?: string
    dialysisShift?: string
    infectionStatus?: string
    qrCode?: string
    orderStatus: string
    resultStatus: string
  }
  components: UrineComponent[]
  previousResults: Array<{ resultDate: string; summary?: string; isCritical: boolean; isAbnormal: boolean }>
}

export type AntibioticSensitivityRow = { name: string; result: string; mic?: string; notes?: string }

export type OrganismRow = { organism: string; colonyCount?: string; gramStain?: string; notes?: string }

export type LabOfficialReport = {
  header: {
    labOrderId: number
    labOrderNo: string
    patientName: string
    medicalRecordNo?: string
    age?: number
    gender?: string
    doctorName?: string
    sessionNo?: string
    orderedAt: string
    sessionDate?: string
    dialysisShift?: string
    infectionStatus?: string
    clinicalNotes?: string
  }
  tests: Array<{
    labOrderTestId: number
    testCode: string
    testNameAr: string
    isComposite: boolean
    resultStatus: string
    resultDate?: string
    numericValue?: number
    textValue?: string
    isCritical: boolean
    isAbnormal: boolean
    interpretationText?: string
    recommendationText?: string
    enteredByName?: string
    enteredAt?: string
    verifiedByName?: string
    verifiedAt?: string
    components: Array<{
      componentCode: string
      componentNameAr: string
      valueText?: string
      numericValue?: number
      normalRange?: string
      criticalRange?: string
      isCritical: boolean
      isAbnormal: boolean
      notes?: string
    }>
  }>
}

export type DoctorWorkspace = {
  summary: {
    assignedPatients: number
    todaySessions: number
    pendingLabOrders: number
    criticalLabResults: number
    absentPatients: number
  }
  patients: Array<{
    patientId: number
    medicalRecordNo: string
    fullNameAr: string
    mobileNo?: string
    patientStatusNameAr: string
    doctorName?: string
    assignedFrom?: string
  }>
  todaySessions: Array<{
    dialysisSessionId: number
    sessionNo: string
    patientId: number
    patientName: string
    medicalRecordNo: string
    sessionDate: string
    plannedStartTime?: string
    statusNameAr: string
    infectionNameAr?: string
  }>
  pendingLabOrders: Array<{
    labOrderId: number
    labOrderNo: string
    patientId: number
    patientName: string
    medicalRecordNo: string
    sessionNo?: string
    orderedAt: string
    orderStatus: string
    priorityCode: string
    testCount: number
  }>
  criticalLabResults: Array<{
    labResultId: number
    patientId: number
    patientName: string
    medicalRecordNo: string
    testNameAr: string
    numericValue?: number
    textValue?: string
    resultDate: string
    resultStatus: string
  }>
}

export type DoctorClinicalDashboard = {
  patient: {
    patientId: number
    medicalRecordNo: string
    fullNameAr: string
    photoPath?: string
    age?: number
    gender?: string
    mobileNo?: string
    patientStatus?: string
    infectionStatus?: string
    scheduledDays?: string
    preferredShift?: string
    doctorName?: string
    firstDialysisDate?: string
    treatmentDays: number
    lastSessionDate?: string
    qrCode?: string
    machineName?: string
    roomName?: string
  }
  currentSession?: {
    dialysisSessionId: number
    sessionNo: string
    sessionDate: string
    statusName?: string
    isOpen: boolean
    isAwaitingApproval?: boolean
    isLocked: boolean
    plannedStartTime?: string
    actualStartTime?: string
    actualEndTime?: string
    dialysisTimeMinutes: number
    elapsedMinutes: number
    remainingMinutes: number
    progressPercent: number
    preWeightKg?: number
    postWeightKg?: number
    ufGoalL?: number
    ufRemovedL?: number
    bfrMlMin?: number
    ufRateMlHour?: number
    latestSystolicBp?: number
    latestDiastolicBp?: number
    pulse?: number
    spo2?: number
    temperatureC?: number
    vp?: number
    readings: Array<{
      readingTime?: string
      readingHourNo?: number
      bodyWeightKg?: number
      systolicBp?: number
      diastolicBp?: number
      bfrMlMin?: number
      vp?: number
      ufRateMlHour?: number
      temperatureC?: number
      pulse?: number
      spo2?: number
      comments?: string
    }>
    medications: Array<{ medicationName: string; doseText?: string; routeName?: string; givenAt?: string; notes?: string }>
  }
  prescription?: {
    dialysisTimeMinutes?: number
    dialyzerType?: string
    needleSize?: string
    bfrMlMin?: number
    ufGoalL?: number
    ufRateMlHour?: number
    dryWeightKg?: number
    totalHeparinDose?: number
    extracorporealDose?: number
    infusionDose?: number
    totalHeparinVolumeMl?: number
    erythropoietinName?: string
    erythropoietinWeeklyDose?: number
    isApproved: boolean
    notes?: string
  }
  latestLabs: Array<{
    testCode: string
    testNameAr: string
    resultDate?: string
    numericValue?: number
    textValue?: string
    isCritical: boolean
    isAbnormal: boolean
    resultStatus?: string
    interpretationText?: string
    category: string
  }>
  monthlyEvaluation?: {
    evaluationDate: string
    generalExam?: string
    cardiovascularExam?: string
    avfExam?: string
    respiratoryExam?: string
    cnsExam?: string
    psychologicalStatus?: string
    musculoskeletalExam?: string
    doctorNotes?: string
    clinicalRiskScore?: number
  }
  timeline: Array<{ eventAt: string; eventType: string; title: string; details?: string; severity: string }>
  alerts: Array<{ alertType: string; title: string; details: string; severity: string }>
  analytics: {
    sessionsLast30Days: number
    missedSessions: number
    criticalLabs: number
    averageUf?: number
    averageSystolicBp?: number
    averageDiastolicBp?: number
    adherencePercent: number
  }
}

export type PatientTimeline = {
  patient: PatientDetails
  items: Array<{
    eventAt: string
    eventType: string
    title: string
    details?: string
    referenceNo?: string
    severity: 'normal' | 'warning' | 'critical'
  }>
}

export type ApiRow = Record<string, string | number | boolean | null>

export type DoctorLookups = {
  radiologyExamTypes: LookupItem[]
  inventoryItems: LookupItem[]
}

export type OperationsLookups = {
  categories: LookupItem[]
  units: LookupItem[]
  locations: LookupItem[]
  mainStoreLocations?: LookupItem[]
  pharmacyLocations?: LookupItem[]
  storeLocations?: LookupItem[]
  suppliers: LookupItem[]
  medications: LookupItem[]
  patients: LookupItem[]
}

export type OverdueSessionRow = {
  dialysisSessionID: number
  sessionNo: string
  sessionDate: string
  patientName: string
  medicalRecordNo: string
  doctorName?: string | null
  shiftNameAr?: string | null
  groupNameAr?: string | null
  machineCode?: string | null
  daysOverdue: number
  readingCount: number
  medicationCount: number
  labOrderCount: number
  issueCount: number
  complicationCount: number
  isEmpty: boolean
  statusCode?: string
}

export type OverdueSessionsData = {
  rows: OverdueSessionRow[]
  summary: { total: number; empty: number; withData: number }
  canBulkCancel: boolean
}

export type DoctorInboxData = {
  openSessions: ApiRow[]
  criticalAlerts: ApiRow[]
  newResults: ApiRow[]
  canApprove: boolean
  total: number
}

export type PatientContext = {
  patientId: number
  fullNameAr: string
  medicalRecordNo: string
  statusNameAr?: string
  age?: number | null
  infectionNameAr?: string | null
  infectionTypeId?: number | null
  treatmentGroupNameAr?: string | null
  doctorName?: string | null
  drugAllergiesText?: string | null
  bloodGroupName?: string | null
}

export type StoreItemForm = {
  itemCode: string
  itemNameAr: string
  itemNameEn: string
  itemTypeCode: string
  itemCategoryId: number | ''
  unitId: number | ''
  barcode: string
  manufacturerName: string
  originCountry: string
  imagePath: string
  minStockQty: number | ''
  maxStockQty: number | ''
  reorderPointQty: number | ''
  notesText: string
  isBatchTracked: boolean
  isExpiryTracked: boolean
}

export type MachineForm = {
  machineCode: string
  machineNo: string
  machineName: string
  internalCode: string
  manufacturer: string
  modelName: string
  serialNo: string
  supplyDate: string
  lastMaintenanceAt: string
  nextMaintenanceAt: string
  locationText: string
  roomName: string
  shiftTypeId: number | ''
  deviceStatusId: number
  isActive: boolean
  disabledReason: string
  maintenanceNotes: string
}

export type EnterpriseTab = 'overview' | 'patients' | 'scheduling' | 'lab' | 'infection' | 'costing' | 'reports' | 'audit' | 'system'
