package com.example.cinema.dto;

import jakarta.validation.constraints.Email;
import jakarta.validation.constraints.Pattern;
import jakarta.validation.constraints.Size;
import lombok.Data;

/**
 * 修改资料请求（DOC-003 §3.1 PUT /auth/profile）
 */
@Data
public class UpdateProfileRequest {

    @Pattern(regexp = ".*\\S.*", message = "昵称不能只包含空白")
    @Size(max = 32, message = "昵称长度不能超过 32")
    private String nickname;

    @Pattern(regexp = "^$|\\+?[0-9][0-9 -]{0,18}", message = "手机号格式不正确")
    @Size(max = 20, message = "手机号长度不能超过 20")
    private String phone;

    @Email(message = "邮箱格式不正确")
    @Size(max = 64, message = "邮箱长度不能超过 64")
    private String email;
}
