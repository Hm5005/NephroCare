import { CheckCircle2, Edit3, Plus, Printer, Trash2, Zap } from 'lucide-react'
import { useEffect, useState } from 'react'
import { Panel, SectionRows } from '../components/shared'
import { api } from '../lib/api'
import { escapeHtml } from '../lib/shared'
import type { ApiRow, AuthState, DashboardDrilldown, OperationsLookups, StoreItemFilters, StoreItemForm } from '../types'
import { patientFileNoFromScan } from '../lib/scan'
import { askConfirm, askReason } from '../lib/dialogs'

async function printPurchaseReceipt(auth: AuthState, receiptId: number) {
  const result = await api<{ header: ApiRow; items: ApiRow[] }>('/api/inventory/receipts/' + receiptId, {}, auth.token)
  const popup = window.open('', '_blank', 'width=1000,height=800')
  if (!popup) throw new Error('تعذر فتح نافذة الطباعة. يرجى السماح بالنوافذ المنبثقة.')
  popup.document.open()
  popup.document.write(buildPurchaseReceiptPrintHtml(result))
  popup.document.close()
  popup.focus()
}

async function printIssueVoucher(auth: AuthState, issueId: number) {
  const result = await api<{ header: ApiRow; items: ApiRow[] }>('/api/inventory/issues/' + issueId, {}, auth.token)
  const popup = window.open('', '_blank', 'width=1000,height=800')
  if (!popup) throw new Error('تعذر فتح نافذة الطباعة. يرجى السماح بالنوافذ المنبثقة.')
  popup.document.open()
  popup.document.write(buildIssueVoucherPrintHtml(result))
  popup.document.close()
  popup.focus()
}

function buildPurchaseReceiptPrintHtml(data: { header: ApiRow; items: ApiRow[] }) {
  const h = data.header
  const receiptNo = String(h.receiptNo ?? h.purchaseReceiptID ?? '-')
  const supplierName = String(h.supplierNameAr ?? 'مورد عام')
  const locationName = String(h.locationNameAr ?? 'المخزن الرئيسي')
  const receiptDate = h.receiptDate ? new Date(String(h.receiptDate)).toLocaleDateString('ar-LY') : '-'
  const invoiceNo = String(h.invoiceNo || '-')
  const receivedBy = String(h.receivedBy || '-')
  const approvedBy = String(h.approvedBy || '-')
  const notes = String(h.notes || '-')
  const totalCost = Number(h.totalCost ?? 0).toLocaleString('ar-LY', { minimumFractionDigits: 2 })

  const itemRows = data.items.map((item, idx) => `
    <tr>
      <td style="text-align:center;">${idx + 1}</td>
      <td style="text-align:center;"><b>${escapeHtml(item.itemCode || '-')}</b></td>
      <td><b>${escapeHtml(item.itemNameAr || '-')}</b></td>
      <td style="text-align:center;">${escapeHtml(item.unitNameAr || 'وحدة')}</td>
      <td style="text-align:center;"><b>${escapeHtml(item.quantity || 0)}</b></td>
      <td style="text-align:center;">${escapeHtml(item.batchNo || '-')}</td>
      <td style="text-align:center;">${escapeHtml(item.expiryDate ? String(item.expiryDate).slice(0, 10) : '-')}</td>
      <td style="text-align:left;">${Number(item.unitCost || 0).toFixed(2)}</td>
      <td style="text-align:left;"><b>${Number(item.lineTotal || 0).toFixed(2)}</b></td>
    </tr>
  `).join('')

  return `<!doctype html>
<html lang="ar" dir="rtl">
<head>
  <meta charset="utf-8" />
  <title>إذن استلام وتوريد مخزني - ${escapeHtml(receiptNo)}</title>
  <style>
    @page { size: A4 portrait; margin: 12mm; }
    * { box-sizing: border-box; }
    body { font-family: Tahoma, Arial, sans-serif; color: #0f172a; margin: 0; background: #fff; font-size: 13px; }
    .no-print { position: sticky; top: 0; background: #f1f5f9; padding: 10px; display: flex; justify-content: center; gap: 10px; border-bottom: 1px solid #cbd5e1; }
    .btn { padding: 8px 20px; font-weight: bold; border-radius: 8px; cursor: pointer; border: 0; }
    .btn-print { background: #0284c7; color: #fff; }
    .header-box { border-bottom: 2px solid #0284c7; padding-bottom: 12px; margin-bottom: 16px; display: flex; justify-content: space-between; align-items: center; }
    .title { color: #0369a1; font-size: 20px; font-weight: 900; margin: 0; }
    .info-grid { display: grid; grid-template-columns: repeat(3, 1fr); gap: 10px; margin-bottom: 16px; background: #f8fafc; border: 1px solid #e2e8f0; border-radius: 10px; padding: 12px; }
    .info-item span { display: block; font-size: 11px; color: #64748b; font-weight: bold; }
    .info-item b { font-size: 13px; color: #0f172a; }
    table { width: 100%; border-collapse: collapse; margin-top: 10px; }
    th { background: #e0f2fe; color: #0369a1; border: 1px solid #cbd5e1; padding: 8px; font-size: 12px; }
    td { border: 1px solid #cbd5e1; padding: 8px; font-size: 12px; }
    .total-box { margin-top: 16px; display: flex; justify-content: flex-end; }
    .total-card { background: #f0fdf4; border: 1px solid #86efac; border-radius: 8px; padding: 10px 20px; text-align: left; }
    .total-card span { font-size: 12px; color: #166534; font-weight: bold; }
    .total-card b { font-size: 18px; color: #15803d; }
    .signatures { display: grid; grid-template-columns: repeat(4, 1fr); gap: 12px; margin-top: 40px; text-align: center; page-break-inside: avoid; }
    .sig-col { border-top: 1px dashed #94a3b8; padding-top: 8px; font-size: 12px; font-weight: bold; }
    @media print { .no-print { display: none !important; } body { padding: 0; } }
  </style>
</head>
<body>
  <div class="no-print">
    <button class="btn btn-print" onclick="window.print()">🖨️ طباعة إذن التوريد</button>
    <button class="btn" onclick="window.close()">إغلاق</button>
  </div>
  <div style="padding: 20px;">
    <div class="header-box">
      <div>
        <p style="margin: 0; color: #64748b; font-weight: bold; font-size: 12px;">منظومة كير للكلى - إدارة المخازن والصيدلية</p>
        <h1 class="title">إذن استلام وتوريد مخزني</h1>
      </div>
      <div style="text-align: left;">
        <p style="margin: 0; font-size: 14px; font-weight: bold; color: #0284c7;">رقم الإذن: ${escapeHtml(receiptNo)}</p>
        <p style="margin: 4px 0 0; font-size: 12px; color: #64748b;">تاريخ التوريد: ${escapeHtml(receiptDate)}</p>
      </div>
    </div>

    <div class="info-grid">
      <div class="info-item"><span>المورد:</span><b>${escapeHtml(supplierName)}</b></div>
      <div class="info-item"><span>المستودع المستلم:</span><b>${escapeHtml(locationName)}</b></div>
      <div class="info-item"><span>رقم فاتورة المورد:</span><b>${escapeHtml(invoiceNo)}</b></div>
      <div class="info-item"><span>المستلم:</span><b>${escapeHtml(receivedBy)}</b></div>
      <div class="info-item"><span>المعتمد:</span><b>${escapeHtml(approvedBy)}</b></div>
      <div class="info-item"><span>ملاحظات:</span><b>${escapeHtml(notes)}</b></div>
    </div>

    <table>
      <thead>
        <tr>
          <th style="width: 40px;">#</th>
          <th>كود الصنف</th>
          <th>اسم الصنف والمواصفات</th>
          <th>الوحدة</th>
          <th>الكمية</th>
          <th>رقم التشغيلة (Batch)</th>
          <th>تاريخ الصلاحية</th>
          <th>سعر الوحدة</th>
          <th>الإجمالي</th>
        </tr>
      </thead>
      <tbody>
        ${itemRows}
      </tbody>
    </table>

    <div class="total-box">
      <div class="total-card">
        <span>إجمالي الفاتورة:</span>
        <br />
        <b>${totalCost} د.ل</b>
      </div>
    </div>

    <div class="signatures">
      <div class="sig-col">أمين المستودع<br/><br/>...................</div>
      <div class="sig-col">لجنة الفحص والاستلام<br/><br/>...................</div>
      <div class="sig-col">مسؤول المشتريات<br/><br/>...................</div>
      <div class="sig-col">مندوب الشركة الموردة<br/><br/>...................</div>
    </div>
  </div>
</body>
</html>`
}

function buildIssueVoucherPrintHtml(data: { header: ApiRow; items: ApiRow[] }) {
  const h = data.header
  const voucherNo = String(h.issueVoucherNo ?? h.issueVoucherID ?? '-')
  const patientName = String(h.patientName || 'صرف عام / بدون مريض')
  const fileNo = String(h.medicalRecordNo || '-')
  const locationName = String(h.locationNameAr ?? 'المخزن الرئيسي')
  const sessionNo = String(h.sessionNo ? `جلسة #${h.sessionNo}` : '-')
  const doctorName = String(h.doctorName || '-')
  const issueDate = h.issueDate ? new Date(String(h.issueDate)).toLocaleDateString('ar-LY') : '-'
  const issuedBy = String(h.issuedBy || '-')
  const approvedBy = String(h.approvedBy || '-')
  const notes = String(h.notes || '-')
  const totalCost = Number(data.items.reduce((acc, it) => acc + Number(it.lineTotal || 0), 0)).toLocaleString('ar-LY', { minimumFractionDigits: 2 })

  const itemRows = data.items.map((item, idx) => `
    <tr>
      <td style="text-align:center;">${idx + 1}</td>
      <td style="text-align:center;"><b>${escapeHtml(item.itemCode || '-')}</b></td>
      <td><b>${escapeHtml(item.itemNameAr || '-')}</b></td>
      <td style="text-align:center;">${escapeHtml(item.unitNameAr || 'وحدة')}</td>
      <td style="text-align:center;"><b>${escapeHtml(item.quantity || 0)}</b></td>
      <td style="text-align:center;">${escapeHtml(item.doseText || '-')}</td>
      <td style="text-align:center;">${escapeHtml(item.batchNo || '-')}</td>
      <td style="text-align:center;">${escapeHtml(item.expiryDate ? String(item.expiryDate).slice(0, 10) : '-')}</td>
      <td style="text-align:left;">${Number(item.unitCost || 0).toFixed(2)}</td>
      <td style="text-align:left;"><b>${Number(item.lineTotal || 0).toFixed(2)}</b></td>
    </tr>
  `).join('')

  return `<!doctype html>
<html lang="ar" dir="rtl">
<head>
  <meta charset="utf-8" />
  <title>إذن صرف مستلزمات طبية - ${escapeHtml(voucherNo)}</title>
  <style>
    @page { size: A4 portrait; margin: 12mm; }
    * { box-sizing: border-box; }
    body { font-family: Tahoma, Arial, sans-serif; color: #0f172a; margin: 0; background: #fff; font-size: 13px; }
    .no-print { position: sticky; top: 0; background: #f1f5f9; padding: 10px; display: flex; justify-content: center; gap: 10px; border-bottom: 1px solid #cbd5e1; }
    .btn { padding: 8px 20px; font-weight: bold; border-radius: 8px; cursor: pointer; border: 0; }
    .btn-print { background: #0284c7; color: #fff; }
    .header-box { border-bottom: 2px solid #0284c7; padding-bottom: 12px; margin-bottom: 16px; display: flex; justify-content: space-between; align-items: center; }
    .title { color: #0369a1; font-size: 20px; font-weight: 900; margin: 0; }
    .info-grid { display: grid; grid-template-columns: repeat(3, 1fr); gap: 10px; margin-bottom: 16px; background: #f8fafc; border: 1px solid #e2e8f0; border-radius: 10px; padding: 12px; }
    .info-item span { display: block; font-size: 11px; color: #64748b; font-weight: bold; }
    .info-item b { font-size: 13px; color: #0f172a; }
    table { width: 100%; border-collapse: collapse; margin-top: 10px; }
    th { background: #e0f2fe; color: #0369a1; border: 1px solid #cbd5e1; padding: 8px; font-size: 12px; }
    td { border: 1px solid #cbd5e1; padding: 8px; font-size: 12px; }
    .total-box { margin-top: 16px; display: flex; justify-content: flex-end; }
    .total-card { background: #f0fdf4; border: 1px solid #86efac; border-radius: 8px; padding: 10px 20px; text-align: left; }
    .total-card span { font-size: 12px; color: #166534; font-weight: bold; }
    .total-card b { font-size: 18px; color: #15803d; }
    .signatures { display: grid; grid-template-columns: repeat(4, 1fr); gap: 12px; margin-top: 40px; text-align: center; page-break-inside: avoid; }
    .sig-col { border-top: 1px dashed #94a3b8; padding-top: 8px; font-size: 12px; font-weight: bold; }
    @media print { .no-print { display: none !important; } body { padding: 0; } }
  </style>
</head>
<body>
  <div class="no-print">
    <button class="btn btn-print" onclick="window.print()">🖨️ طباعة إذن الصرف</button>
    <button class="btn" onclick="window.close()">إغلاق</button>
  </div>
  <div style="padding: 20px;">
    <div class="header-box">
      <div>
        <p style="margin: 0; color: #64748b; font-weight: bold; font-size: 12px;">منظومة كير للكلى - إدارة المخازن والصيدلية</p>
        <h1 class="title">إذن صرف مستلزمات طبية وأدوية</h1>
      </div>
      <div style="text-align: left;">
        <p style="margin: 0; font-size: 14px; font-weight: bold; color: #0284c7;">رقم الإذن: ${escapeHtml(voucherNo)}</p>
        <p style="margin: 4px 0 0; font-size: 12px; color: #64748b;">تاريخ الصرف: ${escapeHtml(issueDate)}</p>
      </div>
    </div>

    <div class="info-grid">
      <div class="info-item"><span>المريض المستفيد:</span><b>${escapeHtml(patientName)} (ملف ${escapeHtml(fileNo)})</b></div>
      <div class="info-item"><span>المخزن المنصرف منه:</span><b>${escapeHtml(locationName)}</b></div>
      <div class="info-item"><span>جلسة الغسيل:</span><b>${escapeHtml(sessionNo)}</b></div>
      <div class="info-item"><span>الطبيب المشرف:</span><b>${escapeHtml(doctorName)}</b></div>
      <div class="info-item"><span>الصيدلي / أمين المخزن:</span><b>${escapeHtml(issuedBy)}</b></div>
      <div class="info-item"><span>الاعتماد:</span><b>${escapeHtml(approvedBy)}</b></div>
      <div class="info-item"><span>ملاحظات:</span><b>${escapeHtml(notes)}</b></div>
    </div>

    <table>
      <thead>
        <tr>
          <th style="width: 40px;">#</th>
          <th>كود الصنف</th>
          <th>اسم الصنف والمستلزم</th>
          <th>الوحدة</th>
          <th>الكمية</th>
          <th>الجرعة / الاستخدام</th>
          <th>التشغيلة (Batch)</th>
          <th>تاريخ الصلاحية</th>
          <th>سعر الوحدة</th>
          <th>الإجمالي</th>
        </tr>
      </thead>
      <tbody>
        ${itemRows}
      </tbody>
    </table>

    <div class="total-box">
      <div class="total-card">
        <span>إجمالي قيمة المنصرف:</span>
        <br />
        <b>${totalCost} د.ل</b>
      </div>
    </div>

    <div class="signatures">
      <div class="sig-col">أمين المستودع / الصيدلي<br/><br/>...................</div>
      <div class="sig-col">المستلم / التمريض<br/><br/>...................</div>
      <div class="sig-col">الطبيب المشرف<br/><br/>...................</div>
      <div class="sig-col">الاعتماد المالي والإداري<br/><br/>...................</div>
    </div>
  </div>
</body>
</html>`
}

