<template>
  <div class="seat-page">
    <header class="topbar">
      <!-- 返回导航（DOC-003 v1.3.6 §5：选座页 → 详情页，支付流程返回需确认） -->
      <el-button size="small" class="back-btn" @click="goBack">← 返回</el-button>
      <div class="brand" @click="router.push('/')">🎬 电影院订票系统</div>
      <div class="user-area">
        <span class="username">{{ userStore.user?.nickname || userStore.username }}</span>
        <el-button size="small" @click="router.push('/orders')">我的订单</el-button>
        <el-button size="small" type="danger" plain @click="handleLogout">退出</el-button>
      </div>
    </header>

    <main v-loading="loading" class="main">
      <!-- 已开场 / 已取消 / 不存在（后端 409/404，具体 msg 由拦截器弹窗提示） -->
      <el-result v-if="error" icon="warning" title="无法选座" sub-title="该场次不可选，请返回详情页选择其他场次">
        <template #extra>
          <el-button type="primary" @click="goBack">返回详情页</el-button>
        </template>
      </el-result>

      <template v-else-if="seatMap">
        <div class="info-card">
          <h2 class="movie-title">{{ info.title || '电影场次' }}</h2>
          <p class="meta">
            {{ info.date }} {{ info.time }} · {{ seatMap.hallName }} · 单价 ¥{{ unitPrice }}
          </p>
        </div>

        <!-- 暗色影厅氛围（任务卡08 §2.1） -->
        <div class="seat-stage">
          <!-- F13 智能推荐选座：pill 按钮组，推荐仅预选不写库，可再手动调整；再点当前高亮按钮取消全部已选 -->
          <div class="recommend-bar">
            <span class="rec-label">智能推荐</span>
            <button
              v-for="n in 6"
              :key="n"
              class="rec-btn"
              :class="{ active: recCount === n }"
              :disabled="recommending !== 0"
              @click="recommend(n)"
            >{{ n }}人座</button>
          </div>

          <div class="screen">银 幕</div>

          <div class="seat-area">
            <div v-for="r in seatMap.rows" :key="r" class="seat-row">
              <span class="row-no">{{ r }}</span>
              <button
                v-for="c in seatMap.cols"
                :key="c"
                type="button"
                class="seat"
                :class="seatClass(r, c)"
                :aria-label="seatLabel(r, c)"
                :aria-pressed="isSelected(r, c)"
                :disabled="!isAvailable(r, c) || recommending !== 0 || submitting"
                @click="toggleSeat(r, c)"
              >{{ c }}</button>
            </div>
          </div>

          <div class="legend">
            <span><i class="dot available" /> 可选</span>
            <span><i class="dot selected" /> 已选</span>
            <span><i class="dot locked" /> 锁定</span>
            <span><i class="dot sold" /> 已售</span>
          </div>
        </div>

        <div class="bottom-bar">
          <div class="chosen">
            <template v-if="selected.length">
              <el-tag
                v-for="s in selected"
                :key="`${s.row}-${s.col}`"
                :closable="recommending === 0 && !submitting"
                @close="toggleSeat(s.row, s.col)"
              >{{ s.row }}排{{ s.col }}座</el-tag>
            </template>
            <span v-else class="hint">请点击座位进行选择（最多 6 个）</span>
          </div>
          <div class="action">
            <span class="total">总价：<b>¥{{ totalPrice }}</b></span>
            <el-button
              type="primary"
              size="large"
              :disabled="!selected.length || recommending !== 0 || submitting"
              :loading="submitting"
              @click="submitOrder"
            >确认下单</el-button>
          </div>
        </div>
      </template>
    </main>
  </div>
</template>

<script setup>
import { computed, onBeforeUnmount, ref, watch } from 'vue'
import { useRoute, useRouter } from 'vue-router'
import { ElButton, ElMessage, ElMessageBox, ElResult, ElTag } from 'element-plus'
import { getSeatMap, createOrder, recommendSeats } from '../../api/order'
import { useUserStore } from '../../stores/user'
import { createLatestRequest } from '../../utils/latestRequest'

const route = useRoute()
const router = useRouter()
const userStore = useUserStore()
const mapRequests = createLatestRequest()
const recommendRequests = createLatestRequest()
const info = computed(() => route.query)
const MAX_SEATS = 6

