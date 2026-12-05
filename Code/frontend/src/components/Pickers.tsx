import { useEffect, useState } from 'react'
import { api, tokenKey } from '../lib/api'
import type { LookupItem, PatientListItem, PatientLookups, SessionListItem } from '../types'

// Pickers that replace typed internal numbers (PatientID, SessionID, ...): the user searches by name or file
// number and picks; the component hands back the internal id as a string, as the old text fields did.

function savedToken() {
  try {
    return (JSON.parse(localStorage.getItem(tokenKey) || 'null') as { token?: string } | null)?.token ?? ''
  } catch {
    return ''
  }
}

type SearchItem = { id: number; title: string; subtitle: string }

function SearchPicker({ value, onChange, placeholder, search }: {
  value: string
  onChange: (id: string) => void
  placeholder: string
  search: (term: string) => Promise<SearchItem[]>
}) {
  const [term, setTerm] = useState('')
  const [hits, setHits] = useState<SearchItem[]>([])
  const [picked, setPicked] = useState<SearchItem | null>(null)

  useEffect(() => {
    const text = term.trim()
    if (picked || text.length < 2) return
    const timer = window.setTimeout(() => { search(text).then(setHits).catch(() => setHits([])) }, 300)
    return () => window.clearTimeout(timer)
    // search is recreated by the parent on every render; the term is what matters
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [term, picked])

  // The parent cleared the value (e.g. after saving): clear the picker too.
  const shownPicked = value ? picked : null

  if (shownPicked) {
    return (
      <div className="input flex items-center justify-between gap-2 bg-sky-50">
        <span className="truncate text-sm font-bold">{shownPicked.title} <small className="text-slate-500">{shownPicked.subtitle}</small></span>
        <button type="button" className="shrink-0 text-xs font-black text-slate-500" onClick={() => { setPicked(null); setTerm(''); onChange('') }}>تغيير</button>
      </div>
    )
  }
  return (
    <div className="relative">
      <input className="input" value={term} onChange={(event) => { setTerm(event.target.value); if (event.target.value.trim().length < 2) setHits([]) }} placeholder={placeholder} />
      {hits.length > 0 && (
        <div className="absolute left-0 right-0 top-full z-30 mt-1 max-h-64 overflow-y-auto rounded-2xl border border-slate-200 bg-white shadow-xl">
          {hits.map((hit) => (
            <button key={hit.id} type="button" className="block w-full border-b border-slate-100 px-3 py-2 text-right text-sm last:border-0 hover:bg-sky-50"
              onClick={() => { setPicked(hit); setHits([]); onChange(String(hit.id)) }}>
              <b>{hit.title}</b> <small className="text-slate-500">{hit.subtitle}</small>
            </button>
          ))}
        </div>
      )}
    </div>
  )
}

/** Search a patient by name, file number, national number or phone. */
export function PatientPicker({ value, onChange, placeholder = 'ابحث عن المريض بالاسم أو رقم الملف' }: { value: string; onChange: (id: string) => void; placeholder?: string }) {
  return (
    <SearchPicker value={value} onChange={onChange} placeholder={placeholder}
      search={async (term) => {
        const data = await api<{ items: PatientListItem[] }>(`/api/patients?search=${encodeURIComponent(term)}&pageSize=10`, {}, savedToken())
        return data.items.map((p) => ({ id: p.patientId, title: p.fullNameAr, subtitle: p.medicalRecordNo }))
      }} />
  )
}

/** Search a session by patient name or session number. */
export function SessionPicker({ value, onChange, placeholder = 'ابحث عن الجلسة باسم المريض أو رقم الجلسة' }: { value: string; onChange: (id: string) => void; placeholder?: string }) {
  return (
    <SearchPicker value={value} onChange={onChange} placeholder={placeholder}
      search={async (term) => {
        const rows = await api<SessionListItem[]>(`/api/sessions?search=${encodeURIComponent(term)}`, {}, savedToken())
        return rows.slice(0, 15).map((s) => ({ id: s.dialysisSessionId, title: s.patientName, subtitle: `${s.sessionNo} — ${String(s.sessionDate).slice(0, 10)} — ${s.statusNameAr}` }))
      }} />
  )
}

function useLookup<T>(path: string, pick: (data: T) => LookupItem[]) {
  const [items, setItems] = useState<LookupItem[]>([])
  useEffect(() => {
    api<T>(path, {}, savedToken()).then((data) => setItems(pick(data))).catch(() => setItems([]))
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [path])
  return items
}

/** Active treatment groups. */
export function GroupSelect({ value, onChange, emptyLabel = 'كل المجموعات' }: { value: string; onChange: (id: string) => void; emptyLabel?: string }) {
  const groups = useLookup<PatientLookups>('/api/patients/lookups', (data) => data.treatmentGroups ?? [])
  return (
    <select className="input" value={value} onChange={(event) => onChange(event.target.value)}>
      <option value="">{emptyLabel}</option>
      {groups.map((group) => <option key={group.id} value={String(group.id)}>{group.name}</option>)}
    </select>
  )
}

/** Machines that are active and free (the same list the session file uses). */
export function MachineSelect({ value, onChange, emptyLabel = 'بدون تحديد جهاز' }: { value: string; onChange: (id: string) => void; emptyLabel?: string }) {
  const machines = useLookup<{ machines?: LookupItem[] }>('/api/sessions/lookups', (data) => data.machines ?? [])
  return (
    <select className="input" value={value} onChange={(event) => onChange(event.target.value)}>
      <option value="">{emptyLabel}</option>
      {machines.map((machine) => <option key={machine.id} value={String(machine.id)}>{machine.name}</option>)}
    </select>
  )
}
