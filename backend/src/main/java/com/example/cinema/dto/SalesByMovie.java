package com.example.cinema.dto;

import lombok.Data;

import java.math.BigDecimal;

/**
 * A6 按影片销售统计
 */
@Data
public class SalesByMovie {

    private String movieTitle;

    /** 出票数（order_item 条数） */
    private Integer ticketCount;

    /** 销售额（order.total_price 求和） */
    private BigDecimal amount;
}
