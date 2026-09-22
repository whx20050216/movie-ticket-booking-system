package com.example.cinema.service.impl;

import com.baomidou.mybatisplus.core.conditions.query.LambdaQueryWrapper;
import com.example.cinema.common.BizException;
import com.example.cinema.dto.SeatMapView;
import com.example.cinema.dto.SeatView;
import com.example.cinema.entity.Hall;
import com.example.cinema.entity.Schedule;
import com.example.cinema.entity.ScheduleSeat;
import com.example.cinema.mapper.HallMapper;
import com.example.cinema.mapper.ScheduleMapper;
import com.example.cinema.mapper.ScheduleSeatMapper;
import com.example.cinema.service.SeatService;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Service;

import java.time.LocalDateTime;
import java.util.List;
import java.util.stream.Collectors;

@Service
@RequiredArgsConstructor
public class SeatServiceImpl implements SeatService {

    private final ScheduleMapper scheduleMapper;
    private final ScheduleSeatMapper scheduleSeatMapper;
    private final HallMapper hallMapper;

    @Override
    public SeatMapView getSeatMap(Long scheduleId) {
        Schedule schedule = scheduleMapper.selectById(scheduleId);
        if (schedule == null) {
            throw BizException.of(404, "场次不存在");
        }
        requireNotStarted(schedule); // 已开场返回 409（DOC-003 §3.3）

        Hall hall = hallMapper.selectById(schedule.getHallId());
        List<ScheduleSeat> seatList = scheduleSeatMapper.selectList(
                new LambdaQueryWrapper<ScheduleSeat>()
                        .eq(ScheduleSeat::getScheduleId, scheduleId)
                        .orderByAsc(ScheduleSeat::getRowNo)
                        .orderByAsc(ScheduleSeat::getColNo));

        SeatMapView view = new SeatMapView();
        view.setHallName(hall != null ? hall.getName() : "未知影厅");
        view.setRows(hall != null ? hall.getRows() : 0);
        view.setCols(hall != null ? hall.getCols() : 0);
        view.setSeats(seatList.stream().map(s -> {
            SeatView seat = new SeatView();
            seat.setRow(s.getRowNo());
            seat.setCol(s.getColNo());
            seat.setStatus(s.getStatus());
            return seat;
        }).collect(Collectors.toList()));
        return view;
    }

    /** 场次有效（status=1）且未开场校验 */
    private void requireNotStarted(Schedule schedule) {
        if (schedule.getStatus() == null || schedule.getStatus() != 1) {
            throw BizException.of(409, "场次已取消");
        }
        LocalDateTime showTime = schedule.getShowDate().atTime(schedule.getStartTime());
        if (!showTime.isAfter(LocalDateTime.now())) {
            throw BizException.of(409, "场次已开场");
        }
    }
}
