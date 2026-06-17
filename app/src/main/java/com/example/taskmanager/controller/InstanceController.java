package com.example.taskmanager.controller;

import org.springframework.beans.factory.annotation.Value;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.RestController;

import java.util.Map;

@RestController
public class InstanceController {

    @Value("${app.instance:unknown}")
    private String instance;

    @GetMapping("/instance")
    public Map<String, String> getInstance() {
        return Map.of("instance", instance);
    }

}
