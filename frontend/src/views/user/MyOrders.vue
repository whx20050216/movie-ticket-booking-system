<template>
  <div class="orders-page">
    <header class="topbar">
      <!-- 返回导航（DOC-003 v1.3.6 §5：我的订单 → 首页） -->
      <el-button size="small" class="back-btn" @click="router.push('/')">← 返回</el-button>
      <div class="brand" @click="router.push('/')">🎬 电影院订票系统</div>
      <div class="user-area">
        <span class="username">{{ userStore.user?.nickname || userStore.username }}</span>
        <el-button size="small" class="ghost-btn" @click="router.push('/profile')">个人中心</el-button>
        <el-button size="small" type="danger" plain @click="handleLogout">退出</el-button>
      </div>
    </header>

    <main v-loading="loading" class="main">
      <h2 class="page-title">我的订单</h2>

      <el-tabs v-model="activeStatus" class="status-tabs" @tab-change="handleTabChange">
        <el-tab-pane label="全部" name="" />
        <el-tab-pane label="待支付" name="PENDING" />
        <el-tab-pane label="已出票" name="PAID" />
        <el-tab-pane label="已取消" name="CANCELLED" />
        <el-tab-pane label="已退票" name="REFUNDED" />
      </el-tabs>

      <template v-if="orders.length">
        <div v-for="order in orders" :key="order.id" class="order-card">
          <div class="order-main">
            <div class="line1">
              <span class="movie">{{ order.movieTitle }}</span>
              <el-tag :type="statusType(order.status)" size="small">{{ statusText(order.status) }}</el-tag>
            </div>
            <div class="line2">
              场次：{{ order.showDate }} {{ order.startTime }} · {{ order.hallName }}
            </div>
            <div class="line2">
              座位：
              <el-tag v-for="s in order.seats" :key="`${s.row}-${s.col}`" size="small" effect="plain">
                {{ s.row }}排{{ s.col }}座
              </el-tag>
            </div>
            <div class="line3">订单号：{{ order.orderNo }} · 下单时间：{{ formatTime(order.createTime) }}</div>
          </div>

          <div class="order-side">
            <div class="total">¥{{ Number(order.totalPrice).toFixed(2) }}</div>

            <!-- 待支付：倒计时 + 去支付 + 取消 -->
            <template v-if="order.status === 'PENDING'">
              <div class="countdown" :class="{ expired: isExpired(order) }">
                支付剩余 {{ countdownText(order) }}
              </div>
              <el-button type="primary" size="small" :disabled="isExpired(order) || isPending(order.id)" @click="goPay(order)">
                去支付
              </el-button>
              <el-button size="small" :disabled="isPending(order.id)" :loading="isPending(order.id)" @click="handleCancel(order)">取消</el-button>
            </template>

            <!-- 已出票：距开场 ≥2 小时可退票 -->
            <template v-else-if="order.status === 'PAID'">
              <el-tooltip :disabled="refundable(order)" content="距开场不足 2 小时，不可退票">
                <span>
                  <el-button
                    size="small"
                    type="danger"
                    plain
                    :disabled="!refundable(order) || isPending(order.id)"
                    :loading="isPending(order.id)"
                    @click="handleRefund(order)"
                  >退票</el-button>
                </span>
              </el-tooltip>
              <div v-if="!refundable(order)" class="reason">距开场不足 2 小时，不可退票</div>
            </template>
          </div>
        </div>

        <div class="pager">
          <el-pagination
            v-model:current-page="page"
            :page-size="size"
            :total="total"
            layout="total, prev, pager, next"
            background
            @current-change="loadOrders"
          />
        </div>
      </template>
      <el-empty v-else-if="!loading" description="暂无相关订单" />
    </main>
  </div>
</template>

<script setup>
import { onBeforeUnmount, onMounted, ref } from 'vue'
import { useRoute, useRouter } from 'vue-router'
import { ElButton, ElEmpty, ElMessage, ElMessageBox, ElPagination, ElTabPane, ElTabs, ElTag, ElTooltip } from 'element-plus'
import { getOrders, cancelOrder, refundOrder } from '../../api/order'
import { useUserStore } from '../../stores/user'
import { createLatestRequest } from '../../utils/latestRequest'
import { createCountdown, formatCountdown } from '../../utils/countdown'

const router = useRouter()
const route = useRoute()
const userStore = useUserStore()
const requests = createLatestRequest()

const activeStatus = ref('')
const orders = ref([])
const page = ref(1)
const size = 10
const total = ref(0)
const loading = ref(false)
const pendingIds = ref(new Set())
const clock = ref(0)
let countdowns = new Map()

const timer = setInterval(() => { clock.value += 1 }, 1000)
const STATUS_TEXT = { PENDING: '待支付', PAID: '已出票', CANCELLED: '已取消', REFUNDED: '已退票' }
const STATUS_TYPE = { PENDING: 'warning', PAID: 'success', CANCELLED: 'info', REFUNDED: 'danger' }
function statusText(s) { return STATUS_TEXT[s] || s }
function statusType(s) { return STATUS_TYPE[s] || 'info' }
function remaining(order, type) {
  clock.value
  return countdowns.get(order.id)?.[type].remaining() || 0
}
function isExpired(order) { return remaining(order, 'pay') <= 0 }
function countdownText(order) { return formatCountdown(remaining(order, 'pay')) }
function refundable(order) { return remaining(order, 'refund') > 0 }
function isPending(id) { return pendingIds.value.has(id) }
function setPending(id, value) {
  const next = new Set(pendingIds.value)
  if (value) next.add(id)
  else next.delete(id)
  pendingIds.value = next
}
function formatTime(t) { return t ? t.replace('T', ' ').slice(0, 19) : '' }

