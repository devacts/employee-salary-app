import type { ErrorDetails, ErrorEnvelope, Success } from './types'

const GENERIC_MESSAGE = 'Something went wrong'

export class ApiError extends Error {
  readonly code?: string
  readonly details: ErrorDetails

  constructor(message = GENERIC_MESSAGE, code?: string, details: ErrorDetails = {}) {
    super(message)
    this.name = 'ApiError'
    this.code = code
    this.details = details
  }
}

interface Options {
  method?: 'GET' | 'POST' | 'PATCH' | 'DELETE'
  body?: unknown
}

// Calls the API and returns its success envelope. Every failure is thrown as an ApiError;
// only the API's own error envelope supplies the message.
export async function request<Data, ResponseMeta = undefined>(
  path: string,
  { method = 'GET', body }: Options = {},
): Promise<Success<Data, ResponseMeta>> {
  let response: Response
  try {
    response = await fetch(`/api/v1${path}`, {
      method,
      headers: {
        Accept: 'application/json',
        ...(body === undefined ? {} : { 'Content-Type': 'application/json' }),
      },
      body: body === undefined ? undefined : JSON.stringify(body),
    })
  } catch {
    throw new ApiError()
  }

  const payload: unknown = await response.json().catch(() => null)

  if (response.ok && isSuccess(payload)) return payload as Success<Data, ResponseMeta>

  if (!response.ok && isErrorEnvelope(payload)) {
    const { message, code, details } = payload.error
    throw new ApiError(message, code, details)
  }

  throw new ApiError()
}

function isSuccess(payload: unknown) {
  return typeof payload === 'object' && payload !== null && 'data' in payload
}

function isErrorEnvelope(payload: unknown): payload is ErrorEnvelope {
  const error = (payload as Partial<ErrorEnvelope> | null)?.error

  return typeof error?.code === 'string' && typeof error.message === 'string'
}
