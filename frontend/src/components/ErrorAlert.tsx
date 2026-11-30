import { Alert } from '@mantine/core'

export function ErrorAlert({ error }: { error: Error | null }) {
  if (!error) return null

  return (
    <Alert color="red">
      {error.message}
    </Alert>
  )
}
