package com.example.cinema.service.impl;

import com.baomidou.mybatisplus.core.conditions.query.LambdaQueryWrapper;
import com.baomidou.mybatisplus.core.conditions.update.UpdateWrapper;
import com.baomidou.mybatisplus.extension.plugins.pagination.Page;
import com.example.cinema.common.BizException;
import com.example.cinema.common.PageResult;
import com.example.cinema.dto.AdminUserView;
import com.example.cinema.dto.LoginResponse;
import com.example.cinema.dto.RegisterRequest;
import com.example.cinema.dto.UpdatePasswordRequest;
import com.example.cinema.dto.UpdateProfileRequest;
import com.example.cinema.entity.User;
import com.example.cinema.mapper.UserMapper;
import com.example.cinema.service.UserService;
import com.example.cinema.utils.JwtUtils;
import lombok.RequiredArgsConstructor;
import org.springframework.security.crypto.bcrypt.BCryptPasswordEncoder;
import org.springframework.stereotype.Service;

import java.util.List;
import java.util.stream.Collectors;

@Service
@RequiredArgsConstructor
public class UserServiceImpl implements UserService {

    private final UserMapper userMapper;
    private final JwtUtils jwtUtils;
    private final BCryptPasswordEncoder passwordEncoder = new BCryptPasswordEncoder();

    @Override
    public void register(RegisterRequest request) {
        Long count = userMapper.selectCount(
                new LambdaQueryWrapper<User>().eq(User::getUsername, request.getUsername()));
        if (count != null && count > 0) {
            throw BizException.of(409, "用户名已存在");
        }
        User user = new User();
        user.setUsername(request.getUsername());
        user.setPassword(passwordEncoder.encode(request.getPassword()));
        // 注册接口无昵称入参（DOC-003 §3.1），默认以用户名作为昵称
        user.setNickname(request.getUsername());
        user.setPhone(request.getPhone());
        user.setEmail(request.getEmail());
        user.setRole("USER");
        user.setStatus(1);
        // 并发重名由 username 唯一索引兜底：DuplicateKeyException 由全局异常处理转为 409
        userMapper.insert(user);
    }

    @Override
    public LoginResponse login(String username, String password) {
        User user = userMapper.selectOne(
                new LambdaQueryWrapper<User>().eq(User::getUsername, username));
        if (user == null || !passwordEncoder.matches(password, user.getPassword())) {
            throw BizException.of(401, "用户名或密码错误");
        }
        if (user.getStatus() == null || user.getStatus() != 1) {
            throw BizException.of(401, "账号已被封禁");
        }
        String token = jwtUtils.generate(user.getId(), user.getUsername(), user.getRole());
        return new LoginResponse(token,
                new LoginResponse.UserInfo(user.getId(), user.getUsername(), user.getRole(), user.getNickname()));
    }

    @Override
    public User profile(Long userId) {
        return hidePassword(requireUser(userId));
    }

    @Override
    public User updateProfile(Long userId, UpdateProfileRequest request) {
        requireUser(userId);
        userMapper.update(null, new UpdateWrapper<User>()
                .eq("id", userId)
                .set("nickname", request.getNickname())
                .set("phone", request.getPhone())
                .set("email", request.getEmail()));
        return hidePassword(userMapper.selectById(userId));
    }

    @Override
    public void updatePassword(Long userId, UpdatePasswordRequest request) {
        User user = requireUser(userId);
        if (!passwordEncoder.matches(request.getOldPassword(), user.getPassword())) {
            throw BizException.of(400, "原密码错误");
        }
        User update = new User();
        update.setId(userId);
        update.setPassword(passwordEncoder.encode(request.getNewPassword()));
        userMapper.updateById(update);
    }

    @Override
    public PageResult<AdminUserView> adminList(int page, int size) {
        Page<User> mpPage = userMapper.selectPage(new Page<>(page, size),
                new LambdaQueryWrapper<User>().orderByAsc(User::getId));
        PageResult<AdminUserView> result = new PageResult<>();
        result.setPage(mpPage.getCurrent());
        result.setSize(mpPage.getSize());
        result.setTotal(mpPage.getTotal());
        List<AdminUserView> views = mpPage.getRecords().stream().map(u -> {
            AdminUserView view = new AdminUserView();
            view.setId(u.getId());
            view.setUsername(u.getUsername());
            view.setNickname(u.getNickname());
            view.setPhone(u.getPhone());
            view.setRole(u.getRole());
            view.setStatus(u.getStatus());
            view.setCreateTime(u.getCreateTime());
            return view;
        }).collect(Collectors.toList());
        result.setRecords(views);
        return result;
    }

    @Override
    public void adminUpdateStatus(Long id, Integer status) {
        User user = userMapper.selectById(id);
        if (user == null) {
            throw BizException.of(404, "用户不存在");
        }
        if (status == null || (status != 0 && status != 1)) {
            throw BizException.of(400, "状态只能为 1（启用）或 0（封禁）");
        }
        int rows = userMapper.update(null, new UpdateWrapper<User>()
                .eq("id", id)
                .set("status", status));
        if (rows != 1) {
            throw BizException.of(409, "用户状态已变化，请刷新后重试");
        }
    }

    private User requireUser(Long userId) {
        User user = userMapper.selectById(userId);
        if (user == null) {
            throw BizException.of(404, "用户不存在");
        }
        return user;
    }

    /** 响应对外隐藏密码散列 */
    private User hidePassword(User user) {
        user.setPassword(null);
        return user;
    }
}
