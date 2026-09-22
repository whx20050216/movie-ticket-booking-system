package com.example.cinema.controller;

import com.example.cinema.common.PageResult;
import com.example.cinema.common.R;
import com.example.cinema.dto.ScheduleView;
import com.example.cinema.entity.Movie;
import com.example.cinema.service.MovieService;
import lombok.RequiredArgsConstructor;
import org.springframework.format.annotation.DateTimeFormat;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

import java.time.LocalDate;
import java.util.List;

/**
 * 电影与场次模块（DOC-003 §3.2，公开接口，无需登录）
 */
@RestController
@RequestMapping("/api/movies")
@RequiredArgsConstructor
public class MovieController {

    private final MovieService movieService;

    /** F3 电影列表 */
    @GetMapping
    public R<PageResult<Movie>> list(
            @RequestParam(defaultValue = "1") int page,
            @RequestParam(defaultValue = "10") int size,
            @RequestParam(required = false) String keyword,
            @RequestParam(required = false) String status) {
        size = Math.min(Math.max(size, 1), 100);
        return R.ok(movieService.listMovies(Math.max(page, 1), size, keyword, status));
    }

    /** F4 电影详情（OFF 下架返回 404） */
    @GetMapping("/{id}")
    public R<Movie> detail(@PathVariable Long id) {
        return R.ok(movieService.getDetail(id));
    }

    /** F5 场次查询：date 必填（yyyy-MM-dd），hallId 可选 */
    @GetMapping("/{id}/schedules")
    public R<List<ScheduleView>> schedules(
            @PathVariable Long id,
            @RequestParam @DateTimeFormat(iso = DateTimeFormat.ISO.DATE) LocalDate date,
            @RequestParam(required = false) Long hallId) {
        return R.ok(movieService.listSchedules(id, date, hallId));
    }
}
