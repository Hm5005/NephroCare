import { escapeHtml } from './shared'
import type { ApiRow } from '../types'

// Print and Excel for any on-screen list: the same columns the user sees, in Arabic, right to left.

export type ExportColumn = { key: string; label: string; format?: (row: ApiRow) => string }

const cell = (row: ApiRow, column: ExportColumn) => column.format ? column.format(row) : String(row[column.key] ?? '')

export function printTable(title: string, columns: ExportColumn[], rows: ApiRow[], subtitle = '') {
  const popup = window.open('', '_blank', 'width=1100,height=800')
  if (!popup) throw new Error('تعذر فتح نافذة الطباعة. يرجى السماح بالنوافذ المنبثقة.')
  const head = columns.map((c) => `<th>${escapeHtml(c.label)}</th>`).join('')
  const body = rows.map((row, index) => `<tr><td>${index + 1}</td>${columns.map((c) => `<td>${escapeHtml(cell(row, c))}</td>`).join('')}</tr>`).join('')
  popup.document.open()
  popup.document.write(`<!doctype html><html lang="ar" dir="rtl"><head><meta charset="utf-8" /><title>${escapeHtml(title)}</title>
<style>
  @page { size: A4 landscape; margin: 10mm; }
  body { font-family: Tahoma, Arial, sans-serif; font-size: 12px; color: #0f172a; margin: 0; }
  .no-print { text-align: center; padding: 10px; background: #f1f5f9; }
  .no-print button { padding: 8px 20px; font-weight: bold; border: 0; border-radius: 8px; background: #0284c7; color: #fff; cursor: pointer; }
  h1 { font-size: 18px; color: #0369a1; margin: 10px 0 2px; }
  p { margin: 0 0 10px; color: #64748b; }
  table { width: 100%; border-collapse: collapse; }
  th { background: #e0f2fe; color: #0369a1; }
  th, td { border: 1px solid #cbd5e1; padding: 6px; text-align: right; }
  @media print { .no-print { display: none; } }
</style></head><body>
<div class="no-print"><button onclick="window.print()">طباعة</button></div>
<h1>${escapeHtml(title)}</h1><p>${escapeHtml(subtitle)} — ${new Date().toLocaleString('ar-LY')} — ${rows.length} سطر</p>
<table><thead><tr><th>#</th>${head}</tr></thead><tbody>${body || `<tr><td colspan="${columns.length + 1}" style="text-align:center">لا توجد بيانات</td></tr>`}</tbody></table>
</body></html>`)
  popup.document.close()
  popup.focus()
}

/** Excel file (CSV, UTF-8 with BOM so Excel shows Arabic correctly). */
export function downloadExcel(fileName: string, columns: ExportColumn[], rows: ApiRow[]) {
  const quote = (value: string) => `"${value.replace(/"/g, '""')}"`
  const lines = [columns.map((c) => quote(c.label)).join(','), ...rows.map((row) => columns.map((c) => quote(cell(row, c))).join(','))]
  const blob = new Blob(['﻿' + lines.join('\r\n')], { type: 'text/csv;charset=utf-8' })
  const url = URL.createObjectURL(blob)
  const link = document.createElement('a')
  link.href = url
  link.download = fileName.endsWith('.csv') ? fileName : `${fileName}.csv`
  document.body.appendChild(link)
  link.click()
  link.remove()
  URL.revokeObjectURL(url)
}
