<template>
  <div class="home-page">
    <!-- 顶部栏：深色渐变 + 毛玻璃 -->
    <header class="topbar">
      <div class="brand" @click="goHome">🎬 电影院订票<span class="brand-dot">系统</span></div>
      <div class="search-box">
        <el-input
          v-model="keyword"
          placeholder="搜索电影名 / 导演 / 主演"
          clearable
          @keyup.enter="handleSearch"
          @clear="handleSearch"
        >
          <template #append>
            <el-button :icon="Search" @click="handleSearch" />
          </template>
        </el-input>
      </div>
      <div class="user-area">
        <template v-if="userStore.isLogin">
          <span class="username">{{ userStore.user?.nickname || userStore.username }}</span>
          <el-button size="small" class="ghost-btn" @click="router.push('/profile')">个人中心</el-button>
          <el-button size="small" class="ghost-btn" @click="router.push('/orders')">我的订单</el-button>
          <el-button v-if="userStore.isAdmin" size="small" class="ghost-btn" @click="router.push('/admin')">后台</el-button>
          <el-button size="small" type="danger" plain @click="handleLogout">退出</el-button>
        </template>
        <el-button v-else size="small" type="primary" round @click="goLogin">登录 / 注册</el-button>
      </div>
    </header>

    <main class="main">
      <!-- Hero 横幅 -->
      <section class="hero">
        <h1>今晚，看点好的</h1>
        <p>热映大片 · 在线选座 · 一键购票</p>
        <el-button type="primary" size="large" class="hero-btn" @click="scrollToHot">浏览热映影片</el-button>
      </section>

      <!-- 正在热映 -->
      <h3 id="hot-section" class="section-title">正在热映</h3>
      <div v-loading="loading" class="movie-grid">
        <button v-for="movie in movies" :key="movie.id" type="button" class="movie-card" :aria-label="`查看《${movie.title}》详情`" @click="goDetail(movie.id)">
          <div class="poster-wrap">
            <el-image :src="movie.poster" fit="cover" class="poster" lazy referrerpolicy="no-referrer">
              <template #error>
                <div class="poster-fallback">暂无海报</div>
              </template>
            </el-image>
            <div class="poster-shade" />
            <span v-if="movie.rating != null" class="rating">{{ movie.rating.toFixed(1) }}</span>
          </div>
          <div class="movie-info">
            <div class="movie-title">{{ movie.title }}</div>
            <div class="movie-meta">{{ movie.genre || '剧情' }} · {{ movie.duration }}分钟</div>
          </div>
        </button>
        <el-empty v-if="!loading && movies.length === 0" description="没有找到相关电影" class="empty" />
      </div>
      <div class="pager">
        <el-pagination
          v-model:current-page="page"
          v-model:page-size="size"
          :total="total"
          :page-sizes="[10, 15, 30]"
          layout="total, sizes, prev, pager, next"
          background
          @change="loadMovies"
        />
      </div>

      <!-- 猜你喜欢：F14 电影推荐（仅登录用户请求 /extras/recommend，DOC-003 §6） -->
      <h3 class="section-title">猜你喜欢</h3>
      <div v-if="!userStore.isLogin" class="recommend-guest">
        <el-card shadow="never" class="placeholder-card">
          <el-icon :size="32"><Lock /></el-icon>
          <p>登录后查看为你推荐的电影</p>
          <el-button type="primary" size="small" round @click="goLogin">登录 / 注册</el-button>
        </el-card>
      </div>
      <template v-else>
        <div v-loading="recoLoading" class="movie-grid">
          <button v-for="movie in recommends" :key="movie.id" type="button" class="movie-card" :aria-label="`查看《${movie.title}》详情`" @click="goDetail(movie.id)">
            <div class="poster-wrap">
              <el-image :src="movie.poster" fit="cover" class="poster" lazy referrerpolicy="no-referrer">
                <template #error>
                  <div class="poster-fallback">暂无海报</div>
                </template>
              </el-image>
              <div class="poster-shade" />
              <span v-if="movie.rating != null" class="rating">{{ movie.rating.toFixed(1) }}</span>
            </div>
            <div class="movie-info">
              <div class="movie-title">{{ movie.title }}</div>
              <div class="movie-meta">{{ movie.genre || '剧情' }} · {{ movie.duration }}分钟</div>
            </div>
          </button>
          <el-empty v-if="!recoLoading && recommends.length === 0" description="暂无推荐，多买几张票试试~" class="empty" />
        </div>
      </template>
    </main>
  </div>
