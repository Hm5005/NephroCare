import { useEffect, useState } from 'react'
import { Notice, PageHeader, Panel, TabBar } from '../components/shared'
import { api } from '../lib/api'
import { columnLabel, isTechnicalColumn, valueLabel } from '../lib/labels'
import { APP_NAME, escapeHtml, formatCell } from '../lib/shared'
import type { ApiRow, AuthState } from '../types'

// The patient's medical file as its own page. The server returns only the sections the user may read,
// so the tabs (and what gets printed) follow the user's permissions.

type SectionKey = 'patient' | 'sessions' | 'labs' | 'medications' | 'bags' | 'infection' | 'documents'

const SECTION_LABELS: Record<SectionKey, string> = {
  patient: 'البيانات الأساسية',
  sessions: 'الجلسات',
  labs: 'التحاليل',
  medications: 'الأدوية والمستهلكات',
  bags: 'شنط الدواء',
  infection: 'مكافحة العدوى',
  documents: 'المستندات',
}
const ORDER: SectionKey[] = ['patient', 'sessions', 'labs', 'medications', 'bags', 'infection', 'documents']

const visibleKeys = (rows: ApiRow[]) => rows.length ? Object.keys(rows[0]).filter((key) => !isTechnicalColumn(key) && key !== 'patientID') : []
const show = (value: unknown) => String(formatCell(valueLabel(value as never)) ?? '')

function sectionHtml(key: SectionKey, rows: ApiRow[]) {
  if (key === 'patient') {
    const row = rows[0] ?? {}
    return `<section><h2>${SECTION_LABELS[key]}</h2><div class="meta">${visibleKeys(rows).map((k) => `<div><span>${escapeHtml(columnLabel(k))}</span><b>${escapeHtml(show(row[k]) || '-')}</b></div>`).join('')}</div></section>`
  }
  if (!rows.length) return `<section><h2>${SECTION_LABELS[key]}</h2><p class="empty">لا توجد بيانات</p></section>`
  const keys = visibleKeys(rows)
  return `<section><h2>${SECTION_LABELS[key]} (${rows.length})</h2><table><thead><tr>${keys.map((k) => `<th>${escapeHtml(columnLabel(k))}</th>`).join('')}</tr></thead><tbody>${rows.map((row) => `<tr>${keys.map((k) => `<td>${escapeHtml(show(row[k]) || '-')}</td>`).join('')}</tr>`).join('')}</tbody></table></section>`
}

function printSections(patient: ApiRow, sections: Array<[SectionKey, ApiRow[]]>) {
  const popup = window.open('', '_blank', 'width=1100,height=800')
  if (!popup) throw new Error('تعذر فتح نافذة الطباعة. يرجى السماح بالنوافذ المنبثقة.')
  popup.document.open()
  popup.document.write(`<!doctype html><html lang="ar" dir="rtl"><head><meta charset="utf-8" /><title>الملف الطبي - ${escapeHtml(patient.fullNameAr ?? '')}</title>
<style>
  @page { size: A4; margin: 12mm; }
  body { margin: 0; font-family: Tahoma, Arial, sans-serif; color: #0f172a; }
  .actions { text-align: center; padding: 10px; background: #f1f5f9; }
  .actions button { border: 0; border-radius: 8px; padding: 8px 20px; font-weight: bold; background: #0284c7; color: #fff; cursor: pointer; }
  main { padding: 14px; }
  header { display: flex; justify-content: space-between; border-bottom: 3px solid #0284c7; padding-bottom: 10px; }
  h1 { margin: 0; color: #075985; font-size: 22px; }
  h2 { margin: 14px 0 8px; padding: 7px 10px; border-radius: 8px; background: #e0f2fe; color: #075985; font-size: 15px; }
  .meta { display: grid; grid-template-columns: repeat(4, 1fr); gap: 6px; }
  .meta div { border: 1px solid #cbd5e1; border-radius: 8px; padding: 6px; }
  .meta span { display: block; color: #64748b; font-size: 10px; }
  table { width: 100%; border-collapse: collapse; }
  th, td { border: 1px solid #cbd5e1; padding: 5px; font-size: 10.5px; text-align: right; vertical-align: top; }
  th { background: #f1f5f9; }
  section { break-inside: auto; }
  .empty { color: #64748b; border: 1px dashed #cbd5e1; padding: 8px; border-radius: 8px; }
  footer { margin-top: 14px; border-top: 1px solid #cbd5e1; padding-top: 6px; font-size: 10px; color: #64748b; display: flex; justify-content: space-between; }
  @media print { .actions { display: none; } }
</style></head><body>
<div class="actions"><button onclick="window.print()">طباعة</button></div>
<main>
<header><div><h1>الملف الطبي للمريض</h1><div>${escapeHtml(APP_NAME)}</div></div><div><b>${escapeHtml(patient.fullNameAr ?? '')}</b><br/>رقم الملف: ${escapeHtml(patient.medicalRecordNo ?? '-')}</div></header>
${sections.map(([key, rows]) => sectionHtml(key, rows)).join('')}
<footer><span>${escapeHtml(APP_NAME)}</span><span>تاريخ الطباعة: ${new Date().toLocaleString('ar-LY')}</span></footer>
</main></body></html>`)
  popup.document.close()
  popup.focus()
}

