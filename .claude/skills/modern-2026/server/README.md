# server —— 服务器（运行时、容器、网络与边缘、主机加固、进程管理、存储备份）

**定位**：主机与运行时层规范（基础设施原则、基础镜像、容器化、网络与边缘、主机加固、进程与服务管理、存储备份）的唯一定义来源；`templates/` 下 4 个模板是本模块约束的参考实现。

## 何时读取（触发条件）

- 任务涉及 Dockerfile、`.dockerignore`、镜像构建、Compose 本地编排、Nginx/反向代理、TLS/证书、主机加固、SSH/账号/内核参数、systemd/进程托管、存储与备份中的任一项 → 必须读本文件与 [standards.md](standards.md)。
- 任务要新增或修改容器配置（Dockerfile、compose.yaml、nginx.conf）→ 先读 [standards.md](standards.md) 第 2–4 节，再按本文件“生成到项目的文件”落位并替换全部占位符，最后执行对应验证命令；退出码非 0 不得交付。
- 任务涉及 K8s 清单、CI/CD 流水线、发布回滚、可观测性告警、SLO、灾备或成本 → 不读本模块模板，改读 [deployment/README.md](../deployment/README.md) 与 [deployment/standards.md](../deployment/standards.md)。
- 任务涉及应用 `/health/live`、`/health/ready` 端点或 SIGTERM 优雅关闭的应用内实现 → 追加读取 [backend/standards.md](../backend/standards.md)。
- 任务涉及仓库 Rulesets、受保护分支或平台 CI 安全 → 追加读取 [platforms/README.md](../platforms/README.md)。

## 必读规范

- [standards.md](standards.md)：30 秒红线；1 基础设施原则；2 运行时与基础镜像；3 容器化；4 网络与边缘；5 主机与系统加固；6 进程与服务管理；7 存储与备份；8 交付前自查。
- [deployment/standards.md](../deployment/standards.md)：CI 门禁、镜像扫描与 SBOM、供应链安全、可观测性。
- [100k-quality-spec.md](../quality/100k-quality-spec.md)：数值阈值、豁免流程与 Definition of Done。
- [templates/](templates/)：4 个语言无关模板，占位符、适用版本与验证命令的完整契约在各自头部注释。

## 核心强制项

1. **镜像**：必须多阶段构建（模板为 deps → build → runtime 三段）；基础镜像必须用最小镜像并固定为 `image:tag@sha256:<digest>`，禁止 `:latest`；必须用非 root 数值 `USER <APP_UID>:<APP_GID>`、声明 `EXPOSE`、定义 `HEALTHCHECK`、`STOPSIGNAL SIGTERM`，入口用 exec-form JSON 数组使 SIGTERM 直达 PID 1；密钥禁止经 `ARG`/`ENV` 写入镜像层，构建期密钥用 `RUN --mount=type=secret`；构建必须产出 SBOM 与漏洞扫描结果。
2. **`.dockerignore`**：必须存在，且排除 `.git`、依赖目录、构建产物、`.env*` 与密钥；`<DEPENDENCY_DIR>` 与 Dockerfile 同名占位符取同一个值；模板中 `!.env.example` 例外行必须位于 `.env*` 排除规则之后。
3. **本地编排**：必须用 `docker compose` v2（Compose Specification），禁止 `docker-compose` v1 与顶层 `version` 字段；`db`/`cache` 端口只绑定 `127.0.0.1`，禁止公网暴露；必须配置健康检查与 `depends_on: condition: service_healthy`；应用必须 `read_only: true` + `tmpfs: /tmp`、`cap_drop: [ALL]`、`no-new-privileges:true`、`init: true`、`stop_grace_period: 30s`（应用内优雅关闭等待上限必须小于该值）以及 `deploy.resources.limits` 的 cpus/memory/pids；本文件只用于本地开发，生产由托管数据库/缓存或编排平台承载。
4. **反向代理与边缘**：对外入口必须 TLS 1.2+（优先 1.3）、HTTP 301 重定向到 HTTPS、HSTS、CSP、`X-Content-Type-Options: nosniff`、`X-Frame-Options: DENY`、`Referrer-Policy`、`server_tokens off`、上游 keepalive 复用、显式 `client_max_body_size`、代理超时与 gzip；静态资源必须内容哈希文件名并返回 `Cache-Control: public, max-age=31536000, immutable`；模板未给 API 响应加缓存头，API 响应必须由应用或边缘另行设置 `Cache-Control: no-store`（可缓存端点单独声明策略）；管理后台禁止公网直达。
5. **主机与进程**：禁止 SSH 登录生产主机手改；系统补丁走镜像/主机重建；SSH 仅允许密钥登录并禁用 root；服务账号不可交互登录；生产进程必须由 K8s/云容器服务或 systemd 托管并设置资源限制，必须处理 SIGTERM；禁止以容器内 cron 作为唯一调度；本地磁盘与 `emptyDir` 只存缓存或临时数据，禁止保存唯一数据副本。
6. **数据**：有状态数据必须放托管数据库、对象存储或块存储，并书面定义 RPO/RTO、备份策略与恢复演练；密钥与证书必须放 KMS/Vault/云 Secrets Manager，禁止写入镜像、仓库或 ConfigMap。

