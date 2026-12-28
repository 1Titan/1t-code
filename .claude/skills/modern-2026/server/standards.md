# 服务器规范（2026，平台无关）

覆盖操作系统、运行时、容器、网络与边缘、主机加固、进程管理与存储备份，适用于裸机、虚拟机、容器与云托管运行时。每条规则按「主体 + 条件 + 动作」书写，并给出可验证的验收方法。

- 标记约定与 [SKILL.md](../SKILL.md) 一致：**必须 / 强制 / 禁止** = 硬约束，违反即未完成；**应当 / 优先** = 默认遵守，偏离需在交付说明写明理由。
- 术语在首次出现处用括号给出简短定义。`templates/` 下的模板（`templates/Dockerfile`、`templates/.dockerignore`、`templates/compose.yaml`、`templates/nginx.conf`）是本文件约束的参考实现；本文件与模板冲突时按更严格者执行，并同步修正另一方。
- CI/CD、编排、发布与可观测性运维见 [部署规范](../deployment/standards.md)；后端应用结构见 [后端规范](../backend/standards.md)；职责边界见文末「本文件不定义」。

## 30 秒红线

- 镜像：必须多阶段构建、基础镜像固定到精确版本并附 `@sha256:` 摘要、以非 root 用户运行、不含密钥、声明 `EXPOSE`、定义健康检查，且构建产出 SBOM（软件物料清单，CycloneDX 或 SPDX 格式）与漏洞扫描结果；禁止 `:latest` 标签。
- 网络：入站默认拒绝，只开放必要端口；数据库、缓存、消息队列、内部服务与管理面禁止公网暴露。
- 传输：对外服务必须 TLS 1.2+（优先 1.3）、HTTP 以 301 重定向到 HTTPS、启用 HSTS（HTTP 严格传输安全，要求浏览器在 `max-age` 秒内只用 HTTPS）与安全响应头；管理后台必须经 VPN、零信任网关（逐请求校验身份与设备状态的访问代理）或 Bastion（堡垒机，唯一允许运维登录生产主机的跳板主机）访问。
- 主机：主机变更必须走「修改构建代码 → 重建镜像或主机 → 发布流程」；禁止 SSH 登录生产主机手改；禁止在生产机手动执行 `apt upgrade` 等包升级。
- 进程：服务必须处理 SIGTERM 完成优雅关闭（收到 SIGTERM 后停止接收新请求、排空进行中请求再退出）；必须设置 CPU/内存上限，并配置 OOM（内核因内存超限杀死进程）、CPU 限流（配额用尽被节流）、磁盘与内存使用告警。
- 数据：有状态数据必须定义 RPO/RTO（恢复点目标：最多可丢多少数据；恢复时间目标：最长可停机多久）与备份策略，并定期做恢复演练；本地磁盘禁止保存唯一数据副本。

## 1. 基础设施原则

- **1.1 不可变基础设施**（主机与镜像只能由仓库中的构建代码重建，不在运行中的主机上直接修改）：凡生产主机与容器镜像，必须由代码构建（Dockerfile、IaC（基础设施即代码）配置、主机镜像脚本等）；生产主机上的配置、软件包与文件变更必须走「改代码 → 重建镜像或主机 → 发布流程」，禁止 SSH 登录生产主机手动修改。
  验收：生产主机与镜像版本可追溯到仓库提交和构建流水线记录；主机审计日志与命令历史中不存在手工安装/编辑记录。
- **1.2 版本固定**（运行时、镜像、依赖、系统包均声明精确版本并锁定）：运行时版本、基础镜像（`镜像@sha256:摘要` 或不可变精确版本标签）、依赖（锁文件）、系统包必须在仓库声明；禁止 `latest` 标签与未锁定的浮动版本范围。
  验收：仓库检索 `latest` 仅命中文档示例；CI 与新建环境使用同一锁文件得到相同依赖版本。
- **1.3 最小权限与最小暴露面**（默认拒绝，只显式放行被证明需要的端口、服务与权限）：主机与容器只开放必要端口与服务，入站默认拒绝；人类使用的主机管理账号与进程使用的服务账号必须分离，服务账号禁止交互登录。
  验收：云安全组/主机防火墙存在默认拒绝规则与端口白名单，主机 `ss -lntup` 的监听项是白名单的子集；服务账号的登录 shell 为 `nologin`。
