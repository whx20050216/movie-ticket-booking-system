package com.example.cinema.controller;

import com.example.cinema.common.R;
import com.example.cinema.common.UserContext;
import com.example.cinema.dto.OrderCreateRequest;
import com.example.cinema.dto.OrderCreateResult;
import com.example.cinema.dto.OrderPayView;
import com.example.cinema.service.OrderService;
import lombok.RequiredArgsConstructor;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

/**
 * 订单模块（DOC-003 §3.4，需登录；/api/orders/** 在 JWT 拦截范围内）。
 * 本批实现 POST /orders、POST /orders/{id}/pay、POST /orders/{id}/cancel；
 * GET /orders（F10）与 /orders/{id}/refund（F11）属任务卡 5。
 */
@RestController
@RequestMapping("/api/orders")
@RequiredArgsConstructor
public class OrderController {

    private final OrderService orderService;

    /** F7 提交订单（前端不传金额，totalPrice 后端计算） */
    @PostMapping
    public R<OrderCreateResult> create(@RequestBody OrderCreateRequest request) {
        return R.ok(orderService.create(UserContext.getUserId(), request));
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
}
