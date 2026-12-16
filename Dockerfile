# torch cu128 휠이 CUDA 런타임을 포함하므로 베이스는 slim 으로 충분하다.
# GPU 드라이버 라이브러리는 NVIDIA Container Toolkit 이 런타임에 주입한다.
FROM python:3.11-slim

COPY --from=ghcr.io/astral-sh/uv:0.13 /uv /usr/local/bin/uv
ENV UV_COMPILE_BYTECODE=1 UV_LINK_MODE=copy UV_PROJECT_ENVIRONMENT=/opt/venv

WORKDIR /srv
COPY pyproject.toml uv.lock ./
RUN uv sync --frozen --no-install-project --no-dev

COPY app/ ./app/
RUN useradd --system --uid 10001 worker
USER worker

ENV PATH="/opt/venv/bin:$PATH" HOME=/tmp
EXPOSE 5000
CMD ["uvicorn", "app.main:app", "--host", "0.0.0.0", "--port", "5000"]
