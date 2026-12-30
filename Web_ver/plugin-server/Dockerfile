FROM node:22-alpine
WORKDIR /app
COPY package.json server.mjs scan.mjs rules.json admin.html ./
RUN mkdir /data && chown node:node /data
USER node
ENV HOST=0.0.0.0 PORT=8787 DATA_DIR=/data
VOLUME /data
EXPOSE 8787
CMD ["node", "server.mjs"]
