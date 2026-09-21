<template>
  <div class="admin-page">
    <el-card class="placeholder-card">
      <template #header>
        <div class="card-header">
          <span>后台管理（任务卡01 占位页）</span>
          <div>
            <el-button size="small" @click="router.push('/')">返回前台</el-button>
            <el-button size="small" type="danger" plain @click="handleLogout">退出登录</el-button>
          </div>
        </div>
      </template>
      <el-result
        icon="success"
        title="管理员登录成功"
        :sub-title="`当前管理员：${userStore.username}。电影/影厅/排期/订单/统计/用户管理将在后续任务卡中实现。`"
      />
    </el-card>
  </div>
</template>

<script setup>
import { useRouter } from 'vue-router'
import { useUserStore } from '../../stores/user'

const router = useRouter()
const userStore = useUserStore()

function handleLogout() {
  userStore.logout()
  router.push('/login')
}
</script>

<style scoped>
.admin-page {
  padding: 40px;
  display: flex;
  justify-content: center;
}
.placeholder-card {
  width: 640px;
}
.card-header {
  display: flex;
  justify-content: space-between;
  align-items: center;
}
</style>
