#!/bin/bash
# =============================================================================
# deploy-image.sh — Deploy dashboard-app to AWS EKS
# Prerequisites: aws-cli, kubectl
# Usage        : bash scripts/deploy-image.sh  (run from repository root)
# =============================================================================
set -e
set -o pipefail

echo "=============================================="
echo "  dashboard-app — AWS EKS Deployment"
echo "=============================================="
echo ""

# ---------------------------------------------------------------------------
# Collect deployment parameters
# ---------------------------------------------------------------------------
read -rp "Enter AWS region (e.g. us-east-1): " AWS_REGION
if [ -z "$AWS_REGION" ]; then
  echo "ERROR: AWS region is required."
  exit 1
fi

read -rp "Enter EKS cluster name: " CLUSTER_NAME
if [ -z "$CLUSTER_NAME" ]; then
  echo "ERROR: EKS cluster name is required."
  exit 1
fi

read -rp "Enter full Docker image URI (e.g. 123456789.dkr.ecr.us-east-1.amazonaws.com/dashboard-app:latest): " IMAGE_URI
if [ -z "$IMAGE_URI" ]; then
  echo "ERROR: Docker image URI is required."
  exit 1
fi

echo ""

# ---------------------------------------------------------------------------
# Configure kubectl for EKS
# ---------------------------------------------------------------------------
echo "Configuring kubectl for EKS cluster: $CLUSTER_NAME ..."
aws eks update-kubeconfig --region "$AWS_REGION" --name "$CLUSTER_NAME"

echo "Verifying cluster connectivity..."
kubectl cluster-info || { echo "ERROR: Cannot connect to EKS cluster."; exit 1; }
echo ""

# ---------------------------------------------------------------------------
# Inject image URI into deployment manifest
# ---------------------------------------------------------------------------
echo "Updating Kubernetes manifests with image URI..."
sed -i 's|{{IMAGE_URI}}|'"$IMAGE_URI"'|g' kubernetes/deployment.yaml

# ---------------------------------------------------------------------------
# Apply manifests in dependency order
# ---------------------------------------------------------------------------
echo "Applying namespace..."
kubectl apply -f kubernetes/namespace.yaml

echo "Applying deployment..."
kubectl apply -f kubernetes/deployment.yaml

echo "Applying service..."
kubectl apply -f kubernetes/service.yaml

echo "Applying ingress..."
kubectl apply -f kubernetes/ingress.yaml

echo ""

# ---------------------------------------------------------------------------
# Wait for rollout
# ---------------------------------------------------------------------------
echo "Waiting for deployment rollout..."
kubectl rollout status deployment/dashboard-app -n dashboard-app --timeout=300s

echo ""

# ---------------------------------------------------------------------------
# Verify resources
# ---------------------------------------------------------------------------
echo "Verifying deployed resources..."
kubectl get pods,svc,ingress -n dashboard-app

echo ""

# ---------------------------------------------------------------------------
# Display access URL
# ---------------------------------------------------------------------------
echo "Fetching application URL from ingress..."
INGRESS_HOST=$(kubectl get ingress dashboard-app-ingress -n dashboard-app \
  -o jsonpath='{.status.loadBalancer.ingress[0].hostname}' 2>/dev/null || true)

if [ -n "$INGRESS_HOST" ]; then
  echo "Application is accessible at: http://$INGRESS_HOST"
else
  echo "Ingress hostname not yet assigned. Run the following command to check:"
  echo "  kubectl get ingress dashboard-app-ingress -n dashboard-app"
fi

echo ""
echo "=============================================="
echo "  Deployment complete!"
echo "=============================================="
echo ""
echo "Rollback command (if needed):"
echo "  kubectl rollout undo deployment/dashboard-app -n dashboard-app"
