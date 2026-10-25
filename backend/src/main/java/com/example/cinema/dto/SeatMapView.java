package com.example.cinema.dto;

import lombok.Data;

import java.math.BigDecimal;
import java.util.List;

/**
 * 座位图（DOC-003 §3.3）：影厅行×列布局 + 每座位状态
 */
@Data
public class SeatMapView {

    /** 当前排期单价，前端展示不得使用 URL 金额 */
    private BigDecimal price;

    private String hallName;

    /** 影厅行数 */
    private Integer rows;

    /** 影厅列数 */
    private Integer cols;

    private List<SeatView> seats;
}
