import { cleanup, screen, waitFor, within } from '@testing-library/react'
import { http, HttpResponse } from 'msw'
import { beforeEach, describe, expect, it } from 'vitest'
import { asha, metaHandler, terminatedAsha } from './fixtures'
import { renderApp } from './renderApp'
import { server } from './server'

describe('employee page', () => {
  beforeEach(() => server.use(metaHandler))

  it('EMP-TERM-01: terminating needs confirmation in a dialog naming the employee', async () => {
    let employee = asha
    let deletes = 0
    server.use(
      http.get('/api/v1/employees/7', () => HttpResponse.json({ data: employee })),
      http.delete('/api/v1/employees/7', () => {
        deletes += 1
        employee = terminatedAsha

        return HttpResponse.json({ data: employee })
      }),
    )
    const { user } = renderApp('/employees/7')
    await screen.findByRole('heading', { name: 'Asha Rao' })
    expect(screen.getByRole('link', { name: 'Edit' })).toBeInTheDocument()

    await user.click(screen.getByRole('button', { name: 'Terminate' }))

    const dialog = await screen.findByRole('dialog')
    expect(dialog).toHaveTextContent('Asha Rao')

    await user.click(within(dialog).getByRole('button', { name: 'Cancel' }))

    await waitFor(() => expect(screen.queryByRole('dialog')).not.toBeInTheDocument())
    expect(deletes).toBe(0)

    await user.click(screen.getByRole('button', { name: 'Terminate' }))
    await user.click(
      within(await screen.findByRole('dialog')).getByRole('button', { name: 'Terminate employee' }),
    )

    expect(await screen.findByText(/^terminated$/i)).toBeInTheDocument()
    await waitFor(() => expect(screen.queryByRole('dialog')).not.toBeInTheDocument())
    expect(deletes).toBe(1)
    expect(screen.queryByRole('button', { name: 'Terminate' })).not.toBeInTheDocument()
    expect(screen.queryByRole('link', { name: 'Edit' })).not.toBeInTheDocument()
  })

  it('EMP-UPDATE-03: a terminated employee is read-only, even at the edit address', async () => {
    server.use(
      http.get('/api/v1/employees/7', () => HttpResponse.json({ data: terminatedAsha })),
    )

    for (const path of ['/employees/7', '/employees/7/edit']) {
      renderApp(path)

      expect(await screen.findByRole('heading', { name: 'Asha Rao' })).toBeInTheDocument()
      expect(screen.getByText(/^terminated$/i)).toBeInTheDocument()
      expect(screen.queryByRole('link', { name: 'Edit' })).not.toBeInTheDocument()
      expect(screen.queryByRole('button', { name: 'Terminate' })).not.toBeInTheDocument()
      expect(screen.queryByRole('button', { name: 'Save' })).not.toBeInTheDocument()
      expect(screen.queryByRole('textbox')).not.toBeInTheDocument()

      cleanup()
    }
  })
})
