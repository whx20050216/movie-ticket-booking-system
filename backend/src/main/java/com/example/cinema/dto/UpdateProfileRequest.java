package com.example.cinema.dto;

import jakarta.validation.constraints.Email;
import lombok.Data;

/**
 * 修改资料请求（DOC-003 §3.1 PUT /auth/profile）
 */
@Data
public class UpdateProfileRequest {

    private String nickname;

    private String phone;

    @Email(message = "邮箱格式不正确")
    private String email;
}
