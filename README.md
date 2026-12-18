# Task Manager - Infraestrutura com Docker Compose

Projeto de demonstracao de uma infraestrutura completa e auto-contida orquestrada
com **Docker Compose**, composta por seis servicos: um balanceador de carga
(**Nginx**), duas instancias identicas de uma API REST em **Spring Boot**
(**app1** e **app2**), um banco **PostgreSQL** com dados persistentes, e uma
stack de observabilidade com **Prometheus** + **Grafana**.

A aplicacao e um gerenciador de tarefas (Task Manager) com CRUD completo em
`/api/tasks` e um endpoint `/instance` que identifica qual instancia respondeu
a requisicao - perfeito para visualizar o balanceamento de carga em acao.

---

## Arquitetura

A infraestrutura roda inteira em uma rede Docker dedicada (`infra-network`,
driver `bridge`). O **Nginx e o unico servico verdadeiramente publico**: ele
publica a porta `8080` em todas as interfaces do host (`0.0.0.0`). O Prometheus
(`9090`) e o Grafana (`3000`) sao publicados **apenas no loopback**
(`127.0.0.1`), ou seja, acessiveis para o operador na propria maquina, mas **nao
expostos na rede publica do host**. O banco de dados e as instancias da
aplicacao **nao publicam nenhuma porta** - so sao acessiveis dentro da rede
interna. Assim atendemos ao requisito "apenas o Nginx deve ter a porta publica"
sem perder o acesso local as UIs de monitoramento.

### Os 6 containers

| Servico      | Imagem                     | Porta (host:container) | Papel |
|--------------|----------------------------|------------------------|-------|
| `nginx`      | `nginx:1.27-alpine`        | `8080:80` (publico, `0.0.0.0`) | Reverse proxy / balanceador de carga (round robin) entre app1 e app2. Unico ponto de entrada publico da aplicacao. |
| `app1`       | `task-manager-app:latest`  | interno (sem porta)    | Instancia 1 da API Spring Boot. `INSTANCE_NAME=app1`. |
| `app2`       | `task-manager-app:latest`  | interno (sem porta)    | Instancia 2 da mesma API. `INSTANCE_NAME=app2`. Reusa a mesma imagem do app1. |
| `postgres`   | `postgres:16-alpine`       | interno (sem porta)    | Banco de dados. Dados persistidos no bind volume `./data/postgres`. |
| `prometheus` | `prom/prometheus:v2.54.1`  | `127.0.0.1:9090:9090` (loopback) | Coleta as metricas dos endpoints `/actuator/prometheus` de app1 e app2. |
| `grafana`    | `grafana/grafana:11.2.0`   | `127.0.0.1:3000:3000` (loopback) | Dashboards. Datasource Prometheus e dashboard ja provisionados. |

### Diagrama

```
                                  Internet / Host
                                        |
                                        |  http://localhost:8080
                                        v
                              +-------------------+
                              |       Nginx       |   (porta publica 8080 -> 80)
                              |  upstream backend |   balanceamento round robin
                              +-------------------+
                                   /          \
                                  /            \
                                 v              v
                         +-----------+    +-----------+
                         |   app1    |    |   app2    |   (Spring Boot, porta 8080 interna)
                         | INSTANCE  |    | INSTANCE  |
                         |  =app1    |    |  =app2    |
                         +-----------+    +-----------+
                                  \            /
                                   \          /
                                    v        v
                              +-------------------+
                              |     PostgreSQL    |   (porta 5432 interna)
                              |  db=taskdb        |   volume ./data/postgres
                              +-------------------+


        Observabilidade (scrape /actuator/prometheus de app1 e app2):

        +-----------+    +-----------+
        |   app1    |    |   app2    |
        +-----------+    +-----------+
              \              /
               \  scrape    /
                v          v
            +-------------------+        +-------------------+
            |    Prometheus     | <----- |      Grafana      |
            |  (porta 9090)     | datasource (porta 3000)   |
            +-------------------+        +-------------------+
```

---

## Fluxo das requisicoes

1. O cliente acessa `http://localhost:8080`. A requisicao chega no **Nginx**.
2. O Nginx encaminha (proxy reverso) para o **upstream `backend`**, que contem
   `app1:8080` e `app2:8080`. Por padrao o algoritmo e **round robin**, entao as
   requisicoes alternam entre as duas instancias.
3. A instancia escolhida (app1 ou app2) processa a requisicao. Em operacoes de
   dados ela conversa com o **PostgreSQL** (`postgres:5432`) usando a URL
   `jdbc:postgresql://postgres:5432/taskdb`.
4. Como ambas as instancias apontam para o **mesmo banco**, os dados sao
   consistentes independentemente de qual app respondeu.
5. Em paralelo, o **Prometheus** faz scrape a cada 15s dos endpoints
   `/actuator/prometheus` de app1 e app2, e o **Grafana** consome o Prometheus
   como datasource para exibir os dashboards.

