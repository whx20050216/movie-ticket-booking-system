package com.example.cinema.service.impl;

import com.baomidou.mybatisplus.core.conditions.query.LambdaQueryWrapper;
import com.example.cinema.common.BizException;
import com.example.cinema.dto.HallSaveRequest;
import com.example.cinema.entity.Hall;
import com.example.cinema.entity.Schedule;
import com.example.cinema.mapper.HallMapper;
import com.example.cinema.mapper.ScheduleMapper;
import com.example.cinema.service.HallService;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.time.LocalDate;
import java.util.List;

@Service
@RequiredArgsConstructor
public class HallServiceImpl implements HallService {

    private final HallMapper hallMapper;
    private final ScheduleMapper scheduleMapper;

    @Override
    public List<Hall> list() {
        return hallMapper.selectList(new LambdaQueryWrapper<Hall>().orderByAsc(Hall::getId));
    }

    @Override
    public Hall create(HallSaveRequest request) {
        Hall hall = new Hall();
        hall.setName(request.getName());
        hall.setRows(request.getRows());
        hall.setCols(request.getCols());
        hallMapper.insert(hall);
        return hall;
    }

    @Override
    @Transactional(rollbackFor = Exception.class)
    public Hall update(HallSaveRequest request) {
        Hall hall = hallMapper.selectByIdForUpdate(request.getId());
        if (hall == null) {
            throw BizException.of(404, "影厅不存在");
        }
        boolean layoutChanged = !hall.getRows().equals(request.getRows())
                || !hall.getCols().equals(request.getCols());
        if (layoutChanged && hasFutureSchedule(request.getId())) {
            // 已有排期的影厅禁止修改行×列布局（DOC-003 §3.6 A3）
            throw BizException.of(409, "该影厅存在有效排期，禁止修改座位布局");
        }
        hall.setName(request.getName());
        hall.setRows(request.getRows());
        hall.setCols(request.getCols());
        hallMapper.updateById(hall);
        return hall;
    }

    @Override
    @Transactional(rollbackFor = Exception.class)
    public void delete(Long id) {
        Hall hall = hallMapper.selectByIdForUpdate(id);
        if (hall == null) {
            throw BizException.of(404, "影厅不存在");
        }
        if (hasFutureSchedule(id)) {
            throw BizException.of(409, "该影厅存在有效排期，禁止删除");
        }
        // 已校验无有效排期，直接删除影厅（历史排期场景见 DOC-003 §3.6 级联删除顺序）
        hallMapper.deleteById(id);
    }

    /** "有排期" = 存在 show_date >= 今天且 status=1 的排期（DOC-003 §3.6） */
    private boolean hasFutureSchedule(Long hallId) {
        Long count = scheduleMapper.selectCount(new LambdaQueryWrapper<Schedule>()
                .eq(Schedule::getHallId, hallId)
                .ge(Schedule::getShowDate, LocalDate.now())
                .eq(Schedule::getStatus, 1));
        return count != null && count > 0;
    }
}
