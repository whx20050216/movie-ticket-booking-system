<template>
  <div>
    <!-- 返回导航（DOC-003 v1.3.6 §5：后台各页 → 后台布局） -->
    <div class="page-back">
      <el-button size="small" @click="$router.push('/admin')">← 返回后台</el-button>
    </div>
    <!-- 查询栏 -->
    <div class="query-bar">
      <el-date-picker v-model="query.date" type="date" value-format="YYYY-MM-DD" placeholder="按日期筛选"
                      clearable style="width: 160px" />
      <el-button type="primary" @click="load(1)">查询</el-button>
      <el-button @click="query.date = ''; load(1)">重置</el-button>
      <el-button type="success" @click="openDialog()">新增排期</el-button>
    </div>

    <el-table v-loading="loading" :data="rows" border stripe>
      <el-table-column prop="id" label="ID" width="70" />
      <el-table-column prop="movieTitle" label="电影" min-width="150" show-overflow-tooltip />
      <el-table-column prop="hallName" label="影厅" width="100" />
      <el-table-column prop="showDate" label="日期" width="110" />
      <el-table-column prop="startTime" label="开场时间" width="90" />
      <el-table-column label="票价" width="90">
        <template #default="{ row }">¥{{ row.price.toFixed(2) }}</template>
      </el-table-column>
      <el-table-column label="状态" width="80">
        <template #default="{ row }">
          <el-tag :type="row.status === 1 ? 'success' : 'info'">{{ row.status === 1 ? '有效' : '取消' }}</el-tag>
        </template>
      </el-table-column>
      <el-table-column label="操作" width="160" fixed="right">
        <template #default="{ row }">
          <el-button size="small" :disabled="isPending(row.id)" @click="openDialog(row)">编辑</el-button>
          <el-popconfirm title="确定删除该排期？已有订单的排期无法删除" @confirm="remove(row)">
            <template #reference>
              <el-button size="small" type="danger" :disabled="isPending(row.id)">删除</el-button>
            </template>
          </el-popconfirm>
        </template>
      </el-table-column>
    </el-table>

    <div class="pager">
      <el-pagination v-model:current-page="query.page" v-model:page-size="query.size" :total="total"
                     layout="total, prev, pager, next" background @change="load()" />
    </div>

    <!-- 新增/编辑排期 -->
    <el-dialog v-model="dialog.visible" :title="dialog.form.id ? '编辑排期' : '新增排期'" width="460px">
      <el-form ref="formRef" :model="dialog.form" :rules="rules" label-width="90px">
        <el-form-item label="电影" prop="movieId">
          <el-select v-model="dialog.form.movieId" filterable remote :remote-method="searchMovies"
                     :loading="movieSearchLoading" style="width: 100%" placeholder="搜索可排期电影">
            <el-option v-for="m in movieOptions" :key="m.id" :label="m.title" :value="m.id" />
          </el-select>
        </el-form-item>
        <el-form-item label="影厅" prop="hallId">
          <el-select v-model="dialog.form.hallId" style="width: 100%">
            <el-option v-for="h in hallOptions" :key="h.id" :label="`${h.name}（${h.rows}×${h.cols}）`" :value="h.id" />
          </el-select>
        </el-form-item>
        <el-form-item label="放映日期" prop="showDate">
          <el-date-picker v-model="dialog.form.showDate" type="date" value-format="YYYY-MM-DD"
                          :disabled-date="(d) => d < new Date(new Date().setHours(0, 0, 0, 0))" style="width: 100%" />
        </el-form-item>
        <el-form-item label="开场时间" prop="startTime">
          <el-time-picker v-model="dialog.form.startTime" format="HH:mm" value-format="HH:mm:ss"
                          :clearable="false" style="width: 100%" />
        </el-form-item>
        <el-form-item label="票价" prop="price">
          <el-input-number v-model="dialog.form.price" :min="0.01" :max="9999" :precision="2" />
        </el-form-item>
      </el-form>
      <template #footer>
        <el-button @click="dialog.visible = false">取消</el-button>
        <el-button type="primary" :loading="dialog.saving" @click="save">保存</el-button>
      </template>
    </el-dialog>
  </div>
</template>

<script setup>
import { onBeforeUnmount, onMounted, reactive, ref } from 'vue'
import { ElButton, ElDatePicker, ElDialog, ElForm, ElFormItem, ElInputNumber, ElMessage, ElMessageBox, ElOption, ElPagination, ElPopconfirm, ElSelect, ElTable, ElTableColumn, ElTag, ElTimePicker } from 'element-plus'
import {
  adminGetSchedules, adminCreateSchedule, adminUpdateSchedule, adminDeleteSchedule,
  adminGetMovies, adminGetHalls
} from '../../api/admin'
import { createLatestRequest } from '../../utils/latestRequest'

