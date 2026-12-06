export const tokenKey = 'nephrocare.auth'

/** An error the server explained; code (when sent) lets a screen react, e.g. ask for a reason and retry. */
export class ApiError extends Error {
  code?: string
  constructor(message: string, code?: string) {
    super(message)
    this.code = code
  }
}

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
    throw new Error('تعذر الاتصال بالخادم. تأكد من تشغيل خدمة المنظومة ومن اتصال الشبكة.')
  }
  if (response.status === 401 && token) {
    window.dispatchEvent(new Event(sessionExpiredEvent))
    throw new Error('انتهت جلسة الدخول، يرجى تسجيل الدخول من جديد.')
  }
  const contentType = response.headers.get('content-type') || ''
  const json = contentType.includes('application/json')
    ? await response.json().catch(() => ({ success: false, message: 'استجابة JSON غير صالحة من الخادم' }))
    : { success: false, message: `الخادم لم يرد بشكل صحيح (الحالة ${response.status}). تأكد من تشغيل خدمة المنظومة.` }
  if (!response.ok || json.success === false) throw new ApiError(json.message || 'تعذر تنفيذ الطلب', json.code)
  return json.data ?? json
}
