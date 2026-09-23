package com.example.cinema.dto;

import jakarta.validation.constraints.NotNull;
import lombok.Data;

/**
 * 智能推荐选座入参（DOC-003 §3.3 F13）
 */
@Data
public class SeatRecommendRequest {

    @NotNull(message = "场次不能为空")
    private Long scheduleId;

    /** 1~6，越界 400 */
    @NotNull(message = "人数不能为空")
    private Integer count;
}
