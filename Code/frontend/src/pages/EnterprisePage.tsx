import { Search } from 'lucide-react'
import { useEffect, useState } from 'react'
import { MiniMetric, Panel } from '../components/shared'
import { api } from '../lib/api'
import { APP_NAME, formatCell, todayInput } from '../lib/shared'
import type { ApiRow, AuthState, DashboardDrilldown, EnterpriseTab, Page } from '../types'
import { OfficialReportsPanel } from '../components/OfficialReportsPanel'
import { columnLabel, isTechnicalColumn, valueLabel } from '../lib/labels'
import { GroupSelect, PatientPicker, SessionPicker } from '../components/Pickers'

// Daily attendance and stock now live only in their own screens ("مرضى اليوم والجلسات" and "المخازن");
// the metrics here jump there instead of duplicating them as tabs.
export function EnterpriseOperationsPage({ auth, onNavigate }: { auth: AuthState; onNavigate: (page: Page, drilldown?: DashboardDrilldown) => void }) {
  const enterpriseTabs: Array<[EnterpriseTab, string]> = [
    ['overview', '1. القيادة'],
    ['scheduling', '2. المجموعات والجدولة'],
    ['patients', '3. المرضى EMR'],
    ['lab', '4. المختبر LIS'],
    ['pharmacy', '5. الصيدلية والشنط'],
    ['infection', '6. مكافحة العدوى'],
    ['costing', '7. التكلفة'],
    ['reports', '8. التقارير'],
    ['audit', '9. سجل النظام'],
    ['system', '10. الاعتمادية'],
  ]
  const [tab, setTab] = useState<EnterpriseTab>('overview')
  const [overview, setOverview] = useState<Record<string, any> | null>(null)
  const [data, setData] = useState<Record<string, any> | null>(null)
  const [message, setMessage] = useState('')
  const [error, setError] = useState('')
  const [loading, setLoading] = useState(false)
  const [patientStatus, setPatientStatus] = useState({ patientId: '', newStatusId: '5', reasonText: '' })
  const [archiveUpload, setArchiveUpload] = useState<{ patientId: string; documentType: string; file: File | null }>({ patientId: '', documentType: 'مستندات المريض', file: null })
  const [scheduleGeneration, setScheduleGeneration] = useState({ fromDate: new Date().toISOString().slice(0, 10), toDate: new Date(Date.now() + 30 * 24 * 60 * 60 * 1000).toISOString().slice(0, 10), treatmentGroupId: '', patientId: '' })
  const [infectionChange, setInfectionChange] = useState({ patientId: '', newInfectionTypeId: '1', reasonText: '' })
  const [costSessionId, setCostSessionId] = useState('')
  const [monthlyPrescriptionId, setMonthlyPrescriptionId] = useState('')

  const endpointForTab = (name: EnterpriseTab) => {
    switch (name) {
      case 'overview': return '/api/enterprise/overview'
      case 'patients': return '/api/enterprise/patients/advanced?pageSize=80'
      case 'scheduling': return '/api/enterprise/scheduling/groups'
      case 'pharmacy': return '/api/enterprise/pharmacy/monthly-prescriptions'
      case 'lab': return '/api/enterprise/lab/queue'
      case 'infection': return '/api/enterprise/infection/registry'
      case 'costing': return '/api/enterprise/costing/dashboard'
      case 'reports': return '/api/enterprise/reports/available'
      case 'audit': return '/api/enterprise/audit/search'
      case 'system': return '/api/enterprise/system/health'
    }
  }

  const loadTab = async (name = tab) => {
    setLoading(true)
    setError('')
    try {
      const result = await api<Record<string, any>>(endpointForTab(name), {}, auth.token)
      if (name === 'overview') setOverview(result)
      setData(Array.isArray(result) ? { rows: result } : result)
    } catch (err) {
      setError(err instanceof Error ? err.message : 'تعذر تحميل بيانات مركز التشغيل')
    } finally {
      setLoading(false)
    }
  }

  useEffect(() => {
    loadTab(tab).catch((err) => setError(err.message))
  }, [tab, auth.token])

  const runAction = async (title: string, action: () => Promise<unknown>) => {
    setMessage('')
    setError('')
    try {
      await action()
      setMessage(title)
      await loadTab(tab)
    } catch (err) {
      setError(err instanceof Error ? err.message : 'تعذر تنفيذ العملية')
    }
  }

  const kpis = (overview?.kpis ?? data?.kpis ?? {}) as Record<string, number>

  return (
    <div className="grid gap-6">
      <section className="overflow-hidden rounded-[28px] border border-sky-100 bg-white shadow-sm">
        <div className="bg-gradient-to-l from-slate-950 via-sky-900 to-emerald-700 p-6 text-white">
          <p className="text-xs font-black text-cyan-100">مركز تشغيل منصة مِراس</p>
          <h2 className="mt-2 text-2xl font-black">{APP_NAME}</h2>
          <p className="mt-2 max-w-4xl text-sm leading-7 text-cyan-50">
            تجمع هذه الشاشة عمليات المتابعة والاعتماد والحوكمة في مكان واحد، وتعرض مؤشرات المرضى والجلسات والمختبر والمخزون والتكلفة مع الانتقال المباشر إلى كل وحدة تشغيلية.
          </p>
        </div>
        <div className="grid gap-3 p-4 sm:grid-cols-2 xl:grid-cols-7">
          <MiniMetric label="المرضى النشطون" value={Number(kpis.activePatients ?? 0)} onClick={() => setTab('patients')} />
          <MiniMetric label="جلسات اليوم" value={Number(kpis.todaySessions ?? 0)} onClick={() => onNavigate('sessions', { sessionsDate: todayInput() })} />
          <MiniMetric label="بانتظار الاعتماد" value={Number(kpis.waitingApprovalSessions ?? 0)} onClick={() => onNavigate('sessions', { sessionsDate: todayInput() })} />
          <MiniMetric label="تحاليل حرجة" value={Number(kpis.unreviewedCriticalLabs ?? 0)} onClick={() => setTab('lab')} />
          <MiniMetric label="مخزون حرج" value={Number(kpis.criticalStockItems ?? 0)} onClick={() => onNavigate('stores', { storesScreen: 'alerts' })} />
          <MiniMetric label="أجهزة متوقفة" value={Number(kpis.stoppedMachines ?? 0)} onClick={() => setTab('system')} />
          <MiniMetric label="تكلفة الشهر" value={Math.round(Number(kpis.monthCost ?? 0))} onClick={() => setTab('costing')} />
        </div>
      </section>

      {(message || error) && (
        <div className={`rounded-2xl px-4 py-3 text-sm font-bold ${error ? 'bg-red-50 text-red-700' : 'bg-emerald-50 text-emerald-700'}`}>
          {error || message}
        </div>
      )}

      <div className="flex gap-2 overflow-x-auto rounded-2xl bg-white p-2 shadow-sm">
        {enterpriseTabs.map(([id, label]) => (
          <button key={id} onClick={() => setTab(id)} className={`shrink-0 rounded-xl px-4 py-2 text-sm font-black ${tab === id ? 'bg-sky-600 text-white' : 'text-slate-600 hover:bg-slate-50'}`}>
            {label}
          </button>
        ))}
      </div>

      <Panel>
        <div className="mb-4 flex flex-col gap-3 lg:flex-row lg:items-center lg:justify-between">
          <div>
            <h3 className="text-xl font-black">{enterpriseTabs.find(([id]) => id === tab)?.[1]}</h3>
            <p className="mt-1 text-sm text-slate-500">كل جدول هنا قابل لاحقًا للتحويل إلى شاشة مستقلة تفصيلية حسب حجم التشغيل.</p>
          </div>
          <button onClick={() => loadTab(tab)} className="btn-secondary inline-flex items-center justify-center gap-2">
            <Search className="h-4 w-4" />
            تحديث البيانات
          </button>
        </div>

        {loading ? <p className="rounded-2xl bg-slate-50 p-6 text-center text-sm font-bold text-slate-500">جاري تحميل البيانات...</p> : (
          <div className="grid gap-5">
            {tab === 'overview' && (
              <>
                <OperationalRoleChecklist />
                <EnterpriseTable title="توزيع المرضى حسب المدن" rows={(data?.cityDistribution ?? []) as ApiRow[]} />
                <EnterpriseTable title="التنبيهات المفتوحة" rows={(data?.alerts ?? []) as ApiRow[]} />
                <EnterpriseTable title="أحداث التكامل بين الوحدات" rows={(data?.integrationEvents ?? []) as ApiRow[]} />
              </>
            )}
            {tab === 'patients' && (
              <>
                <QuickPatientStatusForm form={patientStatus} setForm={setPatientStatus} onSubmit={() => runAction('تم تغيير حالة المريض', () => api(`/api/enterprise/patients/${patientStatus.patientId}/status`, { method: 'POST', body: JSON.stringify({ newStatusId: Number(patientStatus.newStatusId), effectiveDate: new Date().toISOString().slice(0, 10), reasonText: patientStatus.reasonText, requiresApproval: true }) }, auth.token))} />
                <div className="rounded-2xl border border-indigo-100 bg-indigo-50 p-4">
                  <h4 className="mb-3 font-black">أرشفة مستند فعلي داخل ملف المريض</h4>
                  <div className="grid gap-2 md:grid-cols-[1fr_1fr_2fr_auto]">
                    <PatientPicker value={archiveUpload.patientId} onChange={(id) => setArchiveUpload({ ...archiveUpload, patientId: id })} />
                    <select className="input" value={archiveUpload.documentType} onChange={(event) => setArchiveUpload({ ...archiveUpload, documentType: event.target.value })}>
                      <option>مستندات المريض</option>
                      <option>نتائج تحاليل</option>
                      <option>موافقات</option>
                      <option>تحويلات</option>
                      <option>شهادات وفاة</option>
                      <option>تقارير خارجية</option>
                    </select>
                    <input className="input" type="file" onChange={(event) => setArchiveUpload({ ...archiveUpload, file: event.target.files?.[0] ?? null })} />
                    <button className="btn-primary" onClick={() => runAction('تم أرشفة المستند', async () => {
                      if (!archiveUpload.file) throw new Error('اختيار الملف مطلوب')
                      const body = new FormData()
                      body.append('file', archiveUpload.file)
                      body.append('documentType', archiveUpload.documentType)
                      await api(`/api/enterprise/patients/${archiveUpload.patientId}/documents/upload`, { method: 'POST', body }, auth.token)
                    })}>رفع</button>
                  </div>
                </div>
                <EnterpriseTable title="بحث مرضى متقدم مع آخر جلسة وآخر تحليل" rows={(data?.rows ?? []) as ApiRow[]} />
              </>
            )}
            {tab === 'scheduling' && (
              <>
                <div className="rounded-2xl border border-emerald-100 bg-emerald-50 p-4">
                  <h4 className="mb-3 font-black">توليد الجلسات المستقبلية تلقائيًا</h4>
                  <div className="grid gap-2 md:grid-cols-[1fr_1fr_1fr_1fr_auto]">
                    <input className="input" type="date" value={scheduleGeneration.fromDate} onChange={(event) => setScheduleGeneration({ ...scheduleGeneration, fromDate: event.target.value })} />
                    <input className="input" type="date" value={scheduleGeneration.toDate} onChange={(event) => setScheduleGeneration({ ...scheduleGeneration, toDate: event.target.value })} />
                    <GroupSelect value={scheduleGeneration.treatmentGroupId} onChange={(id) => setScheduleGeneration({ ...scheduleGeneration, treatmentGroupId: id })} />
                    <PatientPicker value={scheduleGeneration.patientId} onChange={(id) => setScheduleGeneration({ ...scheduleGeneration, patientId: id })} placeholder="مريض محدد (اختياري)" />
                    <button className="btn-primary" onClick={() => runAction('تم توليد الجلسات كغير نشطة حسب خطة العلاج', () => api('/api/enterprise/scheduling/generate-sessions', {
                      method: 'POST',
                      body: JSON.stringify({
                        fromDate: scheduleGeneration.fromDate || null,
                        toDate: scheduleGeneration.toDate || null,
                        treatmentGroupId: scheduleGeneration.treatmentGroupId ? Number(scheduleGeneration.treatmentGroupId) : null,
                        patientId: scheduleGeneration.patientId ? Number(scheduleGeneration.patientId) : null,
                      }),
                    }, auth.token))}>توليد</button>
                  </div>
                </div>
                <EnterpriseTable title="المجموعات العلاجية والسعة" rows={(data?.groups ?? []) as ApiRow[]} />
                <EnterpriseTable title="استثناءات العطلات وإعادة الجدولة" rows={(data?.exceptions ?? []) as ApiRow[]} />
                <EnterpriseTable title="خطط زيادة الجلسات المؤقتة" rows={(data?.temporaryPlans ?? []) as ApiRow[]} />
              </>
            )}
            {tab === 'pharmacy' && (
              <>
                <div className="rounded-2xl border border-emerald-100 bg-emerald-50 p-4">
                  <h4 className="mb-3 font-black">اعتماد وصفة شهرية وتحويلها إلى شنطة دواء</h4>
                  <div className="grid gap-2 sm:grid-cols-[1fr_auto]">
                    <select className="input" value={monthlyPrescriptionId} onChange={(event) => setMonthlyPrescriptionId(event.target.value)}>
                      <option value="">اختر الوصفة الشهرية</option>
                      {((data?.rows ?? []) as ApiRow[]).filter((row) => !row.convertedToBagID).map((row) => (
                        <option key={String(row.monthlyMedicationPrescriptionID)} value={String(row.monthlyMedicationPrescriptionID)}>
                          {String(row.prescriptionNo ?? '')} — {String(row.patientName ?? '')} — {String(row.prescriptionMonth ?? '')}/{String(row.prescriptionYear ?? '')}
                        </option>
                      ))}
                    </select>
                    <button className="btn-primary" onClick={() => runAction('تم تحويل الوصفة إلى شنطة دواء', () => api(`/api/enterprise/pharmacy/monthly-prescriptions/${monthlyPrescriptionId}/approve-to-bag`, { method: 'POST', body: JSON.stringify({ notes: 'اعتماد من شاشة الصيدلية' }) }, auth.token))}>اعتماد وتحويل</button>
                  </div>
                </div>
                <EnterpriseTable title="الوصفات الشهرية وشنطة الدواء" rows={(data?.rows ?? []) as ApiRow[]} />
              </>
            )}
            {tab === 'lab' && (
              <>
                <EnterpriseTable title="Lab Queue ودورة العينة" rows={(data?.queue ?? []) as ApiRow[]} />
                <EnterpriseTable title="تنبيهات النتائج الحرجة للطبيب" rows={(data?.critical ?? []) as ApiRow[]} />
              </>
            )}
            {tab === 'infection' && (
              <>
                <QuickInfectionForm form={infectionChange} setForm={setInfectionChange} onSubmit={() => runAction('تم إنشاء طلب تغيير حالة العدوى', () => api('/api/enterprise/infection/change-requests', { method: 'POST', body: JSON.stringify({ patientId: Number(infectionChange.patientId), newInfectionTypeId: Number(infectionChange.newInfectionTypeId), sourceType: 'MANUAL', reasonText: infectionChange.reasonText }) }, auth.token))} />
                <EnterpriseTable title="سجل العدوى الحالي" rows={(data?.active ?? []) as ApiRow[]} />
                <EnterpriseTable title="طلبات اعتماد تغيير العدوى" rows={(data?.approvals ?? []) as ApiRow[]} />
              </>
            )}
            {tab === 'costing' && (
              <>
                <div className="rounded-2xl border border-slate-100 bg-slate-50 p-4">
                  <h4 className="mb-3 font-black">إعادة احتساب تكلفة جلسة</h4>
                  <div className="flex flex-col gap-2 sm:flex-row">
                    <SessionPicker value={costSessionId} onChange={setCostSessionId} />
                    <button className="btn-primary" onClick={() => runAction('تم احتساب تكلفة الجلسة', () => api(`/api/enterprise/costing/sessions/${costSessionId}/recalculate`, { method: 'POST' }, auth.token))}>احتساب</button>
                  </div>
                </div>
                <EnterpriseTable title="أعلى المرضى تكلفة" rows={(data?.byPatient ?? []) as ApiRow[]} />
                <EnterpriseTable title="التكلفة حسب الطبيب" rows={(data?.byDoctor ?? []) as ApiRow[]} />
                <EnterpriseTable title="التكلفة حسب الجهاز" rows={(data?.byMachine ?? []) as ApiRow[]} />
                <EnterpriseTable title="مؤشرات شهرية تنفيذية" rows={(data?.monthly ?? []) as ApiRow[]} />
              </>
            )}
            {tab === 'reports' && (
              <>
                <OfficialReportsPanel auth={auth} />
              </>
            )}
            {tab === 'audit' && <EnterpriseTable title="سجل الحركات والعمليات الحساسة" rows={(data?.rows ?? []) as ApiRow[]} />}
            {tab === 'system' && (
              <>
                <BackupStatusCard rows={(data?.backups ?? []) as ApiRow[]} onBackupNow={() => runAction('تم إنشاء نسخة احتياطية كاملة', () => api('/api/enterprise/system/backup/run', { method: 'POST' }, auth.token))} />
                <EnterpriseTable title="صحة النظام" rows={(data?.health ?? []) as ApiRow[]} />
                <EnterpriseTable title="النسخ الاحتياطي" rows={(data?.backups ?? []) as ApiRow[]} />
                <EnterpriseTable title="الاستعلامات البطيئة" rows={(data?.slowQueries ?? []) as ApiRow[]} />
                <EnterpriseTable title="خطة التعافي من الكوارث" rows={(data?.dr ?? []) as ApiRow[]} />
              </>
            )}
          </div>
        )}
      </Panel>
    </div>
  )
}

