#!/usr/bin/env bash
#
# demo.sh
# Executa a DEMONSTRACAO completa da infraestrutura de ponta a ponta:
#   (2) subida com start-infra.sh   (3) balanceamento de carga
#   (4) remocao de uma instancia    (5) failover / alta disponibilidade
#   (6) persistencia de dados       (7) Prometheus   (8) Grafana   (9) docker stats
#
# Uso:
#   bash scripts/demo.sh                 # roda a demo e mostra na tela
#   bash scripts/demo.sh | tee DEMONSTRACAO.md   # roda e salva o registro
#
# Bom para validar o ambiente OU como roteiro automatizado durante a gravacao.
set -uo pipefail
cd "$(dirname "$0")/.."

GRAFANA_USER="admin"
GRAFANA_PASS="InfraDemo2026"

line(){ echo; echo "==================================================================="; echo "  $1"; echo "==================================================================="; }
say(){  echo ">> $1"; }
cmd(){  echo "\$ $*"; }

wait_healthy(){ # $1=container  $2=max_iters(*3s)
  local c="$1" max="${2:-20}" st="n/a"
  for i in $(seq 1 "$max"); do
    st=$(docker inspect -f '{{.State.Health.Status}}' "$c" 2>/dev/null || echo "n/a")
    [ "$st" = "healthy" ] && { echo "   -> $c: healthy"; return 0; }
    sleep 3
  done
  echo "   -> $c: NAO ficou healthy a tempo (status=$st)"; return 1
}

balance(){ # $1=qtd de chamadas
  local n="${1:-6}"
  for i in $(seq 1 "$n"); do
    echo "   req $i -> $(curl -s -m 8 http://localhost:8080/instance)"
  done
}

echo "###################################################################"
echo "#  DEMONSTRACAO - Task Manager / Infraestrutura Docker Compose"
echo "#  Data: $(date)"
echo "###################################################################"

# ---------------------------------------------------------------------------
line "PASSO 2 - Subir a infraestrutura com o script start-infra.sh"
cmd "bash scripts/start-infra.sh"
bash scripts/start-infra.sh
echo
say "Aguardando todas as instancias ficarem 'healthy'..."
wait_healthy projeto-infra-postgres-1 20
wait_healthy projeto-infra-app1-1 30
wait_healthy projeto-infra-app2-1 30
wait_healthy projeto-infra-nginx-1 15
echo
cmd "docker compose ps"
docker compose ps

# ---------------------------------------------------------------------------
line "PASSO 3 - Balanceamento de carga (round robin app1 <-> app2)"
say "6 chamadas em GET /instance pela porta 8080 do nginx (deve alternar):"
balance 6

# ---------------------------------------------------------------------------
line "PASSO 4 - Remover a instancia app1 (simular falha)"
cmd "docker compose stop app1 && docker compose rm -f app1"
docker compose stop app1 >/dev/null 2>&1
docker compose rm -f app1 >/dev/null 2>&1
cmd "docker compose ps"
docker compose ps --format '   {{.Service}}: {{.Status}}'

# ---------------------------------------------------------------------------
line "PASSO 5 - Alta disponibilidade (failover para app2) e retorno do app1"
say "Com app1 fora, todas as respostas devem vir do app2:"
balance 6
echo
say "Trazendo o app1 de volta + restart do nginx (re-resolve o IP do upstream):"
cmd "docker compose up -d app1 && docker compose restart nginx"
docker compose up -d app1 >/dev/null 2>&1
wait_healthy projeto-infra-app1-1 30
docker compose restart nginx >/dev/null 2>&1
sleep 3
say "Apos restaurar, volta a alternar app1/app2:"
balance 6

# ---------------------------------------------------------------------------
line "PASSO 6 - Persistencia de dados (volume sobrevive a destruicao do banco)"
say "Criando 2 tarefas via API:"
cmd "curl -X POST .../api/tasks (x2)"
curl -s -X POST http://localhost:8080/api/tasks -H "Content-Type: application/json" \
  -d '{"titulo":"Comprar cafe","descricao":"moido, 500g","concluida":false}'; echo
curl -s -X POST http://localhost:8080/api/tasks -H "Content-Type: application/json" \
  -d '{"titulo":"Estudar Docker","descricao":"compose + volumes","concluida":false}'; echo
echo
say "Tarefas ANTES de destruir o banco:"
curl -s http://localhost:8080/api/tasks; echo
echo
say "Destruindo e recriando o container do postgres:"
cmd "docker compose stop postgres && docker compose rm -f postgres && docker compose up -d postgres"
docker compose stop postgres >/dev/null 2>&1
docker compose rm -f postgres >/dev/null 2>&1
docker compose up -d postgres >/dev/null 2>&1
wait_healthy projeto-infra-postgres-1 20
sleep 3
say "Tarefas DEPOIS de recriar o banco (devem continuar la = persistencia OK):"
curl -s http://localhost:8080/api/tasks; echo

# ---------------------------------------------------------------------------
line "PASSO 7 - Monitoramento: Prometheus (alvos UP)"
cmd "curl http://localhost:9090/api/v1/query?query=up"
echo "Resultado (1 = alvo no ar):"
curl -s 'http://localhost:9090/api/v1/query?query=up' \
  | tr '}' '\n' | grep -oE '"instance":"[^"]+".*"value":\["?[0-9.]+"?,"?[0-9]"?' \
  | sed -E 's/.*"instance":"([^"]+)".*,"?([0-9])"?$/   \1 -> up=\2/' \
  || curl -s 'http://localhost:9090/api/v1/query?query=up' | tr ',' '\n' | grep -E '"instance"|"value"'

# ---------------------------------------------------------------------------
line "PASSO 8 - Monitoramento: Grafana (datasource + dashboard provisionados)"
echo -n "   login ${GRAFANA_USER}/${GRAFANA_PASS} -> HTTP "
curl -s -o /dev/null -w "%{http_code}\n" -u "${GRAFANA_USER}:${GRAFANA_PASS}" http://localhost:3000/api/org
echo "   datasource:"
curl -s -u "${GRAFANA_USER}:${GRAFANA_PASS}" http://localhost:3000/api/datasources \
  | tr ',' '\n' | grep -E '"name"|"type"|"isDefault"' | sed 's/^/     /'
echo "   dashboard:"
curl -s -u "${GRAFANA_USER}:${GRAFANA_PASS}" "http://localhost:3000/api/search?type=dash-db" \
  | tr ',' '\n' | grep -E '"title"|"uid"' | sed 's/^/     /'

# ---------------------------------------------------------------------------
line "PASSO 9 - Recursos consumidos pelos conteineres (docker stats)"
cmd "docker stats --no-stream"
docker stats --no-stream --format "table {{.Name}}\t{{.CPUPerc}}\t{{.MemUsage}}\t{{.NetIO}}\t{{.BlockIO}}"

# ---------------------------------------------------------------------------
line "FIM DA DEMONSTRACAO"
say "Para derrubar: docker compose down"
say "Antes de entregar/zipar: limpe os dados -> rm -rf data/postgres/* data/grafana/* (mantenha data/grafana/.gitkeep)"
