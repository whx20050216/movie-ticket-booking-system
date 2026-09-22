package com.example.cinema.entity;

import com.baomidou.mybatisplus.annotation.IdType;
import com.baomidou.mybatisplus.annotation.TableId;
import com.baomidou.mybatisplus.annotation.TableName;
import lombok.Data;

import java.math.BigDecimal;
import java.time.LocalDate;
import java.time.LocalDateTime;
import java.time.LocalTime;

/**
 * 排期表（DOC-004 §3.4）
 */
@Data
@TableName("schedule")
public class Schedule {

    @TableId(type = IdType.AUTO)
    private Long id;

    private Long movieId;

    private Long hallId;

    private LocalDate showDate;

    private LocalTime startTime;

    private BigDecimal price;

    /** 1 有效 0 取消 */
    private Integer status;

    private LocalDateTime createTime;
}
