package com.example.cinema.config;

import com.baomidou.mybatisplus.core.conditions.query.LambdaQueryWrapper;
import com.example.cinema.entity.User;
import com.example.cinema.mapper.UserMapper;
import lombok.RequiredArgsConstructor;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.boot.ApplicationArguments;
import org.springframework.boot.ApplicationRunner;
import org.springframework.security.crypto.bcrypt.BCryptPasswordEncoder;
import org.springframework.stereotype.Component;

@Component
@RequiredArgsConstructor
public class AdminInitializer implements ApplicationRunner {

    private final UserMapper userMapper;
    private final BCryptPasswordEncoder passwordEncoder = new BCryptPasswordEncoder();

    @Value("${cinema.admin.username:admin}")
    private String adminUsername;

    @Value("${cinema.admin.password:}")
    private String adminPassword;

    @Override
    public void run(ApplicationArguments args) {
        Long adminCount = userMapper.selectCount(
                new LambdaQueryWrapper<User>().eq(User::getRole, "ADMIN"));
        if (adminCount != null && adminCount > 0) {
            return;
        }
        if (adminPassword.isEmpty()) {
            return;
        }
        String username = adminUsername.trim();
        if (username.length() < 3 || username.length() > 32) {
            throw new IllegalStateException("CINEMA_ADMIN_USERNAME must contain 3 to 32 characters");
        }
        if (adminPassword.length() < 12 || adminPassword.length() > 64) {
            throw new IllegalStateException("CINEMA_ADMIN_PASSWORD must contain 12 to 64 characters");
        }

        User admin = new User();
        admin.setUsername(username);
        admin.setPassword(passwordEncoder.encode(adminPassword));
        admin.setNickname("管理员");
        admin.setRole("ADMIN");
        admin.setStatus(1);
        admin.setTokenVersion(0L);
        userMapper.insert(admin);
    }
}
