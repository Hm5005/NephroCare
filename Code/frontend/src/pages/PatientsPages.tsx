import { CreditCard, ImagePlus, Plus, Save, Search, Upload } from 'lucide-react'
import { useEffect, useState } from 'react'
import type { FormEvent } from 'react'
import { Panel } from '../components/shared'
import { api } from '../lib/api'
import { APP_NAME, escapeHtml } from '../lib/shared'
import type { ApiRow, AuthState, PatientDetails, PatientForm, PatientListItem, PatientLookups, PatientSearchFilters, PatientTimeline } from '../types'
import { askConfirm } from '../lib/dialogs'

const emptyPatientForm: PatientForm = {
  medicalRecordNo: '',
  registrationNo: '',
  fullNameAr: '',
  fullNameEn: '',
  nationalNo: '',
  genderId: 1,
  dateOfBirth: '',
  mobileNo: '',
  phoneNo: '',
  addressText: '',
  cityName: '',
  cityId: '',
  nationalityId: '',
  bloodGroupId: '',
  maritalStatusId: '',
  contactPersonName: '',
  emergencyPhone: '',
  occupation: '',
  registrationDate: new Date().toISOString().slice(0, 10),
  primaryDiagnosis: '',
  kidneyFailureCause: '',
  chronicDiseasesText: '',
  hasDiabetes: false,
  hasHypertension: false,
  hasHeartDisease: false,
  hasLiverDisease: false,
  otherDiseasesText: '',
  drugAllergiesText: '',
  additionalMedicalNotes: '',
  currentTreatmentGroupId: '',
  patientStatusId: 1,
}

async function printPatientFullFile(auth: AuthState, patientId: number) {
  const report = await api<Record<string, ApiRow[]>>(`/api/reports/patient/${patientId}/full-file`, {}, auth.token)
  const popup = window.open('', '_blank', 'width=1100,height=800')
  if (!popup) throw new Error('تعذر فتح نافذة الملف الكامل. تأكد من السماح بالنوافذ المنبثقة.')
  popup.document.open()
  popup.document.write(buildPatientFullFileHtml(report))
  popup.document.close()
  popup.focus()
}

function buildPatientFullFileHtml(report: Record<string, ApiRow[]>) {
  const patient = report.patient?.[0] ?? {}
  const patientName = String(patient.fullNameAr ?? patient.FullNameAr ?? 'ملف المريض')
  const fileNo = String(patient.medicalRecordNo ?? patient.MedicalRecordNo ?? '-')
  const sections: Array<[string, ApiRow[]]> = [
    ['الجلسات', report.sessions ?? []],
    ['الأدوية والمستهلكات', report.inventory ?? []],
    ['شنط الأدوية الشهرية', report.bags ?? []],
    ['التحاليل', report.labs ?? []],
    ['مكافحة العدوى', report.infection ?? []],
    ['المستندات المؤرشفة', report.documents ?? []],
  ]
  const patientRows = Object.entries(patient).map(([key, value]) => `<div><span>${escapeHtml(key)}</span><b>${escapeHtml(String(value ?? '-'))}</b></div>`).join('')
  const sectionRows = sections.map(([title, rows]) => {
    if (!rows.length) return `<section><h2>${escapeHtml(title)}</h2><p class="empty">لا توجد بيانات</p></section>`
    const keys = Object.keys(rows[0])
    const head = keys.map((key) => `<th>${escapeHtml(key)}</th>`).join('')
    const body = rows.map((row) => `<tr>${keys.map((key) => `<td>${escapeHtml(String(row[key] ?? '-'))}</td>`).join('')}</tr>`).join('')
    return `<section><h2>${escapeHtml(title)}</h2><table><thead><tr>${head}</tr></thead><tbody>${body}</tbody></table></section>`
  }).join('')

  return `<!doctype html>
<html lang="ar" dir="rtl">
<head>
  <meta charset="utf-8" />
  <title>الملف الكامل للمريض - ${escapeHtml(patientName)}</title>
  <style>
    @page { size: A4; margin: 12mm; }
    * { box-sizing: border-box; }
    body { margin: 0; background: #fff; color: #0f172a; font-family: Tahoma, Arial, sans-serif; }
    .actions { position: sticky; top: 0; display: flex; justify-content: center; gap: 8px; padding: 10px; background: #fff; border-bottom: 1px solid #e2e8f0; }
    .actions button { border: 0; border-radius: 10px; padding: 10px 18px; font-weight: 800; cursor: pointer; }
    .print { background: #0284c7; color: #fff; }
    .close { background: #e2e8f0; color: #0f172a; }
    main { padding: 16px; }
    header { border-bottom: 3px solid #0284c7; padding-bottom: 12px; margin-bottom: 14px; display: flex; justify-content: space-between; gap: 16px; align-items: end; }
    h1 { margin: 0; color: #075985; font-size: 24px; }
    .meta { display: grid; grid-template-columns: repeat(4, 1fr); gap: 8px; margin: 12px 0; }
    .meta div { border: 1px solid #cbd5e1; border-radius: 10px; padding: 8px; background: #f8fafc; min-height: 54px; }
    .meta span { display: block; color: #64748b; font-size: 11px; }
    .meta b { display: block; margin-top: 3px; font-size: 13px; word-break: break-word; }
    section { margin-top: 14px; break-inside: avoid; }
    h2 { margin: 0 0 8px; padding: 8px 10px; border-radius: 10px; background: #e0f2fe; color: #075985; font-size: 16px; }
    table { width: 100%; border-collapse: collapse; table-layout: fixed; }
    th, td { border: 1px solid #cbd5e1; padding: 7px; font-size: 11px; vertical-align: top; word-break: break-word; }
    th { background: #f1f5f9; color: #334155; }
    .empty { border: 1px dashed #cbd5e1; border-radius: 10px; padding: 12px; color: #64748b; }
    .signatures { margin-top: 28px; display: grid; grid-template-columns: repeat(3, 1fr); gap: 12px; }
    .sign { min-height: 84px; border: 1px solid #94a3b8; border-radius: 10px; padding: 10px; }
    .line { margin-top: 34px; border-top: 1px solid #0f172a; text-align: center; padding-top: 6px; font-weight: 800; }
    footer { margin-top: 12px; border-top: 1px solid #cbd5e1; padding-top: 8px; color: #64748b; font-size: 11px; display: flex; justify-content: space-between; }
    @media print { .actions { display: none; } body { -webkit-print-color-adjust: exact; print-color-adjust: exact; } main { padding: 0; } }
  </style>
</head>
<body>
  <div class="actions"><button class="print" onclick="window.print()">طباعة الملف الكامل</button><button class="close" onclick="window.close()">إغلاق</button></div>
  <main>
    <header>
      <div><h1>الملف الطبي الكامل للمريض</h1><p>${escapeHtml(APP_NAME)}</p></div>
      <div><b>${escapeHtml(patientName)}</b><br/>رقم الملف: ${escapeHtml(fileNo)}</div>
    </header>
    <section><h2>البيانات الأساسية</h2><div class="meta">${patientRows}</div></section>
    ${sectionRows}
    <div class="signatures"><div class="sign">مسؤول السجلات<div class="line">الاسم والتوقيع</div></div><div class="sign">الطبيب المشرف<div class="line">الاسم والتوقيع</div></div><div class="sign">الختم الإداري<div class="line">الختم</div></div></div>
    <footer><span>تقرير رسمي صادر من ${escapeHtml(APP_NAME)}</span><span>تاريخ الطباعة: ${new Date().toLocaleString('ar-LY')}</span></footer>
  </main>
</body>
</html>`
}

