#!/usr/bin/env bash
set -euo pipefail

NAMESPACE="logging-homework"
MONITORING_NAMESPACE="monitoring"

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"

cd "${REPO_ROOT}"

"${SCRIPT_DIR}/deploy-task-2.sh"

if command -v kubectl >/dev/null 2>&1; then
  KUBECTL=(kubectl)
else
  KUBECTL=(minikube kubectl --)
fi

echo "Applying Prometheus monitoring manifests"
"${KUBECTL[@]}" apply -f k8s/monitoring/00-namespace.yaml
"${KUBECTL[@]}" apply -f k8s/monitoring/01-rbac.yaml
"${KUBECTL[@]}" apply -f k8s/monitoring/02-configmap.yaml
"${KUBECTL[@]}" apply -f k8s/monitoring/03-deployment.yaml
"${KUBECTL[@]}" apply -f k8s/monitoring/04-service.yaml
"${KUBECTL[@]}" -n "${MONITORING_NAMESPACE}" rollout restart deployment/prometheus

echo "Waiting for Prometheus"
"${KUBECTL[@]}" -n "${MONITORING_NAMESPACE}" rollout status deployment/prometheus --timeout=300s

cat <<EOF

Task 3 deployment finished.

Check app metrics through Istio Gateway:
  ${KUBECTL[*]} -n istio-system port-forward svc/istio-ingressgateway 8081:80
  curl http://localhost:8081/metrics

Generate app metrics through the internal Service:
  ${KUBECTL[*]} -n ${NAMESPACE} exec deploy/custom-log-app -c custom-log-app -- python -c 'import http.client, json; conn=http.client.HTTPConnection("custom-log-app-service", 80, timeout=5); conn.request("POST", "/log", body=json.dumps({"message":"metrics-ok"}), headers={"Content-Type":"application/json"}); res=conn.getresponse(); print(res.status, res.read().decode())'
  ${KUBECTL[*]} -n ${NAMESPACE} exec deploy/custom-log-app -c custom-log-app -- python -c 'import http.client, json; conn=http.client.HTTPConnection("custom-log-app-service", 80, timeout=5); conn.request("POST", "/log", body=json.dumps({"message":""}), headers={"Content-Type":"application/json"}); res=conn.getresponse(); print(res.status, res.read().decode())'

Open Prometheus:
  ${KUBECTL[*]} -n ${MONITORING_NAMESPACE} port-forward svc/prometheus 9090:9090

Prometheus queries:
  http://localhost:9090/targets
  http://localhost:9090/api/v1/query?query=up
  http://localhost:9090/api/v1/query?query=app_log_requests_total
  http://localhost:9090/api/v1/query?query=app_log_request_average_seconds
  http://localhost:9090/api/v1/query?query=istio_requests_total
  http://localhost:9090/api/v1/query?query=istio_request_duration_milliseconds
EOF
