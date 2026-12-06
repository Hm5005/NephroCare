// Lets any screen open another one without passing callbacks down: the app listens for this event.
// Used by view screens whose "edit" and "new" buttons open the matching tab of the additions screen.

export const navigateEvent = 'nephrocare:navigate'

export type AdditionTab = 'staff' | 'user' | 'machine' | 'item' | 'supplier' | 'location'

export const ADDITION_TABS: AdditionTab[] = ['staff', 'user', 'machine', 'item', 'supplier', 'location']

export function openAddition(tab: AdditionTab, id?: number | null) {
  window.dispatchEvent(new CustomEvent(navigateEvent, { detail: { page: 'additions', id: id ?? null, sessionId: null, tab } }))
}
