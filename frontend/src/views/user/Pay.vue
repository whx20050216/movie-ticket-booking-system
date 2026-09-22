<template>
  <div class="pay-page">
    <header class="topbar">
      <div class="brand" @click="router.push('/')">🎬 电影院订票系统</div>
      <div class="user-area">
        <span class="username">{{ userStore.user?.nickname || userStore.username }}</span>
        <el-button size="small" type="danger" plain @click="handleLogout">退出</el-button>
      </div>
    </header>

    <main class="main">
      <!-- 订单信息缺失（如直接访问 /pay/:id 且本地无缓存）：本批无订单详情接口（卡5），提示重新下单 -->
      <el-result v-if="missing" icon="warning" title="订单信息缺失" sub-title="请从选座页重新下单">
        <template #extra>
          <el-button type="primary" @click="router.push('/')">返回首页</el-button>
        </template>
      </el-result>

      <template v-else-if="order">
        <el-card class="order-card" v-loading="acting">
          <h2 class="title">订单支付</h2>
          <div class="row"><span class="label">订单号</span><span>{{ order.orderNo }}</span></div>
          <div class="row"><span class="label">电影</span><span>{{ order.title || '未知影片' }}</span></div>
          <div class="row">
            <span class="label">场次</span>
            <span>{{ order.date }} {{ order.time }} · {{ order.hall }}</span>
          </div>
          <div class="row">
            <span class="label">座位</span>
            <span class="seats">
              <el-tag v-for="s in order.seats" :key="`${s.row}-${s.col}`" size="small">
                {{ s.row }}排{{ s.col }}座
              </el-tag>
            </span>
          </div>
          <div class="row">
            <span class="label">总价</span>
            <span class="price">¥{{ Number(order.totalPrice).toFixed(2) }}</span>
          </div>
          <div class="row">
            <span class="label">支付剩余时间</span>
            <span class="countdown" :class="{ expired }">{{ countdownText }}</span>
          </div>

          <div class="actions">
            <el-button
              type="primary"
              size="large"
              :disabled="expired"
              @click="handlePay"
            >{{ expired ? '订单已超时' : '模拟支付' }}</el-button>
            <el-button size="large" :disabled="expired || paid" @click="handleCancel">取消订单</el-button>
          </div>
          <p class="tip">超时未支付订单将由系统自动关单并释放座位（倒计时基于下单时 expireTime 本地计算）</p>
        </el-card>
      </template>

      <el-dialog v-model="paid" title="支付成功" width="360px" :close-on-click-modal="false" :show-close="false">
        <el-result icon="success" title="支付成功" sub-title="已出票，祝您观影愉快！" />
        <template #footer>
          <el-button type="primary" @click="router.push('/')">返回首页</el-button>
        </template>
      </el-dialog>
    </main>
  </div>
</template>

<script setup>
import { computed, onBeforeUnmount, onMounted, ref } from 'vue'
import { useRoute, useRouter } from 'vue-router'
import { ElMessage, ElMessageBox } from 'element-plus'
import { payOrder, cancelOrder } from '../../api/order'
import { useUserStore } from '../../stores/user'

const route = useRoute()
const router = useRouter()
const userStore = useUserStore()
const orderId = route.params.orderId

const missing = ref(false)
const order = ref(null)
const expired = ref(false)
const paid = ref(false)
const acting = ref(false)

let timer = null
const remaining = ref(0)

const countdownText = computed(() => {
  if (paid.value) return '支付完成'
  if (expired.value || remaining.value <= 0) return '00:00'
  const m = Math.floor(remaining.value / 60)
  const s = remaining.value % 60
  return `${String(m).padStart(2, '0')}:${String(s).padStart(2, '0')}`
})

/** 基于 expireTime 的本地倒计时（DOC-003 §6）；超时后以服务端状态为准（兜底 F9） */
function startCountdown(expireTime) {
  const end = new Date(expireTime).getTime()
  const tick = () => {
    remaining.value = Math.max(0, Math.floor((end - Date.now()) / 1000))
    if (remaining.value <= 0) {
      expired.value = true
      clearInterval(timer)
    }
  }
  tick()
  timer = setInterval(tick, 1000)
}

/** F8 模拟支付：409（重复支付/他人订单/已超时）由响应拦截器统一提示具体原因 */
async function handlePay() {
  acting.value = true
  try {
    await payOrder(orderId)
    paid.value = true
    clearInterval(timer)
  } catch {
    // 若因超时失败，同步倒计时状态
    if (remaining.value <= 0) expired.value = true
  } finally {
    acting.value = false
  }
}

/** 主动取消：仅 PENDING 可取消，座位释放（DOC-003 §4.4） */
async function handleCancel() {
  try {
    await ElMessageBox.confirm('取消后座位将被释放，确定取消该订单吗？', '取消订单', {
      type: 'warning',
      confirmButtonText: '确定取消',
      cancelButtonText: '再想想'
    })
  } catch {
    return
  }
  acting.value = true
  try {
    await cancelOrder(orderId)
    ElMessage.success('订单已取消，座位已释放')
    router.push(order.value?.movieId ? `/movie/${order.value.movieId}` : '/')
  } catch {
    // 拦截器已提示
  } finally {
    acting.value = false
  }
}

function handleLogout() {
  userStore.logout()
  router.push({ path: '/login', query: { redirect: route.fullPath } })
}

onMounted(() => {
  const raw = sessionStorage.getItem(`cinema:pay:${orderId}`)
  if (!raw) {
    missing.value = true
    return
  }
  order.value = JSON.parse(raw)
  startCountdown(order.value.expireTime)
})

onBeforeUnmount(() => clearInterval(timer))
</script>

<style scoped>
.topbar {
  display: flex;
  align-items: center;
  padding: 12px 32px;
  background: #1f2d3d;
  color: #fff;
}
.brand {
  font-size: 18px;
  font-weight: 600;
  cursor: pointer;
}
.user-area {
  margin-left: auto;
  display: flex;
  align-items: center;
  gap: 8px;
}
.username {
  color: #ffd04b;
}
.main {
  max-width: 640px;
  margin: 0 auto;
  padding: 24px;
  min-height: 400px;
}
.order-card {
  padding: 8px 16px;
}
.title {
  margin: 8px 0 20px;
  text-align: center;
}
.row {
  display: flex;
  gap: 16px;
  padding: 10px 0;
  border-bottom: 1px dashed #ebeef5;
}
.label {
  width: 96px;
  flex-shrink: 0;
  color: #909399;
}
.seats {
  display: flex;
  gap: 8px;
  flex-wrap: wrap;
}
.price {
  color: #f56c6c;
  font-size: 20px;
  font-weight: 600;
}
.countdown {
  color: #e6a23c;
  font-size: 20px;
  font-weight: 600;
  font-variant-numeric: tabular-nums;
}
.countdown.expired {
  color: #909399;
}
.actions {
  display: flex;
  justify-content: center;
  gap: 16px;
  margin-top: 24px;
}
.tip {
  margin: 16px 0 8px;
  text-align: center;
  color: #c0c4cc;
  font-size: 12px;
}
</style>
