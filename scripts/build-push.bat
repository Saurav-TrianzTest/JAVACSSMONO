@echo off
setlocal enabledelayedexpansion

REM =============================================================================
REM build-push.bat — Build and push the dashboard-app Docker image (Windows)
REM Supports: AWS ECR and Docker Hub
REM Usage   : scripts\build-push.bat  (run from repository root)
REM =============================================================================

set "PROJECT_NAME=dashboard-app"

echo ==============================================
echo   dashboard-app -- Docker Build ^& Push
echo ==============================================
echo.

REM ---------------------------------------------------------------------------
REM Prompt for image tag
REM ---------------------------------------------------------------------------
set /p "IMAGE_TAG=Enter image tag [latest]: "
if "!IMAGE_TAG!"=="" set "IMAGE_TAG=latest"

REM Lowercase the tag via PowerShell
for /f "delims=" %%i in ('powershell -NoProfile -Command "\"!IMAGE_TAG!\".ToLower() -replace '[^a-z0-9._-]','-' -replace '^-+','' -replace '-+$',''"') do set "IMAGE_TAG=%%i"
if "!IMAGE_TAG!"=="" set "IMAGE_TAG=latest"
echo Using tag: !IMAGE_TAG!
echo.

REM ---------------------------------------------------------------------------
REM Registry selection
REM ---------------------------------------------------------------------------
echo Select container registry:
echo   1) AWS ECR
echo   2) Docker Hub
set /p "REGISTRY_CHOICE=Enter choice [1 or 2]: "
echo.

REM ---------------------------------------------------------------------------
REM AWS ECR
REM ---------------------------------------------------------------------------
if "!REGISTRY_CHOICE!"=="1" (
    set /p "AWS_REGION=Enter AWS region (e.g. us-east-1): "
    set /p "AWS_ACCOUNT_ID=Enter AWS account ID: "
    set "ECR_REPO=dashboard-app"
    set "REGISTRY_URL=!AWS_ACCOUNT_ID!.dkr.ecr.!AWS_REGION!.amazonaws.com"
    set "FULL_IMAGE_NAME=!REGISTRY_URL!/!ECR_REPO!:!IMAGE_TAG!"

    echo Logging in to AWS ECR...
    aws ecr get-login-password --region !AWS_REGION! | docker login --username AWS --password-stdin !REGISTRY_URL!
    if !ERRORLEVEL! neq 0 (
        echo ERROR: ECR login failed.
        exit /b 1
    )

    echo Ensuring ECR repository exists...
    aws ecr describe-repositories --repository-names !ECR_REPO! --region !AWS_REGION! >nul 2>&1
    if !ERRORLEVEL! neq 0 (
        echo Creating ECR repository...
        aws ecr create-repository --repository-name !ECR_REPO! --region !AWS_REGION!
        if !ERRORLEVEL! neq 0 (
            echo ERROR: Failed to create ECR repository.
            exit /b 1
        )
    )
    goto BUILD
)

REM ---------------------------------------------------------------------------
REM Docker Hub
REM ---------------------------------------------------------------------------
if "!REGISTRY_CHOICE!"=="2" (
    set /p "DOCKER_USERNAME=Enter Docker Hub username: "
    set /p "DOCKER_PASSWORD=Enter Docker Hub password/token: "
    set "FULL_IMAGE_NAME=!DOCKER_USERNAME!/dashboard-app:!IMAGE_TAG!"

    echo Logging in to Docker Hub...
    echo !DOCKER_PASSWORD! | docker login --username !DOCKER_USERNAME! --password-stdin
    if !ERRORLEVEL! neq 0 (
        echo ERROR: Docker Hub login failed.
        exit /b 1
    )
    goto BUILD
)

echo ERROR: Invalid registry choice. Exiting.
exit /b 1

:BUILD
echo.
echo Building Docker image: !FULL_IMAGE_NAME!
echo Build context: . (repository root)
docker build -f Dockerfile -t "!FULL_IMAGE_NAME!" .
if !ERRORLEVEL! neq 0 (
    echo ERROR: Docker build failed.
    exit /b 1
)

echo.
echo Pushing image: !FULL_IMAGE_NAME!
docker push "!FULL_IMAGE_NAME!"
if !ERRORLEVEL! neq 0 (
    echo ERROR: Docker push failed.
    exit /b 1
)

echo.
echo ==============================================
echo   Image pushed successfully!
echo   !FULL_IMAGE_NAME!
echo ==============================================

endlocal