const loading = ref(false)
const error = ref(false)
const seatMap = ref(null)
const selected = ref([])
const submitting = ref(false)
const recommending = ref(0)
const recCount = ref(0)
const unitPrice = computed(() => Number(seatMap.value?.price ?? 0).toFixed(2))
const totalPrice = computed(() => (Number(seatMap.value?.price ?? 0) * selected.value.length).toFixed(2))
const statusMap = computed(() => {
  const map = new Map()
  for (const s of seatMap.value?.seats || []) map.set(`${s.row}-${s.col}`, s.status)
  return map
})
function isAvailable(r, c) { return statusMap.value.get(`${r}-${c}`) === 'AVAILABLE' }
function isSelected(r, c) { return selected.value.some((s) => s.row === r && s.col === c) }
function seatClass(r, c) {
  if (isSelected(r, c)) return 'selected'
  const status = statusMap.value.get(`${r}-${c}`)
  if (status === 'LOCKED') return 'locked'
  if (status === 'SOLD') return 'sold'
  return 'available'
}
function seatLabel(r, c) {
  const status = isSelected(r, c) ? '已选' : ({ AVAILABLE: '可选', LOCKED: '锁定', SOLD: '已售' }[statusMap.value.get(`${r}-${c}`)] || '不可用')
  return `${r}排${c}座，${status}`
}
function toggleSeat(r, c) {
  if (recommending.value || submitting.value || !isAvailable(r, c)) return
  const idx = selected.value.findIndex((s) => s.row === r && s.col === c)
  if (idx >= 0) {
    selected.value.splice(idx, 1)
    recCount.value = 0
  } else if (selected.value.length >= MAX_SEATS) {
    ElMessage.warning(`最多选择 ${MAX_SEATS} 个座位`)
  } else {
    selected.value.push({ row: r, col: c })
    selected.value.sort((a, b) => a.row - b.row || a.col - b.col)
  }
}

async function recommend(n) {
  if (recommending.value || submitting.value) return
  if (recCount.value === n) {
    selected.value = []
    recCount.value = 0
    return
  }
  const requestId = recommendRequests.next()
  const id = route.params.scheduleId
  recommending.value = n
  try {
    const res = await recommendSeats({ scheduleId: Number(id), count: n })
    if (!recommendRequests.isLatest(requestId) || id !== route.params.scheduleId) return
    selected.value = res.data.map((s) => ({ row: s.row, col: s.col }))
    recCount.value = n
  } catch {
    // 无连座等提示由响应拦截器统一展示
  } finally {
    if (recommendRequests.isLatest(requestId)) recommending.value = 0
  }
}

async function loadSeatMap() {
  const requestId = mapRequests.next()
  const id = route.params.scheduleId
  loading.value = true
  error.value = false
  try {
    const res = await getSeatMap(id)
    if (!mapRequests.isLatest(requestId) || id !== route.params.scheduleId) return
    seatMap.value = res.data
  } catch (e) {
    if (mapRequests.isLatest(requestId)) {
      seatMap.value = null
      error.value = true
    }
  } finally {
    if (mapRequests.isLatest(requestId)) loading.value = false
  }
}

async function submitOrder() {
  if (submitting.value || recommending.value || !selected.value.length) return
  submitting.value = true
  const id = route.params.scheduleId
  try {
    const res = await createOrder({
      scheduleId: Number(id),
      seats: selected.value.map((s) => ({ row: s.row, col: s.col }))
    })
    router.push(`/pay/${res.data.orderId}`)
  } catch {
    if (id === route.params.scheduleId) {
      selected.value = []
      recCount.value = 0
      await loadSeatMap()
    }
  } finally {
    submitting.value = false
  }
}

async function goBack() {
  if (selected.value.length > 0) {
    try {
      await ElMessageBox.confirm('返回后将丢失当前已选座位，确定返回吗？', '返回确认', {
        type: 'warning', confirmButtonText: '确定返回', cancelButtonText: '继续选座'
      })
    } catch {
      return
    }
  }
  if (info.value.movieId) {
    router.push({ path: `/movie/${info.value.movieId}`, query: { date: info.value.date } })
  } else {
    router.push('/')
  }
}
function handleLogout() {
  userStore.logout()
  router.push({ path: '/login', query: { redirect: route.fullPath } })
}

