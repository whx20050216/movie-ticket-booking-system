package com.example.cinema.dto;

import lombok.Data;

/**
 * 座位坐标（DOC-003 §3.4 下单入参 seats 元素）
 */
@Data
public class SeatCoord {

    private Integer row;

    private Integer col;
}
