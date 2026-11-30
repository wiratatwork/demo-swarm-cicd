FROM node:22-alpine AS build
WORKDIR /src
COPY package.json package-lock.json ./
RUN npm ci
COPY . .
RUN npx ng build --configuration production

FROM nginx:alpine
RUN apk add --no-cache curl
COPY nginx.conf /etc/nginx/conf.d/default.conf
COPY --from=build /src/dist/frontend/browser/ /usr/share/nginx/html/
ARG VERSION=v1
RUN mkdir -p /usr/share/nginx/html/assets && printf '{"version":"%s"}' "$VERSION" > /usr/share/nginx/html/assets/version.json
EXPOSE 80
