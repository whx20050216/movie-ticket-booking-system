<template>
  <div>
    <!-- 电影管理为后台顶层页面，不设返回按钮（DOC-003 v1.3.6 §5） -->
    <!-- 查询栏 -->
    <div class="query-bar">
      <el-select v-model="query.status" placeholder="全部状态" clearable style="width: 140px">
        <el-option label="在映" value="SHOWING" />
        <el-option label="即将上映" value="UPCOMING" />
        <el-option label="已下架" value="OFF" />
      </el-select>
      <el-input v-model="query.keyword" placeholder="片名 / 导演 / 主演" clearable style="width: 220px"
                @keyup.enter="load(1)" />
      <el-button type="primary" @click="load(1)">查询</el-button>
      <el-button type="success" @click="openDialog()">新增电影</el-button>
    </div>

    <!-- 表格 -->
    <el-table v-loading="loading" :data="rows" border stripe>
      <el-table-column label="海报" width="80">
        <template #default="{ row }">
          <el-image :src="row.poster" fit="cover" referrerpolicy="no-referrer" style="width: 40px; height: 56px">
            <template #error>
              <div class="poster-fallback">无</div>
            </template>
          </el-image>
        </template>
      </el-table-column>
      <el-table-column prop="title" label="片名" min-width="140" show-overflow-tooltip />
      <el-table-column prop="director" label="导演" width="110" show-overflow-tooltip />
      <el-table-column prop="genre" label="类型" width="100" />
      <el-table-column prop="duration" label="时长(分)" width="90" />
      <el-table-column label="评分" width="70">
        <template #default="{ row }">{{ row.rating != null ? row.rating.toFixed(1) : '-' }}</template>
      </el-table-column>
      <el-table-column label="状态" width="90">
        <template #default="{ row }">
          <el-tag :type="statusTag(row.status)">{{ statusText(row.status) }}</el-tag>
        </template>
      </el-table-column>
      <el-table-column label="操作" width="220" fixed="right">
        <template #default="{ row }">
          <el-button size="small" :disabled="isPending(row.id)" @click="openDialog(row)">编辑</el-button>
          <el-button size="small" :type="row.status === 'OFF' ? 'success' : 'warning'"
                     :disabled="isPending(row.id)" :loading="isPending(row.id)" @click="toggleStatus(row)">
            {{ row.status === 'OFF' ? '上架' : '下架' }}
          </el-button>
          <el-popconfirm title="确定删除该电影？有有效排期的电影无法删除" @confirm="remove(row)">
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

    <!-- 新增/编辑表单 -->
    <el-dialog v-model="dialog.visible" :title="dialog.form.id ? '编辑电影' : '新增电影'" width="560px">
      <el-form ref="formRef" :model="dialog.form" :rules="rules" label-width="90px">
        <el-form-item label="片名" prop="title">
          <el-input v-model="dialog.form.title" />
        </el-form-item>
        <el-form-item label="海报 URL">
          <el-input v-model="dialog.form.poster" placeholder="https://..." />
        </el-form-item>
        <el-form-item label="导演">
          <el-input v-model="dialog.form.director" />
        </el-form-item>
        <el-form-item label="主演">
          <el-input v-model="dialog.form.actors" />
        </el-form-item>
        <el-form-item label="时长(分钟)" prop="duration">
          <el-input-number v-model="dialog.form.duration" :min="1" :max="600" />
        </el-form-item>
        <el-form-item label="类型">
          <el-input v-model="dialog.form.genre" />
        </el-form-item>
        <el-form-item label="上映日期">
          <el-date-picker v-model="dialog.form.releaseDate" type="date" value-format="YYYY-MM-DD"
                          style="width: 100%" />
        </el-form-item>
        <el-form-item label="评分">
          <el-input-number v-model="dialog.form.rating" :min="0" :max="10" :step="0.1" :precision="1" />
        </el-form-item>
        <el-form-item label="状态" prop="status">
          <el-select v-model="dialog.form.status" style="width: 100%">
            <el-option label="即将上映" value="UPCOMING" />
            <el-option label="在映" value="SHOWING" />
            <el-option label="已下架" value="OFF" />
          </el-select>
        </el-form-item>
        <el-form-item label="简介">
          <el-input v-model="dialog.form.synopsis" type="textarea" :rows="3" />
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
import { ElButton, ElDatePicker, ElDialog, ElForm, ElFormItem, ElImage, ElInput, ElInputNumber, ElMessage, ElOption, ElPagination, ElPopconfirm, ElSelect, ElTable, ElTableColumn, ElTag } from 'element-plus'
import {
  adminGetMovies, adminCreateMovie, adminUpdateMovie, adminDeleteMovie, adminUpdateMovieStatus
} from '../../api/admin'
import { createLatestRequest } from '../../utils/latestRequest'

const requests = createLatestRequest()
const loading = ref(false)
const rows = ref([])
const total = ref(0)
const pendingIds = ref(new Set())
const query = reactive({ page: 1, size: 10, status: '', keyword: '' })
const formRef = ref()
const dialog = reactive({ visible: false, saving: false, form: {} })
const rules = {
  title: [{ required: true, message: '请输入片名', trigger: 'blur' }],
  duration: [{ required: true, message: '请输入时长', trigger: 'blur' }],
  status: [{ required: true, message: '请选择状态', trigger: 'change' }]
}
function statusTag(s) { return { SHOWING: 'success', UPCOMING: 'primary', OFF: 'info' }[s] || 'info' }
function statusText(s) { return { SHOWING: '在映', UPCOMING: '即将上映', OFF: '已下架' }[s] || s }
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
    const res = await adminGetMovies({ ...query, status: query.status || undefined, keyword: query.keyword || undefined })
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
function openDialog(row) {
  dialog.form = row ? { ...row } : { title: '', poster: '', director: '', actors: '', duration: 120, genre: '', releaseDate: null, rating: null, status: 'SHOWING', synopsis: '' }
  dialog.visible = true
}
async function save() {
  if (dialog.saving) return
  await formRef.value.validate()
  dialog.saving = true
  try {
    if (dialog.form.id) {
      await adminUpdateMovie(dialog.form)
      ElMessage.success('更新成功')
    } else {
      await adminCreateMovie(dialog.form)
      ElMessage.success('新增成功')
    }
    dialog.visible = false
    await load()
  } finally {
    dialog.saving = false
  }
}
async function toggleStatus(row) {
  if (isPending(row.id)) return
  const next = row.status === 'OFF' ? 'SHOWING' : 'OFF'
  setPending(row.id, true)
  try {
    await adminUpdateMovieStatus(row.id, next)
    ElMessage.success(next === 'OFF' ? '已下架' : '已上架')
  } catch {
    // 拦截器已提示，finally 刷新状态
  } finally {
    setPending(row.id, false)
    await load()
  }
}
async function remove(row) {
  if (isPending(row.id)) return
  setPending(row.id, true)
  try {
    await adminDeleteMovie(row.id)
    ElMessage.success('删除成功')
  } catch {
    // 拦截器已提示
  } finally {
    setPending(row.id, false)
    await load()
  }
}
onMounted(() => load())
onBeforeUnmount(() => requests.invalidate())
</script>

<style scoped>
.query-bar {
  display: flex;
  gap: 12px;
  margin-bottom: 16px;
}
.poster-fallback {
  display: flex;
  align-items: center;
  justify-content: center;
  width: 40px;
  height: 56px;
  background: #e4e7ed;
  color: #909399;
  font-size: 12px;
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