O endpoint `GET /instance` retorna `{"instance":"app1"}` ou `{"instance":"app2"}`,
provando qual container atendeu a chamada.

---

## Pre-requisitos

- **Docker Desktop** (Windows/macOS) ou **Docker Engine** (Linux) com o plugin
  **Docker Compose v2** (`docker compose`, com espaco - nao o antigo
  `docker-compose`).
- No Windows, para rodar o script `.sh`: **Git Bash** ou **WSL**. Alternativa
  nativa: o script PowerShell `start-infra.ps1`.
- Portas livres no host: **8080**, **9090** e **3000**.
- `curl` para os testes (ja vem no Windows 10/11 e na maioria dos Linux).

---

## Como iniciar

### Opcao 1 - Script Bash (Linux, macOS, Git Bash/WSL no Windows)

```bash
# a partir da raiz do projeto
chmod +x scripts/start-infra.sh
./scripts/start-infra.sh
```

O script funciona de qualquer diretorio (ele faz `cd` para a raiz do projeto
sozinho). Ele verifica se o Docker esta instalado, se o daemon esta ativo, se o
Compose v2 existe, detecta se a stack ja esta no ar e, caso contrario, executa
`docker compose up -d --build`.

### Opcao 2 - Script PowerShell (Windows nativo)

```powershell
# a partir da raiz do projeto
.\scripts\start-infra.ps1
```

> Se aparecer erro de politica de execucao, rode uma vez nesta sessao:
> `Set-ExecutionPolicy -Scope Process -ExecutionPolicy Bypass`

### Opcao 3 - Manual

```bash
docker compose up -d --build
docker compose ps
```

Aguarde os apps ficarem **healthy** (`start_period` de ate 120s no healthcheck)
ate que `app1` e `app2` apareçam como **healthy** em `docker compose ps`.

Acessos:

- Aplicacao : http://localhost:8080
- Prometheus: http://localhost:9090
- Grafana   : http://localhost:3000 (admin / InfraDemo2026)

---

## Testes automatizados

Os testes cobrem o contrato HTTP de `/api/tasks` e `/instance` na camada web,
com **JUnit 5**, **MockMvc** e **Mockito**. O repositorio e simulado, entao nao
precisam do PostgreSQL nem da stack no ar.

Com Maven instalado:

```bash
cd app && mvn test
```

Sem Java instalado, usando a mesma imagem do `Dockerfile`:

```bash
docker run --rm -v "$(pwd)/app":/app -w /app maven:3.9-eclipse-temurin-17 mvn -B test
```

---

## Como testar o balanceamento

Cada chamada a `/instance` e roteada pelo Nginx em round robin, entao a resposta
alterna entre `app1` e `app2`.

### Bash / Git Bash

```bash
for i in $(seq 1 6); do curl -s http://localhost:8080/instance; echo; done
```

Saida esperada (a ordem pode variar, mas deve alternar):

```
{"instance":"app1"}
{"instance":"app2"}
{"instance":"app1"}
{"instance":"app2"}
{"instance":"app1"}
{"instance":"app2"}
```

### PowerShell

```powershell
1..6 | ForEach-Object { (Invoke-RestMethod http://localhost:8080/instance).instance }
```

---

## Como testar a persistencia

Os dados do PostgreSQL ficam no bind volume `./data/postgres`, no host. Por isso,
mesmo destruindo e recriando o container do banco, os dados sobrevivem.

1. Crie algumas tarefas:

   ```bash
   curl -s -X POST http://localhost:8080/api/tasks \
     -H "Content-Type: application/json" \
     -d '{"titulo":"Comprar cafe","descricao":"moido, 500g","concluida":false}'

   curl -s -X POST http://localhost:8080/api/tasks \
     -H "Content-Type: application/json" \
     -d '{"titulo":"Estudar Docker","descricao":"compose + volumes","concluida":false}'
   ```

2. Confirme que estao la:

   ```bash
   curl -s http://localhost:8080/api/tasks
   ```

3. Pare a stack e **remova o container do postgres** (simulando uma falha/recriacao):

   ```bash
   docker compose stop postgres
   docker compose rm -f postgres
   ```

4. Suba tudo de novo:

   ```bash
   docker compose up -d
   ```

5. Aguarde o postgres ficar `healthy` e consulte novamente:

   ```bash
   curl -s http://localhost:8080/api/tasks
   ```

   As tarefas criadas no passo 1 **continuam la** - foram lidas do diretorio
   `./data/postgres` no host, e nao do container destruido.

---

## Como testar o monitoramento

### Prometheus

1. Abra http://localhost:9090/targets - o job **`spring-actuator`** deve listar
   os alvos `app1:8080` e `app2:8080` com estado **UP**.
2. Va em http://localhost:9090/graph e rode consultas (queries):
   - `up` - mostra `1` para cada instancia no ar.
   - `http_server_requests_seconds_count` - contador de requisicoes HTTP por app.
   - `jvm_memory_used_bytes` - memoria usada pela JVM de cada instancia.

