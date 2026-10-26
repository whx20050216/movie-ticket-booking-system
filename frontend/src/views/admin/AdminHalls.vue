<template>
  <div>
    <!-- 返回导航（DOC-003 v1.3.6 §5：后台各页 → 后台布局） -->
    <div class="page-back">
      <el-button size="small" @click="$router.push('/admin')">← 返回后台</el-button>
    </div>
    <div class="query-bar">
      <el-button type="success" @click="openDialog()">新增影厅</el-button>
    </div>

    <el-table v-loading="loading" :data="rows" border stripe>
      <el-table-column prop="id" label="ID" width="70" />
      <el-table-column prop="name" label="影厅名" min-width="140" />
      <el-table-column label="座位布局" width="140">
        <template #default="{ row }">{{ row.rows }} 行 × {{ row.cols }} 列（{{ row.rows * row.cols }} 座）</template>
      </el-table-column>
      <el-table-column label="操作" width="160" fixed="right">
        <template #default="{ row }">
          <el-button size="small" @click="openDialog(row)">编辑</el-button>
          <el-popconfirm title="确定删除该影厅？有有效排期的影厅无法删除" @confirm="remove(row)">
            <template #reference>
              <el-button size="small" type="danger" :loading="deletingIds.has(row.id)" :disabled="deletingIds.has(row.id)">删除</el-button>
            </template>
          </el-popconfirm>
        </template>
      </el-table-column>
    </el-table>

    <el-dialog v-model="dialog.visible" :title="dialog.form.id ? '编辑影厅' : '新增影厅'" width="420px">
      <el-form ref="formRef" :model="dialog.form" :rules="rules" label-width="90px">
        <el-form-item label="影厅名" prop="name">
          <el-input v-model="dialog.form.name" placeholder="如：3号厅" />
        </el-form-item>
        <el-form-item label="行数" prop="rows">
          <el-input-number v-model="dialog.form.rows" :min="1" :max="30" />
        </el-form-item>
        <el-form-item label="列数" prop="cols">
          <el-input-number v-model="dialog.form.cols" :min="1" :max="30" />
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
import { ElButton, ElDialog, ElForm, ElFormItem, ElInput, ElInputNumber, ElMessage, ElPopconfirm, ElTable, ElTableColumn } from 'element-plus'
import { adminGetHalls, adminCreateHall, adminUpdateHall, adminDeleteHall } from '../../api/admin'
import { createLatestRequest } from '../../utils/latestRequest'

const requests = createLatestRequest()
const loading = ref(false)
const rows = ref([])
const formRef = ref()
const deletingIds = ref(new Set())
const dialog = reactive({ visible: false, saving: false, form: {} })

const rules = {
  name: [{ required: true, message: '请输入影厅名', trigger: 'blur' }],
  rows: [{ required: true, message: '请输入行数', trigger: 'blur' }],
  cols: [{ required: true, message: '请输入列数', trigger: 'blur' }]
}

async function load() {
  const requestId = requests.next()
  loading.value = true
  try {
    const res = await adminGetHalls()
    if (requests.isLatest(requestId)) rows.value = res.data
  } finally {
    if (requests.isLatest(requestId)) loading.value = false
  }
}

function openDialog(row) {
  dialog.form = row ? { ...row } : { name: '', rows: 8, cols: 10 }
  dialog.visible = true
}

function setDeleting(id, value) {
  const next = new Set(deletingIds.value)
  if (value) next.add(id)
  else next.delete(id)
  deletingIds.value = next
}

async function save() {
  if (dialog.saving) return
  await formRef.value.validate()
  dialog.saving = true
  try {
    if (dialog.form.id) {
      await adminUpdateHall(dialog.form)
      ElMessage.success('更新成功')
    } else {
      await adminCreateHall(dialog.form)
      ElMessage.success('新增成功')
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
  if (deletingIds.value.has(row.id)) return
  setDeleting(row.id, true)
  try {
    await adminDeleteHall(row.id)
    ElMessage.success('删除成功')
  } catch {
    // 失败消息（如存在有效排期/订单）由 axios 拦截器统一提示
  } finally {
    setDeleting(row.id, false)
    await load()
  }
}

onMounted(load)
onBeforeUnmount(() => requests.invalidate())
</script>

<style scoped>
.query-bar {
  display: flex;
  gap: 12px;
  margin-bottom: 16px;
}
.page-back {
  padding: 12px 16px 0;
}
</style>
