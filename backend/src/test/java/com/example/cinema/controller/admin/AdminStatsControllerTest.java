package com.example.cinema.controller.admin;

import com.example.cinema.common.BizException;
import com.example.cinema.dto.SalesStatsView;
import com.example.cinema.service.StatsService;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;

import java.time.LocalDate;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.never;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

@ExtendWith(MockitoExtension.class)
class AdminStatsControllerTest {

    @Mock private StatsService statsService;

    @Test
    void rejectsReversedAndOverlongDateRanges() {
        AdminStatsController controller = new AdminStatsController(statsService);
        LocalDate end = LocalDate.of(2026, 10, 26);

        assertThrows(BizException.class, () -> controller.sales(end, end.minusDays(1)));
        assertThrows(BizException.class, () -> controller.sales(end.minusDays(90), end));
        verify(statsService, never()).sales(any(), any());
    }

    @Test
    void acceptsInclusiveNinetyDayRange() {
        AdminStatsController controller = new AdminStatsController(statsService);
        LocalDate end = LocalDate.of(2026, 10, 26);
        LocalDate start = end.minusDays(89);
        when(statsService.sales(start, end)).thenReturn(new SalesStatsView());

        controller.sales(start, end);

        verify(statsService).sales(start, end);
    }

    @Test
    void defaultsToThirtyDaysEndingAtRequestedEndDate() {
        AdminStatsController controller = new AdminStatsController(statsService);
        LocalDate end = LocalDate.of(2026, 10, 26);
        when(statsService.sales(any(), any())).thenReturn(new SalesStatsView());

        controller.sales(null, end);

        verify(statsService).sales(end.minusDays(29), end);
    }

}
