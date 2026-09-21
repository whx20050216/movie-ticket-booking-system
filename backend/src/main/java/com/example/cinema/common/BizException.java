package com.example.cinema.common;

import lombok.Getter;

/**
 * 业务异常：全局异常处理将其转为统一响应体（DOC-003 §1 错误码约定）
 */
@Getter
public class BizException extends RuntimeException {

    private final int code;

    public BizException(int code, String msg) {
        super(msg);
        this.code = code;
    }

    public static BizException of(int code, String msg) {
        return new BizException(code, msg);
    }
}