### Grafana

1. Acesse http://localhost:3000 e faca login com **admin / InfraDemo2026**
   (a senha do admin e definida por `GF_SECURITY_ADMIN_PASSWORD` no
   `docker-compose.yml`; em producao real, externalize via `.env` / Docker secrets).
2. O datasource **Prometheus** (`http://prometheus:9090`) ja vem
   **provisionado** e marcado como default.
3. Em **Dashboards**, abra o dashboard **Task Manager** (provisionado
   automaticamente a partir de
   `grafana/provisioning/dashboards/task-manager-dashboard.json`). Ele mostra o
   `up` por instancia e series de memoria da JVM / contagem de requisicoes HTTP.

### Recursos consumidos pelos conteineres (`docker stats`)

O Prometheus + Grafana monitoram metricas **da aplicacao** (JVM, requisicoes
HTTP). Para ver o **consumo de recursos no nivel do conteiner** (CPU, memoria,
rede e I/O de disco) de cada um dos seis servicos, use o `docker stats`:

```bash
# Snapshot unico (uma leitura e sai - bom para print/gravacao)
docker stats --no-stream

# Ao vivo, atualizando em tempo real (encerre com Ctrl+C)
docker stats
```

Gere carga antes (ex.: o loop de `curl` da secao de balanceamento) para os
numeros de CPU/rede ficarem mais visiveis.

> **Opcional (monitoramento de recursos dentro do Grafana):** para trazer as
> metricas de recursos dos conteineres para os dashboards, adicione um
> **cAdvisor** (`gcr.io/cadvisor/cadvisor`) como servico, um job de scrape no
> `prometheus.yml` e um painel usando `container_cpu_usage_seconds_total` /
> `container_memory_usage_bytes`. Nao incluimos por padrao porque o cAdvisor tem
> peculiaridades no Docker Desktop/Windows; o `docker stats` cobre o requisito de
> forma confiavel.

---

## Comandos uteis

```bash
# Status dos servicos
docker compose ps

# Logs (todos / de um servico, seguindo em tempo real)
docker compose logs
docker compose logs -f app1
docker compose logs -f nginx

# Reiniciar um servico
docker compose restart app2

# Recriar uma instancia e fazer o nginx re-resolver o IP dela.
# O upstream do nginx resolve o nome (app1/app2) apenas na carga da config; se um
# container for recriado e receber um novo IP, reinicie o nginx para ele voltar a
# alternar entre as duas instancias.
docker compose up -d app1 && docker compose restart nginx

# Consumo de recursos por conteiner (CPU/MEM/NET/IO)
docker stats --no-stream

# Parar tudo (mantem volumes/dados)
docker compose stop

# Derrubar tudo (remove containers e a rede; mantem ./data no host)
docker compose down

# Derrubar e apagar volumes nomeados tambem (NAO apaga bind ./data)
docker compose down -v

# Rebuild forcado da imagem do app
docker compose build --no-cache app1
docker compose up -d

# Ver a imagem unica usada por app1 e app2
docker images task-manager-app

# Escalar nao se aplica aqui (app1/app2 sao servicos fixos), mas para inspecionar:
docker compose exec postgres pg_isready -U taskuser -d taskdb
```

### CRUD completo via curl (/api/tasks)

```bash
# CREATE
curl -s -X POST http://localhost:8080/api/tasks \
  -H "Content-Type: application/json" \
  -d '{"titulo":"Primeira tarefa","descricao":"detalhes aqui","concluida":false}'

# READ (todas)
curl -s http://localhost:8080/api/tasks

# READ (por id)
curl -s http://localhost:8080/api/tasks/1

# UPDATE (titulo/descricao/concluida)
curl -s -X PUT http://localhost:8080/api/tasks/1 \
  -H "Content-Type: application/json" \
  -d '{"titulo":"Primeira tarefa (editada)","descricao":"atualizada","concluida":true}'

# DELETE
curl -s -X DELETE http://localhost:8080/api/tasks/1

# Qual instancia respondeu?
curl -s http://localhost:8080/instance
```

---

## Nota sobre SELinux / Podman (`:Z`)

Em sistemas com **SELinux** ativo (Fedora, RHEL, CentOS) ou ao usar **Podman**,
os bind mounts (`./data/postgres`, `./nginx/nginx.conf`, etc.) podem dar
**"permission denied"**. Nesse caso, adicione a flag `:Z` (rotula o conteudo para
acesso privado do container) ou `:z` (compartilhado) ao final do mount no
`docker-compose.yml`, por exemplo:

```yaml
volumes:
  - ./data/postgres:/var/lib/postgresql/data:Z
  - ./nginx/nginx.conf:/etc/nginx/nginx.conf:ro,Z
```

No Docker Desktop (Windows/macOS) isso **nao** e necessario.
