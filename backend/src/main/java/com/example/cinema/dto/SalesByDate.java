package com.example.cinema.dto;

import lombok.Data;

import java.math.BigDecimal;

/**
 * A6 按日期销售统计（口径：放映日期 schedule.show_date）
 */
@Data
public class SalesByDate {

    /** yyyy-MM-dd */
    private String date;

    /** 出票数（order_item 条数） */
    private Integer ticketCount;

    /** 销售额（order.total_price 求和） */
    private BigDecimal amount;
}
