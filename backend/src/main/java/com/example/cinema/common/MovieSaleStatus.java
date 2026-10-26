package com.example.cinema.common;

import com.example.cinema.entity.Movie;

public final class MovieSaleStatus {

    private MovieSaleStatus() {
    }

    public static void requireSaleable(Movie movie) {
        if (movie == null) {
            throw BizException.of(404, "电影不存在");
        }
        if (!"SHOWING".equals(movie.getStatus()) && !"UPCOMING".equals(movie.getStatus())) {
            throw BizException.of(409, "电影已下架，停止售票");
        }
    }
}
