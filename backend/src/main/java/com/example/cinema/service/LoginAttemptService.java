package com.example.cinema.service;

import com.example.cinema.common.BizException;
import org.springframework.stereotype.Component;

import java.util.ArrayDeque;
import java.util.Deque;
import java.util.HashMap;
import java.util.Iterator;
import java.util.Locale;
import java.util.Map;

@Component
public class LoginAttemptService {

    static final int MAX_FAILURES = 5;
    static final long WINDOW_MILLIS = 15 * 60 * 1000L;

    private final Map<String, Attempts> attemptsByKey = new HashMap<>();

    public synchronized void checkAllowed(String username, String clientIp) {
        long now = System.currentTimeMillis();
        purgeExpired(now);
        Attempts attempts = attemptsByKey.get(key(username, clientIp));
        if (attempts != null && attempts.blockedUntil > now) {
            throw tooManyAttempts();
        }
    }

    public synchronized void recordFailure(String username, String clientIp) {
        long now = System.currentTimeMillis();
        String key = key(username, clientIp);
        Attempts attempts = attemptsByKey.computeIfAbsent(key, ignored -> new Attempts());
        if (attempts.blockedUntil > now) {
            throw tooManyAttempts();
        }
        attempts.blockedUntil = 0;
        while (!attempts.failures.isEmpty()
                && now - attempts.failures.peekFirst() >= WINDOW_MILLIS) {
            attempts.failures.removeFirst();
        }
        attempts.failures.addLast(now);
        if (attempts.failures.size() >= MAX_FAILURES) {
            attempts.blockedUntil = now + WINDOW_MILLIS;
            throw tooManyAttempts();
        }
    }

    public synchronized void recordSuccess(String username, String clientIp) {
        attemptsByKey.remove(key(username, clientIp));
    }

    private void purgeExpired(long now) {
        Iterator<Map.Entry<String, Attempts>> iterator = attemptsByKey.entrySet().iterator();
        while (iterator.hasNext()) {
            Attempts attempts = iterator.next().getValue();
            long latest = attempts.failures.isEmpty() ? attempts.blockedUntil : attempts.failures.peekLast();
            if (now - latest >= WINDOW_MILLIS && attempts.blockedUntil <= now) {
                iterator.remove();
            }
        }
    }

    private String key(String username, String clientIp) {
        return username.toLowerCase(Locale.ROOT) + '\0' + clientIp;
    }

    private BizException tooManyAttempts() {
        return BizException.of(429, "登录失败次数过多，请 15 分钟后重试");
    }

    private static class Attempts {
        private final Deque<Long> failures = new ArrayDeque<>();
        private long blockedUntil;
    }
}
