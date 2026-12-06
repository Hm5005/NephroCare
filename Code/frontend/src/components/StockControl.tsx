import { useCallback, useEffect, useState } from 'react'
import { api } from '../lib/api'
import { askConfirm, askReason } from '../lib/dialogs'
import { downloadExcel, printTable, type ExportColumn } from '../lib/exportTable'
import type { ApiRow, AuthState } from '../types'
import { Notice, Panel } from './shared'

// Stock control shared by the stores section and the pharmacy:
//  - StockAlertsPanel: reorder / minimum / out of stock per section, expired and soon-expiring batches.
//  - CountsPanel: start a count (the store is frozen until it is approved or cancelled), enter the counted
//    quantities, approve (one adjustment voucher with the differences) or cancel.
//  - ReturnFromIssueDialog: return part of an approved issue; never more than was issued.

const num = (v: unknown) => Number(v ?? 0)
const day = (v: unknown) => (v ? String(v).slice(0, 10) : '-')

const kindLabel: Record<string, string> = {
  OUT_OF_STOCK: 'نافد',
  BELOW_MIN: 'تحت الحد الأدنى',
  REORDER: 'وصل حد إعادة الطلب',
  EXPIRED: 'منتهي الصلاحية',
  EXPIRING: 'قارب الانتهاء',
}
const kindAction: Record<string, string> = {
  OUT_OF_STOCK: 'اطلب فورًا',
  BELOW_MIN: 'اطلب فورًا',
  REORDER: 'جهّز طلب شراء أو تحميل',
  EXPIRED: 'اعزله وأنشئ سند إهلاك',
  EXPIRING: 'اصرفه أولًا أو أرجعه للمورد',
}

type Scope = 'stores' | 'pharmacy'