</template>

<script setup>
import { onBeforeUnmount, onMounted, ref } from 'vue'
import { useRoute, useRouter } from 'vue-router'
import { ElButton, ElCard, ElEmpty, ElIcon, ElImage, ElInput, ElPagination } from 'element-plus'
import { Search, Lock } from '@element-plus/icons-vue'
import { getMovies } from '../../api/movie'
import { getRecommend } from '../../api/extras'
import { useUserStore } from '../../stores/user'
import { createLatestRequest } from '../../utils/latestRequest'

const router = useRouter()
const route = useRoute()
const userStore = useUserStore()
const movieRequests = createLatestRequest()
const recommendRequests = createLatestRequest()
const keyword = ref('')
const movies = ref([])
const total = ref(0)
const page = ref(1)
const size = ref(10)
const loading = ref(false)
const recoLoading = ref(false)
const recommends = ref([])

async function loadMovies() {
  const requestId = movieRequests.next()
  loading.value = true
  try {
    const res = await getMovies({ page: page.value, size: size.value, keyword: keyword.value || undefined })
    if (!movieRequests.isLatest(requestId)) return
    movies.value = res.data.records
    total.value = res.data.total
  } finally {
    if (movieRequests.isLatest(requestId)) loading.value = false
  }
}
async function loadRecommends() {
  if (!userStore.isLogin) return
  const requestId = recommendRequests.next()
  recoLoading.value = true
  try {
    const res = await getRecommend()
    if (recommendRequests.isLatest(requestId)) recommends.value = res.data
  } catch {
    if (recommendRequests.isLatest(requestId)) recommends.value = []
  } finally {
    if (recommendRequests.isLatest(requestId)) recoLoading.value = false
  }
}
function handleSearch() {
  page.value = 1
  loadMovies()
}
function goDetail(id) { router.push(`/movie/${id}`) }
function goHome() {
  keyword.value = ''
  page.value = 1
  loadMovies()
}
function scrollToHot() { document.getElementById('hot-section')?.scrollIntoView({ behavior: 'smooth' }) }
function goLogin() { router.push({ path: '/login', query: { redirect: route.fullPath } }) }
function handleLogout() {
  userStore.logout()
  router.push({ path: '/login', query: { redirect: route.fullPath } })
}

onMounted(() => {
  loadMovies()
  loadRecommends()
})
onBeforeUnmount(() => {
  movieRequests.invalidate()
  recommendRequests.invalidate()
})
</script>

<style scoped>
.topbar {
  position: sticky;
  top: 0;
  z-index: 20;
  display: flex;
  align-items: center;
  gap: 20px;
  padding: 12px 32px;
  background: linear-gradient(135deg, rgba(20, 22, 31, .94), rgba(29, 32, 41, .90));
  backdrop-filter: blur(12px);
  color: #F2F3F5;
}
.brand {
  font-size: 18px;
  font-weight: 700;
  letter-spacing: .5px;
  cursor: pointer;
  white-space: nowrap;
}
.brand-dot {
  color: var(--primary);
}
.search-box {
  flex: 1;
  max-width: 420px;
}
.search-box :deep(.el-input__wrapper) {
  background: rgba(255, 255, 255, .10);
  border-radius: 20px;
  box-shadow: 0 0 0 1px rgba(255, 255, 255, .14) inset;
}
.search-box :deep(.el-input__inner) {
  color: #F2F3F5;
}
.search-box :deep(.el-input__inner::placeholder) {
  color: rgba(255, 255, 255, .45);
}
.search-box :deep(.el-input-group__append) {
  background: rgba(255, 255, 255, .12);
  border-radius: 0 20px 20px 0;
  box-shadow: -1px 0 0 0 rgba(255, 255, 255, .14) inset;
}
.search-box :deep(.el-input-group__append .el-button) {
  color: #F2F3F5;
}
.user-area {
  margin-left: auto;
  display: flex;
  align-items: center;
  gap: 8px;
}
.username {
  color: #FFB703;
  font-size: 14px;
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
  max-width: 1100px;
  margin: 0 auto;
  padding: 0 24px 64px;
}

