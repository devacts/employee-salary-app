import { screen, waitFor } from '@testing-library/react'
import { http, HttpResponse } from 'msw'
import { beforeEach, describe, expect, it } from 'vitest'
import { asha, metaHandler } from './fixtures'
import { renderApp } from './renderApp'
import { server } from './server'

async function openNewEmployeeForm() {
  const rendered = renderApp('/employees/new')
  // The selects are filled from /meta.
  await screen.findByRole('option', { name: 'India' })

  return rendered
}

describe('employee form', () => {
  beforeEach(() => server.use(metaHandler))

  it('EMP-CREATE-07: shows server errors next to their fields and keeps the input', async () => {
    let body: unknown
    server.use(
      http.post('/api/v1/employees', async ({ request }) => {
        body = await request.json()

        return HttpResponse.json(
          {
            error: {
              code: 'validation_failed',
              message: 'Employee could not be saved',
              details: {
                email: ['has already been taken'],
                job_title: ['is not included in the list'],
                salary: ['must be greater than 0'],
                hire_date: ["can't be in the future"],
              },
            },
          },
          { status: 422 },
        )
      }),
    )
    const { user } = await openNewEmployeeForm()

    await user.type(screen.getByLabelText(/first name/i), '  Asha  ')
    await user.type(screen.getByLabelText(/last name/i), ' Rao ')
    await user.type(screen.getByLabelText(/email/i), 'asha.rao@example.com')
    await user.selectOptions(screen.getByLabelText(/job title/i), 'Software Engineer')
    await user.selectOptions(screen.getByLabelText(/country/i), 'IN')
    await user.type(screen.getByLabelText(/salary/i), ' 2400000.50 ')
    await user.selectOptions(screen.getByLabelText(/employment type/i), 'full_time')
    await user.type(screen.getByLabelText(/hire date/i), '2021-04-12')
    await user.click(screen.getByRole('button', { name: 'Save' }))

    await waitFor(() =>
      expect(screen.getByLabelText(/email/i)).toHaveAccessibleDescription(/has already been taken/),
    )
    expect(screen.getByLabelText(/job title/i)).toHaveAccessibleDescription(/is not included in the list/)
    expect(screen.getByLabelText(/salary/i)).toHaveAccessibleDescription(/must be greater than 0/)
    expect(screen.getByLabelText(/hire date/i)).toHaveAccessibleDescription(/can't be in the future/)

    // Text is trimmed on submit, and the salary travels as a string.
    expect(body).toEqual({
      employee: {
        first_name: 'Asha',
        last_name: 'Rao',
        email: 'asha.rao@example.com',
        job_title: 'Software Engineer',
        country_code: 'IN',
        salary: '2400000.50',
        employment_type: 'full_time',
        hire_date: '2021-04-12',
      },
    })

    expect(screen.getByLabelText(/first name/i)).toHaveDisplayValue(/Asha/)
    expect(screen.getByLabelText(/last name/i)).toHaveDisplayValue(/Rao/)
    expect(screen.getByLabelText(/email/i)).toHaveValue('asha.rao@example.com')
    expect(screen.getByLabelText(/job title/i)).toHaveValue('Software Engineer')
    expect(screen.getByLabelText(/country/i)).toHaveValue('IN')
    expect(screen.getByLabelText(/salary/i)).toHaveDisplayValue(/2400000\.50/)
    expect(screen.getByLabelText(/employment type/i)).toHaveValue('full_time')
    expect(screen.getByLabelText(/hire date/i)).toHaveValue('2021-04-12')
  })

  it('EMP-CREATE-08: salary shows the country currency and rejects decimals beyond its exponent', async () => {
    const sent: unknown[] = []
    server.use(
      http.post('/api/v1/employees', async ({ request }) => {
        sent.push(await request.json())

        return HttpResponse.json({ data: asha }, { status: 201 })
      }),
      http.get('/api/v1/employees/7', () => HttpResponse.json({ data: asha })),
    )
    const { user } = await openNewEmployeeForm()
    const country = screen.getByLabelText(/country/i)
    const salary = screen.getByLabelText(/salary/i)
    const save = screen.getByRole('button', { name: 'Save' })

    await user.selectOptions(country, 'IN')
    expect(salary).toHaveAccessibleName(/salary \(INR\)/i)

    await user.type(salary, '100.555')
    await user.click(save)

    expect(salary).toHaveValue('100.555')
    expect(salary).toHaveAccessibleDescription(/at most 2 decimal places/i)

    // JPY has no minor unit, so even one decimal is too many.
    await user.selectOptions(country, 'JP')
    expect(salary).toHaveAccessibleName(/salary \(JPY\)/i)

    await user.clear(salary)
    await user.type(salary, '1500.5')
    await user.click(save)

    expect(salary).toHaveValue('1500.5')
    expect(salary).toHaveAccessibleDescription(/no decimal places/i)

    await user.clear(salary)
    await user.type(salary, '1500')
    await user.click(save)

    // Only the valid amount reached the server.
    await screen.findByRole('heading', { name: 'Asha Rao' })
    expect(sent).toEqual([
      { employee: expect.objectContaining({ country_code: 'JP', salary: '1500' }) },
    ])
  })
})
