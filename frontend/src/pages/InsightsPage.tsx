import { Loader, NativeSelect, Stack, Table, Text, Title, UnstyledButton } from '@mantine/core'
import { useQuery } from '@tanstack/react-query'
import { useState } from 'react'
import { useSearchParams } from 'react-router'
import { request } from '../api/client'
import { useMeta } from '../api/queries'
import type { CountryHeadcount, CountrySummary, HeadcountTotal, Meta, Money } from '../api/types'
import { ErrorAlert } from '../components/ErrorAlert'
import { formatMoney } from '../format'
import { compareAmounts } from '../salary'

const NO_DATA = '—'

// The selected country lives in the URL, so it survives Back and reload.
export function InsightsPage() {
  const [params, setParams] = useSearchParams()
  const meta = useMeta()
  const code = params.get('country') ?? ''

  return (
    <Stack>
      <Title order={2}>Insights</Title>
      <HeadcountOverview />

      <NativeSelect
        label="Country"
        w="fit-content"
        value={code}
        onChange={(event) => {
          const country = event.currentTarget.value
          setParams(country ? { country } : {})
        }}
        data={[
          { value: '', label: 'Select a country' },
          ...(meta.data?.countries.map((country) => ({
            value: country.code,
            label: country.name,
          })) ?? []),
        ]}
      />
      <ErrorAlert error={meta.error} />
      {code && <CountryInsights code={code} meta={meta.data} />}
    </Stack>
  )
}

function HeadcountOverview() {
  const overview = useQuery({
    queryKey: ['insights', 'countries'],
    queryFn: () => request<CountryHeadcount[], HeadcountTotal>('/insights/countries'),
  })

  if (overview.isPending) return <Loader />
  if (overview.isError) return <ErrorAlert error={overview.error} />

  return (
    <Table aria-label="Headcount by country" striped>
      <Table.Thead>
        <Table.Tr>
          <Table.Th>Country</Table.Th>
          <Table.Th ta="right">Headcount</Table.Th>
        </Table.Tr>
      </Table.Thead>
      <Table.Tbody>
        {overview.data.data.map((country) => (
          <Table.Tr key={country.country_code}>
            <Table.Td>{country.country_name}</Table.Td>
            <Table.Td ta="right">{country.headcount}</Table.Td>
          </Table.Tr>
        ))}
      </Table.Tbody>
      <Table.Tfoot>
        <Table.Tr>
          <Table.Th>Total</Table.Th>
          <Table.Th ta="right">{overview.data.meta.total_headcount}</Table.Th>
        </Table.Tr>
      </Table.Tfoot>
    </Table>
  )
}

function CountryInsights({ code, meta }: { code: string; meta: Meta | undefined }) {
  const summary = useQuery({
    queryKey: ['insights', 'country', code],
    queryFn: async () =>
      (await request<CountrySummary>(`/insights/countries/${encodeURIComponent(code)}`)).data,
  })

  if (summary.isError) return <ErrorAlert error={summary.error} />
  if (summary.isPending || !meta) return <Loader />

  const { country_name, currency, headcount, salary, job_titles } = summary.data
  if (headcount === 0) return <Text>No active employees in {country_name}.</Text>

  const figures = [
    { label: 'Headcount', value: headcount },
    { label: 'Minimum', value: formatAmount(salary.min) },
    { label: 'Maximum', value: formatAmount(salary.max) },
    { label: 'Average', value: formatAmount(salary.average) },
    { label: 'Median', value: formatAmount(salary.median) },
  ]

  return (
    <>
      <Title order={3}>
        {country_name}: annual salaries in {currency}
      </Title>
      <Table aria-label="Pay summary" w="fit-content">
        <Table.Tbody>
          {figures.map(({ label, value }) => (
            <Table.Tr key={label}>
              <Table.Th>{label}</Table.Th>
              <Table.Td ta="right">{value}</Table.Td>
            </Table.Tr>
          ))}
        </Table.Tbody>
      </Table>

      <Title order={4}>Job titles</Title>
      <JobTitlesTable titles={meta.job_titles} summaries={job_titles} />
    </>
  )
}

type SortDirection = 'ascending' | 'descending'

interface JobTitlesTableProps {
  titles: Meta['job_titles']
  summaries: CountrySummary['job_titles']
}

// Lists every title in /meta order until sorted by average. The API leaves out titles
// with no active employees; they stay at the bottom of a sorted table.
function JobTitlesTable({ titles, summaries }: JobTitlesTableProps) {
  const [sort, setSort] = useState<SortDirection>()

  const rows = titles.map(({ title }) => ({
    title,
    summary: summaries.find((summary) => summary.job_title === title),
  }))

  if (sort) {
    const sign = sort === 'ascending' ? 1 : -1
    rows.sort((first, second) => {
      const a = first.summary?.salary.average
      const b = second.summary?.salary.average
      // A title without data goes after one with data, whichever the direction.
      if (!a || !b) return a ? -1 : b ? 1 : 0

      return sign * compareAmounts(a.amount, b.amount)
    })
  }

  return (
    <Table.ScrollContainer minWidth={600}>
      <Table aria-label="Job titles" striped highlightOnHover>
        <Table.Thead>
          <Table.Tr>
            <Table.Th>Job title</Table.Th>
            <Table.Th ta="right">Headcount</Table.Th>
            <Table.Th ta="right">Min</Table.Th>
            <Table.Th ta="right">Max</Table.Th>
            <Table.Th ta="right" aria-sort={sort}>
              <UnstyledButton
                fz="inherit"
                fw="inherit"
                onClick={() => setSort(sort === 'descending' ? 'ascending' : 'descending')}
              >
                Average <span aria-hidden>{sort ? (sort === 'ascending' ? '▲' : '▼') : '↕'}</span>
              </UnstyledButton>
            </Table.Th>
          </Table.Tr>
        </Table.Thead>
        <Table.Tbody>
          {rows.map(({ title, summary }) => (
            <Table.Tr key={title}>
              <Table.Td>{title}</Table.Td>
              <Table.Td ta="right">{summary?.headcount ?? 0}</Table.Td>
              <Table.Td ta="right">{formatAmount(summary?.salary.min)}</Table.Td>
              <Table.Td ta="right">{formatAmount(summary?.salary.max)}</Table.Td>
              <Table.Td ta="right">{formatAmount(summary?.salary.average)}</Table.Td>
            </Table.Tr>
          ))}
        </Table.Tbody>
      </Table>
    </Table.ScrollContainer>
  )
}

function formatAmount(money: Money | null | undefined) {
  return money ? formatMoney(money) : NO_DATA
}
