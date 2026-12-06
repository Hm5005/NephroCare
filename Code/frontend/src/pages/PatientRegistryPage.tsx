import { useEffect, useState } from 'react'
import { Notice, Panel } from '../components/shared'
import { api } from '../lib/api'
import { downloadExcel, printTable, type ExportColumn } from '../lib/exportTable'
import type { ApiRow, AuthState } from '../types'

// Registry of every patient treated at the center, current and former, with the treatment period.
// From here: open the historical medical file, and archive documents that belong to it, including
// reports from other centers and hospitals (with the source and the date written on the document).

const s = (v: unknown) => (v == null ? '' : String(v))
const d = (v: unknown) => (v ? String(v).slice(0, 10) : '-')
const documentTypes = ['تقرير طبي', 'نتائج تحاليل', 'أشعة', 'تقرير غسيل من مركز آخر', 'رسالة تحويل', 'تقرير خروج من مستشفى', 'إقرار وموافقة', 'أخرى']

/** Opens an archived document in a new tab (the request carries the login token, so a plain link would not work). */
async function openDocument(token: string, id: number) {
  const tab = window.open('', '_blank')
  if (!tab) throw new Error('تعذر فتح نافذة جديدة. يرجى السماح بالنوافذ المنبثقة.')
  const response = await fetch(`/api/archive/documents/${id}/file`, { headers: { Authorization: `Bearer ${token}` } })
  if (!response.ok) {
    tab.close()
    const body = await response.json().catch(() => ({ message: 'تعذر فتح المستند' }))
    throw new Error(body.message || 'تعذر فتح المستند')
  }
  const url = URL.createObjectURL(await response.blob())
  tab.location.href = url
  setTimeout(() => URL.revokeObjectURL(url), 60_000)
}

