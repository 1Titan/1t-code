# syntax=docker/dockerfile:1
# 用途：语言无关的多阶段生产镜像骨架：构建与运行阶段分离、基础镜像以 tag@sha256 固定、依赖层缓存、非 root 运行、健康检查与 SIGTERM 优雅关闭。
# 生成位置：Dockerfile
# 适用版本：Dockerfile 语法 1.x（首行 `# syntax=docker/dockerfile:1` 需 BuildKit / Docker Engine 23+）；`COPY --link` 需 Dockerfile 1.4+；`HEALTHCHECK --start-interval` 需 Docker Engine 25.0+
# 规范：../standards.md · 官方文档：https://docs.docker.com/reference/dockerfile/ · https://docs.docker.com/build/building/best-practices/
# 占位符（应填什么 | 怎么取值 | 怎么验证）：
#   <BUILD_IMAGE>                    构建/依赖阶段基础镜像（含固定版本 tag，禁止 :latest）| 如 node:24-bookworm-slim、python:3.13-slim、alpine:3.21 | docker pull <BUILD_IMAGE> 退出码 0
#   <BUILD_DIGEST>                   <BUILD_IMAGE> 的 sha256 摘要（不带 sha256: 前缀）| docker pull <BUILD_IMAGE> && docker image inspect --format '{{index .RepoDigests 0}}' <BUILD_IMAGE>，取 @sha256: 之后部分 | FROM 行构成 image:tag@sha256:<digest> 且 docker buildx build --check . 退出码 0
#   <RUNTIME_IMAGE>                  运行阶段最小镜像（含固定版本 tag，禁止 :latest）| 如 gcr.io/distroless/cc-debian12:nonroot、debian:bookworm-slim、alpine:3.21 | 同 <BUILD_IMAGE>
#   <RUNTIME_DIGEST>                 <RUNTIME_IMAGE> 的 sha256 摘要（不带 sha256: 前缀）| 同 <BUILD_DIGEST> 取法，对象换成 <RUNTIME_IMAGE> | 同 <BUILD_DIGEST>
#   <MANIFEST_AND_LOCKFILE>          依赖清单+锁文件，相对构建上下文，多个以空格分隔 | 如 package.json package-lock.json、pyproject.toml uv.lock、go.mod go.sum、Cargo.toml Cargo.lock | 文件均存在；docker buildx build --target deps . 退出码 0
#   <PACKAGE_CACHE_DIR>              包管理器缓存目录（RUN --mount=type=cache 的挂载点）| 如 /root/.npm、/root/.cache/pip、/go/pkg/mod、/usr/local/cargo/registry、/var/cache/apt | 二次构建日志显示该 RUN 命中 CACHED 缓存挂载
#   <INSTALL_DEPS_COMMAND>           可复现的依赖安装命令 | 如 npm ci、pip install --no-cache-dir -r requirements.txt、go mod download、cargo fetch --locked；apt 必须 update 与 install 写在同一 RUN 并 rm -rf /var/lib/apt/lists/*；禁止 apt-get upgrade | docker buildx build --target deps . 退出码 0
#   <DEPENDENCY_DIR>                 依赖在镜像内的落盘目录（与 .dockerignore 同名占位符取同一个值）| 如 node_modules、.venv、vendor | docker buildx build --target build . 退出码 0（deps→build 的 COPY --from 成功）
#   <BUILD_COMMAND>                  编译/打包命令，产物必须写入 <BUILT_ARTIFACTS> | 如 npm run build、cargo build --release --locked、go build -trimpath -o bin/server ./cmd/server | docker buildx build --target build . 退出码 0
#   <PRUNE_DEV_DEPENDENCIES_COMMAND> 构建完成后裁剪开发依赖的命令；无需裁剪（<BUILT_ARTIFACTS> 不含依赖目录）时填 true | 如 npm prune --omit=dev | docker buildx build --target build . 退出码 0 且裁剪步骤无报错
#   <BUILT_ARTIFACTS>                运行时所需产物的单个路径（目录或文件），相对 build 阶段 WORKDIR | 如 dist、bin/server、target/release/app；只能填一个路径（多个绝对/相对路径会触发 COPY 目标必须为目录的语法错误）| docker buildx build -t app:local --load . 退出码 0 且容器可启动
#   <APP_UID>                        运行时非 root 数值 UID | 如 10001；distroless nonroot 为 65532；不得为 0 | docker image inspect --format '{{.Config.User}}' app:local 输出非 0
#   <APP_GID>                        运行时非 root 数值 GID | 与 <APP_UID> 同值或对应组 GID，如 10001 | 同上，输出形如 10001:10001
#   <PORT>                           应用监听端口（十进制，与 compose、nginx 上游端口一致）| 如 3000、8080 | docker image inspect --format '{{json .Config.ExposedPorts}}' app:local 含 "<PORT>/tcp"
#   <HEALTHCHECK_COMMAND>            健康检查 exec-form JSON 数组（不经 shell，所用二进制必须存在于运行镜像）| 如 ["wget", "--spider", "-q", "http://127.0.0.1:8080/healthz"]；distroless 等无 shell/wget 的镜像须用应用自带探针 | 容器启动后 docker inspect --format '{{.State.Health.Status}}' <容器> 变为 healthy；命令退出码 0=健康、1=不健康
#   <START_COMMAND>                  启动应用的 exec-form JSON 数组（PID 1 直接接收 SIGTERM，禁止 shell 包装吞掉信号）| 如 ["/app/bin/server"]、["node", "dist/main.js"] | docker stop -t 30 <容器> 在 30s 内退出且退出码为 0 或 143
# 生成后验证（替换全部占位符后执行，期望退出码均为 0）：
#   docker buildx build --check .
#   docker buildx build -t app:local --load .
#   docker image inspect --format '{{.Config.User}} {{json .Config.ExposedPorts}}' app:local   # 期望非 root 的 <APP_UID>:<APP_GID> 与 "<PORT>/tcp"
#   docker run -d --name app-check -p 127.0.0.1:<PORT>:<PORT> app:local && docker inspect --format '{{.State.Health.Status}}' app-check   # 期望 healthy；docker stop app-check 在 30s 内退出
#   docker buildx build --sbom=true --provenance=mode=max --push -t <registry>/<repo>:<tag> .   # 期望推送成功；SBOM/provenance 仅在推送到仓库时持久化，docker buildx imagetools inspect <ref> 可查
# 约束：密钥禁止经 ARG/ENV 写入镜像层（会留在镜像历史），构建期密钥用 RUN --mount=type=secret；日志输出到 stdout/stderr。

