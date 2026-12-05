import { Activity, CalendarClock, HeartPulse, MonitorCog, Pill, Plus, Stethoscope, Zap } from 'lucide-react'
import { useEffect, useState } from 'react'
import type { FormEvent } from 'react'
import { MiniMetric, Panel, PatientContextBar } from '../components/shared'
import { api } from '../lib/api'
import { formatCell, rowNumber, rowText, todayInput } from '../lib/shared'
import type { ApiRow, AuthState, PrescriptionForm, SessionDetailsResponse, SessionFormState, SessionListItem, SessionLookupData, SessionMedicationForm, SessionOperationsResponse, SessionReadingForm } from '../types'
import { askConfirm, askReason } from '../lib/dialogs'
import { columnLabel, valueLabel } from '../lib/labels'
import { MachineSelect, PatientPicker, SessionPicker } from '../components/Pickers'
import { SessionVitalsPanel } from '../components/SessionVitalsPanel'

const emptyPrescription: PrescriptionForm = {
  dialysisTimeMinutes: '',
  dialyzerType: '',
  needleSize: '',
  bfrMlMin: '',
  obwKg: '',
  ufGoalL: '',
  ufRateMlHour: '',
  dryWeightKg: '',
  totalHeparinDose: '',
  extracorporealDose: '',
  infusionDose: '',
  totalHeparinVolumeMl: '',
  erythropoietinName: '',
  erythropoietinWeeklyDose: '',
  erythropoietinTotalDoseIuKg: '',
  notes: '',
}

const emptyMedication: SessionMedicationForm = {
  medicationName: '',
  doseText: '',
  routeId: '',
  givenAt: '',
  notes: '',
  inventoryItemId: '',
  quantity: '',
}

const readingRows = ['Start', '1', '2', '3', 'End']

const emptySessionForm: SessionFormState = {
  patientId: '',
  treatmentGroupId: '',
  machineId: '',
  sessionDate: new Date().toISOString().slice(0, 10),
  plannedStartTime: '',
  shiftTypeId: '',
  responsibleDoctorId: '',
  responsibleNurseId: '',
  infectionTypeId: 1,
  weeklySessionCount: 3,
  scheduledDays: [],
  treatmentPlanText: '',
  sessionNotes: '',
  prescription: emptyPrescription,
  medications: [{ ...emptyMedication }],
  readings: readingRows.map((label, index) => ({
    readingHourNo: index === 0 ? 0 : index === 4 ? 99 : index,
    readingTime: '',
    bodyWeightKg: '',
    systolicBp: '',
    diastolicBp: '',
    bfrMlMin: '',
    vp: '',
    ufRateMlHour: '',
    temperatureC: '',
    pulse: '',
    spo2: '',
    comments: label,
  })),
}

