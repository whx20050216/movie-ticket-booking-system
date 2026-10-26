package com.example.cinema.utils;

import io.jsonwebtoken.Claims;
import org.junit.jupiter.api.Test;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertNull;

class JwtUtilsTest {

    private final JwtUtils jwtUtils = new JwtUtils(
            "01234567890123456789012345678901", 2);

    @Test
    void generatesTokenWithVersion() {
        String token = jwtUtils.generate(7L, "user", "USER", 3L);

        Claims claims = jwtUtils.parse(token);
        assertEquals("7", claims.getSubject());
        assertEquals(3, claims.get("tv", Integer.class));
    }

    @Test
    void rejectsInvalidToken() {
        assertNull(jwtUtils.parse("invalid-token"));
    }
}
