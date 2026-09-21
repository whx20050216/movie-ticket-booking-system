import request from '../utils/request'

/** 认证模块 API（DOC-003 §3.1） */
export function register(data) {
  return request.post('/auth/register', data)
}

export function login(data) {
  return request.post('/auth/login', data)
}

export function getProfile() {
  return request.get('/auth/profile')
}

export function updateProfile(data) {
  return request.put('/auth/profile', data)
}

export function updatePassword(data) {
  return request.put('/auth/password', data)
}
