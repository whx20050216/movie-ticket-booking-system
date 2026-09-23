package com.example.cinema.service.impl;

import com.baomidou.mybatisplus.core.conditions.query.LambdaQueryWrapper;
import com.example.cinema.dto.SalesByDate;
import com.example.cinema.dto.SalesByMovie;
import com.example.cinema.dto.SalesStatsView;
import com.example.cinema.entity.Movie;
import com.example.cinema.entity.Order;
import com.example.cinema.entity.OrderItem;
import com.example.cinema.entity.Schedule;
import com.example.cinema.mapper.MovieMapper;
import com.example.cinema.mapper.OrderItemMapper;
import com.example.cinema.mapper.OrderMapper;
import com.example.cinema.mapper.ScheduleMapper;
import com.example.cinema.service.StatsService;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Service;

import java.math.BigDecimal;
import java.time.LocalDate;
import java.util.ArrayList;
import java.util.Comparator;
import java.util.List;
import java.util.Map;
import java.util.function.Function;
import java.util.stream.Collectors;

@Service
@RequiredArgsConstructor
public class StatsServiceImpl implements StatsService {

    private final ScheduleMapper scheduleMapper;
    private final OrderMapper orderMapper;
    private final OrderItemMapper orderItemMapper;
    private final MovieMapper movieMapper;

    @Override
    public SalesStatsView sales(LocalDate startDate, LocalDate endDate) {
        SalesStatsView view = new SalesStatsView();
        view.setByMovie(List.of());
        view.setByDate(List.of());

        // 放映日期在范围内的场次
        List<Schedule> schedules = scheduleMapper.selectList(new LambdaQueryWrapper<Schedule>()
                .between(Schedule::getShowDate, startDate, endDate));
        if (schedules.isEmpty()) {
            return view;
        }
        Map<Long, Schedule> scheduleMap = schedules.stream()
                .collect(Collectors.toMap(Schedule::getId, Function.identity()));

        // 仅 PAID 订单（联表批量，禁止 N+1）
        List<Order> orders = orderMapper.selectList(new LambdaQueryWrapper<Order>()
                .eq(Order::getStatus, "PAID")
                .in(Order::getScheduleId, scheduleMap.keySet()));
        if (orders.isEmpty()) {
            return view;
        }
        Map<Long, List<OrderItem>> itemMap = orderItemMapper.selectList(new LambdaQueryWrapper<OrderItem>()
                        .in(OrderItem::getOrderId, orders.stream().map(Order::getId).collect(Collectors.toList())))
                .stream().collect(Collectors.groupingBy(OrderItem::getOrderId));
        Map<Long, Movie> movieMap = movieMapper.selectBatchIds(
                        scheduleMap.values().stream().map(Schedule::getMovieId).distinct().collect(Collectors.toList()))
                .stream().collect(Collectors.toMap(Movie::getId, Function.identity()));

        // 聚合：按影片 / 按放映日期
        Map<Long, SalesByMovie> byMovieMap = new java.util.HashMap<>();
        Map<LocalDate, SalesByDate> byDateMap = new java.util.HashMap<>();
        for (Order order : orders) {
            Schedule schedule = scheduleMap.get(order.getScheduleId());
            if (schedule == null) {
                continue;
            }
            int tickets = itemMap.getOrDefault(order.getId(), List.of()).size();

            Movie movie = movieMap.get(schedule.getMovieId());
            SalesByMovie byMovie = byMovieMap.computeIfAbsent(schedule.getMovieId(), k -> {
                SalesByMovie m = new SalesByMovie();
                m.setMovieTitle(movie != null ? movie.getTitle() : "未知影片");
                m.setTicketCount(0);
                m.setAmount(BigDecimal.ZERO);
                return m;
            });
            byMovie.setTicketCount(byMovie.getTicketCount() + tickets);
            byMovie.setAmount(byMovie.getAmount().add(order.getTotalPrice()));

            SalesByDate byDate = byDateMap.computeIfAbsent(schedule.getShowDate(), d -> {
                SalesByDate s = new SalesByDate();
                s.setDate(d.toString());
                s.setTicketCount(0);
                s.setAmount(BigDecimal.ZERO);
                return s;
            });
            byDate.setTicketCount(byDate.getTicketCount() + tickets);
            byDate.setAmount(byDate.getAmount().add(order.getTotalPrice()));
        }

        view.setByMovie(byMovieMap.values().stream()
                .sorted(Comparator.comparing(SalesByMovie::getAmount).reversed())
                .collect(Collectors.toList()));
        view.setByDate(byDateMap.values().stream()
                .sorted(Comparator.comparing(SalesByDate::getDate))
                .collect(Collectors.toList()));
        return view;
    }
}
