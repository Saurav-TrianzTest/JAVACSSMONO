@echo off
setlocal enabledelayedexpansion

REM =============================================================================
REM deploy-image.bat — Deploy dashboard-app to AWS EKS (Windows)
REM Prerequisites: aws-cli, kubectl
REM Usage        : scripts\deploy-image.bat  (run from repository root)
REM =============================================================================

echo ==============================================
echo   dashboard-app -- AWS EKS Deployment
echo ==============================================
echo.

REM ---------------------------------------------------------------------------
REM Collect deployment parameters
REM ---------------------------------------------------------------------------
set /p "AWS_REGION=Enter AWS region (e.g. us-east-1): "
if "!AWS_REGION!"=="" (
    echo ERROR: AWS region is required.
    exit /b 1
)

set /p "CLUSTER_NAME=Enter EKS cluster name: "
if "!CLUSTER_NAME!"=="" (
    echo ERROR: EKS cluster name is required.
    exit /b 1
)

set /p "IMAGE_URI=Enter full Docker image URI (e.g. 123456789.dkr.ecr.us-east-1.amazonaws.com/dashboard-app:latest): "
if "!IMAGE_URI!"=="" (
    echo ERROR: Docker image URI is required.
    exit /b 1
)

echo.

REM ---------------------------------------------------------------------------
REM Configure kubectl for EKS
REM ---------------------------------------------------------------------------
echo Configuring kubectl for EKS cluster: !CLUSTER_NAME! ...
aws eks update-kubeconfig --region !AWS_REGION! --name !CLUSTER_NAME!
if !ERRORLEVEL! neq 0 (
    echo ERROR: Failed to configure kubectl.
    exit /b 1
)

echo Verifying cluster connectivity...
kubectl cluster-info
if !ERRORLEVEL! neq 0 (
    echo ERROR: Cannot connect to EKS cluster.
    exit /b 1
)
echo.

REM ---------------------------------------------------------------------------
REM Inject image URI into deployment manifest using PowerShell
REM ---------------------------------------------------------------------------
echo Updating Kubernetes manifests with image URI...
powershell -NoProfile -Command ^
  "(Get-Content 'kubernetes\deployment.yaml') -replace '{{IMAGE_URI}}', '!IMAGE_URI!' | Set-Content 'kubernetes\deployment.yaml'"
if !ERRORLEVEL! neq 0 (
    echo ERROR: Failed to update deployment manifest.
    exit /b 1
)

REM ---------------------------------------------------------------------------
REM Apply manifests in dependency order
REM ---------------------------------------------------------------------------
echo Applying namespace...
kubectl apply -f kubernetes\namespace.yaml
if !ERRORLEVEL! neq 0 ( echo ERROR: Failed to apply namespace. & exit /b 1 )

echo Applying deployment...
kubectl apply -f kubernetes\deployment.yaml
if !ERRORLEVEL! neq 0 ( echo ERROR: Failed to apply deployment. & exit /b 1 )

echo Applying service...
kubectl apply -f kubernetes\service.yaml
if !ERRORLEVEL! neq 0 ( echo ERROR: Failed to apply service. & exit /b 1 )

echo Applying ingress...
kubectl apply -f kubernetes\ingress.yaml
if !ERRORLEVEL! neq 0 ( echo ERROR: Failed to apply ingress. & exit /b 1 )

echo.

REM ---------------------------------------------------------------------------
REM Wait for rollout
REM ---------------------------------------------------------------------------
echo Waiting for deployment rollout...
kubectl rollout status deployment/dashboard-app -n dashboard-app --timeout=300s
if !ERRORLEVEL! neq 0 (
    echo ERROR: Deployment rollout failed or timed out.
    exit /b 1
)

echo.

REM ---------------------------------------------------------------------------
REM Verify resources
REM ---------------------------------------------------------------------------
echo Verifying deployed resources...
kubectl get pods,svc,ingress -n dashboard-app

echo.
echo ==============================================
echo   Deployment complete!
echo ==============================================
echo.
echo Rollback command (if needed):
echo   kubectl rollout undo deployment/dashboard-app -n dashboard-app

endlocal
