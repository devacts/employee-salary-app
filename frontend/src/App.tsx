import { AppShell, Button, Group, MantineProvider, Text, Title } from '@mantine/core'
import { QueryClient, QueryClientProvider } from '@tanstack/react-query'
import { useState } from 'react'
import { BrowserRouter, Link, Navigate, Route, Routes, useLocation } from 'react-router'
import { EmployeeFormPage } from './pages/EmployeeFormPage'
import { EmployeeListPage } from './pages/EmployeeListPage'
import { EmployeePage } from './pages/EmployeePage'
import { InsightsPage } from './pages/InsightsPage'

const NAV_LINKS = [
  { to: '/employees', label: 'Employees' },
  { to: '/insights', label: 'Insights' },
]

function Navigation() {
  const { pathname } = useLocation()

  return (
    <Group component="nav" gap="xs">
      {NAV_LINKS.map(({ to, label }) => {
        const current = pathname.startsWith(to)

        return (
          <Button
            key={to}
            component={Link}
            to={to}
            variant={current ? 'light' : 'subtle'}
            aria-current={current ? 'page' : undefined}
          >
            {label}
          </Button>
        )
      })}
    </Group>
  )
}

export default function App() {
  const [queryClient] = useState(
    () => new QueryClient({ defaultOptions: { queries: { retry: false } } }),
  )

  return (
    <MantineProvider>
      <QueryClientProvider client={queryClient}>
        {/* The search box is bound to the URL, so updates must not be deferred. */}
        <BrowserRouter useTransitions={false}>
          <AppShell header={{ height: 60 }} padding="md">
            <AppShell.Header>
              <Group h="100%" px="md" justify="space-between">
                <Title order={1} size="h4">
                  Salary Management
                </Title>
                <Navigation />
              </Group>
            </AppShell.Header>
            <AppShell.Main>
              <Routes>
                <Route path="/employees" element={<EmployeeListPage />} />
                <Route path="/employees/new" element={<EmployeeFormPage />} />
                <Route path="/employees/:id" element={<EmployeePage />} />
                <Route path="/employees/:id/edit" element={<EmployeeFormPage />} />
                <Route path="/insights" element={<InsightsPage />} />
                <Route path="/" element={<Navigate to="/employees" replace />} />
                <Route path="*" element={<Text>Page not found</Text>} />
              </Routes>
            </AppShell.Main>
          </AppShell>
        </BrowserRouter>
      </QueryClientProvider>
    </MantineProvider>
  )
}
