import { PatientSchedule } from '../components/PatientSchedule'
import type { AuthState } from '../types'

export function SchedulePage({ auth }: { auth: AuthState }) {
  return <PatientSchedule auth={auth} />
}
