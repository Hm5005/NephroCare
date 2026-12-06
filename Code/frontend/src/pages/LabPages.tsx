import { Plus, Printer } from 'lucide-react'
import { useEffect, useState } from 'react'
import type { FormEvent, ReactNode } from 'react'
import { MiniMetric, Notice, PageHeader, Panel, PatientContextBar } from '../components/shared'
import { api, ApiError } from '../lib/api'
import { APP_NAME, escapeHtml } from '../lib/shared'
import type { AntibioticSensitivityRow, AuthState, LabLookups, LabOfficialReport, LabOrderDetails, LabOrderListItem, LabOrderTestDetails, OrganismRow, UrineComponent, UrineEsResult } from '../types'
import { askConfirm, askReason } from '../lib/dialogs'
import { valueLabel } from '../lib/labels'

// Saving over an approved result: the server asks for a reason (and checks the permission); ask once and retry.
async function withEditReason(run: (editReason: string | null) => Promise<unknown>) {
  try {
    return await run(null)
  } catch (err) {
    if (!(err instanceof ApiError) || err.code !== 'EDIT_REASON_REQUIRED') throw err
    const reason = await askReason('هذه النتيجة معتمدة. اكتب سبب التعديل، وسيسجل مع القيم السابقة في سجل التدقيق:', { title: 'تعديل نتيجة معتمدة', confirmLabel: 'حفظ التعديل', minLength: 5 })
    if (!reason) throw new Error('لم يتم حفظ التعديل على النتيجة المعتمدة.')
    return await run(reason)
  }
}

// Flag a simple numeric result from its ranges as the lab types it (the server flags it again on save).
function liveFlag(test: LabOrderTestDetails): 'critical' | 'abnormal' | 'normal' | 'none' {
  const value = test.numericValue
  if (value == null || Number.isNaN(value)) return test.isCritical ? 'critical' : test.isAbnormal ? 'abnormal' : 'none'
  if ((test.criticalLow != null && value < test.criticalLow) || (test.criticalHigh != null && value > test.criticalHigh)) return 'critical'
  if ((test.normalLow != null && value < test.normalLow) || (test.normalHigh != null && value > test.normalHigh)) return 'abnormal'
  return 'normal'
}


async function printOfficialLabReport(auth: AuthState, orderId: number) {
  const report = await api<LabOfficialReport>(`/api/lab/orders/${orderId}/official-report`, {}, auth.token)
  const popup = window.open('', '_blank', 'width=980,height=760')
  if (!popup) throw new Error('تعذر فتح نافذة التقرير. تأكد من السماح بالنوافذ المنبثقة.')
  popup.document.open()
  popup.document.write(buildOfficialLabReportHtml(report))
  popup.document.close()
  popup.focus()
}

function reportDate(value?: string) {
  return value ? new Date(value).toLocaleString('ar-LY') : '-'
}

function buildOfficialLabReportHtml(report: LabOfficialReport) {
  const h = report.header
  const approved = report.tests.find((test) => test.verifiedByName || test.enteredByName)
  const approvedBy = approved?.verifiedByName || approved?.enteredByName || '-'
  const approvedAt = approved?.verifiedAt || approved?.enteredAt
  const rows = report.tests.map((test) => {
    const childRows = test.isComposite
      ? test.components.map((component) => `
          <tr>
            <td>${escapeHtml(component.componentNameAr)}</td>
            <td class="value">${escapeHtml(component.numericValue ?? component.valueText ?? '-')}</td>
            <td>${escapeHtml(component.normalRange || '-')}</td>
            <td>${escapeHtml(component.criticalRange || '-')}</td>
            <td class="${component.isCritical ? 'critical' : component.isAbnormal ? 'abnormal' : 'normal'}">${component.isCritical ? 'حرج' : component.isAbnormal ? 'غير طبيعي' : 'طبيعي'}</td>
            <td>${escapeHtml(component.notes || '')}</td>
          </tr>`).join('')
      : `
          <tr>
            <td>${escapeHtml(test.testNameAr)}</td>
            <td class="value">${escapeHtml(test.numericValue ?? test.textValue ?? '-')}</td>
            <td>-</td>
            <td>-</td>
            <td class="${test.isCritical ? 'critical' : test.isAbnormal ? 'abnormal' : 'normal'}">${test.isCritical ? 'حرج' : test.isAbnormal ? 'غير طبيعي' : 'طبيعي'}</td>
            <td>${escapeHtml(test.interpretationText || test.recommendationText || '')}</td>
          </tr>`
    return `
      <section class="test-block">
        <div class="test-title">
          <span>${escapeHtml(test.testNameAr)}</span>
          <small>${escapeHtml(test.testCode)} | ${escapeHtml(test.resultStatus)}</small>
        </div>
        <table>
          <thead>
            <tr><th>الفحص</th><th>النتيجة</th><th>المدى الطبيعي</th><th>الحد الحرج</th><th>الحالة</th><th>ملاحظات</th></tr>
          </thead>
          <tbody>${childRows}</tbody>
        </table>
        ${(test.interpretationText || test.recommendationText) ? `
          <div class="notes">
            ${test.interpretationText ? `<p><b>التفسير:</b> ${escapeHtml(test.interpretationText)}</p>` : ''}
            ${test.recommendationText ? `<p><b>التوصية:</b> ${escapeHtml(test.recommendationText)}</p>` : ''}
          </div>` : ''}
      </section>`
  }).join('')

  return `<!doctype html>
<html lang="ar" dir="rtl">
<head>
  <meta charset="utf-8" />
  <title>تقرير مختبر رسمي - ${escapeHtml(h.labOrderNo)}</title>
  <style>
    @page { size: A4; margin: 14mm; }
    * { box-sizing: border-box; }
    body { margin: 0; font-family: Tahoma, Arial, sans-serif; color: #0f172a; background: #fff; }
    .report { min-height: 100vh; display: flex; flex-direction: column; gap: 14px; }
    .letterhead { border-bottom: 3px solid #0369a1; padding-bottom: 12px; display: grid; grid-template-columns: 1fr auto 1fr; align-items: center; gap: 16px; }
    .brand { text-align: center; }
    .brand h1 { margin: 0; font-size: 22px; color: #075985; }
    .brand p { margin: 4px 0 0; font-size: 12px; color: #475569; }
    .stamp { border: 2px solid #0ea5e9; border-radius: 12px; padding: 10px 14px; text-align: center; color: #075985; font-weight: 800; }
    .meta { display: grid; grid-template-columns: repeat(4, 1fr); gap: 8px; border: 1px solid #cbd5e1; padding: 10px; border-radius: 10px; background: #f8fafc; }
    .meta div { font-size: 12px; }
    .meta b { display: block; margin-top: 3px; font-size: 13px; color: #020617; }
    .title { text-align: center; border: 1px solid #0ea5e9; color: #075985; padding: 8px; font-size: 18px; font-weight: 900; border-radius: 10px; }
    .test-block { break-inside: avoid; margin-top: 10px; }
    .test-title { display: flex; justify-content: space-between; align-items: center; background: #e0f2fe; color: #075985; border: 1px solid #bae6fd; padding: 8px 10px; border-radius: 10px 10px 0 0; font-weight: 900; }
    .test-title small { color: #334155; font-weight: 700; direction: ltr; }
    table { width: 100%; border-collapse: collapse; table-layout: fixed; }
    th, td { border: 1px solid #cbd5e1; padding: 7px; font-size: 12px; vertical-align: top; word-wrap: break-word; }
    th { background: #f1f5f9; color: #334155; }
    .value { font-weight: 900; direction: ltr; text-align: center; }
    .critical { color: #b91c1c; font-weight: 900; background: #fee2e2; }
    .abnormal { color: #b45309; font-weight: 900; background: #fef3c7; }
    .normal { color: #047857; font-weight: 900; background: #dcfce7; }
    .notes { border: 1px solid #cbd5e1; border-top: 0; padding: 8px 10px; font-size: 12px; }
    .notes p { margin: 4px 0; }
    .approval { margin-top: auto; display: grid; grid-template-columns: 1fr 1fr 1fr; gap: 14px; padding-top: 28px; break-inside: avoid; }
    .sign-box { min-height: 98px; border: 1px solid #94a3b8; border-radius: 10px; padding: 10px; }
    .sign-line { margin-top: 32px; border-top: 1px solid #0f172a; padding-top: 6px; text-align: center; font-weight: 800; }
    .footer { border-top: 1px solid #cbd5e1; padding-top: 8px; font-size: 11px; color: #64748b; display: flex; justify-content: space-between; }
    .actions { position: sticky; top: 0; background: #fff; padding: 10px; display: flex; gap: 8px; justify-content: center; border-bottom: 1px solid #e2e8f0; }
    .actions button { border: 0; border-radius: 10px; padding: 10px 18px; font-weight: 800; cursor: pointer; }
    .print { background: #0284c7; color: white; }
    .close { background: #e2e8f0; color: #0f172a; }
    @media print { .actions { display: none; } body { -webkit-print-color-adjust: exact; print-color-adjust: exact; } }
  </style>
</head>
<body>
  <div class="actions"><button class="print" onclick="window.print()">طباعة التقرير الرسمي</button><button class="close" onclick="window.close()">إغلاق</button></div>
  <main class="report">
    <header class="letterhead">
      <div><b>${escapeHtml(APP_NAME)}</b><p>Laboratory Information System</p></div>
      <div class="brand"><h1>تقرير نتائج المختبر</h1><p>Official Laboratory Result Report</p></div>
      <div class="stamp">تقرير رسمي<br/>${escapeHtml(h.labOrderNo)}</div>
    </header>
    <div class="title">نتائج التحاليل الطبية</div>
    <section class="meta">
      <div>اسم المريض<b>${escapeHtml(h.patientName)}</b></div>
      <div>رقم الملف<b>${escapeHtml(h.medicalRecordNo || '-')}</b></div>
      <div>العمر / الجنس<b>${escapeHtml(`${h.age ?? '-'} / ${h.gender ?? '-'}`)}</b></div>
      <div>الطبيب المسؤول<b>${escapeHtml(h.doctorName || '-')}</b></div>
      <div>رقم الطلب<b>${escapeHtml(h.labOrderNo)}</b></div>
      <div>تاريخ الطلب<b>${reportDate(h.orderedAt)}</b></div>
      <div>الجلسة / الوردية<b>${escapeHtml(`${h.sessionNo || '-'} / ${h.dialysisShift || '-'}`)}</b></div>
      <div>حالة العدوى<b>${escapeHtml(h.infectionStatus || '-')}</b></div>
    </section>
    ${h.clinicalNotes ? `<section class="notes"><b>ملاحظات سريرية:</b> ${escapeHtml(h.clinicalNotes)}</section>` : ''}
    ${rows}
    <section class="approval">
      <div class="sign-box">
        <b>فني المختبر / مدخل النتيجة</b>
        <div class="sign-line">${escapeHtml(approved?.enteredByName || approvedBy)}</div>
      </div>
      <div class="sign-box">
        <b>اعتماد النتيجة</b>
        <p>الاسم: ${escapeHtml(approvedBy)}</p>
        <p>التاريخ: ${reportDate(approvedAt)}</p>
        <div class="sign-line">التوقيع والختم</div>
      </div>
      <div class="sign-box">
        <b>الطبيب المستلم</b>
        <div class="sign-line">${escapeHtml(h.doctorName || '')}</div>
      </div>
    </section>
    <footer class="footer"><span>هذا التقرير صادر من ${escapeHtml(APP_NAME)}</span><span>Printed: ${new Date().toLocaleString('ar-LY')}</span></footer>
  </main>
</body>
</html>`
}

