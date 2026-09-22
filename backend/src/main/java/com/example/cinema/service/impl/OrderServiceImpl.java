package com.example.cinema.service.impl;

import com.baomidou.mybatisplus.core.conditions.query.LambdaQueryWrapper;
import com.baomidou.mybatisplus.core.conditions.query.QueryWrapper;
import com.baomidou.mybatisplus.core.conditions.update.UpdateWrapper;
import com.example.cinema.common.BizException;
import com.example.cinema.dto.OrderCreateRequest;
import com.example.cinema.dto.OrderCreateResult;
import com.example.cinema.dto.OrderPayView;
import com.example.cinema.dto.SeatCoord;
import com.example.cinema.entity.Order;
import com.example.cinema.entity.OrderItem;
import com.example.cinema.entity.Schedule;
import com.example.cinema.entity.ScheduleSeat;
import com.example.cinema.mapper.OrderItemMapper;
import com.example.cinema.mapper.OrderMapper;
import com.example.cinema.mapper.ScheduleMapper;
import com.example.cinema.mapper.ScheduleSeatMapper;
import com.example.cinema.service.OrderService;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.transaction.support.TransactionTemplate;

import java.math.BigDecimal;
import java.time.LocalDateTime;
import java.time.format.DateTimeFormatter;
import java.util.ArrayList;
import java.util.Comparator;
import java.util.HashSet;
import java.util.List;
import java.util.Set;
import java.util.concurrent.ThreadLocalRandom;
import java.util.stream.Collectors;

@Service
@RequiredArgsConstructor
public class OrderServiceImpl implements OrderService {

    /** 锁座/订单有效期：15 分钟（DOC-003 §4.1） */
    private static final long LOCK_MINUTES = 15;

    private final OrderMapper orderMapper;
    private final OrderItemMapper orderItemMapper;
    private final ScheduleMapper scheduleMapper;
    private final ScheduleSeatMapper scheduleSeatMapper;
    private final TransactionTemplate transactionTemplate;

    // ------------------------------------------------------------------
    // F7 下单锁座（DOC-003 §4.1 逐步照做）
    // ------------------------------------------------------------------

    @Override
    @Transactional(rollbackFor = Exception.class)
    public OrderCreateResult create(Long userId, OrderCreateRequest request) {
        // 第 2 步 前置校验：座位数 1~6、坐标去重，否则 400 且不加锁
        List<SeatCoord> coords = validateAndSort(request.getSeats());

        // 第 3 步 事务内按 row_no、col_no 升序固定顺序逐个 SELECT ... FOR UPDATE 加锁（防死锁）
        List<ScheduleSeat> lockedSeats = new ArrayList<>(coords.size());
        for (SeatCoord c : coords) {
            ScheduleSeat seat = scheduleSeatMapper.selectForUpdate(
                    request.getScheduleId(), c.getRow(), c.getCol());
            if (seat == null) {
                throw BizException.of(409, "手慢了，座位已被抢占"); // 座位不属于该场次
            }
            lockedSeats.add(seat);
        }

        // 加锁后校验：场次存在、status=1、未开场
        Schedule schedule = requireValidSchedule(request.getScheduleId());
        // 校验：座位状态必须为 AVAILABLE
        for (ScheduleSeat seat : lockedSeats) {
            if (!"AVAILABLE".equals(seat.getStatus())) {
                throw BizException.of(409, "手慢了，座位已被抢占");
            }
        }

        // 第 4 步 全部通过：座位置 LOCKED（lock_expire_time = now + 15min）
        LocalDateTime now = LocalDateTime.now();
        LocalDateTime expireTime = now.plusMinutes(LOCK_MINUTES);
        for (ScheduleSeat seat : lockedSeats) {
            seat.setStatus("LOCKED");
            seat.setLockExpireTime(expireTime);
            scheduleSeatMapper.updateById(seat);
        }

        // 创建订单 PENDING（expire_time 同刻；total_price 后端计算，前端不传金额）
        Order order = new Order();
        order.setOrderNo(generateOrderNo());
        order.setUserId(userId);
        order.setScheduleId(schedule.getId());
        order.setTotalPrice(schedule.getPrice().multiply(BigDecimal.valueOf(lockedSeats.size())));
        order.setStatus("PENDING");
        order.setExpireTime(expireTime);
        orderMapper.insert(order);

        // 插入 order_item（价格快照 schedule.price）
        for (ScheduleSeat seat : lockedSeats) {
            OrderItem item = new OrderItem();
            item.setOrderId(order.getId());
            item.setRowNo(seat.getRowNo());
            item.setColNo(seat.getColNo());
            item.setPrice(schedule.getPrice());
            orderItemMapper.insert(item);
        }

        // 第 5 步 同事务提交后返回订单与 expireTime
        OrderCreateResult result = new OrderCreateResult();
        result.setOrderId(order.getId());
        result.setOrderNo(order.getOrderNo());
        result.setTotalPrice(order.getTotalPrice());
        result.setExpireTime(expireTime);
        return result;
    }

