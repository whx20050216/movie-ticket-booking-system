package com.example.cinema.service;

import com.example.cinema.common.PageResult;
import com.example.cinema.dto.ScheduleAdminView;
import com.example.cinema.dto.ScheduleSaveRequest;

import java.time.LocalDate;
import java.util.Map;

public interface ScheduleService {

    /** A4 排期分页列表（可按日期/电影/影厅筛选），返回含影片名与影厅名 */
    PageResult<ScheduleAdminView> adminList(int page, int size, LocalDate date, Long movieId, Long hallId);

    /**
     * A4 创建排期（六条细则）：
     * 1) 仅 SHOWING/UPCOMING 电影可排期；2) 时间冲突校验只取 status=1 场次；
     * 3) 禁止跨天；4) 同事务按影厅布局生成全部 schedule_seat 行。
     * 返回 data 含 seatCount（生成的座位数）。
     */
    Map<String, Object> create(ScheduleSaveRequest request);

    /**
     * A4 更新排期：改电影/时间/票价不动 schedule_seat；改影厅须无锁定/已售座位，
     * 通过则同事务删除旧座位、按新厅布局重建（细则 5）。冲突校验排除自身 id（细则 2）。
     */
    Map<String, Object> update(ScheduleSaveRequest request);

    /** A4 删除排期：已有订单禁止删除（细则 6）；无订单则先删座位再删排期 */
    void delete(Long id);
}
