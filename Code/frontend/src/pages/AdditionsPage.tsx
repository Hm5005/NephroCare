import { useEffect, useState } from 'react'
import { Panel } from '../components/shared'
import { api } from '../lib/api'
import { ADDITION_TABS, openAddition, type AdditionTab } from '../lib/navigation'
import type { ApiRow, AuthState } from '../types'
import { MachinesPage } from './MachinesPage'
import { StaffUsersPage } from './StaffUsersPage'
import { StoresManagementPage } from './StoresPage'

// One place for every add and edit form. View screens (staff, users, machines, items, suppliers) only list
// and search; their "new" and "edit" buttons open the matching tab here with the record loaded.

const TAB_INFO: Record<AdditionTab, { label: string; permissions: string[]; hint: string }> = {
  staff: { label: 'موظف', permissions: ['STAFF.MANAGE'], hint: 'بيانات الموظف، التصنيف، الوظيفة، والتعاقد.' },
  user: { label: 'مستخدم', permissions: ['SECURITY.MANAGE'], hint: 'حساب الدخول المرتبط بموظف، الأدوار، والصلاحيات.' },
  machine: { label: 'جهاز غسيل', permissions: ['MACHINE.MANAGE', 'DEVICE.MANAGE'], hint: 'بيانات الجهاز، الموقع، الصيانة، والحالة.' },
  item: { label: 'صنف', permissions: ['INVENTORY.MANAGE'], hint: 'تعريف واحد للصنف يستخدمه المخزن والصيدلية، وكل قسم يعرض رصيده.' },
  supplier: { label: 'مورد', permissions: ['INVENTORY.MANAGE'], hint: 'بيانات المورد المستخدم في التوريد ومرتجع المورد.' },
  location: { label: 'موقع مخزني', permissions: ['INVENTORY.MANAGE'], hint: 'المخزن الرئيسي، الصيدلية، ومخازن الأقسام.' },
}

export function AdditionsPage({ auth, tab, editId, onTab }: { auth: AuthState; tab: string | null; editId: number | null; onTab: (tab: AdditionTab) => void }) {
  const allowed = ADDITION_TABS.filter((t) => TAB_INFO[t].permissions.some((p) => auth.permissions.includes(p)))
  const active = (allowed as string[]).includes(tab ?? '') ? (tab as AdditionTab) : allowed[0]

  return (
    <div className="grid gap-6">
      <Panel>
        <div>
          <h2 className="text-xl font-black">الإضافات</h2>
          <p className="mt-1 text-sm text-slate-500">كل نماذج الإضافة والتعديل في مكان واحد. شاشات العرض للبحث والمتابعة، وزر التعديل فيها يفتح التبويب المناسب هنا.</p>
        </div>
        <div className="mt-4 flex flex-wrap gap-2 border-b border-slate-100 pb-3">
          {allowed.map((t) => (
            <button key={t} type="button" onClick={() => onTab(t)} className={`rounded-2xl px-4 py-2 text-sm font-black ${active === t ? 'bg-sky-600 text-white' : 'bg-slate-100 text-slate-700 hover:bg-slate-200'}`}>{TAB_INFO[t].label}</button>
          ))}
        </div>
        {active && (
          <div className="mt-3 flex flex-wrap items-center justify-between gap-2">
            <p className="text-sm font-bold text-slate-600">{editId ? `تعديل ${TAB_INFO[active].label} رقم ${editId}` : `إضافة ${TAB_INFO[active].label} جديد`} — {TAB_INFO[active].hint}</p>
            {editId ? <button type="button" className="btn-secondary" onClick={() => openAddition(active)}>إضافة جديد بدلا من التعديل</button> : null}
          </div>
        )}
        {!allowed.length && <p className="mt-4 rounded-2xl bg-amber-50 p-3 text-sm font-bold text-amber-800">لا تملك صلاحية إضافة أو تعديل أي سجل.</p>}
      </Panel>

      {active === 'staff' && <StaffUsersPage auth={auth} mode="staff" view="form" editId={editId} />}
      {active === 'user' && <StaffUsersPage auth={auth} mode="users" view="form" editId={editId} />}
      {active === 'machine' && <MachinesPage auth={auth} view="form" editId={editId} />}
      {active === 'item' && <StoresManagementPage auth={auth} formOnly="item" editId={editId} />}
      {active === 'supplier' && <StoresManagementPage auth={auth} formOnly="supplier" editId={editId} />}
      {active === 'location' && <LocationForm auth={auth} editId={editId} />}
    </div>
  )
}

type LocationFormState = { locationCode: string; locationNameAr: string; kind: 'main' | 'pharmacy' | 'department'; isActive: boolean }
const emptyLocation: LocationFormState = { locationCode: '', locationNameAr: '', kind: 'department', isActive: true }
const kindLabel = (row: ApiRow) => row.isMainStore ? 'مخزن رئيسي' : row.isPharmacy ? 'صيدلية' : 'مخزن قسم'