export function PatientTimelinePage({ auth, patientId, onBack }: { auth: AuthState; patientId: number | null; onBack: () => void }) {
  const [timeline, setTimeline] = useState<PatientTimeline | null>(null)
  const [error, setError] = useState('')

  useEffect(() => {
    if (!patientId) return
    api<PatientTimeline>(`/api/patients/${patientId}/timeline`, {}, auth.token).then(setTimeline).catch((err) => setError(err.message))
  }, [auth.token, patientId])

  const tone = (severity: string) => severity === 'critical' ? 'border-red-200 bg-red-50 text-red-800' : severity === 'warning' ? 'border-amber-200 bg-amber-50 text-amber-800' : 'border-slate-200 bg-white text-slate-700'

  return (
    <Panel className="mx-auto max-w-5xl">
      <div className="mb-6 flex flex-col gap-3 sm:flex-row sm:items-center sm:justify-between">
        <div>
          <h2 className="text-xl font-black">{timeline?.patient.fullNameAr || 'الملف الزمني للمريض'}</h2>
          <p className="mt-1 text-sm text-slate-500">{timeline?.patient.medicalRecordNo ? `رقم الملف: ${timeline.patient.medicalRecordNo}` : 'الجلسات والتحاليل والأدوية وحالة المريض في مسار واحد.'}</p>
        </div>
        <button onClick={onBack} className="btn-secondary">رجوع</button>
      </div>
      {error && <div className="mb-4 rounded-2xl bg-red-50 p-3 text-sm font-bold text-red-700">{error}</div>}
      <div className="grid gap-3">
        {(timeline?.items ?? []).map((item, index) => (
          <div key={`${item.eventAt}-${item.eventType}-${index}`} className={`rounded-2xl border p-4 ${tone(item.severity)}`}>
            <div className="flex flex-col gap-2 sm:flex-row sm:items-center sm:justify-between">
              <b>{item.title}</b>
              <span className="text-xs font-black">{item.eventAt?.replace('T', ' ').slice(0, 16)}</span>
            </div>
            <p className="mt-2 text-sm leading-7">{item.details || '-'}</p>
            {item.referenceNo && <span className="mt-2 inline-block rounded-full bg-white/70 px-3 py-1 text-xs font-bold">#{item.referenceNo}</span>}
          </div>
        ))}
        {!timeline?.items.length && !error && <p className="rounded-2xl bg-slate-50 p-8 text-center text-slate-500">لا توجد أحداث مسجلة لهذا المريض حتى الآن.</p>}
      </div>
    </Panel>
  )
}

export function PatientsPage({
  auth,
  initialFilters,
  onAdd,
  onEdit,
  onTimeline,
  onOpenFile,
}: {
  auth: AuthState
  initialFilters?: Partial<PatientSearchFilters>
  onAdd: () => void
  onEdit: (id: number) => void
  onTimeline: (id: number) => void
  onOpenFile: (id: number) => void
}) {
  const emptyFilters: PatientSearchFilters = {
    search: '',
    fileNo: '',
    registrationNo: '',
    nationalNo: '',
    phone: '',
    city: '',
    nationality: '',
    gender: '',
    doctor: '',
    doctorId: '',
    treatmentGroup: '',
    patientStatus: '',
    infection: '',
    infectionPositive: false,
  }
  const [patients, setPatients] = useState<PatientListItem[]>([])
  const [page, setPage] = useState(1)
  const [total, setTotal] = useState(0)
  const pageSize = 50
  const [filters, setFilters] = useState<PatientSearchFilters>({ ...emptyFilters, ...initialFilters })
  const [lookups, setLookups] = useState<PatientLookups | null>(null)
  const [showAdvanced, setShowAdvanced] = useState(false)
  const [message, setMessage] = useState('')
  const [error, setError] = useState('')
  const canManage = auth.permissions.includes('PATIENT.MANAGE')

  const load = async (targetPage = 1) => {
    const params = new URLSearchParams()
    Object.entries(filters).forEach(([key, value]) => {
      if (typeof value === 'boolean') {
        if (value) params.set(key, 'true')
      } else if (value.trim()) params.set(key, value.trim())
    })
    params.set('page', String(targetPage))
    params.set('pageSize', String(pageSize))
    const data = await api<{ items: PatientListItem[]; total: number; page: number }>(`/api/patients?${params}`, {}, auth.token)
    const lastPage = Math.max(1, Math.ceil(data.total / pageSize))
    if (!data.items.length && targetPage > lastPage && data.total > 0) return load(lastPage)
    setPatients(data.items)
    setTotal(data.total)
    setPage(data.page)
  }
  const totalPages = Math.max(1, Math.ceil(total / pageSize))
  const goToPage = (target: number) => load(Math.min(Math.max(target, 1), totalPages)).catch((err) => setError(err.message))

  useEffect(() => {
    load().catch((err) => setError(err.message))
    api<PatientLookups>('/api/patients/lookups', {}, auth.token).then(setLookups).catch(() => undefined)
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [])

  useEffect(() => {
    if (!initialFilters) return
    setFilters({ ...emptyFilters, ...initialFilters })
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [JSON.stringify(initialFilters ?? {})])

  const setFilter = (key: keyof PatientSearchFilters, value: string) => {
    setFilters((current) => ({ ...current, [key]: value }))
  }

  const clearFilters = () => {
    setFilters(emptyFilters)
  }

  const deletePatient = async (id: number) => {
    if (!await askConfirm('هل تريد إيقاف ملف المريض؟')) return
    try {
      setMessage('')
      await api(`/api/patients/${id}`, { method: 'DELETE' }, auth.token)
      await load(page)
    } catch (err) {
      setError(err instanceof Error ? err.message : 'تعذر إيقاف ملف المريض')
    }
  }

  const printFullFile = async (id: number) => {
    try {
      await printPatientFullFile(auth, id)
    } catch (err) {
      setError(err instanceof Error ? err.message : 'تعذر فتح الملف الكامل للمريض')
    }
  }

  const uploadPatientPhoto = async (id: number, file?: File) => {
    if (!file) return
    setMessage('')
    setError('')
    try {
      const body = new FormData()
      body.append('file', file)
      await api(`/api/patients/${id}/photo`, { method: 'POST', body }, auth.token)
      setMessage('تم حفظ صورة المريض')
    } catch (err) {
      setError(err instanceof Error ? err.message : 'تعذر رفع صورة المريض')
    }
  }

  return (
    <Panel>
      <div className="flex flex-col gap-4 sm:flex-row sm:items-center sm:justify-between">
        <div>
          <h2 className="text-xl font-black">قائمة المرضى</h2>
          <p className="mt-1 text-sm text-slate-500">بحث بالاسم أو رقم الملف أو الرقم الوطني أو الهاتف أو المدينة.</p>
        </div>
        {auth.permissions.includes('PATIENT.MANAGE') && (
          <button onClick={onAdd} className="btn-primary inline-flex items-center gap-2">
            <Plus className="h-4 w-4" />
            مريض جديد
          </button>
        )}
      </div>
      <form className="mt-6 flex gap-2" onSubmit={(event) => { event.preventDefault(); load().catch((err) => setError(err.message)) }}>
        <div className="relative flex-1">
          <Search className="pointer-events-none absolute right-3 top-3 h-5 w-5 text-slate-400" />
          <input className="input pr-10" value={filters.search} onChange={(event) => setFilter('search', event.target.value)} placeholder="بحث سريع: الاسم، رقم الملف، الرقم الوطني، الهاتف، المدينة، الطبيب أو المجموعة" />
        </div>
        <button type="button" onClick={() => setShowAdvanced((value) => !value)} className="btn-secondary">فلاتر متقدمة</button>
        <button className="btn-secondary">بحث</button>
      </form>
      {showAdvanced && (
        <div className="mt-4 grid gap-3 rounded-2xl border border-slate-200 bg-slate-50 p-4 md:grid-cols-4">
          <input className="input" value={filters.fileNo} onChange={(event) => setFilter('fileNo', event.target.value)} placeholder="رقم الملف" />
          <input className="input" value={filters.registrationNo} onChange={(event) => setFilter('registrationNo', event.target.value)} placeholder="رقم التسجيل" />
          <input className="input" value={filters.nationalNo} onChange={(event) => setFilter('nationalNo', event.target.value)} placeholder="الرقم الوطني" />
          <input className="input" value={filters.phone} onChange={(event) => setFilter('phone', event.target.value)} placeholder="رقم الهاتف" />
          <select className="input" value={filters.city} onChange={(event) => setFilter('city', event.target.value)}>
            <option value="">كل المدن</option>
            {lookups?.cities.map((item) => <option key={item.id} value={item.name}>{item.name}</option>)}
          </select>
          <select className="input" value={filters.nationality} onChange={(event) => setFilter('nationality', event.target.value)}>
            <option value="">كل الجنسيات</option>
            {lookups?.nationalities.map((item) => <option key={item.id} value={item.name}>{item.name}</option>)}
          </select>
          <input className="input" value={filters.gender} onChange={(event) => setFilter('gender', event.target.value)} placeholder="الجنس" />
          <select className="input" value={filters.doctorId} onChange={(event) => setFilter('doctorId', event.target.value)}>
            <option value="">كل الأطباء</option>
            {lookups?.doctors?.map((item) => <option key={item.id} value={String(item.id)}>{item.name}</option>)}
          </select>
          <select className="input" value={filters.treatmentGroup} onChange={(event) => setFilter('treatmentGroup', event.target.value)}>
            <option value="">كل المجموعات العلاجية</option>
            {lookups?.treatmentGroups.map((item) => <option key={item.id} value={item.name}>{item.name}</option>)}
          </select>
          <select className="input" value={filters.patientStatus} onChange={(event) => setFilter('patientStatus', event.target.value)}>
            <option value="">كل حالات المريض</option>
            {lookups?.patientStatuses.map((item) => <option key={item.id} value={item.name}>{item.name}</option>)}
          </select>
          <input className="input" value={filters.infection} onChange={(event) => setFilter('infection', event.target.value)} placeholder="حالة العدوى" />
          <label className="flex items-center gap-2 rounded-2xl border border-slate-200 bg-white px-4 py-3 text-sm font-bold text-slate-700">
            <input type="checkbox" checked={filters.infectionPositive} onChange={(event) => setFilters((current) => ({ ...current, infectionPositive: event.target.checked }))} />
            مرضى لديهم عدوى فقط
          </label>
          <button type="button" onClick={() => { clearFilters(); setTimeout(() => load().catch((err) => setError(err.message)), 0) }} className="btn-secondary">مسح الفلاتر</button>
        </div>
      )}
      {message && <div className="mt-4 rounded-2xl bg-emerald-50 p-3 text-sm font-bold text-emerald-700">{message}</div>}
      {error && <div className="mt-4 rounded-2xl bg-red-50 p-3 text-sm font-bold text-red-700">{error}</div>}
      <div className="mt-5 overflow-hidden rounded-2xl border border-slate-200">
        <div className="hidden grid-cols-[1fr_130px_120px_160px_140px_390px] gap-3 bg-slate-50 px-4 py-3 text-xs font-black text-slate-500 md:grid">
          <span>المريض</span><span>الهاتف</span><span>المدينة</span><span>الطبيب / المجموعة</span><span>الحالة</span><span>إجراءات</span>
        </div>
        <div className="divide-y divide-slate-100">
          {patients.map((patient) => (
            <div key={patient.patientId} className="grid gap-2 px-4 py-4 text-right hover:bg-sky-50 md:grid-cols-[1fr_130px_120px_160px_140px_390px] md:items-center">
              <span>
                <button type="button" className="text-right font-black text-sky-800 hover:underline" onClick={() => onOpenFile(patient.patientId)}>{patient.fullNameAr}</button>
                <small className="mt-1 block text-slate-500">ملف: {patient.medicalRecordNo} {patient.registrationNo ? `- تسجيل: ${patient.registrationNo}` : ''}</small>
                <small className="block text-slate-500">{patient.nationalNo ? `وطني: ${patient.nationalNo}` : ''} {patient.nationalityNameAr ? `- ${patient.nationalityNameAr}` : ''}</small>
              </span>
              <span className="text-sm text-slate-600">{patient.mobileNo || '-'}</span>
              <span className="text-sm text-slate-600">{patient.cityName || '-'}</span>
              <span className="text-sm text-slate-600">
                <b className="block text-slate-700">{patient.doctorName || '-'}</b>
                <small>{patient.treatmentGroupNameAr || '-'}</small>
              </span>
              <span className="rounded-full bg-emerald-50 px-3 py-1 text-center text-xs font-black text-emerald-700">{patient.patientStatusNameAr}</span>
              <span className="flex flex-wrap gap-2">
                <button onClick={() => onOpenFile(patient.patientId)} className="rounded-xl bg-sky-600 px-3 py-2 text-xs font-black text-white">الملف الطبي</button>
                <button onClick={() => onTimeline(patient.patientId)} className="rounded-xl bg-emerald-50 px-3 py-2 text-xs font-black text-emerald-700">الخط الزمني</button>
                <button onClick={() => printFullFile(patient.patientId)} className="rounded-xl bg-indigo-50 px-3 py-2 text-xs font-black text-indigo-700">الملف الكامل</button>
                {auth.permissions.includes('PATIENT.MANAGE') && <button onClick={() => onEdit(patient.patientId)} className="rounded-xl bg-sky-50 px-3 py-2 text-xs font-black text-sky-700">تعديل</button>}
                {canManage && (
                  <label className="cursor-pointer rounded-xl bg-violet-50 px-3 py-2 text-xs font-black text-violet-700">
                    رفع صورة
                    <input
                      className="hidden"
                      type="file"
                      accept="image/jpeg,image/png,image/webp"
                      onChange={(event) => {
                        uploadPatientPhoto(patient.patientId, event.target.files?.[0]).finally(() => { event.currentTarget.value = '' })
                      }}
                    />
                  </label>
                )}
                {canManage && <button onClick={() => deletePatient(patient.patientId)} className="rounded-xl bg-red-50 px-3 py-2 text-xs font-black text-red-700">حذف</button>}
              </span>
            </div>
          ))}
          {!patients.length && <div className="p-8 text-center text-slate-500">لا توجد بيانات</div>}
        </div>
      </div>
      <div className="mt-4 flex flex-wrap items-center justify-between gap-3 text-sm">
        <span className="font-bold text-slate-600">
          إجمالي المرضى: {total} {total > 0 && `— عرض ${(page - 1) * pageSize + 1} إلى ${Math.min(page * pageSize, total)}`}
        </span>
        {totalPages > 1 && (
          <div className="flex items-center gap-2">
            <button type="button" className="btn-secondary" disabled={page <= 1} onClick={() => goToPage(page - 1)}>السابق</button>
            <span className="font-black text-slate-700">صفحة {page} من {totalPages}</span>
            <button type="button" className="btn-secondary" disabled={page >= totalPages} onClick={() => goToPage(page + 1)}>التالي</button>
          </div>
        )}
      </div>
    </Panel>
  )
}

export function PatientFormPage({ auth, patientId, onBack }: { auth: AuthState; patientId: number | null; onBack: () => void }) {
  const [form, setForm] = useState<PatientForm>(emptyPatientForm)
  const [lookups, setLookups] = useState<PatientLookups | null>(null)
  const [patientPhotoPath, setPatientPhotoPath] = useState('')
  const [photoPreviewUrl, setPhotoPreviewUrl] = useState('')
  const [photoFile, setPhotoFile] = useState<File | null>(null)
  const [photoVersion, setPhotoVersion] = useState(Date.now())
  const [message, setMessage] = useState('')
  const [error, setError] = useState('')
  const canManage = auth.permissions.includes('PATIENT.MANAGE')
  const canCard = auth.permissions.includes('PATIENT.CARD')

  useEffect(() => {
    api<PatientLookups>('/api/patients/lookups', {}, auth.token)
      .then(setLookups)
      .catch((err) => setError(err.message))
  }, [auth.token])

  useEffect(() => {
    if (!patientId) return
    api<PatientDetails>(`/api/patients/${patientId}`, {}, auth.token)
      .then((data) => {
        setForm(detailsToForm(data))
        setPatientPhotoPath(data.photoPath ?? '')
        setPhotoVersion(Date.now())
      })
      .catch((err) => setError(err.message))
  }, [auth.token, patientId])

  useEffect(() => {
    if (patientId) return
    setPatientPhotoPath('')
    setPhotoPreviewUrl('')
    setPhotoFile(null)
  }, [patientId])

  useEffect(() => {
    let active = true
    let objectUrl = ''

    if (!patientId || !patientPhotoPath) {
      setPhotoPreviewUrl('')
      return () => undefined
    }

    fetch(`/api/patients/${patientId}/photo?v=${photoVersion}`, { headers: { Authorization: `Bearer ${auth.token}` } })
      .then((response) => response.ok ? response.blob() : null)
      .then((blob) => {
        if (!blob) {
          if (active) setPhotoPreviewUrl('')
          return
        }
        objectUrl = URL.createObjectURL(blob)
        if (active) setPhotoPreviewUrl(objectUrl)
        else URL.revokeObjectURL(objectUrl)
      })
      .catch(() => {
        if (active) setPhotoPreviewUrl('')
      })

    return () => {
      active = false
      if (objectUrl) URL.revokeObjectURL(objectUrl)
    }
  }, [auth.token, patientId, patientPhotoPath, photoVersion])

  const submit = async (event: FormEvent) => {
    event.preventDefault()
    setMessage('')
    setError('')
    try {
      const body = JSON.stringify(normalizeForm(form))
      if (patientId) {
        await api(`/api/patients/${patientId}`, { method: 'PUT', body }, auth.token)
        setMessage('تم تحديث بيانات المريض')
      } else {
        await api('/api/patients', { method: 'POST', body }, auth.token)
        setMessage('تم إضافة المريض')
        setForm(emptyPatientForm)
      }
    } catch (err) {
      setError(err instanceof Error ? err.message : 'تعذر حفظ المريض')
    }
  }

  const issueCard = async () => {
    if (!patientId) return
    const data = await api<{ cardNo: string; qrCodeValue: string }>(`/api/patients/${patientId}/smart-card`, { method: 'POST' }, auth.token)
    setMessage(`تم إصدار البطاقة: ${data.cardNo}`)
  }

  const printCard = async () => {
    if (!patientId) return
    const response = await fetch(`/api/patients/${patientId}/smart-card/print`, { headers: { Authorization: `Bearer ${auth.token}` } })
    const html = await response.text()
    const blob = new Blob([html], { type: 'text/html;charset=utf-8' })
    window.open(URL.createObjectURL(blob), '_blank')
  }

  const uploadPhoto = async () => {
    if (!patientId) return setError('احفظ ملف المريض أولا ثم ارفع الصورة')
    if (!photoFile) return setError('اختيار الصورة مطلوب')
    setMessage('')
    setError('')
    try {
      const body = new FormData()
      body.append('file', photoFile)
      const data = await api<{ photoPath?: string }>(`/api/patients/${patientId}/photo`, { method: 'POST', body }, auth.token)
      setPatientPhotoPath(data.photoPath ?? '')
      setPhotoVersion(Date.now())
      setPhotoFile(null)
      setMessage('تم حفظ صورة المريض')
    } catch (err) {
      setError(err instanceof Error ? err.message : 'تعذر رفع صورة المريض')
    }
  }

  return (
    <Panel className="mx-auto max-w-6xl">
      <div className="mb-5 flex items-center justify-between gap-3">
        <div>
          <h2 className="text-xl font-black">{patientId ? 'تعديل بيانات المريض' : 'إضافة مريض'}</h2>
          <p className="mt-1 text-sm text-slate-500">هذه الشاشة للبيانات الأساسية فقط. العدوى والطبيب وأيام الجلسات تدخل من ملف الجلسة.</p>
        </div>
        <button type="button" onClick={onBack} className="btn-secondary">رجوع</button>
      </div>
      {message && <div className="mb-4 rounded-2xl bg-emerald-50 p-3 text-sm font-bold text-emerald-700">{message}</div>}
      {error && <div className="mb-4 rounded-2xl bg-red-50 p-3 text-sm font-bold text-red-700">{error}</div>}
      <form onSubmit={submit} className="grid gap-5">
        <section className="grid gap-4 rounded-3xl border border-slate-200 bg-white/80 p-4 md:grid-cols-[140px_1fr] md:items-center">
          <div className="flex h-32 w-32 items-center justify-center overflow-hidden rounded-2xl border border-slate-200 bg-slate-50 text-slate-400">
            {photoPreviewUrl ? <img src={photoPreviewUrl} alt="صورة المريض" className="h-full w-full object-cover" /> : <ImagePlus className="h-10 w-10" />}
          </div>
          <div className="grid gap-3">
            <div>
              <h3 className="text-base font-black text-slate-800">صورة المريض</h3>
              <p className="mt-1 text-sm text-slate-500">{patientId ? 'اختر صورة شخصية بصيغة JPG أو PNG أو WEBP.' : 'يمكن رفع الصورة بعد حفظ بيانات المريض لأول مرة.'}</p>
            </div>
            <div className="flex flex-col gap-3 sm:flex-row sm:items-center">
              <input
                key={photoFile?.name ?? patientPhotoPath}
                className="input"
                type="file"
                accept="image/jpeg,image/png,image/webp"
                disabled={!patientId || !canManage}
                onChange={(event) => setPhotoFile(event.target.files?.[0] ?? null)}
              />
              <button type="button" onClick={uploadPhoto} className="btn-secondary inline-flex items-center justify-center gap-2" disabled={!patientId || !photoFile || !canManage}>
                <Upload className="h-4 w-4" />
                رفع الصورة
              </button>
            </div>
          </div>
        </section>
        <div className="grid gap-4 sm:grid-cols-2">
          <label className="field">رقم الملف<input className="input" value={form.medicalRecordNo} placeholder="يصدر تلقائيا عند الحفظ" disabled /></label>
          <label className="field">رقم التسجيل<input className="input" value={form.registrationNo} placeholder="يصدر تلقائيا عند الحفظ" disabled /></label>
        </div>
        <label className="field">الاسم الرباعي<input className="input" value={form.fullNameAr} onChange={(e) => setForm({ ...form, fullNameAr: e.target.value })} required /></label>
        <div className="grid gap-4 sm:grid-cols-2">
          <label className="field">الرقم الوطني<input className="input" value={form.nationalNo} onChange={(e) => setForm({ ...form, nationalNo: e.target.value })} /></label>
          <label className="field">الجنس<select className="input" value={form.genderId} onChange={(e) => setForm({ ...form, genderId: Number(e.target.value) })}><option value={1}>ذكر</option><option value={2}>أنثى</option></select></label>
        </div>
        <div className="grid gap-4 sm:grid-cols-2">
          <label className="field">تاريخ الميلاد<input className="input" type="date" value={form.dateOfBirth} onChange={(e) => setForm({ ...form, dateOfBirth: e.target.value })} /></label>
          <label className="field">المدينة<input className="input" value={form.cityName} onChange={(e) => setForm({ ...form, cityName: e.target.value })} /></label>
        </div>
        <div className="grid gap-4 sm:grid-cols-2">
          <label className="field">الهاتف<input className="input" value={form.mobileNo} onChange={(e) => setForm({ ...form, mobileNo: e.target.value })} /></label>
          <label className="field">هاتف إضافي<input className="input" value={form.phoneNo} onChange={(e) => setForm({ ...form, phoneNo: e.target.value })} /></label>
        </div>
        <label className="field">العنوان<textarea className="input min-h-20" value={form.addressText} onChange={(e) => setForm({ ...form, addressText: e.target.value })} /></label>
        <section className="grid gap-4 rounded-3xl border border-slate-200 bg-white/70 p-4">
          <h3 className="text-base font-black text-slate-800">استكمال بيانات الملف الطبي الإلكتروني</h3>
          <div className="grid gap-4 md:grid-cols-3">
            <label className="field">الاسم باللغة الإنجليزية<input className="input" dir="ltr" value={form.fullNameEn} onChange={(e) => setForm({ ...form, fullNameEn: e.target.value })} /></label>
            <label className="field">الجنسية<select className="input" value={form.nationalityId} onChange={(e) => setForm({ ...form, nationalityId: Number(e.target.value) || '' })}><option value="">اختر الجنسية</option>{lookups?.nationalities.map((item) => <option key={item.id} value={item.id}>{item.name}</option>)}</select></label>
            <label className="field">المدينة المرجعية<select className="input" value={form.cityId} onChange={(e) => setForm({ ...form, cityId: Number(e.target.value) || '', cityName: lookups?.cities.find((item) => item.id === Number(e.target.value))?.name ?? form.cityName })}><option value="">اختر المدينة</option>{lookups?.cities.map((item) => <option key={item.id} value={item.id}>{item.name}</option>)}</select></label>
            <label className="field">فصيلة الدم<select className="input" value={form.bloodGroupId} onChange={(e) => setForm({ ...form, bloodGroupId: Number(e.target.value) || '' })}><option value="">اختر الفصيلة</option>{lookups?.bloodGroups.map((item) => <option key={item.id} value={item.id}>{item.name}</option>)}</select></label>
            <label className="field">الحالة الاجتماعية<select className="input" value={form.maritalStatusId} onChange={(e) => setForm({ ...form, maritalStatusId: Number(e.target.value) || '' })}><option value="">اختر الحالة</option>{lookups?.maritalStatuses.map((item) => <option key={item.id} value={item.id}>{item.name}</option>)}</select></label>
            <label className="field">المهنة<input className="input" value={form.occupation} onChange={(e) => setForm({ ...form, occupation: e.target.value })} /></label>
            <label className="field">تاريخ التسجيل<input className="input" type="date" value={form.registrationDate} onChange={(e) => setForm({ ...form, registrationDate: e.target.value })} /></label>
            <label className="field">شخص للتواصل<input className="input" value={form.contactPersonName} onChange={(e) => setForm({ ...form, contactPersonName: e.target.value })} /></label>
            <label className="field">هاتف الطوارئ<input className="input" value={form.emergencyPhone} onChange={(e) => setForm({ ...form, emergencyPhone: e.target.value })} /></label>
          </div>
        </section>

        <section className="grid gap-4 rounded-3xl border border-slate-200 bg-sky-50/50 p-4">
          <h3 className="text-base font-black text-slate-800">البيانات الطبية والمجموعة العلاجية</h3>
          <div className="grid gap-4 md:grid-cols-3">
            <label className="field">التشخيص الرئيسي<input className="input" value={form.primaryDiagnosis} onChange={(e) => setForm({ ...form, primaryDiagnosis: e.target.value })} /></label>
            <label className="field">سبب الفشل الكلوي<input className="input" value={form.kidneyFailureCause} onChange={(e) => setForm({ ...form, kidneyFailureCause: e.target.value })} /></label>
            <label className="field">المجموعة العلاجية<select className="input" value={form.currentTreatmentGroupId} onChange={(e) => setForm({ ...form, currentTreatmentGroupId: Number(e.target.value) || '' })}><option value="">بدون مجموعة</option>{lookups?.treatmentGroups.map((item) => <option key={item.id} value={item.id}>{item.name}</option>)}</select></label>
          </div>
          <div className="flex flex-wrap gap-2">
            {[
              ['hasDiabetes', 'السكري'],
              ['hasHypertension', 'الضغط'],
              ['hasHeartDisease', 'أمراض القلب'],
              ['hasLiverDisease', 'أمراض الكبد'],
            ].map(([key, label]) => (
              <label key={key} className="rounded-2xl border border-slate-200 bg-white px-4 py-2 text-sm font-bold">
                <input className="ml-2" type="checkbox" checked={Boolean(form[key as keyof PatientForm])} onChange={(e) => setForm({ ...form, [key]: e.target.checked })} />
                {label}
              </label>
            ))}
          </div>
          <div className="grid gap-4 md:grid-cols-2">
            <label className="field">الأمراض المزمنة<textarea className="input min-h-24" value={form.chronicDiseasesText} onChange={(e) => setForm({ ...form, chronicDiseasesText: e.target.value })} /></label>
            <label className="field">الحساسية للأدوية<textarea className="input min-h-24" value={form.drugAllergiesText} onChange={(e) => setForm({ ...form, drugAllergiesText: e.target.value })} /></label>
            <label className="field">أمراض أخرى<textarea className="input min-h-20" value={form.otherDiseasesText} onChange={(e) => setForm({ ...form, otherDiseasesText: e.target.value })} /></label>
            <label className="field">ملاحظات طبية إضافية<textarea className="input min-h-20" value={form.additionalMedicalNotes} onChange={(e) => setForm({ ...form, additionalMedicalNotes: e.target.value })} /></label>
          </div>
        </section>

        <div className="flex flex-wrap gap-2">
          {canManage && <button className="btn-primary inline-flex items-center gap-2"><Save className="h-4 w-4" />حفظ</button>}
          {patientId && canCard && <button type="button" onClick={issueCard} className="btn-secondary inline-flex items-center gap-2"><CreditCard className="h-4 w-4" />إصدار بطاقة</button>}
          {patientId && canCard && <button type="button" onClick={printCard} className="btn-secondary inline-flex items-center gap-2"><CreditCard className="h-4 w-4" />طباعة البطاقة</button>}
        </div>
      </form>
    </Panel>
  )
}

function detailsToForm(patient: PatientDetails): PatientForm {
  return {
    medicalRecordNo: patient.medicalRecordNo,
    registrationNo: patient.registrationNo ?? '',
    fullNameAr: patient.fullNameAr,
    fullNameEn: patient.fullNameEn ?? '',
    nationalNo: patient.nationalNo ?? '',
    genderId: patient.genderId,
    dateOfBirth: patient.dateOfBirth?.slice(0, 10) ?? '',
    mobileNo: patient.mobileNo ?? '',
    phoneNo: patient.phoneNo ?? '',
    addressText: patient.addressText ?? '',
    cityName: patient.cityName ?? '',
    cityId: patient.cityId ?? '',
    nationalityId: patient.nationalityId ?? '',
    bloodGroupId: patient.bloodGroupId ?? '',
    maritalStatusId: patient.maritalStatusId ?? '',
    contactPersonName: patient.contactPersonName ?? '',
    emergencyPhone: patient.emergencyPhone ?? '',
    occupation: patient.occupation ?? '',
    registrationDate: patient.registrationDate?.slice(0, 10) ?? '',
    primaryDiagnosis: patient.primaryDiagnosis ?? '',
    kidneyFailureCause: patient.kidneyFailureCause ?? '',
    chronicDiseasesText: patient.chronicDiseasesText ?? '',
    hasDiabetes: patient.hasDiabetes,
    hasHypertension: patient.hasHypertension,
    hasHeartDisease: patient.hasHeartDisease,
    hasLiverDisease: patient.hasLiverDisease,
    otherDiseasesText: patient.otherDiseasesText ?? '',
    drugAllergiesText: patient.drugAllergiesText ?? '',
    additionalMedicalNotes: patient.additionalMedicalNotes ?? '',
    currentTreatmentGroupId: patient.currentTreatmentGroupId ?? '',
    patientStatusId: patient.patientStatusId,
  }
}

function normalizeForm(form: PatientForm) {
  const cleanNumber = (value: number | '') => value === '' ? null : value
  return {
    ...form,
    medicalRecordNo: form.medicalRecordNo || null,
    registrationNo: form.registrationNo || null,
    fullNameEn: form.fullNameEn || null,
    nationalNo: form.nationalNo || null,
    dateOfBirth: form.dateOfBirth || null,
    mobileNo: form.mobileNo || null,
    phoneNo: form.phoneNo || null,
    addressText: form.addressText || null,
    cityName: form.cityName || null,
    cityId: cleanNumber(form.cityId),
    nationalityId: cleanNumber(form.nationalityId),
    bloodGroupId: cleanNumber(form.bloodGroupId),
    maritalStatusId: cleanNumber(form.maritalStatusId),
    contactPersonName: form.contactPersonName || null,
    emergencyPhone: form.emergencyPhone || null,
    occupation: form.occupation || null,
    registrationDate: form.registrationDate || null,
    primaryDiagnosis: form.primaryDiagnosis || null,
    kidneyFailureCause: form.kidneyFailureCause || null,
    chronicDiseasesText: form.chronicDiseasesText || null,
    otherDiseasesText: form.otherDiseasesText || null,
    drugAllergiesText: form.drugAllergiesText || null,
    additionalMedicalNotes: form.additionalMedicalNotes || null,
    currentTreatmentGroupId: cleanNumber(form.currentTreatmentGroupId),
  }
}
