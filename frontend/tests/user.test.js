import { beforeEach, describe, expect, it, vi } from 'vitest'
import { createPinia, setActivePinia } from 'pinia'
import { useUserStore } from '../src/stores/user'
import { login } from '../src/api/auth'

vi.mock('../src/api/auth', () => ({
  login: vi.fn()
}))

describe('user store', () => {
  beforeEach(() => {
    sessionStorage.clear()
    localStorage.clear()
    setActivePinia(createPinia())
    vi.clearAllMocks()
  })

  it('persists login state only in sessionStorage', async () => {
    login.mockResolvedValue({
      data: {
        token: 'token',
        user: { id: 1, username: 'user', role: 'USER' }
      }
    })
    const store = useUserStore()

    await store.login({ username: 'user', password: 'secret' })

    expect(sessionStorage.getItem('cinema_token')).toBe('token')
    expect(JSON.parse(sessionStorage.getItem('cinema_user')).username).toBe('user')
    expect(localStorage.getItem('cinema_token')).toBeNull()
    expect(localStorage.getItem('cinema_user')).toBeNull()
  })

  it('clears session login state on logout', () => {
    const store = useUserStore()
    store.token = 'token'
    store.user = { id: 1 }
    sessionStorage.setItem('cinema_token', 'token')
    sessionStorage.setItem('cinema_user', '{"id":1}')

    store.logout()

    expect(store.isLogin).toBe(false)
    expect(sessionStorage.getItem('cinema_token')).toBeNull()
    expect(sessionStorage.getItem('cinema_user')).toBeNull()
  })
})
