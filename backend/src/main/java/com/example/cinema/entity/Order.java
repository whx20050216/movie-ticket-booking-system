package com.example.cinema.entity;

import com.baomidou.mybatisplus.annotation.IdType;
import com.baomidou.mybatisplus.annotation.TableId;
import com.baomidou.mybatisplus.annotation.TableName;
import lombok.Data;

import java.math.BigDecimal;
import java.time.LocalDateTime;

/**
 * 订单实体（DOC-004 §3.6）。
 * 注意：order 是 SQL 关键字，表名必须反引号转义（DOC-003 v1.3.3）。
 * 本批（任务卡01）仅做实体预留，订单功能后续批次实现。
 */
@Data
@TableName("`order`")
public class Order {

    @TableId(type = IdType.AUTO)
    private Long id;

    private String orderNo;

    private Long userId;

    private Long scheduleId;

    private BigDecimal totalPrice;

    /** PENDING / PAID / REFUNDED / CANCELLED */
    private String status;

    private LocalDateTime expireTime;

    private String operator;

    private LocalDateTime createTime;

    private LocalDateTime updateTime;
}
