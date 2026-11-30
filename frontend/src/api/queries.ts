import { useQuery, useQueryClient } from '@tanstack/react-query'
import { request } from './client'
import type { Employee, Meta } from './types'

// Reference data doesn't change while the app is open, so it is loaded once.
export function useMeta() {
  return useQuery({
    queryKey: ['meta'],
    queryFn: async () => (await request<Meta>('/meta')).data,
    staleTime: Infinity,
    gcTime: Infinity,
  })
}

export function useEmployee(id: string | undefined) {
  return useQuery({
    queryKey: ['employee', id],
    queryFn: async () => (await request<Employee>(`/employees/${id}`)).data,
    enabled: id !== undefined,
  })
}

// Puts a saved employee into the cache and marks the list as out of date.
export function useStoreEmployee() {
  const queryClient = useQueryClient()

  return (employee: Employee) => {
    queryClient.setQueryData(['employee', String(employee.id)], employee)
    queryClient.invalidateQueries({ queryKey: ['employees'] })
  }
}
