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

wait_for_deployment() {
  local namespace="$1"
  local deployment="$2"
  local timeout="${3:-300}"
  local end=$((SECONDS + timeout))

  until "${KUBECTL[@]}" -n "${namespace}" get "deployment/${deployment}" >/dev/null 2>&1; do
    if [ "${SECONDS}" -ge "${end}" ]; then
      echo "Timed out waiting for deployment/${deployment} in namespace ${namespace}" >&2
      exit 1
    fi
    sleep 5
  done

  "${KUBECTL[@]}" -n "${namespace}" rollout status "deployment/${deployment}" --timeout="${timeout}s"
}

wait_for_crd() {
  local crd="$1"
  local timeout="${2:-300}"
  local end=$((SECONDS + timeout))

  until "${KUBECTL[@]}" get "crd/${crd}" >/dev/null 2>&1; do
    if [ "${SECONDS}" -ge "${end}" ]; then
      echo "Timed out waiting for crd/${crd}" >&2
      exit 1
    fi
    sleep 5
  done

  "${KUBECTL[@]}" wait --for=condition=Established "crd/${crd}" --timeout="${timeout}s"
}

echo "Enabling Istio minikube addons"
minikube addons enable istio-provisioner
minikube addons enable istio

echo "Waiting for Istio control plane"
wait_for_deployment "istio-operator" "istio-operator" 300
wait_for_crd "gateways.networking.istio.io" 300
wait_for_crd "virtualservices.networking.istio.io" 300
wait_for_crd "destinationrules.networking.istio.io" 300
wait_for_deployment "istio-system" "istiod" 300
wait_for_deployment "istio-system" "istio-ingressgateway" 300

echo "Building ${IMAGE_NAME} in minikube Docker"
eval "$(minikube docker-env)"
docker build -t "${IMAGE_NAME}" .
eval "$(minikube docker-env -u)"

echo "Applying base Kubernetes manifests"
"${KUBECTL[@]}" apply -f k8s/base/00-namespace.yaml
"${KUBECTL[@]}" apply -f k8s/base/01-configmap.yaml
"${KUBECTL[@]}" apply -f k8s/base/02-pod.yaml
"${KUBECTL[@]}" apply -f k8s/base/03-deployment.yaml
"${KUBECTL[@]}" apply -f k8s/base/04-service.yaml
"${KUBECTL[@]}" apply -f k8s/base/05-daemonset.yaml
"${KUBECTL[@]}" apply -f k8s/base/06-cronjob.yaml

echo "Enabling automatic Istio sidecar injection"
"${KUBECTL[@]}" label namespace "${NAMESPACE}" istio-injection=enabled --overwrite

echo "Applying Istio traffic manifests"
"${KUBECTL[@]}" apply -f k8s/istio/01-gateway.yaml
"${KUBECTL[@]}" apply -f k8s/istio/02-virtualservice.yaml
"${KUBECTL[@]}" apply -f k8s/istio/03-destinationrule.yaml

echo "Recreating app pods to pick up the new image and Istio sidecars"
"${KUBECTL[@]}" -n "${NAMESPACE}" delete pod -l app=custom-log-app --ignore-not-found=true
"${KUBECTL[@]}" -n "${NAMESPACE}" delete pod custom-log-app-test-pod --ignore-not-found=true
"${KUBECTL[@]}" apply -f k8s/base/02-pod.yaml

echo "Waiting for workloads"
"${KUBECTL[@]}" -n "${NAMESPACE}" wait --for=condition=Ready pod/custom-log-app-test-pod --timeout=180s
"${KUBECTL[@]}" -n "${NAMESPACE}" rollout status deployment/custom-log-app --timeout=300s
"${KUBECTL[@]}" -n "${NAMESPACE}" rollout status daemonset/log-agent --timeout=180s
"${KUBECTL[@]}" -n istio-system rollout status deployment/istio-ingressgateway --timeout=300s

cat <<EOF

Task 2 deployment finished.

Check sidecar injection:
  ${KUBECTL[*]} -n ${NAMESPACE} get pods

Start Istio Gateway port-forward:
  ${KUBECTL[*]} -n istio-system port-forward svc/istio-ingressgateway 8081:80

In another terminal:
  curl http://localhost:8081/
  curl http://localhost:8081/status
  curl http://localhost:8081/logs
  curl -i http://localhost:8081/wrong
  curl -i -X POST http://localhost:8081/log -H 'Content-Type: application/json' -d '{"message":"istio-test"}'

Check Istio resources:
  ${KUBECTL[*]} -n ${NAMESPACE} get gateway,virtualservice,destinationrule
EOF
