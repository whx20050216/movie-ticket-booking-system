export function createLatestRequest() {
  let sequence = 0

  return {
    next() {
      sequence += 1
      return sequence
    },
    isLatest(id) {
      return id === sequence
    },
    invalidate() {
      sequence += 1
    }
  }
}
