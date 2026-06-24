#!/usr/bin/env bash
set -euo pipefail

NAMESPACE="logging-homework"
IMAGE_NAME="custom-log-app:task3"

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"

cd "${REPO_ROOT}"

if ! command -v docker >/dev/null 2>&1; then
  echo "docker is required" >&2
  exit 1
fi

if ! command -v minikube >/dev/null 2>&1; then
  echo "minikube is required" >&2
  exit 1
fi

if ! docker ps >/dev/null 2>&1; then
  echo "docker is not available for the current user. Check that 'docker ps' works without sudo." >&2
  exit 1
fi

if ! minikube status >/dev/null 2>&1; then
  minikube start --driver=docker --delete-on-failure
fi

if command -v kubectl >/dev/null 2>&1; then
  KUBECTL=(kubectl)
else
  KUBECTL=(minikube kubectl --)
fi

echo "Building ${IMAGE_NAME} in minikube Docker"
eval "$(minikube docker-env)"
docker build -t "${IMAGE_NAME}" .
eval "$(minikube docker-env -u)"

echo "Applying Kubernetes manifests"
"${KUBECTL[@]}" apply -f k8s/base/00-namespace.yaml
"${KUBECTL[@]}" apply -f k8s/base/01-configmap.yaml
"${KUBECTL[@]}" apply -f k8s/base/02-pod.yaml
"${KUBECTL[@]}" apply -f k8s/base/03-deployment.yaml
"${KUBECTL[@]}" apply -f k8s/base/04-service.yaml
"${KUBECTL[@]}" apply -f k8s/base/05-daemonset.yaml
"${KUBECTL[@]}" apply -f k8s/base/06-cronjob.yaml

echo "Recreating app pods to pick up the new image"
"${KUBECTL[@]}" -n "${NAMESPACE}" delete pod -l app=custom-log-app --ignore-not-found=true
"${KUBECTL[@]}" -n "${NAMESPACE}" delete pod custom-log-app-test-pod --ignore-not-found=true
"${KUBECTL[@]}" apply -f k8s/base/02-pod.yaml

echo "Waiting for workloads"
"${KUBECTL[@]}" -n "${NAMESPACE}" wait --for=condition=Ready pod/custom-log-app-test-pod --timeout=180s
"${KUBECTL[@]}" -n "${NAMESPACE}" rollout status deployment/custom-log-app --timeout=180s
"${KUBECTL[@]}" -n "${NAMESPACE}" rollout status daemonset/log-agent --timeout=180s

cat <<EOF

Deployment finished.

Use these commands to test the API:
  ${KUBECTL[*]} -n ${NAMESPACE} port-forward svc/custom-log-app-service 8080:80

In another terminal:
  curl http://localhost:8080/
  curl http://localhost:8080/status
  curl -X POST http://localhost:8080/log -H 'Content-Type: application/json' -d '{"message":"test"}'
  curl http://localhost:8080/logs

Check log-agent output:
  ${KUBECTL[*]} -n ${NAMESPACE} logs -l app=log-agent --tail=100

Run CronJob manually:
  ${KUBECTL[*]} -n ${NAMESPACE} create job manual-archive-\$(date +%s) --from=cronjob/archive-logs
EOF
