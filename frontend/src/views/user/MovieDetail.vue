<template>
  <!-- 单根节点：App.vue 的 <transition mode="out-in"> 要求路由组件只有一个根元素，
       多根（fragment）会导致离开过渡不完成而白屏 -->
  <div class="detail-page">
    <!-- 404 提示：电影不存在或已下架（DOC-003 §3.2） -->
    <el-result v-if="notFound" icon="warning" title="404" sub-title="电影不存在或已下架">
      <template #extra>
        <el-button type="primary" @click="router.push('/')">返回首页</el-button>
      </template>
    </el-result>

    <template v-else>
      <header class="topbar">
      <!-- 返回导航（DOC-003 v1.3.6 §5：详情页 → 首页） -->
      <el-button size="small" class="back-btn" @click="router.push('/')">← 返回</el-button>
      <div class="brand" @click="router.push('/')">🎬 电影院订票系统</div>
      <div class="user-area">
        <template v-if="userStore.isLogin">
          <span class="username">{{ userStore.user?.nickname || userStore.username }}</span>
          <el-button size="small" @click="router.push('/orders')">我的订单</el-button>
          <el-button size="small" type="danger" plain @click="handleLogout">退出</el-button>
        </template>
        <el-button v-else size="small" type="primary" @click="goLogin">登录 / 注册</el-button>
      </div>
    </header>

    <main v-loading="loading" class="main">
      <template v-if="movie">
        <div class="info-block">
          <div class="poster-wrap">
            <el-image :src="movie.poster" fit="cover" class="poster">
              <template #error>
                <div class="poster-fallback">暂无海报</div>
              </template>
            </el-image>
          </div>
          <div class="info">
            <h2 class="title">
              {{ movie.title }}
              <span v-if="movie.rating != null" class="score">{{ movie.rating.toFixed(1) }} 分</span>
            </h2>
            <p class="meta">类型：{{ movie.genre || '未知' }}</p>
            <p class="meta">导演：{{ movie.director || '未知' }}</p>
            <p class="meta">主演：{{ movie.actors || '未知' }}</p>
            <p class="meta">时长：{{ movie.duration }} 分钟</p>
            <p class="meta">上映日期：{{ movie.releaseDate || '未知' }}</p>
            <p class="synopsis">{{ movie.synopsis || '暂无简介' }}</p>
          </div>
        </div>

        <!-- 场次查询（F5） -->
        <h3 class="section-title">场次</h3>
        <div class="schedule-filter">
          <el-date-picker
            v-model="selectedDate"
            type="date"
            :clearable="false"
            :disabled-date="disabledDate"
            value-format="YYYY-MM-DD"
            placeholder="选择日期"
            @change="loadSchedules"
          />
          <el-select
            v-model="selectedHallId"
            placeholder="全部影厅"
            clearable
            style="width: 160px"
            @change="loadSchedules"
          >
            <el-option v-for="h in hallOptions" :key="h.value" :label="h.label" :value="h.value" />
          </el-select>
        </div>

        <el-table :data="schedules" v-loading="scheduleLoading" class="schedule-table">
          <el-table-column label="开场时间" width="120">
            <template #default="{ row }">{{ row.startTime }}</template>
          </el-table-column>
          <el-table-column prop="hallName" label="影厅" width="120" />
          <el-table-column label="票价" width="100">
            <template #default="{ row }">¥{{ row.price.toFixed(2) }}</template>
          </el-table-column>
          <el-table-column label="余票" width="100">
            <template #default="{ row }">{{ row.availableCount }} 张</template>
          </el-table-column>
          <el-table-column label="操作">
            <template #default="{ row }">
              <!-- 已开场场次置灰不可点（兜底；后端只返回未开场场次） -->
              <el-button
                type="primary"
                size="small"
                :disabled="isStarted(row)"
                @click="goSeat(row)"
              >
                {{ isStarted(row) ? '已开场' : '选座' }}
              </el-button>
            </template>
          </el-table-column>
          <template #empty>当日暂无场次</template>
        </el-table>
      </template>
    </main>
    </template>
  </div>
</template>

<script setup>
import { computed, onMounted, ref } from 'vue'
import { useRoute, useRouter } from 'vue-router'
import { getMovie, getMovieSchedules } from '../../api/movie'
import { useUserStore } from '../../stores/user'

const route = useRoute()
const router = useRouter()
const userStore = useUserStore()
const movieId = route.params.id

const movie = ref(null)
const loading = ref(false)
const notFound = ref(false)

