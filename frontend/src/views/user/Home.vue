<template>
  <div class="home-page">
    <el-card class="placeholder-card">
      <template #header>
        <div class="card-header">
          <span>首页（任务卡01 占位页）</span>
          <div>
            <el-button v-if="userStore.isAdmin" size="small" @click="router.push('/admin')">
              进入后台
            </el-button>
            <el-button size="small" type="danger" plain @click="handleLogout">退出登录</el-button>
          </div>
        </div>
      </template>
      <el-result
        icon="success"
        title="登录成功"
        :sub-title="`当前用户名：${profile.nickname || userStore.username}（角色：${profile.role || userStore.user?.role}）`"
      />
      <el-descriptions v-if="profile.username" :column="2" border>
        <el-descriptions-item label="用户名">{{ profile.username }}</el-descriptions-item>
        <el-descriptions-item label="昵称">{{ profile.nickname }}</el-descriptions-item>
        <el-descriptions-item label="手机号">{{ profile.phone || '-' }}</el-descriptions-item>
        <el-descriptions-item label="邮箱">{{ profile.email || '-' }}</el-descriptions-item>
      </el-descriptions>
    </el-card>
  </div>
</template>

<script setup>
import { onMounted, ref } from 'vue'
import { useRouter } from 'vue-router'
import { getProfile } from '../../api/auth'
import { useUserStore } from '../../stores/user'

const router = useRouter()
const userStore = useUserStore()
const profile = ref({})

onMounted(async () => {
  // 调用需鉴权的资料接口，证明"前端 → 后端 → MySQL"全链路通畅
  const res = await getProfile()
  profile.value = res.data
})

function handleLogout() {
  userStore.logout()
  router.push('/login')
}
</script>

<style scoped>
.home-page {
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
