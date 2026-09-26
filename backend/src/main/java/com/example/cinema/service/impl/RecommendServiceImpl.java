package com.example.cinema.service.impl;

import com.baomidou.mybatisplus.core.conditions.query.LambdaQueryWrapper;
import com.example.cinema.dto.MovieCooccurrence;
import com.example.cinema.entity.Movie;
import com.example.cinema.entity.Order;
import com.example.cinema.entity.Schedule;
import com.example.cinema.mapper.MovieMapper;
import com.example.cinema.mapper.OrderMapper;
import com.example.cinema.mapper.ScheduleMapper;
import com.example.cinema.service.RecommendService;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Service;

import java.util.List;
import java.util.Map;
import java.util.Objects;
import java.util.function.Function;
import java.util.stream.Collectors;

@Service
@RequiredArgsConstructor
public class RecommendServiceImpl implements RecommendService {

    private final OrderMapper orderMapper;
    private final MovieMapper movieMapper;
    private final ScheduleMapper scheduleMapper;

    @Override
    public List<Movie> recommend(Long userId) {
        // 当前用户 PAID 历史订单（规则①判定与已看集合的数据源）
        List<Order> paidOrders = orderMapper.selectList(new LambdaQueryWrapper<Order>()
                .eq(Order::getUserId, userId)
                .eq(Order::getStatus, "PAID"));
        // 冷启动规则①：无 PAID 历史订单 → 高评分在映电影 Top-6
        if (paidOrders.isEmpty()) {
            return topRatedShowing();
        }

        // ItemCF 共现统计：一次 JOIN + GROUP BY（禁止逐电影循环查）
        List<MovieCooccurrence> cooccurrences = orderMapper.selectCooccurrenceRecommend(userId);
        if (cooccurrences.isEmpty()) {
            // DOC-003 v1.3.7 规则②兜底：有历史但 ItemCF 候选为空 →
            // 返回高评分在映 Top-6（排除当前用户已看），不再返回空数组
            return topRatedShowingExcludingWatched(watchedMovieIds(paidOrders));
        }

        Map<Long, Movie> movieMap = movieMapper.selectBatchIds(
                        cooccurrences.stream().map(MovieCooccurrence::getMovieId).collect(Collectors.toList()))
                .stream().collect(Collectors.toMap(Movie::getId, Function.identity()));
        return cooccurrences.stream()
                .map(c -> movieMap.get(c.getMovieId()))
                .filter(Objects::nonNull)
                .collect(Collectors.toList());
    }

    /** 已看集合：PAID 订单场次对应的电影 id（批量查询，禁止 N+1） */
    private List<Long> watchedMovieIds(List<Order> paidOrders) {
        Map<Long, Schedule> scheduleMap = scheduleMapper.selectBatchIds(
                        paidOrders.stream().map(Order::getScheduleId).distinct().collect(Collectors.toList()))
                .stream().collect(Collectors.toMap(Schedule::getId, Function.identity()));
        return paidOrders.stream()
                .map(o -> scheduleMap.get(o.getScheduleId()))
                .filter(Objects::nonNull)
                .map(Schedule::getMovieId)
                .distinct()
                .collect(Collectors.toList());
    }

    /** 高评分在映电影 Top-6（rating 降序，并列按 id 升序保证确定性） */
    private List<Movie> topRatedShowing() {
        return movieMapper.selectList(new LambdaQueryWrapper<Movie>()
                .eq(Movie::getStatus, "SHOWING")
                .orderByDesc(Movie::getRating)
                .orderByAsc(Movie::getId)
                .last("LIMIT 6"));
    }

    /** 规则②兜底：高评分在映 Top-6，排除当前用户 PAID 已看过的电影（DOC-003 v1.3.7） */
    private List<Movie> topRatedShowingExcludingWatched(List<Long> watchedMovieIds) {
        return movieMapper.selectList(new LambdaQueryWrapper<Movie>()
                .eq(Movie::getStatus, "SHOWING")
                .notIn(!watchedMovieIds.isEmpty(), Movie::getId, watchedMovieIds)
                .orderByDesc(Movie::getRating)
                .orderByAsc(Movie::getId)
                .last("LIMIT 6"));
    }
}
