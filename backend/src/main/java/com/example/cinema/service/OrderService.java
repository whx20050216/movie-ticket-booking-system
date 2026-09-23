package com.example.cinema.service;

import com.example.cinema.common.PageResult;
import com.example.cinema.dto.AdminOrderView;
import com.example.cinema.dto.OrderCreateRequest;
import com.example.cinema.dto.OrderCreateResult;
import com.example.cinema.dto.OrderPayView;
import com.example.cinema.dto.OrderView;
import com.example.cinema.entity.User;

/**
 * 订单模块（DOC-003 §3.4 / §4.1 / §4.2 / §4.3 / §4.4，需登录）。
 * 状态变更一律条件 UPDATE + 判断影响行数；订单与座位变更必须同一事务。
 */
public interface OrderService {

    /** F7 下单锁座（DOC-003 §4.1）：升序 FOR UPDATE 防死锁，订单 PENDING + 座位置 LOCKED 同事务 */
    OrderCreateResult create(Long userId, OrderCreateRequest request);

    /** F8 模拟支付（DOC-003 §4.2）：条件 UPDATE，订单 PAID + 座位 SOLD 同事务 */
    OrderPayView pay(Long userId, Long orderId);

    /** 主动取消（DOC-003 §4.4）：仅 PENDING 可取消，条件 UPDATE + 释放 LOCKED 座位 */
    void cancel(Long userId, Long orderId);

    /**
     * F9 超时关单（DOC-003 §4.3，两步法，每分钟由定时任务调用）：
     * 先 SELECT 候选订单，再逐单条件 UPDATE（影响行数=1 才释放座位，每单一个事务）。
     *
     * @return 本轮关单并释放座位的订单数
     */
    int expireOverdueOrders();

    /** F10 我的订单：分页 + status 筛选；联表 movie/hall/order_item，批量查询禁止 N+1 */
    PageResult<OrderView> list(Long userId, int page, int size, String status);

    /** 订单详情：仅本人或 ADMIN 可看（403/404 提示） */
    OrderView detail(User currentUser, Long orderId);

    /** F11 退票（DOC-003 §4.4）：归属校验 + PAID + 距开场 ≥ 2 小时；条件 UPDATE + 座位 SOLD→AVAILABLE（行数校验）同事务 */
    void refund(Long userId, Long orderId);

    /** A5 后台订单查询：orderNo 精确 / username 模糊 / status 组合筛选，分页 */
    PageResult<AdminOrderView> adminList(int page, int size, String orderNo, String username, String status);

    /** A5 管理员强制退票：跳过归属与时限校验（SQL 不带 user_id），operator 记录当前管理员用户名 */
    void adminRefund(Long orderId, String operator);
}
