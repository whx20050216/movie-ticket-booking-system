package com.example.cinema.dto;

import jakarta.validation.constraints.NotNull;
import lombok.Data;

/**
 * 启用/封禁请求（A7）：status 1 正常 0 封禁
 */
@Data
public class UserStatusUpdateRequest {

    @NotNull(message = "状态不能为空")
    private Integer status;
}
