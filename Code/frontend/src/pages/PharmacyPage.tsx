import { useEffect, useState } from 'react'
import { Panel } from '../components/shared'
import { CountsPanel, StockAlertsPanel } from '../components/StockControl'
import { PharmacyDispensePanel } from '../components/PharmacyDispense'
import { api } from '../lib/api'
import { downloadExcel, printTable, type ExportColumn } from '../lib/exportTable'
import type { ApiRow, AuthState } from '../types'

// The pharmacy as its own section. It sees only its own stock (usable, reserved for prepared bags, free,
// expired) and asks the main store to load it. The store keeper approves the load in the stores section;
// only then does the stock arrive here, with the same batches and expiry dates.

type PharmacyTab = 'stock' | 'dispense' | 'requests' | 'alerts' | 'counts'
type RequestLine = { inventoryItemId: number | ''; quantity: number | ''; notes: string }
const emptyLine: RequestLine = { inventoryItemId: '', quantity: '', notes: '' }

const statusLabel: Record<string, string> = { DRAFT: 'بانتظار اعتماد المخزن', APPROVED: 'تم التحميل', CANCELLED: 'ملغى' }
const num = (value: unknown) => Number(value ?? 0)

export function PharmacyPage({ auth }: { auth: AuthState }) {
  const canRequest = auth.permissions.includes('PHARMACY.REQUEST') || auth.permissions.includes('PHARMACY.MANAGE')
  const canDispense = auth.permissions.includes('PHARMACY.DISPENSE') || auth.permissions.includes('PHARMACY.MANAGE')
  const canSeeRequests = auth.permissions.includes('PHARMACY.VIEW') || auth.permissions.includes('PHARMACY.REQUEST')
  const [tab, setTab] = useState<PharmacyTab>('stock')
  const canCount = auth.permissions.includes('PHARMACY.MANAGE') || auth.permissions.includes('INVENTORY.COUNT')
  const [pharmacyLocationId, setPharmacyLocationId] = useState<number | null>(null)
  const [stock, setStock] = useState<ApiRow[]>([])
  const [requests, setRequests] = useState<ApiRow[]>([])
  const [pendingRx, setPendingRx] = useState(0)
  const [search, setSearch] = useState('')
  const [onlyStocked, setOnlyStocked] = useState(false)
  const [lines, setLines] = useState<RequestLine[]>([{ ...emptyLine }])
  const [notes, setNotes] = useState('')
  const [message, setMessage] = useState('')
  const [error, setError] = useState('')

  const load = async () => {
    const data = await api<{ items: ApiRow[]; pharmacyLocationId: number }>('/api/pharmacy/stock', {}, auth.token)
    setStock(data.items)
    setPharmacyLocationId(data.pharmacyLocationId)
    if (canSeeRequests) setRequests(await api<ApiRow[]>('/api/pharmacy/requests', {}, auth.token))
    if (canDispense || auth.permissions.includes('PHARMACY.VIEW')) setPendingRx((await api<ApiRow[]>('/api/pharmacy/prescriptions?status=PENDING', {}, auth.token)).length)
  }

  useEffect(() => {
    const timer = setTimeout(() => load().catch((err) => setError(err.message)), 0)
    return () => clearTimeout(timer)
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [])

  const visible = stock.filter((row) =>
    (!search.trim() || `${row.itemNameAr ?? ''} ${row.itemCode ?? ''}`.includes(search.trim())) &&
    (!onlyStocked || num(row.usableQty) > 0 || num(row.expiredQty) > 0))

  const columns: ExportColumn[] = [
    { key: 'itemCode', label: 'الكود' },
    { key: 'itemNameAr', label: 'الصنف' },
    { key: 'unitNameAr', label: 'الوحدة' },
    { key: 'usableQty', label: 'الرصيد الصالح', format: (r) => String(num(r.usableQty)) },
    { key: 'reservedQty', label: 'محجوز لشنط مجهزة', format: (r) => String(num(r.reservedQty)) },
    // A prepared bag can hold more than is left (stock moved or counted out after preparing): show the shortage plainly.
    { key: 'freeQty', label: 'الرصيد الحر', format: (r) => (num(r.freeQty) < 0 ? `عجز ${-num(r.freeQty)} عن الشنط المجهزة` : String(num(r.freeQty))) },
    { key: 'expiredQty', label: 'منتهي الصلاحية', format: (r) => String(num(r.expiredQty)) },
    { key: 'nearestExpiry', label: 'أقرب صلاحية', format: (r) => r.nearestExpiry ? String(r.nearestExpiry).slice(0, 10) : '-' },
  ]

  const submitRequest = async () => {
    const used = lines.filter((l) => l.inventoryItemId || l.quantity)
    const errors: string[] = []
    if (!used.length) errors.push('أضف صنفا واحدا على الأقل.')
    used.forEach((l, i) => {
      if (!l.inventoryItemId) errors.push(`السطر ${i + 1}: اختر الصنف.`)
      if (!l.quantity || Number(l.quantity) <= 0) errors.push(`السطر ${i + 1}: الكمية يجب أن تكون أكبر من صفر.`)
    })
    if (new Set(used.map((l) => l.inventoryItemId)).size !== used.length) errors.push('الصنف مكرر في الطلب. اجمع الكمية في سطر واحد.')
    setMessage('')
    if (errors.length) { setError(errors.join('\n')); return }
    setError('')
    try {
      const result = await api<{ voucherNo: string }>('/api/pharmacy/requests', { method: 'POST', body: JSON.stringify({ notes: notes || null, items: used.map((l) => ({ inventoryItemId: Number(l.inventoryItemId), quantity: Number(l.quantity), notes: l.notes || null })) }) }, auth.token)
      setMessage(`تم إرسال طلب التحميل ${result.voucherNo} إلى المخزن الرئيسي. يصل الرصيد بعد اعتماد أمين المخزن.`)
      setLines([{ ...emptyLine }])
      setNotes('')
      await load()
    } catch (err) {
      setError(err instanceof Error ? err.message : 'تعذر إرسال الطلب')
    }
  }

  return (
    <div className="grid gap-6">
      <Panel>
        <div>
          <h2 className="text-xl font-black">الصيدلية</h2>
          <p className="mt-1 text-sm text-slate-500">رصيد الصيدلية الخاص بها، والصرف المباشر بوصفة، وطلبات التحميل من المخزن الرئيسي. الصيدلية لا تستلم من الموردين مباشرة.</p>
        </div>
        <div className="mt-4 flex flex-wrap gap-2 border-b border-slate-100 pb-3">
          {([['stock', 'أصناف ورصيد الصيدلية'], ...(canDispense || auth.permissions.includes('PHARMACY.VIEW') ? [['dispense', pendingRx ? `الصرف بوصفة (${pendingRx} بانتظار الصرف)` : 'الصرف بوصفة']] as const : []), ['alerts', 'التنبيهات'], ...(canSeeRequests ? [['requests', 'طلبات التحميل من المخزن']] as const : []), ...(canCount ? [['counts', 'جرد الصيدلية']] as const : [])] as ReadonlyArray<readonly [PharmacyTab, string]>).map(([id, label]) => (
            <button key={id} type="button" onClick={() => setTab(id)} className={`rounded-2xl px-4 py-2 text-sm font-black ${tab === id ? 'bg-sky-600 text-white' : 'bg-slate-100 text-slate-700 hover:bg-slate-200'}`}>{label}</button>
          ))}
        </div>
        {message && <div className="mt-4 rounded-2xl bg-emerald-50 p-3 text-sm font-bold text-emerald-700">{message}</div>}
        {error && <div className="mt-4 whitespace-pre-line rounded-2xl bg-red-50 p-3 text-sm font-bold text-red-700">{error}</div>}
      </Panel>

      {tab === 'stock' && (
        <Panel>
          <div className="mb-4 flex flex-wrap items-center gap-2">
            <input className="input w-72" value={search} onChange={(e) => setSearch(e.target.value)} placeholder="بحث بالاسم أو الكود" />
            <label className="flex items-center gap-2 rounded-2xl border border-slate-200 bg-white px-4 py-3 text-sm font-bold"><input type="checkbox" checked={onlyStocked} onChange={(e) => setOnlyStocked(e.target.checked)} />الأصناف التي لها رصيد فقط</label>
            <div className="mr-auto flex gap-2">
              <button className="btn-secondary" onClick={() => { try { printTable('أصناف ورصيد الصيدلية', columns, visible) } catch (err) { setError((err as Error).message) } }}>طباعة</button>
              <button className="btn-secondary" onClick={() => downloadExcel('رصيد-الصيدلية', columns, visible)}>Excel</button>
            </div>
          </div>
          <div className="overflow-x-auto rounded-2xl border border-slate-200/80 bg-white">
            <table className="medical-table min-w-[820px]">
              <thead><tr>{columns.map((c) => <th key={c.key}>{c.label}</th>)}</tr></thead>
              <tbody>
                {visible.map((row) => {
                  const low = row.reorderPointQty != null && num(row.freeQty) <= num(row.reorderPointQty)
                  return (
                    <tr key={String(row.inventoryItemID)} className={low ? 'bg-amber-50' : ''}>
                      {columns.map((c) => <td key={c.key}>{c.format ? c.format(row) : String(row[c.key] ?? '')}</td>)}
                    </tr>
                  )
                })}
                {!visible.length && <tr><td colSpan={columns.length} className="p-5 text-center text-slate-500">لا توجد أصناف</td></tr>}
              </tbody>
            </table>
          </div>
          <p className="mt-2 text-xs font-bold text-slate-500">الأسطر المظللة وصل رصيدها الحر إلى حد إعادة الطلب.</p>
        </Panel>
      )}

      {tab === 'dispense' && <PharmacyDispensePanel auth={auth} stock={stock} onStockChanged={load} />}
      {tab === 'alerts' && <StockAlertsPanel auth={auth} scope="pharmacy" />}
      {tab === 'counts' && canCount && pharmacyLocationId != null && <CountsPanel auth={auth} locations={[{ id: pharmacyLocationId, name: 'الصيدلية' }]} />}

      {tab === 'requests' && (
        <div className="grid gap-6">
          {canRequest && (
            <Panel>
              <h3 className="mb-4 text-lg font-black">طلب تحميل جديد من المخزن الرئيسي</h3>
              <form className="grid gap-3" onSubmit={(e) => { e.preventDefault(); submitRequest() }}>
                {lines.map((line, index) => (
                  <div key={index} className="grid gap-2 md:grid-cols-[2fr_1fr_2fr_auto]">
                    <select className="input" value={line.inventoryItemId} onChange={(e) => setLines(lines.map((l, i) => i === index ? { ...l, inventoryItemId: Number(e.target.value) || '' } : l))}>
                      <option value="">الصنف *</option>
                      {stock.map((s) => <option key={String(s.inventoryItemID)} value={Number(s.inventoryItemID)}>{String(s.itemNameAr ?? '')} — في الصيدلية {num(s.freeQty)}</option>)}
                    </select>
                    <input className="input" type="number" min="0" step="any" value={line.quantity} onChange={(e) => setLines(lines.map((l, i) => i === index ? { ...l, quantity: Number(e.target.value) || '' } : l))} placeholder="الكمية *" />
                    <input className="input" value={line.notes} onChange={(e) => setLines(lines.map((l, i) => i === index ? { ...l, notes: e.target.value } : l))} placeholder="ملاحظة" />
                    <button type="button" className="btn-secondary" onClick={() => setLines(lines.length > 1 ? lines.filter((_, i) => i !== index) : [{ ...emptyLine }])}>حذف</button>
                  </div>
                ))}
                <div className="flex flex-wrap gap-2">
                  <button type="button" className="btn-secondary" onClick={() => setLines([...lines, { ...emptyLine }])}>سطر جديد</button>
                  <input className="input flex-1" value={notes} onChange={(e) => setNotes(e.target.value)} placeholder="ملاحظات الطلب" />
                  <button className="btn-primary">إرسال الطلب للمخزن</button>
                </div>
              </form>
            </Panel>
          )}
          <Panel>
            <h3 className="mb-4 text-lg font-black">طلبات التحميل</h3>
            <div className="overflow-x-auto rounded-2xl border border-slate-200/80 bg-white">
              <table className="medical-table min-w-[720px]">
                <thead><tr><th>رقم السند</th><th>التاريخ</th><th>من</th><th>الأصناف</th><th>إجمالي الكمية</th><th>الحالة</th><th>ملاحظات</th></tr></thead>
                <tbody>
                  {requests.map((r) => (
                    <tr key={String(r.transferVoucherID)}>
                      <td>{String(r.transferVoucherNo ?? '')}</td><td>{String(r.transferDate ?? '').slice(0, 10)}</td><td>{String(r.fromLocation ?? '')}</td>
                      <td>{String(r.itemsCount ?? 0)}</td><td>{num(r.totalQty)}</td><td>{statusLabel[String(r.transferStatus ?? '')] ?? String(r.transferStatus ?? '')}</td>
                      <td className="max-w-[260px] truncate">{String(r.notes ?? '')}</td>
                    </tr>
                  ))}
                  {!requests.length && <tr><td colSpan={7} className="p-5 text-center text-slate-500">لا توجد طلبات</td></tr>}
                </tbody>
              </table>
            </div>
          </Panel>
        </div>
      )}
    </div>
  )
}