watch(() => route.params.scheduleId, () => {
  mapRequests.invalidate()
  recommendRequests.invalidate()
  seatMap.value = null
  selected.value = []
  recCount.value = 0
  recommending.value = 0
  submitting.value = false
  loadSeatMap()
}, { immediate: true })
onBeforeUnmount(() => {
  mapRequests.invalidate()
  recommendRequests.invalidate()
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
  max-width: 900px;
  margin: 0 auto;
  padding: 24px;
  min-height: 400px;
}
.info-card {
  text-align: center;
}
.movie-title {
  margin: 0 0 6px;
}
.meta {
  margin: 0;
  color: var(--text-2);
}

/* 暗色影厅氛围（任务卡08 §2.1） */
.seat-stage {
  margin-top: 16px;
  border-radius: var(--radius-l);
  padding: 28px 24px 36px;
  background: var(--seat-stage-gradient);
  overflow-x: auto;
}
.seat-area {
  min-width: max-content;
}
.recommend-bar {
  display: flex;
  align-items: center;
  justify-content: center;
  gap: 10px;
  margin-bottom: 26px;
}
.rec-label {
  color: rgba(255, 255, 255, .7);
  font-size: 14px;
}
.rec-btn {
  background: transparent;
  border: 1px solid rgba(255, 255, 255, .25);
  color: rgba(255, 255, 255, .85);
  border-radius: 18px;
  padding: 6px 16px;
  font-size: 13px;
  cursor: pointer;
  transition: .2s;
}
.rec-btn:hover:not(:disabled) {
  border-color: var(--primary);
  color: #fff;
}
.rec-btn.active {
  background: var(--primary);
  border-color: var(--primary);
  color: #fff;
  box-shadow: 0 0 12px rgba(230, 57, 70, .5);
}
.rec-btn:disabled {
  opacity: .5;
  cursor: default;
}
.screen {
  width: 70%;
  margin: 0 auto 36px;
  height: 34px;
  position: relative;
  text-align: center;
  color: rgba(255, 255, 255, .4);
  font-size: 12px;
  letter-spacing: 8px;
}
.screen::before {
  content: '';
  position: absolute;
  left: 0;
  right: 0;
  top: 0;
  height: 26px;
  background: linear-gradient(to bottom, rgba(255, 255, 255, .28), rgba(255, 255, 255, .04));
  clip-path: polygon(6% 0, 94% 0, 100% 100%, 0% 100%);
  border-radius: 4px;
}
.seat-area {
  display: flex;
  flex-direction: column;
  gap: 10px;
  align-items: center;
}
.seat-row {
  display: flex;
  align-items: center;
  gap: 8px;
}
.row-no {
  width: 24px;
  text-align: right;
  color: rgba(255, 255, 255, .35);
  font-size: 12px;
  margin-right: 6px;
}
.seat {
  width: 26px;
  height: 24px;
  border-radius: 6px 6px 3px 3px;
  background: #2E3242;
  border: 1px solid rgba(255, 255, 255, .08);
  color: rgba(255, 255, 255, .55);
  font-size: 11px;
  cursor: pointer;
  transition: all .15s;
}
.seat.available:hover {
  background: #3A3F52;
}
.seat.selected {
  background: var(--primary);
  border-color: var(--primary);
  color: #fff;
  box-shadow: 0 0 10px rgba(230, 57, 70, .6);
}
.seat.locked {
  background: #4A3A28;
  border-color: #E6A23C;
  color: #E6A23C;
  cursor: not-allowed;
}
.seat.sold {
  position: relative;
  overflow: hidden;
  background: #5A6072;
  border-color: #4A5060;
  color: rgba(255, 255, 255, .8);
  cursor: not-allowed;
}
.seat.sold::after {
  content: '';
  position: absolute;
  left: -3px;
  right: -3px;
  top: 50%;
  height: 2px;
  margin-top: -1px;
  background: #D8DCE6;
  transform: rotate(-25deg);
  pointer-events: none;
}
.legend {
  display: flex;
  justify-content: center;
  gap: 24px;
  margin-top: 28px;
  color: rgba(255, 255, 255, .55);
  font-size: 12px;
}
.dot {
  display: inline-block;
  width: 14px;
  height: 14px;
  border-radius: 4px;
  margin-right: 6px;
  vertical-align: -2px;
}
.dot.available { background: #2E3242; border: 1px solid rgba(255, 255, 255, .12); }
.dot.selected { background: var(--primary); }
.dot.locked { background: #4A3A28; border: 1px solid #E6A23C; }
.dot.sold {
  background-color: #5A6072;
  background-image: linear-gradient(135deg, transparent 44%, #D8DCE6 44%, #D8DCE6 56%, transparent 56%);
}
.bottom-bar {
  display: flex;
  align-items: center;
  justify-content: space-between;
  gap: 16px;
  padding: 16px 24px;
  background: #fff;
  box-shadow: var(--shadow-card);
  border-radius: var(--radius-m);
  margin-top: 20px;
  flex-wrap: wrap;
}
.chosen {
  display: flex;
  gap: 8px;
  flex-wrap: wrap;
  align-items: center;
}
.hint {
  color: var(--text-2);
  font-size: 13px;
}
.action {
  display: flex;
  align-items: center;
  gap: 16px;
}
.total b {
  color: var(--primary);
  font-size: 20px;
}
</style>
