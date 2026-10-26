package com.example.cinema.controller.admin;

import com.example.cinema.common.PageResult;
import com.example.cinema.common.R;
import com.example.cinema.dto.MovieSaveRequest;
import com.example.cinema.dto.StatusUpdateRequest;
import com.example.cinema.entity.Movie;
import com.example.cinema.service.MovieService;
import jakarta.validation.Valid;
import lombok.RequiredArgsConstructor;
import org.springframework.web.bind.annotation.DeleteMapping;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.PutMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

/**
 * A2 电影管理（/api/admin/movies，需 ADMIN 角色，JWT 拦截器控制）
 */
@RestController
@RequestMapping("/api/admin/movies")
@RequiredArgsConstructor
public class AdminMovieController {

    private final MovieService movieService;

    /** 分页查询：status 不传返回全部状态 */
    @GetMapping
    public R<PageResult<Movie>> list(
            @RequestParam(defaultValue = "1") int page,
            @RequestParam(defaultValue = "10") int size,
            @RequestParam(required = false) String status,
            @RequestParam(required = false) String keyword) {
        size = Math.min(Math.max(size, 1), 100);
        return R.ok(movieService.adminList(Math.max(page, 1), size, status, keyword));
    }

    @PostMapping
    public R<Movie> create(@Valid @RequestBody MovieSaveRequest request) {
        return R.ok(movieService.adminCreate(request));
    }

    @PutMapping
    public R<Movie> update(@Valid @RequestBody MovieSaveRequest request) {
        return R.ok(movieService.adminUpdate(request));
    }

    /** 有任意排期的电影禁止删除（只能下架） */
    @DeleteMapping("/{id}")
    public R<Void> delete(@PathVariable Long id) {
        movieService.adminDelete(id);
        return R.ok();
    }

    /** 上/下架 */
    @PutMapping("/{id}/status")
    public R<Void> updateStatus(@PathVariable Long id, @Valid @RequestBody StatusUpdateRequest request) {
        movieService.updateStatus(id, request.getStatus());
        return R.ok();
    }
}
