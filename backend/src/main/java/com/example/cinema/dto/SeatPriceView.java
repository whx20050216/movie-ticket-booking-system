package com.example.cinema.dto;

import lombok.Data;

import java.math.BigDecimal;

/**
 * 订单座位（含成交单价快照，DOC-003 §3.4 GET /orders 返回 seats 结构 [{row,col,price}]）
 */
@Data
public class SeatPriceView {

    private Integer row;

    private Integer col;

    private BigDecimal price;
}
