# --- STEP 1: Temporary Build Room ---
FROM node:22-alpine AS builder

ARG http_proxy=
ARG https_proxy=
ARG HTTP_PROXY=
ARG HTTPS_PROXY=
ARG NO_PROXY=
ARG VITE_P2O_DT_KEY_TYPE=
ARG VITE_P2O_DT_API_KEY=

ENV http_proxy=$http_proxy
ENV https_proxy=$https_proxy
ENV HTTP_PROXY=$HTTP_PROXY
ENV HTTPS_PROXY=$HTTPS_PROXY
ENV NO_PROXY=$NO_PROXY
ENV no_proxy=$NO_PROXY
ENV VITE_P2O_DT_KEY_TYPE=$VITE_P2O_DT_KEY_TYPE
ENV VITE_P2O_DT_API_KEY=$VITE_P2O_DT_API_KEY

WORKDIR /app

# Copy package definitions
COPY package*.json ./

# Read credentials from the OpenShift source secret
COPY .build-secrets/token /tmp/npm-token
COPY .build-secrets/email /tmp/npm-email

# Configure npm and install dependencies
RUN NPM_TOKEN=$(cat /tmp/npm-token) \
 && NPM_EMAIL=$(cat /tmp/npm-email) \
 && printf 'registry=https://rb-artifactory.bosch.com/artifactory/api/npm/npmjs-remote/\nreplace-registry-host=npmjs\naudit=false\nfund=false\n@bosch:registry=https://artifactory.boschdevcloud.com/artifactory/api/npm/lab000089-npm-release-local/\n//artifactory.boschdevcloud.com/artifactory/api/npm/lab000089-npm-release-local/:_authToken=%s\n//artifactory.boschdevcloud.com/artifactory/api/npm/lab000089-npm-release-local/:email=%s\n' "$NPM_TOKEN" "$NPM_EMAIL" > /root/.npmrc \
 && npm ci --loglevel verbose \
    --replace-registry-host=npmjs \
    --fetch-retries=5 \
    --fetch-retry-mintimeout=10000 \
    --fetch-retry-maxtimeout=120000 \
    --fetch-timeout=120000 \
 && rm -f /root/.npmrc /tmp/npm-token /tmp/npm-email

# Copy application source
COPY . .

# Build React application
RUN npm run build


# --- STEP 2: The Final Nginx Shop ---
FROM nginxinc/nginx-unprivileged:alpine

COPY nginx.conf /etc/nginx/conf.d/default.conf
COPY --from=builder /app/dist /usr/share/nginx/html

EXPOSE 8080

CMD ["nginx", "-g", "daemon off;"]
