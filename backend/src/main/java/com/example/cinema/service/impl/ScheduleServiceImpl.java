package com.example.cinema.service.impl;

import com.baomidou.mybatisplus.core.conditions.query.LambdaQueryWrapper;
import com.baomidou.mybatisplus.extension.plugins.pagination.Page;
import com.example.cinema.common.BizException;
import com.example.cinema.common.PageResult;
import com.example.cinema.dto.ScheduleAdminView;
import com.example.cinema.dto.ScheduleSaveRequest;
import com.example.cinema.entity.Hall;
import com.example.cinema.entity.Movie;
import com.example.cinema.entity.Order;
import com.example.cinema.entity.Schedule;
import com.example.cinema.entity.ScheduleSeat;
import com.example.cinema.mapper.HallMapper;
import com.example.cinema.mapper.MovieMapper;
import com.example.cinema.mapper.OrderMapper;
import com.example.cinema.mapper.ScheduleMapper;
import com.example.cinema.mapper.ScheduleSeatMapper;
import com.example.cinema.service.ScheduleService;
import lombok.RequiredArgsConstructor;
import org.springframework.dao.DuplicateKeyException;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.time.LocalDate;
import java.time.LocalTime;
import java.util.Collections;
import java.util.HashMap;
import java.util.List;
import java.util.Map;
import java.util.function.Function;
import java.util.stream.Collectors;

@Service
@RequiredArgsConstructor
public class ScheduleServiceImpl implements ScheduleService {

    /** 一天的总分钟数，跨天校验用 */
    private static final int MINUTES_PER_DAY = 24 * 60;

    private final ScheduleMapper scheduleMapper;
    private final ScheduleSeatMapper scheduleSeatMapper;
    private final MovieMapper movieMapper;
    private final HallMapper hallMapper;
    private final OrderMapper orderMapper;

    @Override
    public PageResult<ScheduleAdminView> adminList(int page, int size, LocalDate date, Long movieId, Long hallId) {
        LambdaQueryWrapper<Schedule> wrapper = new LambdaQueryWrapper<Schedule>()
                .eq(date != null, Schedule::getShowDate, date)
                .eq(movieId != null, Schedule::getMovieId, movieId)
                .eq(hallId != null, Schedule::getHallId, hallId)
                .orderByDesc(Schedule::getShowDate)
                .orderByAsc(Schedule::getStartTime);
        Page<Schedule> mpPage = scheduleMapper.selectPage(new Page<>(page, size), wrapper);

        List<ScheduleAdminView> views = Collections.emptyList();
        List<Schedule> records = mpPage.getRecords();
        if (!records.isEmpty()) {
            // 影片/影厅名批量查询（避免 N+1）
            Map<Long, Movie> movieMap = movieMapper.selectBatchIds(
                            records.stream().map(Schedule::getMovieId).distinct().collect(Collectors.toList()))
                    .stream().collect(Collectors.toMap(Movie::getId, Function.identity()));
            Map<Long, Hall> hallMap = hallMapper.selectBatchIds(
                            records.stream().map(Schedule::getHallId).distinct().collect(Collectors.toList()))
                    .stream().collect(Collectors.toMap(Hall::getId, Function.identity()));
            views = records.stream()
                    .map(s -> toView(s, movieMap.get(s.getMovieId()), hallMap.get(s.getHallId())))
                    .collect(Collectors.toList());
        }
        PageResult<ScheduleAdminView> result = new PageResult<>();
        result.setRecords(views);
        result.setTotal(mpPage.getTotal());
        result.setPage(mpPage.getCurrent());
        result.setSize(mpPage.getSize());
        return result;
    }

    @Override
    @Transactional(rollbackFor = Exception.class)
    public Map<String, Object> create(ScheduleSaveRequest request) {
        Movie movie = requireSchedulableMovie(request.getMovieId()); // 细则 1
        Hall hall = requireHall(request.getHallId());
        checkNotCrossDay(request.getStartTime(), movie.getDuration()); // 细则 3
        checkConflict(null, request, movie.getDuration()); // 细则 2（创建无排除 id）

        Schedule schedule = new Schedule();
        fillSchedule(schedule, request);
        schedule.setStatus(1);
        try {
            scheduleMapper.insert(schedule);
        } catch (DuplicateKeyException e) {
            throw BizException.of(409, "与现有排期时间冲突");
        }

        int seatCount = generateSeats(schedule.getId(), hall); // 细则 4（同事务）
        Map<String, Object> result = new HashMap<>();
        result.put("id", schedule.getId());
        result.put("seatCount", seatCount);
        return result;
    }

