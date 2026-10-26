package com.example.cinema.service.impl;

import com.baomidou.mybatisplus.core.conditions.query.LambdaQueryWrapper;
import com.example.cinema.common.BizException;
import com.baomidou.mybatisplus.core.MybatisConfiguration;
import com.baomidou.mybatisplus.core.metadata.TableInfoHelper;
import com.example.cinema.entity.Hall;
import com.example.cinema.entity.Movie;
import com.example.cinema.entity.Schedule;
import com.example.cinema.mapper.HallMapper;
import com.example.cinema.mapper.MovieMapper;
import com.example.cinema.mapper.ScheduleMapper;
import com.example.cinema.mapper.ScheduleSeatMapper;
import org.apache.ibatis.builder.MapperBuilderAssistant;
import org.junit.jupiter.api.BeforeAll;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.ArgumentCaptor;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.never;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

@ExtendWith(MockitoExtension.class)
class HistoryProtectionTest {

    @BeforeAll
    static void initializeMybatisMetadata() {
        TableInfoHelper.initTableInfo(new MapperBuilderAssistant(new MybatisConfiguration(), ""),
                Schedule.class);
    }

    @Mock
    private MovieMapper movieMapper;
    @Mock
    private ScheduleMapper scheduleMapper;
    @Mock
    private ScheduleSeatMapper scheduleSeatMapper;
    @Mock
    private HallMapper hallMapper;

    @Test
    void movieDeletionChecksAllSchedulesIncludingHistory() {
        Movie movie = new Movie();
        movie.setId(1L);
        when(movieMapper.selectByIdForUpdate(1L)).thenReturn(movie);
        when(scheduleMapper.selectCount(any())).thenReturn(1L);
        MovieServiceImpl service = new MovieServiceImpl(
                movieMapper, scheduleMapper, scheduleSeatMapper, hallMapper);

        BizException error = assertThrows(BizException.class, () -> service.adminDelete(1L));

        assertEquals(409, error.getCode());
        ArgumentCaptor<LambdaQueryWrapper> captor = ArgumentCaptor.forClass(LambdaQueryWrapper.class);
        verify(scheduleMapper).selectCount(captor.capture());
        assertFalse(captor.getValue().getSqlSegment().contains("show_date"));
        assertFalse(captor.getValue().getSqlSegment().contains("status"));
        verify(movieMapper, never()).deleteById(any(Long.class));
    }

    @Test
    void hallDeletionChecksAllSchedulesIncludingHistory() {
        Hall hall = new Hall();
        hall.setId(1L);
        when(hallMapper.selectByIdForUpdate(1L)).thenReturn(hall);
        when(scheduleMapper.selectCount(any())).thenReturn(1L);
        HallServiceImpl service = new HallServiceImpl(hallMapper, scheduleMapper);

        BizException error = assertThrows(BizException.class, () -> service.delete(1L));

        assertEquals(409, error.getCode());
        ArgumentCaptor<LambdaQueryWrapper> captor = ArgumentCaptor.forClass(LambdaQueryWrapper.class);
        verify(scheduleMapper).selectCount(captor.capture());
        assertFalse(captor.getValue().getSqlSegment().contains("show_date"));
        assertFalse(captor.getValue().getSqlSegment().contains("status"));
        verify(hallMapper, never()).deleteById(any(Long.class));
    }
}
