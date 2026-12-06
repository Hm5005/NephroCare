import { tokenKey } from './api'
import type { AuthState, DashboardDrilldown, Page } from '../types'

// ---------------------------------------------------------------------------
// Role-based navigation: each screen lists the permissions that open it (any one is enough).
// The sidebar only shows screens the user can open, and each user starts on the screen of their role.
// The API still enforces every permission; this only keeps people out of screens they cannot use.
// ---------------------------------------------------------------------------
const PAGE_ACCESS: Record<Page, string[]> = {
  dashboard: ['REPORT.EXECUTIVE'],
  enterprise: ['REPORT.EXECUTIVE'],
  doctor: ['DOCTOR.WORKSPACE'],
  nursing: ['SESSION.MONITOR', 'SESSION.NURSING'],
  sessions: ['SESSION.VIEW'],
  sessionForm: ['SESSION.VIEW'],
  schedule: ['SESSION.VIEW', 'SESSION.TODAY', 'SCHEDULING.MANAGE', 'REPORT.EXECUTIVE'],
  lab: ['LAB.VIEW'],
  labCatalog: ['LAB.VIEW', 'LAB.MANAGE'],
  labForm: ['LAB.VIEW'],
  patients: ['PATIENT.VIEW'],
  patientRegistry: ['PATIENT.VIEW', 'PATIENT.ARCHIVE', 'ARCHIVE.OPEN'],
  patientForm: ['PATIENT.VIEW'],
  patientTimeline: ['PATIENT.VIEW'],
  patientFile: ['PATIENT.VIEW'],
  stores: ['INVENTORY.VIEW'],
  pharmacy: ['PHARMACY.VIEW', 'PHARMACY.REQUEST', 'PHARMACY.DISPENSE'],
  additions: ['STAFF.MANAGE', 'SECURITY.MANAGE', 'MACHINE.MANAGE', 'INVENTORY.MANAGE', 'DEVICE.MANAGE'],
  medbags: ['PHARMACY.VIEW', 'PHARMACY.MANAGE', 'PHARMACY.MONTHLY_PRESCRIPTION'],
  machines: ['MACHINE.VIEW', 'DEVICE.VIEW', 'MACHINE.MAINTENANCE'],
  staff: ['STAFF.VIEW'],
  users: ['SECURITY.VIEW'],
  operations: ['EMR.VIEW', 'REPORT.VIEW', 'PATIENT.ARCHIVE', 'ARCHIVE.OPEN', 'INFECTION.VIEW', 'INFECTION.MANAGE'],
}

export function canAccessPage(auth: AuthState, page: Page) {
  return PAGE_ACCESS[page].some((code) => auth.permissions.includes(code))
}

// First match wins, so managers land on the dashboard even though they can also open the doctor workspace.
const START_PAGES: Array<{ permission: string; page: Page; drilldown?: DashboardDrilldown }> = [
  { permission: 'REPORT.EXECUTIVE', page: 'dashboard' },
  { permission: 'DOCTOR.WORKSPACE', page: 'doctor' },
  { permission: 'SESSION.MONITOR', page: 'nursing' },
  { permission: 'LAB.MANAGE', page: 'lab' },
  { permission: 'PHARMACY.MANAGE', page: 'medbags' },
  { permission: 'PHARMACY.VIEW', page: 'pharmacy' },
  { permission: 'PHARMACY.DISPENSE', page: 'pharmacy' },
  { permission: 'INVENTORY.VIEW', page: 'stores' },
  { permission: 'INFECTION.MANAGE', page: 'operations' },
  { permission: 'SESSION.ATTENDANCE', page: 'sessions' },
  { permission: 'SECURITY.MANAGE', page: 'users' },
  { permission: 'MACHINE.MANAGE', page: 'machines' },
]

export function startPageFor(auth: AuthState): { page: Page; drilldown: DashboardDrilldown } {
  const match = START_PAGES.find((item) => auth.permissions.includes(item.permission) && canAccessPage(auth, item.page))
  if (match) return { page: match.page, drilldown: match.drilldown ?? {} }
  const first = (Object.keys(PAGE_ACCESS) as Page[]).find((page) => canAccessPage(auth, page))
  return { page: first ?? 'dashboard', drilldown: {} }
}

export function loadSavedAuth(): AuthState | null {
  const saved = localStorage.getItem(tokenKey)
  return saved ? JSON.parse(saved) : null
}
