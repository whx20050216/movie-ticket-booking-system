package com.example.cinema.dto;

import lombok.AllArgsConstructor;
import lombok.Data;

/**
 * 登录响应 data（DOC-003 §3.1）：token + user{ id, username, role, nickname }
 */
@Data
@AllArgsConstructor
public class LoginResponse {

    private String token;

    private UserInfo user;

    @Data
    @AllArgsConstructor
    public static class UserInfo {
        private Long id;
        private String username;
        private String role;
        private String nickname;
    }
}