- **1.4 可观测性**（日志、指标、健康检查、资源使用数据能被外部系统采集）：新服务在上线第一天必须接入日志、指标、健康检查与资源使用采集；细则以 [部署规范第 7 节](../deployment/standards.md) 为准。
  验收：新服务上线后日志与指标在平台可查，健康检查端点被探活，存在至少一条针对该服务的告警规则。

## 2. 运行时与基础镜像

- **2.1 托管优先**：当 PaaS、托管容器、Serverless 或托管数据库能满足需求（不需要自定义内核参数、特权容器或主机级组件）时，应当优先采用而不自建主机；确需自管主机时，必须在该服务的 `README.md` 或 ADR 中写明托管方案不满足的具体能力。
  验收：存在自管主机时能定位到上述记录；否则生产环境无自管主机。
- **2.2 基础镜像与运行阶段**（基础镜像 = `FROM` 引用的构建镜像与运行镜像）：基础镜像必须使用最小镜像（slim / alpine / distroless（仅含运行时、无包管理器与 shell 的精简镜像））；必须多阶段构建（同一 Dockerfile 多个 `FROM` 阶段，只把运行产物复制到最终阶段，模板为 deps → build → runtime 三段）；必须固定标签并附 `@sha256:` 摘要（模板在首个 `FROM` 之前用 `ARG` 声明，凭据不进入镜像）；必须以非 root 数值用户运行（模板 `USER <APP_UID>:<APP_GID>`）；必须使用只读根文件系统 + 必要 tmpfs（内存临时文件系统，重启即清空）；构建依赖与运行依赖必须分离，最终阶段不得保留编译工具链。
  验收：`docker inspect` 的 `Config.User` 为非 0 的 UID:GID；`docker run --read-only --tmpfs /tmp` 能启动并通过健康检查；最终镜像内不存在 `gcc`、`make`、`npm`、`pip` 等构建工具。
- **2.3 运行时版本声明**：应用的运行时版本必须声明在仓库文件（`.tool-versions`、toolchain 文件、`engines`、`go.mod` 的 `go` 行、`pyproject.toml` 的 `requires-python` 等）；CI、镜像构建阶段 `FROM` 标签、生产运行三处的 major.minor 版本必须一致。
  验收：CI 有版本比对步骤且通过；三处版本字符串核对一致。
- **2.4 运行时禁止清单**：单阶段构建；臃肿全量镜像；root 运行；镜像内烘焙密钥与 `.env`；依赖系统全局安装的解释器/包运行应用；镜像保留编译工具链。
  验收：Dockerfile 审查与镜像扫描（`docker history`、密钥扫描工具）均无上述项。

## 3. 容器化（强制）

- **3.1 Dockerfile 必满足项**：`Dockerfile`（或等价构建文件）必须同时满足：① 多阶段构建（≥2 个 `FROM` 阶段，最终阶段只含运行时产物）；② 基础镜像固定到摘要；③ 存在 `.dockerignore` 且排除 `.git`、依赖目录、构建产物、`.env*` 与密钥（参考 `templates/.dockerignore`）；④ 非 root 用户；⑤ 声明 `EXPOSE`；⑥ 健康检查（`HEALTHCHECK` 或编排层探针；模板为 `HEALTHCHECK --interval=30s --timeout=3s --start-period=30s --start-interval=5s --retries=3`，其中 `--start-interval` 需 BuildKit，模板首行 `# syntax=docker/dockerfile:1` 已启用）；⑦ `STOPSIGNAL SIGTERM` 且入口用 exec 形式（`ENTRYPOINT ["..."]` / `CMD ["..."]`）使 SIGTERM 直达主进程。
  验收：`docker inspect` 检查 `Config.User` 非空且非 root、`Config.ExposedPorts` 非空、`Config.Healthcheck` 存在、`Config.StopSignal` 为 `SIGTERM`；`docker stop` 在宽限期内以退出码 0 结束。
