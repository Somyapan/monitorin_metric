#!/bin/bash

# ================================
# FULL AUTOMATED MONITORING SETUP
# ================================

set -e

WORKDIR="/home/ubuntu/monitoring"
PROMETHEUS_CONFIG="$WORKDIR/prometheus.yml"
NETWORK_NAME="monitoring"

echo "Step 1️⃣: Creating working directory..."
mkdir -p $WORKDIR

# ----------------------------
# Step 2️⃣: Install Docker if missing
# ----------------------------
if ! command -v docker &> /dev/null; then
    echo "Docker not found. Installing Docker..."
    apt update -y
    apt install -y apt-transport-https ca-certificates curl software-properties-common jq
    curl -fsSL https://download.docker.com/linux/ubuntu/gpg | sudo gpg --dearmor -o /usr/share/keyrings/docker-archive-keyring.gpg
    echo "deb [arch=$(dpkg --print-architecture) signed-by=/usr/share/keyrings/docker-archive-keyring.gpg] https://download.docker.com/linux/ubuntu $(lsb_release -cs) stable" | tee /etc/apt/sources.list.d/docker.list > /dev/null
    apt update -y
    apt install -y docker-ce docker-ce-cli containerd.io
    systemctl enable docker
    systemctl start docker
else
    echo "Docker already installed."
fi

# ----------------------------
# Step 3️⃣: Create Docker network
# ----------------------------
if ! docker network ls | grep -q "$NETWORK_NAME"; then
    echo "Step 3️⃣: Creating Docker network '$NETWORK_NAME'..."
    docker network create $NETWORK_NAME
else
    echo "Docker network '$NETWORK_NAME' already exists."
fi

# ----------------------------
# Step 4️⃣: Generate Prometheus config
# ----------------------------
echo "Step 4️⃣: Generating Prometheus configuration..."
cat > "$PROMETHEUS_CONFIG" <<EOL
global:
  scrape_interval: 15s

scrape_configs:
  - job_name: 'prometheus'
    static_configs:
      - targets: ['localhost:9090']

  - job_name: 'node-exporter'
    static_configs:
      - targets: ['node-exporter:9100']
EOL

# ----------------------------
# Step 5️⃣: Pull Docker images
# ----------------------------
echo "Step 5️⃣: Pulling Docker images..."
docker pull prom/prometheus:latest
docker pull quay.io/prometheus/node-exporter:latest
docker pull grafana/grafana:latest

# ----------------------------
# Step 6️⃣: Stop & remove old containers
# ----------------------------
echo "Step 6️⃣: Cleaning old containers..."
for container in prometheus node-exporter grafana; do
    if [ "$(docker ps -aq -f name=$container)" ]; then
        docker stop $container
        docker rm $container
    fi
done

# ----------------------------
# Step 7️⃣: Run Node Exporter
# ----------------------------
echo "Step 7️⃣: Starting Node Exporter..."
docker run -d \
    --name node-exporter \
    --network $NETWORK_NAME \
    -p 9100:9100 \
    quay.io/prometheus/node-exporter:latest

# ----------------------------
# Step 8️⃣: Run Prometheus
# ----------------------------
echo "Step 8️⃣: Starting Prometheus..."
docker run -d \
    --name prometheus \
    --network $NETWORK_NAME \
    -p 9090:9090 \
    -v $PROMETHEUS_CONFIG:/etc/prometheus/prometheus.yml \
    prom/prometheus:latest

# ----------------------------
# Step 9️⃣: Run Grafana
# ----------------------------
echo "Step 9️⃣: Starting Grafana..."
docker run -d \
    --name grafana \
    --network $NETWORK_NAME \
    -p 3000:3000 \
    grafana/grafana:latest

# ----------------------------
# Step 🔟: Wait and verify
# ----------------------------
echo "Step 🔟: Waiting for containers to initialize..."
sleep 20

echo "🔹 Prometheus Targets:"
curl -s http://localhost:9090/api/v1/targets | jq .

echo "🔹 Grafana URL: http://localhost:3000"
echo "Default login: admin/admin"

echo "✅ Monitoring stack setup complete!"

