package com.example.cinema.dto;

import lombok.Data;

import java.math.BigDecimal;
import java.time.LocalDateTime;

/**
 * 后台订单查询视图（DOC-003 §3.6 A5）
 */
@Data
public class AdminOrderView {

    private Long id;

    private String orderNo;

    private String username;

    private String movieTitle;

    private String hallName;

    private BigDecimal totalPrice;

    /** PENDING / PAID / REFUNDED / CANCELLED */
    private String status;

    /** 管理员强制退票时记录操作人（A5） */
    private String operator;

    private LocalDateTime createTime;
}
