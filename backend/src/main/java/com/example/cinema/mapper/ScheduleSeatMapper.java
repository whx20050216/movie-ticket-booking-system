package com.example.cinema.mapper;

import com.baomidou.mybatisplus.core.mapper.BaseMapper;
import com.example.cinema.entity.ScheduleSeat;
import org.apache.ibatis.annotations.Param;
import org.apache.ibatis.annotations.Select;

public interface ScheduleSeatMapper extends BaseMapper<ScheduleSeat> {

    /**
     * 悲观锁：锁定单个座位行（DOC-003 §4.1 / DOC-004 §3.5）。
     * 多座位场景由调用方按 row_no、col_no 升序逐个调用，固定加锁顺序防死锁。
     * 必须在事务内使用。
     */
    @Select("SELECT id, schedule_id, row_no, col_no, status, lock_expire_time "
            + "FROM schedule_seat "
            + "WHERE schedule_id = #{scheduleId} AND row_no = #{rowNo} AND col_no = #{colNo} "
            + "FOR UPDATE")
    ScheduleSeat selectForUpdate(@Param("scheduleId") Long scheduleId,
                                 @Param("rowNo") Integer rowNo,
                                 @Param("colNo") Integer colNo);
}