export function StockAlertsPanel({ auth, scope }: { auth: AuthState; scope: Scope }) {
  const [items, setItems] = useState<ApiRow[]>([])
  const [filter, setFilter] = useState<'all' | 'level' | 'expiry'>('all')
  const [error, setError] = useState('')

  const load = useCallback(async () => {
    const data = await api<{ items: ApiRow[] }>(`/api/inventory/stock-alerts?scope=${scope}`, {}, auth.token)
    setItems(data.items)
  }, [auth.token, scope])

  useEffect(() => {
    const timer = setTimeout(() => load().catch((err) => setError(err.message)), 0)
    return () => clearTimeout(timer)
  }, [load])

  const isLevel = (r: ApiRow) => ['OUT_OF_STOCK', 'BELOW_MIN', 'REORDER'].includes(String(r.kind))
  const visible = items.filter((r) => filter === 'all' || (filter === 'level' ? isLevel(r) : !isLevel(r)))
  const count = (kind: string) => items.filter((r) => r.kind === kind).length

  const columns: ExportColumn[] = [
    { key: 'kind', label: 'التنبيه', format: (r) => kindLabel[String(r.kind)] ?? String(r.kind) },
    { key: 'itemCode', label: 'الكود' },
    { key: 'itemNameAr', label: 'الصنف' },
    { key: 'qty', label: 'الكمية', format: (r) => `${num(r.qty)} ${r.unitNameAr ?? ''}` },
    { key: 'limits', label: 'الحد الأدنى / حد الطلب', format: (r) => (isLevel(r) ? `${num(r.minStockQty)} / ${num(r.reorderPointQty)}` : '-') },
    { key: 'suggestedQty', label: 'الكمية المقترحة', format: (r) => (r.suggestedQty != null ? String(num(r.suggestedQty)) : '-') },
    { key: 'batch', label: 'التشغيلة / المكان', format: (r) => (r.batchNo ? `${r.batchNo} — ${r.locationNameAr ?? ''}` : '-') },
    { key: 'expiryDate', label: 'الصلاحية', format: (r) => (r.expiryDate ? `${day(r.expiryDate)} (${num(r.daysLeft) < 0 ? `منذ ${-num(r.daysLeft)} يوم` : `باقي ${num(r.daysLeft)} يوم`})` : '-') },
    { key: 'action', label: 'الإجراء', format: (r) => kindAction[String(r.kind)] ?? '' },
  ]

  return (
    <Panel>
      <div className="mb-4 flex flex-wrap items-center gap-2">
        <h3 className="text-lg font-black">تنبيهات {scope === 'pharmacy' ? 'الصيدلية' : 'المخازن'}</h3>
        <span className="rounded-full bg-red-50 px-3 py-1 text-xs font-black text-red-700">نافد/تحت الحد {count('OUT_OF_STOCK') + count('BELOW_MIN')}</span>
        <span className="rounded-full bg-amber-50 px-3 py-1 text-xs font-black text-amber-700">حد الطلب {count('REORDER')}</span>
        <span className="rounded-full bg-slate-100 px-3 py-1 text-xs font-black text-slate-700">منتهي {count('EXPIRED')}</span>
        <span className="rounded-full bg-orange-50 px-3 py-1 text-xs font-black text-orange-700">قارب الانتهاء {count('EXPIRING')}</span>
        <div className="mr-auto flex gap-2">
          <select className="input" value={filter} onChange={(e) => setFilter(e.target.value as typeof filter)}>
            <option value="all">كل التنبيهات</option>
            <option value="level">الرصيد وحد الطلب</option>
            <option value="expiry">الصلاحية</option>
          </select>
          <button className="btn-secondary" onClick={() => load().catch((err) => setError(err.message))}>تحديث</button>
          <button className="btn-secondary" onClick={() => { try { printTable(`تنبيهات ${scope === 'pharmacy' ? 'الصيدلية' : 'المخازن'}`, columns, visible) } catch (err) { setError((err as Error).message) } }}>طباعة</button>
          <button className="btn-secondary" onClick={() => downloadExcel(scope === 'pharmacy' ? 'تنبيهات-الصيدلية' : 'تنبيهات-المخازن', columns, visible)}>Excel</button>
        </div>
      </div>
      <Notice error={error} />
      <p className="mb-3 text-xs font-bold text-slate-500">يُحسب الرصيد الصالح (غير المنتهي) للقسم كله ويقارن بالحد الأدنى وحد إعادة الطلب المحددين في تعريف الصنف. الصلاحية: خلال 90 يومًا، والأحمر خلال 30 يومًا.</p>
      <div className="overflow-x-auto rounded-2xl border border-slate-200/80 bg-white">
        <table className="medical-table min-w-[980px]">
          <thead><tr>{columns.map((c) => <th key={c.key}>{c.label}</th>)}</tr></thead>
          <tbody>
            {visible.map((r, i) => (
              <tr key={`${r.kind}-${r.inventoryItemID}-${r.inventoryBatchID ?? i}`} className={r.severity === 'high' ? 'bg-red-50/60' : 'bg-amber-50/40'}>
                {columns.map((c) => <td key={c.key}>{c.format ? c.format(r) : String(r[c.key] ?? '')}</td>)}
              </tr>
            ))}
            {!visible.length && <tr><td colSpan={columns.length} className="p-5 text-center text-slate-500">لا توجد تنبيهات</td></tr>}
          </tbody>
        </table>
      </div>
    </Panel>
  )
}

const countStatus: Record<string, string> = { IN_PROGRESS: 'جارٍ — الحركة موقوفة', APPROVED: 'معتمد', CANCELLED: 'ملغى', DRAFT: 'مسودة قديمة' }

