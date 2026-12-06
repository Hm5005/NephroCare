import { useEffect, useMemo, useState } from 'react'
import { Panel, SectionRows } from '../components/shared'
import { PatientPicker } from '../components/Pickers'
import { api } from '../lib/api'
import { askConfirm, askReason } from '../lib/dialogs'
import { patientFileNoFromScan } from '../lib/scan'
import { escapeHtml } from '../lib/shared'
import type { ApiRow, AuthState, LookupItem, OperationsLookups, PatientLookups } from '../types'

// Medication bags as their own section, next to the pharmacy: the month board, creating a bag and its items,
// the list of bags with details and print, and the monthly prescriptions that turn into bags.
// Bags are always prepared from the pharmacy stock; preparing reserves the quantity until delivery.

type BagTab = 'board' | 'create' | 'list' | 'prescriptions'
type RxLine = { inventoryItemId: number | ''; quantity: number | ''; doseText: string; frequencyText: string }

const emptyRxLine: RxLine = { inventoryItemId: '', quantity: '', doseText: '', frequencyText: '' }
const today = () => new Date().toISOString().slice(0, 10)

function bagPrintHtml(header: ApiRow, items: ApiRow[]) {
  const rows = items.map((item, index) => `
    <tr>
      <td>${index + 1}</td>
      <td><b>${escapeHtml(item.itemNameAr ?? '-')}</b></td>
      <td>${escapeHtml(item.doseText ?? '-')}</td>
      <td>${escapeHtml(item.frequencyText ?? '-')}</td>
      <td><b>${escapeHtml(item.quantity ?? 0)}</b> ${escapeHtml(item.unitNameAr ?? '')}</td>
      <td>${escapeHtml(item.batchNoSnapshot ?? '-')}</td>
      <td>${escapeHtml(item.expiryDateSnapshot ? String(item.expiryDateSnapshot).slice(0, 10) : '-')}</td>
    </tr>`).join('')
  return `<!doctype html><html lang="ar" dir="rtl"><head><meta charset="utf-8" />
<title>شنطة دواء ${escapeHtml(header.bagNo ?? '')}</title>
<style>
  @page { size: A4 portrait; margin: 12mm; }
  body { font-family: Tahoma, Arial, sans-serif; color: #0f172a; font-size: 13px; margin: 0; }
  .no-print { text-align: center; padding: 10px; background: #f1f5f9; }
  .no-print button { padding: 8px 20px; font-weight: bold; border: 0; border-radius: 8px; background: #0284c7; color: #fff; cursor: pointer; }
  h1 { color: #0369a1; font-size: 20px; margin: 12px 0; }
  .grid { display: grid; grid-template-columns: repeat(3, 1fr); gap: 8px; background: #f8fafc; border: 1px solid #e2e8f0; border-radius: 10px; padding: 10px; }
  .grid span { display: block; font-size: 11px; color: #64748b; }
  table { width: 100%; border-collapse: collapse; margin-top: 14px; }
  th { background: #e0f2fe; color: #0369a1; }
  th, td { border: 1px solid #cbd5e1; padding: 7px; text-align: right; }
  .sign { display: grid; grid-template-columns: 1fr 1fr; gap: 40px; margin-top: 40px; }
  .sign div { border-top: 1px solid #94a3b8; padding-top: 6px; text-align: center; }
  @media print { .no-print { display: none; } }
</style></head><body>
<div class="no-print"><button onclick="window.print()">طباعة</button></div>
<h1>إيصال استلام شنطة الدواء الشهرية</h1>
<div class="grid">
  <div><span>رقم الشنطة</span><b>${escapeHtml(header.bagNo ?? '-')}</b></div>
  <div><span>المريض</span><b>${escapeHtml(header.patientName ?? '-')}</b></div>
  <div><span>رقم الملف</span><b>${escapeHtml(header.medicalRecordNo ?? '-')}</b></div>
  <div><span>الشهر</span><b>${escapeHtml(header.bagMonth ?? '')}/${escapeHtml(header.bagYear ?? '')}</b></div>
  <div><span>الطبيب</span><b>${escapeHtml(header.doctorName ?? '-')}</b></div>
  <div><span>الحالة</span><b>${escapeHtml(header.statusNameAr ?? '-')}</b></div>
  <div><span>موعد الاستلام القادم</span><b>${escapeHtml(header.nextPickupDate ? String(header.nextPickupDate).slice(0, 10) : '-')}</b></div>
  <div><span>المستلم</span><b>${escapeHtml(header.receivedByName ?? '-')}</b></div>
</div>
<table><thead><tr><th>#</th><th>الدواء</th><th>الجرعة</th><th>التكرار</th><th>الكمية</th><th>التشغيلة</th><th>الصلاحية</th></tr></thead>
<tbody>${rows || '<tr><td colspan="7" style="text-align:center">لا توجد أصناف</td></tr>'}</tbody></table>
<div class="sign"><div>توقيع الصيدلي</div><div>توقيع المستلم</div></div>
</body></html>`
}

