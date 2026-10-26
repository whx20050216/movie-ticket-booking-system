package com.example.cinema.service.impl;

import com.baomidou.mybatisplus.core.conditions.query.LambdaQueryWrapper;
import com.baomidou.mybatisplus.core.conditions.update.UpdateWrapper;
import com.baomidou.mybatisplus.extension.plugins.pagination.Page;
import com.example.cinema.common.BizException;
import com.example.cinema.common.MovieSaleStatus;
import com.example.cinema.common.PageResult;
import com.example.cinema.config.OrderProperties;
import com.example.cinema.dto.AdminOrderView;
import com.example.cinema.dto.OrderCreateRequest;
import com.example.cinema.dto.OrderCreateResult;
import com.example.cinema.dto.OrderPayView;
import com.example.cinema.dto.OrderView;
import com.example.cinema.dto.SeatCoord;
import com.example.cinema.dto.SeatPriceView;
import com.example.cinema.entity.Hall;
import com.example.cinema.entity.Movie;
import com.example.cinema.entity.Order;
import com.example.cinema.entity.OrderItem;
import com.example.cinema.entity.Schedule;
import com.example.cinema.entity.ScheduleSeat;
import com.example.cinema.entity.User;
import com.example.cinema.mapper.HallMapper;
import com.example.cinema.mapper.MovieMapper;
import com.example.cinema.mapper.OrderItemMapper;
import com.example.cinema.mapper.OrderMapper;
import com.example.cinema.mapper.ScheduleMapper;
import com.example.cinema.mapper.ScheduleSeatMapper;
import com.example.cinema.mapper.UserMapper;
import com.example.cinema.service.OrderService;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.transaction.support.TransactionTemplate;

import java.math.BigDecimal;
import java.time.Duration;
import java.time.LocalDateTime;
import java.util.ArrayList;
import java.util.Comparator;
import java.util.HashSet;
import java.util.List;
import java.util.Map;
import java.util.Set;
import java.util.UUID;
import java.util.function.Function;
import java.util.stream.Collectors;

@Slf4j
@Service
@RequiredArgsConstructor
public class OrderServiceImpl implements OrderService {

    /** 锁座/订单有效期：15 分钟（DOC-003 §4.1） */
    private static final long LOCK_MINUTES = 15;

    private final OrderMapper orderMapper;
    private final OrderItemMapper orderItemMapper;
    private final ScheduleMapper scheduleMapper;
    private final ScheduleSeatMapper scheduleSeatMapper;
    private final MovieMapper movieMapper;
    private final HallMapper hallMapper;
    private final UserMapper userMapper;
    private final TransactionTemplate transactionTemplate;
    private final OrderProperties orderProperties;

    // ------------------------------------------------------------------
    // F7 下单锁座（DOC-003 §4.1 逐步照做）
    // ------------------------------------------------------------------

