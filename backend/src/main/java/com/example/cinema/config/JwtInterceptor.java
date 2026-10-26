package com.example.cinema.config;

import com.example.cinema.common.BizException;
import com.example.cinema.common.UserContext;
import com.example.cinema.entity.User;
import com.example.cinema.mapper.UserMapper;
import com.example.cinema.utils.JwtUtils;
import io.jsonwebtoken.Claims;
import jakarta.servlet.http.HttpServletRequest;
import jakarta.servlet.http.HttpServletResponse;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Component;
import org.springframework.web.servlet.HandlerInterceptor;

/**
 * JWT 拦截器（DOC-002 §4 / DOC-003 §1、§4.6）：
 * 1. 校验 Authorization: Bearer <token>，解析用户身份；
 * 2. 实时查询用户状态与令牌版本，封禁或改密后立即拒绝旧令牌（401）；
 * 3. /api/admin/** 要求 ADMIN 角色，否则 403。
 */
@Component
@RequiredArgsConstructor
public class JwtInterceptor implements HandlerInterceptor {

    public static final String ADMIN_PREFIX = "/api/admin/";

    private final JwtUtils jwtUtils;
    private final UserMapper userMapper;

    @Override
    public boolean preHandle(HttpServletRequest request, HttpServletResponse response, Object handler) {
        String header = request.getHeader("Authorization");
        if (header == null || !header.startsWith("Bearer ")) {
            throw BizException.of(401, "未登录或令牌缺失");
        }
        Claims claims = jwtUtils.parse(header.substring(7));
        if (claims == null) {
            throw BizException.of(401, "令牌无效或已过期");
        }
        Long userId = Long.valueOf(claims.getSubject());
        User user = userMapper.selectById(userId);
        if (user == null) {
            throw BizException.of(401, "用户不存在");
        }
        if (user.getStatus() == null || user.getStatus() != 1) {
            throw BizException.of(401, "账号已被封禁");
        }
        Object tokenVersion = claims.get("tv");
        if (!(tokenVersion instanceof Number version)
                || user.getTokenVersion() == null
                || version.longValue() != user.getTokenVersion()) {
            throw BizException.of(401, "令牌已失效，请重新登录");
        }
        String path = request.getRequestURI();
        if (path.startsWith(ADMIN_PREFIX) && !"ADMIN".equals(user.getRole())) {
            throw BizException.of(403, "无权限访问");
        }
        UserContext.set(user);
        return true;
    }

    @Override
    public void afterCompletion(HttpServletRequest request, HttpServletResponse response, Object handler, Exception ex) {
        UserContext.clear();
    }
}
