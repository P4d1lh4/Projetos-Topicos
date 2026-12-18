package com.example.taskmanager.controller;

import com.example.taskmanager.model.Task;
import com.example.taskmanager.repository.TaskRepository;
import org.junit.jupiter.api.Test;
import org.mockito.ArgumentCaptor;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.autoconfigure.web.servlet.WebMvcTest;
import org.springframework.boot.test.mock.mockito.MockBean;
import org.springframework.http.MediaType;
import org.springframework.test.web.servlet.MockMvc;

import java.util.List;
import java.util.Optional;

import static org.assertj.core.api.Assertions.assertThat;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.never;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.delete;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.put;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

@WebMvcTest(TaskController.class)
class TaskControllerTest {

    @Autowired
    private MockMvc mockMvc;

    @MockBean
    private TaskRepository taskRepository;

    @Test
    void listReturnsAllTasks() throws Exception {
        when(taskRepository.findAll()).thenReturn(List.of(
                task(1L, "Comprar cafe", "moido, 500g", false),
                task(2L, "Estudar Docker", "compose + volumes", true)));

        mockMvc.perform(get("/api/tasks"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.length()").value(2))
                .andExpect(jsonPath("$[0].id").value(1))
                .andExpect(jsonPath("$[0].titulo").value("Comprar cafe"))
                .andExpect(jsonPath("$[0].descricao").value("moido, 500g"))
                .andExpect(jsonPath("$[0].concluida").value(false))
                .andExpect(jsonPath("$[1].id").value(2))
                .andExpect(jsonPath("$[1].titulo").value("Estudar Docker"))
                .andExpect(jsonPath("$[1].descricao").value("compose + volumes"))
                .andExpect(jsonPath("$[1].concluida").value(true));
    }

    @Test
    void getByIdReturnsTaskWhenFound() throws Exception {
        when(taskRepository.findById(1L))
                .thenReturn(Optional.of(task(1L, "Comprar cafe", "moido, 500g", true)));

        mockMvc.perform(get("/api/tasks/1"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.id").value(1))
                .andExpect(jsonPath("$.titulo").value("Comprar cafe"))
                .andExpect(jsonPath("$.descricao").value("moido, 500g"))
                .andExpect(jsonPath("$.concluida").value(true));
    }

    @Test
    void getByIdReturnsNotFoundWhenMissing() throws Exception {
        when(taskRepository.findById(99L)).thenReturn(Optional.empty());

        mockMvc.perform(get("/api/tasks/99"))
                .andExpect(status().isNotFound());
    }

    @Test
    void createIgnoresClientSuppliedIdAndReturnsSavedTask() throws Exception {
        // A fresh instance, so the captor still sees the entity exactly as the controller passed it.
        when(taskRepository.save(any(Task.class))).thenAnswer(invocation -> {
            Task toSave = invocation.getArgument(0);
            return task(42L, toSave.getTitulo(), toSave.getDescricao(), toSave.isConcluida());
        });

        mockMvc.perform(post("/api/tasks")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("""
                                {"id": 99, "titulo": "Comprar cafe", "descricao": "moido, 500g", "concluida": true}
                                """))
                .andExpect(status().isCreated())
                .andExpect(jsonPath("$.id").value(42))
                .andExpect(jsonPath("$.titulo").value("Comprar cafe"))
                .andExpect(jsonPath("$.descricao").value("moido, 500g"))
                .andExpect(jsonPath("$.concluida").value(true));

        Task saved = captureSaved();
        assertThat(saved.getId()).isNull();
        assertThat(saved.getTitulo()).isEqualTo("Comprar cafe");
        assertThat(saved.getDescricao()).isEqualTo("moido, 500g");
        assertThat(saved.isConcluida()).isTrue();
    }

    @Test
    void createDefaultsConcluidaToFalseWhenOmitted() throws Exception {
        when(taskRepository.save(any(Task.class))).thenAnswer(invocation -> invocation.getArgument(0));

        mockMvc.perform(post("/api/tasks")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("""
                                {"titulo": "Estudar Docker", "descricao": "compose + volumes"}
                                """))
                .andExpect(status().isCreated())
                .andExpect(jsonPath("$.concluida").value(false));

        assertThat(captureSaved().isConcluida()).isFalse();
    }

    @Test
    void updateOverwritesFieldsAndKeepsPathId() throws Exception {
        when(taskRepository.findById(7L))
                .thenReturn(Optional.of(task(7L, "Titulo antigo", "descricao antiga", false)));
        when(taskRepository.save(any(Task.class))).thenAnswer(invocation -> invocation.getArgument(0));

        mockMvc.perform(put("/api/tasks/7")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("""
                                {"id": 99, "titulo": "Titulo novo", "descricao": "descricao nova", "concluida": true}
                                """))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.id").value(7))
                .andExpect(jsonPath("$.titulo").value("Titulo novo"))
                .andExpect(jsonPath("$.descricao").value("descricao nova"))
                .andExpect(jsonPath("$.concluida").value(true));

        Task saved = captureSaved();
        assertThat(saved.getId()).isEqualTo(7L);
        assertThat(saved.getTitulo()).isEqualTo("Titulo novo");
        assertThat(saved.getDescricao()).isEqualTo("descricao nova");
        assertThat(saved.isConcluida()).isTrue();
    }

    @Test
    void updateReturnsNotFoundAndSavesNothingWhenMissing() throws Exception {
        when(taskRepository.findById(99L)).thenReturn(Optional.empty());

        mockMvc.perform(put("/api/tasks/99")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("""
                                {"titulo": "Titulo novo", "descricao": "descricao nova", "concluida": true}
                                """))
                .andExpect(status().isNotFound());

        verify(taskRepository, never()).save(any(Task.class));
    }

    @Test
    void deleteRemovesTaskWhenFound() throws Exception {
        when(taskRepository.existsById(5L)).thenReturn(true);

        mockMvc.perform(delete("/api/tasks/5"))
                .andExpect(status().isNoContent());

        verify(taskRepository).deleteById(5L);
    }

    @Test
    void deleteReturnsNotFoundAndDeletesNothingWhenMissing() throws Exception {
        when(taskRepository.existsById(99L)).thenReturn(false);

        mockMvc.perform(delete("/api/tasks/99"))
                .andExpect(status().isNotFound());

        verify(taskRepository, never()).deleteById(any());
    }

    private Task captureSaved() {
        ArgumentCaptor<Task> captor = ArgumentCaptor.forClass(Task.class);
        verify(taskRepository).save(captor.capture());
        return captor.getValue();
    }

    private static Task task(Long id, String titulo, String descricao, boolean concluida) {
        Task task = new Task(titulo, descricao, concluida);
        task.setId(id);
        return task;
    }

}
