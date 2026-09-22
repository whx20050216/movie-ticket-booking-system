package com.example.cinema.dto;

import lombok.Data;

import java.math.BigDecimal;

/**
 * 场次列表视图（DOC-003 §3.2 F5）
 */
@Data
public class ScheduleView {

    private Long scheduleId;

    private String hallName;

    /** HH:mm */
    private String startTime;

    private BigDecimal price;

    /** 只统计 status='AVAILABLE' 的座位（不含 LOCKED），GROUP BY 一次查出 */
    private Long availableCount;
}
