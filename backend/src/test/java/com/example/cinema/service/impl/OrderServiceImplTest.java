package com.example.cinema.service.impl;

import com.baomidou.mybatisplus.core.MybatisConfiguration;
import com.baomidou.mybatisplus.core.metadata.TableInfoHelper;
import com.example.cinema.common.BizException;
import com.example.cinema.config.OrderProperties;
import com.example.cinema.dto.OrderCreateRequest;
import com.example.cinema.dto.OrderCreateResult;
import com.example.cinema.dto.SeatCoord;
import com.example.cinema.entity.Movie;
import com.example.cinema.entity.Order;
import com.example.cinema.entity.OrderItem;
import com.example.cinema.entity.Schedule;
import com.example.cinema.entity.ScheduleSeat;
import com.example.cinema.mapper.HallMapper;
import com.example.cinema.mapper.MovieMapper;
import com.example.cinema.mapper.OrderItemMapper;
import com.example.cinema.mapper.OrderMapper;
import com.example.cinema.mapper.ScheduleMapper;
import com.example.cinema.mapper.ScheduleSeatMapper;
import com.example.cinema.mapper.UserMapper;
import org.apache.ibatis.builder.MapperBuilderAssistant;
import org.junit.jupiter.api.BeforeAll;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;
import org.springframework.transaction.support.TransactionTemplate;

import java.math.BigDecimal;
import java.time.LocalDate;
import java.time.LocalTime;
import java.util.List;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.anyLong;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.Mockito.lenient;
import static org.mockito.Mockito.never;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

@ExtendWith(MockitoExtension.class)
class OrderServiceImplTest {

    @Mock private OrderMapper orderMapper;
    @Mock private OrderItemMapper orderItemMapper;
    @Mock private ScheduleMapper scheduleMapper;
    @Mock private ScheduleSeatMapper scheduleSeatMapper;
    @Mock private MovieMapper movieMapper;
    @Mock private HallMapper hallMapper;
    @Mock private UserMapper userMapper;
    @Mock private TransactionTemplate transactionTemplate;

    private OrderServiceImpl service;

    @BeforeAll
    static void initializeMybatisMetadata() {
        MapperBuilderAssistant assistant = new MapperBuilderAssistant(new MybatisConfiguration(), "");
        TableInfoHelper.initTableInfo(assistant, Order.class);
        TableInfoHelper.initTableInfo(assistant, OrderItem.class);
        TableInfoHelper.initTableInfo(assistant, ScheduleSeat.class);
    }

    @BeforeEach
    void setUp() {
        OrderProperties properties = new OrderProperties();
        service = new OrderServiceImpl(orderMapper, orderItemMapper, scheduleMapper,
                scheduleSeatMapper, movieMapper, hallMapper, userMapper, transactionTemplate, properties);
    }

    @Test
    void createRejectsOffMovieBeforeLockingSeats() {
        prepareSchedule("OFF");

        BizException error = assertThrows(BizException.class, () -> service.create(7L, request()));

        assertEquals(409, error.getCode());
        verify(scheduleSeatMapper, never()).selectForUpdate(anyLong(), any(), any());
        verify(orderMapper, never()).insert(any(Order.class));
    }

    @Test
    void createAllowsUpcomingMovieAndReturnsServerCountdown() {
        prepareSchedule("UPCOMING");
        when(orderMapper.selectCount(any())).thenReturn(0L);
        when(orderMapper.countPendingSeats(7L, 10L)).thenReturn(0L);
        ScheduleSeat seat = new ScheduleSeat();
        seat.setRowNo(1);
        seat.setColNo(2);
        seat.setStatus("AVAILABLE");
        when(scheduleSeatMapper.selectForUpdate(10L, 1, 2)).thenReturn(seat);
        when(orderMapper.insert(any(Order.class))).thenAnswer(invocation -> {
            invocation.getArgument(0, Order.class).setId(99L);
            return 1;
        });

        OrderCreateResult result = service.create(7L, request());

        assertEquals(99L, result.getOrderId());
        assertEquals(900, result.getPayRemainingSeconds());
        assertEquals(32, result.getOrderNo().length());
        assertEquals(new BigDecimal("39.90"), result.getTotalPrice());
        verify(orderItemMapper).insert(any(OrderItem.class));
    }

    @Test
    void createRejectsUserPendingOrderQuota() {
        prepareSchedule("SHOWING");
        when(orderMapper.selectCount(any())).thenReturn(2L);

        BizException error = assertThrows(BizException.class, () -> service.create(7L, request()));

        assertEquals(409, error.getCode());
        verify(orderMapper, never()).countPendingSeats(anyLong(), anyLong());
        verify(scheduleSeatMapper, never()).selectForUpdate(anyLong(), any(), any());
    }

    @Test
    void createRejectsUserPendingSeatQuota() {
        prepareSchedule("SHOWING");
        when(orderMapper.selectCount(any())).thenReturn(1L);
        when(orderMapper.countPendingSeats(7L, 10L)).thenReturn(6L);

        BizException error = assertThrows(BizException.class, () -> service.create(7L, request()));

        assertEquals(409, error.getCode());
        verify(scheduleSeatMapper, never()).selectForUpdate(anyLong(), any(), any());
    }

    @Test
    void overdueBatchContinuesAfterSingleOrderFailure() {
        Order first = overdueOrder(1L);
        Order second = overdueOrder(2L);
        when(orderMapper.selectOverdueBatch(0L, 200)).thenReturn(List.of(first, second));
        when(transactionTemplate.execute(any())).thenAnswer(invocation ->
                invocation.getArgument(0, org.springframework.transaction.support.TransactionCallback.class)
                        .doInTransaction(null));
        when(orderMapper.update(any(), any())).thenReturn(1);
        OrderItem item = new OrderItem();
        item.setOrderId(2L);
        item.setRowNo(1);
        item.setColNo(1);
        when(orderItemMapper.selectList(any())).thenReturn(List.of(), List.of(item));
        when(scheduleSeatMapper.update(any(), any())).thenReturn(1);

        int cancelled = service.expireOverdueOrders();

        assertEquals(1, cancelled);
        verify(orderMapper, org.mockito.Mockito.times(2)).update(any(), any());
        verify(scheduleSeatMapper).update(any(), any());
    }

    private void prepareSchedule(String movieStatus) {
        Schedule schedule = new Schedule();
        schedule.setId(10L);
        schedule.setMovieId(20L);
        schedule.setStatus(1);
        schedule.setShowDate(LocalDate.now().plusDays(2));
        schedule.setStartTime(LocalTime.NOON);
        schedule.setPrice(new BigDecimal("39.90"));
        Movie movie = new Movie();
        movie.setStatus(movieStatus);
        lenient().when(scheduleMapper.selectByIdForUpdate(10L)).thenReturn(schedule);
        lenient().when(movieMapper.selectByIdForUpdate(20L)).thenReturn(movie);
    }

    private OrderCreateRequest request() {
        OrderCreateRequest request = new OrderCreateRequest();
        request.setScheduleId(10L);
        SeatCoord coord = new SeatCoord();
        coord.setRow(1);
        coord.setCol(2);
        request.setSeats(List.of(coord));
        return request;
    }

    private Order overdueOrder(Long id) {
        Order order = new Order();
        order.setId(id);
        order.setScheduleId(10L);
        return order;
    }
}
