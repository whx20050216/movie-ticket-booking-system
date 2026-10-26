package com.example.cinema.dto;

import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Positive;
import lombok.Data;

/**
 * 座位坐标（DOC-003 §3.4 下单入参 seats 元素）
 */
@Data
public class SeatCoord {

    @NotNull(message = "座位排号不能为空")
    @Positive(message = "座位排号不合法")
    private Integer row;

    @NotNull(message = "座位列号不能为空")
    @Positive(message = "座位列号不合法")
    private Integer col;
}
