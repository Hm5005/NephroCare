import { AlertTriangle, Bell, FlaskConical, X } from 'lucide-react'
import { useCallback, useEffect, useState } from 'react'
import { api } from '../lib/api'
import type { AuthState, Page } from '../types'

type AlertItem = {
  kind: 'CRITICAL_LAB' | 'EMERGENCY_STOP'
  alertKey: string
  refID: number
  text: string
  createdAt: string
  patientID: number
  patientName: string
  medicalRecordNo?: string
  labOrderID?: number | null
  dialysisSessionID?: number | null
}

const POLL_MS = 30_000

/** A short two-tone alarm made in the browser (no sound file to ship). */
function playAlarm() {
  try {
    const Ctx = window.AudioContext || (window as unknown as { webkitAudioContext: typeof AudioContext }).webkitAudioContext
    const ctx = new Ctx()
    ;[0, 0.35, 0.7].forEach((start, i) => {
      const osc = ctx.createOscillator()
      const gain = ctx.createGain()
      osc.type = 'sine'
      osc.frequency.value = i % 2 === 0 ? 880 : 660
      gain.gain.setValueAtTime(0.0001, ctx.currentTime + start)
      gain.gain.exponentialRampToValueAtTime(0.25, ctx.currentTime + start + 0.02)
      gain.gain.exponentialRampToValueAtTime(0.0001, ctx.currentTime + start + 0.3)
      osc.connect(gain).connect(ctx.destination)
      osc.start(ctx.currentTime + start)
      osc.stop(ctx.currentTime + start + 0.32)
    })
    window.setTimeout(() => ctx.close(), 1500)
  } catch {
    // Sound is a bonus; the on-screen alert still shows.
  }
}

/**
 * The bell in the top bar. For doctors it checks every 30 seconds for open critical lab results and
 * emergency-stopped sessions, rings, shows a banner and (if allowed) a Windows notification for anything new,
 * even when the doctor is working on another screen.
 */
