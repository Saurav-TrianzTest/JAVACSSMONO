# Deployment Guide — dashboard-app on AWS EKS

## Overview

This guide covers building, pushing, and deploying the **dashboard-app** Spring Boot 3.2.5 / Java 17 application to **AWS Elastic Kubernetes Service (EKS)**.

| Property | Value |
|---|---|
| Application | dashboard-app |
| Framework | Spring Boot 3.2.5 |
| Java Version | 17 |
| Build Tool | Maven |
| Package Type | JAR |
| Application Port | 8080 |
| Health Endpoint | `/api/health` |
| Runtime Base Image | `eclipse-temurin:17-jdk` |
| Target Platform | AWS EKS |

---

## Prerequisites

### Local Development
- **Docker** 24+ and **Docker Compose** v2+
- **Java 17** (for local builds outside Docker)
- **Maven 3.9+** (for local builds outside Docker)

### AWS EKS Deployment
- **AWS CLI** v2 configured with appropriate IAM permissions
- **kubectl** v1.28+
- **eksctl** (optional, for cluster creation)
- IAM permissions required:
  - `ecr:GetAuthorizationToken`, `ecr:BatchCheckLayerAvailability`, `ecr:PutImage`
  - `eks:DescribeCluster`, `eks:UpdateKubeconfig`
  - `elasticloadbalancing:*` (for ALB Ingress Controller)

---

## 1. Local Development with Docker Compose

### Build and run locally

```bash
# From the repository root
docker compose up --build
```

The application will be available at: `http://localhost:8080`

Health check: `http://localhost:8080/api/health`

### Stop the application

```bash
docker compose down
```

---

## 2. Build and Push Docker Image

### Linux / macOS

```bash
chmod +x scripts/build-push.sh
bash scripts/build-push.sh
```

### Windows

```cmd
scripts\build-push.bat
```

The script will prompt you to:
1. Enter an image tag (defaults to `latest`)
2. Select a registry: **AWS ECR** or **Docker Hub**
3. Provide registry credentials / details

#### AWS ECR example inputs
```
Enter image tag [latest]: 1.0.0
Select registry: 1
Enter AWS region: us-east-1
Enter AWS account ID: 123456789012
```

The script automatically creates the ECR repository if it does not exist.

---

## 3. AWS EKS Cluster Setup

### Create an EKS cluster (if not already created)

```bash
eksctl create cluster \
  --name my-eks-cluster \
  --region us-east-1 \
  --nodegroup-name standard-workers \
  --node-type t3.medium \
  --nodes 2 \
  --nodes-min 1 \
  --nodes-max 4 \
  --managed
```

### Install the AWS Load Balancer Controller

