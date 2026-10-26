package com.example.cinema.dto;

import lombok.Data;

import java.math.BigDecimal;
import java.time.LocalDateTime;
import java.util.List;

/**
 * 订单视图（DOC-003 §3.4 GET /orders 列表与 GET /orders/{id} 详情共用）：
 * orderNo, movieTitle, hallName, seats[{row,col,price}], totalPrice, status, createTime；
 * 另带 id/场次时间/expireTime 供"去支付/退票时限/倒计时"使用。
 */
@Data
public class OrderView {

    private Long id;

    private String orderNo;

    private String movieTitle;

    private String hallName;

    /** yyyy-MM-dd */
    private String showDate;

    /** HH:mm */
    private String startTime;

    private List<SeatPriceView> seats;

    private BigDecimal totalPrice;

    /** PENDING / PAID / REFUNDED / CANCELLED */
    private String status;

    private LocalDateTime expireTime;

    private LocalDateTime createTime;

    private long payRemainingSeconds;

    private long refundRemainingSeconds;
}
