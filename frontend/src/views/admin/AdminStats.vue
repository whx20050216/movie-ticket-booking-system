<template>
  <div class="page">
    <!-- 返回导航（DOC-003 v1.3.6 §5：后台各页 → 后台布局） -->
    <div class="page-back">
      <el-button size="small" @click="$router.push('/admin')">← 返回后台</el-button>
    </div>
    <!-- 查询栏：日期范围，默认近 30 天 -->
    <div class="query-bar">
      <el-date-picker
        v-model="dateRange"
        type="daterange"
        range-separator="至"
        start-placeholder="开始日期"
        end-placeholder="结束日期"
        value-format="YYYY-MM-DD"
        :clearable="false"
        :disabled-date="disabledDate"
        @change="loadStats"
      />
      <span class="hint">仅已出票（PAID）订单，按放映日期聚合；单次最多 90 天</span>
    </div>

    <div v-loading="loading">
      <!-- 按影片排行 -->
      <h3 class="section-title">按影片排行</h3>
      <div ref="movieChartRef" class="chart" />
      <el-table :data="byMovie" border stripe size="small" class="data-table">
        <el-table-column type="index" label="#" width="60" />
        <el-table-column prop="movieTitle" label="影片" min-width="180" />
        <el-table-column prop="ticketCount" label="出票数" width="120" />
        <el-table-column label="销售额" width="140">
          <template #default="{ row }">¥{{ Number(row.amount).toFixed(2) }}</template>
        </el-table-column>
        <template #empty>该范围内暂无已出票订单</template>
      </el-table>

      <!-- 按日期趋势 -->
      <h3 class="section-title">按日期趋势</h3>
      <div ref="dateChartRef" class="chart" />
      <el-table :data="byDate" border stripe size="small" class="data-table">
        <el-table-column prop="date" label="放映日期" width="140" />
        <el-table-column prop="ticketCount" label="出票数" width="120" />
        <el-table-column label="销售额" width="140">
          <template #default="{ row }">¥{{ Number(row.amount).toFixed(2) }}</template>
        </el-table-column>
        <template #empty>该范围内暂无已出票订单</template>
      </el-table>
    </div>
  </div>
</template>

<script setup>
import { onBeforeUnmount, onMounted, ref } from 'vue'
import { ElButton, ElDatePicker, ElTable, ElTableColumn } from 'element-plus'
import * as echarts from 'echarts/core'
import { BarChart, LineChart } from 'echarts/charts'
import { GridComponent, LegendComponent, TooltipComponent } from 'echarts/components'
import { CanvasRenderer } from 'echarts/renderers'
import { adminGetSalesStats } from '../../api/admin'
import { createLatestRequest } from '../../utils/latestRequest'

echarts.use([BarChart, LineChart, GridComponent, LegendComponent, TooltipComponent, CanvasRenderer])
const requests = createLatestRequest()
function formatDate(d) {
  const y = d.getFullYear()
  const m = String(d.getMonth() + 1).padStart(2, '0')
  const day = String(d.getDate()).padStart(2, '0')
  return `${y}-${m}-${day}`
}
const today = new Date()
const start = new Date(today)
start.setDate(start.getDate() - 29)
const dateRange = ref([formatDate(start), formatDate(today)])
const loading = ref(false)
const byMovie = ref([])
const byDate = ref([])
const movieChartRef = ref(null)
const dateChartRef = ref(null)
let movieChart = null
let dateChart = null

function disabledDate(date) {
  if (!dateRange.value?.length) return false
  return dateRange.value.some((value) => Math.abs(date - new Date(`${value}T00:00:00`)) >= 90 * 86400000)
}
async function loadStats() {
  const requestId = requests.next()
  loading.value = true
  try {
    const res = await adminGetSalesStats({ startDate: dateRange.value[0], endDate: dateRange.value[1] })
    if (!requests.isLatest(requestId)) return
    byMovie.value = res.data.byMovie
    byDate.value = res.data.byDate
    renderCharts()
  } finally {
    if (requests.isLatest(requestId)) loading.value = false
  }
}
function renderCharts() {
  movieChart = movieChart || echarts.init(movieChartRef.value)
  movieChart.setOption({
    tooltip: { trigger: 'axis' },
    grid: { left: 60, right: 30, top: 30, bottom: 60 },
    xAxis: { type: 'category', data: byMovie.value.map((x) => x.movieTitle), axisLabel: { rotate: 30 } },
    yAxis: { type: 'value', name: '销售额（元）' },
    series: [{ name: '销售额', type: 'bar', data: byMovie.value.map((x) => Number(x.amount)), itemStyle: { color: '#E63946' } }]
  }, true)
  dateChart = dateChart || echarts.init(dateChartRef.value)
  dateChart.setOption({
    tooltip: { trigger: 'axis' },
    legend: { data: ['销售额', '出票数'], top: 0 },
    grid: { left: 60, right: 60, top: 40, bottom: 40 },
    xAxis: { type: 'category', data: byDate.value.map((x) => x.date) },
    yAxis: [{ type: 'value', name: '销售额（元）' }, { type: 'value', name: '出票数' }],
    series: [
      { name: '销售额', type: 'line', smooth: true, data: byDate.value.map((x) => Number(x.amount)), itemStyle: { color: '#E63946' } },
      { name: '出票数', type: 'line', smooth: true, yAxisIndex: 1, data: byDate.value.map((x) => x.ticketCount), itemStyle: { color: '#FFB703' } }
    ]
  }, true)
}
function handleResize() {
  movieChart?.resize()
  dateChart?.resize()
}
onMounted(() => {
  loadStats()
  window.addEventListener('resize', handleResize)
})
onBeforeUnmount(() => {
  requests.invalidate()
  window.removeEventListener('resize', handleResize)
  movieChart?.dispose()
  dateChart?.dispose()
})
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
  align-items: center;
  gap: 16px;
  margin-bottom: 8px;
}
.hint {
  color: #909399;
  font-size: 12px;
}
.section-title {
  margin: 20px 0 8px;
}
.chart {
  width: 100%;
  height: 320px;
}
.data-table {
  margin-top: 8px;
  max-width: 640px;
}
</style>
