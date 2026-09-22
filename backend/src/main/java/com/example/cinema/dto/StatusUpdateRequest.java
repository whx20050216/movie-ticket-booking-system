package com.example.cinema.dto;

import jakarta.validation.constraints.NotBlank;
import lombok.Data;

/**
 * 上/下架请求（A2）
 */
@Data
public class StatusUpdateRequest {

    @NotBlank(message = "状态不能为空")
    private String status;
}
