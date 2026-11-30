import { render } from '@testing-library/react'
import userEvent from '@testing-library/user-event'
import App from '../App'

// Renders the whole app at a URL, as if the HR Manager had opened it.
export function renderApp(path: string) {
  window.history.pushState({}, '', path)
  const user = userEvent.setup()
  render(<App />)

  return { user }
}
