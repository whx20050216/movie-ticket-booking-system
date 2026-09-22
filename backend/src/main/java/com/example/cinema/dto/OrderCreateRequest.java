package com.example.cinema.dto;

import lombok.Data;

import java.util.List;

/**
 * 提交订单入参（DOC-003 §3.4 F7）。
 * 注意：前端不传任何金额，total_price 由后端按 schedule.price × 座位数计算。
 */
@Data
public class OrderCreateRequest {

    private Long scheduleId;

    /** 1~6 个座位坐标，不得重复 */
    private List<SeatCoord> seats;
}
