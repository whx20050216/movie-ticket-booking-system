package com.example.cinema.entity;

import com.baomidou.mybatisplus.annotation.IdType;
import com.baomidou.mybatisplus.annotation.TableId;
import com.baomidou.mybatisplus.annotation.TableName;
import lombok.Data;

import java.time.LocalDateTime;

/**
 * 场次座位状态表（DOC-004 §3.5，并发控制核心表）
 */
@Data
@TableName("schedule_seat")
public class ScheduleSeat {

    @TableId(type = IdType.AUTO)
    private Long id;

    private Long scheduleId;

    private Integer rowNo;

    private Integer colNo;

    /** AVAILABLE / LOCKED / SOLD */
    private String status;

    private LocalDateTime lockExpireTime;
}
