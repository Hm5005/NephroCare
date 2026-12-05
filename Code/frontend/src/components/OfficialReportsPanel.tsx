import { useEffect, useState } from 'react'
import { api } from '../lib/api'
import { downloadAuthorizedFile, openAuthorizedDocument, todayInput } from '../lib/shared'
import type { AuthState, PatientListItem, PatientLookups } from '../types'

// The server decides which reports a user may open and what each one needs (period, doctor, patient).
type AvailableReport = { code: string; nameAr: string; usesPeriod: boolean; usesDoctor: boolean; needsPatient: boolean }

function firstOfMonth() {
  const today = todayInput()
  return `${today.slice(0, 8)}01`
}

export function OfficialReportsPanel({ auth }: { auth: AuthState }) {
  const [reports, setReports] = useState<AvailableReport[]>([])
  const [code, setCode] = useState('')
  const [from, setFrom] = useState(firstOfMonth())
  const [to, setTo] = useState(todayInput())
  const [doctorId, setDoctorId] = useState('')
  const [doctors, setDoctors] = useState<PatientLookups['doctors']>([])
  const [patientSearch, setPatientSearch] = useState('')
  const [patientHits, setPatientHits] = useState<PatientListItem[]>([])
  const [patient, setPatient] = useState<PatientListItem | null>(null)
  const [busy, setBusy] = useState(false)
  const [error, setError] = useState('')

  useEffect(() => {
    api<AvailableReport[]>('/api/enterprise/reports/available', {}, auth.token)
      .then((list) => {
        setReports(list)
        setCode((current) => current || list[0]?.code || '')
      })
      .catch((err) => setError(err.message))
  }, [auth.token])

  const report = reports.find((item) => item.code === code)

  // Doctor list, loaded the first time a doctor-based report is chosen.
  useEffect(() => {
    if (!report?.usesDoctor || doctors?.length) return
    api<PatientLookups>('/api/patients/lookups', {}, auth.token).then((data) => setDoctors(data.doctors ?? [])).catch(() => setDoctors([]))
  }, [report?.usesDoctor, doctors?.length, auth.token])

  // Patient search for patient reports (name, file no, national no...).
  useEffect(() => {
    const term = patientSearch.trim()
    if (!report?.needsPatient || term.length < 2 || patient) return
    const timer = window.setTimeout(() => {
      api<{ items: PatientListItem[] }>(`/api/patients?search=${encodeURIComponent(term)}&pageSize=8`, {}, auth.token)
        .then((data) => setPatientHits(data.items))
        .catch(() => setPatientHits([]))
    }, 300)
    return () => window.clearTimeout(timer)
  }, [patientSearch, report?.needsPatient, patient, auth.token])

  if (!reports.length && !error) return null

  const open = async (kind: 'print' | 'excel') => {
    if (!report) return
    if (report.usesPeriod && from > to) {
      setError('تاريخ البداية بعد تاريخ النهاية')
      return
    }
    if (report.needsPatient && !patient) {
      setError('اختر المريض أولًا')
      return
    }
    const params = new URLSearchParams()
    if (report.usesPeriod) {
      params.set('from', from)
      params.set('to', to)
    }
    if (report.usesDoctor && doctorId) params.set('doctorId', doctorId)
    if (report.needsPatient && patient) params.set('patientId', String(patient.patientId))
    setBusy(true)
    setError('')
    try {
      if (kind === 'print') await openAuthorizedDocument(auth, `/api/enterprise/reports/official/${code}?${params}`)
      else {
        params.set('format', 'XLSX')
        await downloadAuthorizedFile(auth, `/api/enterprise/reports/export/${code}?${params}`, `${code}-${todayInput()}.xlsx`)
      }
    } catch (err) {
      setError(err instanceof Error ? err.message : 'تعذر فتح التقرير')
    } finally {
      setBusy(false)
    }
  }

  return (
    <div className="rounded-2xl border border-sky-100 bg-sky-50 p-4">
      <h4 className="mb-3 font-black">التقارير الرسمية — طباعة أو تصدير إلى Excel</h4>
      <div className="flex flex-wrap items-end gap-2">
        <label className="field min-w-64 flex-1">التقرير
          <select className="input" value={code} onChange={(event) => { setCode(event.target.value); setError('') }}>
            {reports.map((item) => <option key={item.code} value={item.code}>{item.nameAr}</option>)}
          </select>
        </label>
        {report?.needsPatient && (
          <label className="field relative min-w-64">المريض
            <input
              className="input"
              value={patientSearch}
              onChange={(event) => { setPatientSearch(event.target.value); setPatient(null); if (event.target.value.trim().length < 2) setPatientHits([]) }}
              placeholder="اكتب الاسم أو رقم الملف"
            />
            {patientHits.length > 0 && !patient && (
              <div className="absolute left-0 right-0 top-full z-20 mt-1 overflow-hidden rounded-2xl border border-slate-200 bg-white shadow-xl">
                {patientHits.map((hit) => (
                  <button key={hit.patientId} type="button" className="block w-full border-b border-slate-100 px-3 py-2 text-right text-sm last:border-0 hover:bg-sky-50"
                    onClick={() => { setPatient(hit); setPatientSearch(hit.fullNameAr); setPatientHits([]) }}>
                    <b>{hit.fullNameAr}</b> <small className="text-slate-500">{hit.medicalRecordNo}</small>
                  </button>
                ))}
              </div>
            )}
          </label>
        )}
        {report?.usesDoctor && (
          <label className="field min-w-56">الطبيب
            <select className="input" value={doctorId} onChange={(event) => setDoctorId(event.target.value)}>
              <option value="">كل الأطباء</option>
              {doctors?.map((doctor) => <option key={doctor.id} value={String(doctor.id)}>{doctor.name}</option>)}
            </select>
          </label>
        )}
        {report?.usesPeriod && (
          <>
            <label className="field">من تاريخ
              <input className="input" type="date" value={from} max={to} onChange={(event) => setFrom(event.target.value)} />
            </label>
            <label className="field">إلى تاريخ
              <input className="input" type="date" value={to} min={from} onChange={(event) => setTo(event.target.value)} />
            </label>
          </>
        )}
        <button type="button" className="btn-primary" disabled={busy || !code} onClick={() => open('print')}>طباعة</button>
        <button type="button" className="btn-secondary" disabled={busy || !code} onClick={() => open('excel')}>Excel</button>
      </div>
      {report && !report.usesPeriod && <p className="mt-2 text-xs font-bold text-slate-500">هذا التقرير يعرض الوضع الحالي ولا يحتاج فترة.</p>}
      {error && <div className="mt-3 rounded-2xl bg-red-50 p-3 text-sm font-bold text-red-700">{error}</div>}
    </div>
  )
}
