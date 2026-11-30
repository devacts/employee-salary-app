import type { Meta, Money } from './api/types'

// The amount is passed to Intl as a string, so it is never rounded through a float (ADR 0003).
export function formatMoney({ amount, currency }: Money) {
  const formatter = new Intl.NumberFormat('en-US', { style: 'currency', currency })

  return formatter.format(amount as Intl.StringNumericLiteral)
}

// "full_time" → "Full time"
export function humanize(value: string) {
  const words = value.replaceAll('_', ' ')

  return words.charAt(0).toUpperCase() + words.slice(1)
}

export function countryName(meta: Meta | undefined, code: string) {
  return meta?.countries.find((country) => country.code === code)?.name ?? code
}
