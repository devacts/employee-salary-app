import { Alert, Button, Group, NativeSelect, Stack, TextInput, Title } from '@mantine/core'
import { useMutation, useQueryClient } from '@tanstack/react-query'
import { useState, type FormEvent } from 'react'
import { Link, useNavigate } from 'react-router'
import { ApiError, request } from '../api/client'
import { useStoreEmployee } from '../api/queries'
import type { Employee, EmployeeInput, Meta } from '../api/types'
import { humanize } from '../format'
import { salaryDecimalsError } from '../salary'

const BLANK: EmployeeInput = {
  first_name: '',
  last_name: '',
  email: '',
  job_title: '',
  country_code: '',
  salary: '',
  employment_type: '',
  hire_date: '',
}

function initialValues(employee: Employee | undefined): EmployeeInput {
  if (!employee) return BLANK

  return {
    first_name: employee.first_name,
    last_name: employee.last_name,
    email: employee.email,
    job_title: employee.job_title,
    country_code: employee.country_code,
    salary: employee.salary.amount,
    employment_type: employee.employment_type,
    hire_date: employee.hire_date,
  }
}

function trimmed(values: EmployeeInput) {
  return Object.fromEntries(
    Object.entries(values).map(([field, value]) => [field, value.trim()]),
  ) as unknown as EmployeeInput
}

export function EmployeeForm({ meta, employee }: { meta: Meta; employee?: Employee }) {
  const [values, setValues] = useState(() => initialValues(employee))
  const navigate = useNavigate()
  const storeEmployee = useStoreEmployee()
  const queryClient = useQueryClient()

  const save = useMutation({
    mutationFn: async (input: EmployeeInput) => {
      const path = employee ? `/employees/${employee.id}` : '/employees'
      const method = employee ? 'PATCH' : 'POST'

      return (await request<Employee>(path, { method, body: { employee: input } })).data
    },
    onSuccess: (saved) => {
      storeEmployee(saved)
      navigate(`/employees/${saved.id}`)
    },
    onError: (error) => {
      // Terminated elsewhere: reloading the record switches to the read-only view.
      if (error instanceof ApiError && error.code === 'employee_terminated') {
        queryClient.invalidateQueries({ queryKey: ['employee', String(employee?.id)] })
      }
    },
  })

  const country = meta.countries.find(({ code }) => code === values.country_code)
  const salaryError = salaryDecimalsError(values.salary, country)
  const details = save.error instanceof ApiError ? save.error.details : {}
  // Errors with no field to sit next to are listed above the form.
  const otherErrors = Object.entries(details).filter(([field]) => !(field in BLANK))

  function field(name: keyof EmployeeInput) {
    return {
      name,
      value: values[name],
      error: details[name]?.join(', '),
      withAsterisk: true,
      onChange: (event: { currentTarget: { value: string } }) => {
        const { value } = event.currentTarget
        setValues((current) => ({ ...current, [name]: value }))
      },
    }
  }

  // A saved amount means nothing in another currency, so changing the country of an
  // existing employee empties the salary; changing back restores it.
  function changeCountry(code: string) {
    setValues((current) => {
      if (!employee) return { ...current, country_code: code }

      const salary = code === employee.country_code ? employee.salary.amount : ''

      return { ...current, country_code: code, salary }
    })
  }

  function submit(event: FormEvent) {
    event.preventDefault()
    if (!salaryError) save.mutate(trimmed(values))
  }

  return (
    // The server validates, so its messages replace the browser's.
    <form noValidate onSubmit={submit}>
      <Stack maw={600}>
        <Title order={2}>{employee ? `Edit ${employee.full_name}` : 'Add employee'}</Title>

        {save.error && (
          <Alert color="red">
            {save.error.message}
            {otherErrors.map(([name, messages]) => (
              <div key={name}>
                {humanize(name)}: {messages.join(', ')}
              </div>
            ))}
          </Alert>
        )}

        <TextInput label="First name" {...field('first_name')} />
        <TextInput label="Last name" {...field('last_name')} />
        <TextInput label="Email" type="email" {...field('email')} />
        <NativeSelect
          label="Job title"
          {...field('job_title')}
          data={[
            { value: '', label: 'Select job title' },
            ...meta.job_titles.map(({ title }) => title),
          ]}
        />
        <NativeSelect
          label="Country"
          {...field('country_code')}
          onChange={(event) => changeCountry(event.currentTarget.value)}
          data={[
            { value: '', label: 'Select country' },
            ...meta.countries.map(({ code, name }) => ({ value: code, label: name })),
          ]}
        />
        <TextInput
          label={country ? `Salary (${country.currency})` : 'Salary'}
          description="Annual gross salary"
          inputMode="decimal"
          {...field('salary')}
          error={salaryError ?? details.salary?.join(', ')}
        />
        <NativeSelect
          label="Employment type"
          {...field('employment_type')}
          data={[
            { value: '', label: 'Select employment type' },
            ...meta.employment_types.map((type) => ({ value: type, label: humanize(type) })),
          ]}
        />
        <TextInput label="Hire date" type="date" {...field('hire_date')} />

        <Group>
          <Button type="submit" loading={save.isPending}>
            Save
          </Button>
          <Button
            component={Link}
            to={employee ? `/employees/${employee.id}` : '/employees'}
            variant="default"
          >
            Cancel
          </Button>
        </Group>
      </Stack>
    </form>
  )
}
