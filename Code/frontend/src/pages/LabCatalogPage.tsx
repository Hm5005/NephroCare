import { useEffect, useState } from 'react'
import { Notice, Panel } from '../components/shared'
import { api } from '../lib/api'
import { askReason } from '../lib/dialogs'
import { downloadExcel, printTable, type ExportColumn } from '../lib/exportTable'
import type { ApiRow, AuthState } from '../types'

type Option = { id: number; name: string }

// The lab test catalog: the basic tests the center offers, their units, normal ranges and critical limits
// (not the tests ordered for patients). Lab managers fill in missing ranges, add tests and deactivate old ones.

type Form = {
  id: number | null; testCode: string; testNameAr: string; testNameEn: string; labTestCategoryId: number | ''; unitId: number | ''
  isNumeric: boolean; normalLow: string; normalHigh: string; criticalLow: string; criticalHigh: string
  resultOptionsText: string; unitCost: string; sortOrder: string; isActive: boolean; allowAttachments: boolean
}
const emptyForm: Form = {
  id: null, testCode: '', testNameAr: '', testNameEn: '', labTestCategoryId: '', unitId: '', isNumeric: true,
  normalLow: '', normalHigh: '', criticalLow: '', criticalHigh: '', resultOptionsText: '', unitCost: '', sortOrder: '', isActive: true, allowAttachments: false,
}
const s = (v: unknown) => (v == null ? '' : String(v))
const dec = (v: string) => (v.trim() === '' ? null : Number(v))
const range = (lo: unknown, hi: unknown) => (lo == null && hi == null ? '-' : `${lo ?? '…'} – ${hi ?? '…'}`)