function isOlderThan(timestamp: string, hours: number) {
  return Number.isNaN(Date.parse(timestamp)) || Date.parse(timestamp) < new Date().getTime() - hours * 3_600_000
}

// Automatic backups at a glance: when the last full and log backups succeeded, and a warning when they are late.
function BackupStatusCard({ rows, onBackupNow }: { rows: ApiRow[]; onBackupNow: () => void }) {
  const ok = rows.filter((row) => String(row.runStatus ?? '').toUpperCase() === 'SUCCESS')
  const isLog = (row: ApiRow) => /-LOG-/i.test(String(row.backupFilePath ?? ''))
  const lastFull = ok.find((row) => !isLog(row))
  const lastLog = ok.find(isLog)
  const lastFailed = rows.find((row) => String(row.runStatus ?? '').toUpperCase() === 'FAILED')
  // A full backup is expected every day; more than 26 hours means one was missed.
  const late = !lastFull || isOlderThan(String(lastFull.startedAt), 26)
  const when = (row?: ApiRow) => (row?.startedAt ? String(row.startedAt).replace('T', ' ').slice(0, 16) : 'لا يوجد')
  return (
    <div className={`rounded-2xl border p-4 ${late ? 'border-rose-200 bg-rose-50' : 'border-emerald-200 bg-emerald-50'}`}>
      <div className="flex flex-wrap items-center justify-between gap-3">
        <div>
          <h4 className="font-black">{late ? '⚠ النسخ الاحتياطي متأخر' : '✓ النسخ الاحتياطي يعمل'}</h4>
          <p className="text-sm font-bold text-slate-700">آخر نسخة كاملة: {when(lastFull)} · آخر نسخة للسجل: {when(lastLog)}</p>
          <p className="text-xs font-bold text-slate-500">تُنشأ نسخة كاملة يوميًا ونسخة للسجل كل ساعة تلقائيًا عند تشغيل المنظومة كخدمة.</p>
          {lastFailed && <p className="text-xs font-bold text-rose-700">آخر محاولة فاشلة: {when(lastFailed)} — {String(lastFailed.errorMessage ?? '')}</p>}
        </div>
        <button type="button" className="btn-primary" onClick={onBackupNow}>نسخة احتياطية كاملة الآن</button>
      </div>
    </div>
  )
}