- **3.2 层缓存与供应链**：构建必须先 `COPY` 清单与锁文件并安装依赖，再 `COPY` 源码；包管理器缓存必须用 `RUN --mount=type=cache,target=<PACKAGE_CACHE_DIR>` 挂载而非写入镜像层；每次构建必须产出 SBOM 并执行漏洞扫描（制品与供应链细则见 [部署规范第 10 节](../deployment/standards.md)）。
  验收：仅修改源码时依赖安装层命中缓存不重建；镜像构建流水线日志中存在 SBOM 文件与漏洞扫描报告，高危/严重漏洞为 0 或已按规范登记豁免。
- **3.3 进程模型**：一个容器必须只运行一个主服务进程；禁止用 supervisor 等进程管理器在容器内托管多个服务；日志必须写 stdout/stderr 由平台收集；需要 PID 1 回收僵尸进程时使用 `init: true`（模板已设置），不得自写 init 脚本。
  验收：容器内 `ps` 只有主进程（及 `init: true` 注入的 init 进程）；`docker logs` 或平台日志中可读到结构化日志行。
- **3.4 本地开发**：本地依赖服务必须由 `compose.yaml`（Compose Specification，使用 `docker compose` v2 命令）提供；禁止使用已废弃的 `docker-compose` v1 命令；文件必须与 `templates/compose.yaml` 等价满足：不写顶层 `version` 字段（Compose 规范已标为 obsolete）、镜像用 `@sha256:` 摘要、数据库/缓存端口只绑定 `127.0.0.1`、健康检查 + `depends_on: condition: service_healthy`、`read_only: true` + `tmpfs: /tmp`、`cap_drop: [ALL]`、`security_opt: [no-new-privileges:true]`、`init: true`、`stop_grace_period` 与应用优雅关闭上限匹配（模板 30s）、`deploy.resources.limits` 声明 cpus/memory/pids。
  验收：`docker compose config` 退出码 0 且无 version 警告；`docker compose up` 后 `db`/`cache` 仅监听 `127.0.0.1`。
- **3.5 容器禁止清单**：`FROM ...:latest`；`apt-get upgrade` / `dist-upgrade`；密钥经 `ARG`/`ENV` 写入镜像层（构建期密钥改用 `RUN --mount=type=secret`，运行期密钥由密钥管理服务注入）；无 `.dockerignore` 时的 `COPY . .`；容器内 cron 作为唯一调度（见 6.4）。
  验收：Dockerfile 与 `.dockerignore` 审查无上述项。

## 4. 网络与边缘

- **4.1 反向代理/网关**：对外入口必须选用 Nginx 1.30+（stable，偶数次版本；2026-12 当前为 1.30.9，mainline 为 1.31.x；模板 `templates/nginx.conf` 依赖 1.29.3+ 的 `add_header_inherit` 与 1.25.1+ 的 `http2 on`）、Caddy 2、Envoy、Traefik 或云网关；必须启用 TLS 1.2+（`ssl_protocols TLSv1.2 TLSv1.3`，优先 1.3）、HTTP→HTTPS 301 重定向、HSTS 与安全响应头：CSP（内容安全策略）、`X-Content-Type-Options: nosniff`、`Referrer-Policy`、帧保护（`X-Frame-Options: DENY` 或 CSP `frame-ancestors 'none'`）。
  验收：`nginx -t` 退出码 0；`curl -sI http://<domain>` 返回 `301` 且 `Location` 为 `https://`；`openssl s_client -tls1_1` 握手失败；HTTPS 响应含全部安全响应头。
- **4.2 代理配置**：必须隐藏版本信息（Nginx `server_tokens off`）；必须复用上游连接（`upstream { keepalive 32; }` + `proxy_http_version 1.1` + `proxy_set_header Connection ""`）；必须显式设置 `client_max_body_size` 为业务上传上限（Nginx 默认 1m，模板占位 `<CLIENT_MAX_BODY_SIZE>`）；必须配置超时（模板 `proxy_connect_timeout 5s`、`proxy_send_timeout 30s`、`proxy_read_timeout 30s`）；必须启用压缩（模板 `gzip on`；Brotli 不是 Nginx 内置模块，仅在运行镜像编译了 ngx_brotli 或使用商业版时启用）；静态资源必须使用内容哈希文件名并返回 `Cache-Control: public, max-age=31536000, immutable`（模板 `/assets/`）；API 响应默认不缓存——模板未给 API 添加缓存头，应用或边缘必须为 API 响应设置 `Cache-Control: no-store`，可缓存的端点必须单独显式声明策略。
  验收：响应头 `Server` 不含版本号；`curl -I` 静态资源为哈希文件名且带 immutable；`/api/*` 响应含 `no-store`；`client_max_body_size` 出现在配置中且与产品上限一致。
