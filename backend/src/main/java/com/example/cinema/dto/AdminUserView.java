package com.example.cinema.dto;

import lombok.Data;

import java.time.LocalDateTime;

/**
 * A7 用户列表视图
 */
@Data
public class AdminUserView {

    private Long id;

    private String username;

    private String nickname;

    private String phone;

    /** USER / ADMIN */
    private String role;

    /** 1 正常 0 封禁 */
    private Integer status;

    private LocalDateTime createTime;
}
