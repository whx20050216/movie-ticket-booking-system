package com.example.cinema.controller;

import com.example.cinema.common.R;
import com.example.cinema.dto.SeatMapView;
import com.example.cinema.service.SeatService;
import lombok.RequiredArgsConstructor;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

/**
 * 选座模块（DOC-003 §3.3，需登录；/api/seats/** 在 JWT 拦截范围内）
 */
@RestController
@RequestMapping("/api/seats")
@RequiredArgsConstructor
public class SeatController {

    private final SeatService seatService;

    /** F6 座位图：已开场场次返回 409"场次已开场" */
    @GetMapping("/{scheduleId}")
    public R<SeatMapView> seatMap(@PathVariable Long scheduleId) {
        return R.ok(seatService.getSeatMap(scheduleId));
    }
}
