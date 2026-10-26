package com.example.cinema.controller.admin;

import com.example.cinema.common.BizException;
import com.example.cinema.common.R;
import com.example.cinema.dto.SalesStatsView;
import com.example.cinema.service.StatsService;
import lombok.RequiredArgsConstructor;
import org.springframework.format.annotation.DateTimeFormat;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

import java.time.LocalDate;

/**
 * 销售统计（DOC-003 §3.6 A6，需 ADMIN）。
 */
@RestController
@RequestMapping("/api/admin/stats")
@RequiredArgsConstructor
public class AdminStatsController {

    private final StatsService statsService;

    /** A6 销售统计：默认最近 30 天；口径仅 PAID、按放映日期聚合 */
    @GetMapping("/sales")
    public R<SalesStatsView> sales(
            @RequestParam(required = false) @DateTimeFormat(iso = DateTimeFormat.ISO.DATE) LocalDate startDate,
            @RequestParam(required = false) @DateTimeFormat(iso = DateTimeFormat.ISO.DATE) LocalDate endDate) {
        LocalDate end = endDate != null ? endDate : LocalDate.now();
        LocalDate start = startDate != null ? startDate : end.minusDays(29);
        if (start.isAfter(end)) {
            throw BizException.of(400, "开始日期不能晚于结束日期");
        }
        if (java.time.temporal.ChronoUnit.DAYS.between(start, end) >= 90) {
            throw BizException.of(400, "统计日期跨度不能超过 90 天");
        }
        return R.ok(statsService.sales(start, end));
    }
}
