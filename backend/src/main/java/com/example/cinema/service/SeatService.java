package com.example.cinema.service;

import com.example.cinema.dto.SeatMapView;

/**
 * 选座模块（DOC-003 §3.3，需登录）
 */
public interface SeatService {

    /**
     * 座位图 F6：影厅行×列布局 + 每座位状态。
     * 已开场场次返回 409"场次已开场"（DOC-003 §3.3）。
     */
    SeatMapView getSeatMap(Long scheduleId);
}
