package com.example.cinema.service;

import com.example.cinema.common.PageResult;
import com.example.cinema.dto.ScheduleView;
import com.example.cinema.entity.Movie;

import java.time.LocalDate;
import java.util.List;

public interface MovieService {

    /** F3 电影列表：分页；keyword 模糊匹配 title/director/actors 三者 OR；不传 status 默认 SHOWING */
    PageResult<Movie> listMovies(int page, int size, String keyword, String status);

    /** F4 电影详情：OFF 下架电影返回 404 */
    Movie getDetail(Long id);

    /**
     * F5 场次查询：按日期（可选影厅筛选），只返回 status=1 且未开场的场次；
     * availableCount 只统计 AVAILABLE 座位，GROUP BY 一次查出（禁止 N+1）。
     */
    List<ScheduleView> listSchedules(Long movieId, LocalDate date, Long hallId);
}
