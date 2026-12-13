FROM node:24-bookworm-slim
WORKDIR /app/server
COPY server/package*.json ./
RUN npm ci --omit=dev --ignore-scripts --no-audit --no-fund && npm cache clean --force
COPY server/src ./src
COPY game/world/territories.json game/world/winter_routes.json game/world/deeds.json /app/game/world/
USER node
CMD ["node", "--max-old-space-size=208", "src/index.ts"]
