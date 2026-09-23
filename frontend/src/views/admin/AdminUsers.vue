<template>
  <div v-loading="loading" class="page">
    <!-- 返回导航（DOC-003 v1.3.6 §5：后台各页 → 后台布局） -->
    <div class="page-back">
      <el-button size="small" @click="$router.push('/admin')">← 返回后台</el-button>
    </div>
    <el-table :data="records" border stripe>
      <el-table-column prop="id" label="ID" width="70" />
      <el-table-column prop="username" label="用户名" width="130" />
      <el-table-column prop="nickname" label="昵称" min-width="130" />
      <el-table-column prop="phone" label="手机" width="130">
        <template #default="{ row }">{{ row.phone || '-' }}</template>
      </el-table-column>
      <el-table-column label="角色" width="90">
        <template #default="{ row }">
          <el-tag :type="row.role === 'ADMIN' ? 'danger' : 'primary'" size="small">
            {{ row.role === 'ADMIN' ? '管理员' : '用户' }}
          </el-tag>
        </template>
      </el-table-column>
      <el-table-column label="状态" width="90">
        <template #default="{ row }">
          <el-tag :type="row.status === 1 ? 'success' : 'info'" size="small">
            {{ row.status === 1 ? '正常' : '封禁' }}
          </el-tag>
        </template>
      </el-table-column>
      <el-table-column label="注册时间" width="170">
        <template #default="{ row }">{{ formatTime(row.createTime) }}</template>
      </el-table-column>
      <el-table-column label="操作" width="110" fixed="right">
        <template #default="{ row }">
          <el-button
            v-if="row.status === 1"
            type="danger"
            size="small"
            plain
            @click="handleToggle(row)"
          >封禁</el-button>
          <el-button
            v-else
            type="success"
            size="small"
            plain
            @click="handleToggle(row)"
          >启用</el-button>
        </template>
      </el-table-column>
    </el-table>

    <div class="pager">
      <el-pagination
        v-model:current-page="page"
        :page-size="size"
        :total="total"
        layout="total, prev, pager, next"
        background
        @current-change="loadUsers"
      />
    </div>
  </div>
</template>

<script setup>
import { onMounted, ref } from 'vue'
import { ElMessage, ElMessageBox } from 'element-plus'
import { adminGetUsers, adminUpdateUserStatus } from '../../api/admin'

const loading = ref(false)
const records = ref([])
const page = ref(1)
const size = 10
const total = ref(0)

function formatTime(t) {
  return t ? t.replace('T', ' ').slice(0, 19) : ''
}

async function loadUsers() {
  loading.value = true
  try {
    const res = await adminGetUsers({ page: page.value, size })
    records.value = res.data.records
    total.value = res.data.total
  } finally {
    loading.value = false
  }
}

/** A7 启用/封禁切换（二次确认）；封禁后该用户已签发 JWT 立即失效（拦截器实时校验） */
async function handleToggle(row) {
  const ban = row.status === 1
  try {
    await ElMessageBox.confirm(
      ban ? `确定封禁用户「${row.username}」吗？封禁后其已登录状态立即失效。`
          : `确定恢复用户「${row.username}」吗？`,
      ban ? '封禁用户' : '启用用户',
      { type: 'warning', confirmButtonText: '确定', cancelButtonText: '取消' }
    )
  } catch {
    return
  }
  try {
    await adminUpdateUserStatus(row.id, ban ? 0 : 1)
    ElMessage.success(ban ? '已封禁，该用户令牌立即失效' : '已启用')
    loadUsers()
  } catch {
    loadUsers()
  }
}

onMounted(loadUsers)
</script>

<style scoped>
.page {
  padding: 16px;
}
.page-back {
  margin-bottom: 12px;
}
.pager {
  display: flex;
  justify-content: center;
  margin-top: 16px;
}
</style>
