<template>
  <div class="home-page">
    <!-- 顶部栏 -->
    <header class="topbar">
      <div class="brand" @click="goHome">🎬 电影院订票系统</div>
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
          <el-button size="small" @click="router.push('/orders')">我的订单</el-button>
          <el-button v-if="userStore.isAdmin" size="small" @click="router.push('/admin')">后台</el-button>
          <el-button size="small" type="danger" plain @click="handleLogout">退出</el-button>
        </template>
        <el-button v-else size="small" type="primary" @click="goLogin">登录 / 注册</el-button>
      </div>
    </header>

    <!-- 正在热映 -->
    <main class="main">
      <h3 class="section-title">正在热映</h3>
      <div v-loading="loading" class="movie-grid">
        <div v-for="movie in movies" :key="movie.id" class="movie-card" @click="goDetail(movie.id)">
          <div class="poster-wrap">
            <el-image :src="movie.poster" fit="cover" class="poster" lazy>
              <template #error>
                <div class="poster-fallback">暂无海报</div>
              </template>
            </el-image>
            <span v-if="movie.rating != null" class="rating">{{ movie.rating.toFixed(1) }}</span>
          </div>
          <div class="movie-title">{{ movie.title }}</div>
        </div>
        <el-empty v-if="!loading && movies.length === 0" description="没有找到相关电影" class="empty" />
      </div>
      <div class="pager">
        <el-pagination
          v-model:current-page="page"
          v-model:page-size="size"
          :total="total"
          :page-sizes="[8, 12, 24]"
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
          <el-button type="primary" size="small" @click="goLogin">登录 / 注册</el-button>
        </el-card>
      </div>
      <template v-else>
        <div v-loading="recoLoading" class="movie-grid">
          <div v-for="movie in recommends" :key="movie.id" class="movie-card" @click="goDetail(movie.id)">
            <div class="poster-wrap">
              <el-image :src="movie.poster" fit="cover" class="poster" lazy>
                <template #error>
                  <div class="poster-fallback">暂无海报</div>
                </template>
              </el-image>
              <span v-if="movie.rating != null" class="rating">{{ movie.rating.toFixed(1) }}</span>
            </div>
            <div class="movie-title">{{ movie.title }}</div>
          </div>
          <el-empty v-if="!recoLoading && recommends.length === 0" description="暂无推荐，多买几张票试试~" class="empty" />
        </div>
      </template>
    </main>
  </div>
</template>

<script setup>
import { onMounted, ref } from 'vue'
import { useRoute, useRouter } from 'vue-router'
import { Search, Lock } from '@element-plus/icons-vue'
import { getMovies } from '../../api/movie'
import { getRecommend } from '../../api/extras'
import { useUserStore } from '../../stores/user'

const router = useRouter()
const route = useRoute()
const userStore = useUserStore()

const keyword = ref('')
const movies = ref([])
const total = ref(0)
const page = ref(1)
const size = ref(12)
const loading = ref(false)
const recoLoading = ref(false)
const recommends = ref([])

async function loadMovies() {
  loading.value = true
  try {
    const res = await getMovies({ page: page.value, size: size.value, keyword: keyword.value || undefined })
    movies.value = res.data.records
    total.value = res.data.total
  } finally {
    loading.value = false
  }
}

/** F14 猜你喜欢：仅登录用户请求（游客不发起 /extras/* 请求，DOC-003 §6） */
async function loadRecommends() {
  if (!userStore.isLogin) return
  recoLoading.value = true
  try {
    const res = await getRecommend()
    recommends.value = res.data
  } catch {
    recommends.value = []
  } finally {
    recoLoading.value = false
  }
}

function handleSearch() {
  page.value = 1
  loadMovies()
}

function goDetail(id) {
  router.push(`/movie/${id}`)
}

function goHome() {
  keyword.value = ''
  page.value = 1
  loadMovies()
}

function goLogin() {
  router.push({ path: '/login', query: { redirect: route.fullPath } })
}

function handleLogout() {
  userStore.logout()
  router.push({ path: '/login', query: { redirect: route.fullPath } })
}

onMounted(() => {
  loadMovies()
  loadRecommends()
})
</script>

<style scoped>
.topbar {
  display: flex;
  align-items: center;
  gap: 24px;
  padding: 12px 32px;
  background: #1f2d3d;
  color: #fff;
}
.brand {
  font-size: 18px;
  font-weight: 600;
  cursor: pointer;
  white-space: nowrap;
}
.search-box {
  flex: 1;
  max-width: 480px;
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
  max-width: 1200px;
  margin: 0 auto;
  padding: 16px 24px 48px;
}
.section-title {
  margin: 24px 0 16px;
  border-left: 4px solid #f56c6c;
  padding-left: 8px;
}
.movie-grid {
  display: grid;
  grid-template-columns: repeat(6, 1fr);
  gap: 16px;
  min-height: 200px;
}
.movie-card {
  cursor: pointer;
  transition: transform 0.15s;
}
.movie-card:hover {
  transform: translateY(-4px);
}
.poster-wrap {
  position: relative;
  border-radius: 6px;
  overflow: hidden;
  aspect-ratio: 5 / 7;
  background: #e4e7ed;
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
  font-size: 14px;
}
.rating {
  position: absolute;
  right: 6px;
  bottom: 6px;
  background: rgba(0, 0, 0, 0.65);
  color: #ffb400;
  font-size: 13px;
  font-weight: 600;
  padding: 1px 6px;
  border-radius: 4px;
}
.movie-title {
  margin-top: 8px;
  text-align: center;
  font-size: 14px;
  color: #303133;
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
}
.placeholder-card :deep(.el-card__body) {
  display: flex;
  flex-direction: column;
  align-items: center;
  gap: 8px;
  padding: 32px;
}
</style>
