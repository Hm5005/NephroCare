// In-app replacements for window.confirm / window.prompt, styled like the rest of the system.
// Any screen calls askConfirm / askReason; the single <DialogHost /> mounted in App shows the dialog.

export type DialogRequest = {
  kind: 'confirm' | 'reason'
  message: string
  title?: string
  confirmLabel?: string
  danger?: boolean
  minLength?: number
  resolve: (value: boolean | string | null) => void
}

export const dialogEvent = 'nephrocare:dialog'

let hostMounted = false
export function setDialogHostMounted(mounted: boolean) {
  hostMounted = mounted
}

// Destructive wording gets the red button automatically.
const looksDangerous = (message: string) => /حذف|إلغاء|إيقاف|نهائي/.test(message)

export function askConfirm(message: string, options: { title?: string; confirmLabel?: string; danger?: boolean } = {}): Promise<boolean> {
  if (!hostMounted) return Promise.resolve(window.confirm(message))
  return new Promise((resolve) => {
    window.dispatchEvent(new CustomEvent<DialogRequest>(dialogEvent, {
      detail: { kind: 'confirm', message, danger: options.danger ?? looksDangerous(message), ...options, resolve: (value) => resolve(value === true) },
    }))
  })
}

/** Asks for a written reason. Resolves to the trimmed text, or null when cancelled. */
export function askReason(message: string, options: { title?: string; confirmLabel?: string; minLength?: number } = {}): Promise<string | null> {
  if (!hostMounted) {
    const value = window.prompt(message)?.trim()
    return Promise.resolve(value ? value : null)
  }
  return new Promise((resolve) => {
    window.dispatchEvent(new CustomEvent<DialogRequest>(dialogEvent, {
      detail: { kind: 'reason', message, minLength: options.minLength ?? 3, ...options, resolve: (value) => resolve(typeof value === 'string' ? value : null) },
    }))
  })
}
