import type { SVGProps } from 'react'

// The «مِراس» logo mark: a kidney, drawn like the lucide icons (24x24, stroke, currentColor).
export function KidneyIcon({ className = 'h-6 w-6', ...props }: SVGProps<SVGSVGElement>) {
  return (
    <svg viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth={2} strokeLinecap="round" strokeLinejoin="round" aria-hidden="true" className={className} {...props}>
      <path d="M13.5 2.5c3.6 0 6 4.2 6 9.5s-2.4 9.5-6 9.5c-3 0-5.2-2-5.2-4.6 0-1.6 1-2.5 2.2-3.1.9-.5.9-1.4 0-1.9-1.2-.6-2.2-1.5-2.2-3.1 0-3.8 2.2-6.3 5.2-6.3z" />
      <path d="M10.6 12.3c-2.4.4-3.8 2-4.2 4.4L5.6 21.5" />
      <path d="M15.5 7.5c1 1.2 1.5 2.7 1.5 4.5" />
    </svg>
  )
}
