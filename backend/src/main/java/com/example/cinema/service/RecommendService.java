package com.example.cinema.service;

import com.example.cinema.entity.Movie;

import java.util.List;

/**
 * F14 电影推荐（DOC-003 §3.5，需登录）
 */
public interface RecommendService {

    /**
     * ItemCF 推荐：以 PAID 订单电影共现计算相似度，推荐未看过的在映电影 Top-6。
     * 冷启动：① 无历史订单 → 高评分在映电影 Top-6；② 有历史但无未看过在映电影 → 空数组。
     */
    List<Movie> recommend(Long userId);
}
