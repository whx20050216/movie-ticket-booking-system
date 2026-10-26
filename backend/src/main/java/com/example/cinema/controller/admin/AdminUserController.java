package com.example.cinema.controller.admin;

import com.example.cinema.common.PageResult;
import com.example.cinema.common.R;
import com.example.cinema.common.UserContext;
import com.example.cinema.dto.AdminUserView;
import com.example.cinema.dto.UserStatusUpdateRequest;
import com.example.cinema.service.UserService;
import lombok.RequiredArgsConstructor;
import org.springframework.validation.annotation.Validated;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PutMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

/**
 * 用户管理（DOC-003 §3.6 A7，需 ADMIN）。
 * 封禁即时生效：JWT 拦截器每次请求实时查 user.status（§4.6），无需等待令牌过期。
 */
@RestController
@RequestMapping("/api/admin/users")
@RequiredArgsConstructor
public class AdminUserController {

    private final UserService userService;

    /** A7 用户列表（分页） */
    @GetMapping
    public R<PageResult<AdminUserView>> list(
            @RequestParam(defaultValue = "1") int page,
            @RequestParam(defaultValue = "10") int size) {
        size = Math.min(Math.max(size, 1), 100);
        return R.ok(userService.adminList(Math.max(page, 1), size));
    }

    /** A7 启用/封禁：status 1/0；封禁后该用户已签发 JWT 立即失效 */
    @PutMapping("/{id}/status")
    public R<Void> updateStatus(@PathVariable Long id,
                                @Validated @RequestBody UserStatusUpdateRequest request) {
        userService.adminUpdateStatus(id, request.getStatus(), UserContext.getUserId());
        return R.ok();
    }
}
