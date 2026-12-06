import { Plus, Save, Search, Shield, UserRound } from 'lucide-react'
import { useEffect, useState } from 'react'
import type { FormEvent } from 'react'
import { Panel } from '../components/shared'
import { api } from '../lib/api'
import { openAddition } from '../lib/navigation'
import type { AuthState, LookupItem, PermissionLookupItem, StaffDetails, StaffForm, StaffListItem, StaffLookups, UserForm, UserListItem } from '../types'

const emptyStaffForm: StaffForm = {
  staffNo: '',
  fullNameAr: '',
  dateOfBirth: '',
  nationalNo: '',
  addressText: '',
  jobTitleAr: '',
  staffAttribute: '',
  mobileNo: '',
  email: '',
  additionalNotes: '',
  hiringDate: '',
  joiningDate: '',
  practicePermitDate: '',
  staffCategoryId: 1,
  contractTypeId: 1,
  salaryTypeId: 1,
  departmentId: '',
  isActive: true,
}

const emptyUserForm: UserForm = {
  staffId: '',
  loginName: '',
  // No default password: the admin types one, and the user must replace it at first login.
  password: '',
  displayName: '',
  isActive: true,
  mustChangePassword: true,
  roleIds: [],
  permissionIds: [],
}

// view 'list': the staff/users screens (search and open). view 'form': the add/edit form, shown only in the additions screen.
export function StaffUsersPage({ auth, mode, view = 'list', editId = null }: { auth: AuthState; mode: 'staff' | 'users'; view?: 'list' | 'form'; editId?: number | null }) {
  const tab = mode
  const [lookups, setLookups] = useState<StaffLookups | null>(null)
  const [staff, setStaff] = useState<StaffListItem[]>([])
  const [users, setUsers] = useState<UserListItem[]>([])
  const [permissions, setPermissions] = useState<PermissionLookupItem[]>([])
  const [availableStaff, setAvailableStaff] = useState<LookupItem[]>([])
  const [staffSearch, setStaffSearch] = useState('')
  const [userSearch, setUserSearch] = useState('')
  const [selectedStaffId, setSelectedStaffId] = useState<number | null>(null)
  const [staffForm, setStaffForm] = useState<StaffForm>(emptyStaffForm)
  const [userForm, setUserForm] = useState<UserForm>(emptyUserForm)
  const [message, setMessage] = useState('')
  const [error, setError] = useState('')

  const canManageStaff = auth.permissions.includes('STAFF.MANAGE')
  const canManageUsers = auth.permissions.includes('SECURITY.MANAGE')

  const loadLookups = async () => {
    const data = await api<StaffLookups>('/api/staff/lookups', {}, auth.token)
    setLookups(data)
    if (data.roles.length && emptyUserForm.roleIds.length === 0) {
      setUserForm((current) => ({ ...current, roleIds: [data.roles[0].roleId] }))
    }
  }

  const loadStaff = async () => {
    const query = staffSearch ? `?search=${encodeURIComponent(staffSearch)}` : ''
    const data = await api<StaffListItem[]>(`/api/staff${query}`, {}, auth.token)
    setStaff(data)
  }

  const loadUsers = async () => {
    const query = userSearch ? `?search=${encodeURIComponent(userSearch)}` : ''
    const data = await api<UserListItem[]>(`/api/users${query}`, {}, auth.token)
    setUsers(data)
  }

  const loadPermissions = async () => {
    const data = await api<PermissionLookupItem[]>('/api/users/permissions', {}, auth.token)
    setPermissions(data)
  }

  const loadAvailableStaff = async (userId?: number) => {
    const query = userId ? `?userId=${userId}` : ''
    const data = await api<LookupItem[]>(`/api/users/available-staff${query}`, {}, auth.token)
    setAvailableStaff(data)
  }

  useEffect(() => {
    /* eslint-disable react-hooks/set-state-in-effect */
    loadLookups().catch((err) => setError(err.message))
    loadStaff().catch((err) => setError(err.message))
    loadUsers().catch((err) => setError(err.message))
    loadPermissions().catch((err) => setError(err.message))
    loadAvailableStaff().catch((err) => setError(err.message))
    /* eslint-enable react-hooks/set-state-in-effect */
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [])

  const resetStaff = () => {
    setSelectedStaffId(null)
    setStaffForm(emptyStaffForm)
    setMessage('')
    setError('')
  }

  const selectStaff = async (id: number) => {
    setMessage('')
    setError('')
    const data = await api<StaffDetails>(`/api/staff/${id}`, {}, auth.token)
    setSelectedStaffId(id)
    setStaffForm(staffDetailsToForm(data))
  }

  const submitStaff = async (event: FormEvent) => {
    event.preventDefault()
    setMessage('')
    setError('')
    try {
      const body = JSON.stringify(normalizeStaff(staffForm))
      await api<StaffDetails>(selectedStaffId ? `/api/staff/${selectedStaffId}` : '/api/staff', {
        method: selectedStaffId ? 'PUT' : 'POST',
        body,
      }, auth.token)
      setMessage('تم حفظ بيانات الموظف بنجاح')
      resetStaff()
      await loadStaff()
      await loadAvailableStaff()
    } catch (err) {
      setError(err instanceof Error ? err.message : 'تعذر حفظ الموظف')
    }
  }

  const resetUser = () => {
    setUserForm({
      ...emptyUserForm,
      roleIds: lookups?.roles[0] ? [lookups.roles[0].roleId] : [],
      permissionIds: [],
    })
    setMessage('')
    setError('')
    loadAvailableStaff().catch((err) => setError(err.message))
  }

  const editUser = (user: UserListItem) => {
    const roleIds = lookups?.roles.filter((role) => user.roles.includes(role.roleCode)).map((role) => role.roleId) ?? []
    const permissionIds = permissions.filter((permission) => user.directPermissions?.includes(permission.permissionCode)).map((permission) => permission.permissionId)
    setUserForm({
      userId: user.userId,
      staffId: user.staffId,
      loginName: user.loginName,
      password: '',
      displayName: user.displayName,
      isActive: user.isActive,
      mustChangePassword: user.mustChangePassword,
      roleIds,
      permissionIds,
    })
    setMessage('')
    setError('')
    loadAvailableStaff(user.userId).catch((err) => setError(err.message))
  }

  const submitUser = async (event: FormEvent) => {
    event.preventDefault()
    setMessage('')
    setError('')
    try {
      const body = JSON.stringify(normalizeUser(userForm))
      await api<{ userId: number }>(userForm.userId ? `/api/users/${userForm.userId}` : '/api/users', {
        method: userForm.userId ? 'PUT' : 'POST',
        body,
      }, auth.token)
      setMessage('تم حفظ المستخدم بنجاح')
      resetUser()
      await loadUsers()
      await loadAvailableStaff()
    } catch (err) {
      setError(err instanceof Error ? err.message : 'تعذر حفظ المستخدم')
    }
  }

  const toggleRole = (roleId: number) => {
    setUserForm((current) => ({
      ...current,
      roleIds: current.roleIds.includes(roleId)
        ? current.roleIds.filter((id) => id !== roleId)
        : [...current.roleIds, roleId],
    }))
  }

  const togglePermission = (permissionId: number) => {
    setUserForm((current) => ({
      ...current,
      permissionIds: current.permissionIds.includes(permissionId)
        ? current.permissionIds.filter((id) => id !== permissionId)
        : [...current.permissionIds, permissionId],
    }))
  }

  const permissionsByModule = permissions.reduce<Record<string, PermissionLookupItem[]>>((groups, permission) => {
    const moduleName = permission.moduleCode || 'GENERAL'
    groups[moduleName] = [...(groups[moduleName] ?? []), permission]
    return groups
  }, {})

  const selectedUser = users.find((user) => user.userId === userForm.userId)
  const inheritedPermissionCodes = new Set(
    selectedUser?.effectivePermissions?.filter((code) => !selectedUser.directPermissions?.includes(code)) ?? []
  )

  // In the additions screen, open the record that the view screen asked to edit.
  useEffect(() => {
    if (view !== 'form' || !editId || mode !== 'staff') return
    const timer = setTimeout(() => selectStaff(editId).catch((err) => setError(err.message)), 0)
    return () => clearTimeout(timer)
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [view, editId, mode])

  useEffect(() => {
    if (view !== 'form' || !editId || mode !== 'users' || userForm.userId === editId || !lookups || !permissions.length) return
    const user = users.find((u) => u.userId === editId)
    if (!user) return
    const timer = setTimeout(() => editUser(user), 0)
    return () => clearTimeout(timer)
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [view, editId, mode, users, lookups, permissions])

  return (
    <div className="grid gap-6">
      {(message || error) && (
        <div className={`rounded-2xl px-4 py-3 text-sm font-bold ${error ? 'bg-red-50 text-red-700' : 'bg-emerald-50 text-emerald-700'}`}>
          {error || message}
        </div>
      )}

      {tab === 'staff' ? (
        <div className={view === 'form' ? 'mx-auto grid w-full max-w-3xl gap-6' : 'grid gap-6'}>
          {view === 'list' && <Panel>
            <div className="mb-5 flex flex-col gap-4 sm:flex-row sm:items-center sm:justify-between">
              <div>
                <h2 className="text-xl font-black">قائمة الموظفين</h2>
                <p className="mt-1 text-sm text-slate-500">بحث بالاسم أو الرقم الوطني أو الهاتف.</p>
              </div>
              <button onClick={() => openAddition('staff')} className="btn-primary inline-flex items-center justify-center gap-2" disabled={!canManageStaff}>
                <Plus className="h-4 w-4" />
                موظف جديد
              </button>
            </div>
            <form onSubmit={(event) => { event.preventDefault(); loadStaff().catch((err) => setError(err.message)) }} className="mb-4 flex gap-2">
              <input className="input" value={staffSearch} onChange={(event) => setStaffSearch(event.target.value)} placeholder="ابحث عن موظف" />
              <button className="btn-secondary" type="submit"><Search className="h-5 w-5" /></button>
            </form>
            <div className="overflow-x-auto">
              <table className="w-full min-w-[760px] text-sm">
                <thead>
                  <tr className="text-right text-slate-500">
                    <th className="p-3">الاسم</th>
                    <th className="p-3">التصنيف</th>
                    <th className="p-3">الوظيفة</th>
                    <th className="p-3">الهاتف</th>
                    <th className="p-3">مستخدم</th>
                    <th className="p-3">الحالة</th>
                  </tr>
                </thead>
                <tbody>
                  {staff.map((item) => (
                    <tr key={item.staffId} onClick={() => openAddition('staff', item.staffId)} className="cursor-pointer border-t border-slate-100 hover:bg-sky-50/60">
                      <td className="p-3 font-black">{item.fullNameAr}</td>
                      <td className="p-3">{item.staffCategoryNameAr}</td>
                      <td className="p-3">{item.jobTitleAr || '-'}</td>
                      <td className="p-3">{item.mobileNo || '-'}</td>
                      <td className="p-3">{item.hasUser ? 'مرتبط' : 'غير مرتبط'}</td>
                      <td className="p-3">{item.isActive ? 'نشط' : 'متوقف'}</td>
                    </tr>
                  ))}
                </tbody>
              </table>
            </div>
          </Panel>}

          {view === 'form' && <Panel>
            <div className="mb-5 flex items-center justify-between">
              <div>
                <h2 className="text-xl font-black">{selectedStaffId ? 'تعديل موظف' : 'إضافة موظف'}</h2>
                <p className="mt-1 text-sm text-slate-500">كل مستخدم يجب أن يرتبط بسجل موظف.</p>
              </div>
              <UserRound className="text-sky-600" />
            </div>
            <form onSubmit={submitStaff} className="grid gap-4">
              <input className="input" value={staffForm.fullNameAr} onChange={(event) => setStaffForm({ ...staffForm, fullNameAr: event.target.value })} placeholder="الاسم الرباعي" disabled={!canManageStaff} />
              <div className="grid gap-3 sm:grid-cols-2">
                <input className="input" value={staffForm.nationalNo} onChange={(event) => setStaffForm({ ...staffForm, nationalNo: event.target.value })} placeholder="الرقم الوطني" disabled={!canManageStaff} />
                <input className="input" value={staffForm.mobileNo} onChange={(event) => setStaffForm({ ...staffForm, mobileNo: event.target.value })} placeholder="رقم الهاتف" disabled={!canManageStaff} />
              </div>
              <div className="grid gap-3 sm:grid-cols-2">
                <select className="input" value={staffForm.staffCategoryId} onChange={(event) => setStaffForm({ ...staffForm, staffCategoryId: Number(event.target.value) })} disabled={!canManageStaff}>
                  {lookups?.staffCategories.map((item) => <option key={item.id} value={item.id}>{item.name}</option>)}
                </select>
                <input className="input" value={staffForm.jobTitleAr} onChange={(event) => setStaffForm({ ...staffForm, jobTitleAr: event.target.value })} placeholder="الوظيفة" disabled={!canManageStaff} />
              </div>
              <div className="grid gap-3 sm:grid-cols-2">
                <input className="input" type="date" value={staffForm.dateOfBirth} onChange={(event) => setStaffForm({ ...staffForm, dateOfBirth: event.target.value })} disabled={!canManageStaff} />
                <input className="input" type="date" value={staffForm.joiningDate} onChange={(event) => setStaffForm({ ...staffForm, joiningDate: event.target.value })} disabled={!canManageStaff} />
              </div>
              <div className="grid gap-3 sm:grid-cols-2">
                <select className="input" value={staffForm.contractTypeId} onChange={(event) => setStaffForm({ ...staffForm, contractTypeId: Number(event.target.value) })} disabled={!canManageStaff}>
                  {lookups?.contractTypes.map((item) => <option key={item.id} value={item.id}>{item.name}</option>)}
                </select>
                <select className="input" value={staffForm.salaryTypeId} onChange={(event) => setStaffForm({ ...staffForm, salaryTypeId: Number(event.target.value) })} disabled={!canManageStaff}>
                  {lookups?.salaryTypes.map((item) => <option key={item.id} value={item.id}>{item.name}</option>)}
                </select>
              </div>
              <textarea className="input min-h-24" value={staffForm.addressText} onChange={(event) => setStaffForm({ ...staffForm, addressText: event.target.value })} placeholder="العنوان" disabled={!canManageStaff} />
              <textarea className="input min-h-24" value={staffForm.additionalNotes} onChange={(event) => setStaffForm({ ...staffForm, additionalNotes: event.target.value })} placeholder="ملاحظات إضافية" disabled={!canManageStaff} />
              <label className="flex items-center gap-2 text-sm font-bold text-slate-600">
                <input type="checkbox" checked={staffForm.isActive} onChange={(event) => setStaffForm({ ...staffForm, isActive: event.target.checked })} disabled={!canManageStaff} />
                موظف نشط
              </label>
              <button className="btn-primary inline-flex items-center justify-center gap-2" disabled={!canManageStaff}>
                <Save className="h-4 w-4" />
                حفظ الموظف
              </button>
            </form>
          </Panel>}
        </div>
      ) : (
        <div className={view === 'form' ? 'mx-auto grid w-full max-w-3xl gap-6' : 'grid gap-6'}>
          {view === 'list' && <Panel>
            <div className="mb-5 flex flex-col gap-4 sm:flex-row sm:items-center sm:justify-between">
              <div>
                <h2 className="text-xl font-black">مستخدمي النظام</h2>
                <p className="mt-1 text-sm text-slate-500">كل مستخدم مرتبط بموظف وصلاحيات مختصرة.</p>
              </div>
              <button onClick={() => openAddition('user')} className="btn-primary inline-flex items-center justify-center gap-2" disabled={!canManageUsers}>
                <Plus className="h-4 w-4" />
                مستخدم جديد
              </button>
            </div>
            <form onSubmit={(event) => { event.preventDefault(); loadUsers().catch((err) => setError(err.message)) }} className="mb-4 flex gap-2">
              <input className="input" value={userSearch} onChange={(event) => setUserSearch(event.target.value)} placeholder="ابحث عن مستخدم" />
              <button className="btn-secondary" type="submit"><Search className="h-5 w-5" /></button>
            </form>
            <div className="grid gap-3">
              {users.map((user) => (
                <button key={user.userId} onClick={() => openAddition('user', user.userId)} className="rounded-2xl border border-slate-100 bg-slate-50 p-4 text-right transition hover:border-sky-200 hover:bg-sky-50">
                  <div className="flex items-center justify-between gap-3">
                    <b>{user.displayName}</b>
                    <span className={`rounded-full px-3 py-1 text-xs font-bold ${user.isActive ? 'bg-emerald-100 text-emerald-700' : 'bg-slate-200 text-slate-600'}`}>
                      {user.isActive ? 'نشط' : 'متوقف'}
                    </span>
                  </div>
                  <p className="mt-1 text-sm text-slate-500">{user.loginName} - {user.staffName}</p>
                  <p className="mt-2 text-xs font-bold text-sky-700">{user.roles.join('، ')}</p>
                </button>
              ))}
            </div>
          </Panel>}

          {view === 'form' && <Panel>
            <div className="mb-5 flex items-center justify-between">
              <div>
                <h2 className="text-xl font-black">{userForm.userId ? 'تعديل مستخدم' : 'إضافة مستخدم'}</h2>
                <p className="mt-1 text-sm text-slate-500">كلمة مرور أولية مطلوبة للمستخدم الجديد (6 أحرف على الأقل)، ويفضل إلزامه بتغييرها عند أول دخول.</p>
              </div>
              <Shield className="text-sky-600" />
            </div>
            <form onSubmit={submitUser} className="grid gap-4">
              <select className="input" value={userForm.staffId} onChange={(event) => setUserForm({ ...userForm, staffId: Number(event.target.value) || '' })} disabled={!canManageUsers}>
                <option value="">اختر الموظف</option>
                {availableStaff.map((item) => <option key={item.id} value={item.id}>{item.name}</option>)}
              </select>
              <input className="input" value={userForm.loginName} onChange={(event) => setUserForm({ ...userForm, loginName: event.target.value })} placeholder="اسم الدخول" disabled={!canManageUsers} />
              <input className="input" value={userForm.displayName} onChange={(event) => setUserForm({ ...userForm, displayName: event.target.value })} placeholder="اسم العرض" disabled={!canManageUsers} />
              <input className="input" type="password" value={userForm.password} onChange={(event) => setUserForm({ ...userForm, password: event.target.value })} placeholder={userForm.userId ? 'اتركها فارغة إذا لا تريد تغييرها' : 'كلمة المرور'} disabled={!canManageUsers} />
              <div className="rounded-2xl border border-slate-100 bg-slate-50 p-4">
                <p className="mb-3 text-sm font-black">الدور</p>
                <div className="grid gap-2 sm:grid-cols-2">
                  {lookups?.roles.map((role) => (
                    <label key={role.roleId} className="flex items-center gap-2 text-sm font-bold text-slate-600">
                      <input type="checkbox" checked={userForm.roleIds.includes(role.roleId)} onChange={() => toggleRole(role.roleId)} disabled={!canManageUsers} />
                      {role.roleNameAr}
                    </label>
                  ))}
                </div>
              </div>
              <div className="rounded-2xl border border-slate-100 bg-slate-50 p-4">
                <div className="mb-3 flex items-center justify-between gap-3">
                  <p className="text-sm font-black">كل صلاحيات النظام</p>
                  <span className="rounded-full bg-sky-100 px-3 py-1 text-xs font-black text-sky-700">{permissions.length}</span>
                </div>
                <p className="mb-3 text-xs font-bold text-slate-500">اختر الصلاحيات المباشرة لهذا المستخدم. الصلاحيات القادمة من الدور تظهر كموروثة.</p>
                <div className="max-h-[360px] space-y-4 overflow-auto pr-1">
                  {Object.entries(permissionsByModule).map(([moduleName, items]) => (
                    <div key={moduleName} className="rounded-xl bg-white p-3">
                      <p className="mb-2 text-xs font-black text-sky-700">{moduleName}</p>
                      <div className="grid gap-2">
                        {items.map((permission) => (
                          <label key={permission.permissionId} className="flex items-start gap-2 text-xs font-bold text-slate-600">
                            <input
                              className="mt-1"
                              type="checkbox"
                              checked={userForm.permissionIds.includes(permission.permissionId)}
                              onChange={() => togglePermission(permission.permissionId)}
                              disabled={!canManageUsers}
                            />
                            <span>
                              <span className="block">{permission.permissionNameAr || permission.permissionCode}</span>
                              <span className="text-[11px] text-slate-400">{permission.permissionCode}</span>
                              {inheritedPermissionCodes.has(permission.permissionCode) && <span className="ms-2 rounded-full bg-emerald-50 px-2 py-0.5 text-[10px] text-emerald-700">موروثة من الدور</span>}
                            </span>
                          </label>
                        ))}
                      </div>
                    </div>
                  ))}
                </div>
              </div>
              <div className="grid gap-2 text-sm font-bold text-slate-600">
                <label className="flex items-center gap-2">
                  <input type="checkbox" checked={userForm.isActive} onChange={(event) => setUserForm({ ...userForm, isActive: event.target.checked })} disabled={!canManageUsers} />
                  مستخدم نشط
                </label>
                <label className="flex items-center gap-2">
                  <input type="checkbox" checked={userForm.mustChangePassword} onChange={(event) => setUserForm({ ...userForm, mustChangePassword: event.target.checked })} disabled={!canManageUsers} />
                  تغيير كلمة المرور عند الدخول القادم
                </label>
              </div>
              <button className="btn-primary inline-flex items-center justify-center gap-2" disabled={!canManageUsers}>
                <Save className="h-4 w-4" />
                حفظ المستخدم
              </button>
            </form>
          </Panel>}
        </div>
      )}
    </div>
  )
}

function staffDetailsToForm(staff: StaffDetails): StaffForm {
  return {
    staffNo: staff.staffNo ?? '',
    fullNameAr: staff.fullNameAr,
    dateOfBirth: toDateInput(staff.dateOfBirth),
    nationalNo: staff.nationalNo ?? '',
    addressText: staff.addressText ?? '',
    jobTitleAr: staff.jobTitleAr ?? '',
    staffAttribute: staff.staffAttribute ?? '',
    mobileNo: staff.mobileNo ?? '',
    email: staff.email ?? '',
    additionalNotes: staff.additionalNotes ?? '',
    hiringDate: toDateInput(staff.hiringDate),
    joiningDate: toDateInput(staff.joiningDate),
    practicePermitDate: toDateInput(staff.practicePermitDate),
    staffCategoryId: staff.staffCategoryId,
    contractTypeId: staff.contractTypeId,
    salaryTypeId: staff.salaryTypeId,
    departmentId: staff.departmentId ?? '',
    isActive: staff.isActive,
  }
}

function normalizeStaff(form: StaffForm) {
  return {
    ...form,
    staffNo: form.staffNo || null,
    dateOfBirth: form.dateOfBirth || null,
    nationalNo: form.nationalNo || null,
    addressText: form.addressText || null,
    jobTitleAr: form.jobTitleAr || null,
    staffAttribute: form.staffAttribute || null,
    mobileNo: form.mobileNo || null,
    email: form.email || null,
    additionalNotes: form.additionalNotes || null,
    hiringDate: form.hiringDate || null,
    joiningDate: form.joiningDate || null,
    practicePermitDate: form.practicePermitDate || null,
    departmentId: form.departmentId || null,
  }
}

function normalizeUser(form: UserForm) {
  return {
    staffId: form.staffId || 0,
    loginName: form.loginName,
    password: form.password || null,
    displayName: form.displayName || null,
    isActive: form.isActive,
    mustChangePassword: form.mustChangePassword,
    roleIds: form.roleIds,
    permissionIds: form.permissionIds,
  }
}

function toDateInput(value?: string) {
  return value ? value.slice(0, 10) : ''
}