    @Override
    @Transactional(rollbackFor = Exception.class)
    public OrderCreateResult create(Long userId, OrderCreateRequest request) {
        // 第 2 步 前置校验：座位数 1~6、坐标去重，否则 400 且不加锁
        List<SeatCoord> coords = validateAndSort(request.getSeats());

        // 排期锁同时串行化同场用户额度校验、电影下架和座位写入
        Schedule schedule = requireValidSchedule(request.getScheduleId());
        checkUserQuota(userId, request.getScheduleId(), coords.size());
        List<ScheduleSeat> lockedSeats = new ArrayList<>(coords.size());
        for (SeatCoord c : coords) {
            ScheduleSeat seat = scheduleSeatMapper.selectForUpdate(
                    request.getScheduleId(), c.getRow(), c.getCol());
            if (seat == null) {
                throw BizException.of(409, "手慢了，座位已被抢占"); // 座位不属于该场次
            }
            lockedSeats.add(seat);
        }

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
        result.setPayRemainingSeconds(Math.max(0, Duration.between(now, expireTime).toSeconds()));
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
        if (items.isEmpty()) {
            throw BizException.of(409, "订单明细缺失，操作失败");
        }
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
        int cancelled = 0;
        int processed = 0;
        long lastId = 0;
        int maxPerRun = Math.max(1, orderProperties.getExpireMaxPerRun());
        while (processed < maxPerRun) {
            int limit = Math.min(Math.max(1, orderProperties.getExpireBatchSize()), maxPerRun - processed);
            List<Order> candidates = orderMapper.selectOverdueBatch(lastId, limit);
            if (candidates.isEmpty()) {
                break;
            }
            for (Order candidate : candidates) {
                lastId = candidate.getId();
                try {
                    if (expireOne(candidate.getId(), candidate.getScheduleId())) {
                        cancelled++;
                    }
                } catch (Exception e) {
                    log.error("超时关单失败，继续处理后续订单: orderId={}", candidate.getId(), e);
                }
            }
            processed += candidates.size();
            if (candidates.size() < limit) {
                break;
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
    // F10 我的订单 / 订单详情（DOC-003 §3.4）
    // ------------------------------------------------------------------

    @Override
    public PageResult<OrderView> list(Long userId, int page, int size, String status) {
        LambdaQueryWrapper<Order> wrapper = new LambdaQueryWrapper<Order>()
                .eq(Order::getUserId, userId)
                .eq(status != null && !status.isBlank(), Order::getStatus, status)
                .orderByDesc(Order::getId);
        Page<Order> mpPage = orderMapper.selectPage(new Page<>(page, size), wrapper);
        return toPageResult(mpPage);
    }

    @Override
    public OrderView detail(User currentUser, Long orderId) {
        Order order = orderMapper.selectById(orderId);
        if (order == null) {
            throw BizException.of(404, "订单不存在");
        }
        boolean owner = order.getUserId().equals(currentUser.getId());
        boolean admin = "ADMIN".equals(currentUser.getRole());
        if (!owner && !admin) {
            throw BizException.of(403, "无权查看该订单");
        }
        return toView(order);
    }

    // ------------------------------------------------------------------
    // F11 退票（DOC-003 §4.4：条件 UPDATE + 座位影响行数校验 + 同事务）
    // ------------------------------------------------------------------

    @Override
    @Transactional(rollbackFor = Exception.class)
    public void refund(Long userId, Long orderId) {
        Order order = orderMapper.selectById(orderId);
        if (order == null) {
            throw BizException.of(404, "订单不存在");
        }
        if (!order.getUserId().equals(userId)) {
            throw BizException.of(409, "无权操作该订单");
        }
        if (!"PAID".equals(order.getStatus())) {
            throw BizException.of(409, "仅已出票订单可退票");
        }
        // 时限校验：开场时间 = show_date + start_time 组合的 LocalDateTime，距其 ≥ 2 小时
        Schedule schedule = scheduleMapper.selectById(order.getScheduleId());
        LocalDateTime showTime = schedule.getShowDate().atTime(schedule.getStartTime());
        if (Duration.between(LocalDateTime.now(), showTime).toMinutes() < 120) {
            throw BizException.of(409, "距开场不足 2 小时，不可退票");
        }

        // 条件 UPDATE（带 user_id 防越权）：影响行数=1 才释放座位
        int rows = orderMapper.update(null, new UpdateWrapper<Order>()
                .eq("id", orderId)
                .eq("user_id", userId)
                .eq("status", "PAID")
                .set("status", "REFUNDED"));
        if (rows != 1) {
            throw BizException.of(409, "订单状态已变化，请刷新后重试");
        }
        releaseSoldSeats(order.getScheduleId(), orderId);
    }

    // ------------------------------------------------------------------
    // A5 后台订单查询与强制退票（DOC-003 §3.6）
    // ------------------------------------------------------------------

    @Override
    public PageResult<AdminOrderView> adminList(int page, int size, String orderNo, String username, String status) {
        LambdaQueryWrapper<Order> wrapper = new LambdaQueryWrapper<Order>()
                .eq(orderNo != null && !orderNo.isBlank(), Order::getOrderNo, orderNo)
                .eq(status != null && !status.isBlank(), Order::getStatus, status)
                .orderByDesc(Order::getId);
        // username 模糊 like %x% → 先查 user id 集合（无匹配直接返回空页）
        if (username != null && !username.isBlank()) {
            List<Long> userIds = userMapper.selectList(new LambdaQueryWrapper<User>()
                            .like(User::getUsername, username))
                    .stream().map(User::getId).collect(Collectors.toList());
            if (userIds.isEmpty()) {
                PageResult<AdminOrderView> empty = new PageResult<>();
                empty.setRecords(List.of());
                empty.setTotal(0);
                empty.setPage(page);
                empty.setSize(size);
                return empty;
            }
            wrapper.in(Order::getUserId, userIds);
        }
        Page<Order> mpPage = orderMapper.selectPage(new Page<>(page, size), wrapper);

        PageResult<AdminOrderView> result = new PageResult<>();
        result.setPage(mpPage.getCurrent());
        result.setSize(mpPage.getSize());
        result.setTotal(mpPage.getTotal());
        List<Order> records = mpPage.getRecords();
        if (records.isEmpty()) {
            result.setRecords(List.of());
            return result;
        }
        // 批量查询（禁止 N+1）：用户/排期/影片/影厅
        Map<Long, User> userMap = batchMap(userMapper, records.stream().map(Order::getUserId).distinct().collect(Collectors.toList()));
        Map<Long, Schedule> scheduleMap = batchMap(scheduleMapper,
                records.stream().map(Order::getScheduleId).distinct().collect(Collectors.toList()));
        Map<Long, Movie> movieMap = batchMap(movieMapper, scheduleMap.values().stream().map(Schedule::getMovieId).distinct().collect(Collectors.toList()));
        Map<Long, Hall> hallMap = batchMap(hallMapper, scheduleMap.values().stream().map(Schedule::getHallId).distinct().collect(Collectors.toList()));

        result.setRecords(records.stream().map(o -> {
            AdminOrderView view = new AdminOrderView();
            view.setId(o.getId());
            view.setOrderNo(o.getOrderNo());
            User buyer = userMap.get(o.getUserId());
            view.setUsername(buyer != null ? buyer.getUsername() : "未知用户");
            Schedule schedule = scheduleMap.get(o.getScheduleId());
            Movie movie = schedule != null ? movieMap.get(schedule.getMovieId()) : null;
            Hall hall = schedule != null ? hallMap.get(schedule.getHallId()) : null;
            view.setMovieTitle(movie != null ? movie.getTitle() : "未知影片");
            view.setHallName(hall != null ? hall.getName() : "未知影厅");
            view.setTotalPrice(o.getTotalPrice());
            view.setStatus(o.getStatus());
            view.setOperator(o.getOperator());
            view.setCreateTime(o.getCreateTime());
            return view;
        }).collect(Collectors.toList()));
        return result;
    }

    @Override
    @Transactional(rollbackFor = Exception.class)
    public void adminRefund(Long orderId, String operator) {
        Order order = orderMapper.selectById(orderId);
        if (order == null) {
            throw BizException.of(404, "订单不存在");
        }
        if (!"PAID".equals(order.getStatus())) {
            throw BizException.of(409, "仅已出票订单可退票");
        }
        // 跳过归属与时限校验（SQL 不带 user_id），operator 记录操作人
        int rows = orderMapper.update(null, new UpdateWrapper<Order>()
                .eq("id", orderId)
                .eq("status", "PAID")
                .set("status", "REFUNDED")
                .set("operator", operator));
        if (rows != 1) {
            throw BizException.of(409, "订单状态已变化，请刷新后重试");
        }
        releaseSoldSeats(order.getScheduleId(), orderId);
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

    private Schedule requireValidSchedule(Long scheduleId) {
        Schedule schedule = scheduleMapper.selectByIdForUpdate(scheduleId);
        if (schedule == null) {
            throw BizException.of(404, "场次不存在");
        }
        if (schedule.getStatus() == null || schedule.getStatus() != 1) {
            throw BizException.of(409, "场次已取消");
        }
        MovieSaleStatus.requireSaleable(movieMapper.selectByIdForUpdate(schedule.getMovieId()));
        LocalDateTime showTime = schedule.getShowDate().atTime(schedule.getStartTime());
        if (!showTime.isAfter(LocalDateTime.now())) {
            throw BizException.of(409, "场次已开场");
        }
        return schedule;
    }

    private void checkUserQuota(Long userId, Long scheduleId, int newSeatCount) {
        long pendingOrders = orderMapper.selectCount(new LambdaQueryWrapper<Order>()
                .eq(Order::getUserId, userId)
                .eq(Order::getScheduleId, scheduleId)
                .eq(Order::getStatus, "PENDING"));
        if (pendingOrders >= orderProperties.getMaxPendingOrders()) {
            log.warn("用户待支付订单额度已满: userId={}, scheduleId={}, pendingOrders={}",
                    userId, scheduleId, pendingOrders);
            throw BizException.of(409, "该场次待支付订单过多，请先支付或取消");
        }
        long pendingSeats = orderMapper.countPendingSeats(userId, scheduleId);
        if (pendingSeats + newSeatCount > orderProperties.getMaxPendingSeats()) {
            log.warn("用户锁座额度已满: userId={}, scheduleId={}, pendingSeats={}, requested={}",
                    userId, scheduleId, pendingSeats, newSeatCount);
            throw BizException.of(409, "该场次待支付座位最多 " + orderProperties.getMaxPendingSeats()
                    + " 个，请先支付或取消");
        }
    }

    /** 取消/关单必须释放全部 LOCKED 座位，否则回滚订单状态 */
    private void releaseLockedSeats(Long scheduleId, Long orderId) {
        List<OrderItem> items = listItems(orderId);
        if (items.isEmpty()) {
            throw BizException.of(409, "订单明细缺失，取消失败");
        }
        int seatRows = 0;
        for (OrderItem item : items) {
            seatRows += scheduleSeatMapper.update(null, new UpdateWrapper<ScheduleSeat>()
                    .eq("schedule_id", scheduleId)
                    .eq("row_no", item.getRowNo())
                    .eq("col_no", item.getColNo())
                    .eq("status", "LOCKED")
                    .set("status", "AVAILABLE")
                    .setSql("lock_expire_time = NULL"));
        }
        if (seatRows != items.size()) {
            throw BizException.of(409, "座位状态异常，取消失败");
        }
    }

    private List<OrderItem> listItems(Long orderId) {
        return orderItemMapper.selectList(
                new LambdaQueryWrapper<OrderItem>().eq(OrderItem::getOrderId, orderId));
    }

    /** 把订单分页批量联表（schedule/movie/hall/order_item）转为 OrderView 分页，禁止 N+1 */
    private PageResult<OrderView> toPageResult(Page<Order> mpPage) {
        PageResult<OrderView> result = new PageResult<>();
        result.setPage(mpPage.getCurrent());
        result.setSize(mpPage.getSize());
        result.setTotal(mpPage.getTotal());
        List<Order> records = mpPage.getRecords();
        if (records.isEmpty()) {
            result.setRecords(List.of());
            return result;
        }
        Map<Long, Schedule> scheduleMap = batchMap(scheduleMapper,
                records.stream().map(Order::getScheduleId).distinct().collect(Collectors.toList()));
        Map<Long, Movie> movieMap = batchMap(movieMapper, scheduleMap.values().stream().map(Schedule::getMovieId).distinct().collect(Collectors.toList()));
        Map<Long, Hall> hallMap = batchMap(hallMapper, scheduleMap.values().stream().map(Schedule::getHallId).distinct().collect(Collectors.toList()));
        Map<Long, List<OrderItem>> itemMap = batchItems(records.stream().map(Order::getId).collect(Collectors.toList()));

        result.setRecords(records.stream()
                .map(o -> toView(o, scheduleMap, movieMap, hallMap, itemMap))
                .collect(Collectors.toList()));
        return result;
    }

    /** 单订单详情视图 */
    private OrderView toView(Order order) {
        Map<Long, Schedule> scheduleMap = batchMap(scheduleMapper, List.of(order.getScheduleId()));
        Map<Long, Movie> movieMap = batchMap(movieMapper,
                scheduleMap.values().stream().map(Schedule::getMovieId).distinct().collect(Collectors.toList()));
        Map<Long, Hall> hallMap = batchMap(hallMapper,
                scheduleMap.values().stream().map(Schedule::getHallId).distinct().collect(Collectors.toList()));
        Map<Long, List<OrderItem>> itemMap = batchItems(List.of(order.getId()));
        return toView(order, scheduleMap, movieMap, hallMap, itemMap);
    }

    private OrderView toView(Order order, Map<Long, Schedule> scheduleMap, Map<Long, Movie> movieMap,
                             Map<Long, Hall> hallMap, Map<Long, List<OrderItem>> itemMap) {
        Schedule schedule = scheduleMap.get(order.getScheduleId());
        Movie movie = schedule != null ? movieMap.get(schedule.getMovieId()) : null;
        Hall hall = schedule != null ? hallMap.get(schedule.getHallId()) : null;

        OrderView view = new OrderView();
        view.setId(order.getId());
        view.setOrderNo(order.getOrderNo());
        view.setMovieTitle(movie != null ? movie.getTitle() : "未知影片");
        view.setHallName(hall != null ? hall.getName() : "未知影厅");
        if (schedule != null) {
            view.setShowDate(schedule.getShowDate().toString());
            view.setStartTime(schedule.getStartTime().toString());
        }
        view.setSeats(itemMap.getOrDefault(order.getId(), List.of()).stream().map(i -> {
            SeatPriceView seat = new SeatPriceView();
            seat.setRow(i.getRowNo());
            seat.setCol(i.getColNo());
            seat.setPrice(i.getPrice());
            return seat;
        }).collect(Collectors.toList()));
        view.setTotalPrice(order.getTotalPrice());
        view.setStatus(order.getStatus());
        view.setExpireTime(order.getExpireTime());
        view.setCreateTime(order.getCreateTime());
        LocalDateTime now = LocalDateTime.now();
        view.setPayRemainingSeconds("PENDING".equals(order.getStatus())
                ? Math.max(0, Duration.between(now, order.getExpireTime()).toSeconds()) : 0);
        view.setRefundRemainingSeconds("PAID".equals(order.getStatus()) && schedule != null
                ? Math.max(0, Duration.between(now,
                        schedule.getShowDate().atTime(schedule.getStartTime()).minusHours(2)).toSeconds()) : 0);
        return view;
    }

    /** 退票释放座位：SOLD→AVAILABLE 且清空 lock_expire_time；影响行数必须等于座位数，否则回滚 */
    private void releaseSoldSeats(Long scheduleId, Long orderId) {
        List<OrderItem> items = listItems(orderId);
        if (items.isEmpty()) {
            throw BizException.of(409, "订单明细缺失，操作失败");
        }
        int seatRows = 0;
        for (OrderItem item : items) {
            seatRows += scheduleSeatMapper.update(null, new UpdateWrapper<ScheduleSeat>()
                    .eq("schedule_id", scheduleId)
                    .eq("row_no", item.getRowNo())
                    .eq("col_no", item.getColNo())
                    .eq("status", "SOLD")
                    .set("status", "AVAILABLE")
                    .setSql("lock_expire_time = NULL"));
        }
        if (seatRows != items.size()) {
            throw BizException.of(409, "座位状态异常，退票失败"); // 抛异常回滚，杜绝订单 REFUNDED 但座位未释放的脏数据
        }
    }

    /** 批量主键查询转 Map */
    private <T> Map<Long, T> batchMap(com.baomidou.mybatisplus.core.mapper.BaseMapper<T> mapper, List<Long> ids) {
        if (ids == null || ids.isEmpty()) {
            return Map.of();
        }
        return mapper.selectBatchIds(ids).stream().collect(Collectors.toMap(this::keyOf, Function.identity()));
    }

    @SuppressWarnings("unchecked")
    private <T> Long keyOf(T entity) {
        if (entity instanceof Schedule) {
            return ((Schedule) entity).getId();
        }
        if (entity instanceof Movie) {
            return ((Movie) entity).getId();
        }
        if (entity instanceof Hall) {
            return ((Hall) entity).getId();
        }
        if (entity instanceof User) {
            return ((User) entity).getId();
        }
        throw new IllegalArgumentException("unsupported entity: " + entity.getClass());
    }

    /** 批量查订单明细并按 order_id 分组（避免 N+1） */
    private Map<Long, List<OrderItem>> batchItems(List<Long> orderIds) {
        if (orderIds.isEmpty()) {
            return Map.of();
        }
        return orderItemMapper.selectList(new LambdaQueryWrapper<OrderItem>()
                        .in(OrderItem::getOrderId, orderIds)).stream()
                .collect(Collectors.groupingBy(OrderItem::getOrderId));
    }

    private String generateOrderNo() {
        return UUID.randomUUID().toString().replace("-", "");
    }
}
