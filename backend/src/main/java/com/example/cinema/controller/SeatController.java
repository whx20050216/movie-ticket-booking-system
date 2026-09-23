package com.example.cinema.controller;

import com.example.cinema.common.R;
import com.example.cinema.dto.SeatCoord;
import com.example.cinema.dto.SeatMapView;
import com.example.cinema.dto.SeatRecommendRequest;
import com.example.cinema.service.SeatService;
import lombok.RequiredArgsConstructor;
import org.springframework.validation.annotation.Validated;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

import java.util.List;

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

    /** F13 智能推荐选座（1~6，越界 400；无连座 409；只读不写库） */
    @PostMapping("/recommend")
    public R<List<SeatCoord>> recommend(@Validated @RequestBody SeatRecommendRequest request) {
        return R.ok(seatService.recommend(request.getScheduleId(), request.getCount()));
    }
}