## 生成到项目的文件

`server/templates/` 共 4 个文件（含隐藏文件 `.dockerignore`，已按 `ls -la` 核对）。每个模板头部注释均给出“用途 / 生成位置 / 适用版本 / 规范 / 占位符（应填什么 | 怎么取值 | 怎么验证）/ 生成后验证 / 约束”。

生成规则（按顺序执行）：

- 条件：目标文件不存在 → 动作：复制模板到“生成到项目”列的位置；条件：目标文件已存在 → 动作：只合并缺失项，保留项目已有有效配置，禁止整文件覆盖。
- 条件：模板含 `<PLACEHOLDER>` → 动作：逐个替换为项目实际值；替换后执行 `grep -n '<[A-Z_]*>' <目标文件>`，除头部注释中“不是占位符”的格式语法外不得有命中。
- 条件：复制到项目后头部“规范：../standards.md”链接不再指向项目文件 → 动作：按项目文档布局改写为项目内路径或删除，不得留下悬空链接。
- 条件：替换完成 → 动作：执行下表对应“生成后验证”命令，退出码必须为 0；无 Docker、无证书等导致无法执行 → 动作：在交付说明写明未执行的检查与未核查项。

| 模板（`templates/`） | 生成到项目 | 头部占位符（数量） | 头部适用版本 |
| --- | --- | --- | --- |
| [`.dockerignore`](templates/.dockerignore) | `.dockerignore`（与 Dockerfile 同目录；存在 `<Dockerfile名>.dockerignore` 时优先生效） | 1 个：`<DEPENDENCY_DIR>` | 所有 BuildKit 版本（Docker Engine 23+）；Go `filepath.Match` + `**` |
| [`Dockerfile`](templates/Dockerfile) | `Dockerfile`（多 Dockerfile 时沿用项目命名） | 16 个：`<BUILD_IMAGE>`、`<BUILD_DIGEST>`、`<RUNTIME_IMAGE>`、`<RUNTIME_DIGEST>`、`<MANIFEST_AND_LOCKFILE>`、`<PACKAGE_CACHE_DIR>`、`<INSTALL_DEPS_COMMAND>`、`<DEPENDENCY_DIR>`、`<BUILD_COMMAND>`、`<PRUNE_DEV_DEPENDENCIES_COMMAND>`、`<BUILT_ARTIFACTS>`、`<APP_UID>`、`<APP_GID>`、`<PORT>`、`<HEALTHCHECK_COMMAND>`、`<START_COMMAND>` | Dockerfile 语法 1.x（`# syntax=docker/dockerfile:1`，需 BuildKit / Docker Engine 23+）；`COPY --link` 需 Dockerfile 1.4+；`HEALTHCHECK --start-interval` 需 Docker Engine 25.0+ |
| [`compose.yaml`](templates/compose.yaml) | `compose.yaml` | 15 个：`<APP_PORT>`、`<APP_CPU_LIMIT>`、`<APP_MEMORY_LIMIT>`、`<APP_PIDS_LIMIT>`、`<DATABASE_IMAGE>`、`<DATABASE_DIGEST>`、`<DATABASE_DATA_DIR>`、`<DATABASE_HEALTHCHECK_COMMAND>`、`<DATABASE_CPU_LIMIT>`、`<DATABASE_MEMORY_LIMIT>`、`<CACHE_IMAGE>`、`<CACHE_DIGEST>`、`<CACHE_HEALTHCHECK_COMMAND>`、`<CACHE_CPU_LIMIT>`、`<CACHE_MEMORY_LIMIT>` | Compose Specification（`docker compose` v2；`deploy.resources.limits` 由 Compose v2 直接生效，无需 Swarm）；禁止 `docker-compose` v1 与顶层 `version` |
| [`nginx.conf`](templates/nginx.conf) | `deploy/nginx.conf`（使用 Nginx 时） | 6 个：`<DOMAIN>`、`<DNS_RESOLVER>`、`<CLIENT_MAX_BODY_SIZE>`、`<STATIC_ROOT>`、`<UPSTREAM_HOST>`、`<UPSTREAM_PORT>` | Nginx 1.30+（stable 1.30.x，mainline 1.31.x）；`http2 on` 需 1.25.1+；`add_header_inherit` 需 1.29.3+ |

