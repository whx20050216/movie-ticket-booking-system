<template>
  <div class="pay-page">
    <header class="topbar">
      <!-- 返回导航（DOC-003 v1.3.6 §5：支付页 → 订单列表，支付流程返回需确认） -->
      <el-button size="small" class="back-btn" @click="goBack">← 返回</el-button>
      <div class="brand" @click="router.push('/')">🎬 电影院订票系统</div>
      <div class="user-area">
        <span class="username">{{ userStore.user?.nickname || userStore.username }}</span>
        <el-button size="small" @click="router.push('/orders')">我的订单</el-button>
        <el-button size="small" type="danger" plain @click="handleLogout">退出</el-button>
      </div>
    </header>

    <main v-loading="loading" class="main">
      <!-- 403/404 或加载失败 -->
      <el-result v-if="errorTitle" icon="warning" :title="errorTitle" :sub-title="errorSub">
        <template #extra>
          <el-button type="primary" @click="router.push('/orders')">返回我的订单</el-button>
        </template>
      </el-result>

      <template v-else-if="order">
        <!-- 状态横幅：status≠PENDING 展示对应状态（修复项①③） -->
        <el-result
          v-if="order.status !== 'PENDING'"
          :icon="stateBanner.icon"
          :title="stateBanner.title"
          :sub-title="stateBanner.sub"
          class="state-banner"
        />

        <el-card class="order-card">
          <h2 class="title">订单详情</h2>
          <div class="row"><span class="label">订单号</span><span>{{ order.orderNo }}</span></div>
          <div class="row"><span class="label">电影</span><span>{{ order.movieTitle }}</span></div>
          <div class="row">
            <span class="label">场次</span>
            <span>{{ order.showDate }} {{ order.startTime }} · {{ order.hallName }}</span>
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
          <div v-if="order.status === 'PENDING'" class="row">
            <span class="label">支付剩余时间</span>
            <span class="countdown" :class="{ expired }">{{ countdownText }}</span>
          </div>

          <div class="actions">
            <el-button
              v-if="order.status === 'PENDING'"
              type="primary"
              size="large"
              :disabled="expired"
              @click="handlePay"
            >{{ expired ? '订单已超时' : '模拟支付' }}</el-button>
            <el-button size="large" :disabled="acting" @click="handleCancel">取消订单</el-button>
          </div>
          <p class="tip">超时未支付订单将由系统自动关单并释放座位（倒计时基于 expireTime 本地计算）</p>
        </el-card>
      </template>

      <el-dialog v-model="paid" title="支付成功" width="360px" :close-on-click-modal="false" :show-close="false">
        <el-result icon="success" title="支付成功" sub-title="已出票，祝您观影愉快！" />
        <template #footer>
          <el-button type="primary" @click="router.push('/orders')">查看我的订单</el-button>
        </template>
      </el-dialog>
    </main>
  </div>
</template>

<script setup>
import { computed, onBeforeUnmount, onMounted, ref } from 'vue'
import { useRoute, useRouter } from 'vue-router'
import { ElMessage, ElMessageBox } from 'element-plus'
import { getOrder, payOrder, cancelOrder } from '../../api/order'
import { useUserStore } from '../../stores/user'

const route = useRoute()
const router = useRouter()
const userStore = useUserStore()
const orderId = route.params.orderId

const loading = ref(false)
const errorTitle = ref('')
const errorSub = ref('')
const order = ref(null)
const expired = ref(false)
const paid = ref(false)
const acting = ref(false)

let timer = null
const remaining = ref(0)

const countdownText = computed(() => {
  if (expired.value || remaining.value <= 0) return '00:00'
  const m = Math.floor(remaining.value / 60)
  const s = remaining.value % 60
  return `${String(m).padStart(2, '0')}:${String(s).padStart(2, '0')}`
})

