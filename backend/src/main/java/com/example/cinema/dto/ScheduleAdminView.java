package com.example.cinema.dto;

import lombok.Data;

import java.math.BigDecimal;
import java.time.LocalDate;

/**
 * 排期管理列表视图（A4）
 */
@Data
public class ScheduleAdminView {

    private Long id;

    private Long movieId;

    private String movieTitle;

    private Long hallId;

    private String hallName;

    private LocalDate showDate;

    /** HH:mm */
    private String startTime;

    private BigDecimal price;

    /** 1 有效 0 取消 */
    private Integer status;
}