// Lab management: search and filter orders, open one to enter or correct results, print one report or
// several at once (one file, each order on its own page).
export function LabOrdersPage({ auth, criticalOnly, onAdd, onEdit }: { auth: AuthState; criticalOnly?: boolean; onAdd: () => void; onEdit: (id: number) => void }) {
  const [orders, setOrders] = useState<LabOrderListItem[]>([])
  const [filters, setFilters] = useState({ search: '', status: '', from: '', to: '', onlyCritical: Boolean(criticalOnly) })
  const [selected, setSelected] = useState<number[]>([])
  const [error, setError] = useState('')
  const [busy, setBusy] = useState(false)
  const canManage = auth.permissions.includes('LAB.MANAGE')

  const load = async (f = filters) => {
    const params = new URLSearchParams()
    if (f.search.trim()) params.set('search', f.search.trim())
    if (f.status) params.set('status', f.status)
    if (f.from) params.set('from', f.from)
    if (f.to) params.set('to', f.to)
    if (f.onlyCritical) params.set('criticalOnly', 'true')
    const suffix = params.toString() ? `?${params}` : ''
    setOrders(await api<LabOrderListItem[]>(`/api/lab/orders${suffix}`, {}, auth.token))
    setSelected([])
  }

  useEffect(() => {
    const next = { ...filters, onlyCritical: Boolean(criticalOnly) }
    const timer = setTimeout(() => { setFilters(next); load(next).catch((err) => setError(err.message)) }, 0)
    return () => clearTimeout(timer)
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [criticalOnly])

  const cancelOrder = async (id: number) => {
    if (!await askConfirm('هل تريد إلغاء طلب التحاليل؟')) return
    try {
      await api(`/api/lab/orders/${id}`, { method: 'DELETE' }, auth.token)
      await load()
    } catch (err) {
      setError(err instanceof Error ? err.message : 'تعذر إلغاء الطلب')
    }
  }

  const printMany = async (ids: number[]) => {
    if (!ids.length) { setError('اختر طلبا واحدا على الأقل للطباعة.'); return }
    setBusy(true)
    setError('')
    try {
      const reports = await Promise.all(ids.map((id) => api<LabOfficialReport>(`/api/lab/orders/${id}/official-report`, {}, auth.token)))
      const popup = window.open('', '_blank', 'width=980,height=760')
      if (!popup) throw new Error('تعذر فتح نافذة الطباعة. تأكد من السماح بالنوافذ المنبثقة.')
      popup.document.open()
      popup.document.write(combineReports(reports.map(buildOfficialLabReportHtml)))
      popup.document.close()
      popup.focus()
    } catch (err) {
      setError(err instanceof Error ? err.message : 'تعذرت الطباعة')
    } finally {
      setBusy(false)
    }
  }

  const allSelected = orders.length > 0 && selected.length === orders.length
  const toggle = (id: number) => setSelected((list) => list.includes(id) ? list.filter((x) => x !== id) : [...list, id])
  const statusOptions: Array<[string, string]> = [['', 'كل الحالات'], ['ORDERED', valueLabel('ORDERED') as string], ['PROCESSING', valueLabel('PROCESSING') as string], ['RESULTED', valueLabel('RESULTED') as string], ['CANCELLED', valueLabel('CANCELLED') as string]]

  return (
    <div className="grid gap-6">
      <PageHeader
        title="إدارة التحاليل"
        description="بحث وتصفية طلبات التحاليل، فتح الطلب لإدخال النتائج أو تعديلها، وطباعة تقرير واحد أو عدة تقارير في ملف واحد (كل طلب في صفحة)."
        actions={auth.permissions.includes('LAB.MANAGE') || auth.permissions.includes('SESSION.ORDERS') ? <button onClick={onAdd} className="btn-primary inline-flex items-center gap-2"><Plus className="h-4 w-4" />طلب تحليل جديد</button> : null}
      >
        <form className="mt-4 grid gap-2 md:grid-cols-[2fr_1fr_1fr_1fr_auto_auto]" onSubmit={(event) => { event.preventDefault(); load().catch((err) => setError(err.message)) }}>
          <input className="input" value={filters.search} onChange={(e) => setFilters({ ...filters, search: e.target.value })} placeholder="بحث برقم الطلب أو المريض أو رقم الملف" />
          <select className="input" value={filters.status} onChange={(e) => setFilters({ ...filters, status: e.target.value })}>{statusOptions.map(([v, l]) => <option key={v} value={v}>{l}</option>)}</select>
          <label className="grid text-xs font-bold text-slate-500">من<input className="input" type="date" value={filters.from} onChange={(e) => setFilters({ ...filters, from: e.target.value })} /></label>
          <label className="grid text-xs font-bold text-slate-500">إلى<input className="input" type="date" value={filters.to} onChange={(e) => setFilters({ ...filters, to: e.target.value })} /></label>
          <label className="flex items-center gap-2 rounded-2xl border border-slate-200 px-4 text-sm font-bold text-slate-700"><input type="checkbox" checked={filters.onlyCritical} onChange={(e) => setFilters({ ...filters, onlyCritical: e.target.checked })} />الحرجة فقط</label>
          <button className="btn-secondary">بحث</button>
        </form>
        <div className="mt-3 flex flex-wrap items-center gap-2">
          <span className="text-sm font-bold text-slate-600">المحدد: {selected.length} من {orders.length}</span>
          <button type="button" className="btn-primary inline-flex items-center gap-2" disabled={busy || !selected.length} onClick={() => printMany(selected)}><Printer className="h-4 w-4" />طباعة المحدد في ملف واحد</button>
        </div>
        <Notice error={error} />
      </PageHeader>
      <Panel>
        <div className="overflow-x-auto rounded-2xl border border-slate-200">
          <table className="medical-table min-w-[940px]">
            <thead>
              <tr>
                <th><input type="checkbox" checked={allSelected} onChange={() => setSelected(allSelected ? [] : orders.map((o) => o.labOrderId))} aria-label="تحديد الكل" /></th>
                <th>رقم الطلب</th><th>المريض</th><th>الجلسة</th><th>تاريخ الطلب</th><th>النتائج</th><th>الحالة</th><th>الأولوية</th><th>الإجراءات</th>
              </tr>
            </thead>
            <tbody>
              {orders.map((order) => (
                <tr key={order.labOrderId}>
                  <td><input type="checkbox" checked={selected.includes(order.labOrderId)} onChange={() => toggle(order.labOrderId)} aria-label={`تحديد ${order.labOrderNo}`} /></td>
                  <td className="font-black">{order.labOrderNo}</td>
                  <td>{order.patientName}<small className="block text-slate-500">{order.medicalRecordNo || ''}</small></td>
                  <td>{order.sessionNo || '-'}</td>
                  <td>{order.orderedAt ? new Date(order.orderedAt).toLocaleString('ar-LY') : '-'}</td>
                  <td>{order.resultedCount} / {order.testCount}</td>
                  <td>{valueLabel(order.orderStatus)}</td>
                  <td>{valueLabel(order.priorityCode)}</td>
                  <td>
                    <div className="flex flex-wrap gap-2">
                      <button onClick={() => onEdit(order.labOrderId)} className="rounded-xl bg-sky-50 px-3 py-2 text-xs font-black text-sky-700">{auth.permissions.includes('LAB.RESULTS') ? 'فتح وتعديل' : 'عرض'}</button>
                      <button onClick={() => printMany([order.labOrderId])} className="rounded-xl bg-slate-100 px-3 py-2 text-xs font-black text-slate-700">طباعة</button>
                      {canManage && <button onClick={() => cancelOrder(order.labOrderId)} className="rounded-xl bg-red-50 px-3 py-2 text-xs font-black text-red-700">إلغاء</button>}
                    </div>
                  </td>
                </tr>
              ))}
              {!orders.length && <tr><td colSpan={9} className="p-6 text-center text-slate-500">لا توجد طلبات مطابقة</td></tr>}
            </tbody>
          </table>
        </div>
      </Panel>
    </div>
  )
}

/** Joins several full report pages into one printable file, each report starting on a new page. */
function combineReports(pages: string[]) {
  const parser = new DOMParser()
  const docs = pages.map((html) => parser.parseFromString(html, 'text/html'))
  const style = docs[0]?.querySelector('style')?.outerHTML ?? ''
  const bodies = docs.map((doc, index) => {
    doc.querySelectorAll('.actions').forEach((el) => el.remove())
    return `<div style="${index < docs.length - 1 ? 'page-break-after: always; break-after: page;' : ''}">${doc.body.innerHTML}</div>`
  })
  return `<!doctype html><html lang="ar" dir="rtl"><head><meta charset="utf-8" /><title>تقارير التحاليل (${pages.length})</title>${style}
<style>.bulk-actions { text-align: center; padding: 10px; background: #f1f5f9; } .bulk-actions button { border: 0; border-radius: 8px; padding: 8px 20px; font-weight: bold; background: #0284c7; color: #fff; cursor: pointer; } @media print { .bulk-actions { display: none; } }</style>
</head><body><div class="bulk-actions"><button onclick="window.print()">طباعة ${pages.length} تقرير</button></div>${bodies.join('')}</body></html>`
}

function fixedResultOptions(test: Pick<LabOrderTestDetails, 'testCode' | 'testNameAr'>) {
  const code = (test.testCode || '').toUpperCase()
  const name = (test.testNameAr || '').toUpperCase()
  if (['HIV', 'HCV', 'HBV', 'HBSAG', 'HCV_AB', 'HIV_AG_AB'].some((x) => code.includes(x) || name.includes(x))) {
    return ['Negative', 'Positive', 'Reactive', 'Non Reactive', 'Indeterminate']
  }
  // Only blood-group tests (BLOOD_UREA must not match).
  if (code.includes('BLOOD_GROUP') || code === 'ABO' || name.includes('BLOOD GROUP') || test.testNameAr.includes('فصيلة')) {
    return ['O+', 'O-', 'A+', 'A-', 'B+', 'B-', 'AB+', 'AB-']
  }
  if (code.includes('PREG') || name.includes('PREGNANCY') || test.testNameAr.includes('حمل')) {
    return ['Negative', 'Positive']
  }
  if (code.includes('CULTURE') || name.includes('CULTURE') || test.testNameAr.includes('زراعة')) {
    return ['No Growth', 'Growth', 'Contaminated', 'Pending']
  }
  return null
}

export function LabOrderFormPage({ auth, labOrderId, initialSessionId, onBack }: { auth: AuthState; labOrderId: number | null; initialSessionId?: number | null; onBack: () => void }) {
  const [lookups, setLookups] = useState<LabLookups | null>(null)
  const [order, setOrder] = useState<LabOrderDetails | null>(null)
  const [urineEs, setUrineEs] = useState<UrineEsResult | null>(null)
  const [compositeCode, setCompositeCode] = useState<string | null>(null)
  const [dialysisSessionId, setDialysisSessionId] = useState<number | ''>('')
  const [selectedTests, setSelectedTests] = useState<number[]>([])
  const [clinicalNotes, setClinicalNotes] = useState('')
  const [priorityCode, setPriorityCode] = useState('ROUTINE')
  const [message, setMessage] = useState('')
  const [error, setError] = useState('')

  useEffect(() => {
    api<LabLookups>('/api/lab/lookups', {}, auth.token).then(setLookups).catch((err) => setError(err.message))
    if (labOrderId) api<LabOrderDetails>(`/api/lab/orders/${labOrderId}`, {}, auth.token).then(setOrder).catch((err) => setError(err.message))
  }, [auth.token, labOrderId])

  useEffect(() => {
    if (!labOrderId && initialSessionId) setDialysisSessionId(initialSessionId)
  }, [initialSessionId, labOrderId])

  useEffect(() => {
    const specialCode = order?.tests.find((test) => ['URINE_ES', 'CULTURE_SENSITIVITY', 'ABG'].includes(test.testCode))?.testCode ?? null
    setCompositeCode(specialCode)
    if (!labOrderId || !specialCode) {
      setUrineEs(null)
      return
    }
    const endpoint = specialCode === 'URINE_ES'
      ? `/api/lab/orders/${labOrderId}/urine-es`
      : `/api/lab/orders/${labOrderId}/composite/${specialCode}`
    api<UrineEsResult>(endpoint, {}, auth.token)
      .then(setUrineEs)
      .catch((err) => setError(err.message))
  }, [auth.token, labOrderId, order])

  const createOrder = async (event: FormEvent) => {
    event.preventDefault()
    setMessage('')
    setError('')
    try {
      await api('/api/lab/orders', {
        method: 'POST',
        body: JSON.stringify({ dialysisSessionId, priorityCode, clinicalNotes, labTestIds: selectedTests }),
      }, auth.token)
      setMessage('تم إنشاء طلب التحاليل')
      setDialysisSessionId('')
      setSelectedTests([])
      setClinicalNotes('')
    } catch (err) {
      setError(err instanceof Error ? err.message : 'تعذر إنشاء طلب التحاليل')
    }
  }

  const saveResults = async (event: FormEvent) => {
    event.preventDefault()
    if (!order) return
    setMessage('')
    setError('')
    try {
      await withEditReason((editReason) => api(`/api/lab/orders/${order.labOrderId}/results`, {
        method: 'PUT',
        body: JSON.stringify({
          editReason,
          results: order.tests.map((test) => ({
            labOrderTestId: test.labOrderTestId,
            numericValue: test.numericValue ?? null,
            textValue: test.textValue ?? null,
            interpretationText: test.interpretationText ?? null,
            recommendationText: test.recommendationText ?? null,
          })),
        }),
      }, auth.token))
      setMessage('تم حفظ نتائج التحاليل')
    } catch (err) {
      setError(err instanceof Error ? err.message : 'تعذر حفظ النتائج')
    }
  }

  const approveResults = async () => {
    if (!order) return
    setMessage('')
    setError('')
    try {
      await api(`/api/lab/orders/${order.labOrderId}/approve`, { method: 'PUT' }, auth.token)
      setMessage('تم اعتماد النتائج، وسيظهر اسم المعتمد أسفل التقرير الرسمي')
      setOrder(await api<LabOrderDetails>(`/api/lab/orders/${order.labOrderId}`, {}, auth.token))
    } catch (err) {
      setError(err instanceof Error ? err.message : 'تعذر اعتماد النتائج')
    }
  }

  const printReport = async () => {
    if (!labOrderId) return
    setError('')
    try {
      await printOfficialLabReport(auth, labOrderId)
    } catch (err) {
      setError(err instanceof Error ? err.message : 'تعذر فتح التقرير الرسمي')
    }
  }

  const toggleTest = (id: number) => setSelectedTests((current) => current.includes(id) ? current.filter((x) => x !== id) : [...current, id])
  const updateTest = (index: number, patch: Partial<LabOrderTestDetails>) => {
    if (!order) return
    setOrder({ ...order, tests: order.tests.map((item, i) => i === index ? { ...item, ...patch } : item) })
  }

  return (
    <Panel>
      <PatientContextBar auth={auth} patientId={order?.patientId} />
      <div className="mb-5 flex items-center justify-between">
        <div>
          <h2 className="text-xl font-black">{labOrderId ? 'إدخال نتائج التحاليل' : 'إنشاء طلب تحاليل'}</h2>
          <p className="mt-1 text-sm text-slate-500">الطلب مرتبط بملف جلسة، والنتائج تظهر للطبيب ضمن متابعة المريض.</p>
        </div>
        <button type="button" onClick={onBack} className="btn-secondary">رجوع</button>
      </div>
      {message && <div className="mb-4 rounded-2xl bg-emerald-50 p-3 text-sm font-bold text-emerald-700">{message}</div>}
      {error && <div className="mb-4 rounded-2xl bg-red-50 p-3 text-sm font-bold text-red-700">{error}</div>}

      {!labOrderId ? (
        <form onSubmit={createOrder} className="grid gap-5">
          <div className="grid gap-4 md:grid-cols-2">
            <label className="field">
              ملف الجلسة
              <select className="input" value={dialysisSessionId} onChange={(e) => setDialysisSessionId(Number(e.target.value) || '')}>
                <option value="">اختر الجلسة</option>
                {lookups?.activeSessions.map((session) => <option key={session.id} value={session.id}>{session.name}</option>)}
              </select>
            </label>
            <label className="field">
              الأولوية
              <select className="input" value={priorityCode} onChange={(e) => setPriorityCode(e.target.value)}>
                <option value="ROUTINE">روتيني</option>
                <option value="URGENT">عاجل</option>
                <option value="STAT">طارئ</option>
              </select>
            </label>
          </div>
          <label className="field">ملاحظات سريرية<textarea className="input min-h-20" value={clinicalNotes} onChange={(e) => setClinicalNotes(e.target.value)} /></label>
          <div className="grid gap-3 md:grid-cols-3">
            {lookups?.tests.map((test) => (
              <label key={test.labTestId} className="rounded-2xl border border-slate-200 p-3 text-sm font-bold">
                <input className="ml-2" type="checkbox" checked={selectedTests.includes(test.labTestId)} onChange={() => toggleTest(test.labTestId)} />
                {test.testNameAr}
                <small className="mt-1 block text-slate-500">{test.categoryNameAr}</small>
              </label>
            ))}
          </div>
          <button className="btn-primary w-fit px-8">إنشاء الطلب</button>
        </form>
      ) : urineEs && compositeCode === 'URINE_ES' ? (
        <UrineEsForm
          auth={auth}
          orderId={labOrderId}
          data={urineEs}
          setData={setUrineEs}
          setMessage={setMessage}
          setError={setError}
        />
      ) : urineEs && compositeCode === 'CULTURE_SENSITIVITY' ? (
        <CultureSensitivityForm auth={auth} orderId={labOrderId} data={urineEs} setData={setUrineEs} setMessage={setMessage} setError={setError} />
      ) : urineEs && compositeCode === 'ABG' ? (
        <AbgForm auth={auth} orderId={labOrderId} data={urineEs} setData={setUrineEs} setMessage={setMessage} setError={setError} />
      ) : (
        <form onSubmit={saveResults} className="grid gap-4">
          <div className="rounded-2xl bg-slate-50 p-4 text-sm">
            <b>{order?.labOrderNo}</b>
            <span className="mx-2 text-slate-400">|</span>
            {order?.patientName}
            <span className="mx-2 text-slate-400">|</span>
            {order?.sessionNo || '-'}
          </div>
          <div className="overflow-x-auto rounded-2xl border border-slate-200">
            <table className="w-full min-w-[920px] text-sm">
              <thead><tr className="bg-slate-50 text-right text-xs text-slate-500"><th className="p-3">التحليل</th><th className="p-3">القيمة الرقمية</th><th className="p-3">النص</th><th className="p-3">التفسير</th><th className="p-3">توصية</th><th className="p-3">المؤشر</th></tr></thead>
              <tbody>
                {order?.tests.map((test, index) => {
                  const options = fixedResultOptions(test)
                  return (
                  <tr key={test.labOrderTestId} className="border-t border-slate-100">
                    <td className="p-3 font-bold">{test.testNameAr}<small className="block text-slate-500">{test.testCode}</small>
                      {(test.normalLow != null || test.normalHigh != null) && <small className="block font-bold text-sky-700">المدى: {test.normalLow ?? '—'} - {test.normalHigh ?? '—'} {test.unitCode ?? ''}</small>}
                      {(test.criticalLow != null || test.criticalHigh != null) && <small className="block font-bold text-rose-600">حرج: {test.criticalLow != null ? `< ${test.criticalLow}` : ''}{test.criticalLow != null && test.criticalHigh != null ? ' أو ' : ''}{test.criticalHigh != null ? `> ${test.criticalHigh}` : ''}</small>}
                    </td>
                    <td className="p-3">
                      <div className="flex items-center gap-2">
                        <input className={`input ${liveFlag(test) === 'critical' ? 'border-rose-500 bg-rose-50 text-rose-800' : liveFlag(test) === 'abnormal' ? 'border-amber-400 bg-amber-50 text-amber-800' : ''}`} type="number" value={test.numericValue ?? ''} onChange={(e) => updateTest(index, { numericValue: e.target.value === '' ? undefined : Number(e.target.value) })} disabled={!test.isNumeric} />
                        {test.unitCode && <span className="shrink-0 text-xs font-bold text-slate-500">{test.unitCode}</span>}
                      </div>
                    </td>
                    <td className="p-3">{options ? <select className="input" value={test.textValue ?? ''} onChange={(e) => updateTest(index, { textValue: e.target.value, numericValue: undefined })}><option value="">اختر النتيجة</option>{options.map((option) => <option key={option} value={option}>{option}</option>)}</select> : <input className="input" value={test.textValue ?? ''} onChange={(e) => updateTest(index, { textValue: e.target.value })} />}</td>
                    <td className="p-3"><input className="input" value={test.interpretationText ?? ''} onChange={(e) => updateTest(index, { interpretationText: e.target.value })} /></td>
                    <td className="p-3"><input className="input" value={test.recommendationText ?? ''} onChange={(e) => updateTest(index, { recommendationText: e.target.value })} /></td>
                    <td className="p-3">{(() => { const flag = liveFlag(test); return flag === 'critical' ? <b className="text-rose-700">حرج</b> : flag === 'abnormal' ? <b className="text-amber-700">غير طبيعي</b> : '-' })()}</td>
                  </tr>
                  )
                })}
              </tbody>
            </table>
          </div>
          <div className="flex flex-wrap gap-2">
            <button className="btn-primary w-fit px-8">حفظ النتائج</button>
            {auth.permissions.includes('LAB.RESULT.APPROVE') && <button type="button" onClick={approveResults} className="btn-secondary">اعتماد النتائج</button>}
            <button type="button" onClick={printReport} className="btn-secondary">طباعة التقرير الرسمي</button>
          </div>
        </form>
      )}
    </Panel>
  )
}

function UrineEsForm({
  auth,
  orderId,
  data,
  setData,
  setMessage,
  setError,
}: {
  auth: AuthState
  orderId: number
  data: UrineEsResult
  setData: (data: UrineEsResult) => void
  setMessage: (message: string) => void
  setError: (message: string) => void
}) {
  const [resultStatus, setResultStatus] = useState(data.header.resultStatus || 'DRAFT')
  const [antibiotics, setAntibiotics] = useState<Array<{ name: string; result: string }>>(() => parseAntibiotics(findComponent(data, 'ANTIBIOTIC_TABLE')?.textValue))
  const draftKey = `urine-es-draft-${orderId}`

  useEffect(() => {
    const draft = localStorage.getItem(draftKey)
    if (!draft) return
    try {
      const parsed = JSON.parse(draft) as UrineEsResult
      if (parsed?.components?.length) setData(parsed)
    } catch {
      localStorage.removeItem(draftKey)
    }
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [draftKey])

  useEffect(() => {
    localStorage.setItem(draftKey, JSON.stringify(data))
  }, [data, draftKey])

  const setComponent = (code: string, patch: Partial<UrineComponent>) => {
    setData({ ...data, components: data.components.map((item) => item.componentCode === code ? { ...item, ...patch } : item) })
  }

  const save = async (status = resultStatus) => {
    setMessage('')
    setError('')
    const synced = syncAntibiotics(data, antibiotics)
    const missing = synced.components.filter((item) => item.isRequired && !item.textValue && item.numericValue === undefined && item.numericValue === null)
    if (missing.length) {
      setError(`حقول مطلوبة ناقصة: ${missing.map((x) => x.componentNameAr).join(', ')}`)
      return
    }
    try {
      await withEditReason((editReason) => api(`/api/lab/orders/${orderId}/urine-es`, {
        method: 'PUT',
        body: JSON.stringify({
          editReason,
          resultStatus: status,
          interpretationText: findComponent(synced, 'CLINICAL_INTERPRETATION')?.textValue ?? null,
          recommendationText: findComponent(synced, 'RECOMMENDATIONS')?.textValue ?? null,
          components: synced.components.map((item) => ({
            labTestComponentId: item.labTestComponentId,
            numericValue: item.numericValue ?? null,
            textValue: item.textValue ?? null,
            notes: item.notes ?? null,
          })),
        }),
      }, auth.token))
      localStorage.removeItem(draftKey)
      setResultStatus(status)
      setMessage(status === 'APPROVED' ? 'تم اعتماد نتيجة Urine E/S بالتوقيع الإلكتروني' : 'تم حفظ نتيجة Urine E/S')
      const refreshed = await api<UrineEsResult>(`/api/lab/orders/${orderId}/urine-es`, {}, auth.token)
      setData(refreshed)
    } catch (err) {
      setError(err instanceof Error ? err.message : 'تعذر حفظ نتيجة Urine E/S')
    }
  }

  const h = data.header
  return (
    <div className="grid gap-5">
      <div className="overflow-hidden rounded-[28px] border border-sky-100 bg-white/80 shadow-sm backdrop-blur">
        <div className="grid gap-4 bg-gradient-to-l from-sky-700 via-cyan-700 to-emerald-600 p-5 text-white xl:grid-cols-[1fr_140px]">
          <div className="grid gap-4 md:grid-cols-4">
            <MedicalHeaderItem label="Patient Name" value={h.patientName} />
            <MedicalHeaderItem label="File No" value={h.fileNo || '-'} />
            <MedicalHeaderItem label="Age / Gender" value={`${h.age ?? '-'} / ${h.gender ?? '-'}`} />
            <MedicalHeaderItem label="Doctor" value={h.doctorName || '-'} />
            <MedicalHeaderItem label="Sample Date" value={h.orderedAt?.slice(0, 10)} />
            <MedicalHeaderItem label="Result Date" value={h.resultDate?.slice(0, 10) || new Date().toISOString().slice(0, 10)} />
            <MedicalHeaderItem label="Session / Shift" value={`${h.sessionDate?.slice(0, 10) || '-'} / ${h.dialysisShift || '-'}`} />
            <MedicalHeaderItem label="Infection" value={h.infectionStatus || '-'} />
          </div>
          <div className="grid place-items-center rounded-3xl bg-white/15 p-4 text-center">
            <div className="grid h-24 w-24 place-items-center rounded-2xl bg-white text-xs font-black leading-5 text-slate-800">{h.qrCode || 'QR'}</div>
            <span className="mt-2 text-xs font-bold">EMR Linked</span>
          </div>
        </div>
        <div className="grid gap-3 border-t border-sky-100 bg-slate-50 p-4 sm:grid-cols-4">
          <MiniMetric label="Order Status" value={statusValue(h.orderStatus)} />
          <MiniMetric label="Result Status" value={statusValue(resultStatus)} />
          <MiniMetric label="Critical Flags" value={data.components.filter((x) => x.isCritical).length} />
          <MiniMetric label="Abnormal Flags" value={data.components.filter((x) => x.isAbnormal).length} />
        </div>
      </div>

      <div className="grid gap-5 xl:grid-cols-[1fr_360px]">
        <div className="grid gap-5">
          <UrineCard title="Physical Examination">
            <div className="grid gap-3 md:grid-cols-4">
              <ComponentField component={findComponent(data, 'COLOR')} onChange={setComponent} />
              <ComponentField component={findComponent(data, 'APPEARANCE')} onChange={setComponent} />
              <ComponentField component={findComponent(data, 'SPECIFIC_GRAVITY')} onChange={setComponent} unit="" />
              <ComponentField component={findComponent(data, 'PH')} onChange={setComponent} unit="" />
            </div>
          </UrineCard>

          <UrineCard title="Chemical Examination">
            <div className="grid gap-3 md:grid-cols-4">
              {['PROTEIN', 'SUGAR', 'KETONE', 'BILIRUBIN', 'BLOOD_HB', 'NITRITE', 'LEUKOCYTE_ESTERASE'].map((code) => (
                <ComponentField key={code} component={findComponent(data, code)} onChange={setComponent} />
              ))}
            </div>
          </UrineCard>

          <UrineCard title="Microscopic Examination">
            <div className="grid gap-3 md:grid-cols-3">
              {['WBC', 'RBC', 'EPITHELIAL_CELLS', 'CASTS', 'CRYSTALS', 'BACTERIA', 'YEAST_CELLS', 'PARASITES', 'MUCUS', 'AMORPHOUS_DEPOSITS'].map((code) => (
                <ComponentField key={code} component={findComponent(data, code)} onChange={setComponent} unit={['WBC', 'RBC'].includes(code) ? '/HPF' : ''} />
              ))}
            </div>
          </UrineCard>

          <UrineCard title="Culture & Sensitivity">
            <div className="grid gap-3 md:grid-cols-3">
              <ComponentField component={findComponent(data, 'ORGANISM')} onChange={setComponent} />
              <ComponentField component={findComponent(data, 'COLONY_COUNT')} onChange={setComponent} />
              <ComponentField component={findComponent(data, 'CULTURE_RESULT')} onChange={setComponent} />
            </div>
            <div className="mt-4 overflow-x-auto rounded-2xl border border-slate-200">
              <table className="w-full min-w-[620px] text-sm">
                <thead><tr className="bg-slate-50 text-right text-xs text-slate-500"><th className="p-3">Antibiotic</th><th className="p-3">Result</th><th className="p-3">Action</th></tr></thead>
                <tbody>
                  {antibiotics.map((row, index) => (
                    <tr key={index} className="border-t border-slate-100">
                      <td className="p-2"><input className="input" value={row.name} onChange={(e) => setAntibiotics(antibiotics.map((x, i) => i === index ? { ...x, name: e.target.value } : x))} placeholder="Ciprofloxacin" /></td>
                      <td className="p-2"><select className="input" value={row.result} onChange={(e) => setAntibiotics(antibiotics.map((x, i) => i === index ? { ...x, result: e.target.value } : x))}><option>Sensitive</option><option>Resistant</option><option>Intermediate</option></select></td>
                      <td className="p-2"><button type="button" className="rounded-xl bg-red-50 px-3 py-2 text-xs font-black text-red-700" onClick={() => setAntibiotics(antibiotics.filter((_, i) => i !== index))}>حذف</button></td>
                    </tr>
                  ))}
                </tbody>
              </table>
            </div>
            <button type="button" className="btn-secondary mt-3" onClick={() => setAntibiotics([...antibiotics, { name: '', result: 'Sensitive' }])}>إضافة مضاد حيوي</button>
          </UrineCard>

          <UrineCard title="Interpretation & Notes">
            <div className="grid gap-3">
              <ComponentTextArea component={findComponent(data, 'CLINICAL_INTERPRETATION')} onChange={setComponent} placeholder="Suggestive of UTI / Hematuria / Proteinuria / Normal Urine Findings" />
              <ComponentTextArea component={findComponent(data, 'LAB_TECH_NOTES')} onChange={setComponent} placeholder="Lab Technician Notes" />
              <ComponentTextArea component={findComponent(data, 'DOCTOR_NOTES')} onChange={setComponent} placeholder="Doctor Notes" />
              <ComponentTextArea component={findComponent(data, 'RECOMMENDATIONS')} onChange={setComponent} placeholder="Recommendations" />
            </div>
          </UrineCard>
        </div>

        <div className="grid h-fit gap-5">
          <UrineCard title="Smart Alerts">
            <div className="grid gap-2">
              {data.components.filter((x) => x.isCritical || x.isAbnormal).slice(0, 8).map((item) => (
                <div key={item.labTestComponentId} className={`rounded-2xl p-3 text-sm font-bold ${item.isCritical ? 'bg-red-50 text-red-700' : 'bg-amber-50 text-amber-700'}`}>
                  {item.componentNameAr}: {item.numericValue ?? item.textValue ?? '-'}
                </div>
              ))}
              {!data.components.some((x) => x.isCritical || x.isAbnormal) && <p className="rounded-2xl bg-emerald-50 p-3 text-sm font-bold text-emerald-700">لا توجد مؤشرات حرجة محفوظة.</p>}
            </div>
          </UrineCard>

          <UrineCard title="Previous Results">
            <div className="grid gap-2">
              {data.previousResults.map((item, index) => (
                <div key={index} className="rounded-2xl bg-slate-50 p-3 text-sm">
                  <b>{item.resultDate?.slice(0, 10)}</b>
                  <p className="mt-1 text-slate-600">{item.summary || '-'}</p>
                </div>
              ))}
              {!data.previousResults.length && <p className="text-sm text-slate-500">لا توجد نتائج سابقة للمقارنة.</p>}
            </div>
          </UrineCard>

          <UrineCard title="Workflow">
            {['Doctor Request', 'Sample Collection', 'Lab Pending', 'Processing', 'Result Entry', 'Review', 'Approval', 'Save To EMR'].map((step, index) => (
              <div key={step} className="mb-2 flex items-center gap-3 rounded-2xl bg-slate-50 p-3 text-sm font-bold">
                <span className="grid h-7 w-7 place-items-center rounded-full bg-sky-600 text-xs text-white">{index + 1}</span>{step}
              </div>
            ))}
          </UrineCard>

          <div className="grid gap-2">
            <select className="input" value={resultStatus} onChange={(e) => setResultStatus(e.target.value)}>
              <option value="DRAFT">مسودة</option>
              <option value="PROCESSING">قيد التنفيذ</option>
              <option value="FINAL">نهائية</option>
              <option value="REVIEWED">تمت المراجعة</option>
              <option value="APPROVED">معتمدة</option>
            </select>
            <button type="button" onClick={() => save(resultStatus)} className="btn-primary">حفظ النتيجة</button>
            {auth.permissions.includes('LAB.RESULT.APPROVE') && <button type="button" onClick={() => save('APPROVED')} className="btn-secondary">اعتماد بتوقيع إلكتروني</button>}
            <button type="button" onClick={() => printOfficialLabReport(auth, orderId).catch((err) => setError(err instanceof Error ? err.message : 'تعذر فتح التقرير الرسمي'))} className="btn-secondary">طباعة التقرير الرسمي</button>
          </div>
        </div>
      </div>
    </div>
  )
}

function CultureSensitivityForm({
  auth,
  orderId,
  data,
  setData,
  setMessage,
  setError,
}: {
  auth: AuthState
  orderId: number
  data: UrineEsResult
  setData: (data: UrineEsResult) => void
  setMessage: (message: string) => void
  setError: (message: string) => void
}) {
  const [resultStatus, setResultStatus] = useState(data.header.resultStatus || 'DRAFT')
  const [organisms, setOrganisms] = useState<OrganismRow[]>(() => parseOrganisms(findComponent(data, 'ORGANISM_TABLE')?.textValue))
  const [antibiotics, setAntibiotics] = useState<AntibioticSensitivityRow[]>(() => parseSensitivityRows(findComponent(data, 'ANTIBIOTIC_TABLE')?.textValue))
  const draftKey = `culture-sensitivity-draft-${orderId}`

  useEffect(() => {
    const draft = localStorage.getItem(draftKey)
    if (!draft) return
    try {
      const parsed = JSON.parse(draft) as UrineEsResult
      if (parsed?.components?.length) setData(parsed)
    } catch {
      localStorage.removeItem(draftKey)
    }
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [draftKey])

  useEffect(() => {
    localStorage.setItem(draftKey, JSON.stringify(data))
  }, [data, draftKey])

  const setComponent = (code: string, patch: Partial<UrineComponent>) => {
    setData({ ...data, components: data.components.map((item) => item.componentCode === code ? { ...item, ...patch } : item) })
  }

  const syncedData = () => ({
    ...data,
    components: data.components.map((item) => {
      if (item.componentCode === 'ORGANISM_TABLE') return { ...item, textValue: JSON.stringify(organisms.filter((row) => row.organism.trim())) }
      if (item.componentCode === 'ANTIBIOTIC_TABLE') return { ...item, textValue: JSON.stringify(antibiotics.filter((row) => row.name.trim())) }
      return item
    }),
  })

  const save = async (status = resultStatus) => {
    setMessage('')
    setError('')
    const synced = syncedData()
    const missing = synced.components.filter((item) => item.isRequired && !item.textValue && item.numericValue == null)
    if (missing.length) {
      setError(`حقول مطلوبة ناقصة: ${missing.map((x) => x.componentNameAr).join(', ')}`)
      return
    }
    try {
      await withEditReason((editReason) => api(`/api/lab/orders/${orderId}/composite/CULTURE_SENSITIVITY`, {
        method: 'PUT',
        body: JSON.stringify({
          editReason,
          resultStatus: status,
          interpretationText: findComponent(synced, 'CLINICAL_INTERPRETATION')?.textValue ?? null,
          recommendationText: findComponent(synced, 'RECOMMENDATIONS')?.textValue ?? null,
          components: synced.components.map((item) => ({
            labTestComponentId: item.labTestComponentId,
            numericValue: item.numericValue ?? null,
            textValue: item.textValue ?? null,
            notes: item.notes ?? null,
          })),
        }),
      }, auth.token))
      localStorage.removeItem(draftKey)
      setResultStatus(status)
      setMessage(status === 'APPROVED' ? 'تم اعتماد نتيجة Culture & Sensitivity وإرسالها لملف المريض' : 'تم حفظ نتيجة Culture & Sensitivity')
      setData(await api<UrineEsResult>(`/api/lab/orders/${orderId}/composite/CULTURE_SENSITIVITY`, {}, auth.token))
    } catch (err) {
      setError(err instanceof Error ? err.message : 'تعذر حفظ نتيجة Culture & Sensitivity')
    }
  }

  const growth = findComponent(data, 'CULTURE_RESULT')?.textValue || ''
  const resistantCount = antibiotics.filter((row) => row.result === 'Resistant').length

  return (
    <div className="grid gap-5">
      <LabMedicalHeader data={data} resultStatus={resultStatus} title="Culture & Sensitivity" />
      <div className="grid gap-5 xl:grid-cols-[1fr_360px]">
        <div className="grid gap-5">
          <UrineCard title="Specimen Details">
            <div className="grid gap-3 md:grid-cols-4">
              {['SPECIMEN_TYPE', 'SAMPLE_DATE', 'COLLECTION_TIME', 'SAMPLE_SOURCE'].map((code) => (
                <ComponentField key={code} component={findComponent(data, code)} onChange={setComponent} />
              ))}
            </div>
            <div className="mt-3">
              <ComponentTextArea component={findComponent(data, 'CLINICAL_NOTES')} onChange={setComponent} placeholder="Clinical notes and request context" />
            </div>
          </UrineCard>

          <UrineCard title="Culture Result">
            <div className="grid gap-3 md:grid-cols-3">
              {['CULTURE_RESULT', 'GROWTH_STATUS', 'ORGANISM_ISOLATED', 'COLONY_COUNT', 'GRAM_STAIN'].map((code) => (
                <ComponentField key={code} component={findComponent(data, code)} onChange={setComponent} />
              ))}
            </div>
            <div className="mt-3">
              <ComponentTextArea component={findComponent(data, 'COMMENTS')} onChange={setComponent} placeholder="Culture comments" />
            </div>
          </UrineCard>

          <UrineCard title="Organisms">
            <div className="overflow-x-auto rounded-2xl border border-slate-200">
              <table className="w-full min-w-[760px] text-sm">
                <thead><tr className="bg-slate-50 text-right text-xs text-slate-500"><th className="p-3">Organism</th><th className="p-3">Colony Count</th><th className="p-3">Gram Stain</th><th className="p-3">Notes</th><th className="p-3">Action</th></tr></thead>
                <tbody>{organisms.map((row, index) => (
                  <tr key={index} className="border-t border-slate-100">
                    <td className="p-2"><input className="input" value={row.organism} onChange={(e) => setOrganisms(organisms.map((x, i) => i === index ? { ...x, organism: e.target.value } : x))} /></td>
                    <td className="p-2"><input className="input" value={row.colonyCount ?? ''} onChange={(e) => setOrganisms(organisms.map((x, i) => i === index ? { ...x, colonyCount: e.target.value } : x))} /></td>
                    <td className="p-2"><input className="input" value={row.gramStain ?? ''} onChange={(e) => setOrganisms(organisms.map((x, i) => i === index ? { ...x, gramStain: e.target.value } : x))} /></td>
                    <td className="p-2"><input className="input" value={row.notes ?? ''} onChange={(e) => setOrganisms(organisms.map((x, i) => i === index ? { ...x, notes: e.target.value } : x))} /></td>
                    <td className="p-2"><button type="button" className="rounded-xl bg-red-50 px-3 py-2 text-xs font-black text-red-700" onClick={() => setOrganisms(organisms.filter((_, i) => i !== index))}>حذف</button></td>
                  </tr>
                ))}</tbody>
              </table>
            </div>
            <button type="button" className="btn-secondary mt-3" onClick={() => setOrganisms([...organisms, { organism: '', colonyCount: '', gramStain: '', notes: '' }])}>إضافة كائن</button>
          </UrineCard>

          <UrineCard title="Antibiotic Sensitivity">
            <div className="overflow-x-auto rounded-2xl border border-slate-200">
              <table className="w-full min-w-[820px] text-sm">
                <thead><tr className="bg-slate-50 text-right text-xs text-slate-500"><th className="p-3">Antibiotic Name</th><th className="p-3">Result</th><th className="p-3">MIC</th><th className="p-3">Notes</th><th className="p-3">Action</th></tr></thead>
                <tbody>{antibiotics.map((row, index) => (
                  <tr key={index} className={`border-t border-slate-100 ${row.result === 'Resistant' ? 'bg-red-50/70' : row.result === 'Sensitive' ? 'bg-emerald-50/70' : 'bg-amber-50/60'}`}>
                    <td className="p-2"><input className="input" value={row.name} onChange={(e) => setAntibiotics(antibiotics.map((x, i) => i === index ? { ...x, name: e.target.value } : x))} placeholder="Meropenem" /></td>
                    <td className="p-2"><select className="input" value={row.result} onChange={(e) => setAntibiotics(antibiotics.map((x, i) => i === index ? { ...x, result: e.target.value } : x))}><option>Sensitive</option><option>Resistant</option><option>Intermediate</option></select></td>
                    <td className="p-2"><input className="input" value={row.mic ?? ''} onChange={(e) => setAntibiotics(antibiotics.map((x, i) => i === index ? { ...x, mic: e.target.value } : x))} /></td>
                    <td className="p-2"><input className="input" value={row.notes ?? ''} onChange={(e) => setAntibiotics(antibiotics.map((x, i) => i === index ? { ...x, notes: e.target.value } : x))} /></td>
                    <td className="p-2"><button type="button" className="rounded-xl bg-red-50 px-3 py-2 text-xs font-black text-red-700" onClick={() => setAntibiotics(antibiotics.filter((_, i) => i !== index))}>حذف</button></td>
                  </tr>
                ))}</tbody>
              </table>
            </div>
            <button type="button" className="btn-secondary mt-3" onClick={() => setAntibiotics([...antibiotics, { name: '', result: 'Sensitive', mic: '', notes: '' }])}>إضافة مضاد حيوي</button>
          </UrineCard>

          <UrineCard title="Interpretation & Recommendations">
            <div className="grid gap-3">
              <ComponentTextArea component={findComponent(data, 'CLINICAL_INTERPRETATION')} onChange={setComponent} placeholder="Growth detected / No growth / Resistant organism..." />
              <ComponentTextArea component={findComponent(data, 'RECOMMENDATIONS')} onChange={setComponent} placeholder="Recommended antibiotic or repeat culture notes" />
            </div>
          </UrineCard>
        </div>

        <CompositeSidePanel
          data={data}
          resultStatus={resultStatus}
          setResultStatus={setResultStatus}
          onSave={save}
          onPrint={() => printOfficialLabReport(auth, orderId).catch((err) => setError(err instanceof Error ? err.message : 'تعذر فتح التقرير الرسمي'))}
          alertText={growth.includes('Growth') || resistantCount ? `تنبيه للطبيب: يوجد Growth أو مقاومة بعدد ${resistantCount}` : 'لا توجد مؤشرات Growth أو Resistant محفوظة حالياً.'}
        />
      </div>
    </div>
  )
}

function AbgForm({
  auth,
  orderId,
  data,
  setData,
  setMessage,
  setError,
}: {
  auth: AuthState
  orderId: number
  data: UrineEsResult
  setData: (data: UrineEsResult) => void
  setMessage: (message: string) => void
  setError: (message: string) => void
}) {
  const [resultStatus, setResultStatus] = useState(data.header.resultStatus || 'DRAFT')
  const draftKey = `abg-draft-${orderId}`

  useEffect(() => {
    const draft = localStorage.getItem(draftKey)
    if (!draft) return
    try {
      const parsed = JSON.parse(draft) as UrineEsResult
      if (parsed?.components?.length) setData(parsed)
    } catch {
      localStorage.removeItem(draftKey)
    }
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [draftKey])

  useEffect(() => {
    localStorage.setItem(draftKey, JSON.stringify(data))
  }, [data, draftKey])

  const setComponent = (code: string, patch: Partial<UrineComponent>) => {
    setData({ ...data, components: data.components.map((item) => item.componentCode === code ? { ...item, ...patch } : item) })
  }

  const save = async (status = resultStatus) => {
    setMessage('')
    setError('')
    let synced = data
    const interpretation = findComponent(synced, 'INTERPRETATION')
    if (interpretation && !interpretation.textValue) {
      synced = { ...synced, components: synced.components.map((item) => item.componentCode === 'INTERPRETATION' ? { ...item, textValue: interpretAbg(synced) } : item) }
      setData(synced)
    }
    const missing = synced.components.filter((item) => item.isRequired && !item.textValue && item.numericValue == null)
    if (missing.length) {
      setError(`حقول مطلوبة ناقصة: ${missing.map((x) => x.componentNameAr).join(', ')}`)
      return
    }
    try {
      await withEditReason((editReason) => api(`/api/lab/orders/${orderId}/composite/ABG`, {
        method: 'PUT',
        body: JSON.stringify({
          editReason,
          resultStatus: status,
          interpretationText: findComponent(synced, 'INTERPRETATION')?.textValue ?? null,
          recommendationText: findComponent(synced, 'RECOMMENDATIONS')?.textValue ?? null,
          components: synced.components.map((item) => ({
            labTestComponentId: item.labTestComponentId,
            numericValue: item.numericValue ?? null,
            textValue: item.textValue ?? null,
            notes: item.notes ?? null,
          })),
        }),
      }, auth.token))
      localStorage.removeItem(draftKey)
      setResultStatus(status)
      setMessage(status === 'APPROVED' ? 'تم اعتماد تقرير ABG وربطه بملف المريض' : 'تم حفظ نتيجة ABG')
      setData(await api<UrineEsResult>(`/api/lab/orders/${orderId}/composite/ABG`, {}, auth.token))
    } catch (err) {
      setError(err instanceof Error ? err.message : 'تعذر حفظ نتيجة ABG')
    }
  }

  const parameterCodes = ['PH', 'PACO2', 'PAO2', 'HCO3', 'BASE_EXCESS', 'SAO2', 'LACTATE', 'NA', 'K', 'CA', 'CL', 'GLUCOSE', 'TEMPERATURE', 'FIO2', 'O2_FLOW', 'SAMPLE_TYPE']

  return (
    <div className="grid gap-5">
      <LabMedicalHeader data={data} resultStatus={resultStatus} title="ABG - Arterial Blood Gas" />
      <div className="grid gap-5 xl:grid-cols-[1fr_360px]">
        <div className="grid gap-5">
          <UrineCard title="ABG Parameters">
            <div className="grid gap-3 md:grid-cols-4">
              {parameterCodes.map((code) => {
                const component = findComponent(data, code)
                return (
                  <div key={code} className="rounded-2xl border border-slate-100 bg-slate-50 p-3">
                    <ComponentField component={component} onChange={setComponent} unit={abgUnit(code)} />
                    {component && <p className={`mt-2 text-xs font-bold ${liveComponentStatus(component) === 'critical' ? 'text-red-700' : liveComponentStatus(component) === 'abnormal' ? 'text-amber-700' : 'text-emerald-700'}`}>
                      Ref: {rangeText(component)} {liveComponentStatus(component) === 'critical' ? ' | Critical' : liveComponentStatus(component) === 'abnormal' ? ' | Abnormal' : ' | Normal'}
                    </p>}
                  </div>
                )
              })}
            </div>
          </UrineCard>

          <UrineCard title="Interpretation">
            <div className="mb-3 rounded-2xl bg-sky-50 p-3 text-sm font-bold text-sky-800">{interpretAbg(data)}</div>
            <div className="grid gap-3">
              <ComponentTextArea component={findComponent(data, 'INTERPRETATION')} onChange={setComponent} placeholder="Preliminary ABG interpretation" />
              <ComponentTextArea component={findComponent(data, 'RECOMMENDATIONS')} onChange={setComponent} placeholder="Clinical recommendations" />
            </div>
          </UrineCard>
        </div>

        <CompositeSidePanel
          data={data}
          resultStatus={resultStatus}
          setResultStatus={setResultStatus}
          onSave={save}
          onPrint={() => printOfficialLabReport(auth, orderId).catch((err) => setError(err instanceof Error ? err.message : 'تعذر فتح التقرير الرسمي'))}
          alertText={data.components.some((x) => liveComponentStatus(x) === 'critical') ? 'تنبيه للطبيب: توجد قيمة ABG حرجة تحتاج مراجعة عاجلة.' : 'القيم الحالية لا تحتوي على مؤشرات حرجة ظاهرة.'}
        />
      </div>
    </div>
  )
}

function LabMedicalHeader({ data, resultStatus, title }: { data: UrineEsResult; resultStatus: string; title: string }) {
  const h = data.header
  return (
    <div className="overflow-hidden rounded-[28px] border border-sky-100 bg-white/80 shadow-sm backdrop-blur">
      <div className="grid gap-4 bg-gradient-to-l from-sky-700 via-cyan-700 to-emerald-600 p-5 text-white xl:grid-cols-[1fr_140px]">
        <div>
          <h3 className="mb-3 text-xl font-black">{title}</h3>
          <div className="grid gap-4 md:grid-cols-4">
            <MedicalHeaderItem label="Patient Name" value={h.patientName} />
            <MedicalHeaderItem label="File No" value={h.fileNo || '-'} />
            <MedicalHeaderItem label="Age / Gender" value={`${h.age ?? '-'} / ${h.gender ?? '-'}`} />
            <MedicalHeaderItem label="Doctor" value={h.doctorName || '-'} />
            <MedicalHeaderItem label="Sample Date" value={h.orderedAt?.slice(0, 10)} />
            <MedicalHeaderItem label="Result Date" value={h.resultDate?.slice(0, 10) || new Date().toISOString().slice(0, 10)} />
            <MedicalHeaderItem label="Session / Shift" value={`${h.sessionDate?.slice(0, 10) || '-'} / ${h.dialysisShift || '-'}`} />
            <MedicalHeaderItem label="Infection" value={h.infectionStatus || '-'} />
          </div>
        </div>
        <div className="grid place-items-center rounded-3xl bg-white/15 p-4 text-center">
          <div className="grid h-24 w-24 place-items-center rounded-2xl bg-white text-xs font-black leading-5 text-slate-800">{h.qrCode || 'QR'}</div>
          <span className="mt-2 text-xs font-bold">EMR Linked</span>
        </div>
      </div>
      <div className="grid gap-3 border-t border-sky-100 bg-slate-50 p-4 sm:grid-cols-4">
        <MiniMetric label="Order Status" value={statusValue(h.orderStatus)} />
        <MiniMetric label="Result Status" value={statusValue(resultStatus)} />
        <MiniMetric label="Critical Flags" value={data.components.filter((x) => x.isCritical || liveComponentStatus(x) === 'critical').length} />
        <MiniMetric label="Abnormal Flags" value={data.components.filter((x) => x.isAbnormal || liveComponentStatus(x) === 'abnormal').length} />
      </div>
    </div>
  )
}

function CompositeSidePanel({
  data,
  resultStatus,
  setResultStatus,
  onSave,
  onPrint,
  alertText,
}: {
  data: UrineEsResult
  resultStatus: string
  setResultStatus: (value: string) => void
  onSave: (status?: string) => Promise<void>
  onPrint: () => void
  alertText: string
}) {
  return (
    <div className="grid h-fit gap-5">
      <UrineCard title="Smart Alerts">
        <div className="rounded-2xl bg-red-50 p-3 text-sm font-bold text-red-700">{alertText}</div>
        <div className="mt-3 grid gap-2">
          {data.components.filter((x) => x.isCritical || x.isAbnormal || liveComponentStatus(x) !== 'normal').slice(0, 8).map((item) => (
            <div key={item.labTestComponentId} className={`rounded-2xl p-3 text-sm font-bold ${item.isCritical || liveComponentStatus(item) === 'critical' ? 'bg-red-50 text-red-700' : 'bg-amber-50 text-amber-700'}`}>
              {item.componentNameAr}: {item.numericValue ?? item.textValue ?? '-'}
            </div>
          ))}
        </div>
      </UrineCard>
      <UrineCard title="Previous Results">
        <div className="grid gap-2">
          {data.previousResults.map((item, index) => (
            <div key={index} className="rounded-2xl bg-slate-50 p-3 text-sm">
              <b>{item.resultDate?.slice(0, 10)}</b>
              <p className="mt-1 text-slate-600">{item.summary || '-'}</p>
            </div>
          ))}
          {!data.previousResults.length && <p className="text-sm text-slate-500">لا توجد نتائج سابقة للمقارنة.</p>}
        </div>
      </UrineCard>
      <UrineCard title="Workflow">
        {['Doctor Request', 'Sample Collection', 'Lab Processing', 'Result Entry', 'Validation', 'Approval', 'Doctor Notification', 'Save To EMR'].map((step, index) => (
          <div key={step} className="mb-2 flex items-center gap-3 rounded-2xl bg-slate-50 p-3 text-sm font-bold">
            <span className="grid h-7 w-7 place-items-center rounded-full bg-sky-600 text-xs text-white">{index + 1}</span>{step}
          </div>
        ))}
      </UrineCard>
      <div className="grid gap-2">
        <select className="input" value={resultStatus} onChange={(e) => setResultStatus(e.target.value)}>
          <option value="DRAFT">مسودة</option>
          <option value="PROCESSING">قيد التنفيذ</option>
          <option value="FINAL">نهائية</option>
          <option value="REVIEWED">تمت المراجعة</option>
          <option value="APPROVED">معتمدة</option>
        </select>
        <button type="button" onClick={() => onSave(resultStatus)} className="btn-primary">حفظ النتيجة</button>
        <button type="button" onClick={() => onSave('APPROVED')} className="btn-secondary">اعتماد بتوقيع إلكتروني</button>
        <button type="button" onClick={onPrint} className="btn-secondary">طباعة التقرير الرسمي</button>
      </div>
    </div>
  )
}

function MedicalHeaderItem({ label, value }: { label: string; value?: string | number }) {
  return <div><p className="text-xs font-bold text-cyan-100">{label}</p><b className="mt-1 block text-sm">{value || '-'}</b></div>
}

function UrineCard({ title, children }: { title: string; children: ReactNode }) {
  return <section className="rounded-[26px] border border-white bg-white/85 p-5 shadow-sm backdrop-blur"><h3 className="mb-4 text-lg font-black text-slate-800">{title}</h3>{children}</section>
}

function ComponentField({ component, onChange, unit = '' }: { component?: UrineComponent; onChange: (code: string, patch: Partial<UrineComponent>) => void; unit?: string }) {
  if (!component) return null
  const options = component.optionsText?.split('|').filter(Boolean) ?? []
  const danger = component.isCritical ? 'border-red-300 bg-red-50' : component.isAbnormal ? 'border-amber-300 bg-amber-50' : ''
  return (
    <label className="field">
      {component.componentNameAr}{component.isRequired && <span className="text-red-600">*</span>}
      <div className="flex gap-2">
        {options.length ? (
          <select className={`input ${danger}`} value={component.textValue ?? ''} onChange={(e) => onChange(component.componentCode, { textValue: e.target.value })}>
            <option value="">Select</option>
            {options.map((option) => <option key={option} value={option}>{option}</option>)}
          </select>
        ) : component.dataType === 'NUMERIC' ? (
          <input className={`input ${danger}`} type="number" step="0.001" value={component.numericValue ?? ''} onChange={(e) => onChange(component.componentCode, { numericValue: e.target.value === '' ? undefined : Number(e.target.value) })} />
        ) : (
          <input className={`input ${danger}`} value={component.textValue ?? ''} onChange={(e) => onChange(component.componentCode, { textValue: e.target.value })} />
        )}
        {unit && <span className="grid min-w-14 place-items-center rounded-2xl bg-slate-100 px-3 text-xs font-black text-slate-500">{unit}</span>}
      </div>
    </label>
  )
}

function ComponentTextArea({ component, onChange, placeholder }: { component?: UrineComponent; onChange: (code: string, patch: Partial<UrineComponent>) => void; placeholder: string }) {
  if (!component) return null
  return <label className="field">{component.componentNameAr}<textarea className="input min-h-24" value={component.textValue ?? ''} onChange={(e) => onChange(component.componentCode, { textValue: e.target.value })} placeholder={placeholder} /></label>
}

function findComponent(data: UrineEsResult, code: string) {
  return data.components.find((item) => item.componentCode === code)
}

function parseAntibiotics(value?: string) {
  if (!value) return [{ name: '', result: 'Sensitive' }]
  try {
    const parsed = JSON.parse(value)
    return Array.isArray(parsed) && parsed.length ? parsed : [{ name: '', result: 'Sensitive' }]
  } catch {
    return value.split('\n').filter(Boolean).map((line) => ({ name: line, result: 'Sensitive' }))
  }
}

function parseSensitivityRows(value?: string): AntibioticSensitivityRow[] {
  if (!value) return [{ name: '', result: 'Sensitive', mic: '', notes: '' }]
  try {
    const parsed = JSON.parse(value)
    return Array.isArray(parsed) && parsed.length ? parsed : [{ name: '', result: 'Sensitive', mic: '', notes: '' }]
  } catch {
    return value.split('\n').filter(Boolean).map((line) => ({ name: line, result: 'Sensitive', mic: '', notes: '' }))
  }
}

function parseOrganisms(value?: string): OrganismRow[] {
  if (!value) return [{ organism: '', colonyCount: '', gramStain: '', notes: '' }]
  try {
    const parsed = JSON.parse(value)
    return Array.isArray(parsed) && parsed.length ? parsed : [{ organism: '', colonyCount: '', gramStain: '', notes: '' }]
  } catch {
    return value.split('\n').filter(Boolean).map((line) => ({ organism: line, colonyCount: '', gramStain: '', notes: '' }))
  }
}

function rangeText(component: UrineComponent) {
  if (component.normalLow == null && component.normalHigh == null) return '-'
  return `${component.normalLow ?? '-'} - ${component.normalHigh ?? '-'}`
}

function liveComponentStatus(component: UrineComponent): 'normal' | 'abnormal' | 'critical' {
  if (component.numericValue == null) return component.isCritical ? 'critical' : component.isAbnormal ? 'abnormal' : 'normal'
  if ((component.criticalLow != null && component.numericValue < component.criticalLow) || (component.criticalHigh != null && component.numericValue > component.criticalHigh)) return 'critical'
  if ((component.normalLow != null && component.numericValue < component.normalLow) || (component.normalHigh != null && component.numericValue > component.normalHigh)) return 'abnormal'
  return component.isCritical ? 'critical' : component.isAbnormal ? 'abnormal' : 'normal'
}

function abgUnit(code: string) {
  const units: Record<string, string> = {
    PACO2: 'mmHg',
    PAO2: 'mmHg',
    HCO3: 'mmol/L',
    BASE_EXCESS: 'mmol/L',
    SAO2: '%',
    LACTATE: 'mmol/L',
    NA: 'mmol/L',
    K: 'mmol/L',
    CA: 'mmol/L',
    CL: 'mmol/L',
    GLUCOSE: 'mg/dL',
    TEMPERATURE: 'C',
    FIO2: '%',
    O2_FLOW: 'L/min',
  }
  return units[code] ?? ''
}

function numericComponent(data: UrineEsResult, code: string) {
  return findComponent(data, code)?.numericValue
}

function interpretAbg(data: UrineEsResult) {
  const ph = numericComponent(data, 'PH')
  const paco2 = numericComponent(data, 'PACO2')
  const hco3 = numericComponent(data, 'HCO3')
  const pao2 = numericComponent(data, 'PAO2')
  const lactate = numericComponent(data, 'LACTATE')
  const parts: string[] = []

  if (ph != null) parts.push(ph < 7.35 ? 'Acidemia' : ph > 7.45 ? 'Alkalemia' : 'pH within reference range')
  if (ph != null && paco2 != null && hco3 != null) {
    if (ph < 7.35 && paco2 > 45) parts.push('Possible respiratory acidosis')
    if (ph < 7.35 && hco3 < 22) parts.push('Possible metabolic acidosis')
    if (ph > 7.45 && paco2 < 35) parts.push('Possible respiratory alkalosis')
    if (ph > 7.45 && hco3 > 26) parts.push('Possible metabolic alkalosis')
  }
  if (pao2 != null && pao2 < 60) parts.push('Hypoxemia alert')
  if (lactate != null && lactate >= 4) parts.push('High lactate critical alert')
  return parts.length ? parts.join(' - ') : 'Enter pH, PaCO2 and HCO3 to generate preliminary interpretation.'
}

function syncAntibiotics(data: UrineEsResult, rows: Array<{ name: string; result: string }>) {
  const textValue = JSON.stringify(rows.filter((row) => row.name.trim()))
  return { ...data, components: data.components.map((item) => item.componentCode === 'ANTIBIOTIC_TABLE' ? { ...item, textValue } : item) }
}

function statusValue(value?: string) {
  if (!value) return 0
  return value === 'APPROVED' ? 100 : value === 'FINAL' ? 80 : value === 'REVIEWED' ? 90 : value === 'PROCESSING' ? 50 : 20
}