const today = new Date()
const selectedDate = ref(formatDate(today))
const selectedHallId = ref(null)
const schedules = ref([])
const allSchedules = ref([])
const scheduleLoading = ref(false)

function formatDate(d) {
  const y = d.getFullYear()
  const m = String(d.getMonth() + 1).padStart(2, '0')
  const day = String(d.getDate()).padStart(2, '0')
  return `${y}-${m}-${day}`
}

/** 可选范围：今天起 7 天（与初始数据范围一致） */
function disabledDate(d) {
  const t0 = new Date(today.getFullYear(), today.getMonth(), today.getDate())
  const t1 = new Date(t0)
  t1.setDate(t1.getDate() + 7)
  return d < t0 || d >= t1
}

/** 影厅筛选项由当日全部场次推导（切换日期时不受当前筛选影响） */
const hallOptions = computed(() => {
  const map = new Map()
  for (const s of allSchedules.value) {
    if (!map.has(s.hallName)) map.set(s.hallName, { label: s.hallName, value: s.hallName })
  }
  return [...map.values()]
})

/** 已开场判定（本地兜底）：所选日期 + 开场时间 不晚于当前时刻 */
function isStarted(schedule) {
  const start = new Date(`${selectedDate.value}T${schedule.startTime}:00`)
  return start.getTime() <= Date.now()
}

async function loadMovie() {
  loading.value = true
  try {
    const res = await getMovie(movieId)
    movie.value = res.data
  } catch {
    notFound.value = true
  } finally {
    loading.value = false
  }
}

async function loadSchedules() {
  scheduleLoading.value = true
  try {
    // 影厅筛选在前端按影厅名过滤（等价效果，不新增接口）
    const res = await getMovieSchedules(movieId, { date: selectedDate.value })
    allSchedules.value = res.data
    schedules.value = selectedHallId.value
      ? res.data.filter((s) => s.hallName === selectedHallId.value)
      : res.data
  } finally {
    scheduleLoading.value = false
  }
}

/** 选座：未登录跳 /login?redirect=/seat/{scheduleId}（登录后回跳）；场次信息经 query 传给选座页 */
function goSeat(schedule) {
  const target = `/seat/${schedule.scheduleId}`
  if (!userStore.isLogin) {
    router.push({ path: '/login', query: { redirect: target } })
  } else {
    router.push({
      path: target,
      query: {
        movieId,
        title: movie.value?.title || '',
        date: selectedDate.value,
        time: schedule.startTime,
        hall: schedule.hallName,
        price: schedule.price
      }
    })
  }
}

function goLogin() {
  router.push({ path: '/login', query: { redirect: route.fullPath } })
}

function handleLogout() {
  userStore.logout()
  router.push({ path: '/login', query: { redirect: route.fullPath } })
}

onMounted(() => {
  // 选座页返回时携带原场次上下文（DOC-003 v1.3.6 §5）：恢复所选日期
  if (route.query.date) {
    selectedDate.value = String(route.query.date)
  }
  loadMovie()
  loadSchedules()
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
.main {
  max-width: 1000px;
  margin: 0 auto;
  padding: 24px;
  min-height: 400px;
}
.info-block {
  display: flex;
  gap: 28px;
  background: #fff;
  border-radius: var(--radius-l);
  box-shadow: var(--shadow-card);
  padding: 28px;
}
.poster-wrap {
  width: 220px;
  flex-shrink: 0;
  border-radius: var(--radius-m);
  overflow: hidden;
  aspect-ratio: 3 / 4;
  background: #E4E7ED;
}
.poster {
  width: 100%;
  height: 100%;
}
.poster-fallback {
  display: flex;
  align-items: center;
  justify-content: center;
  width: 100%;
  height: 100%;
  color: #909399;
}
.title {
  margin: 0 0 12px;
}
.score {
  color: #FFB703;
  font-size: 18px;
  margin-left: 8px;
}
.meta {
  margin: 6px 0;
  color: var(--text-2);
  font-size: 14px;
}
.synopsis {
  margin-top: 16px;
  color: var(--text-1);
  line-height: 1.7;
  font-size: 14px;
}
.section-title {
  margin: 36px 0 18px;
}
.schedule-filter {
  display: flex;
  gap: 12px;
  margin-bottom: 16px;
}
.schedule-table {
  width: 100%;
  border-radius: var(--radius-s);
  overflow: hidden;
  box-shadow: var(--shadow-card);
  --el-table-header-bg-color: #F0F1F4;
}
</style>
