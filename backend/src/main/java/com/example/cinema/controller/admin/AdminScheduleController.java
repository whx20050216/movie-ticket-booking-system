package com.example.cinema.controller.admin;

import com.example.cinema.common.PageResult;
import com.example.cinema.common.R;
import com.example.cinema.dto.ScheduleAdminView;
import com.example.cinema.dto.ScheduleSaveRequest;
import com.example.cinema.service.ScheduleService;
import jakarta.validation.Valid;
import lombok.RequiredArgsConstructor;
import org.springframework.format.annotation.DateTimeFormat;
import org.springframework.web.bind.annotation.DeleteMapping;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.PutMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

import java.time.LocalDate;
import java.util.Map;

/**
 * A4 排期管理（/api/admin/schedules，需 ADMIN 角色）
 */
@RestController
@RequestMapping("/api/admin/schedules")
@RequiredArgsConstructor
public class AdminScheduleController {

    private final ScheduleService scheduleService;

    @GetMapping
    public R<PageResult<ScheduleAdminView>> list(
            @RequestParam(defaultValue = "1") int page,
            @RequestParam(defaultValue = "10") int size,
            @RequestParam(required = false) @DateTimeFormat(iso = DateTimeFormat.ISO.DATE) LocalDate date,
            @RequestParam(required = false) Long movieId,
            @RequestParam(required = false) Long hallId) {
        size = Math.min(Math.max(size, 1), 100);
        return R.ok(scheduleService.adminList(Math.max(page, 1), size, date, movieId, hallId));
    }

    /** 创建排期：data 含 seatCount（生成的座位数） */
    @PostMapping
    public R<Map<String, Object>> create(@Valid @RequestBody ScheduleSaveRequest request) {
        return R.ok(scheduleService.create(request));
    }

    /** 更新排期：换影厅成功时 data 含 seatChanged=true 与 seatCount */
    @PutMapping
    public R<Map<String, Object>> update(@Valid @RequestBody ScheduleSaveRequest request) {
        return R.ok(scheduleService.update(request));
    }

    @DeleteMapping("/{id}")
    public R<Void> delete(@PathVariable Long id) {
        scheduleService.delete(id);
        return R.ok();
    }
}
