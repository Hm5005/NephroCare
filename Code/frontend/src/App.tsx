import { Suspense, lazy, useEffect, useState } from 'react'
import { AppShell } from './layout/AppShell'
import { canAccessPage, loadSavedAuth, startPageFor } from './lib/access'
import { sessionExpiredEvent, tokenKey } from './lib/api'
import { navigateEvent } from './lib/navigation'
import { parseHash, routeToHash } from './lib/router'
import type { Route } from './lib/router'
import { LoginPage } from './pages/LoginPage'
import type { AuthState, AuthUser, DashboardDrilldown, Page } from './types'
import { DialogHost } from './components/DialogHost'

// Each screen is its own chunk: users download only the screens they open.
const Dashboard = lazy(() => import('./pages/DashboardPage').then((m) => ({ default: m.Dashboard })))
const DoctorClinicalWorkspacePage = lazy(() => import('./pages/DoctorPage').then((m) => ({ default: m.DoctorClinicalWorkspacePage })))
const EnterpriseOperationsPage = lazy(() => import('./pages/EnterprisePage').then((m) => ({ default: m.EnterpriseOperationsPage })))
const LabOrdersPage = lazy(() => import('./pages/LabPages').then((m) => ({ default: m.LabOrdersPage })))
const LabOrderFormPage = lazy(() => import('./pages/LabPages').then((m) => ({ default: m.LabOrderFormPage })))
const SchedulePage = lazy(() => import('./pages/SchedulePage').then((m) => ({ default: m.SchedulePage })))
const MachinesPage = lazy(() => import('./pages/MachinesPage').then((m) => ({ default: m.MachinesPage })))
const NursingDailyWorkspacePage = lazy(() => import('./pages/NursingPage').then((m) => ({ default: m.NursingDailyWorkspacePage })))
const OperationsPage = lazy(() => import('./pages/OperationsPage').then((m) => ({ default: m.OperationsPage })))
const PatientsPage = lazy(() => import('./pages/PatientsPages').then((m) => ({ default: m.PatientsPage })))
const PatientFormPage = lazy(() => import('./pages/PatientsPages').then((m) => ({ default: m.PatientFormPage })))
const PatientFilePage = lazy(() => import('./pages/PatientFilePage').then((m) => ({ default: m.PatientFilePage })))
const PatientTimelinePage = lazy(() => import('./pages/PatientsPages').then((m) => ({ default: m.PatientTimelinePage })))
const SessionsPage = lazy(() => import('./pages/SessionsPages').then((m) => ({ default: m.SessionsPage })))
const SessionFormPage = lazy(() => import('./pages/SessionsPages').then((m) => ({ default: m.SessionFormPage })))
const StaffUsersPage = lazy(() => import('./pages/StaffUsersPage').then((m) => ({ default: m.StaffUsersPage })))
const StoresManagementPage = lazy(() => import('./pages/StoresPage').then((m) => ({ default: m.StoresManagementPage })))
const PatientRegistryPage = lazy(() => import('./pages/PatientRegistryPage').then((m) => ({ default: m.PatientRegistryPage })))
const LabCatalogPage = lazy(() => import('./pages/LabCatalogPage').then((m) => ({ default: m.LabCatalogPage })))
const PharmacyPage = lazy(() => import('./pages/PharmacyPage').then((m) => ({ default: m.PharmacyPage })))
const AdditionsPage = lazy(() => import('./pages/AdditionsPage').then((m) => ({ default: m.AdditionsPage })))
const MedicationBagsPage = lazy(() => import('./pages/MedicationBagsPage').then((m) => ({ default: m.MedicationBagsPage })))

const routeOf = (page: Page, id: number | null = null, sessionId: number | null = null): Route => ({ page, id, sessionId })

// Where to land: the link in the address bar if the user may open it, otherwise their role's start screen.
function initialRoute(auth: AuthState | null): { route: Route; drilldown: DashboardDrilldown } {
  if (!auth) return { route: routeOf('dashboard'), drilldown: {} }
  const fromLink = parseHash(window.location.hash)
  if (fromLink && canAccessPage(auth, fromLink.page)) return { route: fromLink, drilldown: {} }
  const start = startPageFor(auth)
  return { route: routeOf(start.page), drilldown: start.drilldown }
}

