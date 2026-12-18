package com.example.taskmanager.controller;

import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.autoconfigure.web.servlet.WebMvcTest;
import org.springframework.test.web.servlet.MockMvc;

import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

@WebMvcTest(controllers = InstanceController.class, properties = "app.instance=app2")
class InstanceControllerTest {

    @Autowired
    private MockMvc mockMvc;

    @Test
    void instanceReportsConfiguredInstanceName() throws Exception {
        mockMvc.perform(get("/instance"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.instance").value("app2"));
    }

}
