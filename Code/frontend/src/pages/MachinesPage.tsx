import { useEffect, useState } from 'react'
import type { FormEvent } from 'react'
import { Panel, SectionRows, TabBar } from '../components/shared'
import { MachineStatisticsPanel, MaintenanceHistoryPanel, MaintenancePlansPanel, MaintenanceSchedulePanel } from '../components/MachineMaintenance'
import type { MachineOption } from '../components/MachineMaintenance'
import { api } from '../lib/api'
import { openAddition } from '../lib/navigation'
import type { ApiRow, AuthState, LookupItem, MachineForm } from '../types'

const emptyMachineForm: MachineForm = {
  machineCode: '',
  machineNo: '',
  machineName: '',
  internalCode: '',
  manufacturer: '',
  modelName: '',
  serialNo: '',
  supplyDate: '',
  lastMaintenanceAt: '',
  nextMaintenanceAt: '',
  locationText: '',
  roomName: '',
  shiftTypeId: '',
  deviceStatusId: 1,
  isActive: true,
  disabledReason: '',
  maintenanceNotes: '',
}

type MachineTab = 'machines' | 'schedule' | 'history' | 'plans' | 'statistics'
const machineTabs = [
  ['machines', 'الأجهزة'],
  ['schedule', 'جدول الصيانة الدورية'],
  ['history', 'سجل الصيانة'],
  ['plans', 'برنامج الصيانة'],
  ['statistics', 'إحصائيات الأجهزة'],
] as const

