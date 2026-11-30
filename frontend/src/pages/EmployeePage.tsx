import { Button, Group, Loader, Modal, Stack, Table, Text, Title } from '@mantine/core'
import { useDisclosure } from '@mantine/hooks'
import { useMutation, useQueryClient } from '@tanstack/react-query'
import { Link, useParams } from 'react-router'
import { request } from '../api/client'
import { useEmployee, useMeta, useStoreEmployee } from '../api/queries'
import type { Employee } from '../api/types'
import { ErrorAlert } from '../components/ErrorAlert'
import { countryName, formatMoney, humanize } from '../format'

// One employee's record. Terminated records are read-only (ADR 0004).
export function EmployeePage() {
  const { id } = useParams()
  const employee = useEmployee(id)
  const meta = useMeta()

  if (employee.isPending) return <Loader />
  if (!employee.data) return <ErrorAlert error={employee.error} />

  const record = employee.data
  const fields = [
    ['Email', record.email],
    ['Job title', record.job_title],
    ['Department', record.department],
    ['Country', countryName(meta.data, record.country_code)],
    ['Salary', formatMoney(record.salary)],
    ['Employment type', humanize(record.employment_type)],
    ['Hire date', record.hire_date],
    ['Status', humanize(record.status)],
    ...(record.terminated_on ? [['Terminated on', record.terminated_on]] : []),
  ]

  return (
    <Stack maw={600}>
      <Group justify="space-between">
        <Title order={2}>{record.full_name}</Title>
        {record.status === 'active' && (
          <Group>
            <Button component={Link} to={`/employees/${record.id}/edit`} variant="default">
              Edit
            </Button>
            <TerminateButton employee={record} />
          </Group>
        )}
      </Group>

      <ErrorAlert error={meta.error ?? employee.error} />

      <Table variant="vertical">
        <Table.Tbody>
          {fields.map(([label, value]) => (
            <Table.Tr key={label}>
              <Table.Th>{label}</Table.Th>
              <Table.Td>{value}</Table.Td>
            </Table.Tr>
          ))}
        </Table.Tbody>
      </Table>
    </Stack>
  )
}

function TerminateButton({ employee }: { employee: Employee }) {
  const [opened, { open, close }] = useDisclosure(false)
  const storeEmployee = useStoreEmployee()
  const queryClient = useQueryClient()
  const terminate = useMutation({
    mutationFn: async () =>
      (await request<Employee>(`/employees/${employee.id}`, { method: 'DELETE' })).data,
    onSuccess: (terminated) => {
      close()
      storeEmployee(terminated)
    },
    // The page may be out of date, e.g. already terminated elsewhere.
    onError: () => queryClient.invalidateQueries({ queryKey: ['employee', String(employee.id)] }),
  })

  function cancel() {
    terminate.reset()
    close()
  }

  return (
    <>
      <Button color="red" onClick={open}>
        Terminate
      </Button>
      <Modal
        opened={opened}
        onClose={cancel}
        title="Confirm termination"
        closeButtonProps={{ 'aria-label': 'Close' }}
      >
        <Stack>
          <Text>
            Terminate {employee.full_name}? Their record is kept and becomes read-only.
          </Text>
          <ErrorAlert error={terminate.error} />
          <Group justify="flex-end">
            <Button variant="default" onClick={cancel}>
              Cancel
            </Button>
            <Button color="red" loading={terminate.isPending} onClick={() => terminate.mutate()}>
              Terminate employee
            </Button>
          </Group>
        </Stack>
      </Modal>
    </>
  )
}
