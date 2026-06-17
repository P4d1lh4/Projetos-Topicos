#!/usr/bin/env bash
#
# start-infra.sh
# Sobe toda a infraestrutura do Task Manager via Docker Compose.
#
# Uso: ./scripts/start-infra.sh
#
set -euo pipefail

# ---------------------------------------------------------------------------
# Cores (desligadas automaticamente se a saida nao for um terminal)
# ---------------------------------------------------------------------------
if [ -t 1 ]; then
  RED=$'\033[0;31m'
  GREEN=$'\033[0;32m'
  YELLOW=$'\033[0;33m'
  BLUE=$'\033[0;34m'
  BOLD=$'\033[1m'
  RESET=$'\033[0m'
else
  RED=''; GREEN=''; YELLOW=''; BLUE=''; BOLD=''; RESET=''
fi

info()  { echo "${BLUE}==>${RESET} ${1}"; }
ok()    { echo "${GREEN}OK :${RESET} ${1}"; }
warn()  { echo "${YELLOW}!! :${RESET} ${1}"; }
err()   { echo "${RED}ERRO:${RESET} ${1}" >&2; }

# ---------------------------------------------------------------------------
# Trap: qualquer erro nao tratado cai aqui com uma mensagem amigavel
# ---------------------------------------------------------------------------
on_error() {
  local exit_code=$?
  local line=${1:-?}
  err "Algo falhou (linha ${line}, codigo ${exit_code})."
  err "Verifique a saida acima. Dica: rode 'docker compose logs' para detalhes."
  exit "${exit_code}"
}
trap 'on_error ${LINENO}' ERR

# ---------------------------------------------------------------------------
# (a) Ir para a raiz do projeto, funcione de onde for chamado
# ---------------------------------------------------------------------------
cd "$(dirname "$0")/.."
PROJECT_ROOT="$(pwd)"
info "Raiz do projeto: ${BOLD}${PROJECT_ROOT}${RESET}"

# ---------------------------------------------------------------------------
# (b) Docker instalado?
# ---------------------------------------------------------------------------
if ! command -v docker >/dev/null 2>&1; then
  err "Docker nao encontrado no PATH."
  err "Instale o Docker Desktop: https://www.docker.com/products/docker-desktop/"
  exit 1
fi
ok "Docker encontrado: $(docker --version)"

# ---------------------------------------------------------------------------
# (c) Daemon do Docker rodando?
# ---------------------------------------------------------------------------
if ! docker info >/dev/null 2>&1; then
  err "O daemon do Docker nao esta respondendo."
  err "Abra o ${BOLD}Docker Desktop${RESET} e aguarde ele iniciar (icone da baleia estavel)."
  exit 1
fi
ok "Daemon do Docker esta ativo."

# ---------------------------------------------------------------------------
# (d) Docker Compose v2 disponivel?
# ---------------------------------------------------------------------------
if ! docker compose version >/dev/null 2>&1; then
  err "Docker Compose v2 nao esta disponivel ('docker compose')."
  err "Atualize o Docker Desktop ou instale o plugin docker-compose-plugin."
  err "Obs.: este script NAO usa o antigo 'docker-compose' (v1)."
  exit 1
fi
ok "Docker Compose disponivel: $(docker compose version | head -n 1)"

# ---------------------------------------------------------------------------
# (e) Ja esta no ar?
# ---------------------------------------------------------------------------
RUNNING="$(docker compose ps --services --filter status=running 2>/dev/null || true)"
if [ -n "${RUNNING}" ]; then
  warn "A infraestrutura JA esta em execucao. Servicos ativos:"
  echo "${RUNNING}" | sed 's/^/    - /'
  echo
  info "Status atual:"
  docker compose ps
  echo
  info "Para reiniciar do zero: 'docker compose down' e rode este script de novo."
  exit 0
fi

# ---------------------------------------------------------------------------
# (f) Subir tudo (build + up)
# ---------------------------------------------------------------------------
info "Subindo a infraestrutura (build + up -d). Na primeira vez o build do app pode demorar..."
docker compose up -d --build
ok "Containers iniciados."

# ---------------------------------------------------------------------------
# (g) Status
# ---------------------------------------------------------------------------
echo
info "Status dos servicos:"
docker compose ps

# ---------------------------------------------------------------------------
# (h) URLs de acesso + teste de balanceamento
# ---------------------------------------------------------------------------
echo
echo "${BOLD}=======================================================${RESET}"
echo "${GREEN}${BOLD} Infraestrutura no ar!${RESET}"
echo "${BOLD}=======================================================${RESET}"
echo "  ${BOLD}Aplicacao :${RESET} http://localhost:8080"
echo "  ${BOLD}Prometheus:${RESET} http://localhost:9090"
echo "  ${BOLD}Grafana   :${RESET} http://localhost:3000   (admin / InfraDemo2026)"
echo
echo "  Teste de balanceamento de carga (alterna app1/app2):"
echo "    ${YELLOW}curl http://localhost:8080/instance${RESET}"
echo "    ${YELLOW}for i in \$(seq 1 6); do curl -s http://localhost:8080/instance; echo; done${RESET}"
echo
echo "  Consumo de recursos por conteiner:"
echo "    ${YELLOW}docker stats --no-stream${RESET}"
echo "${BOLD}=======================================================${RESET}"
echo
warn "Os apps tem start_period de ate 120s no healthcheck. Aguarde ficarem 'healthy' antes de testar."
