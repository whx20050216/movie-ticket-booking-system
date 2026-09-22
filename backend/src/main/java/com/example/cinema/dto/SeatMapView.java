package com.example.cinema.dto;

import lombok.Data;

import java.util.List;

/**
 * 座位图（DOC-003 §3.3）：影厅行×列布局 + 每座位状态
 */
@Data
public class SeatMapView {

    private String hallName;

    /** 影厅行数 */
    private Integer rows;

    /** 影厅列数 */
    private Integer cols;

    private List<SeatView> seats;
}
