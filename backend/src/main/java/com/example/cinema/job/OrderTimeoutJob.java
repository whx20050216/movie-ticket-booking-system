package com.example.cinema.job;

import com.example.cinema.service.OrderService;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.scheduling.annotation.Scheduled;
import org.springframework.stereotype.Component;

/**
 * F9 超时关单定时任务（DOC-003 §4.3）：每分钟触发，两步法在 OrderService 内实现。
 */
@Slf4j
@Component
@RequiredArgsConstructor
public class OrderTimeoutJob {

    private final OrderService orderService;

    /** 每分钟扫描一次超时 PENDING 订单（启动 30 秒后开始首轮） */
    @Scheduled(initialDelay = 30_000, fixedRate = 60_000)
    public void cancelOverdueOrders() {
        int cancelled = orderService.expireOverdueOrders();
        if (cancelled > 0) {
            log.info("[F9] 超时关单 {} 笔，座位已释放", cancelled);
        }
    }
}
