# caddy-oliver

使用 GitHub Actions 构建的多架构 Caddy Docker 镜像（支持 `linux/amd64` 与 `linux/arm64`），支持**每天定时巡检上游按需重编**、**手动强制构建**以及 **Dependabot 自动升级 GitHub Actions**，基于官方最新 `caddy` 镜像并通过 `xcaddy` 集成以下两个插件：

- `github.com/mholt/caddy-l4`（四层代理插件）
- `github.com/caddyserver/forwardproxy=github.com/klzgrad/forwardproxy@naive`（NaïveProxy 分支的 `forward_proxy` 插件）

## 目录结构

```text
caddy-oliver/
├── Dockerfile
├── README.md
└── .github/
    ├── dependabot.yml
    └── workflows/
        └── build-caddy.yml
```

## 定时巡检与按需构建

工作流配置了每天 **UTC 20:17（北京时间次日 04:17）** 自动巡检一次（错开整点排队高峰），无状态且不产生额外的 Git 提交记录：

1. 仅拉取远端元数据（不下载镜像层），计算以下 4 项上游/构建输入的 SHA256 指纹：
   - 官方 `caddy:builder` 与 `caddy:latest` 的多架构 Manifest Digest
   - `github.com/mholt/caddy-l4` 最新稳定 `v*` 标签及其提交 SHA（若无稳定标签则回退 `HEAD`）
   - `github.com/klzgrad/forwardproxy` 的 `naive` 分支最新提交 SHA
   - 本地 `Dockerfile` 的 SHA256 校验和
2. 通过 `docker buildx imagetools inspect` 读取 GHCR 上现有 `:latest` 镜像的 OCI Label `io.caddy-oliver.upstream-fingerprint` 并与最新指纹比对：
   - 若指纹一致，跳过构建并直接结束（会在 Actions Summary 中展示巡检对比表）。
   - 若 Docker Hub 官方发版窗口期内 `caddy:builder` 与 `caddy:latest` 的 `CADDY_VERSION` 短暂不一致，也会自动跳过并等待下次巡检。
   - 若指纹变化（或首次构建尚未推送 `:latest`），则按巡检解析出的精确 Digest / 标签 / 提交 SHA 执行多架构编译与推送，并写入最新的指纹标签。

> 说明：对于公开仓库，GitHub 会在连续 60 天无代码提交时自动暂停 `schedule` 定时任务；届时前往仓库 **Actions** 页面重新启用即可。

## 手动触发构建

手动触发 **Run workflow** 会**无条件强制重新构建**（即使上游指纹未变化），同时刷新镜像中的 `io.caddy-oliver.upstream-fingerprint` 等元数据标签。

1. 将本项目推送到你的 GitHub 仓库（建议仓库名保持全小写，例如 `caddy-oliver`）。
2. 打开仓库页面，进入 **Actions**，在左侧选择 **Build Caddy (L4 + Naive)**。
3. 点击右侧 **Run workflow**：
   - `caddy_version` 保持默认的 `latest`（如需锁定旧版本，可填写类似 `2.10.2` 的版本号，此时不会覆盖 `:latest` 标签）。
   - 点击绿色 **Run workflow** 按钮开始构建。
4. 构建完成后，会自动推送以下标签到 GHCR（`ghcr.io`）：
   - `latest`（仅当 `caddy_version` 为 `latest` 时更新）
   - `<Caddy精确版本号>`
   - `<Caddy精确版本号>-<UTC日期>`

## 自动更新 GitHub Actions（Dependabot）

仓库包含 [`.github/dependabot.yml`](.github/dependabot.yml)，每周一 **04:00（Asia/Shanghai）** 自动检查 `.github/workflows/` 中引用的 GitHub Actions 是否有新版本，并在有更新时自动提交 Pull Request。

## 首次使用：将 GHCR 镜像设为公开

GHCR 首次推送的镜像包默认为 **Private（私有）**。若希望在服务器上直接免登录拉取，请执行一次以下操作：

1. 在仓库主页右侧边栏找到 **Packages**，点击 `caddy-oliver`。
2. 进入右侧 **Package settings**，滚动到底部 **Danger Zone**，点击 **Change visibility**。
3. 选择 **Public**，按提示输入包名确认。

## 使用镜像

将下方 `<你的GitHub用户名>` 替换为全小写的 GitHub 用户名：

### 拉取并验证插件

```bash
docker pull ghcr.io/<你的GitHub用户名>/caddy-oliver:latest
docker run --rm ghcr.io/<你的GitHub用户名>/caddy-oliver:latest caddy version
docker run --rm ghcr.io/<你的GitHub用户名>/caddy-oliver:latest caddy list-modules --packages --versions --skip-standard
```

### 查看镜像内置的上游指纹与来源元数据

```bash
docker buildx imagetools inspect ghcr.io/<你的GitHub用户名>/caddy-oliver:latest --format '{{json .Image}}' | jq '(.["linux/amd64"].config.Labels // .config.Labels // {}) | with_entries(select(.key | startswith("io.caddy-oliver.")))'
```

### `docker-compose.yml` 示例

```yaml
services:
  caddy:
    image: ghcr.io/<你的GitHub用户名>/caddy-oliver:latest
    container_name: caddy
    restart: unless-stopped
    ports:
      - "80:80"
      - "443:443"
      - "443:443/udp"
    volumes:
      - ./Caddyfile:/etc/caddy/Caddyfile:ro
      - ./site:/srv:ro
      - ./data:/data
      - ./config:/config
```
