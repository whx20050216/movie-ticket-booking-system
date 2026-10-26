package com.example.cinema.dto;

import jakarta.validation.constraints.DecimalMax;
import jakarta.validation.constraints.DecimalMin;
import jakarta.validation.constraints.Max;
import jakarta.validation.constraints.Min;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Pattern;
import jakarta.validation.constraints.Size;
import lombok.Data;

import java.math.BigDecimal;
import java.time.LocalDate;

/**
 * 电影新增/更新请求（A2，DOC-003 §3.6；海报为 URL 字符串，不做文件上传）
 */
@Data
public class MovieSaveRequest {

    /** 更新时必填 */
    private Long id;

    @NotBlank(message = "片名不能为空")
    @Size(max = 64, message = "片名长度不能超过 64")
    private String title;

    @Size(max = 255, message = "海报 URL 长度不能超过 255")
    private String poster;

    private String synopsis;

    @Size(max = 64, message = "导演长度不能超过 64")
    private String director;

    @Size(max = 255, message = "主演长度不能超过 255")
    private String actors;

    @NotNull(message = "时长不能为空")
    @Min(value = 1, message = "时长须为正整数（分钟）")
    @Max(value = 600, message = "时长不能超过 600 分钟")
    private Integer duration;

    @Size(max = 32, message = "类型长度不能超过 32")
    private String genre;

    private LocalDate releaseDate;

    @DecimalMin(value = "0.0", message = "评分须在 0~10 之间")
    @DecimalMax(value = "10.0", message = "评分须在 0~10 之间")
    private BigDecimal rating;

    /** UPCOMING / SHOWING / OFF */
    @NotBlank(message = "状态不能为空")
    @Pattern(regexp = "UPCOMING|SHOWING|OFF", message = "状态值不合法")
    private String status;
}