### 逐模板：取值约束与生成后验证

- **`.dockerignore`**：`<DEPENDENCY_DIR>` 每个目录单独一行（如 `node_modules`、`.venv`、`vendor`、`target`），项目无依赖目录时删除该行；`#` 仅在行首是注释；命中多条规则时以最后一条为准，`!` 例外必须写在对应排除规则之后；Dockerfile 与 `.dockerignore` 本身始终发送给 builder，但被排除后无法被 `COPY`/`ADD` 进镜像。
  - 验证：`docker buildx build --progress=plain --no-cache --target deps . > build.log 2>&1`，`grep 'transferring context' build.log` 显示的上下文体积应远小于仓库体积；最终镜像中不得出现 `.env`、`.git`。
- **`Dockerfile`**：`<BUILD_IMAGE>`/`<RUNTIME_IMAGE>` 带固定版本 tag，digest 用 `docker image inspect --format '{{index .RepoDigests 0}}' <image>` 取 `@sha256:` 之后部分；`<BUILT_ARTIFACTS>` 只能填一个路径；`<PRUNE_DEV_DEPENDENCIES_COMMAND>` 无需裁剪时填 `true`；distroless nonroot 的 `<APP_UID>` 为 `65532`，`<APP_UID>` 不得为 `0`；`<HEALTHCHECK_COMMAND>` 与 `<START_COMMAND>` 为 exec-form JSON 数组，所用二进制必须存在于运行镜像；`<PORT>` 必须与 compose 的 `<APP_PORT>`、nginx 的 `<UPSTREAM_PORT>` 一致；`<APP_UID>:<APP_GID>` 必须与 K8s 清单的 `runAsUser`/`runAsGroup` 一致（[k8s-deployment.yaml](../deployment/templates/k8s-deployment.yaml) 为 1001）。
  - 验证：`docker buildx build --check .`；`docker buildx build -t app:local --load .`；`docker image inspect --format '{{.Config.User}} {{json .Config.ExposedPorts}}' app:local` 输出非 0 的 `<APP_UID>:<APP_GID>` 与 `"<PORT>/tcp"`；`docker run -d --name app-check -p 127.0.0.1:<PORT>:<PORT> app:local && docker inspect --format '{{.State.Health.Status}}' app-check` 变为 `healthy`，`docker stop app-check` 在 30s 内退出（退出码 0 或 143）；`docker buildx build --sbom=true --provenance=mode=max --push -t <registry>/<repo>:<tag> .` 推送成功（SBOM/provenance 仅在推送到仓库时持久化，可用 `docker buildx imagetools inspect <ref>` 查看）。
- **`compose.yaml`**：替换全部占位符并准备好 `.env` 后执行验证。`<APP_MEMORY_LIMIT>`、`<DATABASE_MEMORY_LIMIT>`、`<CACHE_MEMORY_LIMIT>` 必须带单位；`<APP_PORT>` 与 Dockerfile `<PORT>` 一致；镜像 digest 取法同 Dockerfile；`<DATABASE_DATA_DIR>`：PostgreSQL 18+ 填 `/var/lib/postgresql`（18 起 PGDATA 改为 `/var/lib/postgresql/<major>/docker`，`VOLUME` 为 `/var/lib/postgresql`），17 及以下填 `/var/lib/postgresql/data`，换引擎时同步替换 `db` 的 environment/healthcheck/数据目录；`<DATABASE_HEALTHCHECK_COMMAND>` 中 `$$` 转义为容器内 `$`，由容器 shell 展开 `POSTGRES_USER`/`POSTGRES_DB`；`<CACHE_HEALTHCHECK_COMMAND>` 为 `redis-cli ping`，换引擎时同步替换 `cache` 的 command/healthcheck。
  - 验证：`docker compose config -q`（退出码 0，输出无 `version` 字段）；`docker compose up -d --build --wait`（`docker compose ps` 中 app/db/cache 为 running，含健康检查的为 healthy）；`docker compose exec cache redis-cli ping` 输出 `PONG`；`docker compose exec db sh -c 'pg_isready -U "$POSTGRES_USER" -d "$POSTGRES_DB"'` 输出 `accepting connections`；`docker compose down` 退出码 0 且 app 在 `stop_grace_period` 30s 内优雅退出。
