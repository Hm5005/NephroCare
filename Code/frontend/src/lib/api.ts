export const tokenKey = 'nephrocare.auth'

// Fired when the server rejects the saved token (expired after 8 hours, or the signing key changed).
// App listens for it and returns to the login screen instead of showing a confusing 401 error.
export const sessionExpiredEvent = 'nephrocare:session-expired'

export async function api<T>(path: string, options: RequestInit = {}, token?: string): Promise<T> {
  const headers = new Headers(options.headers)
  if (!(options.body instanceof FormData)) headers.set('Content-Type', 'application/json')
  if (token) headers.set('Authorization', `Bearer ${token}`)

  let response: Response
  try {
    response = await fetch(path, { ...options, headers })
  } catch {
    throw new Error('تعذر الاتصال بالخادم. تأكد أن API يعمل على المنفذ 5088.')
  }
  if (response.status === 401 && token) {
    window.dispatchEvent(new Event(sessionExpiredEvent))
    throw new Error('انتهت جلسة الدخول، يرجى تسجيل الدخول من جديد.')
  }
  const contentType = response.headers.get('content-type') || ''
  const json = contentType.includes('application/json')
    ? await response.json().catch(() => ({ success: false, message: 'استجابة JSON غير صالحة من الخادم' }))
    : { success: false, message: `الخادم لم يرجع JSON. تحقق من تشغيل API على 5088 ومن إعداد proxy. الحالة: ${response.status}` }
  if (!response.ok || json.success === false) throw new Error(json.message || 'تعذر تنفيذ الطلب')
  return json.data ?? json
}
