import request from '../utils/request'

/** F14 电影推荐（DOC-003 §3.5，需登录；仅 PAID 订单共现，冷启动两条规则，Top-6） */
export function getRecommend() {
  return request.get('/extras/recommend')
}
