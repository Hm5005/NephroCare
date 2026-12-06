// The «مِراس» logo (public/logo.png, transparent background), shown on a white tile so it reads on dark and coloured panels.
export function BrandLogo({ size = 'h-11 w-11' }: { size?: string }) {
  return (
    <div className={`grid shrink-0 place-items-center rounded-2xl bg-white p-1 shadow-sm ring-1 ring-white/40 ${size}`}>
      <img src="/logo.png" alt="مِراس" className="h-full w-full object-contain" draggable={false} />
    </div>
  )
}
