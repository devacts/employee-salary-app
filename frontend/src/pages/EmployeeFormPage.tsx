import { Loader } from '@mantine/core'
import { Navigate, useParams } from 'react-router'
import { useEmployee, useMeta } from '../api/queries'
import { EmployeeForm } from '../components/EmployeeForm'
import { ErrorAlert } from '../components/ErrorAlert'

// Adds an employee, or edits the one named in the URL.
export function EmployeeFormPage() {
  const { id } = useParams()
  const meta = useMeta()
  const employee = useEmployee(id)
  const editing = id !== undefined

  if (meta.isPending || (editing && employee.isPending)) return <Loader />
  if (!meta.data || (editing && !employee.data)) {
    return <ErrorAlert error={meta.error ?? employee.error} />
  }

  // Terminated records are read-only (ADR 0004).
  if (employee.data?.status === 'terminated') {
    return <Navigate to={`/employees/${id}`} replace />
  }

  return <EmployeeForm key={id ?? 'new'} meta={meta.data} employee={employee.data} />
}
