package com.example.cinema.dto;

import lombok.Data;

/**
 * 座位图单个座位（DOC-003 §3.3 返回：{ row, col, status }）
 */
@Data
public class SeatView {

    private Integer row;

    private Integer col;

    /** AVAILABLE / LOCKED / SOLD */
    private String status;
}
