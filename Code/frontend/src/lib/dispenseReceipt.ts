import { api } from './api'
import { escapeHtml } from './shared'
import type { ApiRow } from '../types'

// Printable receipt of one pharmacy dispense (direct, or from an electronic prescription).

function receiptHtml(header: ApiRow, items: ApiRow[]) {
  const rows = items.map((item, index) => `
    <tr>
      <td>${index + 1}</td>
      <td><b>${escapeHtml(item.itemNameAr ?? '-')}</b></td>
      <td>${escapeHtml(item.doseText ?? '-')}</td>
      <td><b>${escapeHtml(item.quantity ?? 0)}</b> ${escapeHtml(item.unitNameAr ?? '')}</td>
      <td>${escapeHtml(item.batchNo ?? '-')}</td>
      <td>${escapeHtml(item.expiryDate ? String(item.expiryDate).slice(0, 10) : '-')}</td>
    </tr>`).join('')
  return `<!doctype html><html lang="ar" dir="rtl"><head><meta charset="utf-8" />
<title>صرف من الصيدلية ${escapeHtml(header.issueVoucherNo ?? '')}</title>
<style>
  @page { size: A5 portrait; margin: 10mm; }
  body { font-family: Tahoma, Arial, sans-serif; color: #0f172a; font-size: 13px; margin: 0; }
  .no-print { text-align: center; padding: 10px; background: #f1f5f9; }
  .no-print button { padding: 8px 20px; font-weight: bold; border: 0; border-radius: 8px; background: #0284c7; color: #fff; cursor: pointer; }
  h1 { color: #0369a1; font-size: 18px; margin: 12px 0; }
  .grid { display: grid; grid-template-columns: repeat(2, 1fr); gap: 8px; background: #f8fafc; border: 1px solid #e2e8f0; border-radius: 10px; padding: 10px; }
  .grid span { display: block; font-size: 11px; color: #64748b; }
  table { width: 100%; border-collapse: collapse; margin-top: 14px; }
  th { background: #e0f2fe; color: #0369a1; }
  th, td { border: 1px solid #cbd5e1; padding: 6px; text-align: right; }
  .sign { display: grid; grid-template-columns: 1fr 1fr; gap: 40px; margin-top: 36px; }
  .sign div { border-top: 1px solid #94a3b8; padding-top: 6px; text-align: center; }
  @media print { .no-print { display: none; } }
</style></head><body>
<div class="no-print"><button onclick="window.print()">طباعة</button></div>
<h1>إيصال صرف دواء من الصيدلية</h1>
<div class="grid">
  <div><span>رقم السند</span><b>${escapeHtml(header.issueVoucherNo ?? '-')}</b></div>
  <div><span>التاريخ</span><b>${escapeHtml(String(header.issueDate ?? '').slice(0, 16).replace('T', ' '))}</b></div>
  <div><span>المريض</span><b>${escapeHtml(header.patientName ?? '-')}</b></div>
  <div><span>رقم الملف</span><b>${escapeHtml(header.medicalRecordNo ?? '-')}</b></div>
  <div><span>الطبيب الواصف</span><b>${escapeHtml(header.doctorName ?? '-')}</b></div>
  <div><span>رقم الوصفة</span><b>${escapeHtml(header.prescriptionRef ?? '-')}</b></div>
  <div><span>المستلم</span><b>${escapeHtml(header.receivedByName ?? '-')}${header.receiverRelationship ? ' (' + escapeHtml(header.receiverRelationship) + ')' : ''}</b></div>
  <div><span>الصيدلي</span><b>${escapeHtml(header.dispensedBy ?? '-')}</b></div>
</div>
<table><thead><tr><th>#</th><th>الدواء</th><th>الجرعة</th><th>الكمية</th><th>التشغيلة</th><th>الصلاحية</th></tr></thead>
<tbody>${rows || '<tr><td colspan="6" style="text-align:center">لا توجد أصناف</td></tr>'}</tbody></table>
<div class="sign"><div>توقيع الصيدلي</div><div>توقيع المستلم</div></div>
</body></html>`
}

/** Opens the printable receipt of one pharmacy dispense (direct or from an electronic prescription). */
export async function openDispenseReceipt(token: string, id: number) {
  // Open the window first, inside the click, so the browser does not block it as a popup.
  const popup = window.open('', '_blank', 'width=800,height=800')
  if (!popup) throw new Error('تعذر فتح نافذة الطباعة. يرجى السماح بالنوافذ المنبثقة.')
  try {
    const data = await api<{ header: ApiRow; items: ApiRow[] }>(`/api/pharmacy/dispenses/${id}`, {}, token)
    popup.document.open()
    popup.document.write(receiptHtml(data.header, data.items))
    popup.document.close()
    popup.focus()
  } catch (err) {
    popup.close()
    throw err
  }
}

