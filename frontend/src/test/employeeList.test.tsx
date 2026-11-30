import { screen, within } from '@testing-library/react'
import { http, HttpResponse } from 'msw'
import { beforeEach, describe, expect, it } from 'vitest'
import { asha, employeeList, kenji, metaHandler } from './fixtures'
import { renderApp } from './renderApp'
import { server } from './server'

describe('employee list', () => {
  beforeEach(() => server.use(metaHandler))

  it('EMP-LIST-08: each row shows name, job title, country, salary with its currency and status', async () => {
    server.use(
      http.get('/api/v1/employees', () => HttpResponse.json(employeeList([asha]))),
    )

    renderApp('/employees')

    const row = await screen.findByRole('row', { name: /Asha Rao/ })
    for (const text of ['Asha Rao', 'Software Engineer', 'India', '₹2,400,000.50', 'Active']) {
      expect(await within(row).findByRole('cell', { name: text })).toBeInTheDocument()
    }
  })

  it('EMP-LIST-08: a JPY salary renders without decimals', async () => {
    server.use(
      http.get('/api/v1/employees', () => HttpResponse.json(employeeList([kenji]))),
    )

    renderApp('/employees')

    const row = await screen.findByRole('row', { name: /Kenji Sato/ })
    expect(within(row).getByRole('cell', { name: '¥1,500,000' })).toBeInTheDocument()
  })

  it('EMP-LIST-07: shows an empty state whose "Clear filters" brings the employees back', async () => {
    server.use(
      http.get('/api/v1/employees', ({ request }) => {
        const params = new URL(request.url).searchParams
        const filtered = params.has('q') || params.has('country_code')

        return HttpResponse.json(employeeList(filtered ? [] : [asha]))
      }),
    )
    const { user } = renderApp('/employees')
    await screen.findByRole('row', { name: /Asha Rao/ })
    await screen.findByRole('option', { name: 'Japan' })

    await user.selectOptions(screen.getByLabelText(/^country/i), 'JP')
    await user.type(screen.getByLabelText(/search/i), 'zzz')

    expect(await screen.findByText(/no employees match/i)).toBeInTheDocument()

    await user.click(screen.getByRole('button', { name: 'Clear filters' }))

    expect(await screen.findByRole('row', { name: /Asha Rao/ })).toBeInTheDocument()
    expect(screen.getByLabelText(/search/i)).toHaveValue('')
    expect(screen.getByLabelText(/^country/i)).toHaveValue('')
    expect(screen.queryByText(/no employees match/i)).not.toBeInTheDocument()
  })

  it('API errors: a response that is not the error envelope shows a generic message', async () => {
    server.use(
      http.get('/api/v1/employees', () =>
        HttpResponse.html('<h1>Internal Server Error</h1>', { status: 500 }),
      ),
    )

    renderApp('/employees')

    expect(await screen.findByText(/something went wrong/i)).toBeInTheDocument()
    expect(screen.queryByText(/internal server error/i)).not.toBeInTheDocument()
  })
})
