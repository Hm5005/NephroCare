import { useEffect, useState } from 'react'
import { Panel, SectionRows } from '../components/shared'
import { api } from '../lib/api'
import { openAuthorizedDocument } from '../lib/shared'
import type { ApiRow, AuthState, OperationsLookups, PatientTimeline } from '../types'
import { OfficialReportsPanel } from '../components/OfficialReportsPanel'

type OperationsTab = 'emr' | 'infection' | 'reports' | 'archive'

export function OperationsPage({ auth }: { auth: AuthState }) {
  const has = (...codes: string[]) => codes.some((code) => auth.permissions.includes(code))
  // Each tab shows only for the users whose permission its data needs (a store keeper never sees the EMR).
  const allowed: Record<OperationsTab, boolean> = {
    emr: has('EMR.VIEW'),
    infection: has('INFECTION.VIEW', 'INFECTION.MANAGE'),
    reports: has('REPORT.VIEW'),
    archive: has('PATIENT.ARCHIVE', 'ARCHIVE.OPEN'),
  }
  const [tab, setTab] = useState<OperationsTab>((['emr', 'infection', 'reports', 'archive'] as const).find((id) => allowed[id]) ?? 'reports')
  const [lookups, setLookups] = useState<OperationsLookups | null>(null)
  const [patientId, setPatientId] = useState<number | ''>('')
  const [clinical, setClinical] = useState<Record<string, ApiRow[]> | null>(null)
  const [emrTimeline, setEmrTimeline] = useState<PatientTimeline | null>(null)
  const [infection, setInfection] = useState<Record<string, ApiRow[]> | null>(null)
  const [reports, setReports] = useState<Record<string, ApiRow[]> | null>(null)
  const [docs, setDocs] = useState<ApiRow[]>([])
  const [message, setMessage] = useState('')
  const [error, setError] = useState('')
  const [diagnosisName, setDiagnosisName] = useState('')
  const [diagnosisType, setDiagnosisType] = useState('PRIMARY')
  const [visitNotes, setVisitNotes] = useState('')
  const [chiefComplaint, setChiefComplaint] = useState('')
  const [clinicalFindings, setClinicalFindings] = useState('')
  const [nextVisitDate, setNextVisitDate] = useState('')
  const [screeningPatientId, setScreeningPatientId] = useState<number | ''>('')
  const [docPatientId, setDocPatientId] = useState<number | ''>('')
  const [docTitle, setDocTitle] = useState('')
  const [docType, setDocType] = useState('مستندات المريض')
  const [docFile, setDocFile] = useState<File | null>(null)
  const [docIsConsent, setDocIsConsent] = useState(false)
  const [docIsSigned, setDocIsSigned] = useState(false)

  const loadAll = async () => {
    setError('')
    const lookupData = await api<OperationsLookups>('/api/inventory/lookups', {}, auth.token)
    setLookups(lookupData)
    // No automatic first patient: a doctor sees only their own patients, so the user picks one.
    const selectedPatient = patientId
    if (selectedPatient && allowed.emr) {
      setPatientId(selectedPatient)
      setClinical(await api<Record<string, ApiRow[]>>(`/api/clinical/patient/${selectedPatient}`, {}, auth.token))
      setEmrTimeline(await api<PatientTimeline>(`/api/patients/${selectedPatient}/timeline`, {}, auth.token))
    }
    if (allowed.infection) setInfection(await api<Record<string, ApiRow[]>>('/api/infection/dashboard', {}, auth.token))
    if (allowed.reports) {
      const executive = await api<Record<string, ApiRow[]>>('/api/reports/executive', {}, auth.token)
      const doctorsActive = await api<ApiRow[]>('/api/reports/doctors-active', {}, auth.token)
      setReports({ ...executive, doctorsActive })
    }
    if (allowed.archive) setDocs(await api<ApiRow[]>('/api/archive/documents', {}, auth.token))
  }

  useEffect(() => {
    loadAll().catch((err) => setError(err.message))
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [])

  useEffect(() => {
    if (!patientId || !allowed.emr) return
    api<Record<string, ApiRow[]>>(`/api/clinical/patient/${patientId}`, {}, auth.token).then(setClinical).catch((err) => setError(err.message))
    api<PatientTimeline>(`/api/patients/${patientId}/timeline`, {}, auth.token).then(setEmrTimeline).catch((err) => setError(err.message))
  }, [auth.token, patientId, allowed.emr])

  const notify = async (text: string, action: () => Promise<unknown>) => {
    setMessage('')
    setError('')
    try {
      await action()
      setMessage(text)
      await loadAll()
    } catch (err) {
      setError(err instanceof Error ? err.message : 'تعذر تنفيذ العملية')
    }
  }

  const uploadArchiveDocument = async () => {
    if (!docPatientId) throw new Error('يجب اختيار المريض')
    if (!docFile) throw new Error('اختيار الملف مطلوب')
    const body = new FormData()
    body.append('patientId', String(docPatientId))
    body.append('documentTitle', docTitle || docFile.name)
    body.append('documentType', docType)
    body.append('isLegalConsent', String(docIsConsent))
    body.append('signedByPatient', String(docIsSigned))
    body.append('file', docFile)
    await api('/api/archive/documents/upload', { method: 'POST', body }, auth.token)
    setDocTitle('')
    setDocFile(null)
    setDocIsConsent(false)
    setDocIsSigned(false)
  }

  const tabs = ([
    ['emr', 'EMR السريري'],
    ['infection', 'مكافحة العدوى'],
    ['reports', 'التقارير'],
    ['archive', 'الأرشفة'],
  ] as const).filter(([id]) => allowed[id])

  return (
    <div className="grid grid-cols-[minmax(0,1fr)] gap-6">
      <Panel>
        <div className="flex flex-col gap-4 lg:flex-row lg:items-center lg:justify-between">
          <div>
            <h2 className="text-xl font-black">التشغيل الطبي والإداري</h2>
            <p className="mt-1 text-sm text-slate-500">EMR، مكافحة العدوى، التقارير الطبية، والأرشفة في مسار التشغيل الطبي.</p>
          </div>
          <div className="flex flex-wrap gap-2">{tabs.map(([id, label]) => <button key={id} onClick={() => setTab(id)} className={tab === id ? 'btn-primary' : 'btn-secondary'}>{label}</button>)}</div>
        </div>
        {message && <div className="mt-4 rounded-2xl bg-emerald-50 p-3 text-sm font-bold text-emerald-700">{message}</div>}
        {error && <div className="mt-4 rounded-2xl bg-red-50 p-3 text-sm font-bold text-red-700">{error}</div>}
      </Panel>

      {tab === 'emr' && allowed.emr && <ClinicalEmrScreen auth={auth} lookups={lookups} patientId={patientId} setPatientId={setPatientId} clinical={clinical} timeline={emrTimeline} diagnosisName={diagnosisName} setDiagnosisName={setDiagnosisName} diagnosisType={diagnosisType} setDiagnosisType={setDiagnosisType} chiefComplaint={chiefComplaint} setChiefComplaint={setChiefComplaint} clinicalFindings={clinicalFindings} setClinicalFindings={setClinicalFindings} visitNotes={visitNotes} setVisitNotes={setVisitNotes} nextVisitDate={nextVisitDate} setNextVisitDate={setNextVisitDate} notify={notify} />}

      {tab === 'emr' && allowed.emr && <div className="grid gap-6 xl:grid-cols-[420px_minmax(0,1fr)]"><Panel><h3 className="mb-4 text-lg font-black">ملف المريض السريري</h3><label className="field">المريض<select className="input" value={patientId} onChange={(e) => setPatientId(Number(e.target.value) || '')}><option value="">اختر المريض</option>{lookups?.patients.map((p) => <option key={p.id} value={p.id}>{p.name}</option>)}</select></label><form className="mt-5 grid gap-3" onSubmit={(e) => { e.preventDefault(); notify('تم حفظ التشخيص', () => api('/api/clinical/diagnoses', { method: 'POST', body: JSON.stringify({ patientId, diagnosisName, diagnosisType: 'PRIMARY', diagnosedAt: new Date().toISOString().slice(0, 10) }) }, auth.token)) }}><input className="input" value={diagnosisName} onChange={(e) => setDiagnosisName(e.target.value)} placeholder="التشخيص الأساسي أو المصاحب" /><button className="btn-primary">حفظ التشخيص</button></form><form className="mt-5 grid gap-3" onSubmit={(e) => { e.preventDefault(); notify('تم حفظ الزيارة السريرية', () => api('/api/clinical/visits', { method: 'POST', body: JSON.stringify({ patientId, visitDateTime: new Date().toISOString(), visitType: 'FOLLOW_UP', doctorStaffId: auth.user.staffId, doctorNotes: visitNotes, recommendations: visitNotes }) }, auth.token)) }}><textarea className="input min-h-24" value={visitNotes} onChange={(e) => setVisitNotes(e.target.value)} placeholder="ملاحظات الطبيب والتوصيات العلاجية" /><button className="btn-primary">حفظ زيارة / تدخل طبي</button></form></Panel><Panel><SectionRows title="التشخيصات" rows={clinical?.diagnoses ?? []} /><SectionRows title="الزيارات والتدخلات" rows={clinical?.visits ?? []} /><SectionRows title="الأدوية الحالية" rows={clinical?.currentMedications ?? []} /></Panel></div>}




      {tab === 'infection' && allowed.infection && <div className="grid gap-6 xl:grid-cols-[420px_minmax(0,1fr)]"><Panel><h3 className="mb-4 text-lg font-black">فحص ومتابعة العدوى</h3><form className="grid gap-3" onSubmit={(e) => { e.preventDefault(); notify('تم حفظ فحص العدوى', () => api('/api/infection/screenings', { method: 'POST', body: JSON.stringify({ patientId: screeningPatientId, screeningDate: new Date().toISOString().slice(0, 10), hivResult: 'NEGATIVE', hcvResult: 'NEGATIVE', hbvResult: 'NEGATIVE' }) }, auth.token)) }}><select className="input" value={screeningPatientId} onChange={(e) => setScreeningPatientId(Number(e.target.value) || '')}><option value="">اختر المريض</option>{lookups?.patients.map((p) => <option key={p.id} value={p.id}>{p.name}</option>)}</select><button className="btn-primary">تسجيل فحص سلبي</button></form></Panel><Panel><SectionRows title="تصنيف العدوى آخر 30 يوم" rows={infection?.byType ?? []} /><SectionRows title="فحوصات العدوى" rows={infection?.screenings ?? []} /></Panel></div>}

      {tab === 'reports' && allowed.reports && <OfficialReportsPanel auth={auth} />}
      {tab === 'reports' && allowed.reports && <Panel><SectionRows title="متابعة الأطباء والحالات النشطة" rows={reports?.doctorsActive ?? []} /><SectionRows title="تقارير سكانية" rows={reports?.population ?? []} /><SectionRows title="الجلسات الشهرية" rows={reports?.sessionMonthly ?? []} /><SectionRows title="التحاليل الحرجة" rows={reports?.labCritical ?? []} /></Panel>}

      {tab === 'archive' && allowed.archive && (
        <div className="grid gap-6 xl:grid-cols-[420px_minmax(0,1fr)]">
          <Panel>
            <h3 className="mb-4 text-lg font-black">الأرشفة الإلكترونية</h3>
            <form className="grid gap-3" onSubmit={(e) => { e.preventDefault(); notify('تم رفع المستند وأرشفته داخل ملف المريض', uploadArchiveDocument) }}>
              <select className="input" value={docPatientId} onChange={(e) => setDocPatientId(Number(e.target.value) || '')}>
                <option value="">اختر المريض</option>
                {lookups?.patients.map((p) => <option key={p.id} value={p.id}>{p.name}</option>)}
              </select>
              <input className="input" value={docTitle} onChange={(e) => setDocTitle(e.target.value)} placeholder="عنوان المستند أو التقرير" />
              <select className="input" value={docType} onChange={(e) => setDocType(e.target.value)}>
                <option>مستندات المريض</option>
                <option>نتائج تحاليل</option>
                <option>وصفات</option>
                <option>تقارير</option>
                <option>موافقات</option>
                <option>تحويلات</option>
                <option>شهادات وفاة</option>
                <option>فواتير صرف</option>
                <option>شنطة الدواء</option>
              </select>
              <input key={docFile?.name ?? 'empty-file'} className="input" type="file" onChange={(e) => setDocFile(e.target.files?.[0] ?? null)} />
              <div className="grid gap-2 rounded-2xl border border-slate-100 bg-slate-50 p-3 text-sm font-bold text-slate-600">
                <label className="flex items-center gap-2"><input type="checkbox" checked={docIsConsent} onChange={(e) => setDocIsConsent(e.target.checked)} /> مستند موافقة قانونية</label>
                <label className="flex items-center gap-2"><input type="checkbox" checked={docIsSigned} onChange={(e) => setDocIsSigned(e.target.checked)} /> موقع من المريض</label>
              </div>
              <button className="btn-primary">رفع وأرشفة الملف</button>
            </form>
          </Panel>
          <Panel><SectionRows title="المستندات المؤرشفة" rows={docs} /></Panel>
        </div>
      )}
    </div>
  )
}

function ClinicalEmrScreen({
  auth,
  lookups,
  patientId,
  setPatientId,
  clinical,
  timeline,
  diagnosisName,
  setDiagnosisName,
  diagnosisType,
  setDiagnosisType,
  chiefComplaint,
  setChiefComplaint,
  clinicalFindings,
  setClinicalFindings,
  visitNotes,
  setVisitNotes,
  nextVisitDate,
  setNextVisitDate,
  notify,
}: {
  auth: AuthState
  lookups: OperationsLookups | null
  patientId: number | ''
  setPatientId: (value: number | '') => void
  clinical: Record<string, ApiRow[]> | null
  timeline: PatientTimeline | null
  diagnosisName: string
  setDiagnosisName: (value: string) => void
  diagnosisType: string
  setDiagnosisType: (value: string) => void
  chiefComplaint: string
  setChiefComplaint: (value: string) => void
  clinicalFindings: string
  setClinicalFindings: (value: string) => void
  visitNotes: string
  setVisitNotes: (value: string) => void
  nextVisitDate: string
  setNextVisitDate: (value: string) => void
  notify: (text: string, action: () => Promise<unknown>) => Promise<void>
}) {
  const patient = timeline?.patient
  const events = timeline?.items ?? []
  const criticalEvents = events.filter((event) => event.severity === 'critical')
  const warningEvents = events.filter((event) => event.severity === 'warning')
  const sessionEvents = events.filter((event) => event.eventType?.toLowerCase().includes('session') || event.title?.includes('جلسة'))
  const labEvents = events.filter((event) => event.eventType?.toLowerCase().includes('lab') || event.title?.includes('تحليل'))
  const medicationEvents = events.filter((event) => event.title?.includes('دواء') || event.title?.includes('صرف') || event.eventType?.toLowerCase().includes('med'))
  const documentRows = clinical?.documents ?? []

  const saveDiagnosis = () => notify('تم حفظ التشخيص داخل الملف السريري', async () => {
    if (!patientId) throw new Error('اختيار المريض مطلوب')
    await api('/api/clinical/diagnoses', {
      method: 'POST',
      body: JSON.stringify({
        patientId,
        diagnosisName,
        diagnosisType,
        diagnosedAt: new Date().toISOString().slice(0, 10),
      }),
    }, auth.token)
    setDiagnosisName('')
  })

  const saveVisit = () => notify('تم حفظ الزيارة والتوصيات داخل EMR', async () => {
    if (!patientId) throw new Error('اختيار المريض مطلوب')
    await api('/api/clinical/visits', {
      method: 'POST',
      body: JSON.stringify({
        patientId,
        visitDateTime: new Date().toISOString(),
        visitType: 'FOLLOW_UP',
        doctorStaffId: auth.user.staffId,
        chiefComplaint: chiefComplaint || null,
        clinicalFindings: clinicalFindings || null,
        doctorNotes: visitNotes || null,
        recommendations: visitNotes || null,
        nextVisitDate: nextVisitDate || null,
      }),
    }, auth.token)
    setChiefComplaint('')
    setClinicalFindings('')
    setVisitNotes('')
    setNextVisitDate('')
  })

  return (
    <div className="clinical-emr-screen grid grid-cols-[minmax(0,1fr)] gap-6">
      <style>{'.clinical-emr-screen + .grid.gap-6{display:none}'}</style>
      <section className="overflow-hidden rounded-[28px] border border-sky-100 bg-white shadow-sm">
        <div className="bg-gradient-to-l from-sky-950 via-cyan-800 to-emerald-700 p-6 text-white">
          <div className="flex flex-col gap-4 xl:flex-row xl:items-end xl:justify-between">
            <div>
              <p className="text-xs font-black text-cyan-100">Clinical Electronic Medical Record</p>
              <h3 className="mt-2 text-2xl font-black">الملف الطبي السريري المتكامل EMR</h3>
              <p className="mt-2 max-w-4xl text-sm leading-7 text-cyan-50">
                شاشة موحدة لمراجعة تاريخ المريض الطبي وربط الجلسات والتحاليل والأدوية والعدوى والمستندات والتوصيات في مسار زمني واحد.
              </p>
            </div>
            <div className="grid min-w-[280px] gap-2">
              <label className="text-xs font-black text-cyan-100">اختيار المريض</label>
              <select className="input bg-white text-slate-900" value={patientId} onChange={(event) => setPatientId(Number(event.target.value) || '')}>
                <option value="">اختر المريض</option>
                {lookups?.patients.map((p) => <option key={p.id} value={p.id}>{p.name}</option>)}
              </select>
            </div>
          </div>
        </div>
        {patient && (
          <div className="grid gap-4 border-b border-slate-100 bg-slate-50 p-4 xl:grid-cols-[1.4fr_2fr_auto] xl:items-center">
            <div>
              <h4 className="text-xl font-black text-slate-900">{patient.fullNameAr}</h4>
              <p className="mt-1 text-sm font-bold text-slate-500">رقم الملف: {patient.medicalRecordNo} | رقم التسجيل: {patient.registrationNo || '-'}</p>
            </div>
            <div className="grid gap-2 sm:grid-cols-3">
              <EmrInfo label="الرقم الوطني" value={patient.nationalNo} />
              <EmrInfo label="الهاتف" value={patient.mobileNo || patient.phoneNo} />
              <EmrInfo label="المدينة" value={patient.cityName} />
            </div>
            <button
              type="button"
              className="btn-primary"
              onClick={() => patientId && openAuthorizedDocument(auth, `/api/reports/patient/${patientId}/full-file`)}
            >
              طباعة الملف الكامل
            </button>
          </div>
        )}
      </section>

      <div className="grid gap-3 md:grid-cols-2 xl:grid-cols-6">
        <EmrMetric label="الأحداث" value={events.length} />
        <EmrMetric label="الجلسات" value={sessionEvents.length} />
        <EmrMetric label="التحاليل" value={labEvents.length} />
        <EmrMetric label="الأدوية والصرف" value={medicationEvents.length} />
        <EmrMetric label="تحذيرات" value={warningEvents.length} tone="warning" />
        <EmrMetric label="حرجة" value={criticalEvents.length} tone="critical" />
      </div>

      <div className="grid gap-6 xl:grid-cols-[420px_minmax(0,1fr)]">
        <div className="grid gap-6">
          <Panel>
            <h4 className="mb-4 text-lg font-black">إضافة تشخيص سريري</h4>
            <form className="grid gap-3" onSubmit={(event) => { event.preventDefault(); saveDiagnosis() }}>
              <select className="input" value={diagnosisType} onChange={(event) => setDiagnosisType(event.target.value)}>
                <option value="PRIMARY">تشخيص رئيسي</option>
                <option value="COMORBIDITY">مرض مصاحب</option>
                <option value="COMPLICATION">مضاعفة</option>
                <option value="ALLERGY">حساسية</option>
              </select>
              <input className="input" value={diagnosisName} onChange={(event) => setDiagnosisName(event.target.value)} placeholder="اكتب التشخيص أو المرض المصاحب" />
              <button className="btn-primary">حفظ التشخيص</button>
            </form>
          </Panel>

          <Panel>
            <h4 className="mb-4 text-lg font-black">زيارة / تدخل طبي</h4>
            <form className="grid gap-3" onSubmit={(event) => { event.preventDefault(); saveVisit() }}>
              <input className="input" value={chiefComplaint} onChange={(event) => setChiefComplaint(event.target.value)} placeholder="الشكوى أو سبب الزيارة" />
              <textarea className="input min-h-20" value={clinicalFindings} onChange={(event) => setClinicalFindings(event.target.value)} placeholder="الفحص السريري والنتائج" />
              <textarea className="input min-h-24" value={visitNotes} onChange={(event) => setVisitNotes(event.target.value)} placeholder="ملاحظات الطبيب والتوصيات العلاجية" />
              <label className="field">موعد المتابعة القادم<input className="input" type="date" value={nextVisitDate} onChange={(event) => setNextVisitDate(event.target.value)} /></label>
              <button className="btn-primary">حفظ داخل EMR</button>
            </form>
          </Panel>
        </div>

        <div className="grid min-w-0 grid-cols-[minmax(0,1fr)] gap-6">
          <div className="grid gap-6 xl:grid-cols-[repeat(2,minmax(0,1fr))]">
            <Panel><SectionRows title="التشخيصات النشطة" rows={clinical?.diagnoses ?? []} /></Panel>
            <Panel><SectionRows title="الأدوية الحالية" rows={clinical?.currentMedications ?? []} /></Panel>
          </div>
          <Panel><SectionRows title="الزيارات والتدخلات السريرية" rows={clinical?.visits ?? []} /></Panel>
        </div>
      </div>

      <div className="grid gap-6 xl:grid-cols-[1.15fr_.85fr]">
        <Panel>
          <div className="mb-4 flex items-center justify-between gap-3">
            <h4 className="text-lg font-black">Timeline الطبي للمريض</h4>
            <span className="rounded-full bg-sky-50 px-3 py-1 text-xs font-black text-sky-700">{events.length} حدث</span>
          </div>
          <div className="grid gap-3">
            {events.slice(0, 14).map((event, index) => (
              <div key={`${event.eventAt}-${event.title}-${index}`} className={`rounded-2xl border p-4 ${event.severity === 'critical' ? 'border-red-200 bg-red-50 text-red-800' : event.severity === 'warning' ? 'border-amber-200 bg-amber-50 text-amber-800' : 'border-slate-200 bg-white text-slate-700'}`}>
                <div className="flex flex-col gap-2 sm:flex-row sm:items-center sm:justify-between">
                  <b>{event.title}</b>
                  <span className="text-xs font-black">{event.eventAt?.replace('T', ' ').slice(0, 16)}</span>
                </div>
                <p className="mt-2 text-sm leading-7">{event.details || '-'}</p>
                {event.referenceNo && <span className="mt-2 inline-block rounded-full bg-white/70 px-3 py-1 text-xs font-bold">#{event.referenceNo}</span>}
              </div>
            ))}
            {!events.length && <p className="rounded-2xl bg-slate-50 p-6 text-center text-sm font-bold text-slate-500">اختر مريضًا لعرض الخط الزمني الكامل.</p>}
          </div>
        </Panel>

        <div className="grid gap-6">
          <Panel><SectionRows title="المستندات المؤرشفة" rows={documentRows} /></Panel>
          <Panel>
            <h4 className="mb-4 text-lg font-black">اختصارات الملف</h4>
            <div className="grid gap-2">
              <button type="button" className="btn-secondary" onClick={() => patientId && openAuthorizedDocument(auth, `/api/reports/patient/${patientId}/full-file`)}>طباعة تقرير المريض الكامل</button>
              <button type="button" className="btn-secondary" onClick={() => patientId && openAuthorizedDocument(auth, `/api/patients/${patientId}/smart-card/print`)}>طباعة البطاقة الذكية</button>
            </div>
          </Panel>
        </div>
      </div>
    </div>
  )
}

function EmrMetric({ label, value, tone = 'normal' }: { label: string; value: number; tone?: 'normal' | 'warning' | 'critical' }) {
  const style = tone === 'critical' ? 'border-red-100 bg-red-50 text-red-700' : tone === 'warning' ? 'border-amber-100 bg-amber-50 text-amber-700' : 'border-sky-100 bg-white text-slate-800'
  return <div className={`rounded-2xl border p-4 shadow-sm ${style}`}><p className="text-xs font-black opacity-70">{label}</p><b className="mt-2 block text-2xl">{value}</b></div>
}

function EmrInfo({ label, value }: { label: string; value?: string | number | null }) {
  return <div className="rounded-2xl bg-white p-3"><p className="text-[11px] font-black text-slate-400">{label}</p><b className="mt-1 block text-sm text-slate-800">{value || '-'}</b></div>
}