    // ------------------------------------------------------------------
    // F8 模拟支付（DOC-003 §4.2：条件 UPDATE + 影响行数，订单与座位同一事务）
    // ------------------------------------------------------------------

    @Override
    @Transactional(rollbackFor = Exception.class)
    public OrderPayView pay(Long userId, Long orderId) {
        // 按 SELECT 结果区分提示（影响行数=0 时的具体原因）
        Order order = orderMapper.selectById(orderId);
        if (order == null) {
            throw BizException.of(409, "订单不存在");
        }
        if (!order.getUserId().equals(userId)) {
            throw BizException.of(409, "无权操作该订单");
        }
        if (!"PENDING".equals(order.getStatus())) {
            throw BizException.of(409, "订单已处理，请勿重复支付");
        }
        if (!order.getExpireTime().isAfter(LocalDateTime.now())) {
            throw BizException.of(409, "订单已超时，请重新下单");
        }

        // 条件 UPDATE：影响行数=1 才继续
        int rows = orderMapper.update(null, new UpdateWrapper<Order>()
                .eq("id", orderId)
                .eq("user_id", userId)
                .eq("status", "PENDING")
                .gt("expire_time", LocalDateTime.now())
                .set("status", "PAID"));
        if (rows != 1) {
            throw BizException.of(409, "订单状态已变化，请刷新后重试");
        }

        // 关联座位置 SOLD 且清空 lock_expire_time；影响行数必须等于座位数，否则回滚
        List<OrderItem> items = listItems(orderId);
        int seatRows = 0;
        for (OrderItem item : items) {
            seatRows += scheduleSeatMapper.update(null, new UpdateWrapper<ScheduleSeat>()
                    .eq("schedule_id", order.getScheduleId())
                    .eq("row_no", item.getRowNo())
                    .eq("col_no", item.getColNo())
                    .eq("status", "LOCKED")
                    .set("status", "SOLD")
                    .setSql("lock_expire_time = NULL"));
        }
        if (seatRows != items.size()) {
            throw BizException.of(409, "座位状态异常，支付失败"); // 抛异常回滚，杜绝订单 PAID 但座位未 SOLD 的脏数据
        }

        OrderPayView view = new OrderPayView();
        view.setOrderId(order.getId());
        view.setOrderNo(order.getOrderNo());
        view.setStatus("PAID");
        view.setTotalPrice(order.getTotalPrice());
        return view;
    }

    // ------------------------------------------------------------------
    // 主动取消（DOC-003 §4.4）
    // ------------------------------------------------------------------

    @Override
    @Transactional(rollbackFor = Exception.class)
    public void cancel(Long userId, Long orderId) {
        Order order = orderMapper.selectById(orderId);
        if (order == null) {
            throw BizException.of(409, "订单不存在");
        }
        if (!order.getUserId().equals(userId)) {
            throw BizException.of(409, "无权操作该订单");
        }
        if (!"PENDING".equals(order.getStatus())) {
            throw BizException.of(409, "仅待支付订单可取消，已支付订单请走退票"); // 非 PENDING 返回 409
        }

        // 条件 UPDATE（带 user_id 防越权）：影响行数=1 才释放座位
        int rows = orderMapper.update(null, new UpdateWrapper<Order>()
                .eq("id", orderId)
                .eq("user_id", userId)
                .eq("status", "PENDING")
                .set("status", "CANCELLED"));
        if (rows != 1) {
            throw BizException.of(409, "订单状态已变化，请刷新后重试");
        }
        releaseLockedSeats(order.getScheduleId(), orderId);
    }

    // ------------------------------------------------------------------
    // F9 超时关单（DOC-003 §4.3，每分钟，两步法，禁止盲 UPDATE）
    // ------------------------------------------------------------------