export function CountsPanel({ auth, locations }: { auth: AuthState; locations: Array<{ id: number; name: string }> }) {
  const [counts, setCounts] = useState<ApiRow[]>([])
  const [locationId, setLocationId] = useState<number | ''>('')
  const [notes, setNotes] = useState('')
  const [openId, setOpenId] = useState<number | null>(null)
  const [detail, setDetail] = useState<{ header: ApiRow; items: ApiRow[] } | null>(null)
  const [counted, setCounted] = useState<Record<number, string>>({})
  const [lineNotes, setLineNotes] = useState<Record<number, string>>({})
  const [search, setSearch] = useState('')
  const [onlyDiff, setOnlyDiff] = useState(false)
  const [message, setMessage] = useState('')
  const [error, setError] = useState('')

  const loadList = useCallback(async () => setCounts(await api<ApiRow[]>('/api/inventory/counts', {}, auth.token)), [auth.token])

  const openCount = useCallback(async (id: number) => {
    const data = await api<{ header: ApiRow; items: ApiRow[] }>(`/api/inventory/counts/${id}`, {}, auth.token)
    setDetail(data)
    setOpenId(id)
    setCounted(Object.fromEntries(data.items.map((l) => [Number(l.inventoryCountItemID), String(num(l.countedQty))])))
    setLineNotes(Object.fromEntries(data.items.map((l) => [Number(l.inventoryCountItemID), String(l.notes ?? '')])))
  }, [auth.token])

  useEffect(() => {
    const timer = setTimeout(() => loadList().catch((err) => setError(err.message)), 0)
    return () => clearTimeout(timer)
  }, [loadList])

  const run = async (action: () => Promise<string>) => {
    setMessage('')
    setError('')
    try {
      setMessage(await action())
    } catch (err) {
      setError(err instanceof Error ? err.message : 'تعذر تنفيذ العملية')
    }
  }

  const start = () => run(async () => {
    if (!locationId) throw new Error('اختر المخزن المراد جرده.')
    const name = locations.find((l) => l.id === locationId)?.name ?? ''
    if (!(await askConfirm(`بدء جرد «${name}» يوقف كل حركة هذا المخزن (توريد، صرف، تحويل، مرتجع) حتى اعتماد الجرد أو إلغائه. هل تريد البدء؟`, { title: 'بدء الجرد', confirmLabel: 'ابدأ الجرد' }))) return ''
    const res = await api<{ inventoryCountId: number; countNo: string; lines: number }>('/api/inventory/counts/start', { method: 'POST', body: JSON.stringify({ inventoryLocationId: locationId, notes: notes || null }) }, auth.token)
    setNotes('')
    await loadList()
    await openCount(res.inventoryCountId)
    return `بدأ الجرد ${res.countNo} (${res.lines} سطر). حركة المخزن موقوفة حتى الاعتماد أو الإلغاء.`
  })

  const changedLines = () => (detail?.items ?? [])
    .filter((l) => {
      const id = Number(l.inventoryCountItemID)
      return Number(counted[id]) !== num(l.countedQty) || (lineNotes[id] ?? '') !== String(l.notes ?? '')
    })
    .map((l) => {
      const id = Number(l.inventoryCountItemID)
      return { inventoryCountItemId: id, countedQty: Number(counted[id]), notes: lineNotes[id] || null }
    })

  const validate = () => {
    const bad = (detail?.items ?? []).filter((l) => {
      const v = counted[Number(l.inventoryCountItemID)]
      return v === '' || v == null || Number.isNaN(Number(v)) || Number(v) < 0
    })
    if (bad.length) throw new Error(`أدخل كمية صحيحة (صفر أو أكثر) لكل الأسطر. أسطر ناقصة: ${bad.length}`)
  }

  const save = () => run(async () => {
    validate()
    await api(`/api/inventory/counts/${openId}`, { method: 'PUT', body: JSON.stringify({ lines: changedLines() }) }, auth.token)
    await openCount(openId!)
    return 'تم حفظ الكميات المعدودة'
  })

  const approve = () => run(async () => {
    validate()
    const diffs = (detail?.items ?? []).filter((l) => Number(counted[Number(l.inventoryCountItemID)]) !== num(l.bookQty)).length
    if (!(await askConfirm(`سيُعتمد الجرد ويُنشأ سند تسوية معتمد بعدد ${diffs} فرق، ثم تعود حركة المخزن. لا يمكن التراجع. هل تريد الاعتماد؟`, { title: 'اعتماد الجرد', confirmLabel: 'اعتماد' }))) return ''
    const lines = changedLines()
    if (lines.length) await api(`/api/inventory/counts/${openId}`, { method: 'PUT', body: JSON.stringify({ lines }) }, auth.token)
    const res = await api<{ adjustmentNo?: string | null }>(`/api/inventory/counts/${openId}/approve`, { method: 'POST' }, auth.token)
    await loadList()
    await openCount(openId!)
    return res.adjustmentNo ? `تم اعتماد الجرد وإنشاء سند التسوية ${res.adjustmentNo}، وعادت حركة المخزن.` : 'تم اعتماد الجرد بدون فروقات، وعادت حركة المخزن.'
  })

  const cancel = () => run(async () => {
    const reason = await askReason('سبب إلغاء الجرد (تعود حركة المخزن ولا تُسجل أي فروقات):', { title: 'إلغاء الجرد', confirmLabel: 'إلغاء الجرد', minLength: 3 })
    if (!reason) return ''
    await api(`/api/inventory/counts/${openId}/cancel`, { method: 'POST', body: JSON.stringify({ reason }) }, auth.token)
    await loadList()
    await openCount(openId!)
    return 'تم إلغاء الجرد وعادت حركة المخزن.'
  })

  const isOpen = detail?.header.countStatus === 'IN_PROGRESS'
  const lines = (detail?.items ?? []).filter((l) => {
    const id = Number(l.inventoryCountItemID)
    const diff = Number(counted[id] ?? l.countedQty) - num(l.bookQty)
    return (!search.trim() || `${l.itemNameAr ?? ''} ${l.itemCode ?? ''} ${l.batchNo ?? ''}`.includes(search.trim())) && (!onlyDiff || diff !== 0)
  })
  const sheetColumns: ExportColumn[] = [
    { key: 'itemCode', label: 'الكود' },
    { key: 'itemNameAr', label: 'الصنف' },
    { key: 'batchNo', label: 'التشغيلة' },
    { key: 'expiryDate', label: 'الصلاحية', format: (r) => day(r.expiryDate) },
    { key: 'bookQty', label: 'رصيد النظام', format: (r) => String(num(r.bookQty)) },
    { key: 'countedQty', label: 'المعدود', format: (r) => (isOpen ? '' : String(num(r.countedQty))) },
    { key: 'differenceQty', label: 'الفرق', format: (r) => (isOpen ? '' : String(num(r.differenceQty))) },
    { key: 'notes', label: 'ملاحظات' },
  ]

  return (
    <div className="grid gap-6">
      <Panel>
        <h3 className="text-lg font-black">الجرد</h3>
        <p className="mt-1 text-sm text-slate-500">بدء الجرد يأخذ رصيد النظام لكل تشغيلة ويوقف حركة المخزن. أدخل الكمية المعدودة لكل سطر ثم اعتمد: يُنشأ سند تسوية معتمد بالفروقات تلقائيًا وتعود الحركة.</p>
        <div className="mt-4 grid gap-2 md:grid-cols-[1fr_2fr_auto]">
          <select className="input" value={locationId} onChange={(e) => setLocationId(Number(e.target.value) || '')}>
            <option value="">المخزن المراد جرده *</option>
            {locations.map((l) => <option key={l.id} value={l.id}>{l.name}</option>)}
          </select>
          <input className="input" value={notes} onChange={(e) => setNotes(e.target.value)} placeholder="ملاحظات (مثل: جرد نهاية الشهر)" />
          <button className="btn-primary" onClick={start}>بدء جرد جديد</button>
        </div>
        <div className="mt-3"><Notice message={message} error={error} /></div>
        <div className="mt-4 overflow-x-auto rounded-2xl border border-slate-200/80 bg-white">
          <table className="medical-table min-w-[900px]">
            <thead><tr><th>رقم الجرد</th><th>التاريخ</th><th>المخزن</th><th>الحالة</th><th>الأسطر</th><th>أسطر بفرق</th><th>سند التسوية</th><th>بدأه</th><th>اعتمده</th><th></th></tr></thead>
            <tbody>
              {counts.filter((c) => locations.some((l) => l.id === Number(c.inventoryLocationID))).map((c) => (
                <tr key={String(c.inventoryCountID)} className={c.countStatus === 'IN_PROGRESS' ? 'bg-amber-50' : ''}>
                  <td>{String(c.countNo ?? '')}</td><td>{day(c.countDate)}</td><td>{String(c.locationNameAr ?? '')}</td>
                  <td>{countStatus[String(c.countStatus)] ?? String(c.countStatus)}</td><td>{num(c.linesCount)}</td><td>{num(c.diffLines)}</td>
                  <td>{String(c.adjustmentVoucherNo ?? '-')}</td><td>{String(c.startedBy ?? '')}</td><td>{String(c.approvedBy ?? '')}</td>
                  <td><button className="btn-secondary" onClick={() => openCount(Number(c.inventoryCountID)).catch((err) => setError(err.message))}>{c.countStatus === 'IN_PROGRESS' ? 'إدخال المعدود' : 'عرض'}</button></td>
                </tr>
              ))}
              {!counts.length && <tr><td colSpan={10} className="p-5 text-center text-slate-500">لا توجد عمليات جرد</td></tr>}
            </tbody>
          </table>
        </div>
      </Panel>

      {detail && (
        <Panel>
          <div className="mb-4 flex flex-wrap items-center gap-2">
            <h3 className="text-lg font-black">جرد {String(detail.header.countNo)} — {String(detail.header.locationNameAr ?? '')}</h3>
            <span className="rounded-full bg-slate-100 px-3 py-1 text-xs font-black">{countStatus[String(detail.header.countStatus)] ?? String(detail.header.countStatus)}</span>
            {detail.header.adjustmentVoucherNo != null && <span className="rounded-full bg-emerald-50 px-3 py-1 text-xs font-black text-emerald-700">سند التسوية {String(detail.header.adjustmentVoucherNo)}</span>}
            <div className="mr-auto flex flex-wrap gap-2">
              <input className="input w-56" value={search} onChange={(e) => setSearch(e.target.value)} placeholder="بحث بالصنف أو التشغيلة" />
              <label className="flex items-center gap-2 rounded-2xl border border-slate-200 bg-white px-3 py-2 text-sm font-bold"><input type="checkbox" checked={onlyDiff} onChange={(e) => setOnlyDiff(e.target.checked)} />الفروقات فقط</label>
              <button className="btn-secondary" onClick={() => { try { printTable(`${isOpen ? 'كشف الجرد' : 'نتيجة الجرد'} ${detail.header.countNo}`, sheetColumns, lines, String(detail.header.locationNameAr ?? '')) } catch (err) { setError((err as Error).message) } }}>{isOpen ? 'طباعة كشف العد' : 'طباعة'}</button>
              <button className="btn-secondary" onClick={() => downloadExcel(`جرد-${detail.header.countNo}`, sheetColumns, lines)}>Excel</button>
            </div>
          </div>
          <div className="overflow-x-auto rounded-2xl border border-slate-200/80 bg-white">
            <table className="medical-table min-w-[980px]">
              <thead><tr><th>الكود</th><th>الصنف</th><th>التشغيلة</th><th>الصلاحية</th><th>رصيد النظام</th><th>المعدود</th><th>الفرق</th><th>ملاحظات</th></tr></thead>
              <tbody>
                {lines.map((l) => {
                  const id = Number(l.inventoryCountItemID)
                  const value = counted[id] ?? String(num(l.countedQty))
                  const diff = Number(value) - num(l.bookQty)
                  return (
                    <tr key={id} className={diff !== 0 ? 'bg-amber-50' : ''}>
                      <td>{String(l.itemCode ?? '')}</td><td>{String(l.itemNameAr ?? '')} <span className="text-xs text-slate-400">{String(l.unitNameAr ?? '')}</span></td>
                      <td>{String(l.batchNo ?? '-')}</td><td>{day(l.expiryDate)}</td><td>{num(l.bookQty)}</td>
                      <td>{isOpen ? <input className="input w-28" type="number" min="0" step="any" value={value} onChange={(e) => setCounted({ ...counted, [id]: e.target.value })} /> : num(l.countedQty)}</td>
                      <td className={diff < 0 ? 'font-black text-red-700' : diff > 0 ? 'font-black text-emerald-700' : ''}>{Number.isNaN(diff) ? '-' : diff}</td>
                      <td>{isOpen ? <input className="input" value={lineNotes[id] ?? ''} onChange={(e) => setLineNotes({ ...lineNotes, [id]: e.target.value })} placeholder="سبب الفرق" /> : String(l.notes ?? '')}</td>
                    </tr>
                  )
                })}
                {!lines.length && <tr><td colSpan={8} className="p-5 text-center text-slate-500">لا توجد أسطر</td></tr>}
              </tbody>
            </table>
          </div>
          {isOpen && (
            <div className="mt-4 flex flex-wrap gap-2">
              <button className="btn-secondary" onClick={save}>حفظ الكميات</button>
              <button className="btn-primary" onClick={approve}>اعتماد الجرد وإنشاء التسوية</button>
              <button className="btn-secondary text-red-700" onClick={cancel}>إلغاء الجرد</button>
            </div>
          )}
        </Panel>
      )}
    </div>
  )
}