/** 状态横幅（status≠PENDING 时展示对应状态页） */
const stateBanner = computed(() => {
  switch (order.value?.status) {
    case 'PAID':
      return { icon: 'success', title: '订单已支付', sub: '已出票，可在"我的订单"中申请退票' }
    case 'CANCELLED':
      return { icon: 'warning', title: '订单已取消', sub: '座位已释放，如需购票请重新下单' }
    case 'REFUNDED':
      return { icon: 'info', title: '订单已退票', sub: '票款将于 1-3 个工作日原路退回（模拟）' }
    default:
      return { icon: 'info', title: '', sub: '' }
  }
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

/** 加载订单详情（修复项①：不再依赖 query/sessionStorage 透传，刷新/直达 URL 均正常） */
async function loadOrder() {
  loading.value = true
  errorTitle.value = ''
  try {
    const res = await getOrder(orderId)
    order.value = res.data
    if (res.data.status === 'PENDING') {
      startCountdown(res.data.expireTime)
    }
  } catch (e) {
    const code = e?.code ?? e?.response?.data?.code
    if (code === 403) {
      errorTitle.value = '无权查看该订单'
      errorSub.value = '只能查看本人的订单'
    } else if (code === 404) {
      errorTitle.value = '订单不存在'
      errorSub.value = '请从"我的订单"进入有效订单'
    } else {
      errorTitle.value = '订单加载失败'
      errorSub.value = '请稍后重试'
    }
  } finally {
    loading.value = false
  }
}

/** F8 模拟支付：409（重复支付/他人订单/已超时）由响应拦截器统一提示具体原因 */
async function handlePay() {
  acting.value = true
  try {
    await payOrder(orderId)
    paid.value = true
    clearInterval(timer)
  } catch {
    if (remaining.value <= 0) expired.value = true
  } finally {
    acting.value = false
  }
}

/**
 * 取消按钮置灰/提示逻辑基于后端 status（修复项③）：
 * 待支付可取消；已支付提示走退票；已取消提示无需重复操作。
 */
async function handleCancel() {
  const status = order.value?.status
  if (status === 'PAID') {
    ElMessage.warning('已支付订单不可取消，如需退款请走退票')
    return
  }
  if (status === 'CANCELLED') {
    ElMessage.info('订单已取消，无需重复操作')
    return
  }
  if (status === 'REFUNDED') {
    ElMessage.info('订单已退票，无需取消')
    return
  }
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
    clearInterval(timer)
    await loadOrder()
  } catch {
    // 拦截器已提示（如状态已被 F9 变更）
  } finally {
    acting.value = false
  }
}

/** 返回上一级（订单列表）；支付流程页返回前需确认（DOC-003 v1.3.6 §5） */
async function goBack() {
  try {
    await ElMessageBox.confirm('订单仍在支付倒计时，确定返回"我的订单"吗？', '返回确认', {
      type: 'warning',
      confirmButtonText: '确定返回',
      cancelButtonText: '继续支付'
    })
  } catch {
    return
  }
  router.push('/orders')
}

function handleLogout() {
  userStore.logout()
  router.push({ path: '/login', query: { redirect: route.fullPath } })
}

onMounted(loadOrder)
onBeforeUnmount(() => clearInterval(timer))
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
.main {
  max-width: 640px;
  margin: 0 auto;
  padding: 24px;
  min-height: 400px;
}
.state-banner {
  padding: 8px 0 16px;
}
.state-banner :deep(.el-result__icon) {
  display: none;
}
.order-card {
  padding: 12px 24px 20px;
  border-radius: var(--radius-l);
  box-shadow: var(--shadow-card);
  border: none;
}
.title {
  margin: 8px 0 20px;
  text-align: center;
}
.row {
  display: flex;
  gap: 16px;
  padding: 10px 0;
  border-bottom: 1px dashed #EBEEF5;
}
.label {
  width: 96px;
  flex-shrink: 0;
  color: var(--text-2);
  font-size: 14px;
}
.seats {
  display: flex;
  gap: 8px;
  flex-wrap: wrap;
}
.price {
  color: var(--primary);
  font-size: 20px;
  font-weight: 600;
}
.countdown {
  color: #E6A23C;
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
  color: #C0C4CC;
  font-size: 12px;
}
</style>
