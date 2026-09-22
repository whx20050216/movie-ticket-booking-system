package com.example.cinema.service;

import com.example.cinema.common.PageResult;
import com.example.cinema.dto.MovieSaveRequest;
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

    /** A2 管理端分页：status 不传返回全部状态 */
    PageResult<Movie> adminList(int page, int size, String status, String keyword);

    /** A2 新增电影 */
    Movie adminCreate(MovieSaveRequest request);

    /** A2 更新电影 */
    Movie adminUpdate(MovieSaveRequest request);

    /**
     * A2 删除电影："有排期"（存在 show_date >= 今天且 status=1 的排期）禁止删除只能下架；
     * 仅历史场次不影响删除。
     */
    void adminDelete(Long id);

    /** A2 上/下架 */
    void updateStatus(Long id, String status);
}
