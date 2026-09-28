import { createRouter, createWebHistory } from 'vue-router'
import { useUserStore } from '../stores/user'

/**
 * 路由表（DOC-003 §5/§6）。
 * 未登录访问需登录页面（选座、支付、后台）由路由守卫统一跳 /login?redirect=<原路径>
 */
const routes = [
  {
    path: '/login',
    name: 'login',
    component: () => import('../views/login/Login.vue')
  },
  {
    path: '/',
    name: 'home',
    // 游客可浏览首页（DOC-003 §6 未登录首页策略）
    component: () => import('../views/user/Home.vue')
  },
  {
    path: '/movie/:id',
    name: 'movieDetail',
    component: () => import('../views/user/MovieDetail.vue')
  },
  {
    path: '/seat/:scheduleId',
    name: 'seat',
    meta: { requiresAuth: true },
    component: () => import('../views/user/SeatSelect.vue')
  },
  {
    path: '/pay/:orderId',
    name: 'pay',
    meta: { requiresAuth: true },
    component: () => import('../views/user/Pay.vue')
  },
  {
    path: '/orders',
    name: 'orders',
    meta: { requiresAuth: true },
    component: () => import('../views/user/MyOrders.vue')
  },
  {
    path: '/profile',
    name: 'profile',
    meta: { requiresAuth: true },
    component: () => import('../views/user/Profile.vue')
  },
  {
    path: '/admin',
    name: 'admin',
    component: () => import('../views/admin/AdminLayout.vue'),
    meta: { requiresAuth: true, requiresAdmin: true },
    redirect: '/admin/movies',
    children: [
      { path: 'movies', component: () => import('../views/admin/AdminMovies.vue') },
      { path: 'halls', component: () => import('../views/admin/AdminHalls.vue') },
      { path: 'schedules', component: () => import('../views/admin/AdminSchedules.vue') },
      { path: 'orders', component: () => import('../views/admin/AdminOrders.vue') },
      { path: 'stats', component: () => import('../views/admin/AdminStats.vue') },
      { path: 'users', component: () => import('../views/admin/AdminUsers.vue') }
    ]
  },
  {
    path: '/:pathMatch(.*)*',
    redirect: '/'
  }
]

const router = createRouter({
  history: createWebHistory(),
  routes
})

/**
 * 路由守卫（DOC-003 §6）：
 * - 未登录访问需登录页面 → /login?redirect=<原路径>
 * - 非 ADMIN 访问 /admin → 跳回 /
 * - 登录成功回跳规则在 Login.vue 中实现：redirect 优先，否则按角色分流
 */
router.beforeEach((to) => {
  const userStore = useUserStore()
  if (to.meta.requiresAuth && !userStore.isLogin) {
    return { path: '/login', query: { redirect: to.fullPath } }
  }
  if (to.meta.requiresAdmin && !userStore.isAdmin) {
    return { path: '/' }
  }
  if (to.path === '/login' && userStore.isLogin) {
    return { path: '/' }
  }
  return true
})

export default router
