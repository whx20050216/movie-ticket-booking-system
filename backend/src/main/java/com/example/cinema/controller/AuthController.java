package com.example.cinema.controller;

import com.example.cinema.common.R;
import com.example.cinema.common.UserContext;
import com.example.cinema.dto.LoginRequest;
import com.example.cinema.dto.LoginResponse;
import com.example.cinema.dto.RegisterRequest;
import com.example.cinema.dto.UpdatePasswordRequest;
import com.example.cinema.dto.UpdateProfileRequest;
import com.example.cinema.entity.User;
import com.example.cinema.service.UserService;
import jakarta.servlet.http.HttpServletRequest;
import jakarta.validation.Valid;
import lombok.RequiredArgsConstructor;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.PutMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

/**
 * 认证模块（DOC-003 §3.1）。除登录/注册外均需 JWT（拦截器控制）。
 */
@RestController
@RequestMapping("/api/auth")
@RequiredArgsConstructor
public class AuthController {

    private final UserService userService;

    /** F1 注册 */
    @PostMapping("/register")
    public R<Void> register(@Valid @RequestBody RegisterRequest request) {
        userService.register(request);
        return R.ok();
    }

    /** F2/A1 登录 */
    @PostMapping("/login")
    public R<LoginResponse> login(@Valid @RequestBody LoginRequest request,
                                  HttpServletRequest httpRequest) {
        return R.ok(userService.login(request.getUsername(), request.getPassword(),
                httpRequest.getRemoteAddr()));
    }

    /** F12 查看资料（需登录） */
    @GetMapping("/profile")
    public R<User> profile() {
        return R.ok(userService.profile(UserContext.getUserId()));
    }

    /** F12 修改资料（需登录） */
    @PutMapping("/profile")
    public R<User> updateProfile(@Valid @RequestBody UpdateProfileRequest request) {
        return R.ok(userService.updateProfile(UserContext.getUserId(), request));
    }

    /** 修改密码（需登录） */
    @PutMapping("/password")
    public R<Void> updatePassword(@Valid @RequestBody UpdatePasswordRequest request) {
        userService.updatePassword(UserContext.getUserId(), request);
        return R.ok();
    }
}
