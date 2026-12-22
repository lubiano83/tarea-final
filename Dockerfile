# Etapa 1: compilación
FROM node:24-alpine AS builder
WORKDIR /usr/app
RUN corepack enable
COPY package.json pnpm-lock.yaml pnpm-workspace.yaml ./
RUN pnpm install --frozen-lockfile
COPY . .
RUN pnpm build

# Etapa 2: dependencias productivas
FROM node:24-alpine AS builder-prod
WORKDIR /usr/app
RUN corepack enable
COPY package.json pnpm-lock.yaml pnpm-workspace.yaml ./
RUN pnpm install --prod --frozen-lockfile

# Etapa 3: imagen final
FROM node:24-alpine AS runner
WORKDIR /usr/app
COPY --from=builder /usr/app/dist ./dist
COPY --from=builder /usr/app/package.json .
COPY --from=builder-prod /usr/app/node_modules ./node_modules

USER node

CMD ["node", "dist/main.js"]