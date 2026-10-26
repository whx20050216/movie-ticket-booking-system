package com.example.cinema.config;

import lombok.Data;
import org.springframework.boot.context.properties.ConfigurationProperties;

@Data
@ConfigurationProperties(prefix = "cinema.order")
public class OrderProperties {

    private int maxPendingSeats = 6;
    private int maxPendingOrders = 2;
    private int expireBatchSize = 200;
    private int expireMaxPerRun = 1000;
}
