package com.example.cinema.dto;

import lombok.Data;

/**
 * F14 电影共现统计条目（DOC-003 §3.5 / DOC-002 §6.3）：
 * 候选电影与当前用户已看电影的 PAID 订单共现次数。
 */
@Data
public class MovieCooccurrence {

    private Long movieId;

    /** 共现次数：看过"我"已看电影的其他用户的 PAID 订单中，该电影订单数 */
    private Long coCount;
}
