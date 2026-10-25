import axios from 'axios'
import { ElMessage } from 'element-plus'
import router from '../router'
import { useUserStore } from '../stores/user'

/**
 * Axios 封装（DOC-002 §5 / DOC-003 §6）：
 * - 请求拦截器自动携带 Authorization: Bearer <token>
 * - 响应统一体 code≠200 弹 ElMessage 提示 msg
 * - 401 清除登录态并跳转 /login（带 redirect 回跳参数）
 */
const request = axios.create({
  baseURL: '/api',
  timeout: 10000
})

request.interceptors.request.use((config) => {
  const userStore = useUserStore()
  if (userStore.token) {
    config.headers.Authorization = `Bearer ${userStore.token}`
  }
  return config
})

request.interceptors.response.use(
  (response) => {
    const body = response.data
    if (body && typeof body === 'object' && 'code' in body) {
      if (body.code === 200) {
        return body
      }
      // 401（未登录/令牌失效/账号封禁）：清除登录态并跳转 /login（含响应体 code=401 的形态）
      if (body.code === 401) {
        const userStore = useUserStore()
        userStore.logout()
        const current = router.currentRoute.value
        if (current.path !== '/login') {
          router.push({ path: '/login', query: { redirect: current.fullPath } })
        }
      }
      ElMessage.error(body.msg || '请求失败')
      const error = new Error(body.msg || '请求失败')
      error.code = body.code
      error.data = body.data
      error.response = response
      return Promise.reject(error)
    }
    return body
  },
  (error) => {
    const body = error.response?.data
    const msg = body?.msg || '网络异常，请稍后重试'
    if (error.response?.status === 401 || body?.code === 401) {
      const userStore = useUserStore()
      userStore.logout()
      const current = router.currentRoute.value
      if (current.path !== '/login') {
        router.push({ path: '/login', query: { redirect: current.fullPath } })
      }
      ElMessage.error(msg)
    } else {
      ElMessage.error(msg)
    }
    return Promise.reject(error)
  }
)

export default request
