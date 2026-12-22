# Website + API + game server in one container. Data lives in /data: mount a volume there.
FROM node:22-bookworm-slim
RUN apt-get update && apt-get install -y --no-install-recommends unzip libfontconfig1 ca-certificates && rm -rf /var/lib/apt/lists/*
WORKDIR /app
COPY backend/package.json backend/package.json
COPY backend/src backend/src
COPY website website
COPY build/web build/web
COPY build/android/StickmanMayhem.apk build/android/
COPY build/windows/StickmanMayhem-windows.zip build/windows/
COPY build/linux/StickmanMayhem-linux.zip build/linux/
RUN unzip -q build/linux/StickmanMayhem-linux.zip -d /opt/game && chmod +x /opt/game/StickmanMayhem.x86_64 && mkdir -p /data && chown node:node /data
ENV PORT=8080 DATA_DIR=/data SM_GAME_BIN=/opt/game/StickmanMayhem.x86_64 HOME=/tmp
USER node
EXPOSE 8080
VOLUME /data
HEALTHCHECK CMD node -e "fetch('http://127.0.0.1:'+process.env.PORT+'/api/v1/status').then(r=>process.exit(r.ok?0:1),()=>process.exit(1))"
CMD ["node","backend/src/server.js"]
