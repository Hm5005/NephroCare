import { useEffect, useRef, useState } from 'react'
import { dialogEvent, setDialogHostMounted } from '../lib/dialogs'
import type { DialogRequest } from '../lib/dialogs'

// Shows one confirm / reason dialog at a time (see lib/dialogs.ts). Enter confirms, Escape cancels.
export function DialogHost() {
  const [queue, setQueue] = useState<DialogRequest[]>([])
  const [reason, setReason] = useState('')
  const inputRef = useRef<HTMLTextAreaElement | null>(null)
  const confirmRef = useRef<HTMLButtonElement | null>(null)
  const current = queue[0]

  useEffect(() => {
    setDialogHostMounted(true)
    const onRequest = (event: Event) => {
      const request = (event as CustomEvent<DialogRequest>).detail
      setQueue((items) => [...items, request])
    }
    window.addEventListener(dialogEvent, onRequest)
    return () => {
      setDialogHostMounted(false)
      window.removeEventListener(dialogEvent, onRequest)
    }
  }, [])

  useEffect(() => {
    if (!current) return
    const focusTarget = current.kind === 'reason' ? inputRef.current : confirmRef.current
    focusTarget?.focus()
  }, [current])

  if (!current) return null

  const close = (value: boolean | string | null) => {
    current.resolve(value)
    setReason('')
    setQueue((items) => items.slice(1))
  }
  const tooShort = current.kind === 'reason' && reason.trim().length < (current.minLength ?? 3)
  const submit = () => {
    if (current.kind === 'reason') {
      if (!tooShort) close(reason.trim())
    } else close(true)
  }

  return (
    <div
      className="fixed inset-0 z-[100] grid place-items-center bg-slate-900/40 p-4"
      role="dialog"
      aria-modal="true"
      onKeyDown={(event) => {
        if (event.key === 'Escape') close(current.kind === 'reason' ? null : false)
        if (event.key === 'Enter' && current.kind === 'confirm') { event.preventDefault(); submit() }
      }}
    >
      <div className="w-full max-w-md rounded-[1.35rem] bg-white p-5 text-right shadow-2xl">
        <h3 className="text-lg font-black text-slate-900">{current.title ?? (current.kind === 'reason' ? 'السبب مطلوب' : 'تأكيد')}</h3>
        <p className="mt-2 whitespace-pre-line text-sm font-bold leading-7 text-slate-600">{current.message}</p>
        {current.kind === 'reason' && (
          <>
            <textarea
              ref={inputRef}
              className="input mt-3 min-h-24"
              value={reason}
              onChange={(event) => setReason(event.target.value)}
              placeholder="اكتب السبب هنا"
            />
            {tooShort && reason.length > 0 && <p className="mt-1 text-xs font-bold text-rose-600">اكتب {current.minLength ?? 3} أحرف على الأقل.</p>}
          </>
        )}
        <div className="mt-5 flex justify-end gap-2">
          <button type="button" className="btn-secondary" onClick={() => close(current.kind === 'reason' ? null : false)}>تراجع</button>
          <button
            ref={confirmRef}
            type="button"
            disabled={tooShort}
            onClick={submit}
            className={current.danger ? 'rounded-2xl bg-rose-600 px-5 py-2.5 text-sm font-black text-white hover:bg-rose-700 disabled:opacity-50' : 'btn-primary'}
          >
            {current.confirmLabel ?? (current.kind === 'reason' ? 'متابعة' : 'نعم، تابع')}
          </button>
        </div>
      </div>
    </div>
  )
}