function QuickPatientStatusForm({ form, setForm, onSubmit }: { form: { patientId: string; newStatusId: string; reasonText: string }; setForm: (value: { patientId: string; newStatusId: string; reasonText: string }) => void; onSubmit: () => void }) {
  return (
    <div className="rounded-2xl border border-sky-100 bg-sky-50 p-4">
      <h4 className="mb-3 font-black">تغيير حالة مريض مع اعتماد</h4>
      <div className="grid gap-2 md:grid-cols-[1fr_1fr_2fr_auto]">
        <PatientPicker value={form.patientId} onChange={(id) => setForm({ ...form, patientId: id })} />
        <select className="input" value={form.newStatusId} onChange={(event) => setForm({ ...form, newStatusId: event.target.value })}>
          <option value="5">مستمر بالعلاج</option>
          <option value="6">منتظم</option>
          <option value="8">متغيب</option>
          <option value="7">متوقف مؤقتا</option>
          <option value="9">منتهي علاج</option>
          <option value="4">وفاة</option>
          <option value="10">زراعة كلى</option>
          <option value="3">انتقال لمركز آخر</option>
          <option value="11">تحويل لمستشفى آخر</option>
        </select>
        <input className="input" value={form.reasonText} onChange={(event) => setForm({ ...form, reasonText: event.target.value })} placeholder="سبب القرار" />
        <button className="btn-primary" onClick={onSubmit}>حفظ</button>
      </div>
    </div>
  )
}

