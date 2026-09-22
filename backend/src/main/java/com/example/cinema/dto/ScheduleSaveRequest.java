package com.example.cinema.dto;

import jakarta.validation.constraints.DecimalMin;
import jakarta.validation.constraints.Digits;
import jakarta.validation.constraints.NotNull;
import lombok.Data;

import java.math.BigDecimal;
import java.time.LocalDate;
import java.time.LocalTime;

/**
 * 排期新增/更新请求（A4）
 */
@Data
public class ScheduleSaveRequest {

    /** 更新时必填 */
    private Long id;

    @NotNull(message = "电影不能为空")
    private Long movieId;

    @NotNull(message = "影厅不能为空")
    private Long hallId;

    @NotNull(message = "放映日期不能为空")
    private LocalDate showDate;

    @NotNull(message = "开场时间不能为空")
    private LocalTime startTime;

    @NotNull(message = "票价不能为空")
    @DecimalMin(value = "0.01", message = "票价必须大于 0")
    @Digits(integer = 6, fraction = 2, message = "票价格式不正确")
    private BigDecimal price;
}
