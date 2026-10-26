package com.example.cinema.dto;

import lombok.Data;

import java.math.BigDecimal;
import java.time.LocalDateTime;

/**
 * 下单成功返回（DOC-003 §3.4 F7）：orderId, orderNo, totalPrice, expireTime（15 分钟倒计时）
 */
@Data
public class OrderCreateResult {

    private Long orderId;

    private String orderNo;

    private BigDecimal totalPrice;

    private LocalDateTime expireTime;

    private long payRemainingSeconds;
}
