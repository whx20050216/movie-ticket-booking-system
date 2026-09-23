package com.example.cinema.dto;

import lombok.Data;

import java.util.List;

/**
 * A6 销售统计返回：按影片 + 按日期两组数据
 */
@Data
public class SalesStatsView {

    private List<SalesByMovie> byMovie;

    private List<SalesByDate> byDate;
}
