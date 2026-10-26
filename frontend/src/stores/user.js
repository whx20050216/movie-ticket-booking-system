import { defineStore } from 'pinia'
import { login as apiLogin } from '../api/auth'

const TOKEN_KEY = 'cinema_token'
const USER_KEY = 'cinema_user'

/**
 * 用户状态（DOC-002 §5）：token 与用户信息持久化到 sessionStorage
 */
export const useUserStore = defineStore('user', {
  state: () => ({
    token: sessionStorage.getItem(TOKEN_KEY) || '',
    user: JSON.parse(sessionStorage.getItem(USER_KEY) || 'null')
  }),
  getters: {
    isLogin: (state) => !!state.token,
    isAdmin: (state) => state.user?.role === 'ADMIN',
    username: (state) => state.user?.username || ''
  },
  actions: {
    async login(form) {
      const res = await apiLogin(form)
      this.token = res.data.token
      this.user = res.data.user
      sessionStorage.setItem(TOKEN_KEY, this.token)
      sessionStorage.setItem(USER_KEY, JSON.stringify(this.user))
      return res.data
    },
    setUser(user) {
      this.user = user
      sessionStorage.setItem(USER_KEY, JSON.stringify(user))
    },
    logout() {
      this.token = ''
      this.user = null
      sessionStorage.removeItem(TOKEN_KEY)
      sessionStorage.removeItem(USER_KEY)
    }
  }
})
