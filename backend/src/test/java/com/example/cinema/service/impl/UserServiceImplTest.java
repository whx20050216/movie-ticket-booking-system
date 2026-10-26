package com.example.cinema.service.impl;

import com.baomidou.mybatisplus.core.conditions.update.UpdateWrapper;
import com.example.cinema.common.BizException;
import com.example.cinema.dto.UpdatePasswordRequest;
import com.example.cinema.entity.User;
import com.example.cinema.mapper.UserMapper;
import com.example.cinema.service.LoginAttemptService;
import com.example.cinema.utils.JwtUtils;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.ArgumentCaptor;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;
import org.springframework.security.crypto.bcrypt.BCryptPasswordEncoder;

import java.util.List;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.junit.jupiter.api.Assertions.assertTrue;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.isNull;
import static org.mockito.Mockito.never;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

@ExtendWith(MockitoExtension.class)
class UserServiceImplTest {

    @Mock
    private UserMapper userMapper;
    @Mock
    private JwtUtils jwtUtils;

    private UserServiceImpl service;

    @BeforeEach
    void setUp() {
        service = new UserServiceImpl(userMapper, jwtUtils, new LoginAttemptService());
    }

    @Test
    void passwordUpdateIncrementsTokenVersionInSameUpdate() {
        User user = enabledUser(1L, "USER");
        user.setPassword(new BCryptPasswordEncoder().encode("old-password"));
        when(userMapper.selectByIdForUpdate(1L)).thenReturn(user);
        when(userMapper.update(isNull(), any())).thenReturn(1);
        UpdatePasswordRequest request = new UpdatePasswordRequest();
        request.setOldPassword("old-password");
        request.setNewPassword("new-password");

        service.updatePassword(1L, request);

        ArgumentCaptor<UpdateWrapper<User>> captor = ArgumentCaptor.forClass(UpdateWrapper.class);
        verify(userMapper).update(isNull(), captor.capture());
        assertTrue(captor.getValue().getSqlSet().contains("password="));
        assertTrue(captor.getValue().getSqlSet()
                .contains("token_version = token_version + 1"));
    }

    @Test
    void preventsSelfBan() {
        BizException error = assertThrows(BizException.class,
                () -> service.adminUpdateStatus(1L, 0, 1L));

        assertEquals(409, error.getCode());
        verify(userMapper, never()).selectByIdForUpdate(any());
    }

    @Test
    void preventsBanningLastEnabledAdmin() {
        User admin = enabledUser(1L, "ADMIN");
        when(userMapper.selectByIdForUpdate(1L)).thenReturn(admin);
        when(userMapper.selectEnabledAdminsForUpdate()).thenReturn(List.of(admin));

        BizException error = assertThrows(BizException.class,
                () -> service.adminUpdateStatus(1L, 0, 2L));

        assertEquals(409, error.getCode());
        verify(userMapper, never()).update(any(), any());
    }

    private User enabledUser(Long id, String role) {
        User user = new User();
        user.setId(id);
        user.setRole(role);
        user.setStatus(1);
        user.setTokenVersion(0L);
        return user;
    }
}
