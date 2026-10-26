package com.example.cinema.service.impl;

import com.baomidou.mybatisplus.core.conditions.query.LambdaQueryWrapper;
import com.baomidou.mybatisplus.core.conditions.query.QueryWrapper;
import com.baomidou.mybatisplus.extension.plugins.pagination.Page;
import com.example.cinema.common.BizException;
import com.example.cinema.common.PageResult;
import com.example.cinema.dto.MovieSaveRequest;
import com.example.cinema.dto.ScheduleView;
import com.example.cinema.entity.Hall;
import com.example.cinema.entity.Movie;
import com.example.cinema.entity.Schedule;
import com.example.cinema.entity.ScheduleSeat;
import com.example.cinema.mapper.HallMapper;
import com.example.cinema.mapper.MovieMapper;
import com.example.cinema.mapper.ScheduleMapper;
import com.example.cinema.mapper.ScheduleSeatMapper;
import com.example.cinema.service.MovieService;
import lombok.RequiredArgsConstructor;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.util.StringUtils;

import java.time.LocalDate;
import java.time.LocalTime;
import java.util.Collections;
import java.util.List;
import java.util.Map;
import java.util.function.Function;
import java.util.stream.Collectors;

@Service
@RequiredArgsConstructor
public class MovieServiceImpl implements MovieService {

    private final MovieMapper movieMapper;
    private final ScheduleMapper scheduleMapper;
    private final ScheduleSeatMapper scheduleSeatMapper;
    private final HallMapper hallMapper;

    @Value("${cinema.poster.allowed-hosts:picsum.photos}")
    private String[] allowedPosterHosts;

    @Override
    public PageResult<Movie> listMovies(int page, int size, String keyword, String status) {
        if (StringUtils.hasText(status) && !"SHOWING".equals(status) && !"UPCOMING".equals(status)) {
            throw BizException.of(400, "公开电影状态只能为 SHOWING 或 UPCOMING");
        }
        LambdaQueryWrapper<Movie> wrapper = new LambdaQueryWrapper<Movie>()
                .and(StringUtils.hasText(keyword), w -> w
                        .like(Movie::getTitle, keyword)
                        .or()
                        .like(Movie::getDirector, keyword)
                        .or()
                        .like(Movie::getActors, keyword))
                .eq(Movie::getStatus,
                        StringUtils.hasText(status) ? status : "SHOWING")
                .orderByDesc(Movie::getRating)
                .orderByDesc(Movie::getId);
        Page<Movie> mpPage = movieMapper.selectPage(new Page<>(page, size), wrapper);
        return PageResult.of(mpPage);
    }

    @Override
    public Movie getDetail(Long id) {
        Movie movie = movieMapper.selectById(id);
        if (movie == null || "OFF".equals(movie.getStatus())) {
            // 与列表口径一致：下架电影视为不存在（DOC-003 §3.2）
            throw BizException.of(404, "电影不存在或已下架");
        }
        return movie;
    }

    @Override
    public List<ScheduleView> listSchedules(Long movieId, LocalDate date, Long hallId) {
        // 校验电影可访问（不存在或 OFF 与详情口径一致）
        getDetail(movieId);

        // 只取 status=1 且未开场的场次：show_date > 今天，或同日且 start_time > 当前时刻
        LocalDate today = LocalDate.now();
        LocalTime now = LocalTime.now();
        LambdaQueryWrapper<Schedule> wrapper = new LambdaQueryWrapper<Schedule>()
                .eq(Schedule::getMovieId, movieId)
                .eq(Schedule::getShowDate, date)
                .eq(Schedule::getStatus, 1)
                .and(w -> w.gt(Schedule::getShowDate, today)
                        .or(o -> o.eq(Schedule::getShowDate, today)
                                .gt(Schedule::getStartTime, now)))
                .eq(hallId != null, Schedule::getHallId, hallId)
                .orderByAsc(Schedule::getStartTime);
        List<Schedule> schedules = scheduleMapper.selectList(wrapper);
        if (schedules.isEmpty()) {
            return Collections.emptyList();
        }

        List<Long> scheduleIds = schedules.stream().map(Schedule::getId).collect(Collectors.toList());

        // 余票一次性 GROUP BY 查出（禁止 N+1）；口径：只统计 status='AVAILABLE'（不含 LOCKED）
        Map<Long, Long> availableMap = scheduleSeatMapper.selectMaps(
                        new QueryWrapper<ScheduleSeat>()
                                .select("schedule_id AS scheduleId", "COUNT(*) AS availableCount")
                                .in("schedule_id", scheduleIds)
                                .eq("status", "AVAILABLE")
                                .groupBy("schedule_id"))
                .stream()
                .collect(Collectors.toMap(
                        m -> (Long) m.get("scheduleId"),
                        m -> (Long) m.get("availableCount")));

        // 影厅名批量查询
        List<Long> hallIds = schedules.stream().map(Schedule::getHallId).distinct().collect(Collectors.toList());
        Map<Long, Hall> hallMap = hallMapper.selectBatchIds(hallIds).stream()
                .collect(Collectors.toMap(Hall::getId, Function.identity()));

        return schedules.stream().map(s -> {
            ScheduleView view = new ScheduleView();
            view.setScheduleId(s.getId());
            Hall hall = hallMap.get(s.getHallId());
            view.setHallName(hall != null ? hall.getName() : "未知影厅");
            view.setStartTime(s.getStartTime() != null ? s.getStartTime().toString() : null);
            view.setPrice(s.getPrice());
            view.setAvailableCount(availableMap.getOrDefault(s.getId(), 0L));
            return view;
        }).collect(Collectors.toList());
    }