// view 'list': the machines screen. view 'form': the add/edit form, shown only in the additions screen.
export function MachinesPage({ auth, view = 'list', editId = null }: { auth: AuthState; view?: 'list' | 'form'; editId?: number | null }) {
  const [lookups, setLookups] = useState<{ statuses: LookupItem[]; shifts: LookupItem[] } | null>(null)
  const [machines, setMachines] = useState<ApiRow[]>([])
  const [reports, setReports] = useState<Record<string, ApiRow[]> | null>(null)
  const [form, setForm] = useState<MachineForm>(emptyMachineForm)
  const [editingId, setEditingId] = useState<number | null>(null)
  const [message, setMessage] = useState('')
  const [error, setError] = useState('')
  const [tab, setTab] = useState<MachineTab>('machines')
  const [plans, setPlans] = useState<ApiRow[]>([])
  const machineOptions: MachineOption[] = machines.map((m) => ({ id: Number(m.machineID ?? m.machineId), code: String(m.machineCode ?? ''), name: String(m.machineName ?? '') }))
  const loadPlans = async () => setPlans(await api<ApiRow[]>('/api/machines/maintenance/plans', {}, auth.token))

  const load = async () => {
    setLookups(await api<{ statuses: LookupItem[]; shifts: LookupItem[] }>('/api/machines/lookups', {}, auth.token))
    setMachines(await api<ApiRow[]>('/api/machines', {}, auth.token))
    setReports(await api<Record<string, ApiRow[]>>('/api/machines/reports', {}, auth.token))
  }

  useEffect(() => { load().catch((err) => setError(err.message)) }, [auth.token])
  useEffect(() => {
    if (view !== 'list') return
    // Older databases (before schema 040) have no maintenance program; the machines list still works.
    const timer = setTimeout(() => loadPlans().catch(() => setPlans([])), 0)
    return () => clearTimeout(timer)
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [auth.token, view])

  const submit = async (event: FormEvent) => {
    event.preventDefault()
    setMessage('')
    setError('')
    try {
      const body = JSON.stringify({ ...form, shiftTypeId: form.shiftTypeId || null, supplyDate: form.supplyDate || null, lastMaintenanceAt: form.lastMaintenanceAt || null, nextMaintenanceAt: form.nextMaintenanceAt || null })
      await api(editingId ? `/api/machines/${editingId}` : '/api/machines', { method: editingId ? 'PUT' : 'POST', body }, auth.token)
      setMessage(editingId ? 'تم تحديث بيانات الجهاز' : 'تم حفظ جهاز الغسيل')
      setEditingId(null)
      setForm(emptyMachineForm)
      await load()
    } catch (err) {
      setError(err instanceof Error ? err.message : 'تعذر حفظ بيانات الجهاز')
    }
  }

  const edit = (row: ApiRow) => {
    setEditingId(Number(row.machineID ?? row.machineId))
    setForm({
      machineCode: String(row.machineCode ?? ''),
      machineNo: String(row.machineNo ?? ''),
      machineName: String(row.machineName ?? ''),
      internalCode: String(row.internalCode ?? ''),
      manufacturer: String(row.manufacturer ?? ''),
      modelName: String(row.modelName ?? ''),
      serialNo: String(row.serialNo ?? ''),
      supplyDate: String(row.supplyDate ?? '').slice(0, 10),
      lastMaintenanceAt: String(row.lastMaintenanceAt ?? '').slice(0, 10),
      nextMaintenanceAt: String(row.nextMaintenanceAt ?? '').slice(0, 10),
      locationText: String(row.locationText ?? ''),
      roomName: String(row.roomName ?? ''),
      shiftTypeId: '',
      deviceStatusId: lookups?.statuses.find((s) => s.name === row.statusNameAr)?.id ?? 1,
      isActive: Boolean(row.isActive),
      disabledReason: String(row.disabledReason ?? ''),
      maintenanceNotes: String(row.maintenanceNotes ?? ''),
    })
  }

  // In the additions screen, open the machine that the machines screen asked to edit.
  useEffect(() => {
    if (view !== 'form' || !editId || editingId === editId || !lookups) return
    const row = machines.find((m) => Number(m.machineID ?? m.machineId) === editId)
    if (!row) return
    const timer = setTimeout(() => edit(row), 0)
    return () => clearTimeout(timer)
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [view, editId, machines, lookups])

  const changeStatus = async (id: number, deviceStatusId: number, disabledReason = '') => {
    await api(`/api/machines/${id}/status`, { method: 'PUT', body: JSON.stringify({ deviceStatusId, disabledReason, maintenanceNotes: disabledReason }) }, auth.token)
    await load()
  }

  return (
    <div className="grid grid-cols-[minmax(0,1fr)] gap-6">
      <Panel>
        <div className="flex flex-col gap-3 lg:flex-row lg:items-center lg:justify-between">
          <div><h2 className="text-xl font-black">إدارة أجهزة الغسيل الكلوي</h2><p className="mt-1 text-sm text-slate-500">تسجيل الأجهزة، الحالة التشغيلية، الصيانة، وسجل الاستخدام المرتبط بجلسات المرضى.</p></div>
          {message && <div className="rounded-2xl bg-emerald-50 px-4 py-2 text-sm font-bold text-emerald-700">{message}</div>}
        </div>
        {error && <div className="mt-4 rounded-2xl bg-red-50 p-3 text-sm font-bold text-red-700">{error}</div>}
        {view === 'list' && <TabBar tabs={machineTabs} active={tab} onChange={setTab} />}
      </Panel>
      {view === 'list' && tab === 'schedule' && <MaintenanceSchedulePanel auth={auth} machines={machineOptions} plans={plans} onChanged={() => { load().catch((err) => setError(err.message)); loadPlans().catch(() => undefined) }} />}
      {view === 'list' && tab === 'history' && <MaintenanceHistoryPanel auth={auth} machines={machineOptions} />}
      {view === 'list' && tab === 'plans' && <MaintenancePlansPanel auth={auth} machines={machineOptions} plans={plans} onChanged={loadPlans} />}
      {view === 'list' && tab === 'statistics' && <MachineStatisticsPanel auth={auth} machines={machineOptions} />}
      <div className={view === 'form' ? 'mx-auto grid w-full max-w-3xl gap-6' : 'grid gap-6'}>
        {view === 'form' && <Panel>
          <h3 className="mb-4 text-lg font-black">{editingId ? 'تعديل جهاز' : 'إضافة جهاز'}</h3>
          <form onSubmit={submit} className="grid gap-3">
            <div className="grid gap-3 md:grid-cols-2"><input className="input" value={form.machineCode} onChange={(e) => setForm({ ...form, machineCode: e.target.value })} placeholder="كود الجهاز" /><input className="input" value={form.machineNo} onChange={(e) => setForm({ ...form, machineNo: e.target.value })} placeholder="رقم الجهاز" /></div>
            <input className="input" value={form.machineName} onChange={(e) => setForm({ ...form, machineName: e.target.value })} placeholder="اسم الجهاز" />
            <div className="grid gap-3 md:grid-cols-2"><input className="input" value={form.manufacturer} onChange={(e) => setForm({ ...form, manufacturer: e.target.value })} placeholder="الشركة المصنعة" /><input className="input" value={form.modelName} onChange={(e) => setForm({ ...form, modelName: e.target.value })} placeholder="الموديل" /></div>
            <div className="grid gap-3 md:grid-cols-2"><input className="input" value={form.serialNo} onChange={(e) => setForm({ ...form, serialNo: e.target.value })} placeholder="الرقم التسلسلي" /><input className="input" value={form.internalCode} onChange={(e) => setForm({ ...form, internalCode: e.target.value })} placeholder="الكود الداخلي" /></div>
            <div className="grid gap-3 md:grid-cols-2"><input className="input" value={form.locationText} onChange={(e) => setForm({ ...form, locationText: e.target.value })} placeholder="الموقع" /><input className="input" value={form.roomName} onChange={(e) => setForm({ ...form, roomName: e.target.value })} placeholder="الغرفة" /></div>
            <div className="grid gap-3 md:grid-cols-2"><label className="field">آخر صيانة<input className="input" type="date" value={form.lastMaintenanceAt} onChange={(e) => setForm({ ...form, lastMaintenanceAt: e.target.value })} /></label><label className="field">الصيانة القادمة<input className="input" type="date" value={form.nextMaintenanceAt} onChange={(e) => setForm({ ...form, nextMaintenanceAt: e.target.value })} /></label></div>
            <select className="input" value={form.deviceStatusId} onChange={(e) => setForm({ ...form, deviceStatusId: Number(e.target.value) })}>{lookups?.statuses.map((s) => <option key={s.id} value={s.id}>{s.name}</option>)}</select>
            <textarea className="input min-h-20" value={form.maintenanceNotes} onChange={(e) => setForm({ ...form, maintenanceNotes: e.target.value })} placeholder="ملاحظات الصيانة أو سبب التعطيل" />
            <button className="btn-primary">{editingId ? 'تحديث الجهاز' : 'حفظ الجهاز'}</button>
          </form>
        </Panel>}
        {view === 'list' && tab === 'machines' && <Panel>
          <div className="mb-3 flex justify-end">{(auth.permissions.includes('MACHINE.MANAGE') || auth.permissions.includes('DEVICE.MANAGE')) && <button type="button" className="btn-primary" onClick={() => openAddition('machine')}>إضافة جهاز</button>}</div>
          <SectionRows title="الأجهزة المسجلة" rows={machines} />
          <div className="grid gap-3 md:grid-cols-3">
            {machines.map((m) => {
              const id = Number(m.machineID ?? m.machineId)
              return <div key={id} className="rounded-2xl border border-slate-200 p-4"><b>{String(m.machineCode ?? '')}</b><p className="text-sm text-slate-500">{String(m.machineName ?? '')}</p><p className="mt-1 text-sm font-bold">{String(m.statusNameAr ?? '')}</p><div className="mt-3 flex flex-wrap gap-2"><button className="btn-secondary" onClick={() => openAddition('machine', id)}>تعديل</button><button className="rounded-xl bg-emerald-50 px-3 py-2 text-xs font-black text-emerald-700" onClick={() => changeStatus(id, 1)}>شاغر</button><button className="rounded-xl bg-amber-50 px-3 py-2 text-xs font-black text-amber-700" onClick={() => changeStatus(id, 3, 'تحت الصيانة')}>صيانة</button><button className="rounded-xl bg-red-50 px-3 py-2 text-xs font-black text-red-700" onClick={() => changeStatus(id, 4, 'خارج الخدمة')}>إيقاف</button></div></div>
            })}
          </div>
        </Panel>}
      </div>
      {view === 'list' && tab === 'machines' && <Panel><SectionRows title="الأجهزة الشاغرة" rows={reports?.active ?? []} /><SectionRows title="الأجهزة المشغولة" rows={reports?.busy ?? []} /><SectionRows title="الأجهزة المتوقفة" rows={reports?.stopped ?? []} /><SectionRows title="ساعات التشغيل وعدد الجلسات" rows={reports?.usage ?? []} /><SectionRows title="الصيانة القادمة" rows={reports?.maintenanceDue ?? []} /></Panel>}
    </div>
  )
}
