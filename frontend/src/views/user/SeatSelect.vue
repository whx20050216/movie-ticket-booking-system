<template>
  <div class="seat-page">
    <header class="topbar">
      <div class="brand" @click="router.push('/')">🎬 电影院订票系统</div>
      <div class="user-area">
        <span class="username">{{ userStore.user?.nickname || userStore.username }}</span>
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

        <div class="screen">银幕</div>

        <div class="seat-area">
          <div v-for="r in seatMap.rows" :key="r" class="seat-row">
            <span class="row-no">{{ r }}</span>
            <button
              v-for="c in seatMap.cols"
              :key="c"
              class="seat"
              :class="seatClass(r, c)"
              :disabled="!isAvailable(r, c)"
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

        <div class="bottom-bar">
          <div class="chosen">
            <template v-if="selected.length">
              <el-tag
                v-for="s in selected"
                :key="`${s.row}-${s.col}`"
                closable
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
              :disabled="!selected.length"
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
import { computed, onMounted, ref } from 'vue'
import { useRoute, useRouter } from 'vue-router'
import { ElMessage } from 'element-plus'
import { getSeatMap, createOrder } from '../../api/order'
import { useUserStore } from '../../stores/user'

const route = useRoute()
const router = useRouter()
const userStore = useUserStore()
const scheduleId = route.params.scheduleId
const info = route.query

const MAX_SEATS = 6

const loading = ref(false)
const error = ref(false)
const seatMap = ref(null)
const selected = ref([])
const submitting = ref(false)

const unitPrice = computed(() => Number(info.price || 0).toFixed(2))
const totalPrice = computed(() => (Number(info.price || 0) * selected.value.length).toFixed(2))

/** 座位状态索引：key = "row-col" */
const statusMap = computed(() => {
  const map = new Map()
  for (const s of seatMap.value?.seats || []) {
    map.set(`${s.row}-${s.col}`, s.status)
  }
  return map
})

function isAvailable(r, c) {
  return statusMap.value.get(`${r}-${c}`) === 'AVAILABLE'
}

function seatClass(r, c) {
  const key = `${r}-${c}`
  if (selected.value.some((s) => s.row === r && s.col === c)) return 'selected'
  const status = statusMap.value.get(key)
  if (status === 'LOCKED') return 'locked'
  if (status === 'SOLD') return 'sold'
  return 'available'
}

/** 点击选座 / 再点取消（最多 6 个，DOC-003 §6 座位图约定） */
function toggleSeat(r, c) {
  if (!isAvailable(r, c)) return
  const idx = selected.value.findIndex((s) => s.row === r && s.col === c)
  if (idx >= 0) {
    selected.value.splice(idx, 1)
  } else if (selected.value.length >= MAX_SEATS) {
    ElMessage.warning(`最多选择 ${MAX_SEATS} 个座位`)
  } else {
    selected.value.push({ row: r, col: c })
    selected.value.sort((a, b) => a.row - b.row || a.col - b.col)
  }
}

async function loadSeatMap() {
  loading.value = true
  try {
    const res = await getSeatMap(scheduleId)
    seatMap.value = res.data
  } catch {
    error.value = true
  } finally {
    loading.value = false
  }
}

/** 确认下单 F7 → 跳转支付页（金额由后端计算，前端不传） */
async function submitOrder() {
  submitting.value = true
  try {
    const res = await createOrder({
      scheduleId: Number(scheduleId),
      seats: selected.value.map((s) => ({ row: s.row, col: s.col }))
    })
    const { orderId, orderNo, totalPrice: amount, expireTime } = res.data
    // 支付页明细数据（本批无"我的订单/订单详情"接口，经 sessionStorage 传递，刷新可恢复）
    sessionStorage.setItem(
      `cinema:pay:${orderId}`,
      JSON.stringify({
        orderId,
        orderNo,
        totalPrice: amount,
        expireTime,
        seats: selected.value,
        title: info.title,
        date: info.date,
        time: info.time,
        hall: seatMap.value?.hallName || info.hall,
        movieId: info.movieId
      })
    )
    router.push(`/pay/${orderId}`)
  } catch {
    // 409 等错误由响应拦截器统一提示；座位状态可能已变化，刷新座位图
    selected.value = []
    loadSeatMap()
  } finally {
    submitting.value = false
  }
}

function goBack() {
  if (info.movieId) router.push(`/movie/${info.movieId}`)
  else router.push('/')
}

function handleLogout() {
  userStore.logout()
  router.push({ path: '/login', query: { redirect: route.fullPath } })
}

onMounted(loadSeatMap)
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
  color: #606266;
}
.screen {
  margin: 24px auto 32px;
  width: 60%;
  padding: 6px 0;
  text-align: center;
  color: #909399;
  font-size: 14px;
  letter-spacing: 8px;
  border-radius: 0 0 50% 50% / 0 0 24px 24px;
  background: linear-gradient(to bottom, #dcdfe6, #f5f7fa);
}
.seat-area {
  display: flex;
  flex-direction: column;
  gap: 8px;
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
  color: #909399;
  font-size: 13px;
}
.seat {
  width: 32px;
  height: 30px;
  border: 1px solid #409eff;
  border-radius: 6px 6px 2px 2px;
  background: #fff;
  color: #409eff;
  font-size: 12px;
  cursor: pointer;
  transition: all 0.15s;
}
.seat.available:hover {
  background: #ecf5ff;
}
.seat.selected {
  background: #409eff;
  color: #fff;
}
.seat.locked {
  border-color: #e6a23c;
  background: #fdf6ec;
  color: #e6a23c;
  cursor: not-allowed;
}
.seat.sold {
  border-color: #c0c4cc;
  background: #dcdfe6;
  color: #909399;
  cursor: not-allowed;
}
.legend {
  display: flex;
  justify-content: center;
  gap: 24px;
  margin: 24px 0;
  color: #606266;
  font-size: 13px;
}
.dot {
  display: inline-block;
  width: 12px;
  height: 12px;
  border-radius: 3px;
  margin-right: 4px;
  vertical-align: -1px;
}
.dot.available { border: 1px solid #409eff; background: #fff; }
.dot.selected { background: #409eff; }
.dot.locked { background: #fdf6ec; border: 1px solid #e6a23c; }
.dot.sold { background: #dcdfe6; }
.bottom-bar {
  display: flex;
  align-items: center;
  justify-content: space-between;
  gap: 16px;
  padding: 16px 24px;
  background: #f5f7fa;
  border-radius: 8px;
  flex-wrap: wrap;
}
.chosen {
  display: flex;
  gap: 8px;
  flex-wrap: wrap;
  align-items: center;
}
.hint {
  color: #909399;
  font-size: 13px;
}
.action {
  display: flex;
  align-items: center;
  gap: 16px;
}
.total b {
  color: #f56c6c;
  font-size: 20px;
}
</style>
