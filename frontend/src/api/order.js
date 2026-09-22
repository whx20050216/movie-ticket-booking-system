import request from '../utils/request'

/** 选座模块（DOC-003 §3.3，需登录） */
export function getSeatMap(scheduleId) {
  return request.get(`/seats/${scheduleId}`)
}

/** 订单模块（DOC-003 §3.4，需登录） */
export function createOrder(data) {
  return request.post('/orders', data)
}

export function payOrder(orderId) {
  return request.post(`/orders/${orderId}/pay`)
}

export function cancelOrder(orderId) {
  return request.post(`/orders/${orderId}/cancel`)
}