const requests = createLatestRequest()
const optionRequests = createLatestRequest()
const loading = ref(false)
const rows = ref([])
const total = ref(0)
const pendingIds = ref(new Set())
const query = reactive({ page: 1, size: 10, date: '' })
const formRef = ref()
const dialog = reactive({ visible: false, saving: false, form: {} })
const movieOptions = ref([])
const hallOptions = ref([])
const movieSearchLoading = ref(false)
const rules = {
  movieId: [{ required: true, message: '请选择电影', trigger: 'change' }],
  hallId: [{ required: true, message: '请选择影厅', trigger: 'change' }],
  showDate: [{ required: true, message: '请选择日期', trigger: 'change' }],
  startTime: [{ required: true, message: '请选择开场时间', trigger: 'change' }],
  price: [{ required: true, message: '请输入票价', trigger: 'blur' }]
}
function isPending(id) { return pendingIds.value.has(id) }
function setPending(id, value) {
  const next = new Set(pendingIds.value)
  if (value) next.add(id)
  else next.delete(id)
  pendingIds.value = next
}
async function load(page) {
  if (page) query.page = page
  const requestId = requests.next()
  loading.value = true
  try {
    const res = await adminGetSchedules({ page: query.page, size: query.size, date: query.date || undefined })
    if (!requests.isLatest(requestId)) return
    if (!res.data.records.length && query.page > 1) {
      query.page -= 1
      return load()
    }
    rows.value = res.data.records
    total.value = res.data.total
  } finally {
    if (requests.isLatest(requestId)) loading.value = false
  }
}
async function searchMovies(keyword = '') {
  const requestId = optionRequests.next()
  movieSearchLoading.value = true
  try {
    const params = { page: 1, size: 20, keyword: keyword || undefined }
    const [showing, upcoming] = await Promise.all([
      adminGetMovies({ ...params, status: 'SHOWING' }),
      adminGetMovies({ ...params, status: 'UPCOMING' })
    ])
    if (!optionRequests.isLatest(requestId)) return
    const currentRow = rows.value.find((row) => row.id === dialog.form.id)
    const current = currentRow ? [{ id: currentRow.movieId, title: currentRow.movieTitle }] : []
    movieOptions.value = [...current, ...showing.data.records, ...upcoming.data.records]
      .filter((movie, index, all) => all.findIndex((item) => item.id === movie.id) === index)
  } finally {
    if (optionRequests.isLatest(requestId)) movieSearchLoading.value = false
  }
}
async function openDialog(row) {
  dialog.form = row ? {
    id: row.id, movieId: row.movieId, hallId: row.hallId, showDate: row.showDate,
    startTime: row.startTime && row.startTime.length === 5 ? `${row.startTime}:00` : row.startTime,
    price: row.price
  } : { movieId: null, hallId: null, showDate: null, startTime: '19:00:00', price: 39.9 }
  await Promise.all([searchMovies(), adminGetHalls().then((res) => { hallOptions.value = res.data })])
  dialog.visible = true
}
async function save() {
  if (dialog.saving) return
  await formRef.value.validate()
  if (dialog.form.id) {
    const original = rows.value.find((r) => r.id === dialog.form.id)
    if (original && original.hallId !== dialog.form.hallId) {
      await ElMessageBox.confirm(
        '更换影厅将删除原座位记录并按新影厅布局重建，且要求当前排期无任何锁定/已售座位。确认继续？',
        '更换影厅确认',
        { type: 'warning', confirmButtonText: '确认更换', cancelButtonText: '取消' }
      )
    }
  }
  dialog.saving = true
  try {
    if (dialog.form.id) {
      const res = await adminUpdateSchedule(dialog.form)
      ElMessage.success(res.data.seatChanged ? `更新成功，座位已按新影厅重建（共 ${res.data.seatCount} 个）` : '更新成功')
    } else {
      const res = await adminCreateSchedule(dialog.form)
      ElMessage.success(`创建成功，已生成 ${res.data.seatCount} 个座位`)
    }
    dialog.visible = false
    await load()
  } catch {
    // 拦截器已提示
  } finally {
    dialog.saving = false
  }
}
async function remove(row) {
  if (isPending(row.id)) return
  setPending(row.id, true)
  try {
    await adminDeleteSchedule(row.id)
    ElMessage.success('删除成功')
  } catch {
    // 拦截器已提示
  } finally {
    setPending(row.id, false)
    await load()
  }
}
onMounted(() => load())
onBeforeUnmount(() => {
  requests.invalidate()
  optionRequests.invalidate()
})
</script>

<style scoped>
.query-bar {
  display: flex;
  gap: 12px;
  margin-bottom: 16px;
}
.pager {
  display: flex;
  justify-content: flex-end;
  margin-top: 16px;
}
.page-back {
  padding: 12px 16px 0;
}
</style>
