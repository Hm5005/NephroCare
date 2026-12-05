import type { LucideIcon } from 'lucide-react'
import { AlertTriangle, Bell, CalendarClock, ChevronLeft, Gauge, HeartPulse, MonitorCog, UsersRound } from 'lucide-react'
import { useEffect, useState } from 'react'
import { MiniMetric, OverdueOpenSessionsPanel, Panel } from '../components/shared'
import { api } from '../lib/api'
import { APP_NAME, todayInput } from '../lib/shared'
import type { AuthState, DashboardDrilldown, DashboardSummary, Page } from '../types'

export function Dashboard({ auth, onDrilldown, onSessionEdit }: { auth: AuthState; onDrilldown: (page: Page, drilldown?: DashboardDrilldown) => void; onSessionEdit: (id: number) => void }) {
  const token = auth.token
  const [summary, setSummary] = useState<DashboardSummary | null>(null)
  // Today's expected patients and attendance come from the daily attendance board (group schedule).
  const [todayBoard, setTodayBoard] = useState<{ scheduled?: number; present?: number; completed?: number; absent?: number } | null>(null)
  const [error, setError] = useState('')

  useEffect(() => {
    api<DashboardSummary>('/api/dashboard/summary', {}, token).then(setSummary).catch((err) => setError(err.message))
    api<{ summary?: { scheduled?: number; present?: number; completed?: number; absent?: number } }>(`/api/enterprise/sessions/today?date=${todayInput()}`, {}, token)
      .then((data) => setTodayBoard(data.summary ?? null))
      .catch(() => setTodayBoard(null))
  }, [token])

  if (error) return <Panel><p className="text-red-700">{error}</p></Panel>

  const today = todayInput()
  const todaySessions = summary?.todaySessions ?? 0
  const activePatients = summary?.activePatients ?? 0
  const machineCount = summary?.machines ?? 0
  const stoppedMachines = summary?.stoppedMachines ?? 0
  const criticalLabs = summary?.criticalLabs ?? 0
  const infectionPatients = summary?.infectionPatients ?? 0
  const openAlerts = summary?.openAlerts ?? 0
  const expectedToday = todayBoard?.scheduled ?? todaySessions
  const openSessionsToday = summary?.openSessionsToday ?? 0
  // Attendance today: of the patients already marked, how many came (present or finished) vs absent.
  const attendedToday = (todayBoard?.present ?? 0) + (todayBoard?.completed ?? 0)
  const absentToday = todayBoard?.absent ?? summary?.absentToday ?? 0
  const adherenceToday = attendedToday + absentToday > 0 ? Math.round(attendedToday * 100 / (attendedToday + absentToday)) : null
  // Critical results reviewed this month (100% when there were none).
  const criticalMonth = summary?.criticalMonth ?? 0
  const criticalReviewed = criticalMonth ? Math.round((summary?.criticalReviewedMonth ?? 0) * 100 / criticalMonth) : 100
  const completedMonth = summary?.completedMonth ?? 0
  const absentMonth = summary?.absentMonth ?? 0
  const adherenceMonth = completedMonth + absentMonth > 0 ? Math.round(completedMonth * 100 / (completedMonth + absentMonth)) : null
  const cards: Array<{ label: string; value: number; icon: LucideIcon; tone: string; page: Page; drilldown?: DashboardDrilldown; hint: string }> = [
    { label: 'المرضى النشطون', value: activePatients, icon: UsersRound, tone: 'from-sky-500 to-blue-700', page: 'patients', hint: 'فتح البحث المتقدم والملفات' },
    { label: 'مرضى اليوم', value: expectedToday, icon: CalendarClock, tone: 'from-emerald-500 to-teal-700', page: 'sessions', drilldown: { sessionsDate: today }, hint: 'حضور وفتح جلسات اليوم' },
    { label: 'الجلسات المفتوحة', value: openSessionsToday, icon: HeartPulse, tone: 'from-cyan-500 to-sky-700', page: 'enterprise', hint: 'مركز متابعة التشغيل' },
    { label: 'تحاليل حرجة', value: criticalLabs, icon: AlertTriangle, tone: 'from-rose-500 to-red-700', page: 'lab', drilldown: { labCriticalOnly: true }, hint: 'نتائج تحتاج مراجعة فورية' },
    { label: 'الأجهزة', value: machineCount, icon: MonitorCog, tone: 'from-violet-500 to-indigo-700', page: 'machines', hint: 'حالة الأجهزة والصيانة' },
    { label: 'تنبيهات مفتوحة', value: openAlerts, icon: Bell, tone: 'from-amber-500 to-orange-700', page: 'stores', drilldown: { storesScreen: 'alerts' }, hint: 'مخزون وعدوى وتشغيل' },
  ]
  // This month, from the 1st to today: finished sessions vs absences.
  const attendanceTotal = Math.max(completedMonth + absentMonth, 1)
  const attendanceBars = [
    { label: 'جلسات مكتملة هذا الشهر', value: completedMonth, color: 'bg-emerald-500' },
    { label: 'غياب هذا الشهر', value: absentMonth, color: 'bg-amber-500' },
  ]

  return (
    <div className="grid gap-6">
      <OverdueOpenSessionsPanel auth={auth} onSessionEdit={onSessionEdit} />
      <section className="relative overflow-hidden rounded-[2rem] bg-slate-950 p-6 text-white shadow-2xl shadow-slate-900/20">
        <div className="absolute inset-0 bg-[radial-gradient(circle_at_18%_18%,rgba(34,211,238,0.18),transparent_28rem),radial-gradient(circle_at_88%_22%,rgba(16,185,129,0.20),transparent_24rem)]" />
        <div className="relative grid gap-5 xl:grid-cols-[1fr_auto] xl:items-center">
          <div>
            <p className="text-xs font-black text-cyan-200">لوحة قيادة تشغيلية مباشرة</p>
            <h2 className="mt-2 text-3xl font-black">{APP_NAME}</h2>
            <p className="mt-3 max-w-5xl text-sm leading-7 text-slate-300">
              تعرض هذه اللوحة مؤشرات التشغيل والالتزام والحالات الحرجة والمخزون والأجهزة بشكل فوري، مع إمكانية الضغط على كل مؤشر للانتقال إلى تفاصيله ومتابعة أسباب الخلل أو نقاط القرار.
            </p>
          </div>
          <div className="grid grid-cols-3 gap-3 rounded-3xl bg-white/10 p-3 ring-1 ring-white/10">
            <DashboardPulse label="التزام اليوم" value={adherenceToday} />
            <DashboardPulse label="جاهزية الأجهزة" value={machineCount ? Math.max(0, Math.round((machineCount - stoppedMachines) * 100 / machineCount)) : 0} />
            <DashboardPulse label="مراجعة النتائج الحرجة" value={criticalReviewed} />
          </div>
        </div>
      </section>

      <div className="grid gap-4 sm:grid-cols-2 xl:grid-cols-3 2xl:grid-cols-6">
        {cards.map(({ label, value, icon: Icon, tone, page: target, drilldown, hint }) => (
          <button key={label} type="button" onClick={() => onDrilldown(target, drilldown)} className={`group rounded-[1.35rem] bg-gradient-to-br ${tone} p-5 text-right text-white shadow-lg shadow-slate-900/10 transition hover:-translate-y-1 hover:shadow-2xl`}>
            <div className="flex items-center justify-between">
              <span className="text-sm font-black text-white/85">{label}</span>
              <span className="grid h-11 w-11 place-items-center rounded-2xl bg-white/15 ring-1 ring-white/20 transition group-hover:bg-white/25">
                <Icon className="h-5 w-5" />
              </span>
            </div>
            <p className="mt-5 text-4xl font-black">{value}</p>
            <p className="mt-2 text-xs font-bold text-white/75">{hint}</p>
          </button>
        ))}
      </div>

      <div className="grid gap-4 xl:grid-cols-[1.4fr_1fr]">
        <Panel className="lg:col-span-2">
          <div className="flex items-center gap-3">
            <Gauge className="text-sky-600" />
            <h2 className="text-lg font-black">مؤشرات هذا الشهر</h2>
            <span className="mr-auto rounded-full bg-emerald-50 px-3 py-1 text-xs font-black text-emerald-700">الالتزام: {adherenceMonth == null ? '—' : `${adherenceMonth}%`}</span>
          </div>
          <div className="mt-6 grid gap-5 lg:grid-cols-[1fr_260px]">
            <div className="grid gap-4">
              {attendanceBars.map((bar) => (
                <div key={bar.label}>
                  <div className="mb-2 flex items-center justify-between text-xs font-black text-slate-500">
                    <span>{bar.label}</span>
                    <span>{bar.value}</span>
                  </div>
                  <div className="h-3 overflow-hidden rounded-full bg-slate-100">
                    <div className={`h-full rounded-full ${bar.color}`} style={{ width: `${bar.value ? Math.max(4, Math.round(bar.value * 100 / attendanceTotal)) : 0}%` }} />
                  </div>
                </div>
              ))}
            </div>
            <div className="grid gap-3">
              <MiniMetric label="أجهزة متوقفة" value={stoppedMachines} onClick={() => onDrilldown('machines', { machinesReport: 'stopped' })} />
              <MiniMetric label="مرضى عدوى" value={infectionPatients} onClick={() => onDrilldown('patients', { patients: { infectionPositive: true } })} />
            </div>
          </div>
        </Panel>
        <Panel>
          <h2 className="text-lg font-black">مركز التنبيهات الذكية</h2>
          <div className="mt-5 grid gap-3 text-sm font-bold">
            <button onClick={() => onDrilldown('sessions', { sessionsDate: today })} className="flex items-center justify-between rounded-2xl bg-sky-50 p-4 text-right text-sky-800">
              <span>مراجعة مرضى اليوم والجلسات المفتوحة</span><ChevronLeft className="h-4 w-4" />
            </button>
            <button onClick={() => onDrilldown('lab', { labCriticalOnly: true })} className="flex items-center justify-between rounded-2xl bg-rose-50 p-4 text-right text-rose-800">
              <span>نتائج حرجة تحتاج اعتماد الطبيب</span><ChevronLeft className="h-4 w-4" />
            </button>
            <button onClick={() => onDrilldown('stores', { storesScreen: 'alerts' })} className="flex items-center justify-between rounded-2xl bg-amber-50 p-4 text-right text-amber-800">
              <span>نواقص أو صلاحيات مخزون</span><ChevronLeft className="h-4 w-4" />
            </button>
          </div>
        </Panel>
      </div>
    </div>
  )
}

function DashboardPulse({ label, value }: { label: string; value: number | null }) {
  return (
    <div className="rounded-2xl bg-white/10 p-4 text-center ring-1 ring-white/10">
      <p className="text-[11px] font-black text-cyan-100">{label}</p>
      <b className="mt-2 block text-2xl text-white">{value == null ? '—' : `${value}%`}</b>
    </div>
  )
}
