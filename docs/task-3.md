# Prometheus Homework

Adds Prometheus monitoring for the FastAPI app and Istio/Envoy sidecars.

## Requirements

- Docker available without `sudo`
- minikube running with Docker driver
- `curl`

This task uses a minimal manually configured Prometheus deployment. Helm, ServiceMonitor, and PodMonitor are not required.

## Deploy

```bash
chmod +x deploy.sh scripts/deploy-task-3.sh
./deploy.sh
```

`deploy.sh` runs `scripts/deploy-task-3.sh`, which deploys Task 2 first and then applies the Prometheus monitoring manifests.

## App Metrics

The app exposes Prometheus metrics at `/metrics`.

Start port-forward to the Istio ingress gateway:

```bash
minikube kubectl -- -n istio-system port-forward svc/istio-ingressgateway 8081:80
```

In another terminal:

```bash
curl http://localhost:8081/metrics
```

Expected custom metrics:

- `app_log_requests_total`
- `app_log_requests_success_total`
- `app_log_requests_failure_total`
- `app_log_request_processing_seconds`
- `app_log_request_average_seconds`

## Generate Metrics

Use the internal Service to avoid the intentional Istio failure policy on `POST /log`:

```bash
minikube kubectl -- -n logging-homework exec deploy/custom-log-app -c custom-log-app -- python -c 'import http.client, json; conn=http.client.HTTPConnection("custom-log-app-service", 80, timeout=5); conn.request("POST", "/log", body=json.dumps({"message":"metrics-ok"}), headers={"Content-Type":"application/json"}); res=conn.getresponse(); print(res.status, res.read().decode())'
```

Generate a failed log request:

```bash
minikube kubectl -- -n logging-homework exec deploy/custom-log-app -c custom-log-app -- python -c 'import http.client, json; conn=http.client.HTTPConnection("custom-log-app-service", 80, timeout=5); conn.request("POST", "/log", body=json.dumps({"message":""}), headers={"Content-Type":"application/json"}); res=conn.getresponse(); print(res.status, res.read().decode())'
```

## Prometheus

Start port-forward:

```bash
minikube kubectl -- -n monitoring port-forward svc/prometheus 9090:9090
```

Open:

```text
http://localhost:9090/targets
```

Expected scrape jobs:

- `custom-log-app`
- `istio-envoy`
- `prometheus`

Queries:

```text
up
app_log_requests_total
app_log_request_average_seconds
istio_requests_total
```

## Test Results

Full stack deployment:

![Full stack deployment](../Screenshot%20from%202026-06-19%2018-05-40.png)

Cluster status and workloads:

![Cluster status and workloads](../Screenshot%20from%202026-06-19%2018-10-10.png)

API endpoint checks, logs, and log-agent output:

![API endpoint checks, logs, and log-agent output](../Screenshot%20from%202026-06-19%2018-10-37.png)

Manual CronJob archive run:

![Manual CronJob archive run](../Screenshot%20from%202026-06-19%2018-12-13.png)

Istio Gateway port-forward:

![Istio Gateway port-forward](../Screenshot%20from%202026-06-19%2018-13-03.png)

Istio Gateway route checks, unknown-route 404, POST fault policy, and Istio resources:

![Istio Gateway route checks](../Screenshot%20from%202026-06-19%2018-13-45.png)

Application `/metrics` endpoint and custom app metrics:

![Application metrics endpoint](../Screenshot%20from%202026-06-19%2018-14-58.png)

Successful and failed log requests for metrics generation:

![Metrics generation requests](../Screenshot%20from%202026-06-19%2018-15-31.png)

Prometheus scrape targets:

![Prometheus scrape targets](../Screenshot%20from%202026-06-19%2018-17-26.png)

Prometheus query for app scrape health:

![Prometheus up query for custom-log-app](../Screenshot%20from%202026-06-19%2018-17-59.png)

Prometheus queries for custom app metrics:

![Prometheus app_log_requests_total](../Screenshot%20from%202026-06-19%2018-18-12.png)

![Prometheus app_log_requests_success_total](../Screenshot%20from%202026-06-19%2018-18-21.png)

![Prometheus app_log_requests_failure_total](../Screenshot%20from%202026-06-19%2018-18-28.png)

![Prometheus app_log_request_average_seconds](../Screenshot%20from%202026-06-19%2018-18-35.png)

Prometheus query for Istio Envoy metrics:

![Prometheus istio_requests_total](../Screenshot%20from%202026-06-19%2018-18-47.png)
