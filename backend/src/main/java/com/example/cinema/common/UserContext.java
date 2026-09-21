package com.example.cinema.common;

import com.example.cinema.entity.User;

/**
 * 当前登录用户上下文：由 JwtInterceptor 填充，请求结束后清除
 */
public final class UserContext {

    private static final ThreadLocal<User> CURRENT = new ThreadLocal<>();

    private UserContext() {
    }

    public static void set(User user) {
        CURRENT.set(user);
    }

    public static User get() {
        return CURRENT.get();
    }

    public static Long getUserId() {
        User user = CURRENT.get();
        return user == null ? null : user.getId();
    }

    public static void clear() {
        CURRENT.remove();
    }
}