    @Override
    @Transactional(rollbackFor = Exception.class)
    public Map<String, Object> update(ScheduleSaveRequest request) {
        Movie movie = requireSchedulableMovie(request.getMovieId()); // 细则 1
        Hall hall = requireHall(request.getHallId());
        Schedule schedule = scheduleMapper.selectByIdForUpdate(request.getId());
        if (schedule == null) {
            throw BizException.of(404, "排期不存在");
        }
        checkNotCrossDay(request.getStartTime(), movie.getDuration()); // 细则 3
        checkConflict(request.getId(), request, movie.getDuration()); // 细则 2（排除自身）

        boolean hallChanged = !schedule.getHallId().equals(request.getHallId());
        boolean identityChanged = hallChanged
                || !schedule.getMovieId().equals(request.getMovieId())
                || !schedule.getShowDate().equals(request.getShowDate())
                || !schedule.getStartTime().equals(request.getStartTime());
        if (identityChanged) {
            Long orderCount = orderMapper.selectCount(
                    new LambdaQueryWrapper<Order>().eq(Order::getScheduleId, schedule.getId()));
            if (orderCount != null && orderCount > 0) {
                throw BizException.of(409, "该排期已有订单，禁止修改电影、日期、时间或影厅");
            }
        }
        fillSchedule(schedule, request);

        Map<String, Object> result = new HashMap<>();
        result.put("id", schedule.getId());
        if (hallChanged) {
            // 细则 5：换影厅须先校验无任何锁定/已售座位
            Long occupied = scheduleSeatMapper.selectCount(new LambdaQueryWrapper<ScheduleSeat>()
                    .eq(ScheduleSeat::getScheduleId, schedule.getId())
                    .ne(ScheduleSeat::getStatus, "AVAILABLE"));
            if (occupied != null && occupied > 0) {
                throw BizException.of(409, "该排期存在锁定或已售座位，无法更换影厅");
            }
            // 同事务删除旧座位、按新影厅布局重建
            scheduleSeatMapper.delete(new LambdaQueryWrapper<ScheduleSeat>()
                    .eq(ScheduleSeat::getScheduleId, schedule.getId()));
            schedule.setHallId(request.getHallId());
            updateSchedule(schedule);
            result.put("seatChanged", true);
            result.put("seatCount", generateSeats(schedule.getId(), hall));
        } else {
            // 不换影厅时不重建座位；有订单的排期已在上方禁止修改关键字段
            updateSchedule(schedule);
            result.put("seatChanged", false);
        }
        return result;
    }

    @Override
    @Transactional(rollbackFor = Exception.class)
    public void delete(Long id) {
        Schedule schedule = scheduleMapper.selectByIdForUpdate(id);
        if (schedule == null) {
            throw BizException.of(404, "排期不存在");
        }
        // 细则 6：已有订单的排期禁止删除
        Long orderCount = orderMapper.selectCount(
                new LambdaQueryWrapper<Order>().eq(Order::getScheduleId, id));
        if (orderCount != null && orderCount > 0) {
            throw BizException.of(409, "该排期已有订单，禁止删除");
        }
        // 级联删除顺序：先删 schedule_seat 再删 schedule（DOC-003 §3.6）
        scheduleSeatMapper.delete(new LambdaQueryWrapper<ScheduleSeat>()
                .eq(ScheduleSeat::getScheduleId, id));
        scheduleMapper.deleteById(id);
    }

    // ------------------------------------------------------------------
    // 私有辅助
    // ------------------------------------------------------------------

    /** 锁影片和影厅父记录，串行化时长变更、冲突检查与排期写入 */
    private Movie requireSchedulableMovie(Long movieId) {
        Movie movie = movieMapper.selectByIdForUpdate(movieId);
        if (movie == null) {
            throw BizException.of(404, "电影不存在");
        }
        if ("OFF".equals(movie.getStatus())) {
            throw BizException.of(409, "已下架电影不能排期");
        }
        return movie;
    }