    // ------------------------------------------------------------------
    // A2 管理端
    // ------------------------------------------------------------------

    @Override
    public PageResult<Movie> adminList(int page, int size, String status, String keyword) {
        LambdaQueryWrapper<Movie> wrapper = new LambdaQueryWrapper<Movie>()
                .and(StringUtils.hasText(keyword), w -> w
                        .like(Movie::getTitle, keyword)
                        .or()
                        .like(Movie::getDirector, keyword)
                        .or()
                        .like(Movie::getActors, keyword))
                .eq(StringUtils.hasText(status), Movie::getStatus, status)
                .orderByDesc(Movie::getId);
        return PageResult.of(movieMapper.selectPage(new Page<>(page, size), wrapper));
    }

    @Override
    public Movie adminCreate(MovieSaveRequest request) {
        Movie movie = new Movie();
        fillMovie(movie, request);
        movieMapper.insert(movie);
        return movie;
    }

    @Override
    @Transactional(rollbackFor = Exception.class)
    public Movie adminUpdate(MovieSaveRequest request) {
        Movie movie = movieMapper.selectByIdForUpdate(request.getId());
        if (movie == null) {
            throw BizException.of(404, "电影不存在");
        }
        if (request.getDuration() > movie.getDuration() && hasActiveSchedule(movie.getId())) {
            throw BizException.of(409, "该电影存在有效排期，禁止延长时长");
        }
        fillMovie(movie, request);
        movieMapper.updateById(movie);
        return movie;
    }

    @Override
    @Transactional(rollbackFor = Exception.class)
    public void adminDelete(Long id) {
        Movie movie = movieMapper.selectByIdForUpdate(id);
        if (movie == null) {
            throw BizException.of(404, "电影不存在");
        }
        if (hasSchedule(id)) {
            throw BizException.of(409, "该电影存在排期，只能下架不能删除");
        }
        movieMapper.deleteById(id);
    }

    @Override
    @Transactional(rollbackFor = Exception.class)
    public void updateStatus(Long id, String status) {
        Movie movie = movieMapper.selectByIdForUpdate(id);
        if (movie == null) {
            throw BizException.of(404, "电影不存在");
        }
        if (!"UPCOMING".equals(status) && !"SHOWING".equals(status) && !"OFF".equals(status)) {
            throw BizException.of(400, "状态值不合法");
        }
        Movie update = new Movie();
        update.setId(id);
        update.setStatus(status);
        movieMapper.updateById(update);
    }

    private void fillMovie(Movie movie, MovieSaveRequest request) {
        validatePoster(request.getPoster());
        movie.setTitle(request.getTitle());
        movie.setPoster(request.getPoster());
        movie.setSynopsis(request.getSynopsis());
        movie.setDirector(request.getDirector());
        movie.setActors(request.getActors());
        movie.setDuration(request.getDuration());
        movie.setGenre(request.getGenre());
        movie.setReleaseDate(request.getReleaseDate());
        movie.setRating(request.getRating());
        movie.setStatus(request.getStatus());
    }

    private void validatePoster(String poster) {
        if (!StringUtils.hasText(poster)) {
            return;
        }
        try {
            java.net.URI uri = java.net.URI.create(poster);
            String host = uri.getHost();
            boolean allowed = host != null && java.util.Arrays.stream(allowedPosterHosts)
                    .map(String::trim)
                    .anyMatch(host::equalsIgnoreCase);
            if (!"https".equalsIgnoreCase(uri.getScheme()) || uri.getUserInfo() != null || !allowed) {
                throw BizException.of(400, "海报仅允许可信域名的 HTTPS 地址");
            }
        } catch (IllegalArgumentException e) {
            throw BizException.of(400, "海报 URL 格式不正确");
        }
    }

    private boolean hasActiveSchedule(Long movieId) {
        Long count = scheduleMapper.selectCount(new LambdaQueryWrapper<Schedule>()
                .eq(Schedule::getMovieId, movieId)
                .eq(Schedule::getStatus, 1));
        return count != null && count > 0;
    }

    private boolean hasSchedule(Long movieId) {
        Long count = scheduleMapper.selectCount(new LambdaQueryWrapper<Schedule>()
                .eq(Schedule::getMovieId, movieId));
        return count != null && count > 0;
    }
}
