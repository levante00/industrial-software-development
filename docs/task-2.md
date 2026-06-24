# Istio Homework

Adds Istio ingress routing and traffic policies on top of the task 1 logging app.

## Requirements

- Docker available without `sudo`
- minikube running with Docker driver
- `curl`

## Deploy

```bash
chmod +x scripts/deploy-task-2.sh
./scripts/deploy-task-2.sh
```

The script enables `istio-provisioner` and `istio`, deploys the base app, enables sidecar injection for `logging-homework`, applies `Gateway`, `VirtualService`, and `DestinationRule`, then restarts the app deployment.

## Check Sidecar Injection

```bash
minikube kubectl -- -n logging-homework get pods
```

Deployment pods should show `2/2` containers because each app pod has the FastAPI container and an Istio sidecar.

## Test Istio Gateway

Start port-forward to the Istio ingress gateway:

```bash
minikube kubectl -- -n istio-system port-forward svc/istio-ingressgateway 8081:80
```

In another terminal:

```bash
curl http://localhost:8081/
curl http://localhost:8081/status
curl http://localhost:8081/logs
```

Unknown paths should return 404 from Istio:

```bash
curl -i http://localhost:8081/wrong
```

`POST /log` intentionally has a 2 second Istio delay and a 1 second timeout, so it should fail through the Gateway:

```bash
curl -i -X POST http://localhost:8081/log \
  -H 'Content-Type: application/json' \
  -d '{"message":"istio-test"}'
```

## Test Results

Istio workloads, sidecar injection, and routing resources:

![Istio workloads and routing resources](../Screenshot%20from%202026-06-19%2017-07-08.png)

Gateway route checks, unknown-route 404, and POST fault policy:

![Istio Gateway route checks](../Screenshot%20from%202026-06-19%2017-07-12.png)

## Check Istio Objects

```bash
minikube kubectl -- -n logging-homework get gateway,virtualservice,destinationrule
minikube kubectl -- -n logging-homework describe virtualservice custom-log-app-virtualservice
minikube kubectl -- -n logging-homework describe destinationrule custom-log-app-destinationrule
```
