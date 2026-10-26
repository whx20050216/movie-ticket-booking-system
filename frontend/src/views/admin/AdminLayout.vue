<template>
  <el-container class="admin-layout">
    <el-aside width="200px" class="aside">
      <div class="logo">🎬 影院后台</div>
      <el-menu :default-active="route.path" router background-color="#14161F" text-color="#9CA0AE"
               active-text-color="#E63946">
        <el-menu-item index="/admin/movies">电影管理</el-menu-item>
        <el-menu-item index="/admin/halls">影厅管理</el-menu-item>
        <el-menu-item index="/admin/schedules">排期管理</el-menu-item>
        <el-menu-item index="/admin/orders">订单管理</el-menu-item>
        <el-menu-item index="/admin/stats">销售统计</el-menu-item>
        <el-menu-item index="/admin/users">用户管理</el-menu-item>
      </el-menu>
    </el-aside>
    <el-container>
      <el-header class="header">
        <span class="title">电影院订票系统 · 管理后台</span>
        <div class="user-area">
          <span class="username">{{ userStore.username }}</span>
          <el-button size="small" @click="router.push('/')">前台首页</el-button>
          <el-button size="small" type="danger" plain @click="handleLogout">退出</el-button>
        </div>
      </el-header>
      <el-main class="main">
        <router-view />
      </el-main>
    </el-container>
  </el-container>
</template>

<script setup>
import { useRoute, useRouter } from 'vue-router'
import { ElAside, ElButton, ElContainer, ElHeader, ElMain, ElMenu, ElMenuItem } from 'element-plus'
import { useUserStore } from '../../stores/user'

const route = useRoute()
const router = useRouter()
const userStore = useUserStore()

function handleLogout() {
  userStore.logout()
  router.push('/login')
}
</script>

<style scoped>
.admin-layout {
  min-height: 100vh;
}
.aside {
  background: #14161F;
}
.logo {
  color: #fff;
  font-size: 16px;
  font-weight: 600;
  text-align: center;
  padding: 18px 0;
  border-bottom: 1px solid rgba(255, 255, 255, 0.1);
}
.aside :deep(.el-menu) {
  border-right: none;
}
.header {
  display: flex;
  align-items: center;
  background: #fff;
  border-bottom: 1px solid #e4e7ed;
}
.title {
  font-weight: 600;
}
.user-area {
  margin-left: auto;
  display: flex;
  align-items: center;
  gap: 8px;
}
.username {
  color: var(--primary);
  font-weight: 600;
}
.main {
  background: var(--bg-page);
  min-width: 0;
}
@media (max-width: 720px) {
  .admin-layout {
    display: block;
  }
  .aside {
    width: 100% !important;
    overflow-x: auto;
  }
  .logo {
    padding: 12px;
  }
  .aside :deep(.el-menu) {
    display: flex;
    width: max-content;
    min-width: 100%;
  }
  .aside :deep(.el-menu-item) {
    padding: 0 14px;
  }
  .header {
    height: auto;
    min-height: 60px;
    flex-wrap: wrap;
    gap: 8px;
    padding: 8px 12px;
  }
  .header .title {
    font-size: 14px;
  }
  .main {
    padding: 0;
    overflow-x: auto;
  }
}
</style>
