# =============================================================================
# Multi-Stage Dockerfile for Angular Application
# Addresses cz-js-1014: Missing Multi-Stage Dockerfile for Angular Apps
# Addresses cz-css-1006: Development CSS Files in Production Container
#
# Stage 1 (build-stage): Node.js + Angular CLI — compiles the Angular app
#   and produces optimised static assets in dist/. Node.js, npm, Angular CLI,
#   and all source files are confined to this stage and are NOT carried into
#   the final runtime image.
#
# Stage 2 (production): nginx:alpine — serves only the compiled dist/ output,
#   producing a minimal image suitable for Amazon EKS deployment.
#
# Dev CSS exclusion strategy (cz-css-1006):
#   - .dockerignore prevents assets/styles/styles.dev.css (and any other
#     *.dev.css / *.debug.css files) from ever entering the build context.
#   - The multi-stage build ensures only compiled dist/ artefacts reach the
#     final production image; raw source CSS files (including dev variants)
#     are never present in Stage 2.
# =============================================================================

# -----------------------------------------------------------------------------
# Stage 1: Angular Build Stage
# -----------------------------------------------------------------------------
FROM node:18-alpine AS build-stage

WORKDIR /app

# Copy package manifests first to leverage Docker layer caching
COPY package*.json ./

# Install all dependencies (including Angular CLI declared in devDependencies)
RUN npm ci --legacy-peer-deps

# Copy the rest of the application source.
# NOTE: .dockerignore already excludes development CSS files
# (assets/styles/styles.dev.css, **/*.dev.css, **/*.debug.css) so they are
# never present in this build context — satisfying cz-css-1006.
COPY . .

# Compile the Angular application for production
# Output lands in dist/<project-name>/
RUN npm run build -- --configuration production

# -----------------------------------------------------------------------------
# Stage 2: Production Runtime — nginx:alpine
# Only the compiled dist/ artefacts are copied; no Node.js, build tools,
# or any source CSS files (including dev/debug variants) are present in
# this image, reducing its size by ~10x and satisfying cz-css-1006.
# -----------------------------------------------------------------------------
FROM nginx:alpine AS production

# Remove the default nginx welcome page
RUN rm -rf /usr/share/nginx/html/*

# Copy compiled Angular artefacts from the build stage.
# Adjust the source path if your angular.json outputPath differs
# (e.g. dist/browser for Angular 17+ standalone builds).
# Dev CSS files are NOT present here — they were excluded by .dockerignore
# and were never part of the compiled dist/ output (cz-css-1006).
COPY --from=build-stage /app/dist/ /usr/share/nginx/html/

# Optional: supply a custom nginx config for HTML5 pushState routing support.
# Uncomment and provide nginx.conf if needed:
# COPY nginx.conf /etc/nginx/conf.d/default.conf

# Expose HTTP port
EXPOSE 80

# Start nginx in the foreground (required for container runtimes)
CMD ["nginx", "-g", "daemon off;"]
