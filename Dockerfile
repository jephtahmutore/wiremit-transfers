# Three stages: "base" has the app, "test" adds the test tools,
# "runtime" (the last one, the default) is the slim image that serves the API.

FROM python:3.13-slim AS base
ENV PYTHONDONTWRITEBYTECODE=1 \
    PYTHONUNBUFFERED=1 \
    PIP_NO_CACHE_DIR=1 \
    PIP_DISABLE_PIP_VERSION_CHECK=1
WORKDIR /srv
# Copy requirements first: Docker reuses this layer until they change.
COPY requirements.txt .
RUN pip install -r requirements.txt
COPY app ./app


FROM base AS test
COPY requirements-dev.txt .
RUN pip install -r requirements-dev.txt
COPY schema.sql seed.sql queries.sql pytest.ini ./
COPY tests ./tests
CMD ["pytest", "-v"]


FROM base AS runtime
# Don't run as root inside the container.
RUN useradd --create-home --uid 10001 wiremit
USER wiremit
EXPOSE 8000
HEALTHCHECK --interval=10s --timeout=3s --retries=3 \
    CMD python -c "import urllib.request; urllib.request.urlopen('http://localhost:8000/health')"
CMD ["uvicorn", "app.main:app", "--host", "0.0.0.0", "--port", "8000"]