function LocationForm({ auth, editId }: { auth: AuthState; editId: number | null }) {
  const [rows, setRows] = useState<ApiRow[]>([])
  const [form, setForm] = useState<LocationFormState>(emptyLocation)
  const [message, setMessage] = useState('')
  const [error, setError] = useState('')

  const load = async () => {
    const data = await api<ApiRow[]>('/api/inventory/locations', {}, auth.token)
    setRows(data)
    const row = editId ? data.find((r) => Number(r.inventoryLocationID) === editId) : null
    if (row) setForm({ locationCode: String(row.locationCode ?? ''), locationNameAr: String(row.locationNameAr ?? ''), kind: row.isMainStore ? 'main' : row.isPharmacy ? 'pharmacy' : 'department', isActive: Boolean(row.isActive) })
  }

  useEffect(() => {
    const timer = setTimeout(() => load().catch((err) => setError(err.message)), 0)
    return () => clearTimeout(timer)
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [editId])

  const save = async () => {
    const errors: string[] = []
    if (!form.locationCode.trim()) errors.push('كود الموقع مطلوب.')
    if (!form.locationNameAr.trim()) errors.push('اسم الموقع مطلوب.')
    setMessage('')
    if (errors.length) { setError(errors.join('\n')); return }
    setError('')
    try {
      const body = JSON.stringify({ locationCode: form.locationCode, locationNameAr: form.locationNameAr, isMainStore: form.kind === 'main', isPharmacy: form.kind === 'pharmacy', isActive: form.isActive })
      await api(editId ? `/api/inventory/locations/${editId}` : '/api/inventory/locations', { method: editId ? 'PUT' : 'POST', body }, auth.token)
      setMessage(editId ? 'تم تعديل الموقع' : 'تمت إضافة الموقع')
      if (!editId) setForm(emptyLocation)
      await load()
    } catch (err) {
      setError(err instanceof Error ? err.message : 'تعذر حفظ الموقع')
    }
  }

  return (
    <div className="mx-auto grid w-full max-w-3xl gap-6">
      <Panel>
        <form className="grid gap-3" onSubmit={(e) => { e.preventDefault(); save() }}>
          <div className="grid gap-3 md:grid-cols-2">
            <label className="grid gap-1 text-sm font-bold">كود الموقع <span className="text-red-600">*</span><input className="input" value={form.locationCode} onChange={(e) => setForm({ ...form, locationCode: e.target.value })} placeholder="مثال: ICU_STORE" /></label>
            <label className="grid gap-1 text-sm font-bold">اسم الموقع <span className="text-red-600">*</span><input className="input" value={form.locationNameAr} onChange={(e) => setForm({ ...form, locationNameAr: e.target.value })} /></label>
          </div>
          <select className="input" value={form.kind} onChange={(e) => setForm({ ...form, kind: e.target.value as LocationFormState['kind'] })}>
            <option value="department">مخزن قسم (يصرف للجلسات والأقسام)</option>
            <option value="main">المخزن الرئيسي (يستلم من الموردين)</option>
            <option value="pharmacy">الصيدلية (تحمل من المخزن وتجهز الشنط)</option>
          </select>
          <label className="flex items-center gap-2 text-sm font-bold"><input type="checkbox" checked={form.isActive} onChange={(e) => setForm({ ...form, isActive: e.target.checked })} />موقع فعال</label>
          <button className="btn-primary">{editId ? 'حفظ تعديل الموقع' : 'إضافة الموقع'}</button>
        </form>
        {message && <div className="mt-4 rounded-2xl bg-emerald-50 p-3 text-sm font-bold text-emerald-700">{message}</div>}
        {error && <div className="mt-4 whitespace-pre-line rounded-2xl bg-red-50 p-3 text-sm font-bold text-red-700">{error}</div>}
      </Panel>
      <Panel>
        <h3 className="mb-3 text-lg font-black">المواقع المعرفة</h3>
        <div className="overflow-x-auto rounded-2xl border border-slate-200/80 bg-white">
          <table className="medical-table min-w-[560px]">
            <thead><tr><th>الكود</th><th>الاسم</th><th>النوع</th><th>الرصيد الكلي</th><th>الحالة</th><th></th></tr></thead>
            <tbody>
              {rows.map((r) => (
                <tr key={String(r.inventoryLocationID)}>
                  <td>{String(r.locationCode ?? '')}</td><td>{String(r.locationNameAr ?? '')}</td><td>{kindLabel(r)}</td>
                  <td>{Number(r.totalQty ?? 0)}</td><td>{r.isActive ? 'فعال' : 'موقوف'}</td>
                  <td><button type="button" className="btn-secondary" onClick={() => openAddition('location', Number(r.inventoryLocationID))}>تعديل</button></td>
                </tr>
              ))}
            </tbody>
          </table>
        </div>
      </Panel>
    </div>
  )
}
