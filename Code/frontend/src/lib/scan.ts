// Reading what a barcode/QR scanner types. USB and Bluetooth scanners act as a keyboard:
// they type the code and press Enter, so any text box can receive a scan.
//
// The patient card QR holds the card data as JSON (it includes "fileNo"); the short
// card reference is "NEPHROCARE|PATIENT|<file no>". Both resolve to the patient's file number.
export function patientFileNoFromScan(text: string): string | null {
  const value = text.trim()
  if (!value) return null
  const reference = /^NEPHROCARE\|PATIENT\|(.+)$/i.exec(value)
  if (reference) return reference[1].trim() || null
  if (value.startsWith('{')) {
    try {
      const data = JSON.parse(value) as { fileNo?: unknown }
      return typeof data.fileNo === 'string' && data.fileNo.trim() ? data.fileNo.trim() : null
    } catch {
      return null
    }
  }
  return null
}
