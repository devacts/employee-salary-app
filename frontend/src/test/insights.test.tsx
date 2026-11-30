import { screen, within } from '@testing-library/react'
import type { UserEvent } from '@testing-library/user-event'
import { http, HttpResponse } from 'msw'
import { beforeEach, describe, expect, it } from 'vitest'
import {
  emptyJapanSummary,
  headcountHandler,
  indiaSummary,
  japanSummary,
  meta,
  metaHandler,
} from './fixtures'
import { renderApp } from './renderApp'
import { server } from './server'

function summaryHandler(summary: { country_code: string }) {
  return http.get(`/api/v1/insights/countries/${summary.country_code}`, () =>
    HttpResponse.json({ data: summary }),
  )
}

async function selectCountry(user: UserEvent, name: string) {
  await screen.findByRole('option', { name })
  await user.selectOptions(screen.getByLabelText(/^country/i), name)
}

// The text of every cell, row by row, including header cells.
function cellTexts(rows: HTMLElement[]) {
  return rows.map((row) =>
    Array.from(row.querySelectorAll('th, td'), (cell) => cell.textContent),
  )
}

// The rows below the column headings.
function bodyRows(table: HTMLElement) {
  return within(table).getAllByRole('row').slice(1)
}

function expectFigures(table: HTMLElement, figures: [RegExp, string][]) {
  for (const [label, value] of figures) {
    const row = within(table).getByRole('row', { name: label })

    expect(within(row).getByRole('cell', { name: value })).toBeInTheDocument()
  }
}

describe('insights page', () => {
  beforeEach(() => server.use(metaHandler, headcountHandler))

  it('INS-HC-02: a table shows the headcount per country and the total, with no salaries', async () => {
    renderApp('/insights')

    const table = await screen.findByRole('table', { name: 'Headcount by country' })
    await within(table).findByRole('row', { name: /Total/ })

    expect(cellTexts(bodyRows(table))).toEqual([
      ['India', '6'],
      ['Japan', '2'],
      ['United States', '0'],
      ['Total', '8'],
    ])
    expect(table).not.toHaveTextContent(/[₹¥$]|salary/i)
  })

  it('INS-CTRY-07: picking a country shows headcount, min, max, average and median in its currency', async () => {
    server.use(summaryHandler(indiaSummary))
    const { user } = renderApp('/insights')
    await screen.findByRole('option', { name: 'India' })
    expect(screen.getByLabelText(/^country/i)).toHaveValue('')
    expect(screen.queryByRole('table', { name: 'Pay summary' })).not.toBeInTheDocument()

    await selectCountry(user, 'India')

    const summary = await screen.findByRole('table', { name: 'Pay summary' })
    expect(screen.getByRole('heading', { name: /INR/ })).toBeInTheDocument()
    expectFigures(summary, [
      [/headcount/i, '6'],
      [/min/i, '₹450,000.00'],
      [/max/i, '₹90,071,992,547,409.93'],
      [/average/i, '₹2,310,455.82'],
      [/median/i, '₹1,950,000.50'],
    ])
  })

  it('INS-CTRY-07: a JPY summary renders without decimals', async () => {
    server.use(summaryHandler(japanSummary))
    const { user } = renderApp('/insights')

    await selectCountry(user, 'Japan')

    const summary = await screen.findByRole('table', { name: 'Pay summary' })
    expect(screen.getByRole('heading', { name: /JPY/ })).toBeInTheDocument()
    expectFigures(summary, [
      [/min/i, '¥4,000,000'],
      [/max/i, '¥9,000,000'],
      [/average/i, '¥6,500,000'],
      [/median/i, '¥6,500,000'],
    ])
    const titles = screen.getByRole('table', { name: 'Job titles' })
    expect(cellTexts(bodyRows(titles))[0]).toEqual([
      'Product Designer',
      '2',
      '¥4,000,000',
      '¥9,000,000',
      '¥6,500,000',
    ])
  })

  it('INS-CTRY-04: a country with no active employees shows an empty state', async () => {
    server.use(summaryHandler(emptyJapanSummary))
    const { user } = renderApp('/insights')

    await selectCountry(user, 'Japan')

    expect(await screen.findByText(/no active employees in japan/i)).toBeInTheDocument()
    expect(screen.queryByRole('table', { name: 'Pay summary' })).not.toBeInTheDocument()
    expect(screen.queryByRole('table', { name: 'Job titles' })).not.toBeInTheDocument()
  })

  it('INS-TITLE-04: every job title is listed, with headcount 0 and "—" where there is no data', async () => {
    server.use(summaryHandler(indiaSummary))
    const { user } = renderApp('/insights')

    await selectCountry(user, 'India')

    const titles = await screen.findByRole('table', { name: 'Job titles' })
    expect(cellTexts(bodyRows(titles))).toEqual([
      ['Product Designer', '0', '—', '—', '—'],
      ['Software Engineer', '6', '₹450,000.00', '₹90,071,992,547,409.93', '₹2,310,455.82'],
    ])
  })

  it('INS-TITLE-04: job titles sort by average amount, both ways, with no-data titles last', async () => {
    // Text order would put 900000.00 above 10000000.00, and three averages differ only
    // in their decimals.
    const averages: [string, string | null][] = [
      ['Account Executive', '1200000.00'],
      ['Data Analyst', '900000.00'],
      ['Engineering Manager', '10000000.00'],
      ['HR Business Partner', null],
      ['Product Designer', '900000.50'],
      ['Software Engineer', '900000.05'],
    ]
    const jobTitles = averages.map(([title]) => ({ title, department: 'Any' }))
    const withData = averages.flatMap(([title, average]) =>
      average === null
        ? []
        : [
            {
              job_title: title,
              department: 'Any',
              headcount: 1,
              salary: {
                min: { amount: '100000.00', currency: 'INR' },
                max: { amount: '20000000.00', currency: 'INR' },
                average: { amount: average, currency: 'INR' },
              },
            },
          ],
    )
    server.use(
      http.get('/api/v1/meta', () =>
        HttpResponse.json({ data: { ...meta, job_titles: jobTitles } }),
      ),
      summaryHandler({ ...indiaSummary, job_titles: withData } as typeof indiaSummary),
    )
    const { user } = renderApp('/insights')
    await selectCountry(user, 'India')
    const titles = await screen.findByRole('table', { name: 'Job titles' })
    const shownTitles = () => cellTexts(bodyRows(titles)).map(([title]) => title)
    const averageHeading = within(titles).getByRole('columnheader', { name: /average/i })
    const sortButton = within(averageHeading).getByRole('button', { name: /average/i })
    expect(shownTitles()).toEqual(averages.map(([title]) => title))

    await user.click(sortButton)

    expect(averageHeading).toHaveAttribute('aria-sort', 'descending')
    expect(shownTitles()).toEqual([
      'Engineering Manager',
      'Account Executive',
      'Product Designer',
      'Software Engineer',
      'Data Analyst',
      'HR Business Partner',
    ])

    await user.click(sortButton)

    expect(averageHeading).toHaveAttribute('aria-sort', 'ascending')
    expect(shownTitles()).toEqual([
      'Data Analyst',
      'Software Engineer',
      'Product Designer',
      'Account Executive',
      'Engineering Manager',
      'HR Business Partner',
    ])
  })
})
