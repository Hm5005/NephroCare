import type { LucideIcon } from 'lucide-react'
import { Activity, ArrowRight, CalendarClock, CalendarRange, CheckCircle2, ChevronDown, ChevronLeft, ClipboardList, FlaskConical, FolderArchive, Gauge, KeyRound, LayoutDashboard, ListChecks, LogOut, Menu, MonitorCog, PackageSearch, PanelRightClose, PanelRightOpen, Pill, PlusSquare, Search, ShoppingBag, Shield, Stethoscope, UserRound, UsersRound, X } from 'lucide-react'
import type { FormEvent, ReactNode } from 'react'
import { useEffect, useState } from 'react'
import { AlertsBell } from '../components/AlertsBell'
import { BrandLogo } from '../components/BrandLogo'
import { canAccessPage, startPageFor } from '../lib/access'
import { api } from '../lib/api'
import { patientFileNoFromScan } from '../lib/scan'
import { APP_DESCRIPTION } from '../lib/shared'
import type { AuthState, AuthUser, Page, PatientListItem } from '../types'

export function AppShell({
  auth,
  page,
  setPage,
  logout,
  onUpdateUser,
  canGoBack,
  goBack,
  onOpenPatient,
  children,
}: {
  auth: AuthState
  page: string
  setPage: (page: Page) => void
  logout: () => void
  onUpdateUser?: (updated: Partial<AuthUser>) => void
  canGoBack?: boolean
  goBack?: () => void
  onOpenPatient?: (patientId: number) => void
  children: ReactNode
}) {
  const [open, setOpen] = useState(false)
  // Desktop only: the side menu folded to icons (remembered on this computer).
  const [navCollapsed, setNavCollapsed] = useState(() => localStorage.getItem('nephrocare.navCollapsed') === '1')
  const toggleNav = () => setNavCollapsed((value) => {
    localStorage.setItem('nephrocare.navCollapsed', value ? '0' : '1')
    return !value
  })
  // Menu groups the user folded (remembered); the group holding the open screen always stays open.
  const [foldedSections, setFoldedSections] = useState<string[]>(() => {
    try { return JSON.parse(localStorage.getItem('nephrocare.navFolded') ?? '[]') as string[] } catch { return [] }
  })
  const toggleSection = (title: string) => setFoldedSections((list) => {
    const next = list.includes(title) ? list.filter((t) => t !== title) : [...list, title]
    localStorage.setItem('nephrocare.navFolded', JSON.stringify(next))
    return next
  })
  const [quickSearch, setQuickSearch] = useState('')
  const [patientHits, setPatientHits] = useState<PatientListItem[]>([])
  const [scanError, setScanError] = useState('')
  const canSearchPatients = auth.permissions.includes('PATIENT.VIEW') && Boolean(onOpenPatient)

  // Patients matching the quick search (name, file no, national no...). A scanned card is handled on Enter.
  useEffect(() => {
    const term = quickSearch.trim()
    if (!canSearchPatients || term.length < 3 || patientFileNoFromScan(term)) return
    const timer = window.setTimeout(() => {
      api<{ items: PatientListItem[] }>(`/api/patients?search=${encodeURIComponent(term)}&pageSize=10`, {}, auth.token)
        .then((data) => setPatientHits(data.items))
        .catch(() => setPatientHits([]))
    }, 300)
    return () => window.clearTimeout(timer)
  }, [quickSearch, canSearchPatients, auth.token])

  const openPatientFromSearch = (patientId: number) => {
    onOpenPatient?.(patientId)
    setQuickSearch('')
    setPatientHits([])
  }

  const handleQuickSearchKey = async (event: { key: string; preventDefault: () => void }) => {
    if (event.key !== 'Enter') return
    const fileNo = patientFileNoFromScan(quickSearch)
    if (!fileNo || !canSearchPatients) return
    event.preventDefault()
    setScanError('')
    try {
      const data = await api<{ items: PatientListItem[] }>(`/api/patients?fileNo=${encodeURIComponent(fileNo)}&pageSize=10`, {}, auth.token)
      const exact = data.items.find((item) => item.medicalRecordNo === fileNo) ?? (data.items.length === 1 ? data.items[0] : undefined)
      if (exact) openPatientFromSearch(exact.patientId)
      else setScanError(`لم يُعثر على مريض برقم الملف ${fileNo}`)
    } catch (err) {
      setScanError(err instanceof Error ? err.message : 'تعذر البحث عن المريض')
    }
  }
  const [userMenuOpen, setUserMenuOpen] = useState(false)

  useEffect(() => {
    const handleKeyDown = (e: KeyboardEvent) => {
      if ((e.ctrlKey || e.metaKey) && e.key.toLowerCase() === 'k') {
        e.preventDefault()
        const input = document.getElementById('global-quick-search-input') as HTMLInputElement
        if (input) {
          input.focus()
          input.select()
        }
      }
      if (e.key === 'Escape') {
        setQuickSearch('')
        setShowPasswordModal(false)
        setUserMenuOpen(false)
        setOpen(false)
      }
    }
    window.addEventListener('keydown', handleKeyDown)
    return () => window.removeEventListener('keydown', handleKeyDown)
  }, [])
  const [showPasswordModal, setShowPasswordModal] = useState(Boolean(auth.user.mustChangePassword))
  const [currentPassword, setCurrentPassword] = useState('')
  const [newPassword, setNewPassword] = useState('')
  const [confirmPassword, setConfirmPassword] = useState('')
  const [passwordLoading, setPasswordLoading] = useState(false)
  const [passwordError, setPasswordError] = useState('')
  const [passwordSuccess, setPasswordSuccess] = useState('')

  const handlePasswordChange = async (e: FormEvent) => {
    e.preventDefault()
    setPasswordError('')
    setPasswordSuccess('')
    if (!currentPassword) {
      setPasswordError('يرجى إدخال كلمة المرور الحالية')
      return
    }
    if (!newPassword || newPassword.length < 6) {
      setPasswordError('كلمة المرور الجديدة يجب ألا تقل عن 6 خانات (أرقام أو حروف)')
      return
    }
    if (newPassword !== confirmPassword) {
      setPasswordError('كلمتا المرور غير متطابقتين')
      return
    }
    try {
      setPasswordLoading(true)
      await api('/api/auth/change-password', {
        method: 'POST',
        body: JSON.stringify({ currentPassword, newPassword }),
      }, auth.token)
      setPasswordSuccess('تم تغيير كلمة المرور بنجاح!')
      onUpdateUser?.({ mustChangePassword: false })
      setTimeout(() => {
        setShowPasswordModal(false)
        setCurrentPassword('')
        setNewPassword('')
        setConfirmPassword('')
        setPasswordSuccess('')
      }, 1000)
    } catch (err) {
      setPasswordError(err instanceof Error ? err.message : 'تعذر تغيير كلمة المرور')
    } finally {
      setPasswordLoading(false)
    }
  }
  const allNavSections: Array<{ title: string; items: Array<{ id: Page; label: string; icon: LucideIcon; hint: string }> }> = [
    {
      title: 'القيادة والمتابعة',
      items: [
        { id: 'dashboard', label: 'لوحة التحكم', icon: LayoutDashboard, hint: 'مؤشرات وتنبيهات وقرارات سريعة' },
        { id: 'enterprise', label: 'مركز التشغيل العام', icon: MonitorCog, hint: 'متابعة شاملة لكل الوحدات' },
      ],
    },
    {
      title: 'العلاج اليومي',
      items: [
        { id: 'sessions', label: 'مرضى اليوم والجلسات', icon: CalendarClock, hint: 'حضور، غياب، فتح، إنهاء' },
        { id: 'schedule', label: 'جدول المرضى والأطباء', icon: CalendarRange, hint: 'أسبوعي وشهري، ومرضى كل طبيب في كل يوم' },
        { id: 'doctor', label: 'مساحة الطبيب', icon: Stethoscope, hint: 'قرارات وخطة علاج واعتمادات' },
        { id: 'nursing', label: 'شاشة التمريض', icon: Activity, hint: 'قراءات ساعية ومتابعة مباشرة' },
      ],
    },
    {
      title: 'المرضى',
      items: [
        { id: 'patients', label: 'إدارة المرضى', icon: UsersRound, hint: 'بحث، ملف، بطاقة، الملف الزمني' },
        { id: 'patientRegistry', label: 'سجل المرضى والأرشيف', icon: FolderArchive, hint: 'المرضى السابقون، الملف التاريخي، مستندات من مراكز أخرى' },
      ],
    },
    {
      title: 'المختبر',
      items: [
        { id: 'lab', label: 'المختبر والتحاليل', icon: FlaskConical, hint: 'طلبات ونتائج واعتماد' },
        { id: 'labCatalog', label: 'التحاليل الأساسية', icon: ListChecks, hint: 'قائمة التحاليل والوحدات والمعدلات والحدود الحرجة' },
      ],
    },
    {
      title: 'الصيدلية والمخازن',
      items: [
        { id: 'pharmacy', label: 'الصيدلية', icon: Pill, hint: 'رصيد الصيدلية والصرف بوصفة وطلبات التحميل' },
        { id: 'medbags', label: 'شنط الدواء', icon: ShoppingBag, hint: 'الوصفات الشهرية، التجهيز، التسليم' },
        { id: 'stores', label: 'المخازن', icon: PackageSearch, hint: 'أصناف، توريد، صرف، تحويل، جرد' },
      ],
    },
    {
      title: 'الأجهزة والإدارة',
      items: [
        { id: 'machines', label: 'أجهزة الغسيل', icon: Gauge, hint: 'الحالة، الصيانة الدورية، الإحصائيات' },
        { id: 'operations', label: 'التقارير والأرشفة', icon: ClipboardList, hint: 'التقارير والكشوفات، الأرشفة، مكافحة العدوى' },
        { id: 'staff', label: 'الموظفون', icon: UserRound, hint: 'بيانات العاملين والتصنيفات والوظائف' },
        { id: 'users', label: 'المستخدمون والصلاحيات', icon: Shield, hint: 'حسابات الدخول والأدوار والصلاحيات' },
        { id: 'additions', label: 'الإضافات', icon: PlusSquare, hint: 'إضافة وتعديل: موظف، مستخدم، جهاز، صنف، مورد، موقع' },
      ],
    },
  ]
  // Only the screens this user can open; sections left empty are dropped. Quick search uses the same list.
  const navSections = allNavSections
    .map((section) => ({ ...section, items: section.items.filter((item) => canAccessPage(auth, item.id)) }))
    .filter((section) => section.items.length > 0)
  const activeParent: Partial<Record<Page, Page>> = {
    patientForm: 'patients',
    patientTimeline: 'patients',
    patientFile: 'patients',
    sessionForm: 'sessions',
    labForm: 'lab',
  }
  const activePage = activeParent[page as Page] ?? (page as Page)
  const folded = (section: { title: string; items: Array<{ id: Page }> }) =>
    foldedSections.includes(section.title) && !section.items.some((item) => item.id === activePage)
  const cleanPageTitle: Partial<Record<Page, string>> = {
    enterprise: 'مركز التشغيل العام والحوكمة',
    stores: 'إدارة المخازن',
    pharmacy: 'الصيدلية',
    medbags: 'شنط الدواء الشهرية',
    additions: 'الإضافات',
    machines: 'إدارة أجهزة الغسيل',
    dashboard: 'لوحة التحكم التنفيذية',
    doctor: 'شاشة الطبيب',
    nursing: 'شاشة التمريض اليومية',
    patients: 'إدارة المرضى EMR',
    patientForm: 'ملف المريض',
    patientTimeline: 'الملف الزمني للمريض',
    patientFile: 'الملف الطبي للمريض',
    sessions: 'مرضى اليوم وجلسات الغسيل',
    schedule: 'جدول المرضى والأطباء',
    sessionForm: 'ملف الجلسة',
    lab: 'المختبر والتحاليل',
    labCatalog: 'التحاليل الأساسية ومعدلاتها',
    patientRegistry: 'سجل المرضى والأرشيف',
    labForm: 'طلب ونتائج التحاليل',
    operations: 'التقارير والأرشفة',
    staff: 'الموظفون',
    users: 'المستخدمون والصلاحيات',
  }
  const pageTitle: Partial<Record<Page, string>> = {
    enterprise: 'مركز التشغيل الوطني والحوكمة',
    stores: 'إدارة المخازن',
    pharmacy: 'الصيدلية',
    medbags: 'شنط الدواء',
    additions: 'الإضافات',
    dashboard: 'لوحة التحكم',
    doctor: 'مساحة الطبيب',
    nursing: 'شاشة التمريض',
    patients: 'إدارة المرضى',
    patientForm: 'ملف المريض',
    patientTimeline: 'الملف الزمني للمريض',
    patientFile: 'الملف الطبي',
    sessions: 'جلسات الغسيل',
    schedule: 'جدول المرضى',
    sessionForm: 'ملف الجلسة',
    lab: 'المختبر',
    labCatalog: 'التحاليل الأساسية',
    patientRegistry: 'سجل المرضى',
    labForm: 'طلب ونتائج التحاليل',
    operations: 'التقارير والأرشفة',
    staff: 'الموظفون',
    users: 'المستخدمون والصلاحيات',
  }
  const pageDescription: Partial<Record<Page, string>> = {
    schedule: 'جدول غسيل المرضى على مدار الأسبوع أو الشهر حسب أيام المجموعات العلاجية، مع الحضور والغياب في الأيام الماضية، وعدد مرضى كل طبيب في كل يوم.',
    dashboard: 'تعرض هذه الشاشة المؤشرات التنفيذية اليومية والشهرية، والتنبيهات الحرجة، ونقاط المتابعة التي تساعد الإدارة على اتخاذ القرار بسرعة ومراقبة الأداء التشغيلي للمركز.',
    enterprise: 'مركز موحد لمتابعة التشغيل العام والحوكمة، يشمل المرضى والجلسات والجدولة والمخزون والصيدلية والمختبر والعدوى والتقارير والاعتمادات.',
    doctor: 'مساحة عمل الطبيب لمتابعة مرضاه، مراجعة الجلسات والتحاليل والتنبيهات، إصدار الأوامر الطبية، طلب التحاليل والأشعة، واعتماد الجلسات المفتوحة.',
    nursing: 'شاشة تشغيل يومية للتمريض لتسجيل القراءات الساعية، متابعة الجلسات المفتوحة، رصد المؤشرات الحيوية والمضاعفات، وتنبيه الطبيب عند الحالات الحرجة.',
    patients: 'إدارة ملفات المرضى والبحث المتقدم والبطاقة الذكية والملف الطبي الإلكتروني، مع متابعة الحالة العلاجية والعدوى والمجموعة والطبيب المشرف.',
    patientForm: 'شاشة إدخال وتعديل بيانات المريض الأساسية والسريرية وربطه بالمجموعة العلاجية والطبيب، مع حفظ بيانات الاتصال والتشخيص والحالة الطبية.',
    patientTimeline: 'عرض زمني شامل لكل أحداث ملف المريض: الجلسات، التحاليل، الأدوية، قرارات الطبيب، العدوى، المرفقات، والتحويلات.',
    sessions: 'مركز تشغيل جلسات اليوم حسب المجموعات العلاجية، لتسجيل الحضور أو الغياب، فتح الجلسة، متابعة حالتها، وإنهائها بعد اكتمال الإجراءات.',
    sessionForm: 'ملف الجلسة التفصيلي لإدارة بيانات الغسيل والقراءات والأدوية والتحاليل والمضاعفات وقرارات الطبيب، مع منع التعديل بعد الاعتماد.',
    lab: 'إدارة طلبات المختبر ودورة العينة والنتائج والاعتماد، مع تمييز التحاليل الحرجة وربط النتائج مباشرة بملف المريض والجلسة.',
    labForm: 'شاشة إنشاء طلب تحليل أو إدخال واعتماد النتائج، وتشمل التحاليل العادية والمركبة مع الحفظ في الملف الطبي.',
    stores: 'إدارة المخازن: الأصناف، الموردون، التوريد للمخزن الرئيسي، الصرف، التحويل وتحميل الصيدلية، الجرد والتسويات، التنبيهات، وتقارير الرصيد والتكلفة.',
    pharmacy: 'الصيدلية كقسم مستقل: رصيدها الخاص (الصالح والمحجوز والحر والمنتهي)، والصرف المباشر بوصفة، وطلبات التحميل من المخزن الرئيسي التي يعتمدها أمين المخزن.',
    medbags: 'شنط الدواء الشهرية: الوصفات الشهرية، إنشاء الشنط وأصنافها، التجهيز من رصيد الصيدلية مع حجز الكمية، ثم التسليم والطباعة.',
    machines: 'إدارة أجهزة الغسيل وحالاتها وسجل استخدامها والصيانة، مع منع استخدام الأجهزة غير النشطة أو المشغولة أو تحت الصيانة.',
    operations: 'شاشة تشغيل إداري وطبي للعمليات العابرة مثل الأرشفة، مكافحة العدوى، التقارير، المتابعة الإدارية، وسجل الإجراءات.',
    staff: 'إدارة بيانات الموظفين العاملين بالمركز، مثل التصنيف الوظيفي والبيانات الشخصية والتعاقد والحالة، لاستخدامها لاحقًا في ربط المستخدمين والعمليات الطبية والإدارية.',
    users: 'إدارة حسابات الدخول وربط كل مستخدم بسجل موظف، وتحديد الأدوار والصلاحيات المختصرة، ومتابعة حالة الحساب وسياسات الوصول للنظام.',
  }
  const quickActions = navSections.flatMap((section) => section.items.map((item) => ({ ...item, section: section.title })))
  const quickResults = quickActions
    .filter((item) => !quickSearch.trim() || `${item.label} ${item.hint} ${item.section}`.toLowerCase().includes(quickSearch.trim().toLowerCase()))
    .slice(0, 6)

  return (
    <div className={`grid min-h-screen ${navCollapsed ? 'lg:grid-cols-[88px_minmax(0,1fr)]' : 'lg:grid-cols-[300px_minmax(0,1fr)]'}`}>
      <aside className={`${open ? 'translate-x-0' : 'translate-x-full'} fixed inset-y-0 right-0 z-40 flex w-[19.5rem] flex-col border-l border-white/10 bg-slate-950 text-white shadow-2xl shadow-slate-950/30 transition lg:sticky lg:top-0 lg:h-screen lg:w-auto lg:translate-x-0 ${navCollapsed ? 'p-3 lg:px-3' : 'p-4'}`}>
        <div className={`mb-4 flex items-center ${navCollapsed ? 'justify-between lg:justify-center' : 'justify-between'}`}>
          <div className="flex items-center gap-3">
            <BrandLogo />
            <div className={navCollapsed ? 'lg:hidden' : ''}>
              <b className="text-lg">مِراس</b>
              <p className="text-xs font-bold text-cyan-100/70">منصة إدارة مراكز غسيل الكلى</p>
            </div>
          </div>
          <button className="lg:hidden" onClick={() => setOpen(false)}>
            <X />
          </button>
        </div>
        <nav className="flex-1 space-y-3 overflow-y-auto pb-3 pl-1">
          {navSections.map((section, index) => (
            <div key={section.title} className="grid gap-0.5">
              <button
                type="button"
                onClick={() => toggleSection(section.title)}
                aria-expanded={!folded(section)}
                className={`flex items-center justify-between rounded-lg px-3 pb-0.5 text-[13px] font-black tracking-wider text-cyan-300/90 transition hover:text-cyan-200 ${navCollapsed ? 'lg:hidden' : ''}`}
              >
                <span>{section.title}</span>
                <ChevronDown className={`h-3.5 w-3.5 transition ${folded(section) ? 'rotate-90' : ''}`} />
              </button>
              {navCollapsed && index > 0 && <div className="mx-3 mb-1 hidden border-t border-white/10 lg:block" />}
              {section.items.filter((item) => !folded(section) || navCollapsed || activePage === item.id).map((item) => {
                const active = activePage === item.id
                return (
                  <button
                    key={item.id}
                    title={navCollapsed ? `${item.label} — ${item.hint}` : item.hint}
                    aria-current={active ? 'page' : undefined}
                    onClick={() => {
                      setPage(item.id)
                      setOpen(false)
                    }}
                    className={`relative flex items-center gap-3 rounded-xl px-3 py-1.5 text-right transition ${navCollapsed ? 'lg:justify-center lg:px-0' : ''} ${
                      active ? 'bg-cyan-500 text-white shadow-lg shadow-cyan-950/30' : 'text-slate-200 hover:bg-white/10 hover:text-white'
                    }`}
                  >
                    {active && <span className="absolute inset-y-2 right-0 w-1 rounded-l-full bg-white/90" />}
                    <item.icon className="h-[22px] w-[22px] shrink-0" />
                    <span className={`truncate text-[17px] font-bold ${navCollapsed ? 'lg:hidden' : ''}`}>{item.label}</span>
                  </button>
                )
              })}
            </div>
          ))}
        </nav>
        <button
          type="button"
          onClick={toggleNav}
          title={navCollapsed ? 'توسيع القائمة' : 'طي القائمة إلى أيقونات'}
          className={`mt-2 hidden items-center gap-2 rounded-xl border border-white/10 px-3 py-2 text-sm font-bold text-slate-300 transition hover:bg-white/10 hover:text-white lg:flex ${navCollapsed ? 'justify-center' : ''}`}
        >
          {navCollapsed ? <PanelRightOpen className="h-5 w-5" /> : <PanelRightClose className="h-5 w-5" />}
          {!navCollapsed && <span>طي القائمة</span>}
        </button>
      </aside>
      {showPasswordModal && (
        <div className="fixed inset-0 z-50 flex items-center justify-center bg-slate-950/60 p-4 backdrop-blur-sm">
          <div className="w-full max-w-md rounded-3xl border border-slate-200 bg-white p-6 shadow-2xl text-right">
            <div className="flex items-center justify-between border-b border-slate-100 pb-4">
              <div className="flex items-center gap-3">
                <div className="flex h-10 w-10 items-center justify-center rounded-2xl bg-amber-50 text-amber-600 ring-1 ring-amber-100">
                  <KeyRound className="h-5 w-5" />
                </div>
                <div>
                  <h3 className="text-base font-black text-slate-900">تغيير كلمة المرور</h3>
                  <p className="text-xs font-bold text-slate-500">سلسة وبسيطة: حروف أو أرقام (6 خانات فأكثر)</p>
                </div>
              </div>
              {!auth.user.mustChangePassword && (
                <button
                  type="button"
                  onClick={() => setShowPasswordModal(false)}
                  className="rounded-xl p-1.5 text-slate-400 hover:bg-slate-100 hover:text-slate-700"
                >
                  <X className="h-5 w-5" />
                </button>
              )}
            </div>

            {auth.user.mustChangePassword && (
              <div className="mt-4 rounded-2xl bg-amber-50 p-3 text-xs font-bold text-amber-800 border border-amber-200/60">
                مرحباً بك! يرجى تعيين كلمة مرور جديدة لحسابك (أرقام أو حروف، 6 خانات فأكثر).
              </div>
            )}

            {passwordError && (
              <div className="mt-4 rounded-2xl bg-rose-50 p-3 text-xs font-bold text-rose-700 border border-rose-200/60">
                {passwordError}
              </div>
            )}

            {passwordSuccess && (
              <div className="mt-4 rounded-2xl bg-emerald-50 p-3 text-xs font-bold text-emerald-700 border border-emerald-200/60">
                {passwordSuccess}
              </div>
            )}

            <form onSubmit={handlePasswordChange} className="mt-4 space-y-4">
              <div>
                <label className="block text-xs font-black text-slate-700 mb-1.5">كلمة المرور الحالية</label>
                <input
                  type="password"
                  className="input w-full"
                  value={currentPassword}
                  onChange={(e) => setCurrentPassword(e.target.value)}
                  placeholder="أدخل كلمة المرور الحالية"
                  required
                />
              </div>

              <div>
                <label className="block text-xs font-black text-slate-700 mb-1.5">كلمة المرور الجديدة</label>
                <input
                  type="password"
                  className="input w-full"
                  value={newPassword}
                  onChange={(e) => setNewPassword(e.target.value)}
                  placeholder="6 خانات أو أكثر (أرقام أو حروف)"
                  required
                />
                <p className="mt-1 text-[11px] text-slate-400 font-bold">يكتفي بحروف وأرقام فقط وبحد أدنى 6 خانات دون أي تعقيد.</p>
              </div>

              <div>
                <label className="block text-xs font-black text-slate-700 mb-1.5">تأكيد كلمة المرور الجديدة</label>
                <input
                  type="password"
                  className="input w-full"
                  value={confirmPassword}
                  onChange={(e) => setConfirmPassword(e.target.value)}
                  placeholder="أعد إدخال كلمة المرور الجديدة"
                  required
                />
              </div>

              <div className="flex items-center gap-2 pt-2">
                <button
                  type="submit"
                  disabled={passwordLoading}
                  className="flex-1 rounded-2xl bg-sky-600 px-4 py-2.5 text-sm font-black text-white hover:bg-sky-700 disabled:opacity-50 transition"
                >
                  {passwordLoading ? 'جاري الحفظ...' : 'تحديث كلمة المرور'}
                </button>
                {!auth.user.mustChangePassword && (
                  <button
                    type="button"
                    onClick={() => setShowPasswordModal(false)}
                    className="rounded-2xl border border-slate-200 px-4 py-2.5 text-sm font-bold text-slate-600 hover:bg-slate-50 transition"
                  >
                    إلغاء
                  </button>
                )}
              </div>
            </form>
          </div>
        </div>
      )}
      {open && <div className="fixed inset-0 z-30 bg-black/40 lg:hidden" onClick={() => setOpen(false)} />}
      <main className="min-w-0">
        <header className="sticky top-0 z-20 border-b border-white/70 bg-white/82 px-4 py-4 shadow-sm shadow-slate-200/60 backdrop-blur-xl lg:px-8">
          <div className="grid gap-4 xl:grid-cols-[minmax(260px,1fr)_minmax(280px,460px)_auto] xl:items-center">
            <div className="flex min-w-0 items-center gap-3">
              <button className="rounded-xl border border-slate-200 p-2 lg:hidden" onClick={() => setOpen(true)}>
                <Menu />
              </button>
              {canGoBack && (
                <button
                  type="button"
                  onClick={goBack}
                  className="inline-flex items-center gap-2 rounded-2xl border-2 border-slate-300 bg-white px-5 py-2.5 text-base font-black text-slate-800 shadow-md transition hover:border-sky-500 hover:bg-sky-50 hover:text-sky-700 active:scale-95 shrink-0"
                  title="الرجوع إلى الصفحة السابقة"
                >
                  <ArrowRight className="h-5 w-5 text-sky-600" />
                  <span>رجوع</span>
                </button>
              )}
              <div className="min-w-0">
                {/* شريط مسار التنقل التفاعلي (Interactive Breadcrumbs) */}
                <nav className="mb-1 flex items-center gap-1.5 overflow-hidden whitespace-nowrap text-xs font-bold text-slate-400" aria-label="Breadcrumb">
                  <button type="button" onClick={() => setPage(startPageFor(auth).page)} className="hover:text-sky-600 hover:underline transition">
                    الرئيسية
                  </button>
                  {page !== 'dashboard' && (
                    <>
                      <span className="text-slate-300">/</span>
                      {activeParent[page as Page] && activeParent[page as Page] !== page && (
                        <>
                          <button type="button" onClick={() => setPage(activeParent[page as Page]!)} className="hover:text-sky-600 hover:underline transition">
                            {cleanPageTitle[activeParent[page as Page]!] ?? pageTitle[activeParent[page as Page]!]}
                          </button>
                          <span className="text-slate-300">/</span>
                        </>
                      )}
                      <span className="font-black text-sky-700">{cleanPageTitle[page as Page] ?? pageTitle[page as Page]}</span>
                    </>
                  )}
                </nav>
                <h1 className="line-clamp-2 text-xl font-black leading-snug text-slate-950">{cleanPageTitle[page as Page] ?? pageTitle[page as Page]}</h1>
                <p className="mt-0.5 hidden max-w-4xl text-xs font-bold leading-5 text-slate-500 2xl:block">{pageDescription[page as Page] ?? pageDescription[activePage] ?? APP_DESCRIPTION}</p>
              </div>
            </div>
            <div className="relative">
              <Search className="pointer-events-none absolute right-4 top-1/2 h-4 w-4 -translate-y-1/2 text-slate-400" />
              <div className="relative w-full">
                <input
                  id="global-quick-search-input"
                  className="input pr-11 pl-20 w-full"
                  value={quickSearch}
                  onChange={(event) => { setQuickSearch(event.target.value); setScanError(''); if (event.target.value.trim().length < 3) setPatientHits([]) }}
                  onKeyDown={handleQuickSearchKey}
                  placeholder="بحث سريع (Ctrl + K): شاشة، مريض، أو امسح بطاقة المريض"
                />
                <kbd className="pointer-events-none absolute left-3 top-1/2 -translate-y-1/2 rounded-lg border border-slate-200 bg-slate-50 px-2 py-0.5 text-[10px] font-black text-slate-400">Ctrl + K</kbd>
              </div>
              {quickSearch.trim() && (
                <div className="absolute left-0 right-0 top-[calc(100%+8px)] z-30 overflow-hidden rounded-2xl border border-slate-200 bg-white shadow-2xl shadow-slate-900/10">
                  {quickResults.map((item) => (
                    <button
                      key={item.id}
                      type="button"
                      className="flex w-full items-center gap-3 border-b border-slate-100 px-4 py-3 text-right last:border-0 hover:bg-sky-50"
                      onClick={() => {
                        setPage(item.id)
                        setQuickSearch('')
                      }}
                    >
                      <item.icon className="h-5 w-5 text-sky-600" />
                      <span className="min-w-0 flex-1">
                        <b className="block text-sm text-slate-900">{item.label}</b>
                        <small className="block truncate text-xs font-bold text-slate-500">{item.section} - {item.hint}</small>
                      </span>
                      <ChevronLeft className="h-4 w-4 text-slate-400" />
                    </button>
                  ))}
                  {patientHits.length > 0 && quickSearch.trim().length >= 3 && (
                    <>
                      <p className="bg-slate-50 px-4 py-2 text-xs font-black text-slate-500">المرضى</p>
                      {patientHits.map((patient) => (
                        <button key={`p${patient.patientId}`} type="button" className="flex w-full items-center gap-3 border-b border-slate-100 px-4 py-3 text-right last:border-0 hover:bg-sky-50" onClick={() => openPatientFromSearch(patient.patientId)}>
                          <UserRound className="h-5 w-5 text-emerald-600" />
                          <span className="min-w-0 flex-1">
                            <b className="block text-sm text-slate-900">{patient.fullNameAr}</b>
                            <small className="block truncate text-xs font-bold text-slate-500">ملف {patient.medicalRecordNo}{patient.treatmentGroupNameAr ? ` - ${patient.treatmentGroupNameAr}` : ''}</small>
                          </span>
                          <ChevronLeft className="h-4 w-4 text-slate-400" />
                        </button>
                      ))}
                    </>
                  )}
                  {patientFileNoFromScan(quickSearch) && <p className="px-4 py-3 text-sm font-bold text-sky-700">بطاقة مريض — اضغط Enter لفتح الملف</p>}
                  {scanError && <p className="px-4 py-3 text-sm font-bold text-red-700">{scanError}</p>}
                  {!quickResults.length && !patientHits.length && !patientFileNoFromScan(quickSearch) && !scanError && <p className="px-4 py-3 text-sm font-bold text-slate-500">لا توجد نتائج مطابقة</p>}
                </div>
              )}
            </div>
            <div className="flex items-center justify-end gap-3">
              <div className="hidden items-center gap-2 whitespace-nowrap rounded-2xl bg-emerald-50 px-3.5 py-2 text-xs font-black text-emerald-700 ring-1 ring-emerald-100 lg:flex">
                <CheckCircle2 className="h-4 w-4 text-emerald-600" />
                جلسة آمنة
              </div>
              <AlertsBell auth={auth} setPage={setPage} />

              {/* قائمة المستخدم المنسدلة في أعلى الشريط على اليسار */}
              <div className="relative">
                <button
                  type="button"
                  onClick={() => setUserMenuOpen((prev) => !prev)}
                  className="flex items-center gap-2.5 rounded-2xl border border-slate-200/90 bg-white px-3.5 py-2 shadow-sm transition hover:border-sky-300 hover:bg-sky-50/50 focus:outline-none"
                  aria-expanded={userMenuOpen}
                >
                  <div className="flex h-9 w-9 items-center justify-center rounded-xl bg-gradient-to-br from-sky-500 to-cyan-600 text-white font-black text-sm shadow-sm ring-2 ring-white">
                    {auth.user.displayName ? auth.user.displayName.trim().charAt(0) : 'U'}
                  </div>
                  <div className="text-right hidden sm:block">
                    <span className="block text-sm font-black text-slate-900 leading-tight">
                      {auth.user.displayName}
                    </span>
                    <span className="block text-[11px] font-bold text-slate-400">
                      {auth.user.roles[0] || 'مستخدم النظام'}
                    </span>
                  </div>
                  <ChevronDown className={`h-4 w-4 text-slate-400 transition-transform duration-200 ${userMenuOpen ? 'rotate-180 text-sky-600' : ''}`} />
                </button>

                {userMenuOpen && (
                  <>
                    <div className="fixed inset-0 z-40" onClick={() => setUserMenuOpen(false)} />
                    <div className="absolute left-0 top-[calc(100%+8px)] z-50 w-64 overflow-hidden rounded-2xl border border-slate-200 bg-white p-2 shadow-2xl shadow-slate-900/15 animate-in fade-in slide-in-from-top-2 duration-150">
                      <div className="rounded-xl bg-slate-50 p-3 mb-1 border border-slate-100">
                        <p className="text-sm font-black text-slate-900 leading-snug">{auth.user.displayName}</p>
                        <p className="text-xs font-mono font-bold text-sky-700 mt-0.5">@{auth.user.loginName}</p>
                        <p className="text-[11px] font-bold text-slate-400 mt-1">{auth.user.roles.join('، ')}</p>
                      </div>

                      <div className="space-y-1 pt-1">
                        <button
                          type="button"
                          onClick={() => {
                            setUserMenuOpen(false)
                            setPasswordError('')
                            setPasswordSuccess('')
                            setShowPasswordModal(true)
                          }}
                          className="flex w-full items-center gap-2.5 rounded-xl px-3 py-2.5 text-right text-sm font-bold text-slate-700 hover:bg-amber-50 hover:text-amber-900 transition"
                        >
                          <div className="flex h-7 w-7 items-center justify-center rounded-lg bg-amber-100 text-amber-700">
                            <KeyRound className="h-4 w-4" />
                          </div>
                          <span>تغيير كلمة المرور</span>
                        </button>

                        <button
                          type="button"
                          onClick={() => {
                            setUserMenuOpen(false)
                            logout()
                          }}
                          className="flex w-full items-center gap-2.5 rounded-xl px-3 py-2.5 text-right text-sm font-bold text-rose-700 hover:bg-rose-50 transition"
                        >
                          <div className="flex h-7 w-7 items-center justify-center rounded-lg bg-rose-100 text-rose-700">
                            <LogOut className="h-4 w-4" />
                          </div>
                          <span>تسجيل الخروج</span>
                        </button>
                      </div>
                    </div>
                  </>
                )}
              </div>
            </div>
          </div>
        </header>
        <div className="p-4 lg:p-8">{children}</div>
      </main>
    </div>
  )
}
