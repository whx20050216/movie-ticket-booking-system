package com.example.cinema.service.impl;

import com.example.cinema.dto.SalesStatsView;
import com.example.cinema.mapper.OrderMapper;
import com.example.cinema.service.StatsService;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Service;

import java.time.LocalDate;

@Service
@RequiredArgsConstructor
public class StatsServiceImpl implements StatsService {

    private final OrderMapper orderMapper;

    @Override
    public SalesStatsView sales(LocalDate startDate, LocalDate endDate) {
        SalesStatsView view = new SalesStatsView();
        view.setByMovie(orderMapper.selectSalesByMovie(startDate, endDate));
        view.setByDate(orderMapper.selectSalesByDate(startDate, endDate));
        return view;
    }
}
