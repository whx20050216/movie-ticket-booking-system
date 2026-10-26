package com.example.cinema.controller;

import com.example.cinema.common.PageResult;
import com.example.cinema.common.R;
import com.example.cinema.common.UserContext;
import com.example.cinema.dto.OrderCreateRequest;
import com.example.cinema.dto.OrderCreateResult;
import com.example.cinema.dto.OrderPayView;
import com.example.cinema.dto.OrderView;
import com.example.cinema.service.OrderService;
import jakarta.validation.Valid;
import lombok.RequiredArgsConstructor;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

/**
 * 订单模块（DOC-003 §3.4，需登录；/api/orders/** 在 JWT 拦截范围内）。
 * GET /orders（F10）、GET /orders/{id}、POST /orders/{id}/refund（F11）为本批实现。
 */
@RestController
@RequestMapping("/api/orders")
@RequiredArgsConstructor
public class OrderController {

    private final OrderService orderService;

    /** F7 提交订单（前端不传金额，totalPrice 后端计算） */
    @PostMapping
    public R<OrderCreateResult> create(@Valid @RequestBody OrderCreateRequest request) {
        return R.ok(orderService.create(UserContext.getUserId(), request));
    }

    /** F10 我的订单：分页 + status 筛选 */
    @GetMapping
    public R<PageResult<OrderView>> list(
            @RequestParam(defaultValue = "1") int page,
            @RequestParam(defaultValue = "10") int size,
            @RequestParam(required = false) String status) {
        size = Math.min(Math.max(size, 1), 100);
        return R.ok(orderService.list(UserContext.getUserId(), Math.max(page, 1), size, status));
    }

    /** 订单详情：仅本人或 ADMIN 可看（支付页展示数据用） */
    @GetMapping("/{id}")
    public R<OrderView> detail(@PathVariable Long id) {
        return R.ok(orderService.detail(UserContext.get(), id));
    }

    /** F8 模拟支付 */
    @PostMapping("/{id}/pay")
    public R<OrderPayView> pay(@PathVariable Long id) {
        return R.ok(orderService.pay(UserContext.getUserId(), id));
    }

    /** 主动取消（仅 PENDING 可取消） */
    @PostMapping("/{id}/cancel")
    public R<Void> cancel(@PathVariable Long id) {
        orderService.cancel(UserContext.getUserId(), id);
        return R.ok();
    }

    /** F11 退票（开场前 2 小时以上且 PAID 方可退，座位释放） */
    @PostMapping("/{id}/refund")
    public R<Void> refund(@PathVariable Long id) {
        orderService.refund(UserContext.getUserId(), id);
        return R.ok();
    }
}