ARG BUILD_IMAGE=<BUILD_IMAGE>@sha256:<BUILD_DIGEST>
ARG RUNTIME_IMAGE=<RUNTIME_IMAGE>@sha256:<RUNTIME_DIGEST>

FROM ${BUILD_IMAGE} AS deps
WORKDIR /app
COPY <MANIFEST_AND_LOCKFILE> ./
RUN --mount=type=cache,target=<PACKAGE_CACHE_DIR> <INSTALL_DEPS_COMMAND>

FROM ${BUILD_IMAGE} AS build
WORKDIR /app
COPY --from=deps <DEPENDENCY_DIR> ./<DEPENDENCY_DIR>
COPY . .
RUN --mount=type=cache,target=<PACKAGE_CACHE_DIR> <BUILD_COMMAND> \
    && <PRUNE_DEV_DEPENDENCIES_COMMAND>

FROM ${RUNTIME_IMAGE} AS runtime
ENV APP_ENV=production
WORKDIR /app
COPY --from=build --link --chown=<APP_UID>:<APP_GID> <BUILT_ARTIFACTS> ./<BUILT_ARTIFACTS>
USER <APP_UID>:<APP_GID>
EXPOSE <PORT>
HEALTHCHECK --interval=30s --timeout=3s --start-period=30s --start-interval=5s --retries=3 \
  CMD <HEALTHCHECK_COMMAND>
STOPSIGNAL SIGTERM
CMD <START_COMMAND>
