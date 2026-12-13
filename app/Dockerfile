FROM node:22-alpine AS deps
WORKDIR /app
COPY package.json package-lock.json ./
RUN npm ci --omit=dev

FROM node:22-alpine AS runtime
WORKDIR /app
RUN addgroup -g 1001 -S app && adduser -u 1001 -S app -G app
COPY --from=deps /app/node_modules ./node_modules
COPY package.json ./
COPY src ./src
USER 1001
ENV PORT=3000
EXPOSE 3000
LABEL org.opencontainers.image.source="https://github.com/angeeelvega/k8s-lab"
CMD ["node", "src/server.js"]
