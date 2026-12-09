# 糖果暗潮 · 联机房间服务器（NAS Docker 部署）
# 构建:  docker build -t candy-tide-room .
# 运行:  docker run -d --name candy-tide-room -p 8573:8573 --restart unless-stopped candy-tide-room
FROM node:20-alpine
WORKDIR /app
# 服务器零依赖，只需要 room-server.js 和网页文件
COPY room-server.js ./
COPY www ./www
EXPOSE 8573
ENV NODE_ENV=production
# 健康检查用 /healthz（alpine 自带 wget）
HEALTHCHECK --interval=30s --timeout=5s --retries=3 \
  CMD wget -qO- http://127.0.0.1:8573/healthz || exit 1
CMD ["node", "room-server.js", "8573"]
