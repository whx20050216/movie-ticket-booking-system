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

  it('clears malformed or incomplete session data instead of crashing', () => {
    sessionStorage.setItem('cinema_token', 'token')
    sessionStorage.setItem('cinema_user', '{broken')
    let store = useUserStore()
    expect(store.isLogin).toBe(false)
    expect(sessionStorage.getItem('cinema_token')).toBeNull()

    setActivePinia(createPinia())
    sessionStorage.setItem('cinema_token', 'token')
    sessionStorage.setItem('cinema_user', '{"id":1}')
    store = useUserStore()
    expect(store.user).toBeNull()
    expect(sessionStorage.getItem('cinema_user')).toBeNull()
  })

  it('persists only public session fields after login and profile updates', async () => {
    login.mockResolvedValue({
      data: {
        token: 'token',
        user: { id: 1, username: 'user', role: 'USER', nickname: '昵称', phone: '13800000000', email: 'private@example.com' }
      }
    })
    const store = useUserStore()
    await store.login({ username: 'user', password: 'secret' })
    store.setUser({ ...store.user, nickname: '新昵称', password: 'secret' })

    expect(JSON.parse(sessionStorage.getItem('cinema_user'))).toEqual({
      id: 1, username: 'user', role: 'USER', nickname: '新昵称'
    })
  })

  it('rejects a login response without a valid token or user', async () => {
    login.mockResolvedValue({ data: { token: '', user: null } })
    const store = useUserStore()

    await expect(store.login({})).rejects.toThrow('登录响应')
    expect(store.isLogin).toBe(false)
  })
})
