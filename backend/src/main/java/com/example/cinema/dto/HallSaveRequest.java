package com.example.cinema.dto;

import jakarta.validation.constraints.Max;
import jakarta.validation.constraints.Min;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Size;
import lombok.Data;

/**
 * 影厅新增/更新请求（A3）
 */
@Data
public class HallSaveRequest {

    /** 更新时必填 */
    private Long id;

    @NotBlank(message = "影厅名不能为空")
    @Size(max = 32, message = "影厅名长度不能超过 32")
    private String name;

    @NotNull(message = "行数不能为空")
    @Min(value = 1, message = "行数须为 1~30")
    @Max(value = 30, message = "行数须为 1~30")
    private Integer rows;

    @NotNull(message = "列数不能为空")
    @Min(value = 1, message = "列数须为 1~30")
    @Max(value = 30, message = "列数须为 1~30")
    private Integer cols;
}
