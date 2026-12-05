import { useState } from 'react'
import { api } from '../lib/api'
import { rowText } from '../lib/shared'
import type { ApiRow, AuthState } from '../types'
import { Panel } from './shared'

type Vitals = { preWeightKg: string; preSystolicBp: string; preDiastolicBp: string; postWeightKg: string; postSystolicBp: string; postDiastolicBp: string }

const fromSummary = (s: ApiRow): Vitals => ({
  preWeightKg: rowText(s, 'preWeightKg'), preSystolicBp: rowText(s, 'startSystolicBP'), preDiastolicBp: rowText(s, 'startDiastolicBP'),
  postWeightKg: rowText(s, 'postWeightKg'), postSystolicBp: rowText(s, 'endSystolicBP'), postDiastolicBp: rowText(s, 'endDiastolicBP'),
})
const num = (v: string) => (v.trim() === '' ? null : Number(v))

/**
 * Weight and blood pressure before and after the session, inside the session file.
 * They feed the UF calculation, Kt/V and the doctor's trend charts; a session cannot be ended without them.
 */
export function SessionVitalsPanel({ auth, sessionId, summary, editable, onSaved }: { auth: AuthState; sessionId: number; summary: ApiRow; editable: boolean; onSaved: () => Promise<void> }) {
  const [edit, setEdit] = useState<Vitals | null>(null)
  const [busy, setBusy] = useState(false)
  const [message, setMessage] = useState('')
  const [error, setError] = useState('')
  const v = edit ?? fromSummary(summary)
  const set = (patch: Partial<Vitals>) => setEdit({ ...v, ...patch })

  const save = async () => {
    setBusy(true)
    setMessage('')
    setError('')
    try {
      await api(`/api/sessions/${sessionId}/vitals`, {
        method: 'PUT',
        body: JSON.stringify({
          preWeightKg: num(v.preWeightKg), preSystolicBp: num(v.preSystolicBp), preDiastolicBp: num(v.preDiastolicBp),
          postWeightKg: num(v.postWeightKg), postSystolicBp: num(v.postSystolicBp), postDiastolicBp: num(v.postDiastolicBp),
        }),
      }, auth.token)
      setMessage('تم حفظ الوزن والضغط.')
      setEdit(null)
      await onSaved()
    } catch (err) {
      setError(err instanceof Error ? err.message : 'تعذر حفظ الوزن والضغط')
    } finally {
      setBusy(false)
    }
  }

  const removed = v.preWeightKg && v.postWeightKg ? Number(v.preWeightKg) - Number(v.postWeightKg) : null
  const field = (label: string, value: string, key: keyof Vitals, mode: 'decimal' | 'numeric') => (
    <label className="field">{label}<input className="input" inputMode={mode} value={value} disabled={!editable} onChange={(e) => set({ [key]: e.target.value } as Partial<Vitals>)} /></label>
  )
  return (
    <Panel>
      <div className="flex flex-wrap items-center justify-between gap-2">
        <h3 className="text-lg font-black">الوزن والضغط قبل الجلسة وبعدها</h3>
        {removed != null && <span className="rounded-full bg-sky-50 px-3 py-1 text-xs font-black text-sky-700">الماء المسحوب تقريبًا: {removed.toFixed(1)} لتر</span>}
      </div>
      <div className="mt-4 grid gap-3 md:grid-cols-3">
        {field('الوزن قبل (كجم)', v.preWeightKg, 'preWeightKg', 'decimal')}
        {field('الضغط الانقباضي قبل', v.preSystolicBp, 'preSystolicBp', 'numeric')}
        {field('الضغط الانبساطي قبل', v.preDiastolicBp, 'preDiastolicBp', 'numeric')}
        {field('الوزن بعد (كجم)', v.postWeightKg, 'postWeightKg', 'decimal')}
        {field('الضغط الانقباضي بعد', v.postSystolicBp, 'postSystolicBp', 'numeric')}
        {field('الضغط الانبساطي بعد', v.postDiastolicBp, 'postDiastolicBp', 'numeric')}
      </div>
      {editable && <button type="button" className="btn-secondary mt-4" disabled={busy || !edit} onClick={save}>حفظ الوزن والضغط</button>}
      {!editable && <p className="mt-3 text-xs font-bold text-slate-500">الجلسة معتمدة أو مغلقة؛ القيم للعرض فقط.</p>}
      {message && <p className="mt-3 rounded-2xl bg-emerald-50 p-3 text-sm font-bold text-emerald-700">{message}</p>}
      {error && <p className="mt-3 rounded-2xl bg-red-50 p-3 text-sm font-bold text-red-700">{error}</p>}
    </Panel>
  )
}
