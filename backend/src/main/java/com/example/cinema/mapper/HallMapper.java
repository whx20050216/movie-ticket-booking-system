package com.example.cinema.mapper;

import com.baomidou.mybatisplus.core.mapper.BaseMapper;
import com.example.cinema.entity.Hall;
import org.apache.ibatis.annotations.Param;
import org.apache.ibatis.annotations.Select;

public interface HallMapper extends BaseMapper<Hall> {

    @Select("SELECT * FROM hall WHERE id = #{id} FOR UPDATE")
    Hall selectByIdForUpdate(@Param("id") Long id);
}
