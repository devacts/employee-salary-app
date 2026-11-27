import { render, screen } from '@testing-library/react'
import { http, HttpResponse } from 'msw'
import { expect, it } from 'vitest'
import { server } from './server'

// Pipeline check: proves Vitest, jsdom, React Testing Library, jest-dom and MSW are wired up.
it('renders text returned by a mocked API request', async () => {
  server.use(http.get('/api/ping', () => HttpResponse.json({ data: 'pong' })))

  const response = await fetch('/api/ping')
  const body: { data: string } = await response.json()
  render(<p>{body.data}</p>)

  expect(screen.getByText('pong')).toBeInTheDocument()
})
