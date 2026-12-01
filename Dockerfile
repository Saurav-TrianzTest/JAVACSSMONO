# =============================================================================
# Multi-Stage Dockerfile for dashboard-app (Spring Boot 3.2.5 / Java 17)
# Builder : maven:3.9.4-eclipse-temurin-17
# Runtime : eclipse-temurin:17-jdk  (explicit base image)
# Target  : AWS EKS
# =============================================================================

# -----------------------------------------------------------------------------
# Stage 1: Build
# -----------------------------------------------------------------------------
FROM maven:3.9.4-eclipse-temurin-17 AS builder

WORKDIR /workspace

# Copy Maven descriptor first to leverage layer caching for dependencies
COPY pom.xml .

# Pre-download all dependencies (cached layer — only invalidated when pom.xml changes)
RUN mvn dependency:go-offline -B

# Copy application source
COPY src ./src

# Build the fat JAR, skipping tests (tests run in CI pipeline)
RUN mvn clean package -DskipTests -B

# -----------------------------------------------------------------------------
# Stage 2: Runtime
# -----------------------------------------------------------------------------
FROM eclipse-temurin:17-jdk

# Timezone configuration
ENV TZ=UTC

WORKDIR /app

# Create a non-root user for security
RUN groupadd --system appgroup && \
    useradd --system --gid appgroup --no-create-home appuser

# Copy the executable JAR from the builder stage
COPY --from=builder /workspace/target/*.jar app.jar

# Transfer ownership to the non-root user
RUN chown appuser:appgroup app.jar

USER appuser

# Application port (matches server.port in application.properties)
EXPOSE 8080

# JVM tuning: container-aware memory settings + graceful shutdown signal
ENV JAVA_OPTS="-XX:+UseContainerSupport \
               -XX:MaxRAMPercentage=75.0 \
               -XX:+UnlockExperimentalVMOptions \
               -Xms256m \
               -Xmx512m \
               -Djava.security.egd=file:/dev/./urandom"

ENV SPRING_PROFILES_ACTIVE=docker

ENTRYPOINT ["sh", "-c", "exec java $JAVA_OPTS -jar app.jar"]