function QuickInfectionForm({ form, setForm, onSubmit }: { form: { patientId: string; newInfectionTypeId: string; reasonText: string }; setForm: (value: { patientId: string; newInfectionTypeId: string; reasonText: string }) => void; onSubmit: () => void }) {
  return (
    <div className="rounded-2xl border border-amber-100 bg-amber-50 p-4">
      <h4 className="mb-3 font-black">طلب تغيير حالة العدوى</h4>
      <div className="grid gap-2 md:grid-cols-[1fr_1fr_2fr_auto]">
        <PatientPicker value={form.patientId} onChange={(id) => setForm({ ...form, patientId: id })} />
        <select className="input" value={form.newInfectionTypeId} onChange={(event) => setForm({ ...form, newInfectionTypeId: event.target.value })}>
          <option value="1">سلبي</option>
          <option value="2">HBV Positive</option>
          <option value="3">HCV Positive</option>
          <option value="4">HIV Positive</option>
        </select>
        <input className="input" value={form.reasonText} onChange={(event) => setForm({ ...form, reasonText: event.target.value })} placeholder="سبب التغيير أو نتيجة التحليل" />
        <button className="btn-primary" onClick={onSubmit}>إرسال</button>
      </div>
    </div>
  )
}

function OperationalRoleChecklist() {
  const roles = [
    ['الاستقبال', 'اختيار تاريخ اليوم، تسجيل حضور أو غياب، فتح الجلسة الفعلية.'],
    ['التمريض', 'إدخال القراءة الساعية، تسجيل المضاعفات، متابعة الجهاز والقياسات.'],
    ['الطبيب', 'مراجعة التنبيهات، طلب التحاليل، وصف العلاج، اعتماد الجلسة.'],
    ['المختبر', 'استلام الطلب، إدخال النتيجة، اعتمادها، إرسال التنبيه للطبيب عند الحرج.'],
    ['المخزن/الصيدلية', 'صرف الدواء أو المستهلك من الجلسة، خصم FEFO، تحديث تكلفة المريض.'],
    ['الإدارة', 'مراجعة التقرير الرسمي، التكلفة، الغياب، المخزون، والاعتمادات.'],
  ]
  return (
    <div className="rounded-[1.35rem] border border-emerald-100 bg-gradient-to-l from-emerald-50 to-sky-50 p-5">
      <div className="flex flex-col gap-2 lg:flex-row lg:items-center lg:justify-between">
        <div>
          <h4 className="text-lg font-black text-slate-950">اختبار الاستخدام التشغيلي حسب الأدوار</h4>
          <p className="mt-1 text-sm font-bold text-slate-600">هذه القائمة تضبط تجربة التشغيل الفعلية: كل دور يجب أن يجد مهمته الأساسية في أقل عدد ممكن من النقرات وبدون إدخال بيانات في حالة خاطئة.</p>
        </div>
        <span className="rounded-full bg-white px-3 py-1 text-xs font-black text-emerald-700">جاهز لاختبار المستخدمين</span>
      </div>
      <div className="mt-4 grid gap-3 md:grid-cols-2 xl:grid-cols-3">
        {roles.map(([role, text]) => (
          <div key={role} className="rounded-2xl border border-white bg-white/85 p-4 shadow-sm">
            <b className="text-slate-950">{role}</b>
            <p className="mt-2 text-sm font-bold leading-6 text-slate-500">{text}</p>
          </div>
        ))}
      </div>
    </div>
  )
}

