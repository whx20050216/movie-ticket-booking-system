package com.example.cinema.service;

import com.example.cinema.common.BizException;
import org.junit.jupiter.api.Test;

import static org.junit.jupiter.api.Assertions.assertDoesNotThrow;
import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertThrows;

class LoginAttemptServiceTest {

    private final LoginAttemptService service = new LoginAttemptService();

    @Test
    void locksAfterFiveFailuresAndSeparatesClientAddresses() {
        for (int i = 0; i < 4; i++) {
            service.recordFailure("User", "127.0.0.1");
        }
        BizException fifth = assertThrows(BizException.class,
                () -> service.recordFailure("user", "127.0.0.1"));

        assertEquals(429, fifth.getCode());
        assertEquals(429, assertThrows(BizException.class,
                () -> service.checkAllowed("USER", "127.0.0.1")).getCode());
        assertDoesNotThrow(() -> service.checkAllowed("user", "127.0.0.2"));
    }

    @Test
    void successResetsFailureCount() {
        for (int i = 0; i < 4; i++) {
            service.recordFailure("user", "127.0.0.1");
        }
        service.recordSuccess("user", "127.0.0.1");

        for (int i = 0; i < 4; i++) {
            service.recordFailure("user", "127.0.0.1");
        }
        assertDoesNotThrow(() -> service.checkAllowed("user", "127.0.0.1"));
    }
}