export function ReturnFromIssueDialog({ auth, issueId, issueNo, onClose, onDone }: { auth: AuthState; issueId: number; issueNo?: string; onClose: () => void; onDone: (message: string, returnVoucherId?: number) => void }) {
  const [rows, setRows] = useState<ApiRow[]>([])
  const [qty, setQty] = useState<Record<number, string>>({})
  const [reasons, setReasons] = useState<Record<number, string>>({})
  const [notes, setNotes] = useState('')
  const [error, setError] = useState('')
  const [busy, setBusy] = useState(false)

  useEffect(() => {
    const timer = setTimeout(() => {
      api<ApiRow[]>(`/api/inventory/issues/${issueId}/returnable`, {}, auth.token).then(setRows).catch((err) => setError(err.message))
    }, 0)
    return () => clearTimeout(timer)
  }, [auth.token, issueId])

  const submit = async () => {
    const items = rows
      .map((r) => ({ id: Number(r.issueVoucherItemID), q: Number(qty[Number(r.issueVoucherItemID)] || 0), r }))
      .filter((x) => x.q !== 0)
    const errors: string[] = []
    if (!items.length) errors.push('أدخل كمية مرتجعة لصنف واحد على الأقل.')
    items.forEach((x) => {
      if (x.q < 0) errors.push(`«${x.r.itemNameAr}»: الكمية لا تكون سالبة.`)
      if (x.q > num(x.r.remainingQty)) errors.push(`«${x.r.itemNameAr}»: المتبقي القابل للإرجاع ${num(x.r.remainingQty)}.`)
    })
    if (errors.length) { setError(errors.join('\n')); return }
    setBusy(true)
    setError('')
    try {
      const res = await api<{ voucherNo: string; voucherId: number }>(`/api/inventory/issues/${issueId}/return`, {
        method: 'POST',
        body: JSON.stringify({ notes: notes || null, items: items.map((x) => ({ issueVoucherItemId: x.id, quantity: x.q, notes: reasons[x.id] || null })) }),
      }, auth.token)
      onDone(`تم إنشاء المرتجع ${res.voucherNo} كمسودة من فاتورة الصرف ${issueNo ?? ''}. اعتمده من شاشة المرتجعات ليعود الرصيد.`, res.voucherId)
    } catch (err) {
      setError(err instanceof Error ? err.message : 'تعذر إنشاء المرتجع')
    } finally {
      setBusy(false)
    }
  }

  return (
    <div className="fixed inset-0 z-[90] grid place-items-center bg-slate-900/40 p-4" onClick={onClose}>
      <div className="max-h-[90vh] w-full max-w-4xl overflow-y-auto rounded-3xl bg-white p-6 shadow-2xl" onClick={(e) => e.stopPropagation()} dir="rtl">
        <h3 className="text-lg font-black">مرتجع من فاتورة الصرف {issueNo ?? ''}</h3>
        <p className="mt-1 text-sm text-slate-500">يعود الصنف إلى نفس المخزن ونفس التشغيلة. لا يتجاوز المرتجع الكمية المصروفة مطروحًا منها ما أُرجع سابقًا.</p>
        <div className="mt-4 overflow-x-auto rounded-2xl border border-slate-200/80">
          <table className="medical-table min-w-[760px]">
            <thead><tr><th>الصنف</th><th>التشغيلة</th><th>المصروف</th><th>أُرجع سابقًا</th><th>المتبقي</th><th>الكمية المرتجعة</th><th>السبب</th></tr></thead>
            <tbody>
              {rows.map((r) => {
                const id = Number(r.issueVoucherItemID)
                return (
                  <tr key={id}>
                    <td>{String(r.itemNameAr ?? '')}</td><td>{String(r.batchNo ?? '-')}</td><td>{num(r.issuedQty)}</td><td>{num(r.returnedQty)}</td><td className="font-black">{num(r.remainingQty)}</td>
                    <td><input className="input w-28" type="number" min="0" max={num(r.remainingQty)} step="any" disabled={num(r.remainingQty) <= 0} value={qty[id] ?? ''} onChange={(e) => setQty({ ...qty, [id]: e.target.value })} /></td>
                    <td><input className="input" value={reasons[id] ?? ''} onChange={(e) => setReasons({ ...reasons, [id]: e.target.value })} placeholder="مثل: زائد عن الحاجة" /></td>
                  </tr>
                )
              })}
              {!rows.length && <tr><td colSpan={7} className="p-5 text-center text-slate-500">لا توجد أسطر</td></tr>}
            </tbody>
          </table>
        </div>
        <input className="input mt-3 w-full" value={notes} onChange={(e) => setNotes(e.target.value)} placeholder="ملاحظات المرتجع" />
        <div className="mt-3"><Notice error={error} /></div>
        <div className="mt-4 flex gap-2">
          <button className="btn-primary" disabled={busy} onClick={submit}>إنشاء المرتجع</button>
          <button className="btn-secondary" onClick={onClose}>إغلاق</button>
        </div>
      </div>
    </div>
  )
}