export function MedicationBagsPage({ auth }: { auth: AuthState }) {
  const canManage = auth.permissions.includes('PHARMACY.MANAGE')
  const canRx = auth.permissions.includes('PHARMACY.MONTHLY_PRESCRIPTION') || canManage
  // The prescribing doctor works only on the monthly prescriptions; the bags themselves are the pharmacy's.
  const canBags = auth.permissions.includes('PHARMACY.VIEW') || canManage
  const [tab, setTab] = useState<BagTab>(canBags ? 'board' : 'prescriptions')
  const [bags, setBags] = useState<ApiRow[]>([])
  const [dueBags, setDueBags] = useState<ApiRow[]>([])
  const [stock, setStock] = useState<ApiRow[]>([])
  const [prescriptions, setPrescriptions] = useState<ApiRow[]>([])
  const [units, setUnits] = useState<LookupItem[]>([])
  const [doctors, setDoctors] = useState<LookupItem[]>([])
  const [message, setMessage] = useState('')
  const [error, setError] = useState('')
  const [scan, setScan] = useState('')
  const [period, setPeriod] = useState({ year: new Date().getFullYear(), month: new Date().getMonth() + 1 })
  const [listSearch, setListSearch] = useState('')
  const [details, setDetails] = useState<{ header: ApiRow; items: ApiRow[] } | null>(null)
  const [bagForm, setBagForm] = useState({ patientId: '', doctorId: '', year: new Date().getFullYear(), month: new Date().getMonth() + 1, pickupDate: today(), notes: '' })
  const [itemForm, setItemForm] = useState({ bagId: '' as number | '', inventoryItemId: '' as number | '', quantity: '' as number | '', doseText: '', frequencyText: '', daysSupply: '' as number | '', instructions: '' })
  const [rxForm, setRxForm] = useState({ patientId: '', doctorId: '', year: new Date().getFullYear(), month: new Date().getMonth() + 1, notes: '', lines: [{ ...emptyRxLine }] as RxLine[] })

  const load = async () => {
    const [bagRows, due, stockData, lookups] = await Promise.all([
      canBags ? api<ApiRow[]>(`/api/pharmacy/bags?year=${period.year}&month=${period.month}`, {}, auth.token) : Promise.resolve([] as ApiRow[]),
      canBags ? api<ApiRow[]>('/api/pharmacy/bags/due', {}, auth.token) : Promise.resolve([] as ApiRow[]),
      api<{ items: ApiRow[] }>('/api/pharmacy/stock', {}, auth.token),
      api<OperationsLookups>('/api/inventory/lookups', {}, auth.token),
    ])
    setBags(bagRows)
    setDueBags(due)
    setStock(stockData.items)
    setUnits(lookups.units)
    if (canRx) setPrescriptions(await api<ApiRow[]>('/api/enterprise/pharmacy/monthly-prescriptions', {}, auth.token))
  }

  useEffect(() => {
    const timer = setTimeout(() => load().catch((err) => setError(err.message)), 0)
    return () => clearTimeout(timer)
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [period.year, period.month])

  useEffect(() => {
    api<PatientLookups>('/api/patients/lookups', {}, auth.token).then((data) => setDoctors(data.doctors ?? [])).catch(() => setDoctors([]))
  }, [auth.token])

  const run = async (text: string, action: () => Promise<unknown>) => {
    setMessage('')
    setError('')
    try {
      await action()
      setMessage(text)
      await load()
      return true
    } catch (err) {
      setError(err instanceof Error ? err.message : 'تعذر تنفيذ العملية')
      return false
    }
  }

  const scanFileNo = patientFileNoFromScan(scan) ?? (scan.trim() || null)
  const boardBags = scanFileNo ? bags.filter((b) => String(b.medicalRecordNo ?? '') === scanFileNo) : bags
  const openBags = bags.filter((b) => ['DRAFT', 'APPROVED'].includes(String(b.statusCode ?? '')))
  const stockById = useMemo(() => new Map(stock.map((s) => [Number(s.inventoryItemID), s])), [stock])
  const listRows = bags.filter((b) => !listSearch.trim() || `${b.patientName ?? ''} ${b.medicalRecordNo ?? ''} ${b.bagNo ?? ''}`.includes(listSearch.trim()))
  const itemLabel = (s: ApiRow) => `${String(s.itemNameAr ?? '')} — المتاح ${Number(s.freeQty ?? 0)}`

  const showDetails = async (id: number) => {
    try {
      const data = await api<{ header: ApiRow[]; items: ApiRow[] }>(`/api/pharmacy/bags/${id}`, {}, auth.token)
      setDetails({ header: data.header[0] ?? {}, items: data.items })
    } catch (err) {
      setError(err instanceof Error ? err.message : 'تعذر فتح الشنطة')
    }
  }

  const printBag = async (id: number) => {
    try {
      const data = await api<{ header: ApiRow[]; items: ApiRow[] }>(`/api/pharmacy/bags/${id}/receipt`, {}, auth.token)
      const popup = window.open('', '_blank', 'width=1000,height=800')
      if (!popup) throw new Error('تعذر فتح نافذة الطباعة. يرجى السماح بالنوافذ المنبثقة.')
      popup.document.open()
      popup.document.write(bagPrintHtml(data.header[0] ?? {}, data.items))
      popup.document.close()
      popup.focus()
    } catch (err) {
      setError(err instanceof Error ? err.message : 'تعذرت الطباعة')
    }
  }

  const prepareBag = (id: number) => run('تم تجهيز الشنطة وحجز أصنافها من رصيد الصيدلية', () =>
    api(`/api/pharmacy/bags/${id}/prepare`, { method: 'POST', body: JSON.stringify({ inventoryLocationId: 0, notes: 'تجهيز من قسم شنط الدواء' }) }, auth.token))

  const deliverBag = async (id: number) => {
    const receiver = await askReason('اكتب اسم مستلم الشنطة (المريض أو قريبه):', { title: 'تسليم شنطة الدواء', confirmLabel: 'تسليم وخصم', minLength: 2 })
    if (!receiver) return
    await run('تم تسليم الشنطة وخصم أصنافها من رصيد الصيدلية', () =>
      api(`/api/pharmacy/bags/${id}/deliver`, { method: 'POST', body: JSON.stringify({ receivedByName: receiver, dispensedAt: new Date().toISOString(), notes: 'تسليم من قسم شنط الدواء' }) }, auth.token))
  }

  const createBag = () => {
    const errors: string[] = []
    if (!bagForm.patientId) errors.push('اختر المريض.')
    if (!bagForm.pickupDate) errors.push('حدد موعد الاستلام.')
    if (errors.length) { setError(errors.join('\n')); return }
    run('تم إنشاء شنطة الدواء. أضف أصنافها ثم جهزها من اللوحة.', async () => {
      const result = await api<{ medicationBagId: number }>('/api/pharmacy/bags', { method: 'POST', body: JSON.stringify({ patientId: Number(bagForm.patientId), bagYear: bagForm.year, bagMonth: bagForm.month, prescribedByStaffId: bagForm.doctorId ? Number(bagForm.doctorId) : auth.user.staffId ?? null, expectedPickupDate: bagForm.pickupDate, notes: bagForm.notes || null }) }, auth.token)
      setItemForm((f) => ({ ...f, bagId: result.medicationBagId }))
    })
  }

  const addItem = () => {
    const errors: string[] = []
    if (!itemForm.bagId) errors.push('اختر الشنطة.')
    if (!itemForm.inventoryItemId) errors.push('اختر الدواء.')
    if (!itemForm.quantity || Number(itemForm.quantity) <= 0) errors.push('الكمية يجب أن تكون أكبر من صفر.')
    if (errors.length) { setError(errors.join('\n')); return }
    const item = stockById.get(Number(itemForm.inventoryItemId))
    run('تمت إضافة الدواء إلى الشنطة', () => api('/api/pharmacy/bag-items', { method: 'POST', body: JSON.stringify({
      medicationBagId: itemForm.bagId, inventoryItemId: itemForm.inventoryItemId, quantity: itemForm.quantity,
      unitId: units.find((u) => u.name === item?.unitNameAr)?.id ?? null,
      doseText: itemForm.doseText || null, frequencyText: itemForm.frequencyText || null,
      daysSupply: itemForm.daysSupply || null, instructions: itemForm.instructions || null,
    }) }, auth.token)).then((ok) => { if (ok) setItemForm((f) => ({ ...f, inventoryItemId: '', quantity: '', doseText: '', frequencyText: '', daysSupply: '', instructions: '' })) })
  }

  const saveRx = () => {
    const lines = rxForm.lines.filter((l) => l.inventoryItemId || l.quantity)
    const errors: string[] = []
    if (!rxForm.patientId) errors.push('اختر المريض.')
    if (!rxForm.doctorId) errors.push('حدد الطبيب الواصف.')
    if (!lines.length) errors.push('أضف دواء واحدا على الأقل.')
    lines.forEach((l, i) => {
      if (!l.inventoryItemId) errors.push(`السطر ${i + 1}: اختر الدواء.`)
      if (!l.quantity || Number(l.quantity) <= 0) errors.push(`السطر ${i + 1}: الكمية يجب أن تكون أكبر من صفر.`)
    })
    if (errors.length) { setError(errors.join('\n')); return }
    run('تم حفظ الوصفة الشهرية كمسودة', () => api('/api/enterprise/pharmacy/monthly-prescriptions', { method: 'POST', body: JSON.stringify({
      patientId: Number(rxForm.patientId), year: rxForm.year, month: rxForm.month, doctorStaffId: Number(rxForm.doctorId), notes: rxForm.notes || null,
      items: lines.map((l) => ({ inventoryItemId: Number(l.inventoryItemId), quantity: Number(l.quantity), doseText: l.doseText || null, frequencyText: l.frequencyText || null, unitId: units.find((u) => u.name === stockById.get(Number(l.inventoryItemId))?.unitNameAr)?.id ?? null })),
    }) }, auth.token)).then((ok) => { if (ok) setRxForm((f) => ({ ...f, patientId: '', notes: '', lines: [{ ...emptyRxLine }] })) })
  }

  const approveRx = async (id: number, no: string) => {
    if (!await askConfirm(`اعتماد الوصفة ${no} وتحويلها إلى شنطة دواء؟`, { title: 'اعتماد الوصفة', confirmLabel: 'اعتماد وتحويل' })) return
    run('تم اعتماد الوصفة وتحويلها إلى شنطة دواء', () => api(`/api/enterprise/pharmacy/monthly-prescriptions/${id}/approve-to-bag`, { method: 'POST', body: JSON.stringify({ notes: 'اعتماد من قسم شنط الدواء' }) }, auth.token))
  }

  const tabs: Array<[BagTab, string, boolean]> = [
    ['board', 'لوحة الشهر', canBags],
    ['create', 'إنشاء شنطة وأصنافها', canManage],
    ['list', 'قائمة الشنط', canBags],
    ['prescriptions', 'الوصفات الشهرية', canRx],
  ]
  const monthOptions = Array.from({ length: 12 }, (_, i) => i + 1)

  return (
    <div className="grid gap-6">
      <Panel>
        <div className="flex flex-col gap-4 xl:flex-row xl:items-center xl:justify-between">
          <div>
            <h2 className="text-xl font-black">شنط الدواء الشهرية</h2>
            <p className="mt-1 text-sm text-slate-500">قسم مستقل بجانب الصيدلية: الوصفات الشهرية، إنشاء الشنط، التجهيز من رصيد الصيدلية مع حجز الكمية، والتسليم والطباعة.</p>
          </div>
          <div className="flex flex-wrap items-center gap-2">
            <select className="input w-28" value={period.month} onChange={(e) => setPeriod({ ...period, month: Number(e.target.value) })}>{monthOptions.map((m) => <option key={m} value={m}>شهر {m}</option>)}</select>
            <input className="input w-28" type="number" value={period.year} onChange={(e) => setPeriod({ ...period, year: Number(e.target.value) || new Date().getFullYear() })} />
          </div>
        </div>
        <div className="mt-4 flex flex-wrap gap-2 border-b border-slate-100 pb-3">
          {tabs.filter(([, , show]) => show).map(([id, label]) => (
            <button key={id} type="button" onClick={() => setTab(id)} className={`rounded-2xl px-4 py-2 text-sm font-black ${tab === id ? 'bg-sky-600 text-white' : 'bg-slate-100 text-slate-700 hover:bg-slate-200'}`}>{label}</button>
          ))}
        </div>
        {message && <div className="mt-4 rounded-2xl bg-emerald-50 p-3 text-sm font-bold text-emerald-700">{message}</div>}
        {error && <div className="mt-4 whitespace-pre-line rounded-2xl bg-red-50 p-3 text-sm font-bold text-red-700">{error}</div>}
      </Panel>

      {tab === 'board' && (
        <Panel>
          <div className="mb-4 flex flex-col gap-3 md:flex-row md:items-center md:justify-between">
            <h3 className="text-lg font-black">لوحة شنط شهر {period.month}/{period.year}</h3>
            <div className="flex flex-wrap items-center gap-2">
              <input className="input w-72" value={scan} onChange={(e) => setScan(e.target.value)} placeholder="امسح بطاقة المريض أو اكتب رقم الملف" />
              {scanFileNo && <button type="button" className="btn-secondary" onClick={() => setScan('')}>عرض الكل</button>}
            </div>
          </div>
          {scanFileNo && <p className="mb-3 rounded-2xl bg-sky-50 p-3 text-sm font-bold text-sky-800">{boardBags.length ? `شنط المريض صاحب الملف ${scanFileNo}: ${boardBags.length}` : `لا توجد شنط لصاحب الملف ${scanFileNo}`}</p>}
          {dueBags.length > 0 && <div className="mb-4"><SectionRows title="اقترب موعد الاستلام" rows={dueBags} /></div>}
          <div className="grid gap-4 lg:grid-cols-3">
            {([
              ['بانتظار التجهيز', ['DRAFT', 'APPROVED'], 'border-amber-200 bg-amber-50'],
              ['مجهزة ومحجوزة — جاهزة للتسليم', ['PREPARED', 'READY'], 'border-sky-200 bg-sky-50'],
              ['سُلّمت', ['DISPENSED', 'DELIVERED'], 'border-emerald-200 bg-emerald-50'],
            ] as const).map(([title, codes, tone]) => {
              const column = boardBags.filter((b) => (codes as readonly string[]).includes(String(b.statusCode ?? '')))
              return (
                <div key={title} className={`rounded-2xl border p-3 ${tone}`}>
                  <h4 className="mb-3 font-black">{title} <span className="text-slate-500">({column.length})</span></h4>
                  <div className="grid max-h-[520px] gap-2 overflow-y-auto">
                    {column.map((b) => {
                      const id = Number(b.medicationBagID)
                      const code = String(b.statusCode ?? '')
                      return (
                        <div key={id} className="rounded-xl bg-white p-3 shadow-sm">
                          <b className="block">{String(b.patientName ?? '')}</b>
                          <span className="block text-xs text-slate-500">{String(b.bagNo ?? '')} — {String(b.itemCount ?? 0)} أصناف{b.nextPickupDate ? ` — الاستلام ${String(b.nextPickupDate).slice(0, 10)}` : ''}</span>
                          <div className="mt-2 flex flex-wrap gap-2">
                            {canManage && (code === 'DRAFT' || code === 'APPROVED') && <button className="btn-primary" onClick={() => prepareBag(id)}>تجهيز وحجز</button>}
                            {canManage && (code === 'PREPARED' || code === 'READY') && <button className="btn-primary" onClick={() => deliverBag(id)}>تسليم وخصم</button>}
                            <button className="btn-secondary" onClick={() => { setTab('list'); showDetails(id) }}>التفاصيل</button>
                            <button className="btn-secondary" onClick={() => printBag(id)}>طباعة</button>
                          </div>
                        </div>
                      )
                    })}
                    {!column.length && <p className="rounded-xl bg-white/70 p-3 text-center text-xs font-bold text-slate-500">لا توجد شنط</p>}
                  </div>
                </div>
              )
            })}
          </div>
        </Panel>
      )}

      {tab === 'create' && canManage && (
        <div className="grid gap-6 xl:grid-cols-[420px_1fr]">
          <Panel>
            <h3 className="mb-4 text-lg font-black">شنطة جديدة</h3>
            <form className="grid gap-3" onSubmit={(e) => { e.preventDefault(); createBag() }}>
              <label className="text-sm font-bold">المريض <span className="text-red-600">*</span></label>
              <PatientPicker value={bagForm.patientId} onChange={(id) => setBagForm({ ...bagForm, patientId: id })} />
              <label className="text-sm font-bold">الطبيب الواصف</label>
              <select className="input" value={bagForm.doctorId} onChange={(e) => setBagForm({ ...bagForm, doctorId: e.target.value })}><option value="">—</option>{doctors.map((d) => <option key={d.id} value={d.id}>{d.name}</option>)}</select>
              <div className="grid grid-cols-2 gap-2">
                <select className="input" value={bagForm.month} onChange={(e) => setBagForm({ ...bagForm, month: Number(e.target.value) })}>{monthOptions.map((m) => <option key={m} value={m}>شهر {m}</option>)}</select>
                <input className="input" type="number" value={bagForm.year} onChange={(e) => setBagForm({ ...bagForm, year: Number(e.target.value) })} />
              </div>
              <label className="text-sm font-bold">موعد الاستلام <span className="text-red-600">*</span></label>
              <input className="input" type="date" value={bagForm.pickupDate} onChange={(e) => setBagForm({ ...bagForm, pickupDate: e.target.value })} />
              <input className="input" value={bagForm.notes} onChange={(e) => setBagForm({ ...bagForm, notes: e.target.value })} placeholder="ملاحظات" />
              <button className="btn-primary">إنشاء الشنطة</button>
            </form>
          </Panel>
          <Panel>
            <h3 className="mb-1 text-lg font-black">إضافة دواء إلى شنطة</h3>
            <p className="mb-4 text-xs font-bold text-slate-500">الرصيد المعروض هو الرصيد الحر في الصيدلية (الصالح ناقص المحجوز لشنط مجهزة). الشنطة تُجهز من الصيدلية فقط.</p>
            <form className="grid gap-3 md:grid-cols-3" onSubmit={(e) => { e.preventDefault(); addItem() }}>
              <select className="input md:col-span-3" value={itemForm.bagId} onChange={(e) => setItemForm({ ...itemForm, bagId: Number(e.target.value) || '' })}><option value="">اختر الشنطة (بانتظار التجهيز) *</option>{openBags.map((b) => <option key={String(b.medicationBagID)} value={Number(b.medicationBagID)}>{String(b.bagNo ?? '')} — {String(b.patientName ?? '')}</option>)}</select>
              <select className="input md:col-span-2" value={itemForm.inventoryItemId} onChange={(e) => setItemForm({ ...itemForm, inventoryItemId: Number(e.target.value) || '' })}><option value="">الدواء *</option>{stock.map((s) => <option key={String(s.inventoryItemID)} value={Number(s.inventoryItemID)}>{itemLabel(s)}</option>)}</select>
              <input className="input" type="number" min="0" step="any" value={itemForm.quantity} onChange={(e) => setItemForm({ ...itemForm, quantity: Number(e.target.value) || '' })} placeholder="الكمية *" />
              <input className="input" value={itemForm.doseText} onChange={(e) => setItemForm({ ...itemForm, doseText: e.target.value })} placeholder="الجرعة" />
              <input className="input" value={itemForm.frequencyText} onChange={(e) => setItemForm({ ...itemForm, frequencyText: e.target.value })} placeholder="التكرار" />
              <input className="input" type="number" min="0" value={itemForm.daysSupply} onChange={(e) => setItemForm({ ...itemForm, daysSupply: Number(e.target.value) || '' })} placeholder="عدد الأيام" />
              <input className="input md:col-span-2" value={itemForm.instructions} onChange={(e) => setItemForm({ ...itemForm, instructions: e.target.value })} placeholder="تعليمات للمريض" />
              <button className="btn-primary">إضافة للشنطة</button>
            </form>
          </Panel>
        </div>
      )}

      {tab === 'list' && (
        <div className="grid gap-6 xl:grid-cols-[1fr_1fr]">
          <Panel>
            <div className="mb-4 flex flex-wrap items-center justify-between gap-2">
              <h3 className="text-lg font-black">شنط شهر {period.month}/{period.year}</h3>
              <input className="input w-72" value={listSearch} onChange={(e) => setListSearch(e.target.value)} placeholder="بحث بالاسم أو رقم الملف أو رقم الشنطة" />
            </div>
            <div className="overflow-x-auto rounded-2xl border border-slate-200/80 bg-white">
              <table className="medical-table min-w-[640px]">
                <thead><tr><th>رقم الشنطة</th><th>المريض</th><th>الملف</th><th>الحالة</th><th>الأصناف</th><th>التكلفة</th><th></th></tr></thead>
                <tbody>
                  {listRows.map((b) => {
                    const id = Number(b.medicationBagID)
                    return (
                      <tr key={id}>
                        <td>{String(b.bagNo ?? '')}</td><td>{String(b.patientName ?? '')}</td><td>{String(b.medicalRecordNo ?? '')}</td>
                        <td>{String(b.statusNameAr ?? '')}</td><td>{String(b.itemCount ?? 0)}</td><td>{Number(b.bagTotalCost ?? 0).toFixed(2)}</td>
                        <td className="flex gap-2"><button className="btn-secondary" onClick={() => showDetails(id)}>عرض</button><button className="btn-secondary" onClick={() => printBag(id)}>طباعة</button></td>
                      </tr>
                    )
                  })}
                  {!listRows.length && <tr><td colSpan={7} className="p-5 text-center text-slate-500">لا توجد شنط</td></tr>}
                </tbody>
              </table>
            </div>
          </Panel>
          <Panel>
            {details ? (
              <>
                <div className="mb-3 flex flex-wrap items-center justify-between gap-2">
                  <h3 className="text-lg font-black">شنطة {String(details.header.bagNo ?? '')} — {String(details.header.patientName ?? '')}</h3>
                  <button className="btn-secondary" onClick={() => printBag(Number(details.header.medicationBagID))}>طباعة</button>
                </div>
                <p className="mb-3 text-sm text-slate-600">الحالة: <b>{String(details.header.statusNameAr ?? '')}</b> — الطبيب: <b>{String(details.header.doctorName ?? '-')}</b> — المستلم: <b>{String(details.header.receivedByName ?? '-')}</b></p>
                <div className="overflow-x-auto rounded-2xl border border-slate-200/80 bg-white">
                  <table className="medical-table min-w-[560px]">
                    <thead><tr><th>الدواء</th><th>الجرعة</th><th>التكرار</th><th>الكمية</th><th>التشغيلة</th><th>الصلاحية</th></tr></thead>
                    <tbody>
                      {details.items.map((item) => (
                        <tr key={String(item.medicationBagItemID)}>
                          <td>{String(item.itemNameAr ?? '')}</td><td>{String(item.doseText ?? '-')}</td><td>{String(item.frequencyText ?? '-')}</td>
                          <td>{String(item.quantity ?? 0)} {String(item.unitNameAr ?? '')}</td><td>{String(item.batchNoSnapshot ?? '-')}</td>
                          <td>{item.expiryDateSnapshot ? String(item.expiryDateSnapshot).slice(0, 10) : '-'}</td>
                        </tr>
                      ))}
                      {!details.items.length && <tr><td colSpan={6} className="p-5 text-center text-slate-500">لا توجد أصناف في هذه الشنطة</td></tr>}
                    </tbody>
                  </table>
                </div>
              </>
            ) : <p className="p-6 text-center text-sm font-bold text-slate-500">اختر شنطة من القائمة لعرض أصنافها.</p>}
          </Panel>
        </div>
      )}

      {tab === 'prescriptions' && canRx && (
        <div className="grid gap-6">
          <Panel>
            <h3 className="mb-4 text-lg font-black">وصفة شهرية جديدة</h3>
            <form className="grid gap-3" onSubmit={(e) => { e.preventDefault(); saveRx() }}>
              <div className="grid gap-3 md:grid-cols-4">
                <div className="md:col-span-2"><PatientPicker value={rxForm.patientId} onChange={(id) => setRxForm({ ...rxForm, patientId: id })} /></div>
                <select className="input" value={rxForm.doctorId} onChange={(e) => setRxForm({ ...rxForm, doctorId: e.target.value })}><option value="">الطبيب الواصف *</option>{doctors.map((d) => <option key={d.id} value={d.id}>{d.name}</option>)}</select>
                <div className="grid grid-cols-2 gap-2">
                  <select className="input" value={rxForm.month} onChange={(e) => setRxForm({ ...rxForm, month: Number(e.target.value) })}>{monthOptions.map((m) => <option key={m} value={m}>شهر {m}</option>)}</select>
                  <input className="input" type="number" value={rxForm.year} onChange={(e) => setRxForm({ ...rxForm, year: Number(e.target.value) })} />
                </div>
              </div>
              {rxForm.lines.map((line, index) => (
                <div key={index} className="grid gap-2 md:grid-cols-[2fr_1fr_1fr_1fr_auto]">
                  <select className="input" value={line.inventoryItemId} onChange={(e) => setRxForm({ ...rxForm, lines: rxForm.lines.map((l, i) => i === index ? { ...l, inventoryItemId: Number(e.target.value) || '' } : l) })}><option value="">الدواء *</option>{stock.map((s) => <option key={String(s.inventoryItemID)} value={Number(s.inventoryItemID)}>{String(s.itemNameAr ?? '')}</option>)}</select>
                  <input className="input" type="number" min="0" step="any" value={line.quantity} onChange={(e) => setRxForm({ ...rxForm, lines: rxForm.lines.map((l, i) => i === index ? { ...l, quantity: Number(e.target.value) || '' } : l) })} placeholder="الكمية *" />
                  <input className="input" value={line.doseText} onChange={(e) => setRxForm({ ...rxForm, lines: rxForm.lines.map((l, i) => i === index ? { ...l, doseText: e.target.value } : l) })} placeholder="الجرعة" />
                  <input className="input" value={line.frequencyText} onChange={(e) => setRxForm({ ...rxForm, lines: rxForm.lines.map((l, i) => i === index ? { ...l, frequencyText: e.target.value } : l) })} placeholder="التكرار" />
                  <button type="button" className="btn-secondary" onClick={() => setRxForm({ ...rxForm, lines: rxForm.lines.length > 1 ? rxForm.lines.filter((_, i) => i !== index) : [{ ...emptyRxLine }] })}>حذف</button>
                </div>
              ))}
              <div className="flex flex-wrap gap-2">
                <button type="button" className="btn-secondary" onClick={() => setRxForm({ ...rxForm, lines: [...rxForm.lines, { ...emptyRxLine }] })}>سطر جديد</button>
                <input className="input flex-1" value={rxForm.notes} onChange={(e) => setRxForm({ ...rxForm, notes: e.target.value })} placeholder="ملاحظات" />
                <button className="btn-primary">حفظ الوصفة</button>
              </div>
            </form>
          </Panel>
          <Panel>
            <h3 className="mb-4 text-lg font-black">الوصفات الشهرية</h3>
            <div className="overflow-x-auto rounded-2xl border border-slate-200/80 bg-white">
              <table className="medical-table min-w-[720px]">
                <thead><tr><th>رقم الوصفة</th><th>المريض</th><th>الشهر</th><th>الطبيب</th><th>الحالة</th><th>الشنطة</th><th></th></tr></thead>
                <tbody>
                  {prescriptions.map((rx) => {
                    const id = Number(rx.monthlyMedicationPrescriptionID)
                    return (
                      <tr key={id}>
                        <td>{String(rx.prescriptionNo ?? '')}</td><td>{String(rx.patientName ?? '')}</td><td>{String(rx.prescriptionMonth ?? '')}/{String(rx.prescriptionYear ?? '')}</td>
                        <td>{String(rx.doctorName ?? '-')}</td><td>{rx.convertedToBagID ? 'معتمدة ومحولة' : String(rx.prescriptionStatus ?? '') === 'DRAFT' ? 'مسودة' : String(rx.prescriptionStatus ?? '')}</td>
                        <td>{rx.convertedToBagID ? `#${String(rx.convertedToBagID)}` : '-'}</td>
                        <td>{!rx.convertedToBagID && <button className="btn-primary" onClick={() => approveRx(id, String(rx.prescriptionNo ?? ''))}>اعتماد وتحويل لشنطة</button>}</td>
                      </tr>
                    )
                  })}
                  {!prescriptions.length && <tr><td colSpan={7} className="p-5 text-center text-slate-500">لا توجد وصفات</td></tr>}
                </tbody>
              </table>
            </div>
          </Panel>
        </div>
      )}
    </div>
  )
}
