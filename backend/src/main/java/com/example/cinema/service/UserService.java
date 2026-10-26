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

    /** F2/A1 登录：限制同一用户名与来源地址的连续失败次数 */
    LoginResponse login(String username, String password, String clientIp);

    /** F12 查看当前用户资料 */
    User profile(Long userId);

    /** F12 修改昵称、手机号、邮箱 */
    User updateProfile(Long userId, UpdateProfileRequest request);

    /** 修改密码并递增令牌版本，使改密前签发的令牌失效 */
    void updatePassword(Long userId, UpdatePasswordRequest request);

    /** A7 用户列表（分页） */
    PageResult<AdminUserView> adminList(int page, int size);

    /** A7 启用/封禁；禁止自封禁及封禁最后一个启用管理员 */
    void adminUpdateStatus(Long id, Integer status, Long operatorId);
}