// Daily attendance board: the single place to mark presence/absence, open sessions from the schedule,
// record complications and finish sessions. (Moved here from the operations center so it exists only once.)
function DailyAttendanceBoard({ auth, date, onSessionEdit }: { auth: AuthState; date: string; onSessionEdit: (id: number) => void }) {
  const [data, setData] = useState<{ rows: ApiRow[]; summary?: Record<string, number> } | null>(null)
  const [loading, setLoading] = useState(false)
  const [message, setMessage] = useState('')
  const [error, setError] = useState('')
  const [openSession, setOpenSession] = useState({ patientId: '', machineId: '' })
  const [complication, setComplication] = useState({ sessionId: '', complicationTypeId: '1', descriptionText: '' })
  const canManage = auth.permissions.includes('SESSION.MANAGE')

  const load = async () => {
    setLoading(true)
    try {
      setData(await api<{ rows: ApiRow[]; summary?: Record<string, number> }>(`/api/enterprise/sessions/today?date=${encodeURIComponent(date)}`, {}, auth.token))
    } finally {
      setLoading(false)
    }
  }

  useEffect(() => {
    // eslint-disable-next-line react-hooks/set-state-in-effect
    load().catch((err) => setError(err.message))
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [auth.token, date])

  const runAction = async (title: string, action: () => Promise<unknown>) => {
    setMessage('')
    setError('')
    try {
      await action()
      setMessage(title)
      await load()
    } catch (err) {
      setError(err instanceof Error ? err.message : 'تعذر تنفيذ العملية')
    }
  }

  const summary = data?.summary
  return (
    <div className="grid gap-5">
      {(message || error) && (
        <div className={`rounded-2xl px-4 py-3 text-sm font-bold ${error ? 'bg-red-50 text-red-700' : 'bg-emerald-50 text-emerald-700'}`}>{error || message}</div>
      )}
      {summary && (
        <div className="grid gap-3 md:grid-cols-3 xl:grid-cols-6">
          <MiniMetric label="المتوقع حضورهم" value={Number(summary.scheduled ?? 0)} />
          <MiniMetric label="بانتظار التحديد" value={Number(summary.pending ?? summary.inactive ?? 0)} />
          <MiniMetric label="حاضر" value={Number(summary.present ?? 0)} />
          <MiniMetric label="جلسات مفتوحة" value={Number(summary.open ?? 0)} />
          <MiniMetric label="منتهية" value={Number(summary.completed ?? 0)} />
          <MiniMetric label="غياب" value={Number(summary.absent ?? 0)} />
        </div>
      )}
      {loading && <p className="rounded-2xl bg-slate-50 p-4 text-center text-sm font-bold text-slate-500">جاري تحميل مرضى اليوم...</p>}
      <TodayPatientCards
        rows={(data?.rows ?? []) as ApiRow[]}
        onPresent={(patientId) => runAction('تم تسجيل حضور المريض وفتح جلسة اليوم', () => api('/api/enterprise/sessions/attendance', {
          method: 'POST',
          body: JSON.stringify({ patientId, sessionDate: date, attendanceCode: 'CHECKED_IN' }),
        }, auth.token))}
        onAbsent={(patientId, attendanceCode, note) => runAction('تم تسجيل الغياب لهذا اليوم', () => api('/api/enterprise/sessions/attendance', {
          method: 'POST',
          body: JSON.stringify({ patientId, sessionDate: date, attendanceCode, note }),
        }, auth.token))}
        onComplete={(sessionId) => runAction('تم إنهاء الجلسة وتحرير الجهاز، وأُرسلت للطبيب للاعتماد', () => api(`/api/sessions/${sessionId}/end`, {
          method: 'POST',
          body: JSON.stringify({ notes: 'إنهاء من شاشة مرضى اليوم' }),
        }, auth.token))}
        onOpen={onSessionEdit}
      />
      {canManage && (
        <details className="rounded-2xl border border-slate-200 bg-white p-4">
          <summary className="cursor-pointer text-sm font-black text-slate-700">إجراءات إضافية: فتح جلسة على جهاز محدد، تسجيل مضاعفة</summary>
          <div className="mt-4 grid gap-4 xl:grid-cols-2">
            <QuickOpenSessionForm form={openSession} setForm={setOpenSession} onSubmit={() => runAction('تم فتح جلسة من الجدول اليومي', () => api('/api/enterprise/sessions/from-schedule', { method: 'POST', body: JSON.stringify({ patientId: Number(openSession.patientId), machineId: openSession.machineId ? Number(openSession.machineId) : null, sessionDate: date }) }, auth.token))} />
            <QuickComplicationForm form={complication} setForm={setComplication} onSubmit={() => runAction('تم تسجيل مضاعفة الجلسة', () => api(`/api/enterprise/sessions/${complication.sessionId}/complications`, { method: 'POST', body: JSON.stringify({ complicationTypeId: Number(complication.complicationTypeId), descriptionText: complication.descriptionText, doctorNotified: true }) }, auth.token))} />
          </div>
        </details>
      )}
      {summary && (
        <div className="grid gap-3 rounded-2xl border border-slate-200 bg-slate-50 p-4 md:grid-cols-4">
          <p className="text-sm font-black text-slate-700 md:col-span-4">ملخص نهاية اليوم</p>
          <MiniMetric label="غير معتمدة" value={Number(summary.waitingApproval ?? 0)} />
          <MiniMetric label="أوامر صرف" value={Number(summary.issueVouchers ?? 0)} />
          <MiniMetric label="تحاليل مطلوبة" value={Number(summary.labOrders ?? 0)} />
          <MiniMetric label="تكلفة اليوم" value={Math.round(Number(summary.dayCost ?? 0))} />
        </div>
      )}
    </div>
  )
}

export function SessionsPage({ auth, initialDate, onAdd, onEdit }: { auth: AuthState; initialDate?: string; onAdd: () => void; onEdit: (id: number) => void }) {
  const [sessions, setSessions] = useState<SessionListItem[]>([])
  const [search, setSearch] = useState('')
  const [date, setDate] = useState(initialDate ?? todayInput())
  const [error, setError] = useState('')
  const [view, setView] = useState<'attendance' | 'files'>('attendance')
  const canManage = auth.permissions.includes('SESSION.MANAGE')

  const load = async () => {
    const params = new URLSearchParams()
    if (search) params.set('search', search)
    if (date) params.set('date', date)
    const suffix = params.toString() ? `?${params}` : ''
    const data = await api<SessionListItem[]>(`/api/sessions${suffix}`, {}, auth.token)
    setSessions(data)
  }

  useEffect(() => {
    // eslint-disable-next-line react-hooks/set-state-in-effect
    load().catch((err) => setError(err.message))
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [date])

  useEffect(() => {
    if (!initialDate) return
    setDate(initialDate)
  }, [initialDate])

  const cancelSession = async (id: number) => {
    if (!await askConfirm('هل تريد إلغاء الجلسة؟')) return
    await api(`/api/sessions/${id}`, { method: 'DELETE' }, auth.token)
    await load()
  }

  return (
    <Panel>
      <div className="flex flex-col gap-4 sm:flex-row sm:items-center sm:justify-between">
        <div className="flex gap-2 rounded-2xl bg-slate-100 p-1">
          <button type="button" onClick={() => setView('attendance')} className={`rounded-xl px-4 py-2 text-sm font-black ${view === 'attendance' ? 'bg-white text-sky-700 shadow' : 'text-slate-600'}`}>حضور اليوم</button>
          <button type="button" onClick={() => setView('files')} className={`rounded-xl px-4 py-2 text-sm font-black ${view === 'files' ? 'bg-white text-sky-700 shadow' : 'text-slate-600'}`}>ملفات الجلسات</button>
        </div>
        <div className="flex flex-wrap items-center gap-2">
          <input className="input w-44" type="date" value={date} onChange={(e) => setDate(e.target.value || todayInput())} />
          <button type="button" className="btn-secondary" onClick={() => setDate(todayInput())}>اليوم</button>
          {canManage && <button onClick={onAdd} className="btn-primary inline-flex items-center gap-2"><Plus className="h-4 w-4" />جلسة إضافية / طارئة</button>}
        </div>
      </div>
      {view === 'attendance' && <div className="mt-5"><DailyAttendanceBoard auth={auth} date={date} onSessionEdit={onEdit} /></div>}
      {view === 'files' && (<>
      <form className="mt-6 grid gap-2 md:grid-cols-[1fr_auto]" onSubmit={(event) => { event.preventDefault(); load().catch((err) => setError(err.message)) }}>
        <input className="input" value={search} onChange={(e) => setSearch(e.target.value)} placeholder="بحث بالمريض أو رقم الجلسة" />
        <button className="btn-secondary">بحث</button>
      </form>
      <p className="mt-2 text-xs font-bold text-slate-500">الافتراضي يعرض جلسات اليوم فقط. اختر تاريخًا محددًا لعرض جلسات ذلك اليوم دون عرض الشهر الحالي أو التالي.</p>
      {error && <div className="mt-4 rounded-2xl bg-red-50 p-3 text-sm font-bold text-red-700">{error}</div>}
      <div className="mt-5 overflow-x-auto rounded-2xl border border-slate-200 bg-white shadow-sm">
        <table className="medical-table min-w-[900px]"><thead><tr><th>الجلسة</th><th>المريض</th><th>التاريخ</th><th>الطبيب</th><th>العدوى</th><th>الأيام</th><th>الحالة</th><th>إجراءات</th></tr></thead>
          <tbody>{sessions.map((session) => <tr key={session.dialysisSessionId}><td className="font-black text-sky-800">{session.sessionNo}</td><td>{session.patientName}<small className="block text-slate-500">{session.medicalRecordNo}</small></td><td>{session.sessionDate} {session.plannedStartTime || ''}</td><td>{session.doctorName || '-'}</td><td>{session.infectionNameAr}</td><td>{session.scheduledDays || '-'}</td><td>{session.statusNameAr}</td><td><div className="flex gap-2"><button onClick={() => onEdit(session.dialysisSessionId)} className="rounded-xl bg-sky-50 px-3 py-2 text-xs font-black text-sky-700">تعديل</button>{canManage && <button onClick={() => cancelSession(session.dialysisSessionId)} className="rounded-xl bg-red-50 px-3 py-2 text-xs font-black text-red-700">حذف</button>}</div></td></tr>)}</tbody></table>
      </div>
      </>)}
    </Panel>
  )
}

export function SessionFormPage({ auth, sessionId, onBack, onLabRequest }: { auth: AuthState; sessionId: number | null; onBack: () => void; onLabRequest?: (sessionId: number) => void }) {
  const [lookups, setLookups] = useState<SessionLookupData | null>(null)
  const [form, setForm] = useState<SessionFormState>(emptySessionForm)
  const [sessionTab, setSessionTab] = useState<'operations' | 'general' | 'dialysis' | 'medications' | 'readings'>('operations')
  const [operations, setOperations] = useState<SessionOperationsResponse | null>(null)
  const [message, setMessage] = useState('')
  const [error, setError] = useState('')
  const days = ['السبت', 'الأحد', 'الاثنين', 'الثلاثاء', 'الأربعاء', 'الخميس', 'الجمعة']

  useEffect(() => {
    api<SessionLookupData>('/api/sessions/lookups', {}, auth.token).then(setLookups).catch((err) => setError(err.message))
    if (sessionId) api<SessionDetailsResponse>(`/api/sessions/${sessionId}`, {}, auth.token).then((data) => setForm(sessionDetailsToForm(data))).catch((err) => setError(err.message))
  }, [auth.token, sessionId])

  const loadOperations = async () => {
    if (!sessionId) {
      setOperations(null)
      return
    }
    setOperations(await api<SessionOperationsResponse>(`/api/sessions/${sessionId}/operations`, {}, auth.token))
  }

  useEffect(() => {
    loadOperations().catch((err) => setError(err.message))
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [auth.token, sessionId])

  const submit = async (event: FormEvent) => {
    event.preventDefault()
    setMessage('')
    setError('')
    const submitSummary = operations?.summary ?? {}
    const submitIsOpen = String(submitSummary.isOpen ?? '').toLowerCase() === 'true' || submitSummary.isOpen === true
    const submitIsLocked = String(submitSummary.isLocked ?? '').toLowerCase() === 'true' || submitSummary.isLocked === true
    if (sessionId && (!submitIsOpen || submitIsLocked)) return setError('لا يمكن حفظ تعديلات على جلسة غير مفتوحة أو جلسة تم اعتمادها وإقفالها.')
    if (!form.patientId) return setError('اختيار المريض مطلوب قبل حفظ ملف الجلسة.')
    if (!form.sessionDate) return setError('تاريخ الجلسة مطلوب قبل الحفظ.')
    if (sessionTab === 'dialysis' && form.prescription.ufGoalL !== '' && Number(form.prescription.ufGoalL) < 0) return setError('قيمة UF Goal لا يمكن أن تكون سالبة.')
    try {
      const body = JSON.stringify(normalizeSession(form))
      await api(sessionId ? `/api/sessions/${sessionId}` : '/api/sessions', { method: sessionId ? 'PUT' : 'POST', body }, auth.token)
      setMessage(sessionId ? 'تم تحديث ملف الجلسة' : 'تم إنشاء ملف الجلسة')
      if (sessionId) await loadOperations()
      if (!sessionId) setForm(emptySessionForm)
    } catch (err) { setError(err instanceof Error ? err.message : 'تعذر حفظ ملف الجلسة') }
  }

  const setPrescription = (patch: Partial<PrescriptionForm>) => setForm({ ...form, prescription: { ...form.prescription, ...patch } })
  const toggleDay = (day: string) => setForm({ ...form, scheduledDays: form.scheduledDays.includes(day) ? form.scheduledDays.filter((x) => x !== day) : [...form.scheduledDays, day] })
  const sessionSummary = operations?.summary ?? {}
  const isExistingSessionOpen = String(sessionSummary.isOpen ?? '').toLowerCase() === 'true' || sessionSummary.isOpen === true
  const isExistingSessionLocked = String(sessionSummary.isLocked ?? '').toLowerCase() === 'true' || sessionSummary.isLocked === true
  const canEditSessionFile = !sessionId || (isExistingSessionOpen && !isExistingSessionLocked)

  return (
    <form onSubmit={submit} className="grid gap-6">
      <PatientContextBar auth={auth} patientId={form.patientId} />
      <Panel><div className="mb-5 flex flex-col gap-4 lg:flex-row lg:items-center lg:justify-between"><div><p className="text-xs font-black text-sky-600">ملف جلسة الغسيل الكامل</p><h2 className="mt-1 text-2xl font-black text-slate-950">{sessionId ? 'متابعة وتعديل ملف الجلسة' : 'إنشاء ملف جلسة جديد'}</h2><p className="mt-2 max-w-3xl text-sm leading-7 text-slate-500">هذه الشاشة هي مركز العمل الكامل للجلسة: تشغيل الجلسة، بيانات الغسيل، الأدوية، التحاليل، القراءات الحيوية، المضاعفات، وسجل العمليات. الإدخال العلاجي مسموح فقط للجلسة المفتوحة.</p></div><button type="button" onClick={onBack} className="btn-secondary">رجوع</button></div>{message && <div className="mb-4 rounded-2xl bg-emerald-50 p-3 text-sm font-bold text-emerald-700">{message}</div>}{error && <div className="mb-4 rounded-2xl bg-red-50 p-3 text-sm font-bold text-red-700">{error}</div>}
        {sessionId && !canEditSessionFile && (
          <div className="mb-4 rounded-2xl border border-amber-200 bg-amber-50 p-4 text-sm font-bold leading-7 text-amber-800">
            الإدخال والتعديل متاحان فقط للجلسة المفتوحة. هذه الجلسة غير مفتوحة أو تم اعتمادها وإقفالها، لذلك ستبقى الحقول للقراءة فقط لمنع أي تعديل غير صحيح.
          </div>
        )}
        <div className="mb-5 flex gap-2 overflow-x-auto rounded-2xl bg-slate-100 p-2">
          {[
            ['operations', 'مركز التشغيل', MonitorCog],
            ['general', 'بيانات الجلسة', Stethoscope],
            ['dialysis', 'وصفة الغسيل', HeartPulse],
            ['medications', 'الأدوية والمستهلكات', Pill],
            ['readings', 'قراءات التمريض', Activity],
          ].map(([id, label, Icon]) => (
            <button key={String(id)} type="button" onClick={() => setSessionTab(id as typeof sessionTab)} className={`inline-flex shrink-0 items-center gap-2 rounded-xl px-4 py-2 text-sm font-black transition ${sessionTab === id ? 'bg-white text-sky-700 shadow-sm' : 'text-slate-500 hover:bg-white/60'}`}>
              <Icon className="h-4 w-4" />{String(label)}
            </button>
          ))}
        </div>
      </Panel>
      {sessionTab === 'operations' && (
        <SessionOperationsCenter
          auth={auth}
          sessionId={sessionId}
          lookups={lookups}
          operations={operations}
          onRefresh={loadOperations}
          onLabRequest={onLabRequest}
        />
      )}
        {sessionTab === 'general' && <fieldset disabled={!canEditSessionFile} className="contents">
        <Panel><div className="grid gap-4 md:grid-cols-3"><label className="field">المريض<select className="input" value={form.patientId} onChange={(e) => setForm({ ...form, patientId: Number(e.target.value) || '' })}><option value="">اختر المريض</option>{lookups?.patients.map((p) => <option key={p.id} value={p.id}>{p.name}</option>)}</select></label><label className="field">تاريخ الجلسة<input className="input" type="date" value={form.sessionDate} onChange={(e) => setForm({ ...form, sessionDate: e.target.value })} /></label><label className="field">وقت الجلسة<input className="input" type="time" value={form.plannedStartTime} onChange={(e) => setForm({ ...form, plannedStartTime: e.target.value })} /></label><label className="field">الطبيب المسؤول<select className="input" value={form.responsibleDoctorId} onChange={(e) => setForm({ ...form, responsibleDoctorId: Number(e.target.value) || '' })}><option value="">اختر الطبيب</option>{lookups?.doctors.map((d) => <option key={d.id} value={d.id}>{d.name}</option>)}</select></label><label className="field">نوع العدوى<select className="input" value={form.infectionTypeId} onChange={(e) => setForm({ ...form, infectionTypeId: Number(e.target.value) })}>{lookups?.infectionTypes.map((i) => <option key={i.id} value={i.id}>{i.name}</option>)}</select></label><label className="field">عدد الجلسات أسبوعيا<input className="input" type="number" min={1} value={form.weeklySessionCount} onChange={(e) => setForm({ ...form, weeklySessionCount: Number(e.target.value) || '' })} /></label></div>
        <div className="mt-4"><p className="mb-2 text-sm font-black text-slate-700">أيام الجلسات</p><div className="flex flex-wrap gap-2">{days.map((day) => <label key={day} className="rounded-2xl border border-slate-200 px-4 py-2 text-sm font-bold"><input className="ml-2" type="checkbox" checked={form.scheduledDays.includes(day)} onChange={() => toggleDay(day)} />{day}</label>)}</div></div><label className="field mt-4">الخطة العلاجية<textarea className="input min-h-24" value={form.treatmentPlanText} onChange={(e) => setForm({ ...form, treatmentPlanText: e.target.value })} /></label></Panel>
        <Panel><label className="field">المجموعة العلاجية<select className="input" value={form.treatmentGroupId} onChange={(e) => setForm({ ...form, treatmentGroupId: Number(e.target.value) || '' })}><option value="">اختياري - حسب ملف المريض</option>{lookups?.treatmentGroups.map((group) => <option key={group.id} value={group.id}>{group.name}</option>)}</select></label><label className="field mt-4">جهاز الغسيل<select className="input" value={form.machineId} onChange={(e) => setForm({ ...form, machineId: Number(e.target.value) || '' })}><option value="">اختر جهازًا شاغرًا</option>{lookups?.machines.map((machine) => <option key={machine.id} value={machine.id}>{machine.code} - {machine.name}</option>)}</select></label></Panel>
        </fieldset>}
      {sessionTab === 'dialysis' && <fieldset disabled={!canEditSessionFile} className="contents">
        <div className="mb-4 rounded-3xl border border-sky-200 bg-gradient-to-r from-sky-50 via-cyan-50 to-emerald-50 p-4 shadow-sm">
          <div className="flex items-center gap-2 mb-3">
            <div className="grid h-8 w-8 place-items-center rounded-xl bg-sky-600 text-white shadow-sm">
              <Zap className="h-4 w-4" />
            </div>
            <div>
              <b className="text-sm text-sky-950 font-black">قوالب الجلسات السريعة (ملء آلي ذكي بنقرة واحدة):</b>
              <p className="text-xs text-slate-500 font-bold">اختر نوع الجلسة لتعبئة المدة وتدفق الدم والمحلول ونوع الفلتر فوراً:</p>
            </div>
          </div>
          <div className="flex flex-wrap gap-2.5">
            <button
              type="button"
              onClick={() => {
                setPrescription({
                  dialysisTimeMinutes: 240,
                  bfrMlMin: 300,
                  dialyzerType: 'High-Flux FX80',
                  extracorporealDose: 2000,
                  infusionDose: 1000,
                  totalHeparinDose: 5000,
                  ufGoalL: 2.5,
                  ufRateMlHour: 625,
                });
                setMessage('تم تطبيق قالب الجلسة القياسية (4 ساعات - فلتر عالي النفاذية)');
              }}
              className="inline-flex items-center gap-2 rounded-2xl border-2 border-sky-300 bg-white px-3.5 py-2 text-xs font-black text-sky-800 shadow-sm transition hover:bg-sky-600 hover:text-white hover:border-sky-600 active:scale-95"
            >
              <Zap className="h-3.5 w-3.5 text-amber-500" />
              جلسة قياسية (4 ساعات - تدفق 300 - High Flux)
            </button>
            <button
              type="button"
              onClick={() => {
                setPrescription({
                  dialysisTimeMinutes: 180,
                  bfrMlMin: 220,
                  dialyzerType: 'Low-Flux F6',
                  extracorporealDose: 1000,
                  infusionDose: 500,
                  totalHeparinDose: 2500,
                  ufGoalL: 1.5,
                  ufRateMlHour: 500,
                });
                setMessage('تم تطبيق قالب مرضى القلب والمسنين (3 ساعات - سحب سوائل هادئ)');
              }}
              className="inline-flex items-center gap-2 rounded-2xl border-2 border-amber-300 bg-white px-3.5 py-2 text-xs font-black text-amber-900 shadow-sm transition hover:bg-amber-600 hover:text-white hover:border-amber-600 active:scale-95"
            >
              <Zap className="h-3.5 w-3.5 text-amber-500" />
              جلسة مرضى القلب/المسنين (3 ساعات - تدفق 220 - سحب هادئ)
            </button>
            <button
              type="button"
              onClick={() => {
                setPrescription({
                  dialysisTimeMinutes: 120,
                  bfrMlMin: 180,
                  dialyzerType: 'Low-Flux F5',
                  extracorporealDose: 1000,
                  infusionDose: 250,
                  totalHeparinDose: 1500,
                  ufGoalL: 1.0,
                  ufRateMlHour: 500,
                });
                setMessage('تم تطبيق قالب الجلسة الأولى أو الطوارئ (ساعتان - تدفق منخفض)');
              }}
              className="inline-flex items-center gap-2 rounded-2xl border-2 border-emerald-300 bg-white px-3.5 py-2 text-xs font-black text-emerald-900 shadow-sm transition hover:bg-emerald-600 hover:text-white hover:border-emerald-600 active:scale-95"
            >
              <Zap className="h-3.5 w-3.5 text-amber-500" />
              جلسة أولى/طوارئ (ساعتان - تدفق 180)
            </button>
          </div>
        </div>
        <Panel><h3 className="mb-4 text-lg font-black">وصفة الغسيل والهيبارين</h3><div className="grid gap-4 md:grid-cols-4"><input className="input" placeholder="Dialysis time" type="number" value={form.prescription.dialysisTimeMinutes} onChange={(e) => setPrescription({ dialysisTimeMinutes: Number(e.target.value) || '' })} /><input className="input" placeholder="Dialyzer" value={form.prescription.dialyzerType} onChange={(e) => setPrescription({ dialyzerType: e.target.value })} /><input className="input" placeholder="Needle" value={form.prescription.needleSize} onChange={(e) => setPrescription({ needleSize: e.target.value })} /><input className="input" placeholder="BFR" type="number" value={form.prescription.bfrMlMin} onChange={(e) => setPrescription({ bfrMlMin: Number(e.target.value) || '' })} /><input className="input" placeholder="OBW Kg" type="number" value={form.prescription.obwKg} onChange={(e) => setPrescription({ obwKg: Number(e.target.value) || '' })} /><input className="input" placeholder="UF Goal" type="number" value={form.prescription.ufGoalL} onChange={(e) => setPrescription({ ufGoalL: Number(e.target.value) || '' })} /><input className="input" placeholder="UF Rate" type="number" value={form.prescription.ufRateMlHour} onChange={(e) => setPrescription({ ufRateMlHour: Number(e.target.value) || '' })} /><input className="input" placeholder="Total Heparin" type="number" value={form.prescription.totalHeparinDose} onChange={(e) => setPrescription({ totalHeparinDose: Number(e.target.value) || '' })} /></div></Panel></fieldset>}
      {sessionTab === 'medications' && <fieldset disabled={!canEditSessionFile} className="contents"><Panel><div className="mb-4 flex items-center justify-between"><h3 className="text-lg font-black">الأدوية والمستهلكات أثناء الجلسة</h3><button type="button" className="btn-secondary" disabled={!canEditSessionFile} onClick={() => setForm({ ...form, medications: [...form.medications, { ...emptyMedication }] })}>إضافة صنف</button></div><div className="grid gap-3">{form.medications.map((med, index) => <div key={index} className="grid gap-2 md:grid-cols-7"><input className="input" placeholder="اسم الدواء/المستهلك" value={med.medicationName} onChange={(e) => updateMedication(form, setForm, index, { medicationName: e.target.value })} /><select className="input" value={med.inventoryItemId} onChange={(e) => updateMedication(form, setForm, index, { inventoryItemId: Number(e.target.value) || '' })}><option value="">الصنف من المخزون</option>{lookups?.inventoryItems.map((item) => <option key={item.id} value={item.id}>{item.name}</option>)}</select><input className="input" type="number" min={0} step="0.001" placeholder="الكمية" value={med.quantity} onChange={(e) => updateMedication(form, setForm, index, { quantity: Number(e.target.value) || '' })} /><input className="input" placeholder="الجرعة" value={med.doseText} onChange={(e) => updateMedication(form, setForm, index, { doseText: e.target.value })} /><select className="input" value={med.routeId} onChange={(e) => updateMedication(form, setForm, index, { routeId: Number(e.target.value) || '' })}><option value="">Route</option>{lookups?.medicationRoutes.map((r) => <option key={r.id} value={r.id}>{r.name}</option>)}</select><input className="input" type="time" value={med.givenAt} onChange={(e) => updateMedication(form, setForm, index, { givenAt: e.target.value })} /><input className="input" placeholder="ملاحظات" value={med.notes} onChange={(e) => updateMedication(form, setForm, index, { notes: e.target.value })} /></div>)}</div></Panel></fieldset>}
      {sessionTab === 'readings' && <fieldset disabled={!canEditSessionFile} className="contents"><Panel><h3 className="mb-4 text-lg font-black">متابعة الجلسة والبيانات الحيوية</h3><div className="overflow-x-auto"><table className="medical-table min-w-[980px]"><thead><tr><th>Time</th><th>B.W.</th><th>B.P.</th><th>BFR</th><th>V.P.</th><th>UF Rate</th><th>Comments</th></tr></thead><tbody>{form.readings.map((row, index) => <tr key={index}><td><input className="input" type="time" value={row.readingTime} onChange={(e) => updateReading(form, setForm, index, { readingTime: e.target.value })} /></td><td><input className="input" type="number" value={row.bodyWeightKg} onChange={(e) => updateReading(form, setForm, index, { bodyWeightKg: Number(e.target.value) || '' })} /></td><td><div className="flex gap-1"><input className="input" placeholder="SYS" type="number" value={row.systolicBp} onChange={(e) => updateReading(form, setForm, index, { systolicBp: Number(e.target.value) || '' })} /><input className="input" placeholder="DIA" type="number" value={row.diastolicBp} onChange={(e) => updateReading(form, setForm, index, { diastolicBp: Number(e.target.value) || '' })} /></div></td><td><input className="input" type="number" value={row.bfrMlMin} onChange={(e) => updateReading(form, setForm, index, { bfrMlMin: Number(e.target.value) || '' })} /></td><td><input className="input" type="number" value={row.vp} onChange={(e) => updateReading(form, setForm, index, { vp: Number(e.target.value) || '' })} /></td><td><input className="input" type="number" value={row.ufRateMlHour} onChange={(e) => updateReading(form, setForm, index, { ufRateMlHour: Number(e.target.value) || '' })} /></td><td><input className="input" value={row.comments} onChange={(e) => updateReading(form, setForm, index, { comments: e.target.value })} /></td></tr>)}</tbody></table></div></Panel></fieldset>}
      <div className="sticky bottom-4 z-20 flex flex-col gap-3 rounded-[1.35rem] border border-white/80 bg-white/95 p-3 shadow-2xl shadow-slate-300/50 backdrop-blur sm:flex-row sm:items-center sm:justify-between">
        <div className="text-sm font-bold text-slate-600">
          احفظ التغييرات بعد أي تعديل. الجلسة المعتمدة لا تقبل تعديلًا علاجيًا إلا بصلاحية إدارية.
        </div>
        <button className="btn-primary w-full px-8 sm:w-fit disabled:cursor-not-allowed disabled:opacity-50" disabled={!canEditSessionFile}>حفظ ملف الجلسة</button>
      </div>
    </form>
  )
}

function SessionOperationsCenter({
  auth,
  sessionId,
  lookups,
  operations,
  onRefresh,
  onLabRequest,
}: {
  auth: AuthState
  sessionId: number | null
  lookups: SessionLookupData | null
  operations: SessionOperationsResponse | null
  onRefresh: () => Promise<void>
  onLabRequest?: (sessionId: number) => void
}) {
  const [issueForm, setIssueForm] = useState({ inventoryItemId: '' as number | '', quantity: '' as number | '', doseText: '', notes: '' })
  const [issueBusy, setIssueBusy] = useState(false)
  const [transitionBusy, setTransitionBusy] = useState(false)
  const [issueMessage, setIssueMessage] = useState('')
  const [issueError, setIssueError] = useState('')

  // This section sits inside the session form, so it must not be a <form>: a nested form's submit event
  // bubbles up and would also save the whole session file. It is a plain section with its own button.
  const submitDirectIssue = async () => {
    if (!sessionId || issueBusy) return
    setIssueMessage('')
    setIssueError('')
    if (!issueForm.inventoryItemId || !issueForm.quantity || Number(issueForm.quantity) <= 0) {
      setIssueError('اختر الصنف وأدخل كمية صحيحة قبل اعتماد الصرف.')
      return
    }
    setIssueBusy(true)
    try {
      await api(`/api/enterprise/sessions/${sessionId}/direct-issue`, {
        method: 'POST',
        body: JSON.stringify({
          inventoryLocationId: null,
          notes: issueForm.notes || null,
          items: [{
            inventoryItemId: Number(issueForm.inventoryItemId),
            quantity: Number(issueForm.quantity),
            unitId: null,
            doseText: issueForm.doseText || null,
            notes: issueForm.notes || null,
          }],
        }),
      }, auth.token)
      setIssueMessage('تم الصرف والخصم من المخزون وتحديث تكلفة الجلسة.')
      setIssueForm({ inventoryItemId: '', quantity: '', doseText: '', notes: '' })
      await onRefresh()
    } catch (err) {
      setIssueError(err instanceof Error ? err.message : 'تعذر تنفيذ الصرف من الجلسة')
    } finally {
      setIssueBusy(false)
    }
  }

  if (!sessionId) {
    return (
      <Panel>
        <h3 className="text-lg font-black">مركز تشغيل الجلسة</h3>
        <p className="mt-3 rounded-2xl bg-slate-50 p-4 text-sm font-bold text-slate-500">احفظ الجلسة أولًا حتى يتم تفعيل مركز التشغيل وربط التحاليل والصرف والمضاعفات بها.</p>
      </Panel>
    )
  }
  const summary = operations?.summary ?? {}
  const isOpen = String(summary.isOpen ?? '').toLowerCase() === 'true' || summary.isOpen === true
  const isLocked = String(summary.isLocked ?? '').toLowerCase() === 'true' || summary.isLocked === true
  const canDirectIssue = auth.permissions.includes('INVENTORY.ISSUES') || auth.permissions.includes('SESSION.MANAGE')
  const statusCode = rowText(summary, 'statusCode').toUpperCase()
  const canEnd = ['SESSION.MANAGE', 'SESSION.MONITOR', 'SESSION.NURSING'].some((code) => auth.permissions.includes(code))
  const canApprove = auth.permissions.includes('SESSION.APPROVE')
  // One call per state change; the server (SessionLifecycle) enforces the same rules for every screen.
  const transition = async (kind: 'end' | 'approve' | 'reopen' | 'emergency-stop') => {
    const prompts = { end: 'إنهاء الجلسة؟ سيُحرَّر الجهاز وتُقفل القراءات، وتنتظر اعتماد الطبيب.', approve: 'اعتماد الجلسة؟ ستُقفل للقراءة فقط وتُحتسب تكلفتها.', reopen: '', 'emergency-stop': '' }
    let body: Record<string, string> = {}
    if (kind === 'reopen') {
      const reason = (await askReason('سبب الرجوع عن الاعتماد (إلزامي):', { title: 'الرجوع عن الاعتماد', minLength: 5 }))?.trim()
      if (!reason) return
      body = { reason }
    } else if (kind === 'emergency-stop') {
      const reason = (await askReason('سبب الإيقاف الطارئ (مثل: هبوط حاد في الضغط، تشنج، نزيف في الوصلة):', { title: 'إيقاف طارئ', confirmLabel: 'إيقاف الجلسة الآن', minLength: 5 }))?.trim()
      if (!reason) return
      body = { reason }
    } else if (!await askConfirm(prompts[kind])) return
    setTransitionBusy(true)
    setIssueMessage('')
    setIssueError('')
    try {
      await api(`/api/sessions/${sessionId}/${kind}`, { method: 'POST', body: JSON.stringify(body) }, auth.token)
      setIssueMessage(kind === 'end' ? 'تم إنهاء الجلسة وإرسالها للطبيب.' : kind === 'approve' ? 'تم اعتماد الجلسة وقفلها.' : kind === 'emergency-stop' ? 'تم إيقاف الجلسة طارئًا وإبلاغ الطبيب.' : 'تم الرجوع عن الاعتماد. صحّح ثم اعتمد مجددًا.')
      await onRefresh()
    } catch (err) {
      setIssueError(err instanceof Error ? err.message : 'تعذر تنفيذ العملية')
    } finally {
      setTransitionBusy(false)
    }
  }
  return (
    <div className="grid gap-5">
      <Panel>
        <div className="flex flex-col gap-4 lg:flex-row lg:items-center lg:justify-between">
          <div>
            <h3 className="text-lg font-black">مركز تشغيل الجلسة</h3>
            <p className="mt-1 text-sm font-bold text-slate-500">
              {rowText(summary, 'sessionNo')} - {rowText(summary, 'patientName')} - {rowText(summary, 'statusNameAr')}
            </p>
          </div>
          <div className="flex flex-wrap gap-2">
            <button type="button" className="btn-secondary" onClick={() => onRefresh()}>تحديث</button>
            <button type="button" className="btn-primary" disabled={!isOpen || !onLabRequest} onClick={() => onLabRequest?.(sessionId)}>طلب تحاليل لهذه الجلسة</button>
            {statusCode === 'OPEN' && canEnd && <button type="button" className="btn-secondary" disabled={transitionBusy} onClick={() => transition('end')}>إنهاء الجلسة وإرسالها للطبيب</button>}
            {statusCode === 'OPEN' && (canEnd || canApprove) && <button type="button" className="rounded-2xl bg-rose-600 px-4 py-2 text-sm font-black text-white shadow-sm hover:bg-rose-700 disabled:opacity-50" disabled={transitionBusy} onClick={() => transition('emergency-stop')}>إيقاف طارئ</button>}
            {(statusCode === 'OPEN' || statusCode === 'WAITING_DOCTOR_APPROVAL' || statusCode === 'EMERGENCY_STOP') && canApprove && <button type="button" className="btn-primary" disabled={transitionBusy} onClick={() => transition('approve')}>اعتماد الجلسة</button>}
            {statusCode === 'APPROVED' && canApprove && <button type="button" className="btn-secondary" disabled={transitionBusy} onClick={() => transition('reopen')}>الرجوع عن الاعتماد</button>}
          </div>
        </div>
        <div className="mt-5 grid gap-3 md:grid-cols-4">
          <SessionOpMetric label="الحالة" value={rowText(summary, 'statusNameAr') || '-'} tone={isOpen ? 'emerald' : isLocked ? 'slate' : 'amber'} />
          <SessionOpMetric label="الجهاز" value={rowText(summary, 'machineCode', 'machineName') || '-'} />
          <SessionOpMetric label="التكلفة" value={rowText(summary, 'totalSessionCost') || '0'} />
          <SessionOpMetric label="القفل" value={isLocked ? 'مقفلة للقراءة فقط' : 'قابلة للعمل'} tone={isLocked ? 'rose' : 'emerald'} />
        </div>
        <div className="mt-4">
          <WorkflowGuardrails isOpen={isOpen} isLocked={isLocked} />
        </div>
      </Panel>
      <SessionVitalsPanel auth={auth} sessionId={sessionId} summary={summary} editable={['OPEN', 'WAITING_DOCTOR_APPROVAL', 'EMERGENCY_STOP'].includes(statusCode) && (canEnd || canApprove)} onSaved={onRefresh} />
      <Panel>
        <div className="flex flex-col gap-2 md:flex-row md:items-center md:justify-between">
          <div>
            <h4 className="font-black">صرف أدوية ومستهلكات من الجلسة</h4>
            <p className="mt-1 text-sm font-bold text-slate-500">يصرف النظام من أقرب تشغيلة انتهاءً FEFO، ويخصم الرصيد، ويربط التكلفة بهذه الجلسة وملف المريض.</p>
          </div>
          <span className={`rounded-full px-3 py-1 text-xs font-black ${isOpen && canDirectIssue ? 'bg-emerald-50 text-emerald-700' : 'bg-rose-50 text-rose-700'}`}>
            {isOpen ? (canDirectIssue ? 'متاح للصرف' : 'لا توجد صلاحية صرف') : 'الصرف متاح للجلسة المفتوحة فقط'}
          </span>
        </div>
        {issueMessage && <div className="mt-4 rounded-2xl bg-emerald-50 p-3 text-sm font-bold text-emerald-700">{issueMessage}</div>}
        {issueError && <div className="mt-4 rounded-2xl bg-red-50 p-3 text-sm font-bold text-red-700">{issueError}</div>}
        <div
          role="group"
          aria-label="صرف أدوية ومستهلكات من الجلسة"
          className="mt-5 grid gap-3 lg:grid-cols-[1.4fr_.7fr_.9fr_1fr_auto]"
          onKeyDown={(event) => {
            // Enter in these fields runs the issue only; it must never submit the session form around it.
            if (event.key === 'Enter' && (event.target as HTMLElement).tagName === 'INPUT') {
              event.preventDefault()
              event.stopPropagation()
              submitDirectIssue().catch(() => undefined)
            }
          }}
        >
          <select className="input" value={issueForm.inventoryItemId} disabled={!isOpen || !canDirectIssue || issueBusy} onChange={(e) => setIssueForm({ ...issueForm, inventoryItemId: Number(e.target.value) || '' })}>
            <option value="">اختر الدواء أو المستهلك</option>
            {lookups?.inventoryItems.map((item) => <option key={item.id} value={item.id}>{item.name}</option>)}
          </select>
          <input className="input" type="number" min={0.001} step="0.001" placeholder="الكمية" value={issueForm.quantity} disabled={!isOpen || !canDirectIssue || issueBusy} onChange={(e) => setIssueForm({ ...issueForm, quantity: Number(e.target.value) || '' })} />
          <input className="input" placeholder="الجرعة / الاستخدام" value={issueForm.doseText} disabled={!isOpen || !canDirectIssue || issueBusy} onChange={(e) => setIssueForm({ ...issueForm, doseText: e.target.value })} />
          <input className="input" placeholder="ملاحظات الصرف" value={issueForm.notes} disabled={!isOpen || !canDirectIssue || issueBusy} onChange={(e) => setIssueForm({ ...issueForm, notes: e.target.value })} />
          <button type="button" className="btn-primary whitespace-nowrap" disabled={!isOpen || !canDirectIssue || issueBusy} onClick={() => { submitDirectIssue().catch(() => undefined) }}>{issueBusy ? 'جار الصرف...' : 'اعتماد الصرف'}</button>
        </div>
      </Panel>
      <div className="grid gap-5 xl:grid-cols-2">
        <SessionMiniTable title="القراءات الساعية" rows={operations?.readings ?? []} keys={['readingHourNo', 'readingTime', 'systolicBP', 'diastolicBP', 'pulse', 'spo2', 'comments']} />
        <SessionMiniTable title="طلبات التحاليل" rows={operations?.labOrders ?? []} keys={['labOrderNo', 'orderedAt', 'orderStatus', 'priorityCode', 'testCount', 'criticalCount']} />
        <SessionMiniTable title="الأدوية والمستهلكات المصروفة" rows={operations?.issues ?? []} keys={['issueVoucherNo', 'issueTypeCode', 'issueStatus', 'itemCount', 'totalCost']} />
        <SessionMiniTable title="قرارات وأوامر الطبيب" rows={operations?.doctorActions ?? []} keys={['createdAt', 'decisionType', 'decisionText', 'doctorName', 'radiologyOrderNo', 'radiologyStatus']} />
        <SessionMiniTable title="المضاعفات والأحداث السريرية" rows={operations?.complications ?? []} keys={['occurredAt', 'complicationNameAr', 'severityNameAr', 'descriptionText', 'actionTaken']} />
      </div>
      <SessionMiniTable title="سجل عمليات الجلسة Audit" rows={operations?.events ?? []} keys={['createdAt', 'actionName', 'entityName', 'operationType', 'notes']} />
    </div>
  )
}

function SessionOpMetric({ label, value, tone = 'sky' }: { label: string; value: string; tone?: 'sky' | 'emerald' | 'amber' | 'rose' | 'slate' }) {
  const tones = {
    sky: 'bg-sky-50 text-sky-800',
    emerald: 'bg-emerald-50 text-emerald-800',
    amber: 'bg-amber-50 text-amber-800',
    rose: 'bg-rose-50 text-rose-800',
    slate: 'bg-slate-50 text-slate-700',
  }
  return <div className={`rounded-2xl p-4 ${tones[tone]}`}><p className="text-[11px] font-black opacity-70">{label}</p><b className="mt-2 block text-base">{value}</b></div>
}

function WorkflowGuardrails({ isOpen, isLocked }: { isOpen: boolean; isLocked: boolean }) {
  const items = [
    { label: 'لا يتم إدخال بيانات طبية إلا على جلسة مفتوحة', ok: isOpen },
    { label: 'بعد الاعتماد يصبح الملف للقراءة فقط', ok: !isLocked },
    { label: 'الصرف والتحميل على التكلفة مرتبطان برقم الجلسة', ok: isOpen },
    { label: 'التحاليل والقراءات تظهر تلقائيًا في Timeline المريض', ok: true },
  ]
  return (
    <div className="grid gap-2 md:grid-cols-2 xl:grid-cols-4">
      {items.map((item) => (
        <div key={item.label} className={`rounded-2xl border p-3 text-sm font-black ${item.ok ? 'border-emerald-100 bg-emerald-50 text-emerald-800' : 'border-amber-100 bg-amber-50 text-amber-800'}`}>
          {item.label}
        </div>
      ))}
    </div>
  )
}

function SessionMiniTable({ title, rows, keys }: { title: string; rows: ApiRow[]; keys: string[] }) {
  return (
    <Panel>
      <div className="mb-3 flex items-center justify-between">
        <h4 className="font-black">{title}</h4>
        <span className="rounded-full bg-slate-100 px-3 py-1 text-xs font-black text-slate-600">{rows.length}</span>
      </div>
      {!rows.length ? (
        <p className="rounded-2xl bg-slate-50 p-4 text-center text-sm font-bold text-slate-500">لا توجد بيانات</p>
      ) : (
        <div className="overflow-auto">
          <table className="medical-table min-w-[720px]">
            <thead><tr>{keys.map((key) => <th key={key}>{columnLabel(key)}</th>)}</tr></thead>
            <tbody>
              {rows.slice(0, 12).map((row, index) => (
                <tr key={index}>{keys.map((key) => <td key={key}>{formatCell(valueLabel(row[key]))}</td>)}</tr>
              ))}
            </tbody>
          </table>
        </div>
      )}
    </Panel>
  )
}

function updateMedication(form: SessionFormState, setForm: (form: SessionFormState) => void, index: number, patch: Partial<SessionMedicationForm>) { setForm({ ...form, medications: form.medications.map((item, i) => (i === index ? { ...item, ...patch } : item)) }) }

function updateReading(form: SessionFormState, setForm: (form: SessionFormState) => void, index: number, patch: Partial<SessionReadingForm>) { setForm({ ...form, readings: form.readings.map((item, i) => (i === index ? { ...item, ...patch } : item)) }) }

function sessionDetailsToForm(data: SessionDetailsResponse): SessionFormState { return { ...emptySessionForm, patientId: data.patientId, treatmentGroupId: data.treatmentGroupId ?? '', machineId: data.machineId ?? '', sessionDate: data.sessionDate?.slice(0, 10) ?? emptySessionForm.sessionDate, plannedStartTime: data.plannedStartTime ?? '', shiftTypeId: data.shiftTypeId ?? '', responsibleDoctorId: data.responsibleDoctorId ?? '', responsibleNurseId: data.responsibleNurseId ?? '', infectionTypeId: data.infectionTypeId, weeklySessionCount: data.weeklySessionCount ?? '', scheduledDays: data.scheduledDays ? data.scheduledDays.split(',').filter(Boolean) : [], treatmentPlanText: data.treatmentPlanText ?? '', sessionNotes: data.sessionNotes ?? '', prescription: { ...emptyPrescription, ...(data.prescription ?? {}) } as PrescriptionForm, medications: data.medications?.length ? data.medications.map((m) => ({ ...emptyMedication, ...m } as SessionMedicationForm)) : [{ ...emptyMedication }], readings: data.readings?.length ? data.readings.map((r) => ({ ...emptySessionForm.readings[0], ...r } as SessionReadingForm)) : emptySessionForm.readings } }

function normalizeSession(form: SessionFormState) { const cleanNumber = (value: number | '') => value === '' ? null : value; return { ...form, patientId: cleanNumber(form.patientId), treatmentGroupId: cleanNumber(form.treatmentGroupId), machineId: cleanNumber(form.machineId), shiftTypeId: cleanNumber(form.shiftTypeId), responsibleDoctorId: cleanNumber(form.responsibleDoctorId), responsibleNurseId: cleanNumber(form.responsibleNurseId), weeklySessionCount: cleanNumber(form.weeklySessionCount), scheduledDays: form.scheduledDays.join(','), prescription: Object.fromEntries(Object.entries(form.prescription).map(([key, value]) => [key, value === '' ? null : value])), medications: form.medications.map((med) => Object.fromEntries(Object.entries(med).map(([key, value]) => [key, value === '' ? null : value]))), readings: form.readings.map((row) => Object.fromEntries(Object.entries(row).map(([key, value]) => [key, value === '' ? null : value]))) } }

function QuickOpenSessionForm({ form, setForm, onSubmit }: { form: { patientId: string; machineId: string }; setForm: (value: { patientId: string; machineId: string }) => void; onSubmit: () => void }) {
  return (
    <div className="rounded-2xl border border-emerald-100 bg-emerald-50 p-4">
      <h4 className="mb-3 font-black">تسجيل حاضر وفتح جلسة فعلية</h4>
      <div className="grid gap-2 sm:grid-cols-[1fr_1fr_auto]">
        <PatientPicker value={form.patientId} onChange={(id) => setForm({ ...form, patientId: id })} />
        <MachineSelect value={form.machineId} onChange={(id) => setForm({ ...form, machineId: id })} />
        <button className="btn-primary" onClick={onSubmit}>فتح</button>
      </div>
    </div>
  )
}

function QuickComplicationForm({ form, setForm, onSubmit }: { form: { sessionId: string; complicationTypeId: string; descriptionText: string }; setForm: (value: { sessionId: string; complicationTypeId: string; descriptionText: string }) => void; onSubmit: () => void }) {
  return (
    <div className="rounded-2xl border border-rose-100 bg-rose-50 p-4">
      <h4 className="mb-3 font-black">تسجيل مضاعفة جلسة</h4>
      <div className="grid gap-2 md:grid-cols-[1fr_1fr_2fr_auto]">
        <SessionPicker value={form.sessionId} onChange={(id) => setForm({ ...form, sessionId: id })} />
        <select className="input" value={form.complicationTypeId} onChange={(event) => setForm({ ...form, complicationTypeId: event.target.value })}>
          <option value="1">هبوط ضغط</option>
          <option value="2">تشنجات</option>
          <option value="3">نزيف</option>
          <option value="4">ضيق تنفس</option>
          <option value="5">توقف الجلسة</option>
          <option value="6">تدخل طارئ</option>
        </select>
        <input className="input" value={form.descriptionText} onChange={(event) => setForm({ ...form, descriptionText: event.target.value })} placeholder="الوصف والإجراء" />
        <button className="btn-primary" onClick={onSubmit}>تسجيل</button>
      </div>
    </div>
  )
}

function TodayPatientCards({
  rows,
  onPresent,
  onAbsent,
  onComplete,
  onOpen,
}: {
  rows: ApiRow[]
  onPresent: (patientId: number) => void
  onAbsent: (patientId: number, attendanceCode: 'ABSENT_EXCUSED' | 'ABSENT_UNEXCUSED', note: string) => void
  onComplete: (sessionId: number) => void
  onOpen: (sessionId: number) => void
}) {
  const [filter, setFilter] = useState<'all' | 'pending' | 'open' | 'completed' | 'absent'>('all')
  const [search, setSearch] = useState('')
  const classify = (row: ApiRow): 'pending' | 'open' | 'completed' | 'absent' => {
    const status = rowText(row, 'attendanceStatus', 'sessionStatus')
    const attendanceCode = rowText(row, 'attendanceStatusCode', 'dailyAttendanceStatusCode').toUpperCase()
    const sessionStatusCode = rowText(row, 'sessionStatusCode').toUpperCase()
    if (attendanceCode.startsWith('ABSENT') || sessionStatusCode === 'ABSENT' || status.includes('غائب')) return 'absent'
    if (sessionStatusCode === 'APPROVED' || sessionStatusCode === 'COMPLETED' || attendanceCode === 'COMPLETED' || status.includes('منته')) return 'completed'
    if (sessionStatusCode === 'OPEN' || status.includes('مفتوحة') || attendanceCode === 'PRESENT') return 'open'
    return 'pending'
  }
  const filteredRows = rows.filter((row) => {
    const haystack = [
      rowText(row, 'patientName', 'fullNameAr'),
      rowText(row, 'medicalRecordNo'),
      rowText(row, 'groupNameAr', 'groupCode'),
      rowText(row, 'doctorName'),
      rowText(row, 'shiftNameAr'),
    ].join(' ').toLowerCase()
    return (filter === 'all' || classify(row) === filter) && haystack.includes(search.trim().toLowerCase())
  })
  const counters = {
    pending: rows.filter((row) => classify(row) === 'pending').length,
    open: rows.filter((row) => classify(row) === 'open').length,
    completed: rows.filter((row) => classify(row) === 'completed').length,
    absent: rows.filter((row) => classify(row) === 'absent').length,
  }
  if (!rows.length) {
    return (
      <div className="rounded-[1.35rem] border border-dashed border-slate-300 bg-white/70 p-8 text-center">
        <CalendarClock className="mx-auto h-9 w-9 text-slate-400" />
        <p className="mt-3 text-sm font-black text-slate-500">لا توجد حالات مجدولة لهذا اليوم حسب المجموعات العلاجية.</p>
      </div>
    )
  }
  return (
    <div className="grid gap-4">
      <div className="sticky top-3 z-10 rounded-[1.35rem] border border-white/80 bg-white/95 p-4 shadow-lg shadow-slate-200/60 backdrop-blur">
        <div className="flex flex-col gap-3 xl:flex-row xl:items-center xl:justify-between">
          <div>
            <h4 className="text-lg font-black text-slate-950">مركز تشغيل مرضى اليوم</h4>
            <p className="mt-1 text-sm font-bold text-slate-500">ابحث، صفّ حسب الحالة، ثم نفذ الحضور أو الغياب أو متابعة الجلسة من نفس المكان.</p>
          </div>
          <input className="input max-w-xl" value={search} onChange={(event) => setSearch(event.target.value)} placeholder="بحث سريع: اسم المريض، رقم الملف، المجموعة، الطبيب، الوردية" />
        </div>
        <div className="mt-4 grid gap-2 sm:grid-cols-5">
          {[
            ['all', 'الكل', rows.length],
            ['pending', 'بانتظار التحديد', counters.pending],
            ['open', 'مفتوحة', counters.open],
            ['completed', 'منتهية', counters.completed],
            ['absent', 'غياب', counters.absent],
          ].map(([id, label, count]) => (
            <button key={String(id)} type="button" onClick={() => setFilter(id as typeof filter)} className={`rounded-2xl border px-4 py-3 text-right transition ${filter === id ? 'border-sky-300 bg-sky-50 text-sky-800 shadow-sm' : 'border-slate-100 bg-slate-50 text-slate-600 hover:bg-white'}`}>
              <span className="block text-xs font-black">{String(label)}</span>
              <b className="mt-1 block text-2xl">{Number(count)}</b>
            </button>
          ))}
        </div>
      </div>
      {!filteredRows.length && <div className="rounded-2xl border border-dashed border-slate-200 bg-white p-6 text-center text-sm font-bold text-slate-500">لا توجد نتائج مطابقة للبحث أو الفلتر الحالي.</div>}
      <div className="grid gap-4 md:grid-cols-2 2xl:grid-cols-3">
      {filteredRows.map((row, index) => {
        const patientId = rowNumber(row, 'patientID', 'patientId')
        const sessionId = rowNumber(row, 'dialysisSessionID', 'dialysisSessionId')
        const status = rowText(row, 'attendanceStatus', 'sessionStatus') || 'بانتظار التحديد'
        const kind = classify(row)
        const isOpen = kind === 'open'
        const isClosed = kind === 'completed'
        const isAbsent = kind === 'absent'
        const canStart = !!patientId && !isOpen && !isClosed && !isAbsent
        const canMarkAbsent = !!patientId && !sessionId && !isClosed && !isAbsent
        const tone = isAbsent
          ? 'border-amber-200 bg-amber-50 text-amber-700'
          : isOpen
            ? 'border-emerald-200 bg-emerald-50 text-emerald-700'
            : isClosed
              ? 'border-sky-200 bg-sky-50 text-sky-700'
              : 'border-slate-200 bg-slate-50 text-slate-600'
        return (
          <article key={`${patientId}-${index}`} className="rounded-[1.35rem] border border-white bg-white p-4 shadow-sm transition hover:-translate-y-0.5 hover:shadow-xl hover:shadow-slate-200/70">
            <div className="flex items-start gap-3">
              <div className="grid h-14 w-14 shrink-0 place-items-center rounded-2xl bg-gradient-to-br from-sky-100 to-emerald-100 text-lg font-black text-sky-800">
                {initials(rowText(row, 'patientName', 'fullNameAr'))}
              </div>
              <div className="min-w-0 flex-1">
                <div className="flex items-start justify-between gap-2">
                  <div className="min-w-0">
                    <h4 className="truncate text-base font-black text-slate-950">{rowText(row, 'patientName', 'fullNameAr') || 'مريض'}</h4>
                    <p className="mt-1 text-xs font-bold text-slate-500">ملف: {rowText(row, 'medicalRecordNo') || '-'}</p>
                  </div>
                  <span className={`shrink-0 rounded-full border px-3 py-1 text-[11px] font-black ${tone}`}>{status}</span>
                </div>
                <div className="mt-4 grid gap-2 text-xs font-bold text-slate-600 sm:grid-cols-2">
                  <span>المجموعة: <b className="text-slate-900">{rowText(row, 'groupNameAr', 'groupCode') || '-'}</b></span>
                  <span>الطبيب: <b className="text-slate-900">{rowText(row, 'doctorName') || '-'}</b></span>
                  <span>الوردية: <b className="text-slate-900">{rowText(row, 'shiftNameAr') || '-'}</b></span>
                  <span>الموعد: <b className="text-slate-900">{timeText(rowText(row, 'startTime', 'plannedStartTime'))}</b></span>
                </div>
              </div>
            </div>
            <div className="mt-4 flex flex-wrap gap-2">
              <button className="btn-primary px-4 py-2" disabled={!canStart} onClick={() => patientId && onPresent(patientId)}>حضور وفتح جلسة</button>
              <button className="btn-secondary px-4 py-2" disabled={!canMarkAbsent} onClick={() => patientId && onAbsent(patientId, 'ABSENT_EXCUSED', 'غياب بعذر')}>غائب بعذر</button>
              <button className="btn-secondary px-4 py-2" disabled={!canMarkAbsent} onClick={() => patientId && onAbsent(patientId, 'ABSENT_UNEXCUSED', 'غياب بدون عذر')}>غائب بدون عذر</button>
              <button className="btn-secondary px-4 py-2" disabled={!sessionId} onClick={() => sessionId && onOpen(sessionId)}>فتح ملف الجلسة</button>
              <button className="btn-primary px-4 py-2" disabled={!sessionId || !isOpen} onClick={() => sessionId && onComplete(sessionId)}>إنهاء الجلسة</button>
            </div>
          </article>
        )
      })}
      </div>
    </div>
  )
}

function initials(name: string) {
  const parts = name.trim().split(/\s+/).filter(Boolean)
  return (parts[0]?.[0] ?? 'م') + (parts[1]?.[0] ?? '')
}

function timeText(value: string) {
  if (!value) return '-'
  return value.includes('T') ? value.slice(11, 16) : value.slice(0, 5)
}
