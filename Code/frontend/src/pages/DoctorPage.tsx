import { useEffect, useState } from 'react'
import type { FormEvent } from 'react'
import { MiniMetric, OverdueOpenSessionsPanel, Panel } from '../components/shared'
import { api } from '../lib/api'
import { rowText } from '../lib/shared'
import type { AuthState, DoctorClinicalDashboard, DoctorInboxData, DoctorLookups, DoctorWorkspace } from '../types'

// "Awaiting your decision": the doctor's to-do list for today, each item one click away from done.
function DoctorInbox({ auth, onSessionEdit, onLabEdit, onChanged }: { auth: AuthState; onSessionEdit: (id: number) => void; onLabEdit: (id: number) => void; onChanged?: () => void }) {
  const [data, setData] = useState<DoctorInboxData | null>(null)
  const [busyKey, setBusyKey] = useState('')
  const [message, setMessage] = useState('')
  const [error, setError] = useState('')

  const load = async () => setData(await api<DoctorInboxData>('/api/doctor/inbox', {}, auth.token))

  useEffect(() => {
    // eslint-disable-next-line react-hooks/set-state-in-effect
    load().catch((err) => setError(err.message))
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [auth.token])

  const run = async (key: string, title: string, action: () => Promise<unknown>) => {
    setBusyKey(key)
    setMessage('')
    setError('')
    try {
      await action()
      setMessage(title)
      await load()
      onChanged?.()
    } catch (err) {
      setError(err instanceof Error ? err.message : 'تعذر تنفيذ العملية')
    } finally {
      setBusyKey('')
    }
  }

  const approve = (sessionId: number) => {
    if (!confirm('إنهاء واعتماد هذه الجلسة؟ بعد الاعتماد تصبح للقراءة فقط.')) return
    run(`s${sessionId}`, 'تم اعتماد الجلسة وقفلها', () => api(`/api/sessions/${sessionId}/approve`, { method: 'POST', body: JSON.stringify({ notes: 'اعتماد من قائمة ينتظر قرارك' }) }, auth.token))
  }
  const acknowledge = (notificationId: number) =>
    run(`c${notificationId}`, 'تم تأكيد مراجعة النتيجة الحرجة', () => api(`/api/enterprise/lab/critical/${notificationId}/ack`, { method: 'POST', body: JSON.stringify({ notes: 'مراجعة الطبيب' }) }, auth.token))

  if (!data) return null
  return (
    <section className="rounded-[1.35rem] border border-sky-100 bg-white p-5 shadow-sm">
      <div className="flex items-center justify-between gap-3">
        <h3 className="text-lg font-black text-slate-900">ينتظر قرارك {data.total > 0 && <span className="mr-2 rounded-full bg-rose-500 px-2.5 py-0.5 text-sm text-white">{data.total}</span>}</h3>
        <button type="button" className="btn-secondary" onClick={() => load().catch((err) => setError(err.message))}>تحديث</button>
      </div>
      {message && <div className="mt-3 rounded-2xl bg-emerald-50 p-3 text-sm font-bold text-emerald-700">{message}</div>}
      {error && <div className="mt-3 rounded-2xl bg-red-50 p-3 text-sm font-bold text-red-700">{error}</div>}
      {data.total === 0 ? (
        <p className="mt-4 rounded-2xl bg-emerald-50 p-4 text-center text-sm font-bold text-emerald-700">لا يوجد ما ينتظر قرارك الآن.</p>
      ) : (
        <div className="mt-4 grid gap-2">
          {data.criticalAlerts.map((row) => {
            const id = Number(row.labCriticalNotificationID)
            return (
              <div key={`c${id}`} className="flex flex-wrap items-center justify-between gap-3 rounded-2xl border border-rose-200 bg-rose-50 p-3">
                <div><span className="ml-2 rounded-full bg-rose-600 px-2 py-0.5 text-xs font-black text-white">نتيجة حرجة</span><b>{rowText(row, 'patientName')}</b><span className="block text-xs font-bold text-rose-700">{rowText(row, 'notificationText')}</span></div>
                <div className="flex gap-2">
                  {row.labOrderID != null && <button type="button" className="btn-secondary" onClick={() => onLabEdit(Number(row.labOrderID))}>عرض التحليل</button>}
                  <button type="button" className="btn-primary" disabled={busyKey === `c${id}`} onClick={() => acknowledge(id)}>تمت المراجعة</button>
                </div>
              </div>
            )
          })}
          {data.openSessions.map((row) => {
            const id = Number(row.dialysisSessionID)
            const readings = Number(row.readingCount ?? 0)
            return (
              <div key={`s${id}`} className="flex flex-wrap items-center justify-between gap-3 rounded-2xl border border-amber-200 bg-amber-50 p-3">
                <div>
                  {rowText(row, 'statusCode') === 'WAITING_DOCTOR_APPROVAL'
                    ? <span className="ml-2 rounded-full bg-rose-600 px-2 py-0.5 text-xs font-black text-white">أنهاها التمريض — بانتظار اعتمادك</span>
                    : <span className="ml-2 rounded-full bg-amber-500 px-2 py-0.5 text-xs font-black text-white">جلسة جارية</span>}
                  <b>{rowText(row, 'patientName')}</b>
                  <span className="block text-xs font-bold text-amber-800">{rowText(row, 'sessionNo')} — قراءات {readings}{Number(row.complicationCount ?? 0) > 0 ? ` — مضاعفات ${rowText(row, 'complicationCount')}` : ''}{row.elapsedMinutes != null ? ` — منذ ${rowText(row, 'elapsedMinutes')} دقيقة` : ''}</span>
                </div>
                <div className="flex gap-2">
                  <button type="button" className="btn-secondary" onClick={() => onSessionEdit(id)}>فتح</button>
                  {data.canApprove && <button type="button" className="btn-primary" disabled={busyKey === `s${id}` || readings === 0} title={readings === 0 ? 'لا يمكن الاعتماد قبل تسجيل قراءة واحدة على الأقل' : ''} onClick={() => approve(id)}>إنهاء واعتماد</button>}
                </div>
              </div>
            )
          })}
          {data.newResults.map((row) => (
            <div key={`r${rowText(row, 'labOrderID')}`} className="flex flex-wrap items-center justify-between gap-3 rounded-2xl border border-sky-100 bg-sky-50 p-3">
              <div><span className="ml-2 rounded-full bg-sky-600 px-2 py-0.5 text-xs font-black text-white">نتائج جديدة</span><b>{rowText(row, 'patientName')}</b><span className="block text-xs font-bold text-sky-800">{rowText(row, 'labOrderNo')} — {rowText(row, 'testCount')} تحاليل</span></div>
              <button type="button" className="btn-secondary" onClick={() => onLabEdit(Number(row.labOrderID))}>عرض النتائج</button>
            </div>
          ))}
        </div>
      )}
    </section>
  )
}

export function DoctorClinicalWorkspacePage({
  auth,
  onPatientTimeline,
  onSessionEdit,
  onLabEdit,
}: {
  auth: AuthState
  onPatientTimeline: (id: number) => void
  onSessionEdit: (id: number) => void
  onLabEdit: (id: number, sessionId?: number) => void
}) {
  const [data, setData] = useState<DoctorWorkspace | null>(null)
  const [lookups, setLookups] = useState<DoctorLookups | null>(null)
  const [selectedPatientId, setSelectedPatientId] = useState<number | null>(null)
  const [clinical, setClinical] = useState<DoctorClinicalDashboard | null>(null)
  const [loading, setLoading] = useState(false)
  const [error, setError] = useState('')
  const [message, setMessage] = useState('')

  useEffect(() => {
    api<DoctorWorkspace>('/api/doctor/workspace', {}, auth.token).then(setData).catch((err) => setError(err.message))
    api<DoctorLookups>('/api/doctor/lookups', {}, auth.token).then(setLookups).catch(() => undefined)
  }, [auth.token])

  useEffect(() => {
    if (!selectedPatientId && data?.patients?.[0]) setSelectedPatientId(data.patients[0].patientId)
  }, [data, selectedPatientId])

  useEffect(() => {
    if (!selectedPatientId) return
    setLoading(true)
    api<DoctorClinicalDashboard>(`/api/doctor/patients/${selectedPatientId}/clinical-dashboard`, {}, auth.token)
      .then(setClinical)
      .catch((err) => setError(err.message))
      .finally(() => setLoading(false))
  }, [auth.token, selectedPatientId])

  const reloadClinical = async () => {
    if (selectedPatientId) {
      setClinical(await api<DoctorClinicalDashboard>(`/api/doctor/patients/${selectedPatientId}/clinical-dashboard`, {}, auth.token))
    }
    setData(await api<DoctorWorkspace>('/api/doctor/workspace', {}, auth.token))
  }

  const saveDoctorAction = async (payload: { actionType: string; title?: string; details: string; priorityCode?: string; radiologyExamTypeId?: number | null; requiresFollowUp?: boolean; followUpDate?: string | null }) => {
    if (!clinical?.currentSession?.dialysisSessionId) throw new Error('لا توجد جلسة مفتوحة لتنفيذ الإجراء')
    await api(`/api/doctor/sessions/${clinical.currentSession.dialysisSessionId}/actions`, {
      method: 'POST',
      body: JSON.stringify({
        actionType: payload.actionType,
        title: payload.title || null,
        details: payload.details,
        priorityCode: payload.priorityCode || 'ROUTINE',
        radiologyExamTypeId: payload.radiologyExamTypeId || null,
        requiresFollowUp: Boolean(payload.requiresFollowUp),
        followUpDate: payload.followUpDate || null,
      }),
    }, auth.token)
    setMessage('تم حفظ إجراء الطبيب وربطه بالجلسة وملف المريض.')
    await reloadClinical()
  }

  const issueMedicationFromDoctor = async (payload: { inventoryItemId: number; quantity: number; doseText?: string; notes?: string }) => {
    if (!clinical?.currentSession?.dialysisSessionId) throw new Error('لا توجد جلسة مفتوحة للصرف')
    await api(`/api/enterprise/sessions/${clinical.currentSession.dialysisSessionId}/direct-issue`, {
      method: 'POST',
      body: JSON.stringify({
        inventoryLocationId: null,
        notes: payload.notes || 'صرف من شاشة الطبيب',
        items: [{ inventoryItemId: payload.inventoryItemId, quantity: payload.quantity, unitId: null, doseText: payload.doseText || null, notes: payload.notes || null }],
      }),
    }, auth.token)
    setMessage('تم صرف الدواء/المستهلك وتحديث المخزون وتكلفة الجلسة.')
    await reloadClinical()
  }

  if (error) return <Panel><p className="text-red-700">{error}</p></Panel>

  const summary = data?.summary
  const approveCurrentSession = async (sessionId: number) => {
    if (!confirm('هل تريد إنهاء واعتماد هذه الجلسة؟ بعد الاعتماد ستصبح للقراءة فقط.')) return
    setMessage('')
    setError('')
    try {
      await api(`/api/sessions/${sessionId}/approve`, { method: 'POST', body: JSON.stringify({ notes: 'اعتماد من شاشة الطبيب' }) }, auth.token)
      setMessage('تم اعتماد الجلسة وقفلها واحتساب التكلفة وتحرير الجهاز.')
      if (selectedPatientId) {
        setClinical(await api<DoctorClinicalDashboard>(`/api/doctor/patients/${selectedPatientId}/clinical-dashboard`, {}, auth.token))
      }
      setData(await api<DoctorWorkspace>('/api/doctor/workspace', {}, auth.token))
    } catch (err) {
      setError(err instanceof Error ? err.message : 'تعذر اعتماد الجلسة')
    }
  }
  return (
    <div className="grid gap-5">
      <OverdueOpenSessionsPanel auth={auth} onSessionEdit={onSessionEdit} />
      <DoctorInbox auth={auth} onSessionEdit={onSessionEdit} onLabEdit={(id) => onLabEdit(id)} onChanged={() => { reloadClinical().catch(() => undefined) }} />
      <section className="overflow-hidden rounded-[28px] border border-sky-100 bg-white/85 shadow-sm backdrop-blur">
        <div className="flex flex-col gap-4 bg-gradient-to-l from-sky-800 via-cyan-700 to-emerald-600 p-5 text-white xl:flex-row xl:items-center xl:justify-between">
          <div>
            <p className="text-xs font-black text-cyan-100">Doctor Clinical Dashboard</p>
            <h2 className="mt-1 text-2xl font-black">مساحة الطبيب السريرية</h2>
            <p className="mt-2 max-w-3xl text-sm text-cyan-50">متابعة المرضى والجلسات المباشرة والقراءات والتحاليل والتنبيهات داخل لوحة واحدة.</p>
          </div>
          <div className="grid grid-cols-2 gap-2 sm:grid-cols-5">
            <DoctorHeroMetric label="مرضاي" value={summary?.assignedPatients ?? 0} />
            <DoctorHeroMetric label="جلسات اليوم" value={summary?.todaySessions ?? 0} />
            <DoctorHeroMetric label="تحاليل معلقة" value={summary?.pendingLabOrders ?? 0} />
            <DoctorHeroMetric label="حرجة" value={summary?.criticalLabResults ?? 0} danger />
            <DoctorHeroMetric label="متغيبون" value={summary?.absentPatients ?? 0} warn />
          </div>
        </div>
      </section>

      <div className="grid gap-5 xl:grid-cols-[320px_1fr]">
        <aside className="grid h-fit gap-5">
          <Panel>
            <div className="mb-4 flex items-center justify-between">
              <h3 className="text-lg font-black">مرضى الطبيب</h3>
              <span className="rounded-full bg-sky-50 px-3 py-1 text-xs font-black text-sky-700">Doctor-Based</span>
            </div>
            <div className="max-h-[560px] space-y-3 overflow-y-auto pr-1">
              {(data?.patients ?? []).map((patient) => (
                <button
                  key={patient.patientId}
                  onClick={() => setSelectedPatientId(patient.patientId)}
                  className={`w-full rounded-2xl border p-4 text-right transition ${selectedPatientId === patient.patientId ? 'border-sky-300 bg-sky-50 shadow-sm' : 'border-slate-200 bg-white hover:border-sky-200 hover:bg-slate-50'}`}
                >
                  <b className="block text-sm">{patient.fullNameAr}</b>
                  <span className="mt-1 block text-xs font-bold text-slate-500">#{patient.medicalRecordNo} - {patient.patientStatusNameAr}</span>
                  <span className="mt-2 block text-xs text-slate-500">{patient.mobileNo || '-'}</span>
                </button>
              ))}
              {!data?.patients.length && <p className="rounded-2xl bg-slate-50 p-5 text-center text-sm text-slate-500">لا توجد ملفات مرتبطة بالطبيب حتى الآن.</p>}
            </div>
          </Panel>

          <Panel>
            <h3 className="mb-3 text-lg font-black">جلسات اليوم</h3>
            <div className="grid gap-2">
              {(data?.todaySessions ?? []).slice(0, 6).map((session) => (
                <button key={session.dialysisSessionId} onClick={() => { setSelectedPatientId(session.patientId); onSessionEdit(session.dialysisSessionId) }} className="rounded-2xl border border-emerald-100 bg-emerald-50 p-3 text-right text-sm">
                  <b>{session.patientName}</b>
                  <span className="block text-xs text-emerald-700">{session.sessionNo} - {session.plannedStartTime || session.sessionDate}</span>
                </button>
              ))}
              {!data?.todaySessions.length && <p className="text-sm text-slate-500">لا توجد جلسات اليوم.</p>}
            </div>
          </Panel>
        </aside>

        <main className="grid gap-5">
          {message && <div className="rounded-2xl bg-emerald-50 p-3 text-sm font-bold text-emerald-700">{message}</div>}
          {loading && <Panel><p className="text-sm font-bold text-sky-700">جاري تحميل الملف السريري...</p></Panel>}
          {clinical && (
            <>
              <DoctorPatientHeader data={clinical} onTimeline={() => onPatientTimeline(clinical.patient.patientId)} />
              <div className="grid gap-5 2xl:grid-cols-[1.15fr_.85fr]">
                <DoctorCurrentSessionPanel data={clinical} onSessionEdit={onSessionEdit} />
                <DoctorAlertsAndActions
                  data={clinical}
                  lookups={lookups}
                  onLabEdit={onLabEdit}
                  onTimeline={() => onPatientTimeline(clinical.patient.patientId)}
                  onApproveSession={approveCurrentSession}
                  onSaveAction={saveDoctorAction}
                  onIssueMedication={issueMedicationFromDoctor}
                  setMessage={setMessage}
                  setError={setError}
                />
              </div>
              <div className="grid gap-5 2xl:grid-cols-[1fr_1fr]">
                <DoctorLabsPanel labs={clinical.latestLabs} />
                <DoctorPrescriptionPanel prescription={clinical.prescription} session={clinical.currentSession} />
              </div>
              <div className="grid gap-5 2xl:grid-cols-[.85fr_1.15fr]">
                <DoctorMonthlyEvaluationPanel evaluation={clinical.monthlyEvaluation} analytics={clinical.analytics} />
                <DoctorTimelinePanel items={clinical.timeline} />
              </div>
            </>
          )}
        </main>
      </div>
    </div>
  )
}

export function DoctorWorkspacePage({
  auth,
  onPatientTimeline,
  onSessionEdit,
  onLabEdit,
}: {
  auth: AuthState
  onPatientTimeline: (id: number) => void
  onSessionEdit: (id: number) => void
  onLabEdit: (id: number) => void
}) {
  const [data, setData] = useState<DoctorWorkspace | null>(null)
  const [error, setError] = useState('')

  useEffect(() => {
    api<DoctorWorkspace>('/api/doctor/workspace', {}, auth.token).then(setData).catch((err) => setError(err.message))
  }, [auth.token])

  if (error) return <Panel><p className="text-red-700">{error}</p></Panel>

  const summary = data?.summary
  return (
    <div className="grid gap-6">
      <div className="grid gap-4 sm:grid-cols-2 xl:grid-cols-5">
        <MiniMetric label="مرضاي" value={summary?.assignedPatients ?? 0} />
        <MiniMetric label="جلسات اليوم" value={summary?.todaySessions ?? 0} />
        <MiniMetric label="تحاليل معلقة" value={summary?.pendingLabOrders ?? 0} />
        <MiniMetric label="نتائج حرجة" value={summary?.criticalLabResults ?? 0} />
        <MiniMetric label="مرضى متغيبون" value={summary?.absentPatients ?? 0} />
      </div>

      <div className="grid gap-6 xl:grid-cols-[1.1fr_.9fr]">
        <Panel>
          <div className="mb-4 flex items-center justify-between">
            <h2 className="text-lg font-black">مرضى الطبيب</h2>
            <span className="rounded-full bg-sky-50 px-3 py-1 text-xs font-black text-sky-700">Doctor-Based</span>
          </div>
          <div className="grid gap-3">
            {(data?.patients ?? []).map((patient) => (
              <button key={patient.patientId} onClick={() => onPatientTimeline(patient.patientId)} className="rounded-2xl border border-slate-200 bg-white p-4 text-right transition hover:border-sky-300 hover:bg-sky-50">
                <b>{patient.fullNameAr}</b>
                <span className="mt-1 block text-xs font-bold text-slate-500">#{patient.medicalRecordNo} - {patient.patientStatusNameAr}</span>
                <span className="mt-2 block text-xs text-slate-500">{patient.mobileNo || '-'} {patient.doctorName ? `- ${patient.doctorName}` : ''}</span>
              </button>
            ))}
            {!data?.patients.length && <p className="rounded-2xl bg-slate-50 p-5 text-center text-sm text-slate-500">لا توجد ملفات مرتبطة حتى الآن. سيتم الربط تلقائيًا عند إنشاء جلسة وتحديد الطبيب المسؤول.</p>}
          </div>
        </Panel>

        <Panel>
          <h2 className="mb-4 text-lg font-black">جلسات اليوم</h2>
          <div className="grid gap-3">
            {(data?.todaySessions ?? []).map((session) => (
              <button key={session.dialysisSessionId} onClick={() => onSessionEdit(session.dialysisSessionId)} className="rounded-2xl border border-slate-200 p-4 text-right hover:bg-emerald-50">
                <b>{session.patientName}</b>
                <span className="mt-1 block text-xs text-slate-500">{session.sessionNo} - {session.plannedStartTime || session.sessionDate}</span>
                <span className="mt-2 inline-block rounded-full bg-emerald-50 px-3 py-1 text-xs font-black text-emerald-700">{session.statusNameAr}</span>
              </button>
            ))}
            {!data?.todaySessions.length && <p className="rounded-2xl bg-slate-50 p-5 text-center text-sm text-slate-500">لا توجد جلسات مجدولة اليوم.</p>}
          </div>
        </Panel>
      </div>

      <div className="grid gap-6 xl:grid-cols-2">
        <Panel>
          <h2 className="mb-4 text-lg font-black">طلبات التحاليل المعلقة</h2>
          <div className="overflow-x-auto">
            <table className="w-full min-w-[620px] text-sm">
              <thead><tr className="bg-slate-50 text-right text-xs text-slate-500"><th className="p-3">الطلب</th><th className="p-3">المريض</th><th className="p-3">الأولوية</th><th className="p-3">التحاليل</th></tr></thead>
              <tbody>
                {(data?.pendingLabOrders ?? []).map((order) => (
                  <tr key={order.labOrderId} onClick={() => onLabEdit(order.labOrderId)} className="cursor-pointer border-t border-slate-100 hover:bg-sky-50">
                    <td className="p-3 font-black">{order.labOrderNo}</td>
                    <td className="p-3">{order.patientName}<small className="block text-slate-500">{order.medicalRecordNo}</small></td>
                    <td className="p-3">{order.priorityCode}</td>
                    <td className="p-3">{order.testCount}</td>
                  </tr>
                ))}
              </tbody>
            </table>
          </div>
        </Panel>

        <Panel>
          <h2 className="mb-4 text-lg font-black">النتائج الحرجة</h2>
          <div className="grid gap-3">
            {(data?.criticalLabResults ?? []).map((result) => (
              <button key={result.labResultId} onClick={() => onPatientTimeline(result.patientId)} className="rounded-2xl border border-red-100 bg-red-50 p-4 text-right text-red-800">
                <b>{result.testNameAr}</b>
                <span className="mt-1 block text-sm">{result.patientName} - {result.numericValue ?? result.textValue ?? '-'}</span>
                <span className="mt-1 block text-xs">{result.resultDate?.slice(0, 10)}</span>
              </button>
            ))}
            {!data?.criticalLabResults.length && <p className="rounded-2xl bg-slate-50 p-5 text-center text-sm text-slate-500">لا توجد نتائج حرجة حديثة.</p>}
          </div>
        </Panel>
      </div>
    </div>
  )
}

function DoctorHeroMetric({ label, value, danger, warn }: { label: string; value: number; danger?: boolean; warn?: boolean }) {
  const tone = danger ? 'bg-red-500/20 text-white ring-red-200/40' : warn ? 'bg-amber-400/20 text-white ring-amber-100/40' : 'bg-white/15 text-white ring-white/20'
  return <div className={`rounded-2xl p-3 text-center ring-1 ${tone}`}><p className="text-[11px] font-bold opacity-90">{label}</p><b className="mt-1 block text-2xl">{value}</b></div>
}

function DoctorPatientHeader({ data, onTimeline }: { data: DoctorClinicalDashboard; onTimeline: () => void }) {
  const p = data.patient
  return (
    <section className="sticky top-3 z-10 overflow-hidden rounded-[28px] border border-sky-100 bg-white/90 shadow-sm backdrop-blur">
      <div className="grid gap-4 p-5 lg:grid-cols-[96px_1fr_auto]">
        <div className="grid h-24 w-24 place-items-center rounded-3xl bg-gradient-to-br from-sky-100 to-emerald-100 text-3xl font-black text-sky-800">{p.fullNameAr.slice(0, 1)}</div>
        <div>
          <div className="flex flex-wrap items-center gap-2">
            <h2 className="text-2xl font-black text-slate-900">{p.fullNameAr}</h2>
            <span className="rounded-full bg-sky-50 px-3 py-1 text-xs font-black text-sky-700">#{p.medicalRecordNo}</span>
            <span className={`rounded-full px-3 py-1 text-xs font-black ${p.infectionStatus && !p.infectionStatus.includes('سلبي') ? 'bg-amber-100 text-amber-800' : 'bg-emerald-100 text-emerald-800'}`}>{p.infectionStatus || 'عدوى غير محددة'}</span>
            <span className="rounded-full bg-slate-100 px-3 py-1 text-xs font-black text-slate-700">{p.patientStatus || '-'}</span>
          </div>
          <div className="mt-4 grid gap-3 text-sm text-slate-600 sm:grid-cols-2 xl:grid-cols-4">
            <DoctorHeaderFact label="العمر / الجنس" value={`${p.age ?? '-'} / ${p.gender ?? '-'}`} />
            <DoctorHeaderFact label="الوردية / الأيام" value={`${p.preferredShift || '-'} / ${p.scheduledDays || '-'}`} />
            <DoctorHeaderFact label="الجهاز / الغرفة" value={`${p.machineName || '-'} / ${p.roomName || '-'}`} />
            <DoctorHeaderFact label="الطبيب المشرف" value={p.doctorName || '-'} />
            <DoctorHeaderFact label="آخر جلسة" value={p.lastSessionDate || '-'} />
            <DoctorHeaderFact label="أول جلسة" value={p.firstDialysisDate || '-'} />
            <DoctorHeaderFact label="مدة العلاج" value={`${p.treatmentDays} يوم`} />
            <DoctorHeaderFact label="الهاتف" value={p.mobileNo || '-'} />
          </div>
        </div>
        <div className="grid gap-2">
          <div className="grid h-24 w-24 place-items-center rounded-2xl border border-slate-200 bg-slate-50 text-center text-xs font-black text-slate-700">{p.qrCode || 'QR'}</div>
          <button onClick={onTimeline} className="rounded-xl bg-sky-600 px-4 py-2 text-xs font-black text-white">Timeline</button>
        </div>
      </div>
    </section>
  )
}

function DoctorHeaderFact({ label, value }: { label: string; value: string }) {
  return <div className="rounded-2xl bg-slate-50 p-3"><p className="text-[11px] font-bold text-slate-400">{label}</p><b className="mt-1 block text-slate-800">{value}</b></div>
}

function DoctorCurrentSessionPanel({ data, onSessionEdit }: { data: DoctorClinicalDashboard; onSessionEdit: (id: number) => void }) {
  const s = data.currentSession
  if (!s) return <Panel><h3 className="text-lg font-black">الجلسة الحالية</h3><p className="mt-4 rounded-2xl bg-slate-50 p-5 text-sm text-slate-500">لا توجد جلسة مسجلة لهذا المريض.</p></Panel>
  const bpTone = s.latestSystolicBp && s.latestSystolicBp < 90 ? 'text-red-700 bg-red-50' : 'text-emerald-700 bg-emerald-50'
  return (
    <Panel>
      <div className="mb-4 flex items-center justify-between">
        <div><h3 className="text-lg font-black">الجلسة الحالية</h3><p className="text-xs font-bold text-slate-500">{s.sessionNo} - {s.sessionDate} - {s.statusName || '-'}</p></div>
        <button onClick={() => onSessionEdit(s.dialysisSessionId)} className="btn-secondary">فتح الجلسة</button>
      </div>
      <div className="rounded-2xl bg-slate-50 p-4">
        <div className="mb-2 flex justify-between text-xs font-black text-slate-500"><span>Elapsed {s.elapsedMinutes}m</span><span>Remaining {s.remainingMinutes}m</span></div>
        <div className="h-3 overflow-hidden rounded-full bg-slate-200"><div className="h-full rounded-full bg-gradient-to-l from-sky-600 to-emerald-500" style={{ width: `${s.progressPercent}%` }} /></div>
      </div>
      <div className="mt-4 grid gap-3 sm:grid-cols-2 xl:grid-cols-4">
        <DoctorVital label="BP" value={`${s.latestSystolicBp ?? '-'} / ${s.latestDiastolicBp ?? '-'}`} tone={bpTone} />
        <DoctorVital label="Pulse" value={s.pulse ?? '-'} />
        <DoctorVital label="SPO2" value={`${s.spo2 ?? '-'}%`} tone={s.spo2 && s.spo2 < 90 ? 'bg-red-50 text-red-700' : undefined} />
        <DoctorVital label="Temp" value={s.temperatureC ?? '-'} />
        <DoctorVital label="BFR" value={s.bfrMlMin ?? '-'} />
        <DoctorVital label="UF Goal" value={`${s.ufGoalL ?? '-'} L`} />
        <DoctorVital label="UF Removed" value={`${s.ufRemovedL ?? '-'} L`} />
        <DoctorVital label="VP" value={s.vp ?? '-'} />
      </div>
      <MiniTrend readings={s.readings} />
    </Panel>
  )
}

function DoctorVital({ label, value, tone = 'bg-sky-50 text-sky-700' }: { label: string; value: string | number; tone?: string }) {
  return <div className={`rounded-2xl p-3 ${tone}`}><p className="text-[11px] font-black opacity-70">{label}</p><b className="mt-1 block text-lg">{value}</b></div>
}

function MiniTrend({ readings }: { readings: NonNullable<DoctorClinicalDashboard['currentSession']>['readings'] }) {
  const points = readings.filter((x) => x.systolicBp).slice(-8)
  if (points.length < 2) return null
  const max = Math.max(...points.map((x) => x.systolicBp || 0), 180)
  const min = Math.min(...points.map((x) => x.systolicBp || 0), 60)
  const coords = points.map((p, i) => `${(i / (points.length - 1)) * 100},${100 - (((p.systolicBp || min) - min) / Math.max(1, max - min)) * 90}`).join(' ')
  return <div className="mt-4 rounded-2xl border border-slate-100 p-3"><p className="mb-2 text-xs font-black text-slate-500">BP Trend</p><svg viewBox="0 0 100 100" className="h-28 w-full"><polyline fill="none" stroke="#0284c7" strokeWidth="3" points={coords} /></svg></div>
}

function DoctorAlertsAndActions({
  data,
  lookups,
  onLabEdit,
  onTimeline,
  onApproveSession,
  onSaveAction,
  onIssueMedication,
  setMessage,
  setError,
}: {
  data: DoctorClinicalDashboard
  lookups: DoctorLookups | null
  onLabEdit: (id: number, sessionId?: number) => void
  onTimeline: () => void
  onApproveSession: (sessionId: number) => void
  onSaveAction: (payload: { actionType: string; title?: string; details: string; priorityCode?: string; radiologyExamTypeId?: number | null; requiresFollowUp?: boolean; followUpDate?: string | null }) => Promise<void>
  onIssueMedication: (payload: { inventoryItemId: number; quantity: number; doseText?: string; notes?: string }) => Promise<void>
  setMessage: (message: string) => void
  setError: (message: string) => void
}) {
  const session = data.currentSession
  const isOpen = Boolean(session?.isOpen)
  const [actionForm, setActionForm] = useState({ actionType: 'NOTE', priorityCode: 'ROUTINE', radiologyExamTypeId: '' as number | '', details: '', requiresFollowUp: false, followUpDate: '' })
  const [issueForm, setIssueForm] = useState({ inventoryItemId: '' as number | '', quantity: '' as number | '', doseText: '', notes: '' })
  const [busy, setBusy] = useState(false)

  const submitAction = async (event: FormEvent) => {
    event.preventDefault()
    setMessage('')
    setError('')
    if (!isOpen) return setError('لا يمكن تنفيذ إجراء طبي إلا على جلسة مفتوحة. افتح الجلسة من مرضى اليوم أولًا.')
    if (!actionForm.details.trim()) return setError('اكتب تفاصيل القرار أو الأمر الطبي قبل الحفظ حتى لا يسجل أمر ناقص.')
    setBusy(true)
    try {
      await onSaveAction({
        actionType: actionForm.actionType,
        title: actionForm.actionType === 'RADIOLOGY' ? 'طلب أشعة' : undefined,
        details: actionForm.details,
        priorityCode: actionForm.priorityCode,
        radiologyExamTypeId: actionForm.actionType === 'RADIOLOGY' ? Number(actionForm.radiologyExamTypeId) || null : null,
        requiresFollowUp: actionForm.requiresFollowUp,
        followUpDate: actionForm.requiresFollowUp ? actionForm.followUpDate || null : null,
      })
      setActionForm({ actionType: 'NOTE', priorityCode: 'ROUTINE', radiologyExamTypeId: '', details: '', requiresFollowUp: false, followUpDate: '' })
    } catch (err) {
      setError(err instanceof Error ? err.message : 'تعذر حفظ إجراء الطبيب')
    } finally {
      setBusy(false)
    }
  }

  const submitMedicationIssue = async (event: FormEvent) => {
    event.preventDefault()
    setMessage('')
    setError('')
    if (!isOpen) return setError('الصرف مسموح فقط على الجلسة المفتوحة حتى يتم ربط التكلفة والمخزون بالمريض والجلسة.')
    if (!issueForm.inventoryItemId || !issueForm.quantity || Number(issueForm.quantity) <= 0) return setError('اختر الصنف وأدخل كمية صحيحة قبل الصرف.')
    setBusy(true)
    try {
      await onIssueMedication({ inventoryItemId: Number(issueForm.inventoryItemId), quantity: Number(issueForm.quantity), doseText: issueForm.doseText, notes: issueForm.notes })
      setIssueForm({ inventoryItemId: '', quantity: '', doseText: '', notes: '' })
    } catch (err) {
      setError(err instanceof Error ? err.message : 'تعذر صرف الدواء أو المستهلك')
    } finally {
      setBusy(false)
    }
  }
  return (
    <Panel>
      <div className="mb-4 flex items-start justify-between gap-3">
        <div>
          <h3 className="text-lg font-black">قرارات الطبيب والتنبيهات</h3>
          <p className="mt-1 text-sm font-bold text-slate-500">أهم التنبيهات فقط في الأعلى، وباقي التفاصيل محفوظة داخل ملف المريض الزمني.</p>
        </div>
        <span className={`rounded-full px-3 py-1 text-xs font-black ${isOpen ? 'bg-emerald-50 text-emerald-700' : 'bg-amber-50 text-amber-700'}`}>
          {isOpen ? 'جلسة مفتوحة' : 'لا توجد جلسة مفتوحة'}
        </span>
      </div>
      <div className="grid gap-2">
        {data.alerts.slice(0, 4).map((alert, index) => (
          <div key={index} className={`rounded-2xl p-3 text-sm font-bold ${alert.severity === 'critical' ? 'bg-red-50 text-red-700' : 'bg-amber-50 text-amber-700'}`}>
            {alert.title}<span className="mt-1 block text-xs opacity-80">{alert.details}</span>
          </div>
        ))}
        {data.alerts.length > 4 && <button type="button" onClick={onTimeline} className="rounded-2xl bg-slate-50 p-3 text-sm font-black text-slate-600">عرض كل التنبيهات والأحداث في Timeline</button>}
        {!data.alerts.length && <div className="rounded-2xl bg-emerald-50 p-3 text-sm font-bold text-emerald-700">لا توجد تنبيهات حرجة حالياً.</div>}
      </div>
      <div className="mt-5 grid grid-cols-2 gap-2">
        <DoctorAction label="طلب تحاليل" onClick={() => data.currentSession && onLabEdit(0, data.currentSession.dialysisSessionId)} />
        <DoctorAction label="تعديل خطة العلاج" onClick={() => setActionForm({ ...actionForm, actionType: 'PLAN_CHANGE', details: '' })} disabled={!isOpen} />
        <DoctorAction label="وصفة علاجية" onClick={() => setActionForm({ ...actionForm, actionType: 'PRESCRIPTION', details: '' })} disabled={!isOpen} />
        <DoctorAction label="طلب أشعة" onClick={() => setActionForm({ ...actionForm, actionType: 'RADIOLOGY', details: '' })} disabled={!isOpen} />
        <DoctorAction label="طلب استشارة" onClick={() => setActionForm({ ...actionForm, actionType: 'CONSULTATION', details: '' })} disabled={!isOpen} />
        <DoctorAction label="اعتماد الجلسة" onClick={() => data.currentSession && onApproveSession(data.currentSession.dialysisSessionId)} disabled={!isOpen && !session?.isAwaitingApproval} />
      </div>
      <form className="mt-5 grid gap-3 rounded-2xl border border-slate-100 bg-slate-50 p-3" onSubmit={submitAction}>
        <h4 className="font-black">قرار أو أمر طبي مرتبط بالجلسة</h4>
        <div className="grid gap-2 md:grid-cols-3">
          <select className="input" disabled={!isOpen || busy} value={actionForm.actionType} onChange={(e) => setActionForm({ ...actionForm, actionType: e.target.value })}>
            <option value="NOTE">ملاحظة طبية</option>
            <option value="PLAN_CHANGE">تعديل خطة علاج</option>
            <option value="PRESCRIPTION">وصفة علاجية</option>
            <option value="CONSULTATION">طلب استشارة</option>
            <option value="RADIOLOGY">طلب أشعة</option>
            <option value="FOLLOW_UP">متابعة لاحقة</option>
          </select>
          <select className="input" disabled={!isOpen || busy} value={actionForm.priorityCode} onChange={(e) => setActionForm({ ...actionForm, priorityCode: e.target.value })}>
            <option value="ROUTINE">روتيني</option>
            <option value="URGENT">عاجل</option>
            <option value="STAT">طارئ</option>
          </select>
          {actionForm.actionType === 'RADIOLOGY' ? (
            <select className="input" disabled={!isOpen || busy} value={actionForm.radiologyExamTypeId} onChange={(e) => setActionForm({ ...actionForm, radiologyExamTypeId: Number(e.target.value) || '' })}>
              <option value="">نوع فحص الأشعة</option>
              {lookups?.radiologyExamTypes.map((exam) => <option key={exam.id} value={exam.id}>{exam.name}</option>)}
            </select>
          ) : (
            <label className="flex items-center gap-2 rounded-2xl border border-slate-200 bg-white px-4 text-sm font-bold text-slate-700">
              <input type="checkbox" checked={actionForm.requiresFollowUp} disabled={!isOpen || busy} onChange={(e) => setActionForm({ ...actionForm, requiresFollowUp: e.target.checked })} />
              يحتاج متابعة
            </label>
          )}
        </div>
        {actionForm.requiresFollowUp && actionForm.actionType !== 'RADIOLOGY' && (
          <input className="input" type="date" disabled={!isOpen || busy} value={actionForm.followUpDate} onChange={(e) => setActionForm({ ...actionForm, followUpDate: e.target.value })} />
        )}
        <textarea className="input min-h-24" disabled={!isOpen || busy} value={actionForm.details} onChange={(e) => setActionForm({ ...actionForm, details: e.target.value })} placeholder="تفاصيل القرار، الاستشارة، تعديل الخطة، أو سبب طلب الأشعة" />
        <button className="btn-primary w-fit" disabled={!isOpen || busy}>{busy ? 'جار الحفظ...' : 'حفظ الإجراء الطبي'}</button>
      </form>
      <form className="mt-4 grid gap-3 rounded-2xl border border-sky-100 bg-sky-50/50 p-3" onSubmit={submitMedicationIssue}>
        <h4 className="font-black">صرف دواء أو مستهلك أثناء الجلسة</h4>
        <div className="grid gap-2 md:grid-cols-[1.2fr_.6fr_.8fr]">
          <select className="input" disabled={!isOpen || busy} value={issueForm.inventoryItemId} onChange={(e) => setIssueForm({ ...issueForm, inventoryItemId: Number(e.target.value) || '' })}>
            <option value="">الصنف من المخزون</option>
            {lookups?.inventoryItems.map((item) => <option key={item.id} value={item.id}>{item.name}</option>)}
          </select>
          <input className="input" type="number" min={0.001} step="0.001" disabled={!isOpen || busy} value={issueForm.quantity} onChange={(e) => setIssueForm({ ...issueForm, quantity: Number(e.target.value) || '' })} placeholder="الكمية" />
          <input className="input" disabled={!isOpen || busy} value={issueForm.doseText} onChange={(e) => setIssueForm({ ...issueForm, doseText: e.target.value })} placeholder="الجرعة / الاستخدام" />
        </div>
        <input className="input" disabled={!isOpen || busy} value={issueForm.notes} onChange={(e) => setIssueForm({ ...issueForm, notes: e.target.value })} placeholder="ملاحظات الصرف" />
        <button className="btn-secondary w-fit" disabled={!isOpen || busy}>{busy ? 'جار الصرف...' : 'صرف وربط بالجلسة'}</button>
      </form>
    </Panel>
  )
}

function DoctorAction({ label, onClick, danger, disabled }: { label: string; onClick: () => void; danger?: boolean; disabled?: boolean }) {
  return <button onClick={onClick} disabled={disabled} className={`rounded-2xl px-3 py-3 text-sm font-black disabled:cursor-not-allowed disabled:bg-slate-100 disabled:text-slate-400 ${danger ? 'bg-red-50 text-red-700' : 'bg-sky-50 text-sky-700 hover:bg-sky-100'}`}>{label}</button>
}

function DoctorLabsPanel({ labs }: { labs: DoctorClinicalDashboard['latestLabs'] }) {
  return (
    <Panel>
      <h3 className="mb-4 text-lg font-black">نتائج المختبر</h3>
      <div className="grid gap-2">
        {labs.slice(0, 14).map((lab) => (
          <div key={lab.testCode} className={`grid grid-cols-[1fr_auto] rounded-2xl p-3 text-sm ${lab.isCritical ? 'bg-red-50 text-red-800' : lab.isAbnormal ? 'bg-amber-50 text-amber-800' : 'bg-slate-50 text-slate-700'}`}>
            <div><b>{lab.testNameAr}</b><span className="block text-xs opacity-75">{lab.category} - {lab.resultDate || '-'}</span></div>
            <b className="self-center">{lab.numericValue ?? lab.textValue ?? '-'}</b>
          </div>
        ))}
        {!labs.length && <p className="rounded-2xl bg-slate-50 p-5 text-sm text-slate-500">لا توجد نتائج مختبر محفوظة.</p>}
      </div>
    </Panel>
  )
}

function DoctorPrescriptionPanel({ prescription, session }: { prescription?: DoctorClinicalDashboard['prescription']; session?: DoctorClinicalDashboard['currentSession'] }) {
  return (
    <Panel>
      <h3 className="mb-4 text-lg font-black">وصفة الغسيل والعلاج</h3>
      <div className="grid gap-3 sm:grid-cols-2">
        <DoctorHeaderFact label="Dialysis Time" value={`${prescription?.dialysisTimeMinutes ?? session?.dialysisTimeMinutes ?? '-'} دقيقة`} />
        <DoctorHeaderFact label="Dialyzer / Needle" value={`${prescription?.dialyzerType || '-'} / ${prescription?.needleSize || '-'}`} />
        <DoctorHeaderFact label="BFR / UF Rate" value={`${prescription?.bfrMlMin ?? '-'} / ${prescription?.ufRateMlHour ?? '-'}`} />
        <DoctorHeaderFact label="UF Goal / Dry Weight" value={`${prescription?.ufGoalL ?? session?.ufGoalL ?? '-'} L / ${prescription?.dryWeightKg ?? '-'} Kg`} />
        <DoctorHeaderFact label="Heparin" value={`${prescription?.totalHeparinDose ?? '-'} IU`} />
        <DoctorHeaderFact label="Erythropoietin" value={`${prescription?.erythropoietinName || '-'} ${prescription?.erythropoietinWeeklyDose ?? ''}`} />
      </div>
      <div className="mt-4 rounded-2xl bg-slate-50 p-3 text-sm text-slate-600">{prescription?.notes || 'لا توجد ملاحظات وصفة.'}</div>
    </Panel>
  )
}

function DoctorMonthlyEvaluationPanel({ evaluation, analytics }: { evaluation?: DoctorClinicalDashboard['monthlyEvaluation']; analytics: DoctorClinicalDashboard['analytics'] }) {
  return (
    <Panel>
      <h3 className="mb-4 text-lg font-black">التقييم الشهري والمؤشرات</h3>
      <div className="grid gap-3 sm:grid-cols-2">
        <DoctorHeaderFact label="جلسات آخر 30 يوم" value={`${analytics.sessionsLast30Days}`} />
        <DoctorHeaderFact label="الالتزام" value={`${analytics.adherencePercent}%`} />
        <DoctorHeaderFact label="متوسط UF" value={`${analytics.averageUf?.toFixed?.(2) ?? '-'} L`} />
        <DoctorHeaderFact label="متوسط الضغط" value={`${analytics.averageSystolicBp?.toFixed?.(0) ?? '-'} / ${analytics.averageDiastolicBp?.toFixed?.(0) ?? '-'}`} />
      </div>
      <div className="mt-4 grid gap-2 text-sm">
        <p className="rounded-2xl bg-slate-50 p-3"><b>General:</b> {evaluation?.generalExam || '-'}</p>
        <p className="rounded-2xl bg-slate-50 p-3"><b>Cardio / AVF:</b> {evaluation?.cardiovascularExam || '-'} / {evaluation?.avfExam || '-'}</p>
        <p className="rounded-2xl bg-slate-50 p-3"><b>Notes:</b> {evaluation?.doctorNotes || '-'}</p>
      </div>
    </Panel>
  )
}

function DoctorTimelinePanel({ items }: { items: DoctorClinicalDashboard['timeline'] }) {
  return (
    <Panel>
      <h3 className="mb-4 text-lg font-black">Medical Timeline</h3>
      <div className="max-h-[460px] space-y-3 overflow-y-auto pr-1">
        {items.map((item, index) => (
          <div key={index} className={`rounded-2xl border p-3 text-sm ${item.severity === 'critical' ? 'border-red-100 bg-red-50 text-red-800' : item.severity === 'warning' ? 'border-amber-100 bg-amber-50 text-amber-800' : 'border-slate-100 bg-white'}`}>
            <div className="flex justify-between gap-3"><b>{item.title}</b><span className="text-xs opacity-70">{item.eventAt}</span></div>
            <p className="mt-1 text-xs opacity-80">{item.eventType} - {item.details || '-'}</p>
          </div>
        ))}
        {!items.length && <p className="rounded-2xl bg-slate-50 p-5 text-sm text-slate-500">لا توجد أحداث سريرية.</p>}
      </div>
    </Panel>
  )
}
