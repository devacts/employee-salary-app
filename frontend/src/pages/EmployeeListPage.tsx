import {
  Anchor,
  Button,
  Group,
  Loader,
  NativeSelect,
  Pagination,
  Stack,
  Table,
  Text,
  TextInput,
  Title,
} from '@mantine/core'
import { useDebouncedValue } from '@mantine/hooks'
import { keepPreviousData, useQuery } from '@tanstack/react-query'
import { Link, useSearchParams } from 'react-router'
import { request } from '../api/client'
import { useMeta } from '../api/queries'
import type { Employee, Meta, Pagination as PageMeta } from '../api/types'
import { ErrorAlert } from '../components/ErrorAlert'
import { countryName, formatMoney, humanize } from '../format'

const SEARCH_DELAY_MS = 300

// Filters and the page number live in the URL, so they survive Back and reload.
export function EmployeeListPage() {
  const [params, setParams] = useSearchParams()
  const meta = useMeta()

  const search = params.get('q') ?? ''
  const [debouncedSearch] = useDebouncedValue(search, SEARCH_DELAY_MS)

  const query = new URLSearchParams(params)
  // Typing waits for a pause; clearing the search applies at once.
  if (search && debouncedSearch) query.set('q', debouncedSearch)
  else query.delete('q')
  const queryString = query.toString()

  const employees = useQuery({
    queryKey: ['employees', queryString],
    queryFn: () => request<Employee[], PageMeta>(`/employees?${queryString}`),
    placeholderData: keepPreviousData,
  })

  function setParam(name: string, value: string) {
    setParams(
      (current) => {
        const next = new URLSearchParams(current)
        if (value) next.set(name, value)
        else next.delete(name)
        // A new filter starts again from the first page.
        if (name !== 'page') next.delete('page')

        return next
      },
      { replace: name === 'q' },
    )
  }

  return (
    <Stack>
      <Group justify="space-between">
        <Title order={2}>Employees</Title>
        <Button component={Link} to="/employees/new">
          Add employee
        </Button>
      </Group>

      <Group align="end">
        <TextInput
          label="Search"
          placeholder="Name or email"
          type="search"
          value={search}
          onChange={(event) => setParam('q', event.currentTarget.value)}
        />
        <NativeSelect
          label="Country"
          value={params.get('country_code') ?? ''}
          onChange={(event) => setParam('country_code', event.currentTarget.value)}
          data={[
            { value: '', label: 'All countries' },
            ...(meta.data?.countries.map(({ code, name }) => ({ value: code, label: name })) ?? []),
          ]}
        />
        <NativeSelect
          label="Job title"
          value={params.get('job_title') ?? ''}
          onChange={(event) => setParam('job_title', event.currentTarget.value)}
          data={[
            { value: '', label: 'All job titles' },
            ...(meta.data?.job_titles.map(({ title }) => title) ?? []),
          ]}
        />
        <NativeSelect
          label="Status"
          value={params.get('status') ?? 'active'}
          onChange={(event) => setParam('status', event.currentTarget.value)}
          data={[
            { value: 'active', label: 'Active' },
            { value: 'terminated', label: 'Terminated' },
            { value: 'all', label: 'All' },
          ]}
        />
      </Group>

      <ErrorAlert error={meta.error ?? employees.error} />
      {employees.isPending && <Loader />}

      {employees.data &&
        (employees.data.data.length === 0 ? (
          <Stack align="start">
            <Text>No employees match.</Text>
            <Button variant="default" onClick={() => setParams({})}>
              Clear filters
            </Button>
          </Stack>
        ) : (
          <>
            <EmployeeTable employees={employees.data.data} meta={meta.data} />
            <Group justify="space-between">
              <Text size="sm">Total: {employees.data.meta.total_count}</Text>
              {employees.data.meta.total_pages > 1 && (
                <Pagination
                  total={employees.data.meta.total_pages}
                  value={employees.data.meta.page}
                  onChange={(page) => setParam('page', String(page))}
                  getControlProps={(control) => ({ 'aria-label': `${humanize(control)} page` })}
                />
              )}
            </Group>
          </>
        ))}
    </Stack>
  )
}

function EmployeeTable({ employees, meta }: { employees: Employee[]; meta: Meta | undefined }) {
  return (
    <Table.ScrollContainer minWidth={600}>
      <Table striped highlightOnHover>
        <Table.Thead>
          <Table.Tr>
            <Table.Th>Name</Table.Th>
            <Table.Th>Job title</Table.Th>
            <Table.Th>Country</Table.Th>
            <Table.Th ta="right">Salary</Table.Th>
            <Table.Th>Status</Table.Th>
          </Table.Tr>
        </Table.Thead>
        <Table.Tbody>
          {employees.map((employee) => (
            <Table.Tr key={employee.id}>
              <Table.Td>
                <Anchor component={Link} to={`/employees/${employee.id}`}>
                  {employee.full_name}
                </Anchor>
              </Table.Td>
              <Table.Td>{employee.job_title}</Table.Td>
              <Table.Td>{countryName(meta, employee.country_code)}</Table.Td>
              <Table.Td ta="right">{formatMoney(employee.salary)}</Table.Td>
              <Table.Td>{humanize(employee.status)}</Table.Td>
            </Table.Tr>
          ))}
        </Table.Tbody>
      </Table>
    </Table.ScrollContainer>
  )
}