export function AlertsBell({ auth, setPage }: { auth: AuthState; setPage: (page: Page) => void }) {
  const enabled = auth.permissions.includes('DOCTOR.WORKSPACE')
  const [items, setItems] = useState<AlertItem[]>([])
  const [open, setOpen] = useState(false)
  const [banner, setBanner] = useState<AlertItem | null>(null)
  const [error, setError] = useState('')
  const seenKey = `nephrocare.alerts.seen.${auth.user.userId}`

  const poll = useCallback(async () => {
    try {
      const data = await api<{ items: AlertItem[] }>('/api/doctor/alerts', {}, auth.token)
      setItems(data.items)
      const seen = new Set<string>(JSON.parse(localStorage.getItem(seenKey) || '[]'))
      const fresh = data.items.filter((a) => !seen.has(a.alertKey))
      if (fresh.length) {
        // Alerts already waiting at login are announced too: this browser has not shown them yet.
        playAlarm()
        setBanner(fresh[0])
        if ('Notification' in window && Notification.permission === 'granted') {
          fresh.slice(0, 3).forEach((a) => new Notification(a.kind === 'CRITICAL_LAB' ? 'نتيجة تحليل حرجة' : 'إيقاف طارئ لجلسة', { body: `${a.patientName}: ${a.text}`, tag: a.alertKey, dir: 'rtl', lang: 'ar' }))
        }
        data.items.forEach((a) => seen.add(a.alertKey))
        localStorage.setItem(seenKey, JSON.stringify([...seen].slice(-500)))
      }
      setError('')
    } catch (err) {
      setError(err instanceof Error ? err.message : 'تعذر تحميل التنبيهات')
    }
  }, [auth.token, seenKey])

  useEffect(() => {
    if (!enabled) return
    const first = window.setTimeout(poll, 1500)
    const timer = window.setInterval(poll, POLL_MS)
    return () => { window.clearTimeout(first); window.clearInterval(timer) }
  }, [enabled, poll])

  const toggle = () => {
    setOpen((v) => !v)
    if (enabled && 'Notification' in window && Notification.permission === 'default') void Notification.requestPermission()
  }

  const acknowledge = async (a: AlertItem) => {
    try {
      await api(`/api/enterprise/lab/critical/${a.refID}/ack`, { method: 'POST', body: JSON.stringify({ notes: 'اطلع الطبيب على النتيجة' }) }, auth.token)
      await poll()
    } catch (err) {
      setError(err instanceof Error ? err.message : 'تعذر تأكيد الاطلاع')
    }
  }

  const goTo = () => {
    setOpen(false)
    setBanner(null)
    setPage('doctor')
  }

  return (
    <>
      <div className="relative">
        <button type="button" onClick={toggle} className={`relative grid h-11 w-11 place-items-center rounded-2xl border shadow-sm transition ${items.length ? 'border-red-200 bg-red-50 text-red-600 hover:bg-red-100' : 'border-slate-200 bg-white text-slate-600 hover:bg-slate-50'}`} title="التنبيهات" aria-label={`التنبيهات${items.length ? `: ${items.length}` : ''}`}>
          <Bell className="h-4 w-4" />
          {items.length > 0 && <span className="absolute -left-1 -top-1 grid h-5 min-w-5 place-items-center rounded-full bg-red-600 px-1 text-[11px] font-black text-white">{items.length}</span>}
        </button>
        {open && (
          <>
            <div className="fixed inset-0 z-40" onClick={() => setOpen(false)} />
            <div className="absolute left-0 top-[calc(100%+8px)] z-50 w-96 max-w-[90vw] overflow-hidden rounded-2xl border border-slate-200 bg-white shadow-2xl shadow-slate-900/15">
              <div className="border-b border-slate-100 px-4 py-3 text-sm font-black text-slate-900">التنبيهات العاجلة</div>
              <div className="max-h-96 overflow-y-auto">
                {!enabled && <p className="px-4 py-4 text-sm font-bold text-slate-500">لا توجد تنبيهات لهذا المستخدم.</p>}
                {enabled && !items.length && <p className="px-4 py-4 text-sm font-bold text-slate-500">لا توجد تنبيهات عاجلة الآن.</p>}
                {items.map((a) => (
                  <div key={a.alertKey} className="flex gap-3 border-b border-slate-100 px-4 py-3 last:border-0">
                    {a.kind === 'CRITICAL_LAB' ? <FlaskConical className="mt-0.5 h-5 w-5 shrink-0 text-red-600" /> : <AlertTriangle className="mt-0.5 h-5 w-5 shrink-0 text-amber-600" />}
                    <div className="min-w-0 flex-1">
                      <b className="block text-sm text-slate-900">{a.patientName}{a.medicalRecordNo ? ` — ملف ${a.medicalRecordNo}` : ''}</b>
                      <p className="text-sm font-bold text-slate-700">{a.text}</p>
                      <small className="text-xs font-bold text-slate-400">{new Date(a.createdAt).toLocaleString('ar-LY')}</small>
                      <div className="mt-2 flex gap-2">
                        <button type="button" className="rounded-xl bg-sky-50 px-3 py-1 text-xs font-black text-sky-700 hover:bg-sky-100" onClick={goTo}>فتح مساحة الطبيب</button>
                        {a.kind === 'CRITICAL_LAB' && <button type="button" className="rounded-xl bg-emerald-50 px-3 py-1 text-xs font-black text-emerald-700 hover:bg-emerald-100" onClick={() => acknowledge(a)}>تم الاطلاع</button>}
                      </div>
                    </div>
                  </div>
                ))}
                {error && <p className="px-4 py-3 text-sm font-bold text-red-700">{error}</p>}
              </div>
            </div>
          </>
        )}
      </div>
      {banner && (
        <div role="alert" className="fixed inset-x-0 top-4 z-[60] mx-auto flex w-[min(640px,92vw)] items-start gap-3 rounded-2xl border border-red-200 bg-white p-4 shadow-2xl shadow-red-900/20">
          {banner.kind === 'CRITICAL_LAB' ? <FlaskConical className="mt-0.5 h-6 w-6 shrink-0 text-red-600" /> : <AlertTriangle className="mt-0.5 h-6 w-6 shrink-0 text-amber-600" />}
          <div className="min-w-0 flex-1">
            <b className="block text-base text-red-700">{banner.kind === 'CRITICAL_LAB' ? 'نتيجة تحليل حرجة' : 'إيقاف طارئ لجلسة'}</b>
            <p className="text-sm font-bold text-slate-800">{banner.patientName}: {banner.text}</p>
            <button type="button" className="mt-2 rounded-xl bg-red-600 px-3 py-1.5 text-xs font-black text-white hover:bg-red-700" onClick={goTo}>عرض الآن</button>
          </div>
          <button type="button" className="text-slate-400 hover:text-slate-700" onClick={() => setBanner(null)} aria-label="إغلاق"><X className="h-5 w-5" /></button>
        </div>
      )}
    </>
  )
}
