package com.example.cinema.service;

import com.example.cinema.common.PageResult;
import com.example.cinema.dto.AdminUserView;
import com.example.cinema.dto.LoginResponse;
import com.example.cinema.dto.RegisterRequest;
import com.example.cinema.dto.UpdatePasswordRequest;
import com.example.cinema.dto.UpdateProfileRequest;
import com.example.cinema.entity.User;

public interface UserService {

    /** F1 注册：用户名唯一，密码 BCrypt 加密 */
    void register(RegisterRequest request);

    /** F2/A1 登录：校验密码与账号状态，成功返回 token 与用户信息 */
    LoginResponse login(String username, String password);

    /** F12 查看当前用户资料 */
    User profile(Long userId);

    /** F12 修改昵称、手机号、邮箱 */
    User updateProfile(Long userId, UpdateProfileRequest request);

    /** 修改密码：校验原密码后更新为新密码散列 */
    void updatePassword(Long userId, UpdatePasswordRequest request);

    /** A7 用户列表（分页） */
    PageResult<AdminUserView> adminList(int page, int size);

    /** A7 启用/封禁（status 1/0）；封禁由 JWT 拦截器实时校验 user.status 立即生效（DOC-003 §4.6） */
    void adminUpdateStatus(Long id, Integer status);
}
