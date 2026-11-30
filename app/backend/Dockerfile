FROM mcr.microsoft.com/dotnet/sdk:10.0 AS build
WORKDIR /src
COPY backend.csproj ./
RUN dotnet restore backend.csproj
COPY . .
RUN dotnet publish backend.csproj -c Release -o /app/publish --no-restore

FROM mcr.microsoft.com/dotnet/aspnet:10.0
RUN apt-get update && apt-get install -y --no-install-recommends curl && rm -rf /var/lib/apt/lists/*
WORKDIR /app
COPY --from=build /app/publish .
ARG VERSION=v1
ARG SIMULATE_CRASH=false
ENV APP_VERSION=$VERSION
ENV SIMULATE_CRASH=$SIMULATE_CRASH
EXPOSE 8080
ENTRYPOINT ["dotnet", "backend.dll"]
