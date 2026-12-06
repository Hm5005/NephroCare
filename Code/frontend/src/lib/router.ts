import type { Page } from '../types'

// Hash-based routes so every screen has a link that survives refresh, can be shared,
// and works with the browser back button — with no server configuration on client machines.
//
//   #/sessions              list            #/sessions/137          session file 137
//   #/sessions/new          new session     #/patients/5            patient file 5
//   #/patients/5/timeline   timeline        #/lab/12                lab order 12
//   #/lab/new?session=137   new lab order for session 137
//   #/<page>                any other screen (dashboard, nursing, stores, ...)

export type Route = {
  page: Page
  id: number | null
  sessionId: number | null
  /** Tab of the additions screen (#/additions/staff/5). */
  tab?: string | null
}

const SIMPLE_PAGES: Page[] = ['dashboard', 'enterprise', 'doctor', 'nursing', 'sessions', 'schedule', 'lab', 'labCatalog', 'patients', 'patientRegistry', 'stores', 'pharmacy', 'medbags', 'machines', 'staff', 'users', 'operations']

export function routeToHash(route: Route): string {
  switch (route.page) {
    case 'sessionForm':
      return `#/sessions/${route.id ?? 'new'}`
    case 'patientForm':
      return `#/patients/${route.id ?? 'new'}`
    case 'patientFile':
      return `#/patients/${route.id ?? ''}/file`
    case 'patientTimeline':
      return `#/patients/${route.id ?? ''}/timeline`
    case 'labForm':
      return route.id ? `#/lab/${route.id}` : `#/lab/new${route.sessionId ? `?session=${route.sessionId}` : ''}`
    case 'additions':
      return `#/additions${route.tab ? `/${route.tab}` : ''}${route.tab && route.id ? `/${route.id}` : ''}`
    default:
      return `#/${route.page}`
  }
}

export function parseHash(hash: string): Route | null {
  const raw = hash.replace(/^#\/?/, '')
  if (!raw) return null
  const [pathPart, query = ''] = raw.split('?')
  const parts = pathPart.split('/').filter(Boolean)
  const params = new URLSearchParams(query)
  const num = (value?: string | null) => (value && /^\d+$/.test(value) ? Number(value) : null)
  const [head, second, third] = parts

  if (head === 'sessions' && second) return { page: 'sessionForm', id: num(second), sessionId: null }
  if (head === 'patients' && second && third === 'file') return num(second) ? { page: 'patientFile', id: num(second), sessionId: null } : null
  if (head === 'patients' && second && third === 'timeline') return num(second) ? { page: 'patientTimeline', id: num(second), sessionId: null } : null
  if (head === 'patients' && second) return { page: 'patientForm', id: num(second), sessionId: null }
  if (head === 'additions') return { page: 'additions', id: num(third), sessionId: null, tab: second ?? null }
  if (head === 'lab' && second) return { page: 'labForm', id: num(second), sessionId: num(params.get('session')) }
  // Older links used '#dashboard', '#sessionForm', ... — accept the simple page names.
  if ((SIMPLE_PAGES as string[]).includes(head)) return { page: head as Page, id: null, sessionId: null }
  return null
}
