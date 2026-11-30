import type { Country } from './api/types'

// Checks the typed text against the currency's exponent, without converting it to a
// number. Everything else about the amount is validated by the server.
export function salaryDecimalsError(salary: string, country: Country | undefined) {
  const [, fraction] = salary.trim().split('.')
  if (!country || fraction === undefined) return undefined

  const { currency, exponent } = country
  if (exponent === 0) return `${currency} allows no decimal places`
  if (fraction.length > exponent) return `${currency} allows at most ${exponent} decimal places`

  return undefined
}

// Orders two amounts of one currency without converting them to floats. The API gives
// each the same number of decimals, so their digits are whole numbers of minor units.
export function compareAmounts(first: string, second: string) {
  const difference = BigInt(first.replace('.', '')) - BigInt(second.replace('.', ''))
  if (difference === 0n) return 0

  return difference > 0n ? 1 : -1
}