export function PatientFilePage({ auth, patientId, onBack, onEdit, onTimeline }: { auth: AuthState; patientId: number | null; onBack: () => void; onEdit: (id: number) => void; onTimeline: (id: number) => void }) {
  const [data, setData] = useState<Partial<Record<SectionKey, ApiRow[]>> | null>(null)
  const [tab, setTab] = useState<SectionKey>('patient')
  const [error, setError] = useState('')

  useEffect(() => {
    if (!patientId) return
    api<Partial<Record<SectionKey, ApiRow[]>>>(`/api/patients/${patientId}/medical-file`, {}, auth.token).then(setData).catch((err) => setError(err.message))
  }, [auth.token, patientId])

  const sections = ORDER.filter((key) => data?.[key] !== undefined).map((key) => [key, data?.[key] ?? []] as [SectionKey, ApiRow[]])
  const patient = data?.patient?.[0] ?? {}
  const rows = data?.[tab] ?? []
  const keys = visibleKeys(rows)

  const print = async (only?: SectionKey) => {
    try {
      // Records the print in the audit log; prints only the sections this user may read.
      await api(`/api/patients/${patientId}/medical-file?print=true`, {}, auth.token)
      printSections(patient, only ? sections.filter(([key]) => key === only) : sections)
    } catch (err) {
      setError(err instanceof Error ? err.message : 'تعذرت الطباعة')
    }
  }

  return (
    <div className="grid gap-6">
      <PageHeader
        title={String(patient.fullNameAr ?? 'الملف الطبي للمريض')}
        description={patient.medicalRecordNo ? `رقم الملف ${String(patient.medicalRecordNo)} — ${String(patient.patientStatus ?? '')} — ${String(patient.groupNameAr ?? '')}` : 'جاري تحميل الملف...'}
        actions={<>
          <button type="button" className="btn-secondary" onClick={onBack}>رجوع</button>
          {patientId && <button type="button" className="btn-secondary" onClick={() => onTimeline(patientId)}>الخط الزمني</button>}
          {patientId && auth.permissions.includes('PATIENT.MANAGE') && <button type="button" className="btn-secondary" onClick={() => onEdit(patientId)}>تعديل البيانات</button>}
          <button type="button" className="btn-secondary" onClick={() => print(tab)}>طباعة هذا التبويب</button>
          <button type="button" className="btn-primary" onClick={() => print()}>طباعة الملف</button>
        </>}
      >
        <TabBar tabs={sections.map(([key, list]) => [key, key === 'patient' ? SECTION_LABELS[key] : `${SECTION_LABELS[key]} (${list.length})`] as const)} active={tab} onChange={setTab} />
        <Notice error={error} />
      </PageHeader>

      <Panel>
        {tab === 'patient' ? (
          <div className="grid gap-3 sm:grid-cols-2 xl:grid-cols-4">
            {keys.map((key) => (
              <div key={key} className="rounded-2xl border border-slate-100 bg-slate-50 p-3">
                <span className="block text-xs font-bold text-slate-500">{columnLabel(key)}</span>
                <b className="mt-1 block text-sm">{show(patient[key]) || '-'}</b>
              </div>
            ))}
          </div>
        ) : (
          <div className="overflow-x-auto rounded-2xl border border-slate-200/80 bg-white">
            <table className="medical-table min-w-[760px]">
              <thead><tr>{keys.map((key) => <th key={key}>{columnLabel(key)}</th>)}</tr></thead>
              <tbody>
                {rows.map((row, index) => <tr key={index}>{keys.map((key) => <td key={key} className="max-w-[260px]">{show(row[key])}</td>)}</tr>)}
                {!rows.length && <tr><td className="p-5 text-center text-slate-500" colSpan={Math.max(keys.length, 1)}>لا توجد بيانات</td></tr>}
              </tbody>
            </table>
          </div>
        )}
      </Panel>
    </div>
  )
}
