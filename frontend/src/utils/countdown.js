export function createCountdown(initialSeconds, now = () => performance.now()) {
  let deadline = now() + Math.max(0, Number(initialSeconds) || 0) * 1000

  return {
    reset(seconds) {
      deadline = now() + Math.max(0, Number(seconds) || 0) * 1000
    },
    remaining() {
      return Math.max(0, Math.ceil((deadline - now()) / 1000))
    }
  }
}

export function formatCountdown(seconds) {
  const value = Math.max(0, Math.floor(Number(seconds) || 0))
  const minutes = Math.floor(value / 60)
  const remainder = value % 60
  return `${String(minutes).padStart(2, '0')}:${String(remainder).padStart(2, '0')}`
}
