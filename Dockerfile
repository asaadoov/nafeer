# Shared base: dependencies are installed once and cached,
# so later builds work offline as long as requirements don't change.
FROM python:3.12-slim AS base
WORKDIR /app
COPY requirements.txt .
RUN pip install --no-cache-dir -r requirements.txt

# Stage used only by the pipeline's TEST step.
FROM base AS test
COPY requirements-dev.txt .
RUN pip install --no-cache-dir -r requirements-dev.txt
COPY app.py test_app.py ./
RUN pytest -q

# The image that gets deployed.
FROM base AS release
RUN useradd --create-home appuser
COPY app.py .
COPY static ./static
ARG VERSION=dev
ENV APP_VERSION=$VERSION
USER appuser
EXPOSE 8080
CMD ["gunicorn", "--bind", "0.0.0.0:8080", "--workers", "2", "app:app"]
