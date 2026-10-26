package com.example.cinema.mapper;

import com.baomidou.mybatisplus.core.mapper.BaseMapper;
import com.example.cinema.dto.MovieCooccurrence;
import com.example.cinema.dto.SalesByDate;
import com.example.cinema.dto.SalesByMovie;
import com.example.cinema.entity.Order;
import org.apache.ibatis.annotations.Param;
import org.apache.ibatis.annotations.Select;

import java.time.LocalDate;
import java.util.List;

public interface OrderMapper extends BaseMapper<Order> {

    @Select("""
            SELECT COALESCE(SUM(items.ticket_count), 0)
            FROM `order` o
            LEFT JOIN (
                SELECT order_id, COUNT(*) AS ticket_count
                FROM order_item GROUP BY order_id
            ) items ON items.order_id = o.id
            WHERE o.user_id = #{userId} AND o.schedule_id = #{scheduleId} AND o.status = 'PENDING'
            """)
    long countPendingSeats(@Param("userId") Long userId, @Param("scheduleId") Long scheduleId);

    @Select("""
            SELECT id, schedule_id
            FROM `order`
            WHERE status = 'PENDING' AND expire_time < NOW() AND id > #{lastId}
            ORDER BY id
            LIMIT #{limit}
            """)
    List<Order> selectOverdueBatch(@Param("lastId") long lastId, @Param("limit") int limit);

    @Select("""
            SELECT m.title AS movieTitle,
                   COALESCE(SUM(items.ticket_count), 0) AS ticketCount,
                   COALESCE(SUM(o.total_price), 0) AS amount
            FROM `order` o
            JOIN schedule s ON s.id = o.schedule_id
            JOIN movie m ON m.id = s.movie_id
            LEFT JOIN (
                SELECT order_id, COUNT(*) AS ticket_count
                FROM order_item GROUP BY order_id
            ) items ON items.order_id = o.id
            WHERE o.status = 'PAID' AND s.show_date BETWEEN #{startDate} AND #{endDate}
            GROUP BY m.id, m.title
            ORDER BY amount DESC, m.id
            """)
    List<SalesByMovie> selectSalesByMovie(@Param("startDate") LocalDate startDate,
                                          @Param("endDate") LocalDate endDate);

    @Select("""
            SELECT DATE_FORMAT(s.show_date, '%Y-%m-%d') AS date,
                   COALESCE(SUM(items.ticket_count), 0) AS ticketCount,
                   COALESCE(SUM(o.total_price), 0) AS amount
            FROM `order` o
            JOIN schedule s ON s.id = o.schedule_id
            LEFT JOIN (
                SELECT order_id, COUNT(*) AS ticket_count
                FROM order_item GROUP BY order_id
            ) items ON items.order_id = o.id
            WHERE o.status = 'PAID' AND s.show_date BETWEEN #{startDate} AND #{endDate}
            GROUP BY s.show_date
            ORDER BY s.show_date
            """)
    List<SalesByDate> selectSalesByDate(@Param("startDate") LocalDate startDate,
                                        @Param("endDate") LocalDate endDate);

    /**
     * F14 ItemCF 共现统计（DOC-002 §6.3）：一次 JOIN + GROUP BY 完成。
     * 锚点 = 当前用户 PAID 看过的电影；候选 = 同样看过这些电影的其他用户的
     * 其他 PAID 电影（在映），按共现订单数降序取前 6。
     */
    @Select("SELECT s2.movie_id AS movieId, COUNT(DISTINCT o2.id) AS coCount "
            + "FROM `order` o1 "
            + "JOIN schedule s1 ON s1.id = o1.schedule_id "
            + "JOIN `order` o2 ON o2.status = 'PAID' AND o2.user_id = o1.user_id "
            + "JOIN schedule s2 ON s2.id = o2.schedule_id AND s2.movie_id <> s1.movie_id "
            + "JOIN movie m ON m.id = s2.movie_id AND m.status = 'SHOWING' "
            + "WHERE o1.status = 'PAID' "
            + "AND s1.movie_id IN ("
            + "  SELECT s3.movie_id FROM `order` o3 JOIN schedule s3 ON s3.id = o3.schedule_id "
            + "  WHERE o3.status = 'PAID' AND o3.user_id = #{userId}) "
            + "AND s2.movie_id NOT IN ("
            + "  SELECT s4.movie_id FROM `order` o4 JOIN schedule s4 ON s4.id = o4.schedule_id "
            + "  WHERE o4.status = 'PAID' AND o4.user_id = #{userId}) "
            + "GROUP BY s2.movie_id "
            + "ORDER BY coCount DESC, m.rating DESC, s2.movie_id ASC "
            + "LIMIT 6")
    java.util.List<MovieCooccurrence> selectCooccurrenceRecommend(@Param("userId") Long userId);
}