    @Override
    public int expireOverdueOrders() {
        // 第 1 步：先查出候选订单（MySQL UPDATE 不返回行 id，必须"先查后逐单改"）
        List<Order> candidates = orderMapper.selectList(new QueryWrapper<Order>()
                .select("id", "schedule_id")
                .eq("status", "PENDING")
                .apply("expire_time < NOW()"));

        int cancelled = 0;
        for (Order candidate : candidates) {
            // 第 2/3 步：逐单条件 UPDATE（影响行数=1 才释放座位），每单的事务内完成状态变更与座位释放
            if (expireOne(candidate.getId(), candidate.getScheduleId())) {
                cancelled++;
            }
        }
        return cancelled;
    }

    /** 单单关单：条件 UPDATE 订单 → 影响行数=1 → 查 order_item → 逐座位条件释放 LOCKED 座位 */
    private boolean expireOne(Long orderId, Long scheduleId) {
        return Boolean.TRUE.equals(transactionTemplate.execute(status -> {
            int rows = orderMapper.update(null, new UpdateWrapper<Order>()
                    .eq("id", orderId)
                    .eq("status", "PENDING")
                    .apply("expire_time < NOW()")
                    .set("status", "CANCELLED"));
            if (rows != 1) {
                return false; // 并发下已被支付/取消，跳过
            }
            releaseLockedSeats(scheduleId, orderId);
            return true;
        }));
    }

    // ------------------------------------------------------------------
    // 私有辅助
    // ------------------------------------------------------------------

    /**
     * 前置校验（DOC-003 §4.1 第 2 步，先于加锁）：
     * 座位数 1~6、坐标去重（重复坐标返回 400，不加锁），并按 row_no、col_no 升序排序固定加锁顺序。
     */
    private List<SeatCoord> validateAndSort(List<SeatCoord> seats) {
        if (seats == null || seats.isEmpty() || seats.size() > 6) {
            throw BizException.of(400, "座位数必须为 1~6 个");
        }
        Set<String> seen = new HashSet<>();
        for (SeatCoord c : seats) {
            if (c == null || c.getRow() == null || c.getCol() == null
                    || c.getRow() < 1 || c.getCol() < 1) {
                throw BizException.of(400, "座位坐标不合法");
            }
            if (!seen.add(c.getRow() + "-" + c.getCol())) {
                throw BizException.of(400, "存在重复座位坐标");
            }
        }
        return seats.stream()
                .sorted(Comparator.comparing(SeatCoord::getRow).thenComparing(SeatCoord::getCol))
                .collect(Collectors.toList());
    }

    /** 校验：场次存在、status=1、show_date + start_time 晚于当前时间（未开场） */
    private Schedule requireValidSchedule(Long scheduleId) {
        Schedule schedule = scheduleMapper.selectById(scheduleId);
        if (schedule == null) {
            throw BizException.of(404, "场次不存在");
        }
        if (schedule.getStatus() == null || schedule.getStatus() != 1) {
            throw BizException.of(409, "场次已取消");
        }
        LocalDateTime showTime = schedule.getShowDate().atTime(schedule.getStartTime());
        if (!showTime.isAfter(LocalDateTime.now())) {
            throw BizException.of(409, "场次已开场");
        }
        return schedule;
    }

    /** 按 §4.3/§4.4 的条件 UPDATE 方式释放 LOCKED 座位（status='LOCKED' → 'AVAILABLE'，清空 lock_expire_time） */
    private void releaseLockedSeats(Long scheduleId, Long orderId) {
        for (OrderItem item : listItems(orderId)) {
            scheduleSeatMapper.update(null, new UpdateWrapper<ScheduleSeat>()
                    .eq("schedule_id", scheduleId)
                    .eq("row_no", item.getRowNo())
                    .eq("col_no", item.getColNo())
                    .eq("status", "LOCKED")
                    .set("status", "AVAILABLE")
                    .setSql("lock_expire_time = NULL"));
        }
    }

    private List<OrderItem> listItems(Long orderId) {
        return orderItemMapper.selectList(
                new LambdaQueryWrapper<OrderItem>().eq(OrderItem::getOrderId, orderId));
    }

    /** 订单号：时间戳（毫秒）+ 4 位随机数，VARCHAR(32) 内 */
    private String generateOrderNo() {
        String timestamp = LocalDateTime.now().format(DateTimeFormatter.ofPattern("yyyyMMddHHmmssSSS"));
        int random = ThreadLocalRandom.current().nextInt(1000, 10000);
        return "CB" + timestamp + random;
    }
}