The ingress manifest uses the AWS ALB Ingress Controller. Install it following the [official guide](https://docs.aws.amazon.com/eks/latest/userguide/aws-load-balancer-controller.html):

```bash
# Add the EKS chart repository
helm repo add eks https://aws.github.io/eks-charts
helm repo update

# Install the controller
helm install aws-load-balancer-controller eks/aws-load-balancer-controller \
  -n kube-system \
  --set clusterName=<YOUR_CLUSTER_NAME> \
  --set serviceAccount.create=false \
  --set serviceAccount.name=aws-load-balancer-controller
```

---

## 4. Deploy to AWS EKS

### Linux / macOS

```bash
chmod +x scripts/deploy-image.sh
bash scripts/deploy-image.sh
```

### Windows

```cmd
scripts\deploy-image.bat
```

The script will prompt for:
- AWS region
- EKS cluster name
- Full Docker image URI (e.g. `123456789012.dkr.ecr.us-east-1.amazonaws.com/dashboard-app:1.0.0`)

The script then:
1. Configures `kubectl` for the EKS cluster
2. Injects the image URI into `kubernetes/deployment.yaml`
3. Applies manifests in order: namespace → deployment → service → ingress
4. Waits for the rollout to complete
5. Displays the application URL

---

## 5. Kubernetes Manifests

| File | Description |
|---|---|
| `kubernetes/namespace.yaml` | Creates the `dashboard-app` namespace |
| `kubernetes/deployment.yaml` | Deploys 2 replicas with liveness/readiness probes |
| `kubernetes/service.yaml` | ClusterIP service on port 80 → 8080 |
| `kubernetes/ingress.yaml` | AWS ALB Ingress (internet-facing) |

### Manual apply

```bash
kubectl apply -f kubernetes/namespace.yaml
kubectl apply -f kubernetes/deployment.yaml
kubectl apply -f kubernetes/service.yaml
kubectl apply -f kubernetes/ingress.yaml
```

---

## 6. Verify Deployment

```bash
# Check pod status
kubectl get pods -n dashboard-app

# Check all resources
kubectl get pods,svc,ingress -n dashboard-app

# View pod logs
kubectl logs -l app=dashboard-app -n dashboard-app --tail=100

# Describe a pod for events
kubectl describe pod -l app=dashboard-app -n dashboard-app
```

---

## 7. Configuration Management

### Environment Variables

| Variable | Default | Description |
|---|---|---|
| `SPRING_PROFILES_ACTIVE` | `docker` | Active Spring profile |
| `TZ` | `UTC` | Container timezone |
| `JAVA_OPTS` | See Dockerfile | JVM tuning flags |

### Updating environment variables in Kubernetes

Edit `kubernetes/deployment.yaml` and update the `env` section, then re-apply:

```bash
kubectl apply -f kubernetes/deployment.yaml
kubectl rollout status deployment/dashboard-app -n dashboard-app
```

---

## 8. Scaling

### Manual scaling

```bash
kubectl scale deployment dashboard-app --replicas=4 -n dashboard-app
```

### Horizontal Pod Autoscaler (HPA)

```bash
kubectl autoscale deployment dashboard-app \
  --cpu-percent=70 \
  --min=2 \
  --max=10 \
  -n dashboard-app
```

---

## 9. Rolling Updates and Rollbacks

### Trigger a rolling update (new image)

```bash
kubectl set image deployment/dashboard-app \
  dashboard-app=<NEW_IMAGE_URI> \
  -n dashboard-app
kubectl rollout status deployment/dashboard-app -n dashboard-app
```

### Rollback to previous version

```bash
kubectl rollout undo deployment/dashboard-app -n dashboard-app
```

### View rollout history

```bash
kubectl rollout history deployment/dashboard-app -n dashboard-app
```

---

## 10. Troubleshooting

### Pods not starting

```bash
kubectl describe pod -l app=dashboard-app -n dashboard-app
kubectl logs -l app=dashboard-app -n dashboard-app --previous
```

Common causes:
- **ImagePullBackOff**: Check ECR permissions and image URI
- **CrashLoopBackOff**: Check application logs for startup errors
- **OOMKilled**: Increase memory limits in `deployment.yaml`

### Ingress not getting an address

```bash
kubectl describe ingress dashboard-app-ingress -n dashboard-app
kubectl logs -n kube-system -l app.kubernetes.io/name=aws-load-balancer-controller
```

Ensure the AWS Load Balancer Controller is installed and the EKS node IAM role has the required ALB permissions.

### Health check failures

The application exposes `/api/health` on port 8080. Verify it responds:

```bash
# Port-forward to test locally
kubectl port-forward svc/dashboard-app-service 8080:80 -n dashboard-app
curl http://localhost:8080/api/health
# Expected: {"status":"ok"}
```

---

## 11. Security Considerations

- The container runs as a **non-root user** (`appuser`) — never run as root in production
- Use **AWS Secrets Manager** or **Kubernetes Secrets** for sensitive configuration values
- Enable **network policies** to restrict pod-to-pod communication
- Regularly scan the container image with **Amazon ECR image scanning** or **Trivy**
- Rotate ECR credentials and IAM access keys regularly
- Use **IRSA (IAM Roles for Service Accounts)** instead of static credentials

---

## 12. Java-Specific Notes

- **JVM Container Awareness**: `-XX:+UseContainerSupport` ensures the JVM respects container memory limits
- **Memory**: `-XX:MaxRAMPercentage=75.0` allocates 75% of container memory to the JVM heap
- **Startup Time**: Spring Boot 3.x typically starts in 3–8 seconds; `initialDelaySeconds: 45` in probes provides sufficient buffer
- **Graceful Shutdown**: `terminationGracePeriodSeconds: 30` allows in-flight requests to complete before pod termination
- **Profiles**: Set `SPRING_PROFILES_ACTIVE=production` for production-specific configuration overrides
