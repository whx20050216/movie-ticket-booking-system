import { defineStore } from 'pinia'
import { login as apiLogin } from '../api/auth'

const TOKEN_KEY = 'cinema_token'
const USER_KEY = 'cinema_user'

export function sanitizeUser(user) {
  if (!user || !Number.isInteger(user.id) || user.id <= 0
    || typeof user.username !== 'string' || !user.username
    || !['USER', 'ADMIN'].includes(user.role)) return null
  return {
    id: user.id,
    username: user.username,
    role: user.role,
    nickname: typeof user.nickname === 'string' ? user.nickname : ''
  }
}

export function readSession() {
  const token = sessionStorage.getItem(TOKEN_KEY) || ''
  let user = null
  try {
    user = sanitizeUser(JSON.parse(sessionStorage.getItem(USER_KEY) || 'null'))
  } catch {
    // 损坏或过期缓存按未登录处理
  }
  if (!token || !user) {
    sessionStorage.removeItem(TOKEN_KEY)
    sessionStorage.removeItem(USER_KEY)
    return { token: '', user: null }
  }
  return { token, user }
}

export const useUserStore = defineStore('user', {
  state: () => readSession(),
  getters: {
    isLogin: (state) => !!state.token,
    isAdmin: (state) => state.user?.role === 'ADMIN',
    username: (state) => state.user?.username || ''
  },
  actions: {
    async login(form) {
      const res = await apiLogin(form)
      const user = sanitizeUser(res.data.user)
      if (typeof res.data.token !== 'string' || !res.data.token || !user) {
        throw new Error('登录响应缺少有效的令牌或用户信息')
      }
      this.token = res.data.token
      this.user = user
      sessionStorage.setItem(TOKEN_KEY, this.token)
      sessionStorage.setItem(USER_KEY, JSON.stringify(user))
      return res.data
    },
    setUser(user) {
      const sanitized = sanitizeUser(user)
      if (!sanitized) throw new Error('用户信息格式无效')
      this.user = sanitized
      sessionStorage.setItem(USER_KEY, JSON.stringify(sanitized))
    },
    logout() {
      this.token = ''
      this.user = null
      sessionStorage.removeItem(TOKEN_KEY)
      sessionStorage.removeItem(USER_KEY)
    }
  }
})
