#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
make_demo_video.py
Gera um screencast MP4 (visual, sem audio) que reproduz a sessao de terminal da
demonstracao da infraestrutura. Inclui uma FAIXA DE TITULO fixa no topo descrevendo
o passo atual. Saidas reais capturadas em DEMONSTRACAO.md.

Saida: video/demo-visual.mp4   (1920x1080)
Uso:   python scripts/make_demo_video.py
"""
import os
import numpy as np
from PIL import Image, ImageDraw, ImageFont
import imageio.v2 as imageio

# --------------------------------------------------------------------------
# Resolucao / ritmo
# --------------------------------------------------------------------------
W, H = 1920, 1080
FPS = 15
PACE = 1.7                     # >1 = mais lento (mais tempo para ler)

# Layout
WBAR_H = 42                    # barra de janela (titulo do app)
BAND_H = 104                   # faixa de titulo do passo atual
PAD_X = 46
CONTENT_TOP = WBAR_H + BAND_H + 20
FS = 26
LH = 38
MAXROWS = (H - CONTENT_TOP - 30) // LH

# Cores
BG = (13, 14, 17)
BAR = (24, 26, 32)
BAND_BG = (20, 28, 34)
WHITE = (238, 238, 238)
GRAY = (190, 196, 203)
GREEN = (74, 222, 128)
BLUE = (96, 180, 250)
CYAN = (45, 212, 230)
YELLOW = (245, 202, 70)
DIM = (124, 128, 140)
RED = (231, 90, 76)
ORANGE = (243, 156, 76)

FONT_DIR = "C:/Windows/Fonts/"
FONT = ImageFont.truetype(FONT_DIR + "consola.ttf", FS)
FONTB = ImageFont.truetype(FONT_DIR + "consolab.ttf", FS)
FONT_TITLE = ImageFont.truetype(FONT_DIR + "consolab.ttf", 32)
FONT_DESC = ImageFont.truetype(FONT_DIR + "consola.ttf", 23)
FONT_BAR = ImageFont.truetype(FONT_DIR + "consolab.ttf", 20)
FONT_BIG = ImageFont.truetype(FONT_DIR + "consolab.ttf", 60)
FONT_MED = ImageFont.truetype(FONT_DIR + "consola.ttf", 34)

PROMPT = [("guilherme@infra", GREEN), (":", GRAY), ("~/projeto-infra", BLUE), ("$ ", GRAY)]

buffer = []
g_title = ""
g_desc = ""
_app = "Task Manager - Infraestrutura Docker Compose"

os.makedirs("video", exist_ok=True)
OUT = "video/demo-visual.mp4"
writer = imageio.get_writer(OUT, fps=FPS, codec="libx264", quality=9,
                            macro_block_size=None, pixelformat="yuv420p")


def secs(s):
    return max(1, int(round(s * PACE * FPS)))


def _bars(d):
    # barra de janela
    d.rectangle([0, 0, W, WBAR_H], fill=BAR)
    for i, c in enumerate([(255, 95, 86), (255, 189, 46), (39, 201, 63)]):
        d.ellipse([20 + i * 26, 14, 36 + i * 26, 30], fill=c)
    tw = d.textlength(_app, font=FONT_BAR)
    d.text(((W - tw) / 2, 10), _app, font=FONT_BAR, fill=DIM)
    # faixa de titulo do passo
    y0 = WBAR_H
    y1 = WBAR_H + BAND_H
    d.rectangle([0, y0, W, y1], fill=BAND_BG)
    d.rectangle([0, y1 - 3, W, y1], fill=CYAN)
    if g_title:
        d.text((PAD_X, y0 + 22), g_title, font=FONT_TITLE, fill=CYAN)
    if g_desc:
        d.text((PAD_X, y0 + 64), g_desc, font=FONT_DESC, fill=GRAY)


def render():
    img = Image.new("RGB", (W, H), BG)
    d = ImageDraw.Draw(img)
    _bars(d)
    y = CONTENT_TOP
    for line in buffer[-MAXROWS:]:
        x = PAD_X
        for span in line:
            text = span[0]
            color = span[1]
            bold = span[2] if len(span) > 2 else False
            f = FONTB if bold else FONT
            d.text((x, y), text, font=f, fill=color)
            x += d.textlength(text, font=f)
        y += LH
    return np.asarray(img)


def emit(n):
    arr = render()
    for _ in range(int(n)):
        writer.append_data(arr)


def type_cmd(cmd, speed=2, pause=0.5):
    buffer.append(list(PROMPT))
    line = buffer[-1]
    i = 0
    while i < len(cmd):
        chunk = cmd[i:i + speed]
        if line and line[-1][1] == WHITE:
            line[-1] = (line[-1][0] + chunk, WHITE)
        else:
            line.append((chunk, WHITE))
        i += speed
        writer.append_data(render())          # 1 frame por trecho digitado
    emit(secs(pause))


def out(text, color=GRAY, bold=False, hold=0.18):
    buffer.append([(text, color, bold)])
    emit(secs(hold))


def blank(hold=0.08):
    buffer.append([])
    emit(secs(hold))


def comment(text, hold=0.7):
    out(text, DIM, hold=hold)


def hold_screen(s):
    emit(secs(s))


def section(title, desc, hold=1.4):
    global g_title, g_desc
    buffer.clear()
    g_title = title
    g_desc = desc
    emit(secs(hold))


def card(lines, hold=3.2):
    global g_title, g_desc
    g_title = ""
    g_desc = ""
    img = Image.new("RGB", (W, H), BG)
    d = ImageDraw.Draw(img)
    _bars(d)
    block_h = len(lines) * 78
    y = (H - block_h) // 2 + 30
    for txt, col, fnt in lines:
        f = {"big": FONT_BIG, "med": FONT_MED}.get(fnt, FONT_MED)
        tw = d.textlength(txt, font=f)
        d.text(((W - tw) / 2, y), txt, font=f, fill=col)
        y += 78
    arr = np.asarray(img)
    for _ in range(secs(hold)):
        writer.append_data(arr)


# ==========================================================================
# CONTEUDO
# ==========================================================================

card([
    ("Task Manager", WHITE, "big"),
    ("Infraestrutura com Docker Compose", CYAN, "med"),
    ("", GRAY, "med"),
    ("Nginx (load balancer)  -  app1 / app2  -  PostgreSQL", GRAY, "med"),
    ("Prometheus  +  Grafana", GRAY, "med"),
    ("", GRAY, "med"),
    ("Demonstracao - screencast do terminal", DIM, "med"),
], hold=3.4)

# ---- 1 ----------------------------------------------------------------------
section("PASSO 1  -  Subindo a infraestrutura",
        "O script start-infra.sh valida o Docker e sobe os 6 conteineres com 'docker compose up -d'.")
type_cmd("./scripts/start-infra.sh")
out("==> Raiz do projeto: ~/projeto-infra", GRAY, hold=0.22)
out("OK : Docker encontrado: Docker version 29.4.0", GREEN, hold=0.22)
out("OK : Daemon do Docker esta ativo.", GREEN, hold=0.22)
out("OK : Docker Compose disponivel: v5.1.1", GREEN, hold=0.22)
out("==> Subindo a infraestrutura (build + up -d)...", GRAY, hold=0.4)
out("[+] Building task-manager-app:latest .................. done", GRAY, hold=0.5)
out("[+] Running 7/7  (rede infra-network + 6 conteineres)  Started", GREEN, hold=0.4)
out("OK : Containers iniciados.", GREEN, hold=0.6)
blank()
comment("# aguardando app1 e app2 ficarem 'healthy'...", hold=1.2)
type_cmd("docker compose ps")
out("SERVICE      STATUS                 PORTS", DIM, hold=0.3)
out("nginx        Up (healthy)           0.0.0.0:8080->80/tcp", GREEN, hold=0.2)
out("app1         Up (healthy)           8080/tcp", GREEN, hold=0.2)
out("app2         Up (healthy)           8080/tcp", GREEN, hold=0.2)
out("postgres     Up (healthy)           5432/tcp", GREEN, hold=0.2)
out("prometheus   Up                     127.0.0.1:9090->9090/tcp", GRAY, hold=0.2)
out("grafana      Up                     127.0.0.1:3000->3000/tcp", GRAY, hold=0.2)
hold_screen(3.2)

# ---- 2 ----------------------------------------------------------------------
section("PASSO 2  -  Balanceamento de carga",
        "O nginx alterna as requisicoes entre app1 e app2 (round robin) na porta publica 8080.")
comment("# 6 chamadas em /instance pela porta 8080 do nginx:", hold=0.9)
type_cmd("for i in $(seq 6); do curl -s localhost:8080/instance; done")
for i in range(6):
    col = BLUE if i % 2 == 0 else YELLOW
    inst = "app1" if i % 2 == 0 else "app2"
    out('{"instance":"%s"}' % inst, col, hold=0.4)
hold_screen(3.0)

# ---- 3 ----------------------------------------------------------------------
section("PASSO 3  -  Removendo a instancia app1",
        "Simulando a falha (ou remocao) de um dos conteineres de aplicacao.")
type_cmd("docker compose stop app1 && docker compose rm -f app1")
out("[+] Stopping app1 .... Stopped", GRAY, hold=0.35)
out("[+] Removing app1 .... Removed", ORANGE, hold=0.6)
type_cmd("docker compose ps")
out("SERVICE      STATUS                 PORTS", DIM, hold=0.3)
out("nginx        Up (healthy)           0.0.0.0:8080->80/tcp", GREEN, hold=0.2)
out("app2         Up (healthy)           8080/tcp", GREEN, hold=0.2)
out("postgres     Up (healthy)           5432/tcp", GREEN, hold=0.2)
out("prometheus   Up                     127.0.0.1:9090->9090/tcp", GRAY, hold=0.2)
out("grafana      Up                     127.0.0.1:3000->3000/tcp", GRAY, hold=0.2)
out("             ^ o app1 nao esta mais na lista", DIM, hold=0.4)
hold_screen(3.0)

# ---- 4 ----------------------------------------------------------------------
section("PASSO 4  -  Alta disponibilidade (failover)",
        "Com o app1 fora, o nginx envia tudo para o app2. Depois o app1 volta e a alternancia retorna.")
comment("# com app1 fora, TODAS as respostas vem do app2:", hold=0.9)
type_cmd("for i in $(seq 6); do curl -s localhost:8080/instance; done")
for i in range(6):
    out('{"instance":"app2"}', YELLOW, hold=0.38)
hold_screen(1.6)
blank()
comment("# trazendo o app1 de volta + restart do nginx (re-resolve o IP):", hold=0.9)
type_cmd("docker compose up -d app1 && docker compose restart nginx")
out("[+] Running 1/1  app1  Started", GREEN, hold=0.35)
out("[+] Restarting nginx ... Started", GRAY, hold=0.6)
comment("# volta a alternar app1 / app2:", hold=0.6)
type_cmd("for i in $(seq 6); do curl -s localhost:8080/instance; done")
for i in range(6):
    col = BLUE if i % 2 == 0 else YELLOW
    inst = "app1" if i % 2 == 0 else "app2"
    out('{"instance":"%s"}' % inst, col, hold=0.38)
hold_screen(3.0)

# ---- 5 ----------------------------------------------------------------------
section("PASSO 5  -  Persistencia de dados",
        "As tarefas sobrevivem a destruicao do conteiner do banco (volume no host).")
comment("# cria 2 tarefas via API:", hold=0.7)
type_cmd("curl -sX POST localhost:8080/api/tasks -d '{...Comprar cafe...}'")
out('{"id":1,"titulo":"Comprar cafe","descricao":"moido, 500g","concluida":false}', WHITE, hold=0.5)
type_cmd("curl -sX POST localhost:8080/api/tasks -d '{...Estudar Docker...}'")
out('{"id":2,"titulo":"Estudar Docker","descricao":"compose + volumes","concluida":false}', WHITE, hold=0.6)
comment("# tarefas gravadas:", hold=0.6)
type_cmd("curl -s localhost:8080/api/tasks")
out('[{"id":1,"titulo":"Comprar cafe",...},{"id":2,"titulo":"Estudar Docker",...}]', GRAY, hold=0.8)
blank()
comment("# DESTRUIR e recriar o conteiner do banco:", hold=0.7)
type_cmd("docker compose stop postgres && docker compose rm -f postgres")
out("[+] postgres  Stopped / Removed", ORANGE, hold=0.5)
type_cmd("docker compose up -d postgres")
out("[+] Running 1/1  postgres  Started (healthy)", GREEN, hold=0.6)
comment("# os dados SOBREVIVERAM:", hold=0.6)
type_cmd("curl -s localhost:8080/api/tasks")
out('[{"id":1,"titulo":"Comprar cafe",...},{"id":2,"titulo":"Estudar Docker",...}]', GREEN, bold=True, hold=0.8)
hold_screen(3.4)

# ---- 6 ----------------------------------------------------------------------
section("PASSO 6  -  Monitoramento (Prometheus + Grafana)",
        "O Prometheus coleta as metricas das instancias; o Grafana exibe os dashboards.")
type_cmd("curl -s localhost:9090/api/v1/query?query=up")
out("alvo                 estado", DIM, hold=0.3)
out("app1:8080            up = 1", GREEN, hold=0.3)
out("app2:8080            up = 1", GREEN, hold=0.3)
out("localhost:9090       up = 1", GREEN, hold=0.5)
blank()
type_cmd("curl -su admin:*** localhost:3000/api/search")
out("login admin/InfraDemo2026  ->  HTTP 200", GREEN, hold=0.4)
out('datasource : "Prometheus"  (default)', GRAY, hold=0.3)
out('dashboard  : "Task Manager - Overview"  (provisionado)', GRAY, hold=0.6)
hold_screen(3.2)

# ---- 7 ----------------------------------------------------------------------
section("PASSO 7  -  Recursos por conteiner (docker stats)",
        "Consumo real de CPU, memoria, rede e I/O de cada um dos 6 conteineres.")
type_cmd("docker stats --no-stream")
out("NAME         CPU %   MEM USAGE / LIMIT      NET I/O", DIM, hold=0.35)
out("nginx        0.00%   3.86MiB  / 7.67GiB     11.6kB / 10.7kB", GRAY, hold=0.28)
out("app1         0.17%   308.6MiB / 7.67GiB     34.9kB / 75.1kB", GRAY, hold=0.28)
out("app2         0.25%   328.5MiB / 7.67GiB     42.3kB / 117kB", GRAY, hold=0.28)
out("postgres     1.96%   51.6MiB  / 7.67GiB     21.4kB / 22.3kB", GRAY, hold=0.28)
out("prometheus   0.00%   25.8MiB  / 7.67GiB     142kB  / 6.88kB", GRAY, hold=0.28)
out("grafana      0.09%   59.8MiB  / 7.67GiB     28.1kB / 6.97kB", GRAY, hold=0.28)
hold_screen(3.6)

# ---- fim --------------------------------------------------------------------
card([
    ("Demonstracao concluida", GREEN, "big"),
    ("", GRAY, "med"),
    ("Balanceamento  .  Alta disponibilidade", GRAY, "med"),
    ("Persistencia  .  Monitoramento", GRAY, "med"),
], hold=3.6)

writer.close()
print("OK ->", OUT)
