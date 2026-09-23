import request from '../utils/request'

/** 管理端 API（DOC-003 §3.6，需 ADMIN 角色） */

// A2 电影管理
export function adminGetMovies(params) {
  return request.get('/admin/movies', { params })
}

export function adminCreateMovie(data) {
  return request.post('/admin/movies', data)
}

export function adminUpdateMovie(data) {
  return request.put('/admin/movies', data)
}

export function adminDeleteMovie(id) {
  return request.delete(`/admin/movies/${id}`)
}

export function adminUpdateMovieStatus(id, status) {
  return request.put(`/admin/movies/${id}/status`, { status })
}

// A3 影厅管理
export function adminGetHalls() {
  return request.get('/admin/halls')
}

export function adminCreateHall(data) {
  return request.post('/admin/halls', data)
}

export function adminUpdateHall(data) {
  return request.put('/admin/halls', data)
}

export function adminDeleteHall(id) {
  return request.delete(`/admin/halls/${id}`)
}

// A4 排期管理
export function adminGetSchedules(params) {
  return request.get('/admin/schedules', { params })
}

export function adminCreateSchedule(data) {
  return request.post('/admin/schedules', data)
}

export function adminUpdateSchedule(data) {
  return request.put('/admin/schedules', data)
}

export function adminDeleteSchedule(id) {
  return request.delete(`/admin/schedules/${id}`)
}

// A5 订单管理
export function adminGetOrders(params) {
  return request.get('/admin/orders', { params })
}

export function adminRefundOrder(id) {
  return request.post(`/admin/orders/${id}/refund`)
}

// A6 销售统计
export function adminGetSalesStats(params) {
  return request.get('/admin/stats/sales', { params })
}

// A7 用户管理
export function adminGetUsers(params) {
  return request.get('/admin/users', { params })
}

export function adminUpdateUserStatus(id, status) {
  return request.put(`/admin/users/${id}/status`, { status })
}
