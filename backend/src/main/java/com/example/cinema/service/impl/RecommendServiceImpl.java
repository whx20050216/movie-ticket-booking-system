package com.example.cinema.service.impl;

import com.baomidou.mybatisplus.core.conditions.query.LambdaQueryWrapper;
import com.example.cinema.dto.MovieCooccurrence;
import com.example.cinema.entity.Movie;
import com.example.cinema.entity.Order;
import com.example.cinema.mapper.MovieMapper;
import com.example.cinema.mapper.OrderMapper;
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

    @Override
    public List<Movie> recommend(Long userId) {
        // 冷启动规则①：无 PAID 历史订单 → 高评分在映电影 Top-6
        Long paidCount = orderMapper.selectCount(new LambdaQueryWrapper<Order>()
                .eq(Order::getUserId, userId)
                .eq(Order::getStatus, "PAID"));
        if (paidCount == null || paidCount == 0) {
            return topRatedShowing();
        }

        // ItemCF 共现统计：一次 JOIN + GROUP BY（禁止逐电影循环查）
        List<MovieCooccurrence> cooccurrences = orderMapper.selectCooccurrenceRecommend(userId);
        if (cooccurrences.isEmpty()) {
            // 冷启动规则②：有历史但未看过的在映电影不足/没有 → 空数组
            return List.of();
        }

        Map<Long, Movie> movieMap = movieMapper.selectBatchIds(
                        cooccurrences.stream().map(MovieCooccurrence::getMovieId).collect(Collectors.toList()))
                .stream().collect(Collectors.toMap(Movie::getId, Function.identity()));
        return cooccurrences.stream()
                .map(c -> movieMap.get(c.getMovieId()))
                .filter(Objects::nonNull)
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
}