async function loadOrders() {
  const requestId = requests.next()
  loading.value = true
  try {
    const res = await getOrders({ page: page.value, size, status: activeStatus.value || undefined })
    if (!requests.isLatest(requestId)) return
    if (!res.data.records.length && page.value > 1) {
      page.value -= 1
      return loadOrders()
    }
    orders.value = res.data.records
    total.value = res.data.total
    countdowns = new Map(orders.value.map((order) => [order.id, {
      pay: createCountdown(order.payRemainingSeconds),
      refund: createCountdown(order.refundRemainingSeconds)
    }]))
  } finally {
    if (requests.isLatest(requestId)) loading.value = false
  }
}

function handleTabChange() {
  page.value = 1
  loadOrders()
}
function goPay(order) { router.push(`/pay/${order.id}`) }

async function handleCancel(order) {
  if (isPending(order.id)) return
  try {
    await ElMessageBox.confirm('取消后座位将被释放，确定取消该订单吗？', '取消订单', {
      type: 'warning', confirmButtonText: '确定取消', cancelButtonText: '再想想'
    })
  } catch {
    return
  }
  if (isPending(order.id)) return
  setPending(order.id, true)
  try {
    await cancelOrder(order.id)
    ElMessage.success('订单已取消，座位已释放')
  } catch {
    // 拦截器已提示，finally 刷新服务端状态
  } finally {
    setPending(order.id, false)
    await loadOrders()
  }
}

async function handleRefund(order) {
  if (isPending(order.id)) return
  try {
    await ElMessageBox.confirm('退票后座位将被释放且不可恢复，确定退票吗？', '退票', {
      type: 'warning', confirmButtonText: '确定退票', cancelButtonText: '再想想'
    })
  } catch {
    return
  }
  if (isPending(order.id)) return
  setPending(order.id, true)
  try {
    await refundOrder(order.id)
    ElMessage.success('退票成功')
  } catch {
    // 拦截器已提示，finally 刷新服务端状态
  } finally {
    setPending(order.id, false)
    await loadOrders()
  }
}

function handleLogout() {
  userStore.logout()
  router.push({ path: '/login', query: { redirect: route.fullPath } })
}

onMounted(loadOrders)
onBeforeUnmount(() => {
  requests.invalidate()
  clearInterval(timer)
})
</script>

<style scoped>
.topbar {
  display: flex;
  align-items: center;
  gap: 8px;
  padding: 12px 32px;
  background: linear-gradient(135deg, rgba(20, 22, 31, .94), rgba(29, 32, 41, .90));
  backdrop-filter: blur(12px);
  color: #F2F3F5;
  position: sticky;
  top: 0;
  z-index: 20;
}
.brand {
  font-size: 18px;
  font-weight: 700;
  cursor: pointer;
}
.user-area {
  margin-left: auto;
  display: flex;
  align-items: center;
  gap: 8px;
}
.username {
  color: #FFB703;
}
.ghost-btn {
  background: transparent;
  border: 1px solid rgba(255, 255, 255, .25);
  color: #F2F3F5;
  border-radius: 18px;
}
.ghost-btn:hover {
  background: rgba(255, 255, 255, .12);
  color: #fff;
  border-color: rgba(255, 255, 255, .25);
}
.main {
  max-width: 900px;
  margin: 0 auto;
  padding: 24px;
  min-height: 400px;
}
.page-title {
  margin: 0 0 8px;
}
.status-tabs {
  margin-bottom: 8px;
}
.order-card {
  display: flex;
  justify-content: space-between;
  gap: 16px;
  padding: 18px 22px;
  margin-bottom: 14px;
  border: none;
  border-radius: var(--radius-m);
  background: #fff;
  box-shadow: var(--shadow-card);
  transition: box-shadow .25s, transform .25s;
}
.order-card:hover {
  box-shadow: var(--shadow-card-hover);
  transform: translateY(-2px);
}
.order-main {
  min-width: 0;
}
.line1 {
  display: flex;
  align-items: center;
  gap: 8px;
  margin-bottom: 6px;
}
.movie {
  font-size: 16px;
  font-weight: 600;
  color: var(--text-1);
}
.line2 {
  display: flex;
  align-items: center;
  gap: 6px;
  flex-wrap: wrap;
  color: var(--text-2);
  font-size: 13px;
  margin: 4px 0;
}
.line3 {
  color: #909399;
  font-size: 12px;
  margin-top: 6px;
}
.order-side {
  flex-shrink: 0;
  display: flex;
  flex-direction: column;
  align-items: flex-end;
  gap: 8px;
}
.total {
  font-size: 18px;
  font-weight: 600;
  color: var(--primary);
}
.countdown {
  color: #E6A23C;
  font-size: 13px;
  font-variant-numeric: tabular-nums;
}
.countdown.expired {
  color: #909399;
}
.reason {
  color: #C0C4CC;
  font-size: 12px;
}
.pager {
  display: flex;
  justify-content: center;
  margin-top: 16px;
}
@media (max-width: 600px) {
  .order-card {
    flex-direction: column;
    padding: 16px;
  }
  .order-side {
    align-items: flex-start;
  }
  .line1 {
    align-items: flex-start;
    flex-wrap: wrap;
  }
}
</style>
