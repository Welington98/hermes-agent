# Hermes Agent + Bot Desktop (Xfce acessível via VNC/RFB)
#
# A imagem oficial `nousresearch/hermes-agent:v1.0.2-desktop` já traz o código
# e os binários do Bot Desktop (Xfce/Xvnc). Este Dockerfile usa essa base
# versionada, acrescenta o GitHub CLI e valida o stack gráfico no build.
ARG HERMES_BASE=nousresearch/hermes-agent:v1.0.2-desktop
FROM ${HERMES_BASE}

SHELL ["/bin/bash", "-euo", "pipefail", "-c"]

# Chromium via apt (fallback para hosts com user namespaces restritos) não é
# necessário: o Chromium headed já vem fixado em /opt/hermes/tools/chromium-*/
# (PLAYWRIGHT_BROWSERS_PATH) e é o que o launcher usa. Descomente se o pane
# reclamar de "Chrome not found" em ambiente restrito.
# RUN apt-get update && apt-get install -y --no-install-recommends chromium \
#  && rm -rf /var/lib/apt/lists/*

# GitHub CLI (gh) não está nos repositórios padrão do Debian (base trixie),
# então adiciona o repositório oficial do GitHub. x11-utils fornece
# xdpyinfo/xprop e x11-xkb-utils fornece setxkbmap, ausentes na base -desktop.
RUN DEBIAN_FRONTEND=noninteractive apt-get -o Acquire::Retries=3 update \
 && apt-get -o Acquire::Retries=3 install -y --no-install-recommends \
        curl ca-certificates gnupg x11-utils x11-xkb-utils \
 && mkdir -p -m 755 /etc/apt/keyrings \
 && curl -fsSL https://cli.github.com/packages/githubcli-archive-keyring.gpg \
      | gpg --dearmor -o /etc/apt/keyrings/githubcli-archive-keyring.gpg \
 && chmod go+r /etc/apt/keyrings/githubcli-archive-keyring.gpg \
 && echo "deb [arch=$(dpkg --print-architecture) signed-by=/etc/apt/keyrings/githubcli-archive-keyring.gpg] https://cli.github.com/packages stable main" \
      > /etc/apt/sources.list.d/github-cli.list \
 && apt-get -o Acquire::Retries=3 update \
 && apt-get -o Acquire::Retries=3 install -y --no-install-recommends gh \
 && rm -rf /var/lib/apt/lists/*

# Falha o build — e não a primeira abertura do painel Screen — se algum binário
# exigido pelo launcher não existir, e confirma o que o runtime reporta.
RUN set -eu; \
    missing=0; \
    for bin in Xvnc xfwm4 xfce4-panel xfdesktop xfsettingsd dbus-run-session xauth xdpyinfo setxkbmap xprop; do \
        if ! command -v "$bin" >/dev/null 2>&1; then echo "missing binary: $bin" >&2; missing=1; fi; \
    done; \
    [ "$missing" -eq 0 ] || exit 1; \
    "$HERMES_PYTHON" -c 'from tools.bot_desktop import runtime; m = runtime.missing_binaries(); print("bot-desktop missing:", m); raise SystemExit(1 if m else 0)'; \
    echo "bot-desktop display stack OK"

# Nada é iniciado no boot: Xvnc + Xfce sobem sob demanda (painel Screen, tool
# computer_use ou browser headed) como o usuário `hermes`, num socket Unix 0600.
# A detecção é feita pelos binários: tools/bot_desktop/runtime.py -> missing_binaries().