function App() {
  const [auth, setAuth] = useState<AuthState | null>(loadSavedAuth)
  const [initial] = useState(() => initialRoute(loadSavedAuth()))
  const [route, setRoute] = useState<Route>(initial.route)
  const [drilldown, setDrilldown] = useState<DashboardDrilldown>(initial.drilldown)
  // How many screens deep the user is inside the app (drives the in-app "back" button).
  const [depth, setDepth] = useState(0)

  // Keep the address bar in step with the first screen, without adding a history entry.
  useEffect(() => {
    window.history.replaceState({ route: initial.route, depth: 0 }, '', routeToHash(initial.route))
  }, [initial])

  // Browser back/forward and edited links.
  useEffect(() => {
    const onPop = (event: PopStateEvent) => {
      const next = (event.state?.route as Route | undefined) ?? parseHash(window.location.hash)
      if (!next) return
      setRoute(next)
      setDepth(Number(event.state?.depth ?? 0))
    }
    window.addEventListener('popstate', onPop)
    return () => window.removeEventListener('popstate', onPop)
  }, [])

  const navigate = (next: Route) => {
    if (routeToHash(next) === routeToHash(route)) return
    const nextDepth = depth + 1
    window.history.pushState({ route: next, depth: nextDepth }, '', routeToHash(next))
    setRoute(next)
    setDepth(nextDepth)
  }
  const setPage = (page: Page) => navigate(routeOf(page))

  // Screens open other screens (e.g. "edit" opens the additions tab) through this event.
  useEffect(() => {
    const onNavigate = (event: Event) => {
      const next = (event as CustomEvent<Route>).detail
      if (!next?.page) return
      const nextDepth = depth + 1
      window.history.pushState({ route: next, depth: nextDepth }, '', routeToHash(next))
      setRoute(next)
      setDepth(nextDepth)
    }
    window.addEventListener(navigateEvent, onNavigate)
    return () => window.removeEventListener(navigateEvent, onNavigate)
  }, [depth])
  const goBack = () => {
    if (depth > 0) {
      window.history.back()
      return
    }
    if (auth) navigate(routeOf(startPageFor(auth).page))
  }

  const logout = () => {
    localStorage.removeItem(tokenKey)
    setAuth(null)
  }

  // Expired or rejected token: back to the login screen.
  useEffect(() => {
    const onExpired = () => {
      localStorage.removeItem(tokenKey)
      setAuth(null)
    }
    window.addEventListener(sessionExpiredEvent, onExpired)
    return () => window.removeEventListener(sessionExpiredEvent, onExpired)
  }, [])

  // After login every user starts on the screen of their role, with a clean history.
  const handleLogin = (nextAuth: AuthState) => {
    const start = startPageFor(nextAuth)
    const first = routeOf(start.page)
    window.history.replaceState({ route: first, depth: 0 }, '', routeToHash(first))
    setRoute(first)
    setDepth(0)
    setDrilldown(start.drilldown)
    setAuth(nextAuth)
  }

  if (!auth) return <LoginPage onLogin={handleLogin} />

  // Any route the user cannot open (old history entry, stale link) falls back to their start page.
  const currentPage: Page = canAccessPage(auth, route.page) ? route.page : startPageFor(auth).page

  const updateAuthUser = (updatedUser: Partial<AuthUser>) => {
    const nextAuth: AuthState = { ...auth, user: { ...auth.user, ...updatedUser } }
    setAuth(nextAuth)
    localStorage.setItem(tokenKey, JSON.stringify(nextAuth))
  }

  const drill = (target: Page, nextDrilldown: DashboardDrilldown = {}) => {
    setDrilldown(nextDrilldown)
    setPage(target)
  }
  const openSession = (id: number | null) => navigate(routeOf('sessionForm', id))
  const openPatient = (id: number | null) => navigate(routeOf('patientForm', id))
  const openTimeline = (id: number) => navigate(routeOf('patientTimeline', id))
  const openFile = (id: number) => navigate(routeOf('patientFile', id))
  const openLab = (id: number | null, sessionId: number | null = null) => navigate(routeOf('labForm', id, sessionId))

  return (
    <div className="min-h-screen bg-slate-100 text-slate-900">
      <DialogHost />
      <AppShell auth={auth} page={currentPage} setPage={setPage} logout={logout} onUpdateUser={updateAuthUser} canGoBack={depth > 0} goBack={goBack} onOpenPatient={(id) => openFile(id)}>
        <Suspense fallback={<p className="rounded-2xl bg-white p-6 text-center text-sm font-bold text-slate-500">جاري تحميل الشاشة...</p>}>
          {currentPage === 'dashboard' && <Dashboard auth={auth} onDrilldown={drill} onSessionEdit={openSession} />}
          {currentPage === 'enterprise' && <EnterpriseOperationsPage auth={auth} onNavigate={drill} />}
          {currentPage === 'doctor' && <DoctorClinicalWorkspacePage auth={auth} onPatientTimeline={openTimeline} onSessionEdit={openSession} onLabEdit={(id, sessionId) => openLab(id, sessionId ?? null)} />}
          {currentPage === 'nursing' && <NursingDailyWorkspacePage auth={auth} onSessionEdit={openSession} />}
          {currentPage === 'patients' && <PatientsPage auth={auth} initialFilters={drilldown.patients} onAdd={() => openPatient(null)} onEdit={openPatient} onTimeline={openTimeline} onOpenFile={openFile} />}
          {currentPage === 'patientFile' && <PatientFilePage key={route.id ?? 0} auth={auth} patientId={route.id} onBack={() => setPage('patients')} onEdit={openPatient} onTimeline={openTimeline} />}
          {currentPage === 'patientForm' && <PatientFormPage key={route.id ?? 'new'} auth={auth} patientId={route.id} onBack={() => setPage('patients')} />}
          {currentPage === 'patientTimeline' && <PatientTimelinePage key={route.id ?? 0} auth={auth} patientId={route.id} onBack={() => setPage('patients')} />}
          {currentPage === 'sessions' && <SessionsPage auth={auth} initialDate={drilldown.sessionsDate} onAdd={() => openSession(null)} onEdit={openSession} />}
          {currentPage === 'sessionForm' && <SessionFormPage key={route.id ?? 'new'} auth={auth} sessionId={route.id} onBack={() => setPage('sessions')} onLabRequest={(id) => openLab(null, id)} />}
          {currentPage === 'lab' && <LabOrdersPage auth={auth} criticalOnly={drilldown.labCriticalOnly} onAdd={() => openLab(null)} onEdit={(id) => openLab(id)} />}
          {currentPage === 'patientRegistry' && <PatientRegistryPage auth={auth} onOpenFile={openFile} />}
          {currentPage === 'labCatalog' && <LabCatalogPage auth={auth} />}
          {currentPage === 'schedule' && <SchedulePage auth={auth} />}
          {currentPage === 'labForm' && <LabOrderFormPage key={`${route.id ?? 'new'}-${route.sessionId ?? ''}`} auth={auth} labOrderId={route.id} initialSessionId={route.sessionId} onBack={() => setPage('lab')} />}
          {currentPage === 'staff' && <StaffUsersPage auth={auth} mode="staff" />}
          {currentPage === 'users' && <StaffUsersPage auth={auth} mode="users" />}
          {currentPage === 'operations' && <OperationsPage auth={auth} />}
          {currentPage === 'machines' && <MachinesPage auth={auth} />}
          {currentPage === 'stores' && <StoresManagementPage auth={auth} initialScreen={drilldown.storesScreen} />}
          {currentPage === 'pharmacy' && <PharmacyPage auth={auth} />}
          {currentPage === 'medbags' && <MedicationBagsPage auth={auth} />}
          {currentPage === 'additions' && <AdditionsPage key={`${route.tab ?? ''}-${route.id ?? 'new'}`} auth={auth} tab={route.tab ?? null} editId={route.id} onTab={(tab) => navigate({ page: 'additions', id: null, sessionId: null, tab })} />}
        </Suspense>
      </AppShell>
    </div>
  )
}

export default App
