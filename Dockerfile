# Multi-stage build for UAV Policy xApp with O-RAN SC RMR support
#
# Stage 1: Builder - Installs RMR libraries and dependencies
FROM python:3.11-slim as builder

WORKDIR /build

# Install build dependencies and RMR libraries
RUN apt-get update && apt-get install -y --no-install-recommends \
    build-essential \
    wget \
    ca-certificates \
    && rm -rf /var/lib/apt/lists/*

# Download and install O-RAN SC RMR library (from packagecloud)
# RMR is required for O-RAN messaging infrastructure
RUN wget -nv --content-disposition https://packagecloud.io/o-ran-sc/release/packages/debian/stretch/rmr_4.9.4_amd64.deb/download.deb \
    && dpkg -i rmr_4.9.4_amd64.deb \
    && wget -nv --content-disposition https://packagecloud.io/o-ran-sc/release/packages/debian/stretch/rmr-dev_4.9.4_amd64.deb/download.deb \
    && dpkg -i rmr-dev_4.9.4_amd64.deb \
    && rm -f *.deb

# Copy source code
COPY . .

# Install Python packages
RUN pip install --no-cache-dir --user .

# Stage 2: Runtime - Minimal image with RMR support
FROM python:3.11-slim

LABEL maintainer="O-RAN Research Team"
LABEL description="UAV Policy xApp with RMR support for O-RAN Near-RT RIC"
LABEL version="0.1.0"

# Install runtime dependencies for RMR
RUN apt-get update && apt-get install -y --no-install-recommends \
    wget \
    ca-certificates \
    && rm -rf /var/lib/apt/lists/*

# Install RMR runtime library
RUN wget -nv --content-disposition https://packagecloud.io/o-ran-sc/release/packages/debian/stretch/rmr_4.9.4_amd64.deb/download.deb \
    && dpkg -i rmr_4.9.4_amd64.deb \
    && rm -f *.deb

# Create non-root user for security
RUN useradd -m -u 1000 xapp

WORKDIR /app

# Copy Python packages from builder
COPY --from=builder /root/.local /home/xapp/.local

# Copy application code
COPY --chown=xapp:xapp src/uav_policy /app/uav_policy

# Set environment variables
ENV PATH=/home/xapp/.local/bin:$PATH \
    PYTHONUNBUFFERED=1 \
    LOG_LEVEL=INFO \
    SERVER_HOST=0.0.0.0 \
    SERVER_PORT=5000 \
    RMR_RTG_SVC=service-ricplt-rtmgr-rmr.ricplt:4561 \
    RMR_SEED_RT=/opt/ric/config/router.txt

# Create config directory
RUN mkdir -p /opt/ric/config && chown -R xapp:xapp /opt/ric

# Switch to non-root user
USER xapp

# Health check (HTTP endpoint)
HEALTHCHECK --interval=30s --timeout=5s --start-period=10s --retries=3 \
    CMD python3 -c "import urllib.request; urllib.request.urlopen('http://localhost:5000/health')" || exit 1

# Expose ports
# 5000: HTTP API (optional, for debugging)
# 4560: RMR data port
# 4561: RMR route port
EXPOSE 5000 4560 4561

# Run RMR-enabled xApp by default
# Can be overridden for REST API mode: docker run ... uav-policy-xapp
CMD ["uav-policy-xapp-rmr", "--config=/opt/ric/config/config-file.json"]