    private Hall requireHall(Long hallId) {
        Hall hall = hallMapper.selectByIdForUpdate(hallId);
        if (hall == null) {
            throw BizException.of(404, "影厅不存在");
        }
        return hall;
    }

    /** 细则 3：禁止跨天排期（start_time + 时长 ≤ 24:00） */
    private void checkNotCrossDay(LocalTime startTime, int durationMinutes) {
        int startMinute = startTime.getHour() * 60 + startTime.getMinute();
        if (startMinute + durationMinutes > MINUTES_PER_DAY) {
            throw BizException.of(400, "禁止跨天排期：开场时间加电影时长不能超过 24:00");
        }
    }

    /**
     * 细则 2：时间冲突校验——同影厅同日期、只取 status=1 的有效场次，PUT 排除自身 id。
     * 规则（DOC-003 §4.5）：新场次与任一场次时间区间重叠即冲突。
     */
    private void checkConflict(Long excludeId, ScheduleSaveRequest request, int newDuration) {
        LambdaQueryWrapper<Schedule> wrapper = new LambdaQueryWrapper<Schedule>()
                .eq(Schedule::getHallId, request.getHallId())
                .eq(Schedule::getShowDate, request.getShowDate())
                .eq(Schedule::getStatus, 1)
                .ne(excludeId != null, Schedule::getId, excludeId);
        List<Schedule> existing = scheduleMapper.selectList(wrapper);
        if (existing.isEmpty()) {
            return;
        }
        Map<Long, Integer> durationMap = movieMapper.selectBatchIds(
                        existing.stream().map(Schedule::getMovieId).distinct().collect(Collectors.toList()))
                .stream().collect(Collectors.toMap(Movie::getId, Movie::getDuration));

        int newStart = toMinute(request.getStartTime());
        int newEnd = newStart + newDuration;
        for (Schedule s : existing) {
            int existStart = toMinute(s.getStartTime());
            int existEnd = existStart + durationMap.getOrDefault(s.getMovieId(), 0);
            // 区间重叠判定：新开始 < 旧结束 且 旧开始 < 新结束
            if (newStart < existEnd && existStart < newEnd) {
                throw BizException.of(409, "与现有排期时间冲突");
            }
        }
    }

    /** 按影厅布局生成全部座位行（rows×cols，全 AVAILABLE），返回座位数 */
    private int generateSeats(Long scheduleId, Hall hall) {
        int count = 0;
        for (int r = 1; r <= hall.getRows(); r++) {
            for (int c = 1; c <= hall.getCols(); c++) {
                ScheduleSeat seat = new ScheduleSeat();
                seat.setScheduleId(scheduleId);
                seat.setRowNo(r);
                seat.setColNo(c);
                seat.setStatus("AVAILABLE");
                scheduleSeatMapper.insert(seat);
                count++;
            }
        }
        return count;
    }

    private void fillSchedule(Schedule schedule, ScheduleSaveRequest request) {
        schedule.setMovieId(request.getMovieId());
        schedule.setHallId(request.getHallId());
        schedule.setShowDate(request.getShowDate());
        schedule.setStartTime(request.getStartTime());
        schedule.setPrice(request.getPrice());
    }

    private ScheduleAdminView toView(Schedule s, Movie movie, Hall hall) {
        ScheduleAdminView view = new ScheduleAdminView();
        view.setId(s.getId());
        view.setMovieId(s.getMovieId());
        view.setMovieTitle(movie != null ? movie.getTitle() : "未知影片");
        view.setHallId(s.getHallId());
        view.setHallName(hall != null ? hall.getName() : "未知影厅");
        view.setShowDate(s.getShowDate());
        view.setStartTime(s.getStartTime() != null ? s.getStartTime().toString() : null);
        view.setPrice(s.getPrice());
        view.setStatus(s.getStatus());
        return view;
    }

    private void updateSchedule(Schedule schedule) {
        try {
            scheduleMapper.updateById(schedule);
        } catch (DuplicateKeyException e) {
            throw BizException.of(409, "与现有排期时间冲突");
        }
    }

    private int toMinute(LocalTime time) {
        return time.getHour() * 60 + time.getMinute();
    }
}
