FROM node:24-alpine AS build
WORKDIR /app
COPY package*.json ./
RUN npm ci
COPY . .
RUN npm run build

FROM node:24-alpine
ARG GIT_SHA=local
ARG BUILD_DATE
LABEL org.opencontainers.image.source=https://github.com/Ily4Z/Excuses-as-a-Service
WORKDIR /app
ENV NODE_ENV=production GIT_SHA=$GIT_SHA BUILD_DATE=$BUILD_DATE
COPY package*.json ./
RUN npm ci --omit=dev
COPY --from=build /app/dist ./dist
USER node
EXPOSE 3000
CMD ["node", "dist/main"]
