import request from '../utils/request'

/** 电影与场次模块 API（DOC-003 §3.2，公开接口） */
export function getMovies(params) {
  return request.get('/movies', { params })
}

export function getMovie(id) {
  return request.get(`/movies/${id}`)
}

export function getMovieSchedules(id, params) {
  return request.get(`/movies/${id}/schedules`, { params })
}