- **4.3 负载均衡**：必须配置上游健康检查；会话粘滞（把同一客户端的请求固定到同一后端实例）仅在应用把会话状态保存在实例本地且未外置到共享存储或无状态令牌时启用；必须配置连接耗尽保护（上游 `max_conns`、排队/连接上限与超时之一）；后端必须多副本且跨可用区部署。
  验收：健康检查端点被探活，不健康实例被摘除；可用区数 ≥ 2；压测到上限时返回明确错误而非雪崩。
- **4.4 DNS 与证书**：切换窗口内的 DNS TTL 必须 ≤ 300s；邮件域必须配置 SPF（RFC 7208）、DKIM（RFC 6376）、DMARC（RFC 7489）记录；证书必须由 ACME（RFC 8555，自动证书管理协议）自动续期；必须监控证书到期时间，剩余有效期低于 14 天告警（项目可在运维文档中收紧阈值）。
  验收：`dig` 返回 TTL ≤ 300s；`dig TXT` 查到 SPF、DMARC，DKIM 选择器可查；续期任务存在并周期性执行；到期监控告警规则存在且已演练触发。
- **4.5 边界防护**：必须用 CDN/WAF（内容分发网络 / Web 应用防火墙）过滤 OWASP Top 10 类攻击；登录、注册、找回密码等认证端点必须配置限流与防撞库（失败次数锁定或人机校验），API 必须限流；必须配置 DDoS 防护；管理后台必须经 VPN、零信任网关或 Bastion 访问，禁止直接暴露公网。
  验收：从公网扫描管理后台端口或域名不可达；对认证端点压测触发 429 或锁定；WAF 规则集已启用。
- **4.6 内部通信**：内部服务必须走私有网络或 mTLS（双向 TLS，客户端与服务端互验证书）/服务网格；数据库、缓存、消息队列禁止公网暴露。
  验收：云安全组/防火墙对上述端口的入站规则不含 `0.0.0.0/0` 与 `::/0`；Compose 仅绑定 `127.0.0.1`；从公网探测不可达。
- **4.7 网络禁止清单**：明文 HTTP 对外；过期 TLS 配置（TLS 1.0/1.1 已由 RFC 8996 弃用，以及 RC4、3DES、SHA-1 证书）；`Access-Control-Allow-Origin: *` 且 `Access-Control-Allow-Credentials: true`；用默认端口暴露管理后台；用临时 `iptables` 命令代替可版本化防火墙规则。
  验收：TLS 扫描报告仅含 TLS 1.2/1.3 与强加密套件；CORS 配置审查通过；防火墙规则位于 IaC 或配置文件中。

## 5. 主机与系统加固

- **5.1 SSH**：SSH 必须仅允许密钥登录（`PasswordAuthentication no`、`PubkeyAuthentication yes`）；必须禁用 root 登录（`PermitRootLogin no`）；必须限制来源地址（安全组只放行运维网段，或 `AllowUsers`/`from=` 限定）；登录日志必须集中采集并审计。
  验收：`sshd -T` 输出上述值；密码登录尝试被拒并出现在认证日志中。
- **5.2 系统补丁**：系统包更新必须通过重建主机镜像或容器基础镜像完成，禁止在生产机手动执行 `apt upgrade` / `yum update`；关键安全补丁（CVSS ≥ 9.0 或列入 CISA KEV 的漏洞）必须自公告起 7 天内完成重建发布，其他高危漏洞 30 天内完成；该时限必须写入运维文档，项目可收紧。
  验收：运维文档含补丁时限；镜像构建时间戳与 CVE 修复时间可追溯。
