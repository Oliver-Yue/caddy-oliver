# caddy-oliver

使用 GitHub Actions 手动触发构建的多架构 Caddy Docker 镜像（支持 `linux/amd64` 与 `linux/arm64`），基于官方最新 `caddy` 镜像并通过 `xcaddy` 集成以下两个插件：

- `github.com/mholt/caddy-l4`（四层代理插件）
- `github.com/caddyserver/forwardproxy=github.com/klzgrad/forwardproxy@naive`（NaïveProxy 分支的 `forward_proxy` 插件）

## 目录结构

```text
caddy-oliver/
├── Dockerfile
├── README.md
└── .github/
    └── workflows/
        └── build-caddy.yml
```

## 手动触发构建

1. 将本项目推送到你的 GitHub 仓库（建议仓库名保持全小写，例如 `caddy-oliver`）。
2. 打开仓库页面，进入 **Actions**，在左侧选择 **Build Caddy (L4 + Naive)**。
3. 点击右侧 **Run workflow**：
   - `caddy_version` 保持默认的 `latest`（如需锁定旧版本，可填写类似 `2.10.2` 的版本号，此时不会覆盖 `:latest` 标签）。
   - 点击绿色 **Run workflow** 按钮开始构建。
4. 构建完成后，会自动推送以下标签到 GHCR（`ghcr.io`）：
   - `latest`（仅当 `caddy_version` 为 `latest` 时更新）
   - `<Caddy精确版本号>`
   - `<Caddy精确版本号>-<UTC日期>`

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
