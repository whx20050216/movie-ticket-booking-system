package com.example.cinema.dto;

import lombok.Data;

import java.math.BigDecimal;

/**
 * 支付结果视图（DOC-003 §3.4 F8）
 */
@Data
public class OrderPayView {

    private Long orderId;

    private String orderNo;

    /** 支付后固定为 PAID */
    private String status;

    private BigDecimal totalPrice;
}