const emptyStoreItemForm: StoreItemForm = {
  itemCode: '',
  itemNameAr: '',
  itemNameEn: '',
  itemTypeCode: 'MEDICATION',
  itemCategoryId: '',
  unitId: '',
  barcode: '',
  manufacturerName: '',
  originCountry: '',
  imagePath: '',
  minStockQty: '',
  maxStockQty: '',
  reorderPointQty: '',
  notesText: '',
  isBatchTracked: true,
  isExpiryTracked: true,
}

export function StoresManagementPage({ auth, initialScreen }: { auth: AuthState; initialScreen?: DashboardDrilldown['storesScreen'] }) {
  const [screen, setScreen] = useState<'dashboard' | 'itemForm' | 'items' | 'suppliers' | 'receipts' | 'issues' | 'returns' | 'transfers' | 'adjustments' | 'disposals' | 'movements' | 'alerts' | 'reports' | 'audit' | 'bags'>(initialScreen ?? 'dashboard')
  const [lookups, setLookups] = useState<OperationsLookups | null>(null)
  const [dashboard, setDashboard] = useState<Record<string, ApiRow[]> | null>(null)
  const [reports, setReports] = useState<Record<string, ApiRow[]> | null>(null)
  const [advancedInventory, setAdvancedInventory] = useState<Record<string, ApiRow[]> | null>(null)
  const [items, setItems] = useState<ApiRow[]>([])
  const [suppliers, setSuppliers] = useState<ApiRow[]>([])
  const [receipts, setReceipts] = useState<ApiRow[]>([])
  const [issues, setIssues] = useState<ApiRow[]>([])
  const [bags, setBags] = useState<ApiRow[]>([])
  const [dueBags, setDueBags] = useState<ApiRow[]>([])
  const [bagScan, setBagScan] = useState('')
  const bagScanFileNo = patientFileNoFromScan(bagScan) ?? (bagScan.trim() || null)
  const boardBags = bagScanFileNo ? bags.filter((b) => String(b.medicalRecordNo ?? '') === bagScanFileNo) : bags
  const [itemFilters, setItemFilters] = useState<StoreItemFilters>({
    search: '',
    itemType: '',
    categoryId: '',
    locationId: '',
    batchNo: '',
    lowStock: false,
    expired: false,
    expiringSoon: false,
    usedInBags: false,
    usedInSessions: false,
  })
  const [showItemAdvanced, setShowItemAdvanced] = useState(false)
  const [itemForm, setItemForm] = useState<StoreItemForm>(emptyStoreItemForm)
  const [supplier, setSupplier] = useState({ supplierNameAr: '', phoneNo: '', email: '', addressText: '', licenseNo: '', notes: '' })
  type ReceiptItemRow = { inventoryItemId: number | ''; quantity: number | ''; unitCost: number | ''; batchNo: string; lotNo: string; manufacturingDate: string; expiryDate: string }
  const emptyReceiptItem: ReceiptItemRow = { inventoryItemId: '', quantity: 1, unitCost: '', batchNo: '', lotNo: '', manufacturingDate: '', expiryDate: '' }
  const [receiptHeader, setReceiptHeader] = useState({ supplierId: '' as number | '', inventoryLocationId: '' as number | '', invoiceNo: '', notes: '' })
  const [receiptItems, setReceiptItems] = useState<ReceiptItemRow[]>([{ ...emptyReceiptItem }])
  const [editingReceiptId, setEditingReceiptId] = useState<number | null>(null)
  const [editingIssueId, setEditingIssueId] = useState<number | null>(null)
  const [editingItemId, setEditingItemId] = useState<number | null>(null)
  const [editingSupplierId, setEditingSupplierId] = useState<number | null>(null)
  const [editingVoucher, setEditingVoucher] = useState<{ kind: 'returns' | 'transfers' | 'adjustments' | 'disposals'; id: number } | null>(null)
  const [auditLogs, setAuditLogs] = useState<ApiRow[]>([])

  type IssueItemRow = { inventoryItemId: number | ''; doseText: string; quantity: number | '' }
  const emptyIssueItem: IssueItemRow = { inventoryItemId: '', doseText: '', quantity: 1 }
  const [issueHeader, setIssueHeader] = useState({ patientId: '' as number | '', inventoryLocationId: '' as number | '', notes: '' })
  const [issueItems, setIssueItems] = useState<IssueItemRow[]>([{ ...emptyIssueItem }])
  type VoucherItemRow = {
    inventoryItemId: number | '';
    inventoryBatchId: number | '';
    quantity: number | '';
    unitCost: number | '';
    systemQty: number | '';
    physicalQty: number | '';
    notes: string;
  }
  const emptyVoucherItem: VoucherItemRow = { inventoryItemId: '', inventoryBatchId: '', quantity: 1, unitCost: '', systemQty: '', physicalQty: '', notes: '' }
  const [voucherHeader, setVoucherHeader] = useState({
    voucherType: '',
    supplierId: '' as number | '',
    patientId: '' as number | '',
    inventoryLocationId: '' as number | '',
    toInventoryLocationId: '' as number | '',
    notes: '',
  })
  const [voucherItems, setVoucherItems] = useState<VoucherItemRow[]>([{ ...emptyVoucherItem }])
  const [bagPatientId, setBagPatientId] = useState<number | ''>('')
  const [bagItem, setBagItem] = useState({ medicationBagId: '' as number | '', inventoryItemId: '' as number | '', inventoryLocationId: '' as number | '', quantity: '' as number | '', unitId: '' as number | '', doseText: '', frequencyText: '', instructions: '' })
  const [message, setMessage] = useState('')
  const [error, setError] = useState('')

  const buildItemQuery = (filters: StoreItemFilters) => {
    const params = new URLSearchParams()
    Object.entries(filters).forEach(([key, value]) => {
      if (typeof value === 'boolean') {
        if (value) params.set(key, 'true')
      } else if (value !== '' && value != null) {
        params.set(key, String(value))
      }
    })
    return params.toString() ? `?${params}` : ''
  }

  const load = async () => {
    const lookupData = await api<OperationsLookups>('/api/inventory/lookups', {}, auth.token)
    setLookups(lookupData)
    setDashboard(await api<Record<string, ApiRow[]>>('/api/inventory/dashboard', {}, auth.token))
    setReports(await api<Record<string, ApiRow[]>>('/api/inventory/reports', {}, auth.token))
    setAdvancedInventory(await api<Record<string, ApiRow[]>>('/api/enterprise/inventory/advanced', {}, auth.token))
    setItems(await api<ApiRow[]>(`/api/inventory/items${buildItemQuery(itemFilters)}`, {}, auth.token))
    setSuppliers(await api<ApiRow[]>('/api/inventory/suppliers', {}, auth.token))
    setReceipts(await api<ApiRow[]>('/api/inventory/receipts', {}, auth.token))
    setIssues(await api<ApiRow[]>('/api/inventory/issues', {}, auth.token))
    setBags(await api<ApiRow[]>('/api/pharmacy/bags', {}, auth.token))
    setDueBags(await api<ApiRow[]>('/api/pharmacy/bags/due', {}, auth.token))
  }

  useEffect(() => {
    load().catch((err) => setError(err.message))
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [])

  useEffect(() => {
    if (initialScreen) setScreen(initialScreen)
  }, [initialScreen])

  const loadItems = async () => {
    setItems(await api<ApiRow[]>(`/api/inventory/items${buildItemQuery(itemFilters)}`, {}, auth.token))
  }

  const clearItemFilters = () => {
    setItemFilters({
      search: '',
      itemType: '',
      categoryId: '',
      locationId: '',
      batchNo: '',
      lowStock: false,
      expired: false,
      expiringSoon: false,
      usedInBags: false,
      usedInSessions: false,
    })
  }

  const notify = async (text: string, action: () => Promise<unknown>) => {
    setMessage('')
    setError('')
    try {
      await action()
      setMessage(text)
      await load()
    } catch (err) {
      setError(err instanceof Error ? err.message : 'تعذر تنفيذ العملية')
    }
  }

  const screens = [
    ['dashboard', 'لوحة المخازن'],
    ['itemForm', 'تعريف صنف'],
    ['items', 'عرض الأصناف'],
    ['suppliers', 'الموردون'],
    ['receipts', 'التوريد'],
    ['issues', 'الصرف'],
    ['returns', 'المرتجعات'],
    ['transfers', 'التحويلات'],
    ['adjustments', 'الجرد والتسوية'],
    ['disposals', 'الإهلاك'],
    ['movements', 'حركة المخزون'],
    ['alerts', 'التنبيهات'],
    ['reports', 'التقارير'],
    ['bags', 'شنط الدواء'],
  ] as const
  type StoreScreen = (typeof screens)[number][0]
  const screenLabels = Object.fromEntries(screens) as Record<StoreScreen, string>
  const canInventory = auth.permissions.includes('INVENTORY.VIEW')
  const canPharmacy = auth.permissions.includes('PHARMACY.VIEW')
  const storeGroups: Array<{ id: string; label: string; screens: StoreScreen[]; show: boolean }> = [
    { id: 'bags', label: 'شنط الدواء', screens: ['bags'], show: canPharmacy },
    { id: 'overview', label: 'نظرة عامة', screens: ['dashboard', 'alerts', 'movements', 'reports'], show: canInventory },
    { id: 'items', label: 'الأصناف', screens: ['items', 'itemForm', 'suppliers'], show: canInventory },
    { id: 'in', label: 'وارد', screens: ['receipts', 'returns'], show: canInventory },
    { id: 'out', label: 'صادر', screens: ['issues', 'transfers', 'disposals'], show: canInventory },
    { id: 'count', label: 'الجرد والتسويات', screens: ['adjustments'], show: canInventory },
  ]
  const visibleStoreGroups = storeGroups.filter((group) => group.show)
  const activeStoreGroup = visibleStoreGroups.find((group) => (group.screens as string[]).includes(screen))

  const normalizeNumber = (value: number | '') => value === '' ? null : value
  const itemOptions = items.length ? items : dashboard?.items ?? []
  const itemId = (row: ApiRow) => Number(row.inventoryItemID ?? row.inventoryItemId)
  const defaultLocationId = lookups?.locations[0]?.id
  const approveReceipt = (id: number) => notify('تم اعتماد فاتورة التوريد وتحديث الرصيد', () => api(`/api/inventory/receipts/${id}/approve`, { method: 'POST', body: JSON.stringify({ notes: 'اعتماد من شاشة إدارة المخازن' }) }, auth.token))
  const approveIssue = (id: number) => notify('تم اعتماد فاتورة الصرف وخصم الرصيد', () => api(`/api/inventory/issues/${id}/approve`, { method: 'POST', body: JSON.stringify({ notes: 'اعتماد من شاشة إدارة المخازن' }) }, auth.token))

  const editReceipt = async (id: number) => {
    try {
      const data = await api<{ header: ApiRow; items: ApiRow[] }>(`/api/inventory/receipts/${id}`, {}, auth.token)
      setEditingReceiptId(id)
      setReceiptHeader({
        supplierId: Number(data.header.supplierID) || '',
        inventoryLocationId: Number(data.header.inventoryLocationID) || '',
        invoiceNo: String(data.header.invoiceNo || ''),
        notes: String(data.header.notes || ''),
      })
      if (data.items && data.items.length > 0) {
        setReceiptItems(data.items.map(it => ({
          inventoryItemId: Number(it.inventoryItemID) || '',
          quantity: Number(it.quantity) || 1,
          unitCost: it.unitCost !== null && it.unitCost !== undefined ? Number(it.unitCost) : '',
          batchNo: String(it.batchNo || ''),
          lotNo: String(it.lotNo || ''),
          manufacturingDate: it.manufacturingDate ? String(it.manufacturingDate).slice(0, 10) : '',
          expiryDate: it.expiryDate ? String(it.expiryDate).slice(0, 10) : '',
        })))
      }
      window.scrollTo({ top: 0, behavior: 'smooth' })
      setMessage(`أنت الآن في وضع تعديل فاتورة التوريد رقم #${data.header.receiptNo || id}`)
    } catch (err) {
      setError(err instanceof Error ? err.message : 'تعذر تحميل بيانات الفاتورة للتعديل')
    }
  }

  const cancelReceiptEdit = () => {
    setEditingReceiptId(null)
    setReceiptHeader({ supplierId: '', inventoryLocationId: '', invoiceNo: '', notes: '' })
    setReceiptItems([{ ...emptyReceiptItem }])
  }

  const deleteReceipt = async (id: number, receiptNo: string) => {
    if (!await askConfirm(`هل أنت متأكد من حذف فاتورة التوريد رقم (${receiptNo}) نهائياً؟`)) return
    notify('تم حذف فاتورة التوريد بنجاح', () => api(`/api/inventory/receipts/${id}`, { method: 'DELETE' }, auth.token))
  }

  const cancelReceipt = async (id: number, receiptNo: string) => {
    const reason = await askReason(`أدخل سبب إلغاء فاتورة التوريد (${receiptNo}):`)
    if (!reason) return
    notify('تم إلغاء فاتورة التوريد', () => api(`/api/inventory/receipts/${id}/cancel`, { method: 'POST', body: JSON.stringify({ reason }) }, auth.token))
  }

  const editIssue = async (id: number) => {
    try {
      const data = await api<{ header: ApiRow; items: ApiRow[] }>(`/api/inventory/issues/${id}`, {}, auth.token)
      setEditingIssueId(id)
      setIssueHeader({
        patientId: Number(data.header.patientID) || '',
        inventoryLocationId: Number(data.header.inventoryLocationID) || '',
        notes: String(data.header.notes || ''),
      })
      if (data.items && data.items.length > 0) {
        setIssueItems(data.items.map(it => ({
          inventoryItemId: Number(it.inventoryItemID) || '',
          doseText: String(it.doseText || ''),
          quantity: Number(it.quantity) || 1,
        })))
      }
      window.scrollTo({ top: 0, behavior: 'smooth' })
      setMessage(`أنت الآن في وضع تعديل إذن الصرف رقم #${data.header.issueVoucherNo || id}`)
    } catch (err) {
      setError(err instanceof Error ? err.message : 'تعذر تحميل بيانات إذن الصرف للتعديل')
    }
  }

  const cancelIssueEdit = () => {
    setEditingIssueId(null)
    setIssueHeader({ patientId: '', inventoryLocationId: '', notes: '' })
    setIssueItems([{ ...emptyIssueItem }])
  }

  const deleteIssue = async (id: number, voucherNo: string) => {
    if (!await askConfirm(`هل أنت متأكد من حذف إذن الصرف رقم (${voucherNo}) نهائياً؟`)) return
    notify('تم حذف إذن الصرف بنجاح', () => api(`/api/inventory/issues/${id}`, { method: 'DELETE' }, auth.token))
  }

  const editItem = async (id: number) => {
    try {
      const res = await api<ApiRow>(`/api/inventory/items/${id}`, {}, auth.token)
      setEditingItemId(id)
      setItemForm({
        itemCode: String(res.itemCode || ''),
        itemNameAr: String(res.itemNameAr || ''),
        itemNameEn: String(res.itemNameEn || ''),
        itemTypeCode: String(res.itemTypeCode || 'MEDICATION'),
        itemCategoryId: Number(res.itemCategoryID) || '',
        unitId: Number(res.unitID) || '',
        barcode: String(res.barcode || ''),
        manufacturerName: String(res.manufacturerName || ''),
        originCountry: String(res.originCountry || ''),
        imagePath: String(res.imagePath || ''),
        minStockQty: res.minStockQty !== null && res.minStockQty !== undefined ? Number(res.minStockQty) : '',
        maxStockQty: res.maxStockQty !== null && res.maxStockQty !== undefined ? Number(res.maxStockQty) : '',
        reorderPointQty: res.reorderPointQty !== null && res.reorderPointQty !== undefined ? Number(res.reorderPointQty) : '',
        notesText: String(res.notesText || ''),
        isBatchTracked: Boolean(res.isBatchTracked),
        isExpiryTracked: Boolean(res.isExpiryTracked),
      })
      setScreen('itemForm')
      window.scrollTo({ top: 0, behavior: 'smooth' })
      setMessage(`أنت الآن في وضع تعديل بيانات الصنف: ${res.itemNameAr || id}`)
    } catch (err) {
      setError(err instanceof Error ? err.message : 'تعذر تحميل بيانات الصنف')
    }
  }

  const cancelItemEdit = () => {
    setEditingItemId(null)
    setItemForm(emptyStoreItemForm)
  }

  const deleteItem = async (id: number, name: string) => {
    if (!await askConfirm(`هل أنت متأكد من حذف أو أرشفة الصنف (${name})؟`)) return
    notify('تمت معالجة الصنف بنجاح', () => api(`/api/inventory/items/${id}`, { method: 'DELETE' }, auth.token))
  }

  const editSupplier = (row: ApiRow) => {
    setEditingSupplierId(Number(row.supplierID))
    setSupplier({
      supplierNameAr: String(row.supplierNameAr || ''),
      phoneNo: String(row.phoneNo || ''),
      email: String(row.email || ''),
      addressText: String(row.addressText || ''),
      licenseNo: String(row.licenseNo || ''),
      notes: String(row.taxNo || ''),
    })
    window.scrollTo({ top: 0, behavior: 'smooth' })
    setMessage(`أنت الآن في وضع تعديل بيانات المورد: ${row.supplierNameAr || row.supplierID}`)
  }

  const cancelSupplierEdit = () => {
    setEditingSupplierId(null)
    setSupplier({ supplierNameAr: '', phoneNo: '', email: '', addressText: '', licenseNo: '', notes: '' })
  }

  const deleteSupplier = async (id: number, name: string) => {
    if (!await askConfirm(`هل أنت متأكد من حذف أو أرشفة المورد (${name})؟`)) return
    notify('تمت معالجة المورد بنجاح', () => api(`/api/inventory/suppliers/${id}`, { method: 'DELETE' }, auth.token))
  }

  const editInventoryVoucher = async (kind: 'returns' | 'transfers' | 'adjustments' | 'disposals', id: number) => {
    try {
      const res = await api<{ header: ApiRow; items: ApiRow[] }>(`/api/enterprise/inventory/${kind}/${id}`, {}, auth.token)
      setEditingVoucher({ kind, id })
      const h = res.header
      setVoucherHeader({
        voucherType: String(h.returnTypeCode || h.adjustmentTypeCode || h.disposalReasonCode || ''),
        supplierId: Number(h.supplierID) || '',
        patientId: Number(h.patientID) || '',
        inventoryLocationId: Number(h.inventoryLocationID || h.fromLocationID) || '',
        toInventoryLocationId: Number(h.toLocationID) || '',
        notes: String(h.notes || h.reasonText || ''),
      })
      if (res.items && res.items.length > 0) {
        setVoucherItems(res.items.map(it => ({
          inventoryItemId: Number(it.inventoryItemID) || '',
          inventoryBatchId: Number(it.inventoryBatchID) || '',
          quantity: Number(it.quantity) || 1,
          unitCost: it.unitCost !== null && it.unitCost !== undefined ? Number(it.unitCost) : '',
          systemQty: it.systemQty !== null && it.systemQty !== undefined ? Number(it.systemQty) : '',
          physicalQty: it.physicalQty !== null && it.physicalQty !== undefined ? Number(it.physicalQty) : '',
          notes: String(it.notes || ''),
        })))
      } else {
        setVoucherItems([{ ...emptyVoucherItem }])
      }
      window.scrollTo({ top: 0, behavior: 'smooth' })
      setMessage(`أنت الآن في وضع تعديل سند ${kind} رقم #${id}`)
    } catch (err) {
      setError(err instanceof Error ? err.message : 'تعذر تحميل بيانات السند للتعديل')
    }
  }

  const cancelVoucherEdit = () => {
    setEditingVoucher(null)
    setVoucherHeader({ voucherType: '', supplierId: '', patientId: '', inventoryLocationId: '', toInventoryLocationId: '', notes: '' })
    setVoucherItems([{ ...emptyVoucherItem }])
  }

  const deleteInventoryVoucher = async (kind: 'returns' | 'transfers' | 'adjustments' | 'disposals', id: number, no: string) => {
    if (!await askConfirm(`هل أنت متأكد من حذف هذا السند (${no}) نهائياً؟`)) return
    notify('تم حذف السند بنجاح', () => api(`/api/enterprise/inventory/${kind}/${id}`, { method: 'DELETE' }, auth.token))
  }

  const cancelIssue = async (id: number, voucherNo: string) => {
    const reason = await askReason(`أدخل سبب إلغاء إذن الصرف (${voucherNo}):`)
    if (!reason) return
    notify('تم إلغاء إذن الصرف', () => api(`/api/inventory/issues/${id}/cancel`, { method: 'POST', body: JSON.stringify({ reason }) }, auth.token))
  }
  const createInventoryVoucher = (kind: 'returns' | 'transfers' | 'adjustments' | 'disposals') => {
    const isEdit = editingVoucher && editingVoucher.kind === kind;
    const url = isEdit ? `/api/enterprise/inventory/${kind}/${editingVoucher.id}` : `/api/enterprise/inventory/${kind}`;
    const method = isEdit ? 'PUT' : 'POST';
    const msg = isEdit ? 'تم حفظ تعديلات السند بنجاح' : 'تم حفظ سند المخزون كمسودة. اعتمده لتحديث الرصيد فعليًا.';
    const validItems = voucherItems.filter(it => it.inventoryItemId && (kind === 'adjustments' ? (it.physicalQty !== '' || it.quantity !== '') : Number(it.quantity) > 0));
    if (!validItems.length) return setError('يجب إضافة صنف واحد على الأقل مع تحديد الكمية');
    if (kind === 'returns' && (voucherHeader.voucherType || 'SUPPLIER') === 'SUPPLIER' && !voucherHeader.supplierId) return setError('اختر المورد لمرتجع المورد');

    return notify(msg, () => api(url, {
      method,
      body: JSON.stringify({
        voucherType: voucherHeader.voucherType || (kind === 'returns' ? 'SUPPLIER' : kind === 'adjustments' ? 'COUNT_DIFF' : kind === 'disposals' ? 'EXPIRED' : null),
        supplierId: normalizeNumber(voucherHeader.supplierId),
        patientId: normalizeNumber(voucherHeader.patientId),
        inventoryLocationId: normalizeNumber(voucherHeader.inventoryLocationId) || defaultLocationId,
        toInventoryLocationId: normalizeNumber(voucherHeader.toInventoryLocationId),
        notes: voucherHeader.notes || null,
        items: validItems.map(it => {
          const sys = normalizeNumber(it.systemQty);
          const phy = normalizeNumber(it.physicalQty);
          const computedQty = kind === 'adjustments' && sys !== null && phy !== null ? Math.abs(Number(phy) - Number(sys)) : (normalizeNumber(it.quantity) || 0);
          return {
            inventoryItemId: Number(it.inventoryItemId),
            inventoryBatchId: normalizeNumber(it.inventoryBatchId),
            quantity: computedQty,
            unitId: null,
            unitCost: normalizeNumber(it.unitCost),
            systemQty: sys,
            physicalQty: phy,
            notes: it.notes || null,
          };
        }),
      }),
    }, auth.token).then(() => {
      cancelVoucherEdit();
    }));
  }
  const approveInventoryVoucher = (kind: 'returns' | 'transfers' | 'adjustments' | 'disposals', id: number) => notify('تم اعتماد السند وتحديث حركة المخزون', () => api(`/api/enterprise/inventory/${kind}/${id}/approve`, { method: 'POST', body: JSON.stringify({ notes: 'اعتماد من شاشة إدارة المخازن' }) }, auth.token))
  const prepareBag = (id: number) => notify('تم تجهيز شنطة الدواء', () => api(`/api/pharmacy/bags/${id}/prepare`, { method: 'POST', body: JSON.stringify({ inventoryLocationId: defaultLocationId, notes: 'تجهيز من شاشة المخازن' }) }, auth.token))
  const deliverBag = (id: number) => notify('تم تسليم شنطة الدواء وخصم أصنافها من المخزون', () => api(`/api/pharmacy/bags/${id}/deliver`, { method: 'POST', body: JSON.stringify({ receivedByName: 'المريض', dispensedAt: new Date().toISOString(), notes: 'تسليم من شاشة المخازن' }) }, auth.token))
  const printBag = (id: number) => notify('تم تجهيز بيانات طباعة استلام الشنطة', () => api(`/api/pharmacy/bags/${id}/receipt`, {}, auth.token))
  const renderInventoryVoucherScreen = (
    kind: 'returns' | 'transfers' | 'adjustments' | 'disposals',
    title: string,
    description: string,
    rows: ApiRow[],
    idField: string,
    statusField: string,
  ) => {
    const isEditing = editingVoucher && editingVoucher.kind === kind;
    const isAdjustment = kind === 'adjustments';
    const isTransfer = kind === 'transfers';
    const isReturn = kind === 'returns';
    const isDisposal = kind === 'disposals';

    const totalVoucherCost = voucherItems.reduce((acc, it) => {
      const q = isAdjustment ? Math.abs((Number(it.physicalQty) || 0) - (Number(it.systemQty) || 0)) : (Number(it.quantity) || 0);
      return acc + (q * (Number(it.unitCost) || 0));
    }, 0);

    return (
      <div className="grid gap-6">
        <Panel>
          <div className="flex flex-wrap items-center justify-between gap-3 mb-4">
            <div>
              <h3 className="text-xl font-black text-slate-900">{isEditing ? `✏️ تعديل ${title} (متعدد الأصناف)` : `${title} متعدد الأصناف`}</h3>
              <p className="text-sm font-bold text-slate-500 mt-1">{description}</p>
            </div>
            {isEditing && (
              <button type="button" onClick={cancelVoucherEdit} className="rounded-xl border border-slate-300 bg-slate-50 px-4 py-2 text-sm font-black text-slate-700 hover:bg-slate-100 transition shadow-sm">
                إلغاء التعديل والعودة لسند جديد
              </button>
            )}
          </div>

          {isEditing && (
            <div className="mb-4 flex items-center justify-between gap-2 rounded-2xl bg-amber-50 border-2 border-amber-300 p-4 text-base font-bold text-amber-950 shadow-sm">
              <div className="flex items-center gap-2">
                <Edit3 className="h-5 w-5 text-amber-600 animate-pulse" />
                <span>أنت الآن في وضع تعديل سند ${title} رقم #{editingVoucher.id} (مسودة)</span>
              </div>
              <button type="button" onClick={cancelVoucherEdit} className="rounded-xl bg-white px-3 py-1.5 text-xs font-black text-slate-700 hover:bg-slate-100 border border-slate-300">
                إلغاء
              </button>
            </div>
          )}

          <form className="grid gap-5" onSubmit={(e) => { e.preventDefault(); createInventoryVoucher(kind); }}>
            {/* الترويسة الرئيسية للسند */}
            <div className="grid gap-3 md:grid-cols-4 rounded-2xl bg-slate-50 border border-slate-200 p-4">
              {isReturn && (
                <>
                  <select className="input" value={voucherHeader.voucherType} onChange={(e) => setVoucherHeader({ ...voucherHeader, voucherType: e.target.value })}>
                    <option value="SUPPLIER">مرتجع لمورد</option>
                    <option value="DEPARTMENT">مرتجع من قسم</option>
                    <option value="PATIENT">مرتجع من مريض</option>
                  </select>
                  <select className="input" value={voucherHeader.supplierId} onChange={(e) => setVoucherHeader({ ...voucherHeader, supplierId: Number(e.target.value) || '' })}>
                    <option value="">اختر المورد (إلزامي عند الإرجاع لمورد)</option>
                    {lookups?.suppliers.map((x) => <option key={x.id} value={x.id}>{x.name}</option>)}
                  </select>
                  <select className="input" value={voucherHeader.patientId} onChange={(e) => setVoucherHeader({ ...voucherHeader, patientId: Number(e.target.value) || '' })}>
                    <option value="">اختر المريض (عند الإرجاع من مريض)</option>
                    {lookups?.patients.map((x) => <option key={x.id} value={x.id}>{x.name}</option>)}
                  </select>
                  <select className="input" value={voucherHeader.inventoryLocationId} onChange={(e) => setVoucherHeader({ ...voucherHeader, inventoryLocationId: Number(e.target.value) || '' })}>
                    <option value="">المخزن المستلم</option>
                    {lookups?.locations.map((x) => <option key={x.id} value={x.id}>{x.name}</option>)}
                  </select>
                </>
              )}

              {isTransfer && (
                <>
                  <select className="input" value={voucherHeader.inventoryLocationId} onChange={(e) => setVoucherHeader({ ...voucherHeader, inventoryLocationId: Number(e.target.value) || '' })}>
                    <option value="">من مخزن (المنصرف منه)</option>
                    {lookups?.locations.map((x) => <option key={x.id} value={x.id}>{x.name}</option>)}
                  </select>
                  <select className="input" value={voucherHeader.toInventoryLocationId} onChange={(e) => setVoucherHeader({ ...voucherHeader, toInventoryLocationId: Number(e.target.value) || '' })}>
                    <option value="">إلى مخزن (المستلم)</option>
                    {lookups?.locations.map((x) => <option key={x.id} value={x.id}>{x.name}</option>)}
                  </select>
                </>
              )}

              {isAdjustment && (
                <>
                  <select className="input" value={voucherHeader.voucherType} onChange={(e) => setVoucherHeader({ ...voucherHeader, voucherType: e.target.value })}>
                    <option value="COUNT_DIFF">فرق جرد دوري / سنوي</option>
                    <option value="CORRECTION">تصحيح رصيد</option>
                    <option value="OPENING">رصيد افتتاحي</option>
                  </select>
                  <select className="input" value={voucherHeader.inventoryLocationId} onChange={(e) => setVoucherHeader({ ...voucherHeader, inventoryLocationId: Number(e.target.value) || '' })}>
                    <option value="">المخزن الخاضع للجرد</option>
                    {lookups?.locations.map((x) => <option key={x.id} value={x.id}>{x.name}</option>)}
                  </select>
                </>
              )}

              {isDisposal && (
                <>
                  <select className="input" value={voucherHeader.voucherType} onChange={(e) => setVoucherHeader({ ...voucherHeader, voucherType: e.target.value })}>
                    <option value="EXPIRED">انتهاء صلاحية</option>
                    <option value="DAMAGED">تلف وكسر</option>
                    <option value="CONTAMINATED">تلوث وعدم صلاحية للاستخدام</option>
                  </select>
                  <select className="input" value={voucherHeader.inventoryLocationId} onChange={(e) => setVoucherHeader({ ...voucherHeader, inventoryLocationId: Number(e.target.value) || '' })}>
                    <option value="">المخزن المنصرف منه</option>
                    {lookups?.locations.map((x) => <option key={x.id} value={x.id}>{x.name}</option>)}
                  </select>
                </>
              )}

              <input className="input md:col-span-2" value={voucherHeader.notes} onChange={(e) => setVoucherHeader({ ...voucherHeader, notes: e.target.value })} placeholder="سبب وتفاصيل السند والملاحظات العامة" />
            </div>

            {/* جدول بنود السند المتعددة */}
            <div className="overflow-x-auto rounded-2xl border border-slate-200 shadow-sm">
              <table className="w-full text-right text-sm">
                <thead className="bg-slate-100 text-slate-900 font-black">
                  <tr>
                    <th className="p-3.5 w-12 text-center">#</th>
                    <th className="p-3.5 min-w-[220px]">الصنف الطبي</th>
                    {isAdjustment ? (
                      <>
                        <th className="p-3.5 w-28">رصيد النظام</th>
                        <th className="p-3.5 w-28">الرصيد الفعلي</th>
                        <th className="p-3.5 w-28 text-center">فرق الجرد</th>
                      </>
                    ) : (
                      <>
                        <th className="p-3.5 w-28">الكمية</th>
                        <th className="p-3.5 w-32">تكلفة الوحدة</th>
                        <th className="p-3.5 w-32 text-left">الإجمالي</th>
                      </>
                    )}
                    <th className="p-3.5 w-36">التشغيلة (اختياري)</th>
                    <th className="p-3.5 min-w-[150px]">ملاحظات البند</th>
                    <th className="p-3.5 w-14 text-center">إجراء</th>
                  </tr>
                </thead>
                <tbody className="divide-y divide-slate-100 bg-white font-bold">
                  {voucherItems.map((item, idx) => {
                    const diff = isAdjustment && item.systemQty !== '' && item.physicalQty !== '' ? (Number(item.physicalQty) - Number(item.systemQty)) : null;
                    const lineTotal = !isAdjustment ? ((Number(item.quantity) || 0) * (Number(item.unitCost) || 0)) : (Math.abs(diff ?? 0) * (Number(item.unitCost) || 0));
                    return (
                      <tr key={idx} className="hover:bg-slate-50/70 transition">
                        <td className="p-3 text-center text-slate-400 font-mono">{idx + 1}</td>
                        <td className="p-2">
                          <select className="input w-full py-2" value={item.inventoryItemId} onChange={(e) => {
                            const val = Number(e.target.value) || '';
                            const next = [...voucherItems];
                            next[idx].inventoryItemId = val;
                            setVoucherItems(next);
                          }}>
                            <option value="">-- اختر الصنف الطبي --</option>
                            {itemOptions.map((x) => <option key={itemId(x)} value={itemId(x)}>{String(x.itemNameAr ?? x.name ?? '')} ({String(x.itemCode || '')})</option>)}
                          </select>
                        </td>
                        {isAdjustment ? (
                          <>
                            <td className="p-2">
                              <input className="input py-2 text-center" type="number" value={item.systemQty} onChange={(e) => {
                                const next = [...voucherItems];
                                next[idx].systemQty = Number(e.target.value) || '';
                                setVoucherItems(next);
                              }} placeholder="النظام" />
                            </td>
                            <td className="p-2">
                              <input className="input py-2 text-center" type="number" value={item.physicalQty} onChange={(e) => {
                                const next = [...voucherItems];
                                next[idx].physicalQty = Number(e.target.value) || '';
                                setVoucherItems(next);
                              }} placeholder="الفعلي" />
                            </td>
                            <td className="p-3 text-center font-mono font-black text-base">
                              {diff !== null ? (
                                <span className={diff > 0 ? 'text-emerald-700' : diff < 0 ? 'text-rose-700' : 'text-slate-500'}>
                                  {diff > 0 ? `+${diff}` : diff}
                                </span>
                              ) : '-'}
                            </td>
                          </>
                        ) : (
                          <>
                            <td className="p-2">
                              <input className="input py-2 text-center" type="number" min="1" value={item.quantity} onChange={(e) => {
                                const next = [...voucherItems];
                                next[idx].quantity = Number(e.target.value) || '';
                                setVoucherItems(next);
                              }} placeholder="الكمية" />
                            </td>
                            <td className="p-2">
                              <input className="input py-2 text-center" type="number" step="0.01" value={item.unitCost} onChange={(e) => {
                                const next = [...voucherItems];
                                next[idx].unitCost = Number(e.target.value) || '';
                                setVoucherItems(next);
                              }} placeholder="التكلفة" />
                            </td>
                            <td className="p-3 text-left font-mono font-black text-emerald-800">
                              {lineTotal.toFixed(2)} د.ل
                            </td>
                          </>
                        )}
                        <td className="p-2">
                          <select className="input py-2 text-xs" value={item.inventoryBatchId} onChange={(e) => {
                            const next = [...voucherItems];
                            next[idx].inventoryBatchId = Number(e.target.value) || '';
                            setVoucherItems(next);
                          }}>
                            <option value="">التشغيلة (اختياري)</option>
                            {(advancedInventory?.stock ?? [])
                              .filter((batch) => Number(batch.inventoryItemID) === Number(item.inventoryItemId))
                              .map((batch) => (
                                <option key={String(batch.inventoryBatchID)} value={String(batch.inventoryBatchID)}>
                                  {String(batch.batchNo ?? '-')} — ينتهي {String(batch.expiryDate ?? '-').slice(0, 10)} — رصيد {String(batch.currentQty ?? batch.quantityOnHand ?? '-')}
                                </option>
                              ))}
                          </select>
                        </td>
                        <td className="p-2">
                          <input className="input py-2 text-xs" value={item.notes} onChange={(e) => {
                            const next = [...voucherItems];
                            next[idx].notes = e.target.value;
                            setVoucherItems(next);
                          }} placeholder="ملاحظات الصنف" />
                        </td>
                        <td className="p-2 text-center">
                          {voucherItems.length > 1 && (
                            <button type="button" onClick={() => setVoucherItems(voucherItems.filter((_, i) => i !== idx))} className="rounded-xl p-2 text-rose-500 hover:bg-rose-50 transition" title="حذف السطر">
                              <Trash2 className="h-4 w-4" />
                            </button>
                          )}
                        </td>
                      </tr>
                    );
                  })}
                </tbody>
              </table>
            </div>

            <div className="flex flex-wrap items-center justify-between gap-4 pt-2">
              <button type="button" onClick={() => setVoucherItems([...voucherItems, { ...emptyVoucherItem }])} className="inline-flex items-center gap-2 rounded-2xl border-2 border-dashed border-sky-300 bg-sky-50/50 px-4 py-2.5 text-sm font-black text-sky-800 hover:bg-sky-100 transition shadow-sm">
                <Plus className="h-5 w-5 text-sky-600" />
                إضافة صنف آخر لهذا السند
              </button>

              <div className="flex flex-wrap items-center gap-4">
                <div className="rounded-2xl bg-emerald-50 border border-emerald-200 px-5 py-2.5 text-right">
                  <span className="text-xs font-bold text-emerald-700 block">إجمالي السند ({voucherItems.filter(x => x.inventoryItemId).length} أصناف):</span>
                  <b className="text-xl font-black text-emerald-900">{totalVoucherCost.toFixed(2)} د.ل</b>
                </div>
                <button type="submit" className="btn-primary px-8 py-3 text-base font-black">
                  {isEditing ? '💾 حفظ تعديلات السند' : 'حفظ السند كمسودة'}
                </button>
                {isEditing && (
                  <button type="button" onClick={cancelVoucherEdit} className="btn-secondary">
                    إلغاء التعديل
                  </button>
                )}
              </div>
            </div>
          </form>
        </Panel>

        {/* جدول سجلات السندات Master Data Grid */}
        <Panel>
          <div className="flex items-center justify-between mb-4">
            <h3 className="text-xl font-black text-slate-900">سجل واعتماد {title}</h3>
            <span className="text-sm font-bold text-slate-500">إجمالي السجلات: {rows.length}</span>
          </div>
          <div className="overflow-x-auto rounded-2xl border border-slate-200 shadow-sm">
            <table className="w-full text-right text-sm">
              <thead className="bg-slate-100 text-slate-900 font-black">
                <tr>
                  <th className="p-3.5 w-12 text-center">#</th>
                  <th className="p-3.5">رقم السند</th>
                  <th className="p-3.5">التاريخ</th>
                  <th className="p-3.5">{isTransfer ? 'من مخزن -> إلى مخزن' : 'المخزن'}</th>
                  <th className="p-3.5">{isReturn ? 'نوع المرتجع / الوجهة' : isAdjustment ? 'نوع التسوية' : isDisposal ? 'سبب الإهلاك' : 'البيان'}</th>
                  <th className="p-3.5 text-center">الأصناف</th>
                  <th className="p-3.5">الإجمالي</th>
                  <th className="p-3.5 text-center">الحالة</th>
                  <th className="p-3.5 text-center">الإجراءات</th>
                </tr>
              </thead>
              <tbody className="divide-y divide-slate-100 bg-white font-bold">
                {rows.map((row, idx) => {
                  const id = Number(row[idField] ?? 0);
                  const voucherNo = String(row[`${idField.replace('ID', 'No')}`] ?? row.voucherNo ?? id);
                  const status = String(row[statusField] ?? 'DRAFT').toUpperCase();
                  const isDraft = status === 'DRAFT';
                  const dateVal = row.returnDate || row.transferDate || row.adjustmentDate || row.disposalDate;
                  const locationText = isTransfer
                    ? `${row.fromLocationNameAr || row.FromLocationNameAr || 'مخزن 1'} ➔ ${row.toLocationNameAr || row.ToLocationNameAr || 'مخزن 2'}`
                    : String(row.locationNameAr || row.LocationNameAr || '-');
                  const count = Number(row.itemsCount || row.ItemsCount || 1);
                  const total = Number(row.totalCost || row.TotalCost || 0);

                  return (
                    <tr key={`${kind}-${id}`} className="hover:bg-slate-50/80 transition">
                      <td className="p-3.5 text-center text-slate-400 font-mono">{idx + 1}</td>
                      <td className="p-3.5 font-black text-sky-700 font-mono">{voucherNo}</td>
                      <td className="p-3.5 font-mono text-slate-600">{dateVal ? String(dateVal).slice(0, 10) : '-'}</td>
                      <td className="p-3.5 text-slate-800">{locationText}</td>
                      <td className="p-3.5 text-slate-600">{String(row.returnTypeCode || row.adjustmentTypeCode || row.disposalReasonCode || row.supplierNameAr || row.patientName || row.notes || row.reasonText || '-')}</td>
                      <td className="p-3.5 text-center font-black text-slate-700">{count}</td>
                      <td className="p-3.5 font-black text-emerald-800">{total.toFixed(2)} د.ل</td>
                      <td className="p-3.5 text-center">
                        <span className={`inline-block rounded-full px-3 py-1 text-xs font-black ${isDraft ? 'bg-amber-100 text-amber-900' : 'bg-emerald-100 text-emerald-900'}`}>
                          {isDraft ? 'مسودة' : 'معتمد ومحدث'}
                        </span>
                      </td>
                      <td className="p-3.5 text-center">
                        <div className="flex items-center justify-center gap-1.5">
                          {isDraft ? (
                            <>
                              <button type="button" onClick={() => editInventoryVoucher(kind, id)} className="rounded-xl border border-amber-300 bg-amber-50 p-2 text-amber-900 hover:bg-amber-100 transition shadow-sm" title="تعديل السند">
                                <Edit3 className="h-4 w-4 text-amber-600" />
                              </button>
                              <button type="button" onClick={() => deleteInventoryVoucher(kind, id, voucherNo)} className="rounded-xl border border-rose-300 bg-rose-50 p-2 text-rose-800 hover:bg-rose-100 transition shadow-sm" title="حذف السند نهائياً">
                                <Trash2 className="h-4 w-4 text-rose-600" />
                              </button>
                              <button type="button" onClick={() => approveInventoryVoucher(kind, id)} className="rounded-xl bg-sky-600 px-3 py-1.5 text-xs font-black text-white hover:bg-sky-700 transition shadow-sm" title="اعتماد وتحديث الرصيد">
                                اعتماد
                              </button>
                            </>
                          ) : (
                            <span className="inline-flex items-center gap-1 text-xs font-bold text-emerald-700 bg-emerald-50 border border-emerald-200 rounded-xl px-2.5 py-1">
                              <CheckCircle2 className="h-4 w-4 text-emerald-600" />
                              معتمد
                            </span>
                          )}
                        </div>
                      </td>
                    </tr>
                  );
                })}
                {rows.length === 0 && (
                  <tr>
                    <td colSpan={9} className="p-8 text-center text-slate-400 font-bold">
                      لا توجد سجلات مسجلة حالياً
                    </td>
                  </tr>
                )}
              </tbody>
            </table>
          </div>
        </Panel>
      </div>
    );
  };


  return (
    <div className="grid gap-6">
      <Panel>
        <div className="flex flex-col gap-4 xl:flex-row xl:items-center xl:justify-between">
          <div>
            <h2 className="text-xl font-black">إدارة المخازن والصيدلية</h2>
            <p className="mt-1 text-sm text-slate-500">قسم مستقل لإدارة الأصناف، الموردين، التوريد، الصرف، الحركة، التنبيهات، وتقارير التكلفة والاستهلاك.</p>
          </div>
        </div>
        {/* Two-level navigation: a few groups, then the screens inside the chosen group. */}
        <div className="mt-4 flex flex-wrap gap-2 border-b border-slate-100 pb-3">
          {visibleStoreGroups.map((group) => (
            <button key={group.id} type="button" onClick={() => setScreen(group.screens[0])} className={`rounded-2xl px-4 py-2 text-sm font-black ${activeStoreGroup?.id === group.id ? 'bg-sky-600 text-white' : 'bg-slate-100 text-slate-700 hover:bg-slate-200'}`}>{group.label}</button>
          ))}
        </div>
        {activeStoreGroup && activeStoreGroup.screens.length > 1 && (
          <div className="mt-3 flex flex-wrap gap-2">
            {activeStoreGroup.screens.map((id) => (
              <button key={id} type="button" onClick={() => setScreen(id)} className={screen === id ? 'btn-primary' : 'btn-secondary'}>{screenLabels[id]}</button>
            ))}
          </div>
        )}
        {message && <div className="mt-4 rounded-2xl bg-emerald-50 p-3 text-sm font-bold text-emerald-700">{message}</div>}
        {error && <div className="mt-4 whitespace-pre-line rounded-2xl bg-red-50 p-3 text-sm font-bold text-red-700">{error}</div>}
      </Panel>

      {screen === 'dashboard' && <div className="grid gap-6 xl:grid-cols-2"><Panel><SectionRows title="مؤشرات المخزون" rows={dashboard?.kpis ?? []} /><SectionRows title="الأصناف الحرجة" rows={dashboard?.items ?? []} /></Panel><Panel><SectionRows title="الأصناف قاربت الانتهاء" rows={dashboard?.expiringBatches ?? []} /><SectionRows title="آخر حركة مخزنية" rows={dashboard?.recentMovements ?? []} /></Panel></div>}

      {screen === 'itemForm' && <Panel>
        <div className="flex flex-wrap items-center justify-between gap-3 mb-4">
          <div>
            <h3 className="text-xl font-black text-slate-900">{editingItemId ? '✏️ تعديل بطاقة صنف طبي' : 'بطاقة تعريف صنف طبي جديد'}</h3>
            <p className="text-xs font-bold text-slate-500">أدخل مواصفات الصنف، نوعه، حدود المخزون، وخيارات تتبع الصلاحية والتشغيلات.</p>
          </div>
          {editingItemId && (
            <button type="button" onClick={cancelItemEdit} className="rounded-xl border border-slate-300 bg-slate-50 px-4 py-2 text-xs font-black text-slate-700 hover:bg-slate-100 transition shadow-sm">
              إلغاء التعديل والعودة لإضافة صنف جديد
            </button>
          )}
        </div>
        {editingItemId && (
          <div className="mb-4 flex items-center justify-between rounded-2xl bg-amber-50 border-2 border-amber-300 p-4 text-amber-950 shadow-sm">
            <div className="flex items-center gap-2">
              <Edit3 className="h-5 w-5 text-amber-600 animate-pulse" />
              <b className="text-sm">أنت الآن في وضع تعديل بيانات الصنف: {itemForm.itemNameAr} (كود #{itemForm.itemCode || editingItemId})</b>
            </div>
          </div>
        )}
        <form className="grid gap-4" onSubmit={(e) => {
          e.preventDefault();
          const url = editingItemId ? `/api/inventory/items/${editingItemId}` : '/api/inventory/items';
          const method = editingItemId ? 'PUT' : 'POST';
          const msg = editingItemId ? 'تم حفظ تعديلات بيانات الصنف بنجاح' : 'تم حفظ الصنف الطبي الجديد بنجاح';
          notify(msg, () => api(url, {
            method,
            body: JSON.stringify({
              ...itemForm,
              itemCategoryId: itemForm.itemCategoryId || lookups?.categories[0]?.id,
              unitId: itemForm.unitId || lookups?.units[0]?.id,
              minStockQty: normalizeNumber(itemForm.minStockQty),
              maxStockQty: normalizeNumber(itemForm.maxStockQty),
              reorderPointQty: normalizeNumber(itemForm.reorderPointQty),
            })
          }, auth.token).then(() => {
            cancelItemEdit();
            setScreen('items');
          }))
        }}><div className="grid gap-3 md:grid-cols-4"><input className="input" value={itemForm.itemCode} onChange={(e) => setItemForm({ ...itemForm, itemCode: e.target.value })} placeholder="رقم/كود الصنف - اختياري" /><input className="input" value={itemForm.itemNameAr} onChange={(e) => setItemForm({ ...itemForm, itemNameAr: e.target.value })} placeholder="الاسم العربي" /><input className="input" value={itemForm.itemNameEn} onChange={(e) => setItemForm({ ...itemForm, itemNameEn: e.target.value })} placeholder="الاسم الإنجليزي" /><select className="input" value={itemForm.itemTypeCode} onChange={(e) => setItemForm({ ...itemForm, itemTypeCode: e.target.value })}><option value="MEDICATION">دواء</option><option value="DIALYSIS_CONSUMABLE">مستهلكات جلسات الغسيل</option><option value="CONCENTRATE">محاليل ومركزات</option><option value="LAB">مختبر</option><option value="STERILIZATION">نظافة وتعقيم</option></select></div><div className="grid gap-3 md:grid-cols-4"><select className="input" value={itemForm.itemCategoryId} onChange={(e) => setItemForm({ ...itemForm, itemCategoryId: Number(e.target.value) || '' })}><option value="">التصنيف</option>{lookups?.categories.map((x) => <option key={x.id} value={x.id}>{x.name}</option>)}</select><select className="input" value={itemForm.unitId} onChange={(e) => setItemForm({ ...itemForm, unitId: Number(e.target.value) || '' })}><option value="">الوحدة الأساسية</option>{lookups?.units.map((x) => <option key={x.id} value={x.id}>{x.name}</option>)}</select><input className="input" value={itemForm.barcode} onChange={(e) => setItemForm({ ...itemForm, barcode: e.target.value })} placeholder="الباركود" /><input className="input" value={itemForm.imagePath} onChange={(e) => setItemForm({ ...itemForm, imagePath: e.target.value })} placeholder="مسار صورة الصنف" /></div><div className="grid gap-3 md:grid-cols-5"><input className="input" value={itemForm.manufacturerName} onChange={(e) => setItemForm({ ...itemForm, manufacturerName: e.target.value })} placeholder="الشركة المصنعة" /><input className="input" value={itemForm.originCountry} onChange={(e) => setItemForm({ ...itemForm, originCountry: e.target.value })} placeholder="بلد المنشأ" /><input className="input" type="number" value={itemForm.minStockQty} onChange={(e) => setItemForm({ ...itemForm, minStockQty: Number(e.target.value) || '' })} placeholder="الحد الأدنى" /><input className="input" type="number" value={itemForm.maxStockQty} onChange={(e) => setItemForm({ ...itemForm, maxStockQty: Number(e.target.value) || '' })} placeholder="الحد الأعلى" /><input className="input" type="number" value={itemForm.reorderPointQty} onChange={(e) => setItemForm({ ...itemForm, reorderPointQty: Number(e.target.value) || '' })} placeholder="نقطة إعادة الطلب" /></div><textarea className="input min-h-24" value={itemForm.notesText} onChange={(e) => setItemForm({ ...itemForm, notesText: e.target.value })} placeholder="ملاحظات الصنف" /><div className="flex flex-wrap gap-4 text-sm font-bold"><label><input className="ml-2" type="checkbox" checked={itemForm.isBatchTracked} onChange={(e) => setItemForm({ ...itemForm, isBatchTracked: e.target.checked })} />تتبع التشغيلات</label><label><input className="ml-2" type="checkbox" checked={itemForm.isExpiryTracked} onChange={(e) => setItemForm({ ...itemForm, isExpiryTracked: e.target.checked })} />تتبع الصلاحية</label></div><div className="flex flex-wrap items-center gap-3">
            <button className="btn-primary w-fit px-8">
              {editingItemId ? '💾 حفظ تعديلات الصنف' : 'حفظ بطاقة الصنف'}
            </button>
            {editingItemId && (
              <button type="button" onClick={cancelItemEdit} className="btn-secondary">
                إلغاء التعديل
              </button>
            )}
          </div></form></Panel>}

      {screen === 'items' && <Panel><div className="mb-4 flex flex-col gap-3 xl:flex-row xl:items-center xl:justify-between"><div><h3 className="text-lg font-black">عرض وبحث الأصناف الطبية</h3><p className="mt-1 text-sm text-slate-500">بحث متقدم حسب الكود، الاسم، الباركود، التصنيف، المخزن، التشغيلة، الصلاحية، الرصيد، واستخدام الصنف في الجلسات أو شنط الدواء.</p></div><button type="button" className="btn-secondary" onClick={() => setShowItemAdvanced((value) => !value)}>فلاتر متقدمة</button></div><form className="grid gap-3" onSubmit={(e) => { e.preventDefault(); loadItems().catch((err) => setError(err.message)) }}><div className="grid gap-2 md:grid-cols-[1fr_auto_auto]"><input className="input" value={itemFilters.search} onChange={(e) => setItemFilters({ ...itemFilters, search: e.target.value })} placeholder="بحث سريع: كود الصنف، الاسم، الباركود، الشركة المصنعة، بلد المنشأ" /><button className="btn-secondary">بحث</button><button type="button" className="btn-secondary" onClick={() => { clearItemFilters(); setTimeout(() => loadItems().catch((err) => setError(err.message)), 0) }}>مسح</button></div>{showItemAdvanced && <div className="grid gap-3 rounded-2xl border border-slate-200 bg-slate-50 p-4 md:grid-cols-4"><select className="input" value={itemFilters.itemType} onChange={(e) => setItemFilters({ ...itemFilters, itemType: e.target.value })}><option value="">كل أنواع الأصناف</option><option value="MEDICATION">أدوية</option><option value="DIALYSIS_CONSUMABLE">مستهلكات جلسات الغسيل</option><option value="CONCENTRATE">محاليل ومركزات</option><option value="LAB">مختبر</option><option value="STERILIZATION">نظافة وتعقيم</option></select><select className="input" value={itemFilters.categoryId} onChange={(e) => setItemFilters({ ...itemFilters, categoryId: Number(e.target.value) || '' })}><option value="">كل التصنيفات</option>{lookups?.categories.map((x) => <option key={x.id} value={x.id}>{x.name}</option>)}</select><select className="input" value={itemFilters.locationId} onChange={(e) => setItemFilters({ ...itemFilters, locationId: Number(e.target.value) || '' })}><option value="">كل المخازن</option>{lookups?.locations.map((x) => <option key={x.id} value={x.id}>{x.name}</option>)}</select><input className="input" value={itemFilters.batchNo} onChange={(e) => setItemFilters({ ...itemFilters, batchNo: e.target.value })} placeholder="Batch / Lot" /><label className="flex items-center gap-2 rounded-2xl border border-slate-200 bg-white px-4 py-3 text-sm font-bold"><input type="checkbox" checked={itemFilters.lowStock} onChange={(e) => setItemFilters({ ...itemFilters, lowStock: e.target.checked })} />الأصناف الحرجة أو أوشكت على النفاد</label><label className="flex items-center gap-2 rounded-2xl border border-slate-200 bg-white px-4 py-3 text-sm font-bold"><input type="checkbox" checked={itemFilters.expired} onChange={(e) => setItemFilters({ ...itemFilters, expired: e.target.checked })} />منتهية الصلاحية</label><label className="flex items-center gap-2 rounded-2xl border border-slate-200 bg-white px-4 py-3 text-sm font-bold"><input type="checkbox" checked={itemFilters.expiringSoon} onChange={(e) => setItemFilters({ ...itemFilters, expiringSoon: e.target.checked })} />قرب انتهاء الصلاحية</label><label className="flex items-center gap-2 rounded-2xl border border-slate-200 bg-white px-4 py-3 text-sm font-bold"><input type="checkbox" checked={itemFilters.usedInBags} onChange={(e) => setItemFilters({ ...itemFilters, usedInBags: e.target.checked })} />مستخدمة في شنط الأدوية</label><label className="flex items-center gap-2 rounded-2xl border border-slate-200 bg-white px-4 py-3 text-sm font-bold"><input type="checkbox" checked={itemFilters.usedInSessions} onChange={(e) => setItemFilters({ ...itemFilters, usedInSessions: e.target.checked })} />مستخدمة في الجلسات</label></div>}</form><div className="mt-5">
          <div className="flex items-center justify-between pb-3">
            <b className="text-lg text-slate-900 font-black">جدول الأصناف الطبية المسجلة ({items.length})</b>
            <button type="button" onClick={() => { cancelItemEdit(); setScreen('itemForm'); }} className="inline-flex items-center gap-2 rounded-xl bg-sky-600 px-4 py-2 text-sm font-black text-white hover:bg-sky-700 transition shadow-sm">
              <Plus className="h-4 w-4" />
              تعريف صنف جديد
            </button>
          </div>
          <div className="overflow-x-auto rounded-2xl border border-slate-200 shadow-sm">
            <table className="w-full text-right text-sm">
              <thead className="bg-slate-100 text-slate-900 font-black">
                <tr>
                  <th className="p-3.5 w-12 text-center">#</th>
                  <th className="p-3.5">كود الصنف</th>
                  <th className="p-3.5 min-w-[220px]">اسم الصنف والمواصفات</th>
                  <th className="p-3.5">النوع</th>
                  <th className="p-3.5">التصنيف</th>
                  <th className="p-3.5 text-center">الوحدة</th>
                  <th className="p-3.5 text-center">الرصيد الفعلي</th>
                  <th className="p-3.5 text-center">حالة المخزون</th>
                  <th className="p-3.5 text-center">الإجراءات</th>
                </tr>
              </thead>
              <tbody className="divide-y divide-slate-100 bg-white font-bold">
                {items.map((it, idx) => {
                  const id = Number(it.inventoryItemID || it.inventoryItemId || 0);
                  const qty = Number(it.currentQty ?? it.CurrentQty ?? 0);
                  const isLow = Boolean(it.isLowStock || it.IsLowStock);
                  const isActive = it.isActive !== false && it.IsActive !== false;
                  return (
                    <tr key={id} className="hover:bg-slate-50/80 transition">
                      <td className="p-3.5 text-center text-slate-400 font-mono">{idx + 1}</td>
                      <td className="p-3.5 font-black text-sky-700 font-mono">{String(it.itemCode || id)}</td>
                      <td className="p-3.5">
                        <div className="text-slate-900 font-black text-base">{String(it.itemNameAr || '')}</div>
                        {it.itemNameEn && <div className="text-xs text-slate-400">{String(it.itemNameEn)}</div>}
                      </td>
                      <td className="p-3.5 text-slate-600">{String(it.itemTypeCode || 'عام')}</td>
                      <td className="p-3.5 text-slate-600">{String(it.categoryNameAr || '-')}</td>
                      <td className="p-3.5 text-center text-slate-700">{String(it.unitNameAr || 'وحدة')}</td>
                      <td className="p-3.5 text-center font-black text-base">
                        <span className={qty > 0 ? (isLow ? 'text-amber-700' : 'text-emerald-700') : 'text-rose-700'}>
                          {qty}
                        </span>
                      </td>
                      <td className="p-3.5 text-center">
                        <span className={`inline-block rounded-full px-3 py-1 text-xs font-black ${qty > 0 ? (isLow ? 'bg-amber-100 text-amber-900' : 'bg-emerald-100 text-emerald-900') : 'bg-rose-100 text-rose-900'}`}>
                          {qty > 0 ? (isLow ? 'رصيد حرج' : 'متوفر') : 'نافد'}
                        </span>
                        {!isActive && (
                          <span className="block mt-1 text-[11px] text-slate-500 font-bold">مؤرشف</span>
                        )}
                      </td>
                      <td className="p-3.5 text-center">
                        <div className="flex items-center justify-center gap-1.5">
                          <button type="button" onClick={() => editItem(id)} className="rounded-xl border border-amber-300 bg-amber-50 p-2 text-amber-900 hover:bg-amber-100 transition shadow-sm" title="تعديل بيانات الصنف">
                            <Edit3 className="h-4 w-4 text-amber-600" />
                          </button>
                          <button type="button" onClick={() => deleteItem(id, String(it.itemNameAr || it.itemCode || id))} className="rounded-xl border border-rose-300 bg-rose-50 p-2 text-rose-800 hover:bg-rose-100 transition shadow-sm" title="حذف أو أرشفة الصنف">
                            <Trash2 className="h-4 w-4 text-rose-600" />
                          </button>
                        </div>
                      </td>
                    </tr>
                  );
                })}
                {items.length === 0 && (
                  <tr>
                    <td colSpan={9} className="p-8 text-center text-slate-400 font-bold">
                      لا توجد أصناف مطابقة للبحث
                    </td>
                  </tr>
                )}
              </tbody>
            </table>
          </div>
        </div></Panel>}

      {screen === 'suppliers' && (
        <div className="grid gap-6 xl:grid-cols-[420px_1fr]">
          <Panel>
            <div className="flex items-center justify-between mb-4">
              <h3 className="text-lg font-black text-slate-900">{editingSupplierId ? '✏️ تعديل بيانات مورد' : 'إضافة مورد جديد'}</h3>
              {editingSupplierId && (
                <button type="button" onClick={cancelSupplierEdit} className="rounded-lg bg-slate-100 px-2.5 py-1 text-xs font-black text-slate-700 hover:bg-slate-200">
                  إلغاء التعديل
                </button>
              )}
            </div>
            {editingSupplierId && (
              <div className="mb-4 flex items-center gap-2 rounded-xl bg-amber-50 border border-amber-300 p-3 text-xs font-bold text-amber-950">
                <Edit3 className="h-4 w-4 text-amber-600 animate-pulse" />
                <span>تعديل المورد: {supplier.supplierNameAr}</span>
              </div>
            )}
            <form className="grid gap-3" onSubmit={(e) => {
              e.preventDefault();
              const url = editingSupplierId ? `/api/inventory/suppliers/${editingSupplierId}` : '/api/inventory/suppliers';
              const method = editingSupplierId ? 'PUT' : 'POST';
              const msg = editingSupplierId ? 'تم حفظ تعديلات بيانات المورد بنجاح' : 'تم حفظ المورد الجديد بنجاح';
              notify(msg, () => api(url, {
                method,
                body: JSON.stringify(supplier)
              }, auth.token).then(() => {
                cancelSupplierEdit();
              }))
            }}>
              <input className="input" value={supplier.supplierNameAr} onChange={(e) => setSupplier({ ...supplier, supplierNameAr: e.target.value })} placeholder="اسم الشركة / المورد *" required />
              <input className="input" value={supplier.phoneNo} onChange={(e) => setSupplier({ ...supplier, phoneNo: e.target.value })} placeholder="رقم الهاتف" />
              <input className="input" value={supplier.email} onChange={(e) => setSupplier({ ...supplier, email: e.target.value })} placeholder="البريد الإلكتروني" />
              <input className="input" value={supplier.licenseNo} onChange={(e) => setSupplier({ ...supplier, licenseNo: e.target.value })} placeholder="رقم السجل التجاري / الترخيص" />
              <textarea className="input min-h-20" value={supplier.addressText} onChange={(e) => setSupplier({ ...supplier, addressText: e.target.value })} placeholder="عنوان المورد ومقر الشركة" />
              <textarea className="input min-h-20" value={supplier.notes} onChange={(e) => setSupplier({ ...supplier, notes: e.target.value })} placeholder="ملاحظات وشروط التوريد" />
              <div className="flex flex-wrap items-center gap-2">
                <button className="btn-primary">
                  {editingSupplierId ? '💾 حفظ تعديلات المورد' : 'إضافة المورد'}
                </button>
                {editingSupplierId && (
                  <button type="button" onClick={cancelSupplierEdit} className="btn-secondary">
                    إلغاء التعديل
                  </button>
                )}
              </div>
            </form>
          </Panel>
          <Panel>
            <div className="flex items-center justify-between mb-4">
              <h3 className="text-xl font-black text-slate-900">دليل الموردين المعتمدين</h3>
              <span className="text-sm font-bold text-slate-500">إجمالي الموردين: {suppliers.length}</span>
            </div>
            <div className="overflow-x-auto rounded-2xl border border-slate-200 shadow-sm">
              <table className="w-full text-right text-sm">
                <thead className="bg-slate-100 text-slate-900 font-black">
                  <tr>
                    <th className="p-3.5 w-12 text-center">#</th>
                    <th className="p-3.5">كود المورد</th>
                    <th className="p-3.5">اسم المورد / الشركة</th>
                    <th className="p-3.5">الهاتف</th>
                    <th className="p-3.5">البريد الإلكتروني</th>
                    <th className="p-3.5">رقم السجل / الترخيص</th>
                    <th className="p-3.5">العنوان</th>
                    <th className="p-3.5 text-center">الإجراءات</th>
                  </tr>
                </thead>
                <tbody className="divide-y divide-slate-100 bg-white font-bold">
                  {suppliers.map((s, idx) => {
                    const id = Number(s.supplierID || 0);
                    const isActive = s.isActive !== false && s.IsActive !== false;
                    return (
                      <tr key={id} className="hover:bg-slate-50/80 transition">
                        <td className="p-3.5 text-center text-slate-400 font-mono">{idx + 1}</td>
                        <td className="p-3.5 font-mono text-slate-600 font-black">{String(s.supplierCode || id)}</td>
                        <td className="p-3.5">
                          <div className="text-slate-900 font-black text-base">{String(s.supplierNameAr || '')}</div>
                          {!isActive && <span className="text-xs text-rose-600 font-bold">مؤرشف / معطل</span>}
                        </td>
                        <td className="p-3.5 font-mono text-slate-600">{String(s.phoneNo || '-')}</td>
                        <td className="p-3.5 font-mono text-slate-600">{String(s.email || '-')}</td>
                        <td className="p-3.5 font-mono text-slate-600">{String(s.licenseNo || '-')}</td>
                        <td className="p-3.5 text-slate-600 max-w-xs truncate">{String(s.addressText || '-')}</td>
                        <td className="p-3.5 text-center">
                          <div className="flex items-center justify-center gap-1.5">
                            <button type="button" onClick={() => editSupplier(s)} className="rounded-xl border border-amber-300 bg-amber-50 p-2 text-amber-900 hover:bg-amber-100 transition shadow-sm" title="تعديل بيانات المورد">
                              <Edit3 className="h-4 w-4 text-amber-600" />
                            </button>
                            <button type="button" onClick={() => deleteSupplier(id, String(s.supplierNameAr || id))} className="rounded-xl border border-rose-300 bg-rose-50 p-2 text-rose-800 hover:bg-rose-100 transition shadow-sm" title="حذف أو أرشفة المورد">
                              <Trash2 className="h-4 w-4 text-rose-600" />
                            </button>
                          </div>
                        </td>
                      </tr>
                    );
                  })}
                  {suppliers.length === 0 && (
                    <tr>
                      <td colSpan={8} className="p-8 text-center text-slate-400 font-bold">
                        لا يوجد موردون مسجلون حالياً
                      </td>
                    </tr>
                  )}
                </tbody>
              </table>
            </div>
          </Panel>
        </div>
      )}

      {screen === 'receipts' && (
        <div className="grid gap-6">
          <Panel>
            <div className="flex flex-col gap-2 mb-4">
              <h3 className="text-xl font-black text-slate-900">فاتورة توريد مخزنية متعددة البنود</h3>
              <p className="text-xs font-bold text-slate-500">سجل بيانات التوريد من المورد وأضف كافة الأصناف في نفس الفاتورة دفعة واحدة مع أرقام التشغيلات وتواريخ الصلاحية.</p>
            </div>
            {editingReceiptId && (
              <div className="flex flex-wrap items-center justify-between gap-3 rounded-2xl bg-amber-50 border-2 border-amber-300 p-4 text-amber-950 shadow-sm mb-4">
                <div className="flex items-center gap-2">
                  <Edit3 className="h-5 w-5 text-amber-600 animate-pulse" />
                  <b className="text-sm">أنت الآن تقوم بتعديل فاتورة التوريد رقم #{editingReceiptId} (مسودة)</b>
                </div>
                <button type="button" onClick={cancelReceiptEdit} className="rounded-xl bg-white px-3 py-1.5 text-xs font-black text-slate-700 hover:bg-slate-100 border border-slate-300 shadow-sm">
                  إلغاء التعديل والعودة لإضافة فاتورة جديدة
                </button>
              </div>
            )}
            <form onSubmit={(e) => {
              e.preventDefault();
              // Completely empty rows are ignored; a row that was started must be complete. Nothing is dropped silently.
              const validItems = receiptItems.filter(it => it.inventoryItemId || it.quantity || it.unitCost || it.batchNo || it.expiryDate);
              const problems: string[] = []
              if (!receiptHeader.supplierId) problems.push('اختر المورد.')
              if (!receiptHeader.invoiceNo.trim()) problems.push('رقم فاتورة المورد مطلوب.')
              if (!validItems.length) problems.push('أضف صنفًا واحدًا على الأقل.')
              const today = new Date().toISOString().slice(0, 10)
              receiptItems.forEach((it, i) => {
                if (!validItems.includes(it)) return
                const n = `السطر ${i + 1}`
                if (!it.inventoryItemId) problems.push(`${n}: اختر الصنف.`)
                if (!(Number(it.quantity) > 0)) problems.push(`${n}: الكمية مطلوبة.`)
                if (!(Number(it.unitCost) > 0)) problems.push(`${n}: سعر الوحدة مطلوب.`)
                if (!String(it.batchNo ?? '').trim()) problems.push(`${n}: رقم التشغيلة مطلوب.`)
                if (!it.expiryDate) problems.push(`${n}: تاريخ الصلاحية مطلوب.`)
                else if (it.expiryDate <= today) problems.push(`${n}: الصنف منتهي الصلاحية ولا يجوز توريده.`)
              })
              if (problems.length) return setError(problems.join('\n'));
              const url = editingReceiptId ? `/api/inventory/receipts/${editingReceiptId}` : '/api/inventory/receipts';
              const method = editingReceiptId ? 'PUT' : 'POST';
              const successMsg = editingReceiptId ? 'تم حفظ تعديلات فاتورة التوريد بنجاح' : 'تم حفظ فاتورة التوريد كمسودة. لن يتغير الرصيد إلا بعد الاعتماد.';
              notify(successMsg, () => api(url, {
                method,
                body: JSON.stringify({
                  supplierId: normalizeNumber(receiptHeader.supplierId),
                  inventoryLocationId: receiptHeader.inventoryLocationId || defaultLocationId,
                  receiptDate: new Date().toISOString(),
                  invoiceNo: receiptHeader.invoiceNo,
                  notes: receiptHeader.notes,
                  items: validItems.map(it => ({
                    inventoryItemId: Number(it.inventoryItemId),
                    quantity: Number(it.quantity),
                    unitCost: normalizeNumber(it.unitCost),
                    batchNo: it.batchNo,
                    lotNo: it.lotNo,
                    manufacturingDate: it.manufacturingDate || null,
                    expiryDate: it.expiryDate || null,
                  }))
                })
              }, auth.token).then(() => {
                cancelReceiptEdit();
              }))
            }} className="grid gap-4">
              <div className="grid gap-3 md:grid-cols-4 rounded-2xl bg-slate-50 border border-slate-200/80 p-4">
                <select className="input" required value={receiptHeader.supplierId} onChange={(e) => setReceiptHeader({ ...receiptHeader, supplierId: Number(e.target.value) || '' })}>
                  <option value="">اختر المورد *</option>
                  {lookups?.suppliers.map((x) => <option key={x.id} value={x.id}>{x.name}</option>)}
                </select>
                <select className="input" value={receiptHeader.inventoryLocationId} onChange={(e) => setReceiptHeader({ ...receiptHeader, inventoryLocationId: Number(e.target.value) || '' })}>
                  <option value="">المخزن المستلم</option>
                  {lookups?.locations.map((x) => <option key={x.id} value={x.id}>{x.name}</option>)}
                </select>
                <input className="input" required value={receiptHeader.invoiceNo} onChange={(e) => setReceiptHeader({ ...receiptHeader, invoiceNo: e.target.value })} placeholder="رقم فاتورة المورد *" />
                <input className="input" value={receiptHeader.notes} onChange={(e) => setReceiptHeader({ ...receiptHeader, notes: e.target.value })} placeholder="ملاحظات عامة على التوريد" />
              </div>

              {/* جدول بنود الفاتورة */}
              <div className="overflow-x-auto rounded-2xl border border-slate-200">
                <table className="w-full text-right text-xs">
                  <thead className="bg-sky-50 text-sky-950 font-black">
                    <tr>
                      <th className="p-3 w-10">#</th>
                      <th className="p-3 min-w-[200px]">الصنف الطبي</th>
                      <th className="p-3 w-24">الكمية</th>
                      <th className="p-3 w-28">سعر الوحدة</th>
                      <th className="p-3 w-32">التشغيلة Batch</th>
                      <th className="p-3 w-32">تاريخ الصلاحية</th>
                      <th className="p-3 w-28 text-left">الإجمالي</th>
                      <th className="p-3 w-12 text-center">إجراء</th>
                    </tr>
                  </thead>
                  <tbody className="divide-y divide-slate-100 bg-white">
                    {receiptItems.map((item, idx) => {
                      const lineTotal = (Number(item.quantity) || 0) * (Number(item.unitCost) || 0);
                      return (
                        <tr key={idx} className="hover:bg-slate-50/50">
                          <td className="p-2.5 font-bold text-center text-slate-400">{idx + 1}</td>
                          <td className="p-2">
                            <select className="input w-full py-1.5" value={item.inventoryItemId} onChange={(e) => {
                              const updated = [...receiptItems];
                              updated[idx].inventoryItemId = Number(e.target.value) || '';
                              setReceiptItems(updated);
                            }}>
                              <option value="">اختر الصنف الطبي...</option>
                              {itemOptions.map((x) => <option key={itemId(x)} value={itemId(x)}>{String(x.itemNameAr ?? x.name ?? '')} {x.itemCode ? `(${x.itemCode})` : ''}</option>)}
                            </select>
                          </td>
                          <td className="p-2">
                            <input className="input w-full py-1.5 font-bold" type="number" min="0.001" step="any" placeholder="الكمية" value={item.quantity} onChange={(e) => {
                              const updated = [...receiptItems];
                              updated[idx].quantity = Number(e.target.value) || '';
                              setReceiptItems(updated);
                            }} />
                          </td>
                          <td className="p-2">
                            <input className="input w-full py-1.5" type="number" min="0" step="any" placeholder="السعر *" value={item.unitCost} onChange={(e) => {
                              const updated = [...receiptItems];
                              updated[idx].unitCost = Number(e.target.value) || '';
                              setReceiptItems(updated);
                            }} />
                          </td>
                          <td className="p-2">
                            <input className="input w-full py-1.5" placeholder="رقم التشغيلة *" value={item.batchNo} onChange={(e) => {
                              const updated = [...receiptItems];
                              updated[idx].batchNo = e.target.value;
                              setReceiptItems(updated);
                            }} />
                          </td>
                          <td className="p-2">
                            <input className="input w-full py-1.5" type="date" value={item.expiryDate} onChange={(e) => {
                              const updated = [...receiptItems];
                              updated[idx].expiryDate = e.target.value;
                              setReceiptItems(updated);
                            }} />
                          </td>
                          <td className="p-2 font-black text-left text-slate-900 text-sm">
                            {lineTotal.toFixed(2)}
                          </td>
                          <td className="p-2 text-center">
                            {receiptItems.length > 1 && (
                              <button type="button" onClick={() => setReceiptItems(receiptItems.filter((_, i) => i !== idx))} className="rounded-xl p-1.5 text-rose-500 hover:bg-rose-50" title="حذف السطر">
                                <Trash2 className="h-4 w-4" />
                              </button>
                            )}
                          </td>
                        </tr>
                      );
                    })}
                  </tbody>
                </table>
              </div>

              <div className="flex flex-wrap items-center justify-between gap-4 pt-2">
                <button type="button" onClick={() => setReceiptItems([...receiptItems, { ...emptyReceiptItem }])} className="inline-flex items-center gap-2 rounded-2xl border-2 border-dashed border-sky-300 bg-sky-50/50 px-4 py-2 text-xs font-black text-sky-700 hover:bg-sky-100 transition">
                  <Plus className="h-4 w-4" />
                  إضافة صنف آخر للفاتورة
                </button>

                <div className="flex items-center gap-4">
                  <div className="rounded-2xl bg-emerald-50 border border-emerald-200 px-4 py-2 text-right">
                    <span className="text-[11px] font-bold text-emerald-700 block">إجمالي الفاتورة ({receiptItems.filter(x => x.inventoryItemId).length} أصناف):</span>
                    <b className="text-lg font-black text-emerald-900">
                      {receiptItems.reduce((acc, it) => acc + ((Number(it.quantity) || 0) * (Number(it.unitCost) || 0)), 0).toFixed(2)} د.ل
                    </b>
                  </div>
                  <button type="submit" className="btn-primary px-6 py-3 font-black text-sm">
                    حفظ مسودة فاتورة التوريد كاملة
                  </button>
                </div>
              </div>
            </form>
          </Panel>

          {/* فواتير التوريد والاعتماد والطباعة */}
          <Panel>
            <div className="flex items-center justify-between mb-4">
              <h3 className="text-xl font-black text-slate-900">سجل واعتماد فواتير التوريد</h3>
              <span className="text-sm font-bold text-slate-500">إجمالي الفواتير: {receipts.length}</span>
            </div>
            <div className="overflow-x-auto rounded-2xl border border-slate-200 shadow-sm">
              <table className="w-full text-right text-sm">
                <thead className="bg-slate-100 text-slate-900 font-black">
                  <tr>
                    <th className="p-3.5 w-12 text-center">#</th>
                    <th className="p-3.5">رقم الفاتورة</th>
                    <th className="p-3.5">المورد</th>
                    <th className="p-3.5">المخزن المستلم</th>
                    <th className="p-3.5">تاريخ التوريد</th>
                    <th className="p-3.5">رقم فاتورة المورد</th>
                    <th className="p-3.5">إجمالي القيمة</th>
                    <th className="p-3.5 text-center">الحالة</th>
                    <th className="p-3.5 text-center">الإجراءات</th>
                  </tr>
                </thead>
                <tbody className="divide-y divide-slate-100 bg-white font-bold">
                  {receipts.map((r, idx) => {
                    const id = Number(r.purchaseReceiptID);
                    const isDraft = String(r.receiptStatus ?? '').toUpperCase() === 'DRAFT';
                    return (
                      <tr key={id} className="hover:bg-slate-50/80 transition">
                        <td className="p-3.5 text-center text-slate-400 font-mono">{idx + 1}</td>
                        <td className="p-3.5 font-black text-sky-700 font-mono">{String(r.receiptNo ?? id)}</td>
                        <td className="p-3.5 text-slate-900 font-black">{String(r.supplierNameAr ?? '-')}</td>
                        <td className="p-3.5 text-slate-600">{String(r.locationNameAr ?? '-')}</td>
                        <td className="p-3.5 font-mono text-slate-600">{r.receiptDate ? String(r.receiptDate).slice(0, 10) : '-'}</td>
                        <td className="p-3.5 font-mono text-slate-600">{String(r.invoiceNo ?? '-')}</td>
                        <td className="p-3.5 text-emerald-800 font-black">{Number(r.totalCost || 0).toFixed(2)} د.ل</td>
                        <td className="p-3.5 text-center">
                          <span className={`inline-block rounded-full px-3 py-1 text-xs font-black ${isDraft ? 'bg-amber-100 text-amber-900' : 'bg-emerald-100 text-emerald-900'}`}>
                            {isDraft ? 'مسودة' : 'معتمدة'}
                          </span>
                        </td>
                        <td className="p-3.5 text-center">
                          <div className="flex items-center justify-center gap-1.5">
                            <button type="button" onClick={() => printPurchaseReceipt(auth, id)} className="rounded-xl border border-slate-200 bg-slate-50 p-2 text-slate-700 hover:bg-slate-100 transition shadow-sm" title="طباعة إذن التوريد الرسمي">
                              <Printer className="h-4 w-4 text-sky-600" />
                            </button>
                            {isDraft ? (
                              <>
                                <button type="button" onClick={() => editReceipt(id)} className="rounded-xl border border-amber-300 bg-amber-50 p-2 text-amber-900 hover:bg-amber-100 transition shadow-sm" title="تعديل الفاتورة">
                                  <Edit3 className="h-4 w-4 text-amber-600" />
                                </button>
                                <button type="button" onClick={() => deleteReceipt(id, String(r.receiptNo ?? id))} className="rounded-xl border border-rose-300 bg-rose-50 p-2 text-rose-800 hover:bg-rose-100 transition shadow-sm" title="حذف الفاتورة نهائياً">
                                  <Trash2 className="h-4 w-4 text-rose-600" />
                                </button>
                                <button type="button" onClick={() => approveReceipt(id)} className="rounded-xl bg-sky-600 px-3 py-1.5 text-xs font-black text-white hover:bg-sky-700 transition shadow-sm" title="اعتماد وتحديث الرصيد">
                                  اعتماد
                                </button>
                              </>
                            ) : (
                              String(r.receiptStatus ?? '').toUpperCase() !== 'CANCELLED' && (
                                <button type="button" onClick={() => cancelReceipt(id, String(r.receiptNo ?? id))} className="rounded-xl border border-slate-200 bg-slate-50 px-2.5 py-1 text-xs font-black text-slate-600 hover:bg-rose-50 hover:text-rose-700 hover:border-rose-300 transition" title="إلغاء الفاتورة">
                                  إلغاء
                                </button>
                              )
                            )}
                          </div>
                        </td>
                      </tr>
                    );
                  })}
                  {receipts.length === 0 && (
                    <tr>
                      <td colSpan={9} className="p-8 text-center text-slate-400 font-bold">
                        لا توجد فواتير توريد مسجلة حالياً
                      </td>
                    </tr>
                  )}
                </tbody>
              </table>
            </div>
          </Panel>
        </div>
      )}

      {screen === 'issues' && (
        <div className="grid gap-6">
          <Panel>
            <div className="flex flex-col gap-2 mb-4">
              <div className="flex flex-wrap items-center justify-between gap-3">
                <div>
                  <h3 className="text-xl font-black text-slate-900">إذن صرف مستلزمات وأدوية (متعدد الأصناف)</h3>
                  <p className="text-xs font-bold text-slate-500">صرف مستلزمات طبية وأدوية للمريض أو الصالة، بنظام خصم ذكي بحسب الأقرب انتهاءً (FEFO).</p>
                </div>
                {/* زر بكج الجلسة النمطية بنقرة واحدة */}
                <button
                  type="button"
                  onClick={() => {
                    if (!itemOptions.length) return setError('لا توجد أصناف في المخزون لإضافتها');
                    // إضافة أول 4-5 أصناف مستهلكات
                    const kit = itemOptions.slice(0, 4).map(it => ({
                      inventoryItemId: itemId(it),
                      doseText: 'مستلزم جلسة غسيل',
                      quantity: 1,
                    }));
                    setIssueItems(kit.length ? kit : [{ ...emptyIssueItem }]);
                    setMessage('تم تجهيز بكج جلسة الغسيل النمطي بنقرة واحدة!');
                  }}
                  className="inline-flex items-center gap-2 rounded-2xl border-2 border-emerald-300 bg-emerald-50 px-4 py-2.5 text-xs font-black text-emerald-900 shadow-sm transition hover:bg-emerald-600 hover:text-white hover:border-emerald-600 active:scale-95"
                >
                  <Zap className="h-4 w-4 text-amber-500" />
                  ⚡ صرف بكج جلسة غسيل قياسية بنقرة واحدة
                </button>
              </div>
            </div>

            {editingIssueId && (
              <div className="flex flex-wrap items-center justify-between gap-3 rounded-2xl bg-amber-50 border-2 border-amber-300 p-4 text-amber-950 shadow-sm mb-4">
                <div className="flex items-center gap-2">
                  <Edit3 className="h-5 w-5 text-amber-600 animate-pulse" />
                  <b className="text-sm">أنت الآن تقوم بتعديل إذن الصرف رقم #{editingIssueId} (مسودة)</b>
                </div>
                <button type="button" onClick={cancelIssueEdit} className="rounded-xl bg-white px-3 py-1.5 text-xs font-black text-slate-700 hover:bg-slate-100 border border-slate-300 shadow-sm">
                  إلغاء التعديل والعودة لصرف جديد
                </button>
              </div>
            )}
            <form onSubmit={(e) => {
              e.preventDefault();
              const validItems = issueItems.filter(it => it.inventoryItemId && Number(it.quantity) > 0);
              if (!validItems.length) return setError('يجب إضافة صنف واحد على الأقل مع كمية صحيحة');
              const url = editingIssueId ? `/api/inventory/issues/${editingIssueId}` : '/api/inventory/issues';
              const method = editingIssueId ? 'PUT' : 'POST';
              const successMsg = editingIssueId ? 'تم حفظ تعديلات إذن الصرف بنجاح' : 'تم حفظ إذن الصرف كمسودة. لن يخصم الرصيد إلا بعد الاعتماد.';
              notify(successMsg, () => api(url, {
                method,
                body: JSON.stringify({
                  patientId: normalizeNumber(issueHeader.patientId),
                  inventoryLocationId: issueHeader.inventoryLocationId || defaultLocationId,
                  notes: issueHeader.notes,
                  items: validItems.map(it => ({
                    inventoryItemId: Number(it.inventoryItemId),
                    doseText: it.doseText || null,
                    quantity: Number(it.quantity),
                  }))
                })
              }, auth.token).then(() => {
                cancelIssueEdit();
              }))
            }} className="grid gap-4">
              <div className="grid gap-3 md:grid-cols-3 rounded-2xl bg-slate-50 border border-slate-200/80 p-4">
                <select className="input" value={issueHeader.patientId} onChange={(e) => setIssueHeader({ ...issueHeader, patientId: Number(e.target.value) || '' })}>
                  <option value="">صرف عام (بدون مريض محدد)</option>
                  {lookups?.patients.map((x) => <option key={x.id} value={x.id}>{x.name}</option>)}
                </select>
                <select className="input" value={issueHeader.inventoryLocationId} onChange={(e) => setIssueHeader({ ...issueHeader, inventoryLocationId: Number(e.target.value) || '' })}>
                  <option value="">المخزن المنصرف منه</option>
                  {lookups?.locations.map((x) => <option key={x.id} value={x.id}>{x.name}</option>)}
                </select>
                <input className="input" value={issueHeader.notes} onChange={(e) => setIssueHeader({ ...issueHeader, notes: e.target.value })} placeholder="ملاحظات الصرف أو سبب الاستهلاك" />
              </div>

              {/* جدول بنود إذن الصرف */}
              <div className="overflow-x-auto rounded-2xl border border-slate-200">
                <table className="w-full text-right text-xs">
                  <thead className="bg-emerald-50 text-emerald-950 font-black">
                    <tr>
                      <th className="p-3 w-10">#</th>
                      <th className="p-3 min-w-[240px]">الصنف / المستهلك الطبي</th>
                      <th className="p-3 w-44">الجرعة / الاستخدام</th>
                      <th className="p-3 w-28">الكمية المنصرفة</th>
                      <th className="p-3 w-12 text-center">إجراء</th>
                    </tr>
                  </thead>
                  <tbody className="divide-y divide-slate-100 bg-white">
                    {issueItems.map((item, idx) => (
                      <tr key={idx} className="hover:bg-slate-50/50">
                        <td className="p-2.5 font-bold text-center text-slate-400">{idx + 1}</td>
                        <td className="p-2">
                          <select className="input w-full py-1.5" value={item.inventoryItemId} onChange={(e) => {
                            const updated = [...issueItems];
                            updated[idx].inventoryItemId = Number(e.target.value) || '';
                            setIssueItems(updated);
                          }}>
                            <option value="">اختر الصنف من المخزون...</option>
                            {itemOptions.map((x) => <option key={itemId(x)} value={itemId(x)}>{String(x.itemNameAr ?? x.name ?? '')} {x.itemCode ? `(${x.itemCode})` : ''}</option>)}
                          </select>
                        </td>
                        <td className="p-2">
                          <input className="input w-full py-1.5" placeholder="الجرعة مثلا 5000 IU أو 1x" value={item.doseText} onChange={(e) => {
                            const updated = [...issueItems];
                            updated[idx].doseText = e.target.value;
                            setIssueItems(updated);
                          }} />
                        </td>
                        <td className="p-2">
                          <input className="input w-full py-1.5 font-bold" type="number" min="0.001" step="any" placeholder="الكمية" value={item.quantity} onChange={(e) => {
                            const updated = [...issueItems];
                            updated[idx].quantity = Number(e.target.value) || '';
                            setIssueItems(updated);
                          }} />
                        </td>
                        <td className="p-2 text-center">
                          {issueItems.length > 1 && (
                            <button type="button" onClick={() => setIssueItems(issueItems.filter((_, i) => i !== idx))} className="rounded-xl p-1.5 text-rose-500 hover:bg-rose-50" title="حذف السطر">
                              <Trash2 className="h-4 w-4" />
                            </button>
                          )}
                        </td>
                      </tr>
                    ))}
                  </tbody>
                </table>
              </div>

              <div className="flex flex-wrap items-center justify-between gap-4 pt-2">
                <button type="button" onClick={() => setIssueItems([...issueItems, { ...emptyIssueItem }])} className="inline-flex items-center gap-2 rounded-2xl border-2 border-dashed border-emerald-300 bg-emerald-50/50 px-4 py-2 text-xs font-black text-emerald-800 hover:bg-emerald-100 transition">
                  <Plus className="h-4 w-4" />
                  إضافة صنف آخر لإذن الصرف
                </button>

                <div className="flex items-center gap-3">
                  <span className="text-xs font-bold text-slate-500">عدد الأصناف: {issueItems.filter(x => x.inventoryItemId).length}</span>
                  <button type="submit" className="btn-primary px-6 py-3 font-black text-sm">
                    حفظ مسودة إذن الصرف
                  </button>
                </div>
              </div>
            </form>
          </Panel>

          {/* فواتير الصرف والاعتماد والطباعة */}
          <Panel>
            <div className="flex items-center justify-between mb-4">
              <h3 className="text-xl font-black text-slate-900">سجل واعتماد أذونات الصرف</h3>
              <span className="text-sm font-bold text-slate-500">إجمالي الأذونات: {issues.length}</span>
            </div>
            <div className="overflow-x-auto rounded-2xl border border-slate-200 shadow-sm">
              <table className="w-full text-right text-sm">
                <thead className="bg-slate-100 text-slate-900 font-black">
                  <tr>
                    <th className="p-3.5 w-12 text-center">#</th>
                    <th className="p-3.5">رقم إذن الصرف</th>
                    <th className="p-3.5">المستفيد / المريض</th>
                    <th className="p-3.5">المخزن المنصرف منه</th>
                    <th className="p-3.5">جلسة الغسيل</th>
                    <th className="p-3.5">تاريخ الصرف</th>
                    <th className="p-3.5">إجمالي القيمة</th>
                    <th className="p-3.5 text-center">الحالة</th>
                    <th className="p-3.5 text-center">الإجراءات</th>
                  </tr>
                </thead>
                <tbody className="divide-y divide-slate-100 bg-white font-bold">
                  {issues.map((r, idx) => {
                    const id = Number(r.issueVoucherID);
                    const isDraft = String(r.issueStatus ?? '').toUpperCase() === 'DRAFT';
                    return (
                      <tr key={id} className="hover:bg-slate-50/80 transition">
                        <td className="p-3.5 text-center text-slate-400 font-mono">{idx + 1}</td>
                        <td className="p-3.5 font-black text-emerald-800 font-mono">{String(r.issueVoucherNo ?? id)}</td>
                        <td className="p-3.5 text-slate-900 font-black">{String(r.patientName ?? 'صرف عام')}</td>
                        <td className="p-3.5 text-slate-600">{String(r.locationNameAr ?? '-')}</td>
                        <td className="p-3.5 font-mono text-slate-600">{r.sessionNo ? `#${r.sessionNo}` : '-'}</td>
                        <td className="p-3.5 font-mono text-slate-600">{r.issueDate ? String(r.issueDate).slice(0, 10) : '-'}</td>
                        <td className="p-3.5 text-slate-800 font-black">{Number(r.totalCost || 0).toFixed(2)} د.ل</td>
                        <td className="p-3.5 text-center">
                          <span className={`inline-block rounded-full px-3 py-1 text-xs font-black ${isDraft ? 'bg-amber-100 text-amber-900' : 'bg-emerald-100 text-emerald-900'}`}>
                            {isDraft ? 'مسودة' : 'معتمد'}
                          </span>
                        </td>
                        <td className="p-3.5 text-center">
                          <div className="flex items-center justify-center gap-1.5">
                            <button type="button" onClick={() => printIssueVoucher(auth, id)} className="rounded-xl border border-slate-200 bg-slate-50 p-2 text-slate-700 hover:bg-slate-100 transition shadow-sm" title="طباعة إذن الصرف الرسمي">
                              <Printer className="h-4 w-4 text-emerald-600" />
                            </button>
                            {isDraft ? (
                              <>
                                <button type="button" onClick={() => editIssue(id)} className="rounded-xl border border-amber-300 bg-amber-50 p-2 text-amber-900 hover:bg-amber-100 transition shadow-sm" title="تعديل إذن الصرف">
                                  <Edit3 className="h-4 w-4 text-amber-600" />
                                </button>
                                <button type="button" onClick={() => deleteIssue(id, String(r.issueVoucherNo ?? id))} className="rounded-xl border border-rose-300 bg-rose-50 p-2 text-rose-800 hover:bg-rose-100 transition shadow-sm" title="حذف إذن الصرف نهائياً">
                                  <Trash2 className="h-4 w-4 text-rose-600" />
                                </button>
                                <button type="button" onClick={() => approveIssue(id)} className="rounded-xl bg-emerald-600 px-3 py-1.5 text-xs font-black text-white hover:bg-emerald-700 transition shadow-sm" title="اعتماد وخصم FEFO">
                                  اعتماد
                                </button>
                              </>
                            ) : (
                              String(r.issueStatus ?? '').toUpperCase() !== 'CANCELLED' && (
                                <button type="button" onClick={() => cancelIssue(id, String(r.issueVoucherNo ?? id))} className="rounded-xl border border-slate-200 bg-slate-50 px-2.5 py-1 text-xs font-black text-slate-600 hover:bg-rose-50 hover:text-rose-700 hover:border-rose-300 transition" title="إلغاء إذن الصرف">
                                  إلغاء
                                </button>
                              )
                            )}
                          </div>
                        </td>
                      </tr>
                    );
                  })}
                  {issues.length === 0 && (
                    <tr>
                      <td colSpan={9} className="p-8 text-center text-slate-400 font-bold">
                        لا توجد أذونات صرف مسجلة حالياً
                      </td>
                    </tr>
                  )}
                </tbody>
              </table>
            </div>
          </Panel>
        </div>
      )}

      {screen === 'returns' && renderInventoryVoucherScreen('returns', 'مرتجعات المخزون', 'إنشاء مرتجع لمورد أو من قسم/مريض. لا يتغير الرصيد إلا بعد اعتماد السند.', advancedInventory?.returns ?? [], 'returnVoucherID', 'returnStatus')}
      {screen === 'transfers' && renderInventoryVoucherScreen('transfers', 'تحويل بين المخازن', 'نقل كمية من مخزن إلى آخر مع تسجيل حركة خروج ودخول عند الاعتماد.', advancedInventory?.transfers ?? [], 'transferVoucherID', 'transferStatus')}
      {screen === 'adjustments' && renderInventoryVoucherScreen('adjustments', 'الجرد والتسويات', 'تسجيل رصيد النظام والرصيد الفعلي، ثم اعتماد الفرق كحركة مخزنية مراقبة.', advancedInventory?.adjustments ?? [], 'stockAdjustmentVoucherID', 'adjustmentStatus')}
      {screen === 'disposals' && renderInventoryVoucherScreen('disposals', 'إهلاك الأصناف', 'إهلاك الأصناف المنتهية أو التالفة أو الملوثة مع خصم الرصيد بعد الاعتماد.', advancedInventory?.disposals ?? [], 'disposalVoucherID', 'disposalStatus')}
      {screen === 'movements' && <Panel><SectionRows title="حركة المخزون التفصيلية" rows={dashboard?.recentMovements ?? []} /></Panel>}
      {screen === 'alerts' && <div className="grid gap-6 xl:grid-cols-2"><Panel><SectionRows title="أصناف حرجة أو نافدة" rows={dashboard?.items ?? []} /></Panel><Panel><SectionRows title="تشغيلات منتهية أو قاربت الانتهاء" rows={dashboard?.expiringBatches ?? []} /></Panel></div>}
      {screen === 'reports' && <Panel><SectionRows title="استهلاك المرضى" rows={reports?.patientConsumption ?? []} /><SectionRows title="تكلفة الجلسات" rows={reports?.sessionCosts ?? []} /><SectionRows title="استهلاك الأطباء" rows={reports?.doctorConsumption ?? []} /><SectionRows title="استهلاك الأجهزة" rows={reports?.machineConsumption ?? []} /><SectionRows title="أعلى الأصناف استهلاكًا" rows={reports?.topConsumedItems ?? []} /><SectionRows title="رصيد وتقييم المخزون" rows={reports?.stock ?? []} /></Panel>}

      {screen === 'audit' && (
        <Panel>
          <div className="flex flex-wrap items-center justify-between gap-3 mb-4">
            <div>
              <h3 className="text-xl font-black text-slate-900">سجل تدقيق وحركات العمليات المخزنية</h3>
              <p className="text-xs font-bold text-slate-500">متابعة وتدقيق فوري لكافة حركات الإضافة والتعديل والحذف والاعتماد والإلغاء مع بيان المستخدم المنفذ والتاريخ بالدقيقة والثانية.</p>
            </div>
            <button type="button" onClick={() => {
              notify('تم تحديث سجل التدقيق', async () => {
                setAuditLogs(await api<ApiRow[]>('/api/inventory/audit', {}, auth.token));
              });
            }} className="btn-secondary">
              تحديث السجل
            </button>
          </div>
          <div className="overflow-x-auto rounded-2xl border border-slate-200">
            <table className="w-full text-right text-xs">
              <thead className="bg-slate-100 text-slate-900 font-black">
                <tr>
                  <th className="p-3 w-12 text-center">#</th>
                  <th className="p-3">التاريخ والوقت</th>
                  <th className="p-3">المستخدم المنفذ</th>
                  <th className="p-3">نوع الإجراء</th>
                  <th className="p-3">السند / الكيان</th>
                  <th className="p-3">رقم المرجع ID</th>
                  <th className="p-3">تفاصيل وملاحظات</th>
                </tr>
              </thead>
              <tbody className="divide-y divide-slate-100 bg-white font-medium">
                {auditLogs.map((log, idx) => {
                  const action = String(log.actionName || '');
                  let badgeClass = 'bg-slate-100 text-slate-800';
                  if (action.includes('CREATE')) badgeClass = 'bg-emerald-100 text-emerald-900';
                  else if (action.includes('UPDATE')) badgeClass = 'bg-amber-100 text-amber-900';
                  else if (action.includes('DELETE') || action.includes('DEACTIVATE')) badgeClass = 'bg-rose-100 text-rose-900';
                  else if (action.includes('APPROVE')) badgeClass = 'bg-sky-100 text-sky-900';
                  else if (action.includes('CANCEL')) badgeClass = 'bg-slate-200 text-slate-700';

                  return (
                    <tr key={String(log.auditLogID || idx)} className="hover:bg-slate-50/80 transition">
                      <td className="p-3 text-center text-slate-400 font-bold">{idx + 1}</td>
                      <td className="p-3 text-slate-600 font-mono font-bold whitespace-nowrap">
                        {log.timestamp ? new Date(String(log.timestamp)).toLocaleString('ar-LY') : '-'}
                      </td>
                      <td className="p-3 text-slate-900 font-black">
                        {String(log.userName || log.loginName || 'مستخدم النظام')}
                      </td>
                      <td className="p-3">
                        <span className={`rounded-full px-2.5 py-0.5 text-xs font-black ${badgeClass}`}>
                          {action}
                        </span>
                      </td>
                      <td className="p-3 font-mono font-bold text-slate-600">{String(log.entityName || '-')}</td>
                      <td className="p-3 font-mono font-bold text-sky-700">#{String(log.entityID || '-')}</td>
                      <td className="p-3 text-slate-600 max-w-xs truncate">{String(log.newValue || log.oldValue || '-')}</td>
                    </tr>
                  );
                })}
                {auditLogs.length === 0 && (
                  <tr>
                    <td colSpan={7} className="p-8 text-center text-slate-400 font-bold">
                      لا توجد عمليات مسجلة في سجل التدقيق حالياً
                    </td>
                  </tr>
                )}
              </tbody>
            </table>
          </div>
        </Panel>
      )}
      {screen === 'bags' && <div className="grid gap-6 xl:grid-cols-[420px_1fr]"><Panel><h3 className="mb-4 text-lg font-black">شنطة الدواء الشهرية</h3><form className="grid gap-3" onSubmit={(e) => { e.preventDefault(); notify('تم إنشاء شنطة الدواء', () => api('/api/pharmacy/bags', { method: 'POST', body: JSON.stringify({ patientId: bagPatientId, bagYear: new Date().getFullYear(), bagMonth: new Date().getMonth() + 1, prescribedByStaffId: auth.user.staffId, expectedPickupDate: new Date().toISOString().slice(0, 10) }) }, auth.token)) }}><select className="input" value={bagPatientId} onChange={(e) => setBagPatientId(Number(e.target.value) || '')}><option value="">اختر المريض</option>{lookups?.patients.map((p) => <option key={p.id} value={p.id}>{p.name}</option>)}</select><button className="btn-primary">إنشاء شنطة الشهر</button></form></Panel><Panel><SectionRows title="شنط الدواء الشهرية" rows={bags} /></Panel></div>}
      {screen === 'bags' && <Panel><h3 className="mb-4 text-lg font-black">إضافة أصناف إلى شنطة الدواء</h3><form className="grid gap-3 md:grid-cols-5" onSubmit={(e) => { e.preventDefault(); notify('تمت إضافة الصنف إلى الشنطة', () => api('/api/pharmacy/bag-items', { method: 'POST', body: JSON.stringify({ ...bagItem, medicationBagId: normalizeNumber(bagItem.medicationBagId), inventoryItemId: normalizeNumber(bagItem.inventoryItemId), inventoryLocationId: normalizeNumber(bagItem.inventoryLocationId) || defaultLocationId, unitId: normalizeNumber(bagItem.unitId), quantity: normalizeNumber(bagItem.quantity) }) }, auth.token)) }}><select className="input" value={bagItem.medicationBagId} onChange={(e) => setBagItem({ ...bagItem, medicationBagId: Number(e.target.value) || '' })}><option value="">اختر الشنطة</option>{bags.map((b) => <option key={String(b.medicationBagID)} value={Number(b.medicationBagID)}>{String(b.bagNo ?? '')} - {String(b.patientName ?? b.fullNameAr ?? '')}</option>)}</select><select className="input" value={bagItem.inventoryItemId} onChange={(e) => setBagItem({ ...bagItem, inventoryItemId: Number(e.target.value) || '' })}><option value="">الصنف</option>{itemOptions.map((x) => <option key={itemId(x)} value={itemId(x)}>{String(x.itemNameAr ?? x.name ?? '')}</option>)}</select><input className="input" type="number" value={bagItem.quantity} onChange={(e) => setBagItem({ ...bagItem, quantity: Number(e.target.value) || '' })} placeholder="الكمية" /><input className="input" value={bagItem.doseText} onChange={(e) => setBagItem({ ...bagItem, doseText: e.target.value })} placeholder="الجرعة" /><button className="btn-primary">إضافة للشنطة</button></form></Panel>}
      {screen === 'bags' && (
        <Panel>
          <div className="mb-4 flex flex-col gap-3 md:flex-row md:items-center md:justify-between">
            <h3 className="text-lg font-black">لوحة شنط الشهر</h3>
            {/* Scan the patient's card (or type a file no) to show only that patient's bags before handing them over. */}
            <div className="flex flex-wrap items-center gap-2">
              <input className="input w-72" value={bagScan} onChange={(e) => setBagScan(e.target.value)} placeholder="امسح بطاقة المريض أو اكتب رقم الملف" />
              {bagScanFileNo && <button type="button" className="btn-secondary" onClick={() => setBagScan('')}>عرض الكل</button>}
            </div>
          </div>
          {bagScanFileNo && <p className="mb-3 rounded-2xl bg-sky-50 p-3 text-sm font-bold text-sky-800">{boardBags.length ? `شنط المريض صاحب الملف ${bagScanFileNo}: ${boardBags.length}` : `لا توجد شنط لصاحب الملف ${bagScanFileNo}`}</p>}
          {dueBags.length > 0 && <div className="mb-4"><SectionRows title="اقترب موعد الاستلام" rows={dueBags} /></div>}
          <div className="grid gap-4 lg:grid-cols-3">
            {([
              ['بانتظار التحضير', ['DRAFT', 'APPROVED'], 'border-amber-200 bg-amber-50'],
              ['جاهزة للتسليم', ['PREPARED', 'READY'], 'border-sky-200 bg-sky-50'],
              ['سُلّمت', ['DISPENSED', 'DELIVERED'], 'border-emerald-200 bg-emerald-50'],
            ] as const).map(([title, codes, tone]) => {
              const column = boardBags.filter((b) => (codes as readonly string[]).includes(String(b.statusCode ?? '')))
              return (
                <div key={title} className={`rounded-2xl border p-3 ${tone}`}>
                  <h4 className="mb-3 font-black">{title} <span className="text-slate-500">({column.length})</span></h4>
                  <div className="grid max-h-[520px] gap-2 overflow-y-auto">
                    {column.map((b) => {
                      const id = Number(b.medicationBagID)
                      const code = String(b.statusCode ?? '')
                      return (
                        <div key={id} className="rounded-xl bg-white p-3 shadow-sm">
                          <b className="block">{String(b.patientName ?? b.fullNameAr ?? '')}</b>
                          <span className="block text-xs text-slate-500">{String(b.bagNo ?? '')} — {String(b.itemCount ?? 0)} أصناف{b.nextPickupDate ? ` — الاستلام ${String(b.nextPickupDate).slice(0, 10)}` : ''}</span>
                          <div className="mt-2 flex flex-wrap gap-2">
                            {(code === 'DRAFT' || code === 'APPROVED') && <button className="btn-primary" onClick={() => prepareBag(id)}>تجهيز</button>}
                            {(code === 'PREPARED' || code === 'READY') && <button className="btn-primary" onClick={() => deliverBag(id)}>تسليم وخصم</button>}
                            <button className="btn-secondary" onClick={() => printBag(id)}>طباعة</button>
                          </div>
                        </div>
                      )
                    })}
                    {!column.length && <p className="rounded-xl bg-white/70 p-3 text-center text-xs font-bold text-slate-500">لا توجد شنط</p>}
                  </div>
                </div>
              )
            })}
          </div>
        </Panel>
      )}
    </div>
  )
}
