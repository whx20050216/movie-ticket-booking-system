import request from '../utils/request'

/** 选座模块（DOC-003 §3.3，需登录） */
export function getSeatMap(scheduleId) {
  return request.get(`/seats/${scheduleId}`)
}

/** F13 智能推荐选座（1~6，越界 400；无连座 409；只读不写库） */
export function recommendSeats(data) {
  return request.post('/seats/recommend', data)
}

/** 订单模块（DOC-003 §3.4，需登录） */
export function createOrder(data) {
  return request.post('/orders', data)
}

/** F10 我的订单：分页 + status 筛选 */
export function getOrders(params) {
  return request.get('/orders', { params })
}

/** 订单详情（仅本人或 ADMIN） */
export function getOrder(id) {
  return request.get(`/orders/${id}`)
}

export function payOrder(orderId) {
  return request.post(`/orders/${orderId}/pay`)
}

export function cancelOrder(orderId) {
  return request.post(`/orders/${orderId}/cancel`)
}

/** F11 退票（开场前 2 小时以上且已出票） */
export function refundOrder(orderId) {
  return request.post(`/orders/${orderId}/refund`)
}
