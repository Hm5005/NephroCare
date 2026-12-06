import { Activity, AlertTriangle, BadgeCheck, MonitorCog } from 'lucide-react'
import { KidneyIcon } from '../components/KidneyIcon'
import type { LucideIcon } from 'lucide-react'
import { useState } from 'react'
import type { FormEvent } from 'react'
import { api, tokenKey } from '../lib/api'
import { APP_DESCRIPTION, APP_NAME } from '../lib/shared'
import type { AuthState } from '../types'

export function LoginPage({ onLogin }: { onLogin: (auth: AuthState) => void }) {
  const [loginName, setLoginName] = useState('')
  const [password, setPassword] = useState('')
  const [error, setError] = useState('')
  const [loading, setLoading] = useState(false)

  const submit = async (event: FormEvent) => {
    event.preventDefault()
    setError('')
    setLoading(true)
    try {
      const data = await api<AuthState>('/api/auth/login', {
        method: 'POST',
        body: JSON.stringify({ loginName, password }),
      })
      localStorage.setItem(tokenKey, JSON.stringify(data))
      onLogin(data)
    } catch (err) {
      setError(err instanceof Error ? err.message : 'تعذر تسجيل الدخول')
    } finally {
      setLoading(false)
    }
  }

  return (
    <main className="grid min-h-screen place-items-center bg-[radial-gradient(circle_at_top_left,#dbeafe,transparent_30%),linear-gradient(135deg,#f8fafc,#eef6ff)] px-4">
      <section className="grid w-full max-w-5xl overflow-hidden rounded-[28px] border border-white/70 bg-white/78 shadow-2xl backdrop-blur xl:grid-cols-[1.1fr_.9fr]">
        <div className="hidden min-h-[620px] bg-gradient-to-br from-sky-700 via-cyan-700 to-emerald-600 p-10 text-white xl:block">
          <div className="flex items-center gap-3">
            <div className="grid h-14 w-14 place-items-center rounded-2xl bg-white/18">
              <KidneyIcon className="h-8 w-8" />
            </div>
            <div>
              <p className="text-sm text-cyan-100">مِراس</p>
              <h1 className="text-2xl font-black">{APP_NAME}</h1>
            </div>
          </div>
          <div className="mt-24 max-w-md">
            <h2 className="text-4xl font-black leading-tight">{APP_NAME}</h2>
            <p className="mt-5 leading-8 text-cyan-50">{APP_DESCRIPTION}</p>
          </div>
          <div className="mt-16 grid grid-cols-2 gap-4">
            {([
              ['جلسات مباشرة', Activity],
              ['ملف طبي', BadgeCheck],
              ['تنبيهات', AlertTriangle],
              ['مخزون وصيدلية', MonitorCog],
            ] as Array<[string, LucideIcon]>).map(([label, Icon]) => (
              <div key={String(label)} className="rounded-2xl border border-white/15 bg-white/12 p-4">
                <Icon className="mb-3 h-6 w-6" />
                <span className="font-bold">{String(label)}</span>
              </div>
            ))}
          </div>
        </div>
        <form onSubmit={submit} className="p-8 sm:p-12">
          <div className="mb-8 flex items-center gap-3 xl:hidden">
            <div className="grid h-12 w-12 place-items-center rounded-2xl bg-sky-100 text-sky-700">
              <KidneyIcon />
            </div>
            <div>
              <p className="text-xs text-slate-500">مِراس</p>
              <h1 className="text-xl font-black">{APP_NAME}</h1>
            </div>
          </div>
          <p className="text-sm font-bold text-sky-700">تسجيل الدخول</p>
          <h2 className="mt-2 text-3xl font-black">مرحباً بك</h2>
          <p className="mt-2 text-sm leading-7 text-slate-500">استخدم حسابك للدخول إلى النظام داخل الشبكة المحلية.</p>
          {error && <div className="mt-6 rounded-2xl bg-red-50 px-4 py-3 text-sm font-bold text-red-700">{error}</div>}
          <div className="mt-8 grid gap-5">
            <label className="grid gap-2 text-sm font-bold">
              اسم المستخدم
              <input className="input" value={loginName} onChange={(e) => setLoginName(e.target.value)} autoComplete="username" />
            </label>
            <label className="grid gap-2 text-sm font-bold">
              كلمة المرور
              <input className="input" value={password} onChange={(e) => setPassword(e.target.value)} type="password" autoComplete="current-password" />
            </label>
            <button disabled={loading} className="btn-primary h-12">
              {loading ? 'جار تسجيل الدخول...' : 'دخول النظام'}
            </button>
          </div>
        </form>
      </section>
    </main>
  )
}
