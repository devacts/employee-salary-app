import { http, HttpResponse } from 'msw'

// API responses shaped as in docs/spec/api.md.
export const meta = {
  countries: [
    { code: 'IN', name: 'India', currency: 'INR', exponent: 2 },
    { code: 'JP', name: 'Japan', currency: 'JPY', exponent: 0 },
    { code: 'US', name: 'United States', currency: 'USD', exponent: 2 },
  ],
  job_titles: [
    { title: 'Product Designer', department: 'Design' },
    { title: 'Software Engineer', department: 'Engineering' },
  ],
  departments: ['Design', 'Engineering'],
  employment_types: ['full_time', 'part_time', 'contract'],
  statuses: ['active', 'terminated'],
}

export const asha = {
  id: 7,
  first_name: 'Asha',
  last_name: 'Rao',
  full_name: 'Asha Rao',
  email: 'asha.rao@example.com',
  job_title: 'Software Engineer',
  department: 'Engineering',
  country_code: 'IN',
  salary: { amount: '2400000.50', currency: 'INR' },
  employment_type: 'full_time',
  hire_date: '2021-04-12',
  status: 'active',
  terminated_on: null as string | null,
  created_at: '2026-11-27T08:30:00Z',
  updated_at: '2026-11-27T08:30:00Z',
}

export const kenji = {
  ...asha,
  id: 8,
  first_name: 'Kenji',
  last_name: 'Sato',
  full_name: 'Kenji Sato',
  email: 'kenji.sato@example.com',
  job_title: 'Product Designer',
  department: 'Design',
  country_code: 'JP',
  salary: { amount: '1500000', currency: 'JPY' },
}

export const terminatedAsha = {
  ...asha,
  status: 'terminated',
  terminated_on: '2026-11-20',
}

export function employeeList(employees: (typeof asha)[]) {
  return {
    data: employees,
    meta: {
      page: 1,
      per_page: 25,
      total_count: employees.length,
      total_pages: employees.length === 0 ? 0 : 1,
    },
  }
}

export const metaHandler = http.get('/api/v1/meta', () =>
  HttpResponse.json({ data: meta }),
)

export const headcountOverview = {
  data: [
    { country_code: 'IN', country_name: 'India', currency: 'INR', headcount: 6 },
    { country_code: 'JP', country_name: 'Japan', currency: 'JPY', headcount: 2 },
    { country_code: 'US', country_name: 'United States', currency: 'USD', headcount: 0 },
  ],
  meta: { total_headcount: 8 },
}

export const headcountHandler = http.get('/api/v1/insights/countries', () =>
  HttpResponse.json(headcountOverview),
)

const inr = (amount: string) => ({ amount, currency: 'INR' })
const jpy = (amount: string) => ({ amount, currency: 'JPY' })

// The max is too large for a float to hold exactly, so rounding through one would show.
export const indiaSummary = {
  country_code: 'IN',
  country_name: 'India',
  currency: 'INR',
  headcount: 6,
  salary: {
    min: inr('450000.00'),
    max: inr('90071992547409.93'),
    average: inr('2310455.82'),
    median: inr('1950000.50'),
  },
  job_titles: [
    {
      job_title: 'Software Engineer',
      department: 'Engineering',
      headcount: 6,
      salary: {
        min: inr('450000.00'),
        max: inr('90071992547409.93'),
        average: inr('2310455.82'),
      },
    },
  ],
}

export const japanSummary = {
  country_code: 'JP',
  country_name: 'Japan',
  currency: 'JPY',
  headcount: 2,
  salary: {
    min: jpy('4000000'),
    max: jpy('9000000'),
    average: jpy('6500000'),
    median: jpy('6500000'),
  },
  job_titles: [
    {
      job_title: 'Product Designer',
      department: 'Design',
      headcount: 2,
      salary: { min: jpy('4000000'), max: jpy('9000000'), average: jpy('6500000') },
    },
  ],
}

export const emptyJapanSummary = {
  ...japanSummary,
  headcount: 0,
  salary: { min: null, max: null, average: null, median: null },
  job_titles: [],
}
