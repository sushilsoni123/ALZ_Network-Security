FROM python:3.12-slim

# Prevent Python from writing .pyc files and buffer stdout/stderr for real-time AKS/ACA log streaming
ENV PYTHONDONTWRITEBYTECODE=1 \
    PYTHONUNBUFFERED=1 \
    PIP_NO_CACHE_DIR=1 \
    PIP_DISABLE_PIP_VERSION_CHECK=1

# Create a dedicated non-root user and group (required by AKS Pod Security Standards & Trivy)
RUN groupadd --gid 10001 mcpuser && \
    useradd --uid 10001 --gid 10001 --shell /sbin/nologin --create-home mcpuser

WORKDIR /app

# Install dependencies as root before dropping privileges
COPY requirements.txt .
RUN pip install --no-cache-dir -r requirements.txt

# Copy application runtime hook and transfer ownership to non-root user
COPY --chown=mcpuser:mcpuser mcp_gateway_server.py .

# Drop root privileges
USER 10001:10001

# FastMCP streamable-http default port
EXPOSE 8000

# Container health check for AKS / Container Apps liveness probes
HEALTHCHECK --interval=30s --timeout=5s --start-period=5s --retries=3 \
    CMD python -c "import urllib.request; urllib.request.urlopen('http://127.0.0', timeout=3)" || exit 1

CMD ["python", "mcp_gateway_server.py"]