/* Hero 横幅 */
.hero {
  margin: 24px 0 8px;
  border-radius: var(--radius-l);
  padding: 52px 48px;
  color: #fff;
  position: relative;
  overflow: hidden;
  background: var(--hero-gradient);
}
.hero::after {
  content: '';
  position: absolute;
  right: -60px;
  top: -60px;
  width: 320px;
  height: 320px;
  border-radius: 50%;
  background: radial-gradient(circle, rgba(230, 57, 70, .45), transparent 70%);
  pointer-events: none;
}
.hero h1 {
  margin: 0 0 10px;
  font-size: 32px;
  font-weight: 800;
}
.hero p {
  margin: 0 0 22px;
  color: rgba(255, 255, 255, .65);
  font-size: 15px;
}
.hero-btn {
  font-weight: 600;
  box-shadow: 0 4px 12px rgba(230, 57, 70, .35);
}

/* 区块标题（竖条样式来自全局 theme.css） */
.section-title {
  margin: 36px 0 18px;
}

/* 电影卡片：海报优先 3:4 */
.movie-grid {
  display: grid;
  grid-template-columns: repeat(auto-fill, minmax(160px, 1fr));
  gap: 20px;
  min-height: 200px;
}
.movie-card {
  display: block;
  width: 100%;
  padding: 0;
  border: 0;
  text-align: left;
  font: inherit;
  background: #fff;
  border-radius: var(--radius-m);
  overflow: hidden;
  box-shadow: var(--shadow-card);
  cursor: pointer;
  transition: transform .25s, box-shadow .25s;
}
.movie-card:hover {
  transform: translateY(-6px);
  box-shadow: var(--shadow-card-hover);
}
.poster-wrap {
  position: relative;
  aspect-ratio: 3 / 4;
  overflow: hidden;
  background: #E4E7ED;
}
.poster {
  width: 100%;
  height: 100%;
  transition: transform .35s;
}
.movie-card:hover .poster {
  transform: scale(1.06);
}
.poster-shade {
  position: absolute;
  inset: 0;
  background: linear-gradient(to top, rgba(0, 0, 0, .25), transparent 40%);
  pointer-events: none;
}
.poster-fallback {
  display: flex;
  align-items: center;
  justify-content: center;
  width: 100%;
  height: 100%;
  color: #909399;
  font-size: 14px;
}
.rating {
  position: absolute;
  right: 8px;
  bottom: 8px;
  background: rgba(20, 22, 31, .85);
  color: #FFB703;
  font-size: 13px;
  font-weight: 700;
  padding: 3px 8px;
  border-radius: var(--radius-s);
}
.movie-info {
  padding: 10px 12px 14px;
}
.movie-title {
  font-size: 15px;
  font-weight: 600;
  color: var(--text-1);
  white-space: nowrap;
  overflow: hidden;
  text-overflow: ellipsis;
}
.movie-meta {
  margin-top: 4px;
  font-size: 12px;
  color: var(--text-2);
  white-space: nowrap;
  overflow: hidden;
  text-overflow: ellipsis;
}
.empty {
  grid-column: 1 / -1;
}
.pager {
  display: flex;
  justify-content: center;
  margin-top: 24px;
}
.recommend-guest {
  display: flex;
}
.placeholder-card {
  width: 100%;
  display: flex;
  justify-content: center;
  color: #909399;
  border-radius: var(--radius-m);
}
.placeholder-card :deep(.el-card__body) {
  display: flex;
  flex-direction: column;
  align-items: center;
  gap: 8px;
  padding: 40px;
}
</style>
