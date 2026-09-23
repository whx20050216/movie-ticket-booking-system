package com.example.cinema.controller.admin;

import com.example.cinema.common.PageResult;
import com.example.cinema.common.R;
import com.example.cinema.common.UserContext;
import com.example.cinema.dto.AdminOrderView;
import com.example.cinema.service.OrderService;
import lombok.RequiredArgsConstructor;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

/**
 * 管理端订单模块（DOC-003 §3.6 A5，需 ADMIN）。
 */
@RestController
@RequestMapping("/api/admin/orders")
@RequiredArgsConstructor
public class AdminOrderController {

    private final OrderService orderService;

    /** A5 订单查询：orderNo 精确 / username 模糊 / status 组合筛选 */
    @GetMapping
    public R<PageResult<AdminOrderView>> list(
            @RequestParam(defaultValue = "1") int page,
            @RequestParam(defaultValue = "10") int size,
            @RequestParam(required = false) String orderNo,
            @RequestParam(required = false) String username,
            @RequestParam(required = false) String status) {
        size = Math.min(Math.max(size, 1), 100);
        return R.ok(orderService.adminList(Math.max(page, 1), size, orderNo, username, status));
    }

    /** A5 管理员强制退票：跳过归属与时限校验，operator 记录当前管理员用户名 */
    @PostMapping("/{id}/refund")
    public R<Void> refund(@PathVariable Long id) {
        orderService.adminRefund(id, UserContext.get().getUsername());
        return R.ok();
    }
}
