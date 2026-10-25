package com.example.cinema.mapper;

import com.baomidou.mybatisplus.core.mapper.BaseMapper;
import com.example.cinema.entity.Movie;
import org.apache.ibatis.annotations.Param;
import org.apache.ibatis.annotations.Select;

public interface MovieMapper extends BaseMapper<Movie> {

    @Select("SELECT * FROM movie WHERE id = #{id} FOR UPDATE")
    Movie selectByIdForUpdate(@Param("id") Long id);
}
