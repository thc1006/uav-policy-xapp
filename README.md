# UAV Policy xApp for O-RAN Near-RT RIC

UAV Resource Allocation Policy xApp implementing path-aware RC policy for O-RAN Near-RT RIC with full RMR support.

## Features

- **Path-Aware Resource Control**: Dynamic PRB allocation based on UAV flight plans and radio conditions
- **Reactive Handover Logic**: Cell selection based on load and signal quality
- **O-RAN SC RMR Integration**: Full E2AP messaging over RMR
- **Dual-Mode Operation**: REST API (development) and RMR (production) modes
- **SDL State Management**: Shared Data Layer integration for decision persistence
- **Kubernetes-Ready**: Complete Helm charts for O-RAN SC deployment

## Architecture

```
UAV Policy xApp
├── REST API Mode (Development)
│   └── HTTP server receiving E2 indications via ns-3 bridge
└── RMR Mode (Production)
    ├── RMR messaging (E2 Indication, Control, Subscription)
    ├── SDL integration
    └── MDC logging
```

## Quick Start

### Prerequisites

- Python 3.8+
- Docker
- Kubernetes cluster with O-RAN SC Near-RT RIC (for production deployment)

### Installation

```bash
# Clone repository
git clone https://github.com/thc1006/uav-policy-xapp.git
cd uav-policy-xapp

# Install dependencies
pip install -e .

# Run in REST API mode (development)
uav-policy-xapp

# Run in RMR mode (production)
uav-policy-xapp-rmr --config config/config-file.json
```

## Development Mode (REST API)

For development and testing with ns-3 simulator:

```bash
# Start xApp server
uav-policy-xapp

# Send test indication
curl -X POST http://localhost:5000/api/v1/e2/indication \
  -H "Content-Type: application/json" \
  -d '{
    "ue_id": "UAV-001",
    "cell_id": 1,
    "measurements": {
      "rsrp_serving_dbm": -85.0,
      "prb_utilization": 0.7
    },
    "ue_context": {
      "position": {"x": 100, "y": 200, "z": 100}
    }
  }'
```

## Production Mode (O-RAN SC RMR)

### Docker Build

```bash
# Build Docker image
docker build -t ghcr.io/thc1006/uav-policy-xapp:0.1.0 .

# Run with RMR (requires RMR infrastructure)
docker run -p 4560:4560 -p 4561:4561 -p 5000:5000 \
  -e RMR_RTG_SVC=service-ricplt-rtmgr-rmr.ricplt:4561 \
  ghcr.io/thc1006/uav-policy-xapp:0.1.0
```

### Kubernetes Deployment

```bash
# Install with Helm
helm install uav-policy-xapp ./helm/uav-policy-xapp \
  --namespace ricxapp \
  --set image.tag=0.1.0

# Check deployment
kubectl get pods -n ricxapp -l app.kubernetes.io/name=uav-policy-xapp

# View logs
kubectl logs -f -n ricxapp -l app.kubernetes.io/name=uav-policy-xapp
```

## O-RAN SC xApp Onboarding

### 1. Build and Push Docker Image

```bash
# Build
docker build -t ghcr.io/thc1006/uav-policy-xapp:0.1.0 .

# Push to registry
docker push ghcr.io/thc1006/uav-policy-xapp:0.1.0
```

### 2. Prepare xApp Descriptor

The xApp descriptor is located at `config/config-file.json` and defines:
- Container configuration
- RMR messaging ports (4560, 4561)
- Message types (RIC_INDICATION, RIC_CONTROL_REQ)
- Policy parameters

### 3. Onboard to xApp Manager

```bash
# Create xApp onboarding request
curl -X POST http://service-ricplt-appmgr-http.ricplt:8080/onboard/api/v1/onboard/download \
  -H "Content-Type: application/json" \
  -d '{
    "config-file.json_url": "https://raw.githubusercontent.com/thc1006/uav-policy-xapp/main/config/config-file.json"
  }'

# Deploy xApp
curl -X POST http://service-ricplt-appmgr-http.ricplt:8080/appmgr/ric/v1/xapps \
  -H "Content-Type: application/json" \
  -d '{
    "xappName": "uav-policy-xapp"
  }'
```

### 4. Verify Deployment

```bash
# Check xApp status
kubectl get pods -n ricxapp | grep uav-policy

# Check RMR routing
kubectl exec -n ricxapp <pod-name> -- cat /opt/ric/config/router.txt

# Test health endpoint
kubectl exec -n ricxapp <pod-name> -- curl http://localhost:5000/health
```

## Configuration

### Policy Parameters

Edit `config/config-file.json` or Helm `values.yaml`:

```json
{
  "policy": {
    "max_history": 1000,
    "overloaded_threshold": 0.8,
    "hysteresis_db": 3.0,
    "min_prb_quota": 5,
    "max_prb_quota": 100
  }
}
```

