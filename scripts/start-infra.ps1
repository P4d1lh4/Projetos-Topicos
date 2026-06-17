<#
.SYNOPSIS
    Sobe toda a infraestrutura do Task Manager via Docker Compose (versao Windows / PowerShell).

.DESCRIPTION
    Equivalente PowerShell de start-infra.sh. Faz as mesmas verificacoes:
    Docker instalado, daemon ativo, Compose v2, detecta se ja esta no ar,
    e entao roda 'docker compose up -d --build'.

.EXAMPLE
    .\scripts\start-infra.ps1
#>

# Para em qualquer erro nao tratado
$ErrorActionPreference = 'Stop'

# ---------------------------------------------------------------------------
# Helpers de log coloridos
# ---------------------------------------------------------------------------
function Write-Info { param([string]$Message) Write-Host "==> $Message" -ForegroundColor Cyan }
function Write-Ok   { param([string]$Message) Write-Host "OK : $Message" -ForegroundColor Green }
function Write-Warn { param([string]$Message) Write-Host "!! : $Message" -ForegroundColor Yellow }
function Write-Err  { param([string]$Message) Write-Host "ERRO: $Message" -ForegroundColor Red }

try {
    # -----------------------------------------------------------------------
    # (a) Ir para a raiz do projeto (pasta-pai deste script)
    # -----------------------------------------------------------------------
    $ScriptDir   = Split-Path -Parent $MyInvocation.MyCommand.Path
    $ProjectRoot = Resolve-Path (Join-Path $ScriptDir '..')
    Set-Location $ProjectRoot
    Write-Info "Raiz do projeto: $ProjectRoot"

    # -----------------------------------------------------------------------
    # (b) Docker instalado?
    # -----------------------------------------------------------------------
    if (-not (Get-Command docker -ErrorAction SilentlyContinue)) {
        Write-Err "Docker nao encontrado no PATH."
        Write-Err "Instale o Docker Desktop: https://www.docker.com/products/docker-desktop/"
        exit 1
    }
    Write-Ok ("Docker encontrado: " + (docker --version))

    # -----------------------------------------------------------------------
    # (c) Daemon do Docker rodando?
    # -----------------------------------------------------------------------
    docker info *> $null
    if ($LASTEXITCODE -ne 0) {
        Write-Err "O daemon do Docker nao esta respondendo."
        Write-Err "Abra o Docker Desktop e aguarde ele iniciar (icone da baleia estavel)."
        exit 1
    }
    Write-Ok "Daemon do Docker esta ativo."

    # -----------------------------------------------------------------------
    # (d) Docker Compose v2 disponivel?
    # -----------------------------------------------------------------------
    docker compose version *> $null
    if ($LASTEXITCODE -ne 0) {
        Write-Err "Docker Compose v2 nao esta disponivel ('docker compose')."
        Write-Err "Atualize o Docker Desktop ou instale o plugin docker-compose-plugin."
        exit 1
    }
    Write-Ok ("Docker Compose disponivel: " + ((docker compose version) | Select-Object -First 1))

    # -----------------------------------------------------------------------
    # (e) Ja esta no ar?
    # -----------------------------------------------------------------------
    $running = (docker compose ps --services --filter status=running 2>$null | Where-Object { $_ -ne '' })
    if ($running) {
        Write-Warn "A infraestrutura JA esta em execucao. Servicos ativos:"
        $running | ForEach-Object { Write-Host "    - $_" }
        Write-Host ''
        Write-Info "Status atual:"
        docker compose ps
        Write-Host ''
        Write-Info "Para reiniciar do zero: 'docker compose down' e rode este script de novo."
        exit 0
    }

    # -----------------------------------------------------------------------
    # (f) Subir tudo (build + up)
    # -----------------------------------------------------------------------
    Write-Info "Subindo a infraestrutura (build + up -d). Na primeira vez o build do app pode demorar..."
    docker compose up -d --build
    if ($LASTEXITCODE -ne 0) { throw "Falha ao executar 'docker compose up -d --build'." }
    Write-Ok "Containers iniciados."

    # -----------------------------------------------------------------------
    # (g) Status
    # -----------------------------------------------------------------------
    Write-Host ''
    Write-Info "Status dos servicos:"
    docker compose ps

    # -----------------------------------------------------------------------
    # (h) URLs de acesso + teste de balanceamento
    # -----------------------------------------------------------------------
    Write-Host ''
    Write-Host "=======================================================" -ForegroundColor White
    Write-Host " Infraestrutura no ar!" -ForegroundColor Green
    Write-Host "=======================================================" -ForegroundColor White
    Write-Host "  Aplicacao : http://localhost:8080"
    Write-Host "  Prometheus: http://localhost:9090"
    Write-Host "  Grafana   : http://localhost:3000   (admin / InfraDemo2026)"
    Write-Host ''
    Write-Host "  Teste de balanceamento de carga (alterna app1/app2):"
    Write-Host '    curl http://localhost:8080/instance' -ForegroundColor Yellow
    Write-Host '    1..6 | ForEach-Object { (Invoke-RestMethod http://localhost:8080/instance).instance }' -ForegroundColor Yellow
    Write-Host ''
    Write-Host "  Consumo de recursos por conteiner:"
    Write-Host '    docker stats --no-stream' -ForegroundColor Yellow
    Write-Host "=======================================================" -ForegroundColor White
    Write-Host ''
    Write-Warn "Os apps tem start_period de ate 120s no healthcheck. Aguarde ficarem 'healthy' antes de testar."
}
catch {
    Write-Err $_.Exception.Message
    Write-Err "Dica: rode 'docker compose logs' para ver detalhes."
    exit 1
}
