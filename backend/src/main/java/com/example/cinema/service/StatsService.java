package com.example.cinema.service;

import com.example.cinema.dto.SalesStatsView;

import java.time.LocalDate;

/**
 * 销售统计（DOC-003 §3.6 A6）
 */
public interface StatsService {

    /**
     * 销售统计：口径仅 status='PAID' 的订单，按放映日期（schedule.show_date）聚合；
     * 返回按影片与按日期两组数据（ticketCount=order_item 条数，amount=order.total_price 求和）。
     */
    SalesStatsView sales(LocalDate startDate, LocalDate endDate);
}
