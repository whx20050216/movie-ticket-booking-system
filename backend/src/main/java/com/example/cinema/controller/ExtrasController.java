package com.example.cinema.controller;

import com.example.cinema.common.R;
import com.example.cinema.common.UserContext;
import com.example.cinema.entity.Movie;
import com.example.cinema.service.RecommendService;
import lombok.RequiredArgsConstructor;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

import java.util.List;

/**
 * 扩展模块（DOC-003 §3.5，需登录；F15 智能客服已决策不纳入本期）。
 */
@RestController
@RequestMapping("/api/extras")
@RequiredArgsConstructor
public class ExtrasController {

    private final RecommendService recommendService;

    /** F14 电影推荐（ItemCF 共现，冷启动两条规则，Top-6） */
    @GetMapping("/recommend")
    public R<List<Movie>> recommend() {
        return R.ok(recommendService.recommend(UserContext.getUserId()));
    }
}