- **5.3 账号**：主机账号必须最小权限；服务必须使用专用账号（不可交互登录、默认无 sudo）；人员账号在离职或转岗当日禁用并回收；sudo 操作必须全量审计。
  验收：账号清单与人员清单可定期核对；`/etc/sudoers` 与 `/etc/sudoers.d/` 无非必要 `NOPASSWD`；sudo 日志进入集中日志。
- **5.4 文件系统**：关键目录权限必须收紧（`/etc/shadow` 600 或 640、SSH 私钥 600、证书私钥 600）；`/tmp`、`/var/tmp`、`/dev/shm` 与数据分区必须用 `noexec`/`nosuid` 挂载；临时目录必须定期清理（`systemd-tmpfiles` 或定时任务）；日志必须轮转，或直接输出 stdout 由平台收集。
  验收：`findmnt -o TARGET,OPTIONS` 显示上述挂载选项；tmpfiles 配置存在且有执行记录；日志目录有轮转配置或无本地日志文件。
- **5.5 内核与网络参数**：当服务画像命中以下任一条件时，必须设置对应参数并写入版本化配置（`/etc/sysctl.d/*.conf`、systemd 单元 `LimitNOFILE=`）：高并发连接（`fs.file-max`/`LimitNOFILE`、`net.core.somaxconn`、`net.ipv4.tcp_max_syn_backlog`）；大量长连接或 TIME_WAIT 堆积（`net.ipv4.ip_local_port_range`、`net.ipv4.tcp_tw_reuse`）；作为路由器/NAT/容器宿主机（`net.ipv4.ip_forward`）。禁止用运行时 `sysctl -w` 作为唯一配置来源。
  验收：配置位于仓库并由镜像或 IaC 下发，重启后 `sysctl -a` 与仓库值一致。
- **5.6 时间**：主机必须启用 NTP/chrony 或 systemd-timesyncd 时间同步；主机与容器时区必须统一为 UTC。
  验收：`timedatectl` 显示 `System clock synchronized: yes` 与 `Time zone: UTC`；容器内 `TZ=UTC`。
- **5.7 基线**：主机安全基线检查必须自动化（CIS Benchmark 或 OpenSCAP、Lynis 等等价工具），复核周期必须写入运维文档（默认每季度），发现项必须有处理记录。
  验收：存在最新基线扫描报告；未修复项在技术债或工单中登记了负责人与期限。
- **5.8 主机禁止清单**：共享 root 账号；用 `nohup ... &` 裸跑生产进程；无资源限制；无磁盘/内存告警；单机本地磁盘存唯一数据副本；无备份验证。
  验收：主机审查无上述项。

## 6. 进程与服务管理

- **6.1 进程托管**：生产进程必须由容器编排（K8s / 云容器服务）或 systemd 托管；systemd 单元必须满足：`ExecStart` 使用绝对路径（systemd 虽允许无斜杠的简单文件名，但项目统一写绝对路径）、`Restart=on-failure`、设置 `RestartSec`、资源限制（`MemoryMax=`、`CPUQuota=`、`TasksMax=`、`LimitNOFILE=`）、日志进 journald（默认 `StandardOutput=journal`）、依赖顺序（`After=` + `Wants=`/`Requires=`）；禁止裸守护进程脚本。
  验收：`systemctl cat <unit>` 显示上述字段；`systemd-analyze verify <unit>` 无错误。
- **6.2 优雅关闭**：服务必须处理 SIGTERM，顺序为：停止接收新请求 → 等待进行中请求完成（设最大等待时间）→ 关闭连接池；应用内最大等待时间必须小于平台的停止宽限期——Compose 模板为 `stop_grace_period: 30s`，Docker 默认 10s（Linux）/ 30s（Windows），systemd `TimeoutStopSec` 默认 90s；超时后平台发送 SIGKILL，进程被强杀。K8s 的 `terminationGracePeriodSeconds` 与 `preStop` 见 [部署规范第 4 节](../deployment/standards.md)。
  验收：向进程发送 SIGTERM 后，进行中请求完成或返回 503，进程在宽限期内以退出码 0 结束，日志有「shutdown complete」类记录。
- **6.3 资源隔离**：容器必须设置 CPU/内存 requests 与 limits（Compose 用 `deploy.resources.limits` 的 cpus/memory/pids；K8s 用 `resources.requests/limits`）；OOM 与 CPU 限流必须告警。
  验收：资源限额已在编排文件中声明；OOM 与 CPU 限流告警规则存在且能触发。
