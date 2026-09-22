package com.example.cinema.entity;

import com.baomidou.mybatisplus.annotation.IdType;
import com.baomidou.mybatisplus.annotation.TableId;
import com.baomidou.mybatisplus.annotation.TableName;
import lombok.Data;

import java.math.BigDecimal;
import java.time.LocalDate;
import java.time.LocalDateTime;

/**
 * 电影表（DOC-004 §3.2）
 */
@Data
@TableName("movie")
public class Movie {

    @TableId(type = IdType.AUTO)
    private Long id;

    private String title;

    private String poster;

    private String synopsis;

    private String director;

    private String actors;

    /** 时长（分钟） */
    private Integer duration;

    private String genre;

    private LocalDate releaseDate;

    private BigDecimal rating;

    /** UPCOMING / SHOWING / OFF */
    private String status;

    private LocalDateTime createTime;
}