- **`nginx.conf`**：本文件是 http 上下文片段（挂载为 `/etc/nginx/conf.d/default.conf`），不含 `events`/`http` 外壳，不能直接用作 `nginx -c` 主配置；`<DOMAIN>` 同时决定证书路径 `/etc/letsencrypt/live/<DOMAIN>/`（由 ACME 客户端按该域名签发）；`<DNS_RESOLVER>` 填可解析 OCSP responder 的 DNS 服务器 IP（多个以空格分隔），禁止填 `127.0.0.53` 等仅本机可用的 stub 地址；`<CLIENT_MAX_BODY_SIZE>` 按业务最大上传取最小值（nginx 默认 1m）；`<STATIC_ROOT>` 须对 nginx worker 用户可读；`<UPSTREAM_HOST>` 在 Compose 网络内填服务名（如 `app`），裸机填 `127.0.0.1` 或内网 IP，nginx 启动时解析一次。
  - 验证：`docker run --rm -v "$PWD/deploy/nginx.conf:/etc/nginx/conf.d/default.conf:ro" -v /etc/letsencrypt:/etc/letsencrypt:ro nginx:1.30 nginx -t` 输出 `syntax is ok` / `test is successful`（未挂载证书路径报 `cannot load certificate` 属预期，须在有证书的环境重跑；上游主机名不可解析报 `host not found in upstream`；主机/容器禁用 IPv6 报 `[::]` 绑定失败时删除对应 `listen [::]` 行）。
  - 部署后验证：`curl -sI http://<DOMAIN>/ -H 'Host: <DOMAIN>'` 返回 301 且 `Location: https://<DOMAIN>/`；`curl -sI https://<DOMAIN>/` 含 `strict-transport-security: max-age=63072000; includeSubDomains`、`x-content-type-options: nosniff`、`x-frame-options: DENY`、`referrer-policy`、`content-security-policy`；`curl -sI https://<DOMAIN>/assets/<已存在文件>` 返回 200 且带 `cache-control: public, max-age=31536000, immutable` 并保留上述安全头；`openssl s_client -connect <DOMAIN>:443 -servername <DOMAIN> -alpn h2 -status </dev/null` 显示 TLSv1.3（或 TLSv1.2）、`ALPN protocol: h2`、`OCSP Response Status: successful`。

## 关联模块与边界

- 基础设施原则、基础镜像、Dockerfile/Compose/反向代理细则、主机加固、进程托管、存储备份 → 只在本模块 [standards.md](standards.md) 定义；模板与规范冲突时按更严格者执行并同步修正另一方。
- K8s 工作负载清单、CI 门禁清单、发布与回滚、可观测性与告警、供应链安全、成本 → 见 [deployment/README.md](../deployment/README.md) 与 [deployment/standards.md](../deployment/standards.md)。
- 应用健康检查端点、优雅关闭的应用内实现、API 缓存策略 → 见 [backend/standards.md](../backend/standards.md)；渲染与静态资源构建 → 见 [frontend/standards.md](../frontend/standards.md)。
- 数值阈值（覆盖率、变更行数、文件/函数复杂度）、豁免流程与 DoD → 只在 [100k-quality-spec.md](../quality/100k-quality-spec.md) 定义；GitHub/GitLab 仓库规则与 CI 安全 → 见 [platforms/github.md](../platforms/github.md)、[platforms/gitlab.md](../platforms/gitlab.md)；编码风格与提交规范 → 见 [coding-standards.md](../bigtech/coding-standards.md)。
