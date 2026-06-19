# Industrial Software Development

Repository for Kubernetes homework tasks.

## Structure

- `app/` - shared Python FastAPI application for the logging system.
- `k8s/base/` - Kubernetes manifests for task 1.
- `k8s/istio/` - Istio Gateway, VirtualService, and DestinationRule for task 2.
- `scripts/deploy-task-1.sh` - minikube deployment script for task 1.
- `scripts/deploy-task-2.sh` - minikube deployment script for task 2.
- `docs/task-1.md` - task 1 usage and verification commands.
- `docs/task-2.md` - task 2 usage and verification commands.
- `FIRST_TASK.md` - original first task statement.
- `SECOND_TASK.md` - original second task statement.

## Task 1 Deploy

```bash
chmod +x scripts/deploy-task-1.sh
./scripts/deploy-task-1.sh
```

## Task 2 Deploy

```bash
chmod +x scripts/deploy-task-2.sh
./scripts/deploy-task-2.sh
```
