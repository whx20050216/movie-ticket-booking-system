package com.example.cinema.entity;

import com.baomidou.mybatisplus.annotation.IdType;
import com.baomidou.mybatisplus.annotation.TableField;
import com.baomidou.mybatisplus.annotation.TableId;
import com.baomidou.mybatisplus.annotation.TableName;
import lombok.Data;

/**
 * 影厅表（DOC-004 §3.3）。
 * 注意：rows 是 MySQL 8 保留字，必须反引号转义。
 */
@Data
@TableName("hall")
public class Hall {

    @TableId(type = IdType.AUTO)
    private Long id;

    private String name;

    @TableField("`rows`")
    private Integer rows;

    @TableField("`cols`")
    private Integer cols;
}
