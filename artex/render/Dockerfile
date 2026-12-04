# ARTEX-Hermes on Render free web service (webhook mode). Build context = repo root.
FROM python:3.12-slim
RUN apt-get update && apt-get install -y --no-install-recommends git curl ca-certificates xz-utils procps \
    && rm -rf /var/lib/apt/lists/* && useradd -m app
USER app
ENV HOME=/home/app PATH=/home/app/.local/bin:$PATH
WORKDIR /home/app/repo
RUN curl -fsSL https://hermes-agent.nousresearch.com/install.sh | bash
COPY --chown=app artex ./artex
CMD ["bash", "artex/render/start.sh"]
