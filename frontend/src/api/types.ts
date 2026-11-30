// Shapes from docs/spec/api.md. Money amounts are decimal strings, never numbers.

export interface Money {
  amount: string
  currency: string
}

export type EmploymentType = 'full_time' | 'part_time' | 'contract'
export type EmployeeStatus = 'active' | 'terminated'

export interface Employee {
  id: number
  first_name: string
  last_name: string
  full_name: string
  email: string
  job_title: string
  department: string
  country_code: string
  salary: Money
  employment_type: EmploymentType
  hire_date: string
  status: EmployeeStatus
  terminated_on: string | null
  created_at: string
  updated_at: string
}

// The writable attributes of an employee, as a request body.
export interface EmployeeInput {
  first_name: string
  last_name: string
  email: string
  job_title: string
  country_code: string
  salary: string
  employment_type: string
  hire_date: string
}

export interface Country {
  code: string
  name: string
  currency: string
  exponent: number
}

export interface Meta {
  countries: Country[]
  job_titles: { title: string; department: string }[]
  departments: string[]
  employment_types: EmploymentType[]
  statuses: EmployeeStatus[]
}

export interface CountryHeadcount {
  country_code: string
  country_name: string
  currency: string
  headcount: number
}

export interface HeadcountTotal {
  total_headcount: number
}

// Every figure is null when the country has no active employees.
export interface CountrySummary extends CountryHeadcount {
  salary: Record<'min' | 'max' | 'average' | 'median', Money | null>
  job_titles: {
    job_title: string
    department: string
    headcount: number
    salary: Record<'min' | 'max' | 'average', Money>
  }[]
}

export interface Pagination {
  page: number
  per_page: number
  total_count: number
  total_pages: number
}

export interface Success<Data, ResponseMeta = undefined> {
  data: Data
  meta: ResponseMeta
}

export type ErrorDetails = Record<string, string[]>

export interface ErrorEnvelope {
  error: { code: string; message: string; details?: ErrorDetails }
}
