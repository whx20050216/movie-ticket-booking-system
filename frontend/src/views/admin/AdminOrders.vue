<template>
  <div v-loading="loading" class="page">
    <!-- 返回导航（DOC-003 v1.3.6 §5：后台各页 → 后台布局） -->
    <div class="page-back">
      <el-button size="small" @click="$router.push('/admin')">← 返回后台</el-button>
    </div>
    <!-- 查询栏：orderNo 精确 / username 模糊 / status 组合筛选（DOC-003 §3.6 A5） -->
    <div class="query-bar">
      <el-input
        v-model="query.orderNo"
        placeholder="订单号（精确）"
        clearable
        style="width: 220px"
        @keyup.enter="handleSearch"
        @clear="handleSearch"
      />
      <el-input
        v-model="query.username"
        placeholder="用户名（模糊）"
        clearable
        style="width: 180px"
        @keyup.enter="handleSearch"
        @clear="handleSearch"
      />
      <el-select v-model="query.status" placeholder="状态" clearable style="width: 130px" @change="handleSearch">
        <el-option label="待支付" value="PENDING" />
        <el-option label="已出票" value="PAID" />
        <el-option label="已取消" value="CANCELLED" />
        <el-option label="已退票" value="REFUNDED" />
      </el-select>
      <el-button type="primary" :icon="Search" @click="handleSearch">查询</el-button>
    </div>

    <el-table :data="records" border stripe>
      <el-table-column prop="id" label="ID" width="70" />
      <el-table-column prop="orderNo" label="订单号" min-width="200" />
      <el-table-column prop="username" label="用户" width="110" />
      <el-table-column prop="movieTitle" label="影片" min-width="130" />
      <el-table-column prop="hallName" label="影厅" width="100" />
      <el-table-column label="总价" width="100">
        <template #default="{ row }">¥{{ Number(row.totalPrice).toFixed(2) }}</template>
      </el-table-column>
      <el-table-column label="状态" width="90">
        <template #default="{ row }">
          <el-tag :type="statusType(row.status)" size="small">{{ statusText(row.status) }}</el-tag>
        </template>
      </el-table-column>
      <el-table-column prop="operator" label="操作人" width="90">
        <template #default="{ row }">{{ row.operator || '-' }}</template>
      </el-table-column>
      <el-table-column label="下单时间" width="160">
        <template #default="{ row }">{{ formatTime(row.createTime) }}</template>
      </el-table-column>
      <el-table-column label="操作" width="120" fixed="right">
        <template #default="{ row }">
          <el-button
            v-if="row.status === 'PAID'"
            type="danger"
            size="small"
            plain
            :loading="isPending(row.id)"
            :disabled="isPending(row.id)"
            @click="handleRefund(row)"
          >强制退票</el-button>
        </template>
      </el-table-column>
      <template #empty>暂无订单</template>
    </el-table>

    <div class="pager">
      <el-pagination
        v-model:current-page="page"
        :page-size="size"
        :total="total"
        layout="total, prev, pager, next"
        background
        @current-change="loadOrders"
      />
    </div>
  </div>
</template>

<script setup>
import { onBeforeUnmount, onMounted, reactive, ref } from 'vue'
import { ElButton, ElInput, ElMessage, ElMessageBox, ElOption, ElPagination, ElSelect, ElTable, ElTableColumn, ElTag } from 'element-plus'
import { Search } from '@element-plus/icons-vue'
import { adminGetOrders, adminRefundOrder } from '../../api/admin'
import { createLatestRequest } from '../../utils/latestRequest'

const requests = createLatestRequest()
const loading = ref(false)
const records = ref([])
const page = ref(1)
const size = 10
const total = ref(0)
const pendingIds = ref(new Set())
const query = reactive({ orderNo: '', username: '', status: '' })
const STATUS_TEXT = { PENDING: '待支付', PAID: '已出票', CANCELLED: '已取消', REFUNDED: '已退票' }
const STATUS_TYPE = { PENDING: 'warning', PAID: 'success', CANCELLED: 'info', REFUNDED: 'danger' }
function statusText(s) { return STATUS_TEXT[s] || s }
function statusType(s) { return STATUS_TYPE[s] || 'info' }
function formatTime(t) { return t ? t.replace('T', ' ').slice(0, 19) : '' }
function isPending(id) { return pendingIds.value.has(id) }
function setPending(id, value) {
  const next = new Set(pendingIds.value)
  if (value) next.add(id)
  else next.delete(id)
  pendingIds.value = next
}
async function loadOrders() {
  const requestId = requests.next()
  loading.value = true
  try {
    const res = await adminGetOrders({ page: page.value, size,
      orderNo: query.orderNo || undefined, username: query.username || undefined, status: query.status || undefined })
    if (!requests.isLatest(requestId)) return
    if (!res.data.records.length && page.value > 1) {
      page.value -= 1
      return loadOrders()
    }
    records.value = res.data.records
    total.value = res.data.total
  } finally {
    if (requests.isLatest(requestId)) loading.value = false
  }
}
function handleSearch() {
  page.value = 1
  loadOrders()
}
async function handleRefund(row) {
  if (isPending(row.id)) return
  try {
    await ElMessageBox.confirm(`确定对订单 ${row.orderNo}（${row.username} / ${row.movieTitle}）执行强制退票吗？`,
      '强制退票', { type: 'warning', confirmButtonText: '确定退票', cancelButtonText: '取消' })
  } catch {
    return
  }
  if (isPending(row.id)) return
  setPending(row.id, true)
  try {
    await adminRefundOrder(row.id)
    ElMessage.success('强制退票成功，座位已释放')
  } catch {
    // 拦截器已提示
  } finally {
    setPending(row.id, false)
    await loadOrders()
  }
}
onMounted(loadOrders)
onBeforeUnmount(() => requests.invalidate())
</script>

<style scoped>
.page {
  padding: 16px;
}
.page-back {
  margin-bottom: 12px;
}
.query-bar {
  display: flex;
  gap: 12px;
  margin-bottom: 16px;
  flex-wrap: wrap;
}
.pager {
  display: flex;
  justify-content: center;
  margin-top: 16px;
}
</style>