export function LabCatalogPage({ auth }: { auth: AuthState }) {
  const canManage = auth.permissions.includes('LAB.MANAGE')
  const [rows, setRows] = useState<ApiRow[]>([])
  const [categories, setCategories] = useState<Option[]>([])
  const [units, setUnits] = useState<Option[]>([])
  const [filter, setFilter] = useState({ search: '', categoryId: '' as number | '', onlyMissing: false, showInactive: false })
  const [form, setForm] = useState<Form | null>(null)
  const [components, setComponents] = useState<{ test: ApiRow; rows: ApiRow[] } | null>(null)
  const [message, setMessage] = useState('')
  const [error, setError] = useState('')

  const load = async () => {
    const [tests, lookups] = await Promise.all([
      api<ApiRow[]>('/api/lab/catalog', {}, auth.token),
      api<{ categories: ApiRow[]; units: ApiRow[] }>('/api/lab/catalog/lookups', {}, auth.token),
    ])
    setRows(tests)
    setCategories(lookups.categories.map((c) => ({ id: Number(c.id), name: s(c.name) })))
    setUnits(lookups.units.map((u) => ({ id: Number(u.id), name: s(u.name) })))
  }

  useEffect(() => {
    const timer = setTimeout(() => load().catch((err) => setError(err.message)), 0)
    return () => clearTimeout(timer)
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [])

  const missing = (r: ApiRow) => r.missingRange === true || Number(r.componentsMissingRange ?? 0) > 0
  const visible = rows.filter((r) =>
    (filter.showInactive || r.isActive) &&
    (!filter.categoryId || Number(r.labTestCategoryID) === filter.categoryId) &&
    (!filter.onlyMissing || missing(r)) &&
    (!filter.search.trim() || `${s(r.testNameAr)} ${s(r.testNameEn)} ${s(r.testCode)}`.toLowerCase().includes(filter.search.trim().toLowerCase())))
  const missingCount = rows.filter((r) => r.isActive && missing(r)).length

  const columns: ExportColumn[] = [
    { key: 'testCode', label: 'الرمز' },
    { key: 'testNameAr', label: 'التحليل' },
    { key: 'categoryNameAr', label: 'الفئة' },
    { key: 'unitNameAr', label: 'الوحدة', format: (r) => s(r.unitCode || r.unitNameAr) || '-' },
    { key: 'normal', label: 'المعدل الطبيعي', format: (r) => r.isComposite ? `مركب (${s(r.componentsCount)} مكون)` : r.isNumeric ? range(r.normalLow, r.normalHigh) : s(r.resultOptionsText) || 'نصي' },
    { key: 'critical', label: 'الحد الحرج', format: (r) => r.isNumeric && !r.isComposite ? range(r.criticalLow, r.criticalHigh) : '-' },
    { key: 'timesOrdered', label: 'مرات الطلب' },
    { key: 'isActive', label: 'الحالة', format: (r) => (r.isActive ? 'فعال' : 'موقوف') },
  ]

  const edit = (r: ApiRow) => {
    setMessage('')
    setError('')
    setForm({
      id: Number(r.labTestID), testCode: s(r.testCode), testNameAr: s(r.testNameAr), testNameEn: s(r.testNameEn),
      labTestCategoryId: Number(r.labTestCategoryID) || '', unitId: Number(r.unitID) || '', isNumeric: Boolean(r.isNumeric),
      normalLow: s(r.normalLow), normalHigh: s(r.normalHigh), criticalLow: s(r.criticalLow), criticalHigh: s(r.criticalHigh),
      resultOptionsText: s(r.resultOptionsText), unitCost: s(r.unitCost), sortOrder: s(r.sortOrder), isActive: Boolean(r.isActive), allowAttachments: Boolean(r.allowAttachments),
    })
  }

  const save = async () => {
    if (!form) return
    const errors: string[] = []
    if (!form.id && !form.testCode.trim()) errors.push('اكتب رمز التحليل.')
    if (!form.testNameAr.trim()) errors.push('اكتب اسم التحليل بالعربية.')
    if (!form.labTestCategoryId) errors.push('اختر فئة التحليل.')
    const [nl, nh, cl, ch] = [dec(form.normalLow), dec(form.normalHigh), dec(form.criticalLow), dec(form.criticalHigh)]
    if ([nl, nh, cl, ch].some((v) => v != null && Number.isNaN(v))) errors.push('الحدود يجب أن تكون أرقاما.')
    if (form.isNumeric) {
      if (nl != null && nh != null && nl > nh) errors.push('الحد الأدنى الطبيعي أكبر من الحد الأعلى.')
      if (cl != null && nl != null && cl > nl) errors.push('الحد الحرج الأدنى يجب أن يكون أقل من الحد الطبيعي الأدنى.')
      if (ch != null && nh != null && ch < nh) errors.push('الحد الحرج الأعلى يجب أن يكون أكبر من الحد الطبيعي الأعلى.')
    }
    if (errors.length) { setError(errors.join('\n')); return }
    const body = {
      testCode: form.testCode.trim() || null, testNameAr: form.testNameAr.trim(), testNameEn: form.testNameEn.trim() || null,
      labTestCategoryId: Number(form.labTestCategoryId), unitId: form.unitId ? Number(form.unitId) : null, isNumeric: form.isNumeric,
      normalLow: nl, normalHigh: nh, criticalLow: cl, criticalHigh: ch, resultOptionsText: form.resultOptionsText.trim() || null,
      unitCost: dec(form.unitCost), sortOrder: form.sortOrder ? Number(form.sortOrder) : null, isActive: form.isActive, allowAttachments: form.allowAttachments,
    }
    try {
      await api<unknown>(form.id ? `/api/lab/catalog/${form.id}` : '/api/lab/catalog', { method: form.id ? 'PUT' : 'POST', body: JSON.stringify(body) }, auth.token)
      setMessage(form.id ? 'تم حفظ التحليل. الحدود الجديدة تطبق على النتائج المدخلة من الآن.' : 'تمت إضافة التحليل.')
      setForm(null)
      setError('')
      await load()
    } catch (err) {
      setError(err instanceof Error ? err.message : 'تعذر الحفظ')
    }
  }

  const openComponents = async (r: ApiRow) => {
    try {
      setComponents({ test: r, rows: await api<ApiRow[]>(`/api/lab/catalog/${Number(r.labTestID)}/components`, {}, auth.token) })
    } catch (err) {
      setError(err instanceof Error ? err.message : 'تعذر فتح المكونات')
    }
  }

  const saveComponent = async (c: ApiRow) => {
    const [nl, nh, cl, ch] = [c.normalLow, c.normalHigh, c.criticalLow, c.criticalHigh].map((v) => dec(s(v)))
    try {
      await api(`/api/lab/catalog/components/${Number(c.labTestComponentID)}`, {
        method: 'PUT',
        body: JSON.stringify({ componentNameAr: s(c.componentNameAr), unitId: c.unitID ? Number(c.unitID) : null, normalLow: nl, normalHigh: nh, criticalLow: cl, criticalHigh: ch, optionsText: s(c.optionsText) || null, isRequired: Boolean(c.isRequired), isActive: Boolean(c.isActive) }),
      }, auth.token)
      setMessage(`تم حفظ المكون ${s(c.componentNameAr)}.`)
      setError('')
      await load()
    } catch (err) {
      setError(err instanceof Error ? err.message : 'تعذر حفظ المكون')
    }
  }

  const addCategory = async () => {
    const name = await askReason('اسم الفئة الجديدة:', { title: 'فئة تحاليل جديدة', confirmLabel: 'إضافة', minLength: 2 })
    if (!name?.trim()) return
    try {
      await api('/api/lab/catalog/categories', { method: 'POST', body: JSON.stringify({ categoryNameAr: name.trim() }) }, auth.token)
      setMessage('تمت إضافة الفئة.')
      await load()
    } catch (err) {
      setError(err instanceof Error ? err.message : 'تعذر إضافة الفئة')
    }
  }

  const setComp = (index: number, patch: ApiRow) => components && setComponents({ ...components, rows: components.rows.map((x, i) => (i === index ? { ...x, ...patch } : x)) })

  return (
    <div className="grid grid-cols-[minmax(0,1fr)] gap-6">
      <Panel>
        <div className="flex flex-wrap items-center gap-2">
          <div>
            <h2 className="text-xl font-black">التحاليل الأساسية ومعدلاتها</h2>
            <p className="mt-1 text-sm text-slate-500">قائمة التحاليل التي يقدمها المركز، بوحداتها ومعدلاتها الطبيعية وحدودها الحرجة. ليست طلبات المرضى.</p>
          </div>
          <div className="mr-auto flex flex-wrap gap-2">
            {canManage && <button className="btn-primary" onClick={() => { setMessage(''); setError(''); setForm({ ...emptyForm }) }}>تحليل جديد</button>}
            {canManage && <button className="btn-secondary" onClick={addCategory}>فئة جديدة</button>}
            <button className="btn-secondary" onClick={() => { try { printTable('التحاليل الأساسية ومعدلاتها', columns, visible) } catch (err) { setError((err as Error).message) } }}>طباعة</button>
            <button className="btn-secondary" onClick={() => downloadExcel('التحاليل-الأساسية', columns, visible)}>Excel</button>
          </div>
        </div>
        {missingCount > 0 && (
          <button type="button" onClick={() => setFilter({ ...filter, onlyMissing: true })} className="mt-4 w-full rounded-2xl bg-amber-50 p-3 text-right text-sm font-bold text-amber-800">
            {missingCount} تحليل رقمي بدون معدل طبيعي (أو فيه مكونات بدون معدل). لن تُعلَّم نتائجها كغير طبيعية حتى تُدخل معدلاتها — اضغط لعرضها.
          </button>
        )}
        <div className="mt-4 flex flex-wrap items-center gap-2">
          <input className="input w-64" value={filter.search} onChange={(e) => setFilter({ ...filter, search: e.target.value })} placeholder="بحث بالاسم أو الرمز" />
          <select className="input w-56" value={filter.categoryId} onChange={(e) => setFilter({ ...filter, categoryId: Number(e.target.value) || '' })}>
            <option value="">كل الفئات</option>
            {categories.map((c) => <option key={c.id} value={c.id}>{c.name}</option>)}
          </select>
          <label className="flex items-center gap-2 rounded-2xl border border-slate-200 bg-white px-4 py-3 text-sm font-bold"><input type="checkbox" checked={filter.onlyMissing} onChange={(e) => setFilter({ ...filter, onlyMissing: e.target.checked })} />بدون معدل فقط</label>
          <label className="flex items-center gap-2 rounded-2xl border border-slate-200 bg-white px-4 py-3 text-sm font-bold"><input type="checkbox" checked={filter.showInactive} onChange={(e) => setFilter({ ...filter, showInactive: e.target.checked })} />إظهار الموقوفة</label>
        </div>
        <div className="mt-3"><Notice message={message} error={error} /></div>
      </Panel>

      {form && canManage && (
        <Panel>
          <h3 className="mb-4 text-lg font-black">{form.id ? `تعديل التحليل ${form.testCode}` : 'إضافة تحليل جديد'}</h3>
          <div className="grid gap-3 md:grid-cols-4">
            <label className="grid gap-1 text-sm font-bold">الرمز *<input className="input" dir="ltr" disabled={form.id != null} value={form.testCode} onChange={(e) => setForm({ ...form, testCode: e.target.value })} placeholder="مثل HB" /></label>
            <label className="grid gap-1 text-sm font-bold">الاسم بالعربية *<input className="input" value={form.testNameAr} onChange={(e) => setForm({ ...form, testNameAr: e.target.value })} /></label>
            <label className="grid gap-1 text-sm font-bold">الاسم بالإنجليزية<input className="input" dir="ltr" value={form.testNameEn} onChange={(e) => setForm({ ...form, testNameEn: e.target.value })} /></label>
            <label className="grid gap-1 text-sm font-bold">الفئة *<select className="input" value={form.labTestCategoryId} onChange={(e) => setForm({ ...form, labTestCategoryId: Number(e.target.value) || '' })}><option value="">اختر</option>{categories.map((c) => <option key={c.id} value={c.id}>{c.name}</option>)}</select></label>
            <label className="grid gap-1 text-sm font-bold">الوحدة<select className="input" value={form.unitId} onChange={(e) => setForm({ ...form, unitId: Number(e.target.value) || '' })}><option value="">بدون</option>{units.map((u) => <option key={u.id} value={u.id}>{u.name}</option>)}</select></label>
            <label className="grid gap-1 text-sm font-bold">نوع النتيجة<select className="input" value={form.isNumeric ? '1' : '0'} onChange={(e) => setForm({ ...form, isNumeric: e.target.value === '1' })}><option value="1">رقمية</option><option value="0">نصية / خيارات</option></select></label>
            <label className="grid gap-1 text-sm font-bold">التكلفة<input className="input" type="number" step="any" min="0" value={form.unitCost} onChange={(e) => setForm({ ...form, unitCost: e.target.value })} /></label>
            <label className="grid gap-1 text-sm font-bold">الترتيب<input className="input" type="number" value={form.sortOrder} onChange={(e) => setForm({ ...form, sortOrder: e.target.value })} /></label>
            {form.isNumeric ? (
              <>
                <label className="grid gap-1 text-sm font-bold">المعدل الطبيعي من<input className="input" type="number" step="any" value={form.normalLow} onChange={(e) => setForm({ ...form, normalLow: e.target.value })} /></label>
                <label className="grid gap-1 text-sm font-bold">المعدل الطبيعي إلى<input className="input" type="number" step="any" value={form.normalHigh} onChange={(e) => setForm({ ...form, normalHigh: e.target.value })} /></label>
                <label className="grid gap-1 text-sm font-bold">الحد الحرج الأدنى<input className="input" type="number" step="any" value={form.criticalLow} onChange={(e) => setForm({ ...form, criticalLow: e.target.value })} /></label>
                <label className="grid gap-1 text-sm font-bold">الحد الحرج الأعلى<input className="input" type="number" step="any" value={form.criticalHigh} onChange={(e) => setForm({ ...form, criticalHigh: e.target.value })} /></label>
              </>
            ) : (
              <label className="grid gap-1 text-sm font-bold md:col-span-4">الخيارات المسموحة (مفصولة بفاصلة)<input className="input" value={form.resultOptionsText} onChange={(e) => setForm({ ...form, resultOptionsText: e.target.value })} placeholder="سلبي, إيجابي" /></label>
            )}
            <label className="flex items-center gap-2 text-sm font-bold"><input type="checkbox" checked={form.isActive} onChange={(e) => setForm({ ...form, isActive: e.target.checked })} />فعال</label>
            <label className="flex items-center gap-2 text-sm font-bold"><input type="checkbox" checked={form.allowAttachments} onChange={(e) => setForm({ ...form, allowAttachments: e.target.checked })} />يسمح بالمرفقات</label>
          </div>
          <p className="mt-3 text-xs font-bold text-amber-700">المعدلات والحدود الحرجة قرار طبي: راجعها مع طبيب المركز ومسؤول المختبر. الحدود الحرجة ترسل تنبيها فوريا للطبيب.</p>
          <div className="mt-4 flex gap-2">
            <button className="btn-primary" onClick={save}>حفظ</button>
            <button className="btn-secondary" onClick={() => setForm(null)}>إلغاء</button>
          </div>
        </Panel>
      )}

      {components && (
        <Panel>
          <div className="mb-3 flex items-center gap-2">
            <h3 className="text-lg font-black">مكونات التحليل المركب: {s(components.test.testNameAr)}</h3>
            <button className="btn-secondary mr-auto" onClick={() => setComponents(null)}>إغلاق</button>
          </div>
          <div className="overflow-x-auto rounded-2xl border border-slate-200/80 bg-white">
            <table className="medical-table min-w-[1000px]">
              <thead><tr><th>المكون</th><th>النوع</th><th>الوحدة</th><th>طبيعي من</th><th>طبيعي إلى</th><th>حرج أدنى</th><th>حرج أعلى</th><th>فعال</th>{canManage && <th></th>}</tr></thead>
              <tbody>
                {components.rows.map((c, i) => {
                  const numeric = c.dataType === 'NUMERIC'
                  const noRange = numeric && c.normalLow == null && c.normalHigh == null
                  const numInput = (key: string) => <input className="input w-24" type="number" step="any" disabled={!canManage || !numeric} value={s(c[key])} onChange={(e) => setComp(i, { [key]: e.target.value === '' ? null : e.target.value })} />
                  return (
                    <tr key={String(c.labTestComponentID)} className={noRange ? 'bg-amber-50' : ''}>
                      <td><input className="input" disabled={!canManage} value={s(c.componentNameAr)} onChange={(e) => setComp(i, { componentNameAr: e.target.value })} /></td>
                      <td>{numeric ? 'رقمي' : s(c.dataType)}</td>
                      <td><select className="input w-40" disabled={!canManage} value={s(c.unitID)} onChange={(e) => setComp(i, { unitID: Number(e.target.value) || null })}><option value="">-</option>{units.map((u) => <option key={u.id} value={u.id}>{u.name}</option>)}</select></td>
                      <td>{numInput('normalLow')}</td><td>{numInput('normalHigh')}</td><td>{numInput('criticalLow')}</td><td>{numInput('criticalHigh')}</td>
                      <td><input type="checkbox" disabled={!canManage} checked={Boolean(c.isActive)} onChange={(e) => setComp(i, { isActive: e.target.checked })} /></td>
                      {canManage && <td><button className="btn-secondary" onClick={() => saveComponent(c)}>حفظ</button></td>}
                    </tr>
                  )
                })}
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
              {visible.map((r) => (
                <tr key={String(r.labTestID)} className={missing(r) ? 'bg-amber-50' : !r.isActive ? 'text-slate-400' : ''}>
                  {columns.map((c) => <td key={c.key}>{c.format ? c.format(r) : s(r[c.key])}</td>)}
                  <td className="whitespace-nowrap">
                    {canManage && <button className="btn-secondary" onClick={() => edit(r)}>{missing(r) && !r.isComposite ? 'إدخال المعدل' : 'تعديل'}</button>}
                    {Boolean(r.isComposite) && <button className="btn-secondary mr-2" onClick={() => openComponents(r)}>المكونات</button>}
                  </td>
                </tr>
              ))}
              {!visible.length && <tr><td colSpan={columns.length + 1} className="p-5 text-center text-slate-500">لا توجد تحاليل</td></tr>}
            </tbody>
          </table>
        </div>
        <p className="mt-2 text-xs font-bold text-slate-500">الأسطر المظللة تحاليل رقمية بدون معدل طبيعي. تعديل المعدل لا يغير النتائج المعتمدة سابقا.</p>
      </Panel>
    </div>
  )
}