export function PatientRegistryPage({ auth, onOpenFile }: { auth: AuthState; onOpenFile: (patientId: number) => void }) {
  const canArchive = auth.permissions.includes('PATIENT.ARCHIVE') || auth.permissions.includes('ARCHIVE.UPLOAD')
  const canOpenDocs = auth.permissions.includes('PATIENT.ARCHIVE') || auth.permissions.includes('ARCHIVE.OPEN')
  const canOpenFile = auth.permissions.includes('PATIENT.VIEW')
  const [rows, setRows] = useState<ApiRow[]>([])
  const [statuses, setStatuses] = useState<ApiRow[]>([])
  const [filter, setFilter] = useState({ scope: 'former', status: '', search: '' })
  const [selected, setSelected] = useState<ApiRow | null>(null)
  const [docs, setDocs] = useState<ApiRow[]>([])
  const [upload, setUpload] = useState({ title: '', type: documentTypes[0], source: '', date: '', external: true })
  const [file, setFile] = useState<File | null>(null)
  const [message, setMessage] = useState('')
  const [error, setError] = useState('')
  const [busy, setBusy] = useState(false)

  const load = async () => {
    const q = new URLSearchParams()
    if (filter.scope) q.set('scope', filter.scope)
    if (filter.status) q.set('status', filter.status)
    if (filter.search.trim()) q.set('search', filter.search.trim())
    const data = await api<{ patients: ApiRow[]; statuses: ApiRow[] }>(`/api/patient-registry?${q}`, {}, auth.token)
    setRows(data.patients)
    setStatuses(data.statuses)
  }

  useEffect(() => {
    const timer = setTimeout(() => load().catch((err) => setError(err.message)), 0)
    return () => clearTimeout(timer)
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [filter.scope, filter.status])

  const loadDocs = async (patient: ApiRow) => {
    setSelected(patient)
    setMessage('')
    setError('')
    setDocs(canOpenDocs ? await api<ApiRow[]>(`/api/patient-registry/${Number(patient.patientID)}/documents`, {}, auth.token) : [])
  }

  const submitUpload = async () => {
    if (!selected) return
    const errors: string[] = []
    if (!file) errors.push('اختر الملف.')
    if (upload.external && !upload.source.trim()) errors.push('اكتب اسم المركز أو المستشفى مصدر المستند.')
    if (upload.date && upload.date > new Date().toISOString().slice(0, 10)) errors.push('تاريخ المستند لا يكون في المستقبل.')
    if (errors.length) { setError(errors.join('\n')); return }
    const body = new FormData()
    body.append('patientId', String(selected.patientID))
    body.append('documentTitle', upload.title.trim() || file!.name)
    body.append('documentType', upload.type)
    body.append('isExternal', String(upload.external))
    if (upload.external) body.append('sourceFacilityName', upload.source.trim())
    if (upload.date) body.append('documentDate', upload.date)
    body.append('file', file!)
    setBusy(true)
    try {
      await api('/api/archive/documents/upload', { method: 'POST', body }, auth.token)
      setMessage('تمت أرشفة المستند في ملف المريض.')
      setError('')
      setUpload({ ...upload, title: '', date: '' })
      setFile(null)
      await Promise.all([loadDocs(selected), load()])
    } catch (err) {
      setError(err instanceof Error ? err.message : 'تعذر رفع المستند')
    } finally {
      setBusy(false)
    }
  }

  const columns: ExportColumn[] = [
    { key: 'medicalRecordNo', label: 'رقم الملف' },
    { key: 'fullNameAr', label: 'المريض' },
    { key: 'nationalNo', label: 'الرقم الوطني' },
    { key: 'statusNameAr', label: 'الحالة' },
    { key: 'firstSession', label: 'أول جلسة', format: (r) => d(r.firstSession) },
    { key: 'lastSession', label: 'آخر جلسة', format: (r) => d(r.lastSession) },
    { key: 'sessionsCount', label: 'عدد الجلسات' },
    { key: 'documentsCount', label: 'المستندات', format: (r) => `${s(r.documentsCount)}${Number(r.externalDocuments) ? ` (${s(r.externalDocuments)} من مراكز أخرى)` : ''}` },
  ]

  return (
    <div className="grid gap-6">
      <Panel>
        <div className="flex flex-wrap items-center gap-2">
          <div>
            <h2 className="text-xl font-black">سجل المرضى الذين عولجوا بالمركز</h2>
            <p className="mt-1 text-sm text-slate-500">المرضى الحاليون والسابقون (متوفى، محوّل، زراعة كلى، متوقف...) مع فترة العلاج، وفتح الملف الطبي التاريخي، وأرشفة مستندات من مراكز أخرى.</p>
          </div>
          <div className="mr-auto flex gap-2">
            <button className="btn-secondary" onClick={() => { try { printTable('سجل المرضى الذين عولجوا بالمركز', columns, rows) } catch (err) { setError((err as Error).message) } }}>طباعة</button>
            <button className="btn-secondary" onClick={() => downloadExcel('سجل-المرضى', columns, rows)}>Excel</button>
          </div>
        </div>
        <div className="mt-4 flex flex-wrap items-center gap-2">
          <div className="flex gap-1 rounded-2xl bg-slate-100 p-1 text-sm font-black">
            {[['former', 'السابقون'], ['current', 'الحاليون'], ['', 'الكل']].map(([id, label]) => (
              <button key={id} type="button" onClick={() => setFilter({ ...filter, scope: id, status: '' })} className={`rounded-xl px-4 py-2 ${filter.scope === id ? 'bg-white text-sky-700 shadow' : 'text-slate-600'}`}>{label}</button>
            ))}
          </div>
          <select className="input w-52" value={filter.status} onChange={(e) => setFilter({ ...filter, status: e.target.value })}>
            <option value="">كل الحالات</option>
            {statuses.map((x) => <option key={s(x.code)} value={s(x.code)}>{s(x.name)}</option>)}
          </select>
          <input className="input w-72" value={filter.search} onChange={(e) => setFilter({ ...filter, search: e.target.value })} onKeyDown={(e) => { if (e.key === 'Enter') load().catch((err) => setError(err.message)) }} placeholder="الاسم، رقم الملف، الرقم الوطني، الهاتف" />
          <button className="btn-secondary" onClick={() => load().catch((err) => setError(err.message))}>بحث</button>
          <span className="text-sm font-bold text-slate-500">{rows.length} مريض</span>
        </div>
        {!selected && <div className="mt-3"><Notice message={message} error={error} /></div>}
      </Panel>

      {selected && (
        <Panel>
          <div className="flex flex-wrap items-center gap-2">
            <h3 className="text-lg font-black">مستندات {s(selected.fullNameAr)} ({s(selected.medicalRecordNo)})</h3>
            <div className="mr-auto flex gap-2">
              {canOpenFile && <button className="btn-primary" onClick={() => onOpenFile(Number(selected.patientID))}>الملف الطبي التاريخي</button>}
              <button className="btn-secondary" onClick={() => setSelected(null)}>إغلاق</button>
            </div>
          </div>
          <div className="mt-3"><Notice message={message} error={error} /></div>
          {canArchive && (
            <div className="mt-4 grid gap-3 rounded-2xl border border-slate-200 bg-slate-50 p-4 md:grid-cols-3">
              <label className="flex items-center gap-2 text-sm font-bold md:col-span-3"><input type="checkbox" checked={upload.external} onChange={(e) => setUpload({ ...upload, external: e.target.checked })} />المستند من مركز أو مستشفى آخر</label>
              {upload.external && <input className="input" value={upload.source} onChange={(e) => setUpload({ ...upload, source: e.target.value })} placeholder="اسم المركز أو المستشفى *" />}
              <select className="input" value={upload.type} onChange={(e) => setUpload({ ...upload, type: e.target.value })}>{documentTypes.map((t) => <option key={t}>{t}</option>)}</select>
              <input className="input" value={upload.title} onChange={(e) => setUpload({ ...upload, title: e.target.value })} placeholder="عنوان المستند" />
              <label className="grid gap-1 text-sm font-bold">تاريخ المستند<input className="input" type="date" value={upload.date} onChange={(e) => setUpload({ ...upload, date: e.target.value })} /></label>
              <label className="grid gap-1 text-sm font-bold">الملف (PDF أو صورة أو مستند)<input className="input" type="file" accept=".pdf,.png,.jpg,.jpeg,.bmp,.tif,.tiff,.doc,.docx,.xls,.xlsx,.txt,.dcm" onChange={(e) => setFile(e.target.files?.[0] ?? null)} /></label>
              <div className="flex items-end"><button className="btn-primary" disabled={busy} onClick={submitUpload}>أرشفة في ملف المريض</button></div>
            </div>
          )}
          <div className="mt-4 overflow-x-auto rounded-2xl border border-slate-200/80 bg-white">
            <table className="medical-table min-w-[900px]">
              <thead><tr><th>الرمز</th><th>العنوان</th><th>النوع</th><th>تاريخ المستند</th><th>المصدر</th><th>رُفع بواسطة</th><th></th></tr></thead>
              <tbody>
                {docs.map((x) => (
                  <tr key={s(x.patientDocumentID)}>
                    <td>{s(x.documentCode)}</td>
                    <td>{s(x.documentTitle)}</td>
                    <td>{s(x.documentType)}</td>
                    <td>{d(x.documentDate ?? x.uploadedAt)}</td>
                    <td>{x.isExternal ? <span className="rounded-full bg-violet-100 px-2 py-0.5 text-xs font-black text-violet-800">{s(x.sourceFacilityName) || 'مركز آخر'}</span> : 'المركز'}</td>
                    <td>{s(x.uploadedBy)}</td>
                    <td>{canOpenDocs && <button className="btn-secondary" onClick={() => openDocument(auth.token, Number(x.patientDocumentID)).catch((err) => setError(err.message))}>فتح</button>}</td>
                  </tr>
                ))}
                {!docs.length && <tr><td colSpan={7} className="p-5 text-center text-slate-500">{canOpenDocs ? 'لا توجد مستندات مؤرشفة' : 'لا تملك صلاحية عرض المستندات'}</td></tr>}
              </tbody>
            </table>
          </div>
        </Panel>
      )}

      <Panel>
        <div className="overflow-x-auto rounded-2xl border border-slate-200/80 bg-white">
          <table className="medical-table min-w-[1000px]">
            <thead><tr>{columns.map((c) => <th key={c.key}>{c.label}</th>)}<th></th></tr></thead>
            <tbody>
              {rows.map((r) => (
                <tr key={s(r.patientID)} className={selected?.patientID === r.patientID ? 'bg-sky-50' : ''}>
                  {columns.map((c) => <td key={c.key}>{c.format ? c.format(r) : s(r[c.key])}</td>)}
                  <td className="whitespace-nowrap">
                    {canOpenFile && <button className="btn-secondary" onClick={() => onOpenFile(Number(r.patientID))}>الملف الطبي</button>}
                    {(canOpenDocs || canArchive) && <button className="btn-secondary mr-2" onClick={() => loadDocs(r).catch((err) => setError(err.message))}>المستندات</button>}
                  </td>
                </tr>
              ))}
              {!rows.length && <tr><td colSpan={columns.length + 1} className="p-5 text-center text-slate-500">لا يوجد مرضى بهذه الحالة</td></tr>}
            </tbody>
          </table>
        </div>
      </Panel>
    </div>
  )
}
