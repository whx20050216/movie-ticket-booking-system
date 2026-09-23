package com.example.cinema.service;

import com.example.cinema.dto.SeatCoord;
import com.example.cinema.dto.SeatMapView;

import java.util.List;

/**
 * 选座模块（DOC-003 §3.3，需登录）
 */
public interface SeatService {

    /**
     * 座位图 F6：影厅行×列布局 + 每座位状态。
     * 已开场场次返回 409"场次已开场"（DOC-003 §3.3）。
     */
    SeatMapView getSeatMap(Long scheduleId);

    /**
     * F13 智能推荐选座（DOC-003 §3.3 / DOC-002 §6.2）：
     * 只读算法不写库；逐排找长度 ≥ count 的连续 AVAILABLE 区间，
     * 区间内按 count 滑动取候选，按区间中心到影厅中心的欧氏距离升序取第一组（居中优先）；
     * 无连座返回 409"该场次暂无连座，请手动选择"。
     */
    List<SeatCoord> recommend(Long scheduleId, int count);
}
