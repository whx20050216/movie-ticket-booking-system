<template>
  <div class="profile-page">
    <header class="topbar">
      <!-- 返回导航（DOC-003 v1.3.6 §5：个人中心 → 首页） -->
      <el-button size="small" class="back-btn" @click="router.push('/')">← 返回</el-button>
      <div class="brand" @click="router.push('/')">🎬 电影院订票系统</div>
      <div class="user-area">
        <span class="username">{{ userStore.user?.nickname || userStore.username }}</span>
        <el-button size="small" class="ghost-btn" @click="router.push('/orders')">我的订单</el-button>
        <el-button size="small" type="danger" plain @click="handleLogout">退出</el-button>
      </div>
    </header>

    <main v-loading="loading" class="main">
      <h2 class="page-title">个人中心</h2>

      <!-- 基本资料（GET/PUT /api/auth/profile） -->
      <section class="card">
        <h3 class="card-title">基本资料</h3>
        <el-form label-width="80px" class="form" @submit.prevent>
          <el-form-item label="用户名">
            <el-input :model-value="profile.username" disabled />
          </el-form-item>
          <el-form-item label="昵称">
            <el-input v-model="profile.nickname" maxlength="32" placeholder="未设置" />
          </el-form-item>
          <el-form-item label="手机号">
            <el-input v-model="profile.phone" maxlength="20" placeholder="未设置" />
          </el-form-item>
          <el-form-item label="邮箱">
            <el-input v-model="profile.email" maxlength="64" placeholder="未设置" />
          </el-form-item>
          <el-form-item>
            <el-button type="primary" :loading="saving" @click="handleSaveProfile">保存资料</el-button>
          </el-form-item>
        </el-form>
      </section>

      <!-- 修改密码（PUT /api/auth/password，后端校验原密码） -->
      <section class="card">
        <h3 class="card-title">修改密码</h3>
        <el-form label-width="80px" class="form" @submit.prevent>
          <el-form-item label="原密码">
            <el-input v-model="pwd.oldPassword" type="password" show-password placeholder="请输入当前密码" />
          </el-form-item>
          <el-form-item label="新密码">
            <el-input v-model="pwd.newPassword" type="password" show-password placeholder="6~32 位" />
          </el-form-item>
          <el-form-item label="确认密码">
            <el-input v-model="pwd.confirm" type="password" show-password placeholder="再次输入新密码" />
          </el-form-item>
          <el-form-item>
            <el-button type="primary" :loading="changing" @click="handleChangePassword">修改密码</el-button>
          </el-form-item>
        </el-form>
      </section>
    </main>
  </div>
</template>

<script setup>
import { onMounted, reactive, ref } from 'vue'
import { useRoute, useRouter } from 'vue-router'
import { ElButton, ElForm, ElFormItem, ElInput, ElMessage } from 'element-plus'
import { useUserStore } from '../../stores/user'
import { getProfile, updateProfile, updatePassword } from '../../api/auth'

const router = useRouter()
const route = useRoute()
const userStore = useUserStore()

const loading = ref(false)
const saving = ref(false)
const changing = ref(false)

const profile = reactive({
  username: '',
  nickname: '',
  phone: '',
  email: ''
})

const pwd = reactive({
  oldPassword: '',
  newPassword: '',
  confirm: ''
})

async function loadProfile() {
  loading.value = true
  try {
    const res = await getProfile()
    Object.assign(profile, {
      username: res.data.username || '',
      nickname: res.data.nickname || '',
      phone: res.data.phone || '',
      email: res.data.email || ''
    })
  } finally {
    loading.value = false
  }
}

async function handleSaveProfile() {
  if (saving.value) return
  saving.value = true
  try {
    const res = await updateProfile({
      nickname: profile.nickname || null,
      phone: profile.phone || null,
      email: profile.email || null
    })
    userStore.setUser({ ...userStore.user, ...res.data })
    ElMessage.success('资料已保存')
  } finally {
    saving.value = false
  }
}

async function handleChangePassword() {
  if (changing.value) return
  if (!pwd.oldPassword) {
    ElMessage.warning('请输入原密码')
    return
  }
  if (!pwd.newPassword || pwd.newPassword.length < 6 || pwd.newPassword.length > 32) {
    ElMessage.warning('新密码长度须为 6~32 位')
    return
  }
  if (pwd.newPassword !== pwd.confirm) {
    ElMessage.warning('两次输入的新密码不一致')
    return
  }
  changing.value = true
  try {
    await updatePassword({ oldPassword: pwd.oldPassword, newPassword: pwd.newPassword })
    ElMessage.success('密码修改成功，下次登录请使用新密码')
    pwd.oldPassword = ''
    pwd.newPassword = ''
    pwd.confirm = ''
  } finally {
    changing.value = false
  }
}

function handleLogout() {
  userStore.logout()
  router.push({ path: '/login', query: { redirect: route.fullPath } })
}

onMounted(loadProfile)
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
  max-width: 640px;
  margin: 0 auto;
  padding: 24px;
  min-height: 400px;
}
.page-title {
  margin: 0 0 16px;
}
.card {
  padding: 20px 24px;
  margin-bottom: 16px;
  border-radius: var(--radius-m);
  background: #fff;
  box-shadow: var(--shadow-card);
}
.card-title {
  margin: 0 0 16px;
  padding-left: 10px;
  border-left: 4px solid var(--primary);
  font-size: 15px;
  font-weight: 600;
  color: var(--text-1);
}
.form {
  max-width: 420px;
}
</style>