function EnterpriseTable({ title, rows }: { title: string; rows: ApiRow[] }) {
  const keys = rows.length ? Object.keys(rows[0]).filter((key) => !isTechnicalColumn(key)).slice(0, 10) : []
  return (
    <div className="overflow-hidden rounded-[1.35rem] border border-slate-100 bg-white shadow-sm">
      <div className="flex items-center justify-between border-b border-slate-100 bg-gradient-to-l from-slate-50 to-white px-4 py-3">
        <h4 className="font-black">{title}</h4>
        <span className="rounded-full bg-sky-50 px-3 py-1 text-xs font-black text-sky-700">{rows.length} سجل</span>
      </div>
      {!rows.length ? (
        <p className="p-5 text-center text-sm font-bold text-slate-500">لا توجد بيانات</p>
      ) : (
        <div className="max-h-[460px] overflow-auto">
          <table className="medical-table min-w-[900px]">
            <thead>
              <tr>
                {keys.map((key) => <th key={key} className="sticky top-0 bg-slate-50">{columnLabel(key)}</th>)}
              </tr>
            </thead>
            <tbody>
              {rows.map((row, rowIndex) => (
                <tr key={rowIndex}>
                  {keys.map((key) => <td key={key}>{formatCell(valueLabel(row[key]))}</td>)}
                </tr>
              ))}
            </tbody>
          </table>
        </div>
      )}
    </div>
  )
}
