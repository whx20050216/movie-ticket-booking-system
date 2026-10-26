package com.example.cinema.service;

import com.example.cinema.dto.HallSaveRequest;
import com.example.cinema.entity.Hall;

import java.util.List;

public interface HallService {

    /** A3 影厅列表 */
    List<Hall> list();

    /** A3 新增影厅 */
    Hall create(HallSaveRequest request);

    /** A3 更新影厅：有任意排期的影厅禁止修改布局（rows/cols） */
    Hall update(HallSaveRequest request);

    /** A3 删除影厅：有任意排期的影厅禁止删除 */
    void delete(Long id);
}
