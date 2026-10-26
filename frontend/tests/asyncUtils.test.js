import { describe, expect, it, vi } from 'vitest'
import { createCountdown, formatCountdown } from '../src/utils/countdown'
import { createLatestRequest } from '../src/utils/latestRequest'

describe('latest request', () => {
  it('accepts only the newest request and invalidates on unmount', () => {
    const requests = createLatestRequest()
    const first = requests.next()
    const second = requests.next()

    expect(requests.isLatest(first)).toBe(false)
    expect(requests.isLatest(second)).toBe(true)
    requests.invalidate()
    expect(requests.isLatest(second)).toBe(false)
  })
})

describe('server countdown', () => {
  it('uses a monotonic clock and never goes below zero', () => {
    let now = 1000
    const countdown = createCountdown(90, () => now)

    expect(countdown.remaining()).toBe(90)
    now += 30_100
    expect(countdown.remaining()).toBe(60)
    now += 100_000
    expect(countdown.remaining()).toBe(0)

    countdown.reset(15)
    expect(countdown.remaining()).toBe(15)
  })

  it('formats minutes and seconds', () => {
    expect(formatCountdown(900)).toBe('15:00')
    expect(formatCountdown(61)).toBe('01:01')
    expect(formatCountdown(-1)).toBe('00:00')
  })
})
