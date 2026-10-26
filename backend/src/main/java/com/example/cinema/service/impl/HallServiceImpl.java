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
import org.springframework.dao.DuplicateKeyException;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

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
        try {
            hallMapper.insert(hall);
        } catch (DuplicateKeyException e) {
            throw BizException.of(409, "影厅名称已存在");
        }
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
        if (layoutChanged && hasSchedule(request.getId())) {
            throw BizException.of(409, "该影厅存在排期，禁止修改座位布局");
        }
        hall.setName(request.getName());
        hall.setRows(request.getRows());
        hall.setCols(request.getCols());
        try {
            hallMapper.updateById(hall);
        } catch (DuplicateKeyException e) {
            throw BizException.of(409, "影厅名称已存在");
        }
        return hall;
    }

    @Override
    @Transactional(rollbackFor = Exception.class)
    public void delete(Long id) {
        Hall hall = hallMapper.selectByIdForUpdate(id);
        if (hall == null) {
            throw BizException.of(404, "影厅不存在");
        }
        if (hasSchedule(id)) {
            throw BizException.of(409, "该影厅存在排期，禁止删除");
        }
        hallMapper.deleteById(id);
    }

    private boolean hasSchedule(Long hallId) {
        Long count = scheduleMapper.selectCount(new LambdaQueryWrapper<Schedule>()
                .eq(Schedule::getHallId, hallId));
        return count != null && count > 0;
    }
}
