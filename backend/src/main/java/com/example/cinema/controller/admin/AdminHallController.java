package com.example.cinema.controller.admin;

import com.example.cinema.common.R;
import com.example.cinema.dto.HallSaveRequest;
import com.example.cinema.entity.Hall;
import com.example.cinema.service.HallService;
import jakarta.validation.Valid;
import lombok.RequiredArgsConstructor;
import org.springframework.web.bind.annotation.DeleteMapping;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.PutMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

import java.util.List;

/**
 * A3 影厅管理（/api/admin/halls，需 ADMIN 角色）
 */
@RestController
@RequestMapping("/api/admin/halls")
@RequiredArgsConstructor
public class AdminHallController {

    private final HallService hallService;

    @GetMapping
    public R<List<Hall>> list() {
        return R.ok(hallService.list());
    }

    @PostMapping
    public R<Hall> create(@Valid @RequestBody HallSaveRequest request) {
        return R.ok(hallService.create(request));
    }

    @PutMapping
    public R<Hall> update(@Valid @RequestBody HallSaveRequest request) {
        return R.ok(hallService.update(request));
    }

    /** 有任意排期的影厅禁止删除 */
    @DeleteMapping("/{id}")
    public R<Void> delete(@PathVariable Long id) {
        hallService.delete(id);
        return R.ok();
    }
}
