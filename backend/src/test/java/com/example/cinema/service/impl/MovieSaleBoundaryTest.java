package com.example.cinema.service.impl;

import com.example.cinema.common.BizException;
import com.example.cinema.dto.MovieSaveRequest;
import com.example.cinema.entity.Movie;
import com.example.cinema.mapper.HallMapper;
import com.example.cinema.mapper.MovieMapper;
import com.example.cinema.mapper.ScheduleMapper;
import com.example.cinema.mapper.ScheduleSeatMapper;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;
import org.springframework.test.util.ReflectionTestUtils;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.never;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

@ExtendWith(MockitoExtension.class)
class MovieSaleBoundaryTest {

    @Mock private MovieMapper movieMapper;
    @Mock private ScheduleMapper scheduleMapper;
    @Mock private ScheduleSeatMapper scheduleSeatMapper;
    @Mock private HallMapper hallMapper;

    private MovieServiceImpl service;

    @BeforeEach
    void setUp() {
        service = new MovieServiceImpl(movieMapper, scheduleMapper, scheduleSeatMapper, hallMapper);
        ReflectionTestUtils.setField(service, "allowedPosterHosts", new String[]{"picsum.photos"});
    }

    @Test
    void publicListRejectsOffAndUnknownStatus() {
        for (String status : new String[]{"OFF", "INVALID"}) {
            BizException error = assertThrows(BizException.class,
                    () -> service.listMovies(1, 10, null, status));
            assertEquals(400, error.getCode());
        }
        verify(movieMapper, never()).selectPage(any(), any());
    }

    @Test
    void detailRejectsOffMovie() {
        Movie movie = new Movie();
        movie.setStatus("OFF");
        when(movieMapper.selectById(1L)).thenReturn(movie);

        BizException error = assertThrows(BizException.class, () -> service.getDetail(1L));

        assertEquals(404, error.getCode());
    }

    @Test
    void posterRequiresHttpsAndAllowedHost() {
        for (String poster : new String[]{
                "http://picsum.photos/200/300",
                "https://evil.example/poster.jpg",
                "https://user@picsum.photos/200/300",
                "not-a-url"
        }) {
            MovieSaveRequest request = validRequest();
            request.setPoster(poster);
            BizException error = assertThrows(BizException.class, () -> service.adminCreate(request));
            assertEquals(400, error.getCode());
        }
        verify(movieMapper, never()).insert(any(Movie.class));
    }

    @Test
    void posterAllowsConfiguredHttpsHost() {
        MovieSaveRequest request = validRequest();
        request.setPoster("https://picsum.photos/200/300");

        service.adminCreate(request);

        verify(movieMapper).insert(any(Movie.class));
    }

    private MovieSaveRequest validRequest() {
        MovieSaveRequest request = new MovieSaveRequest();
        request.setTitle("影片");
        request.setDuration(120);
        request.setStatus("SHOWING");
        return request;
    }
}
