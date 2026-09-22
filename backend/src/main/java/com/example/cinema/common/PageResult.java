package com.example.cinema.common;

import com.baomidou.mybatisplus.core.metadata.IPage;
import lombok.Data;

import java.io.Serializable;
import java.util.List;

/**
 * 统一分页结果（DOC-003 §1）：{ records, total, page, size }
 */
@Data
public class PageResult<T> implements Serializable {

    private List<T> records;
    private long total;
    private long page;
    private long size;

    public static <T> PageResult<T> of(IPage<T> mpPage) {
        PageResult<T> result = new PageResult<>();
        result.records = mpPage.getRecords();
        result.total = mpPage.getTotal();
        result.page = mpPage.getCurrent();
        result.size = mpPage.getSize();
        return result;
    }
}