/** Batches that expire soon (or already expired) with stock, per location, earliest first. */
export function ExpiringPanel({ auth, scope, locations = [] }: { auth: AuthState; scope: Scope; locations?: Array<{ id: number; name: string }> }) {
  const [filter, setFilter] = useState({ days: 90, includeExpired: true, locationId: '' as number | '', search: '' })
  const [rows, setRows] = useState<ApiRow[]>([])
  const [summary, setSummary] = useState<ApiRow>({})
  const [error, setError] = useState('')

  const load = useCallback(async () => {
    const q = new URLSearchParams({ scope, days: String(filter.days), includeExpired: String(filter.includeExpired) })
    if (filter.locationId) q.set('locationId', String(filter.locationId))
    if (filter.search.trim()) q.set('search', filter.search.trim())
    const data = await api<{ items: ApiRow[]; summary: ApiRow }>(`/api/inventory/expiring?${q}`, {}, auth.token)
    setRows(data.items)
    setSummary(data.summary)
    setError('')
  }, [auth.token, scope, filter])

  useEffect(() => {
    const timer = setTimeout(() => load().catch((err) => setError(err.message)), 0)
    return () => clearTimeout(timer)
    // Reload when the window, the store or the expired switch changes; the search waits for the button.
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [filter.days, filter.includeExpired, filter.locationId])

  const left = (r: ApiRow) => num(r.daysLeft)
  const state = (r: ApiRow) => left(r) < 0 ? `منتهي منذ ${-left(r)} يوم` : left(r) === 0 ? 'ينتهي اليوم' : `باقي ${left(r)} يوم`
  const columns: ExportColumn[] = [
    { key: 'itemCode', label: 'الكود' },
    { key: 'itemNameAr', label: 'الصنف' },
    { key: 'locationNameAr', label: 'المخزن' },
    { key: 'batchNo', label: 'التشغيلة' },
    { key: 'expiryDate', label: 'تاريخ الانتهاء', format: (r) => day(r.expiryDate) },
    { key: 'daysLeft', label: 'المدة', format: state },
    { key: 'qty', label: 'الكمية', format: (r) => `${num(r.qty)} ${String(r.unitNameAr ?? '')}` },
    { key: 'stockValue', label: 'القيمة', format: (r) => num(r.stockValue).toFixed(2) },
    { key: 'action', label: 'الإجراء المقترح', format: (r) => left(r) < 0 ? kindAction.EXPIRED : kindAction.EXPIRING },
  ]
  const rowClass = (r: ApiRow) => left(r) < 0 ? 'bg-rose-50' : left(r) <= 30 ? 'bg-amber-50' : ''

  return (
    <Panel>
      <div className="mb-4 flex flex-wrap items-center gap-2">
        <h3 className="text-lg font-black">الأصناف التي قاربت على الانتهاء</h3>
        <div className="mr-auto flex gap-2">
          <button className="btn-secondary" onClick={() => { try { printTable('الأصناف التي قاربت على الانتهاء', columns, rows, `خلال ${filter.days} يوما`) } catch (err) { setError((err as Error).message) } }}>طباعة</button>
          <button className="btn-secondary" onClick={() => downloadExcel('اصناف-قاربت-الانتهاء', columns, rows)}>Excel</button>
        </div>
      </div>
      <div className="mb-4 flex flex-wrap items-center gap-2">
        <select className="input w-44" value={filter.days} onChange={(e) => setFilter({ ...filter, days: Number(e.target.value) })}>
          {[30, 60, 90, 180, 365].map((d) => <option key={d} value={d}>خلال {d} يوما</option>)}
        </select>
        {locations.length > 1 && (
          <select className="input w-52" value={filter.locationId} onChange={(e) => setFilter({ ...filter, locationId: Number(e.target.value) || '' })}>
            <option value="">كل المخازن</option>
            {locations.map((l) => <option key={l.id} value={l.id}>{l.name}</option>)}
          </select>
        )}
        <label className="flex items-center gap-2 rounded-2xl border border-slate-200 bg-white px-4 py-3 text-sm font-bold"><input type="checkbox" checked={filter.includeExpired} onChange={(e) => setFilter({ ...filter, includeExpired: e.target.checked })} />إظهار المنتهي فعلا</label>
        <input className="input w-64" value={filter.search} onChange={(e) => setFilter({ ...filter, search: e.target.value })} onKeyDown={(e) => { if (e.key === 'Enter') load().catch((err) => setError(err.message)) }} placeholder="الصنف أو الكود أو التشغيلة" />
        <button className="btn-secondary" onClick={() => load().catch((err) => setError(err.message))}>بحث</button>
      </div>
      <div className="mb-4 flex flex-wrap gap-2 text-sm font-bold">
        <span className="rounded-full bg-rose-100 px-3 py-1.5 text-rose-800">منتهي: {num(summary.expired)} — قيمته {num(summary.expiredValue).toFixed(2)}</span>
        <span className="rounded-full bg-amber-100 px-3 py-1.5 text-amber-800">خلال 30 يوما: {num(summary.within30)}</span>
        <span className="rounded-full bg-slate-100 px-3 py-1.5 text-slate-700">بعد ذلك: {num(summary.later)}</span>
        <span className="rounded-full bg-slate-100 px-3 py-1.5 text-slate-700">قيمة ما سينتهي: {num(summary.expiringValue).toFixed(2)}</span>
      </div>
      <Notice error={error} />
      <div className="overflow-x-auto rounded-2xl border border-slate-200/80 bg-white">
        <table className="medical-table min-w-[960px]">
          <thead><tr>{columns.map((c) => <th key={c.key}>{c.label}</th>)}</tr></thead>
          <tbody>
            {rows.map((r) => (
              <tr key={`${String(r.inventoryBatchID)}-${String(r.inventoryLocationID)}`} className={rowClass(r)}>
                {columns.map((c) => <td key={c.key}>{c.format ? c.format(r) : String(r[c.key] ?? '')}</td>)}
              </tr>
            ))}
            {!rows.length && <tr><td colSpan={columns.length} className="p-5 text-center text-slate-500">لا توجد أصناف تنتهي خلال هذه المدة</td></tr>}
          </tbody>
        </table>
      </div>
      <p className="mt-2 text-xs font-bold text-slate-500">الأحمر منتهي فعلا، والأصفر ينتهي خلال 30 يوما. الصرف يتم تلقائيا من الأقرب انتهاء.</p>
    </Panel>
  )
}
