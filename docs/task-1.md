# Logging Homework

Minimal Kubernetes logging homework for minikube.

## Requirements

- Docker available without `sudo`
- minikube running with Docker driver
- `curl`

## Deploy

```bash
chmod +x scripts/deploy-task-1.sh
./scripts/deploy-task-1.sh
```

## Test API

Start port-forward:

```bash
minikube kubectl -- -n logging-homework port-forward svc/custom-log-app-service 8080:80
```

In another terminal:

```bash
curl http://localhost:8080/
curl http://localhost:8080/status
curl -X POST http://localhost:8080/log -H 'Content-Type: application/json' -d '{"message":"test"}'
curl http://localhost:8080/logs
```

`POST /log` returns the pod name, so repeated requests show traffic distribution between replicas.

## Test Results

API endpoint checks:

![API endpoint checks](../Screenshot%20from%202026-06-19%2016-11-11.png)

Load balancing and logs check:

![Load balancing and logs check](../Screenshot%20from%202026-06-19%2016-13-32.png)

Additional verification:

![Additional verification](../Screenshot%20from%202026-06-19%2016-13-36.png)

## Check Log Agent

```bash
minikube kubectl -- -n logging-homework logs -l app=log-agent --tail=100
```

## Run Archive Job Manually

The CronJob runs every 10 minutes. To test it immediately:

```bash
JOB_NAME=manual-archive-$(date +%s)
minikube kubectl -- -n logging-homework create job "$JOB_NAME" --from=cronjob/archive-logs
minikube kubectl -- -n logging-homework logs "job/$JOB_NAME"
```

## Update ConfigMap

Mounted ConfigMap files are reread by the app on each request for `WELCOME_MESSAGE` and `LOG_LEVEL`.

```bash
minikube kubectl -- -n logging-homework create configmap custom-log-app-config \
  --from-literal=WELCOME_MESSAGE='Welcome from ConfigMap' \
  --from-literal=LOG_LEVEL='INFO' \
  --from-literal=APP_PORT='8000' \
  --dry-run=client -o yaml | minikube kubectl -- apply -f -
```