- **overloaded_threshold**: PRB utilization threshold for triggering handover (default: 0.8)
- **hysteresis_db**: Handover hysteresis in dB (default: 3.0)
- **min_prb_quota**: Minimum PRB allocation (default: 5)
- **max_prb_quota**: Maximum PRB allocation (default: 100)

## Policy Engine

### Path-Aware RC Policy

The policy engine implements:

1. **Reactive Handover**: Triggers handover when:
   - Serving cell PRB utilization > threshold (0.8)
   - Neighbor cell RSRP > serving RSRP + hysteresis (3 dB)

2. **PRB Allocation**: Estimates required PRBs based on:
   - Target bitrate (from service profile)
   - Estimated SINR (from RSRP measurements)
   - Shannon capacity formula

3. **Flight Plan Integration** (optional):
   - Pre-planned cell assignments per path segment
   - Base PRB quotas per segment
   - Slice ID management

## E2 Message Formats

### E2 Indication (from E2 Node)

```json
{
  "uav_id": "uav-001",
  "position": {"x": 100.0, "y": 200.0, "z": 100.0},
  "radio_snapshot": {
    "serving_cell_id": "1",
    "neighbor_cell_ids": ["2", "3"],
    "rsrp_serving": -85.0,
    "rsrp_best_neighbor": -90.0,
    "prb_utilization_serving": 0.7
  }
}
```

### E2 Control (to E2 Node)

```json
{
  "uav_id": "uav-001",
  "target_cell_id": "2",
  "slice_id": "slice-1",
  "prb_quota": 50,
  "reason": "Handover due to overload"
}
```

## Monitoring

### Metrics Endpoint

```bash
# Get xApp statistics
curl http://localhost:5000/stats

# Get recent decisions
curl http://localhost:5000/decisions?limit=10
```

### Logs

```bash
# View xApp logs
kubectl logs -f -n ricxapp <pod-name>

# Filter RMR messages
kubectl logs -n ricxapp <pod-name> | grep -i "rmr\|e2"
```

## Testing

### Unit Tests

```bash
# Run tests
pytest tests/

# With coverage
pytest tests/ --cov=uav_policy --cov-report=html
```

### Integration Testing

See `examples/README.md` for:
- Local RMR testing (test_rmr_local.py)
- Kubernetes deployment testing (deploy_and_test.sh)

## Troubleshooting

### RMR Initialization Fails

```bash
# Check RMR environment variables
kubectl exec -n ricxapp <pod-name> -- env | grep RMR

# Verify routing table
kubectl exec -n ricxapp <pod-name> -- cat $RMR_SEED_RT

# Check RTG service
kubectl get svc -n ricplt | grep rtmgr
```

### SDL Connection Issues

```bash
# Check Redis service
kubectl get svc -n ricplt | grep dbaas

# Test Redis connection
kubectl exec -n ricxapp <pod-name> -- \
  redis-cli -h service-ricplt-dbaas-tcp-cluster-0.ricplt ping
```

### Pod CrashLoopBackOff

```bash
# Check logs
kubectl logs -n ricxapp <pod-name>

# Check events
kubectl describe pod -n ricxapp <pod-name>

# Common causes:
# - Missing config-file.json
# - RMR library not found
# - SDL connection failure
```

## Development

### Project Structure

```
uav-policy-xapp/
├── src/uav_policy/
│   ├── main.py              # REST API entry point
│   ├── rmr_client.py        # RMR xApp implementation
│   ├── server.py            # Flask HTTP server
│   └── policy_engine.py     # Policy logic
├── config/
│   ├── config-file.json     # xApp descriptor
│   └── schema.json          # Config schema
├── helm/uav-policy-xapp/    # Helm chart
├── examples/                # Testing examples
├── tests/                   # Unit tests
├── Dockerfile               # Multi-stage build
└── setup.py                 # Package configuration
```

### Running Locally

```bash
# Install in development mode
pip install -e ".[dev]"

# Run with fake SDL (no Redis required)
uav-policy-xapp-rmr --fake-sdl

# Run tests
pytest tests/ -v
```

## References

- [O-RAN SC Documentation](https://docs.o-ran-sc.org/)
- [RMR User Guide](https://docs.o-ran-sc.org/projects/o-ran-sc-ric-plt-lib-rmr/)
- [xApp Framework](https://docs.o-ran-sc.org/projects/o-ran-sc-ric-plt-xapp-frame-py/)
- [E2 Interface Specifications](https://www.o-ran.org/specifications)

## License

Apache License 2.0

## Support

For issues or questions:
- GitHub Issues: https://github.com/thc1006/uav-policy-xapp/issues
- O-RAN SC Wiki: https://wiki.o-ran-sc.org/
