package com.example.cinema.dto;

import jakarta.validation.Valid;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Positive;
import jakarta.validation.constraints.Size;
import lombok.Data;

import java.util.List;

/**
 * 提交订单入参（DOC-003 §3.4 F7）。
 * 注意：前端不传任何金额，total_price 由后端按 schedule.price × 座位数计算。
 */
@Data
public class OrderCreateRequest {

    @NotNull(message = "场次不能为空")
    @Positive(message = "场次不合法")
    private Long scheduleId;

    /** 1~6 个座位坐标，不得重复 */
    @NotNull(message = "座位不能为空")
    @Size(min = 1, max = 6, message = "座位数必须为 1~6 个")
    private List<@Valid SeatCoord> seats;
}