- **6.4 定时任务**：定时任务必须由编排 Job、平台 scheduler 或集中调度器管理；任务必须幂等，且必须有失败告警与重跑机制（自动重试或文档化的手动重跑命令）；禁止以容器内 cron 作为唯一调度（仅当平台无调度能力时允许，此时日志与告警仍必须外置）。
  验收：失败任务在告警平台可见；重跑命令已写入运维文档并演练过。

## 7. 存储与备份

- **7.1 有状态数据**：有状态数据必须存放在托管数据库、对象存储或块存储；必须书面定义备份策略（RPO/RTO 数值、备份频率、保留期）并定期做恢复演练；备份与 PITR（时间点恢复）细则见 [部署规范第 5 节、第 9 节](../deployment/standards.md)。
  验收：备份策略文档含 RPO/RTO 数值；最近一次恢复演练记录在 90 天内且实测耗时满足 RPO/RTO。
- **7.2 对象存储**：存储桶默认私有，必须通过签名 URL（带签名与有效期的临时访问链接）访问；必须配置生命周期策略（按时间转冷或删除）；当满足以下任一条件时必须启用版本控制与跨区域复制：数据丢失成本高于复制成本；RTO 短于单区域故障恢复时间；合规要求保留多副本。
  验收：存储桶策略中无 `Principal: *` 的放行；生命周期规则存在；触发条件满足时有版本控制与复制配置。
- **7.3 本地磁盘**：本地磁盘只用于缓存或临时数据（`tmpfs` / K8s `emptyDir`（Pod 级临时卷，Pod 删除即清空））；禁止保存唯一数据副本。
  验收：删除任一实例的本地卷后数据仍可从持久化存储恢复。
- **7.4 密钥与证书**：密钥与证书必须存放在密钥管理服务（KMS、Vault、云 Secrets Manager）；必须按运维文档写明周期轮换，泄露时立即轮换；禁止写入镜像、代码仓库或 ConfigMap。
  验收：存在轮换记录；仓库密钥扫描与镜像扫描无命中。

## 8. 交付前自查（强制）

- [ ] 镜像多阶段、基础镜像固定摘要、非 root、不含密钥、声明 `EXPOSE`、有健康检查、有 SBOM 与漏洞扫描结果。
- [ ] 容器与进程处理 SIGTERM 优雅关闭且应用等待上限小于平台宽限期；外部调用有超时。
- [ ] TLS 1.2+、HSTS、安全响应头、CORS 白名单、ACME 续期与到期监控齐全；管理后台不可从公网直达。
- [ ] 仅必要端口对外；数据库、缓存、消息队列、内部服务与运维面不暴露公网。
- [ ] SSH 硬化、账号最小权限、补丁走镜像重建、NTP 时间同步、基线扫描定期执行。
- [ ] 日志结构化输出到 stdout/平台收集；资源限制与 OOM/限流/磁盘/内存告警已配置；定时任务有失败告警与重跑机制。
- [ ] 备份策略含 RPO/RTO 且恢复演练通过；本地磁盘无唯一数据副本。

## 本文件不定义

- CI 门禁清单、IaC、环境管理、Kubernetes 工作负载规格、数据库变更、发布与回滚、可观测性接入、SLO 与事件响应、灾难恢复演练、供应链安全与成本治理 → [deployment/standards.md](../deployment/standards.md)
- API 契约、认证授权、数据层、异步任务与进程内结构 → [backend/standards.md](../backend/standards.md)
- 数值阈值（覆盖率、变更行数、文件/函数复杂度等）、豁免流程与 Definition of Done → [quality/100k-quality-spec.md](../quality/100k-quality-spec.md)
- GitHub 仓库规则、分支保护与 CI 安全 → [platforms/github.md](../platforms/github.md)；GitLab 对应规则 → [platforms/gitlab.md](../platforms/gitlab.md)
- 各模板占位符的完整清单与生成位置只在模板头部注释中定义（`templates/Dockerfile`、`templates/.dockerignore`、`templates/compose.yaml`、`templates/nginx.conf`），本文件只描述其必须满足的约束。
