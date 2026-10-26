package com.example.cinema.service.impl;

import com.baomidou.mybatisplus.core.conditions.query.LambdaQueryWrapper;
import com.example.cinema.common.BizException;
import com.example.cinema.common.MovieSaleStatus;
import com.example.cinema.dto.SeatCoord;
import com.example.cinema.dto.SeatMapView;
import com.example.cinema.dto.SeatView;
import com.example.cinema.entity.Hall;
import com.example.cinema.entity.Schedule;
import com.example.cinema.entity.ScheduleSeat;
import com.example.cinema.mapper.HallMapper;
import com.example.cinema.mapper.MovieMapper;
import com.example.cinema.mapper.ScheduleMapper;
import com.example.cinema.mapper.ScheduleSeatMapper;
import com.example.cinema.service.SeatService;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Service;

import java.time.LocalDateTime;
import java.util.ArrayList;
import java.util.Comparator;
import java.util.List;
import java.util.stream.Collectors;

@Service
@RequiredArgsConstructor
public class SeatServiceImpl implements SeatService {

    private final ScheduleMapper scheduleMapper;
    private final ScheduleSeatMapper scheduleSeatMapper;
    private final HallMapper hallMapper;
    private final MovieMapper movieMapper;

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
        view.setPrice(schedule.getPrice());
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

    @Override
    public List<SeatCoord> recommend(Long scheduleId, int count) {
        if (count < 1 || count > 6) {
            throw BizException.of(400, "推荐人数必须为 1~6");
        }
        Schedule schedule = scheduleMapper.selectById(scheduleId);
        if (schedule == null) {
            throw BizException.of(404, "场次不存在");
        }
        requireNotStarted(schedule);
        Hall hall = hallMapper.selectById(schedule.getHallId());

        // 只读查询（不加锁、不写库）：载入座位矩阵
        List<ScheduleSeat> seatList = scheduleSeatMapper.selectList(
                new LambdaQueryWrapper<ScheduleSeat>().eq(ScheduleSeat::getScheduleId, scheduleId));
        boolean[][] available = new boolean[hall.getRows() + 1][hall.getCols() + 1];
        for (ScheduleSeat s : seatList) {
            if ("AVAILABLE".equals(s.getStatus())) {
                available[s.getRowNo()][s.getColNo()] = true;
            }
        }

        // 逐排找长度 ≥ count 的连续 AVAILABLE 区间，区间内每个 count 长度滑动窗口为一个候选
        double centerR = (hall.getRows() + 1) / 2.0;
        double centerC = (hall.getCols() + 1) / 2.0;
        List<double[]> candidates = new ArrayList<>(); // [row, startCol, endCol, distance]
        for (int r = 1; r <= hall.getRows(); r++) {
            int start = 0;
            for (int c = 1; c <= hall.getCols() + 1; c++) {
                boolean ok = c <= hall.getCols() && available[r][c];
                if (ok && start == 0) {
                    start = c;
                } else if (!ok && start > 0) {
                    for (int s = start; s + count - 1 <= c - 1; s++) { // 滑动窗口：最居中的一组优先
                        double midC = (s + s + count - 1) / 2.0;
                        double dist = Math.pow(r - centerR, 2) + Math.pow(midC - centerC, 2);
                        candidates.add(new double[]{r, s, s + count - 1, dist});
                    }
                    start = 0;
                }
            }
        }
        if (candidates.isEmpty()) {
            throw BizException.of(409, "该场次暂无连座，请手动选择");
        }
        // 区间中心到影厅中心的欧氏距离升序（稳定排序，同行同距取偏左一组），取第一组
        candidates.sort(Comparator.comparingDouble(a -> a[3]));
        double[] best = candidates.get(0);
        int row = (int) best[0];
        int startCol = (int) best[1];
        List<SeatCoord> result = new ArrayList<>(count);
        for (int c = startCol; c <= (int) best[2]; c++) {
            SeatCoord coord = new SeatCoord();
            coord.setRow(row);
            coord.setCol(c);
            result.add(coord);
        }
        return result;
    }

    private void requireNotStarted(Schedule schedule) {
        if (schedule.getStatus() == null || schedule.getStatus() != 1) {
            throw BizException.of(409, "场次已取消");
        }
        MovieSaleStatus.requireSaleable(movieMapper.selectById(schedule.getMovieId()));
        LocalDateTime showTime = schedule.getShowDate().atTime(schedule.getStartTime());
        if (!showTime.isAfter(LocalDateTime.now())) {
            throw BizException.of(409, "场次已开场");
        }
    }
}
