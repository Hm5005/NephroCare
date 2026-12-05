import type { ApiRow, AuthState } from '../types'

export const APP_NAME = 'منصة مِراس لإدارة مراكز غسيل الكلى'

export const APP_DESCRIPTION = 'مِراس هي منصة وطنية متخصصة لإدارة مراكز الغسيل الكلوي والرعاية الكلوية المتكاملة، تجمع جميع عناصر العملية العلاجية في منظومة موحدة تربط الكوادر الطبية والفنية والإدارية، وتوفر إدارة دقيقة للمرضى والجلسات والتحاليل والأدوية والملف الطبي الإلكتروني، بما يسهم في رفع كفاءة الخدمات الصحية وتحسين جودة الرعاية وتعزيز سلامة المرضى واستمرارية المتابعة العلاجية.'

export function escapeHtml(value?: unknown) {
  return String(value ?? '')
    .replaceAll('&', '&amp;')
    .replaceAll('<', '&lt;')
    .replaceAll('>', '&gt;')
    .replaceAll('"', '&quot;')
    .replaceAll("'", '&#039;')
}

export async function openAuthorizedDocument(auth: AuthState, path: string, filename?: string) {
  const response = await fetch(path, { headers: { Authorization: `Bearer ${auth.token}` } })
  if (!response.ok) {
    const body = await response.json().catch(() => null) as { message?: string } | null
    throw new Error(body?.message || 'تعذر فتح التقرير الرسمي')
  }
  const blob = await response.blob()
  const url = URL.createObjectURL(blob)
  const popup = window.open(url, '_blank', 'width=1100,height=800')
  if (!popup && filename) {
    const link = document.createElement('a')
    link.href = url
    link.download = filename
    link.click()
  }
}

/** Downloads a file (Excel...) from an authorized API path straight to the user's downloads folder. */
export async function downloadAuthorizedFile(auth: AuthState, path: string, fallbackName: string) {
  const response = await fetch(path, { headers: { Authorization: `Bearer ${auth.token}` } })
  if (!response.ok) {
    const body = await response.json().catch(() => null) as { message?: string } | null
    throw new Error(body?.message || 'تعذر تنزيل الملف')
  }
  const disposition = response.headers.get('Content-Disposition') ?? ''
  const match = /filename\*=UTF-8''([^;]+)|filename="?([^";]+)"?/i.exec(disposition)
  const name = match ? decodeURIComponent(match[1] ?? match[2]) : fallbackName
  const url = URL.createObjectURL(await response.blob())
  const link = document.createElement('a')
  link.href = url
  link.download = name
  document.body.appendChild(link)
  link.click()
  link.remove()
  window.setTimeout(() => URL.revokeObjectURL(url), 10000)
}

export function formatCell(value: string | number | boolean | null | undefined) {
  if (value === null || value === undefined || value === '') return '-'
  if (typeof value === 'boolean') return value ? 'نعم' : 'لا'
  return String(value).replace('T', ' ').slice(0, 80)
}

export function todayInput() {
  const date = new Date()
  const offset = date.getTimezoneOffset()
  return new Date(date.getTime() - offset * 60 * 1000).toISOString().slice(0, 10)
}

export function rowText(row: ApiRow, ...keys: string[]) {
  for (const key of keys) {
    const value = row[key]
    if (value !== undefined && value !== null && value !== '') return String(value)
  }
  return ''
}

export function rowNumber(row: ApiRow, ...keys: string[]) {
  const text = rowText(row, ...keys)
  const value = Number(text)
  return Number.isFinite(value) && value > 0 ? value : 0
}
