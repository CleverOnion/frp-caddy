# 自定义服务名指南

当系统中已经存在 FRP 服务，或者需要运行多个 FRP 实例时，可以使用 `SERVICE_NAME` 环境变量自定义 systemd 服务名称。

## 🎯 使用场景

### 场景 1：系统中已有 FRP 服务

如果你的系统中已经安装了 FRP（使用默认的 `frps` 或 `frpc` 服务名），想要安装新的 FRP 实例而不影响现有服务：

```bash
# 安装新的 FRP 服务端（使用自定义服务名）
export SERVICE_NAME="frps-new"
export BIND_PORT=17000
export AUTH_TOKEN="new_token_123"
sudo ./install-frps.sh

# 现在你有两个 FRP 服务端：
# - frps (原有服务)
# - frps-new (新安装的服务)
```

### 场景 2：多个 FRP 客户端实例

在同一台内网机器上运行多个 FRP 客户端，连接到不同的服务端或代理不同的服务：

```bash
# 第一个客户端：代理 Web 应用
export SERVICE_NAME="frpc-web"
export SERVER_ADDR="vps1.example.com"
export AUTH_TOKEN="token1"
export CUSTOM_DOMAIN="app.example.com"
export LOCAL_PORT="3000"
sudo ./install-frpc.sh

# 第二个客户端：代理 API 服务
export SERVICE_NAME="frpc-api"
export SERVER_ADDR="vps2.example.com"
export AUTH_TOKEN="token2"
export CUSTOM_DOMAIN="api.example.com"
export LOCAL_PORT="8080"
sudo ./install-frpc.sh

# 第三个客户端：SSH 穿透
export SERVICE_NAME="frpc-ssh"
export SERVER_ADDR="vps1.example.com"
export AUTH_TOKEN="token1"
export PROXY_TYPE="tcp"
export PROXY_NAME="ssh"
export LOCAL_PORT="22"
export REMOTE_PORT="6000"
sudo ./install-frpc.sh
```

### 场景 3：测试环境与生产环境隔离

在同一台 VPS 上运行测试和生产两套 FRP 服务：

```bash
# 生产环境
export SERVICE_NAME="frps-prod"
export BIND_PORT=7000
export VHOST_HTTP_PORT=8080
export AUTH_TOKEN="prod_token"
sudo ./install-frps.sh

# 测试环境
export SERVICE_NAME="frps-test"
export BIND_PORT=17000
export VHOST_HTTP_PORT=18080
export AUTH_TOKEN="test_token"
sudo ./install-frps.sh
```

## 📋 完整示例

### 示例 1：多租户场景

为不同的客户部署独立的 FRP 服务：

```bash
# 客户 A 的服务
export SERVICE_NAME="frps-client-a"
export BIND_PORT=7001
export VHOST_HTTP_PORT=8081
export AUTH_TOKEN="client_a_token"
sudo ./install-frps.sh

# 客户 B 的服务
export SERVICE_NAME="frps-client-b"
export BIND_PORT=7002
export VHOST_HTTP_PORT=8082
export AUTH_TOKEN="client_b_token"
sudo ./install-frps.sh

# 管理各个服务
systemctl status frps-client-a
systemctl status frps-client-b
journalctl -u frps-client-a -f
journalctl -u frps-client-b -f
```

### 示例 2：Caddy + FRP 自定义服务名

```bash
# 使用自定义服务名部署 Caddy + FRP
export SERVICE_NAME="frps-https"
export DOMAINS="app.example.com,api.example.com"
export EMAIL="admin@example.com"
export BIND_PORT=7000
export AUTH_TOKEN="my_token"
sudo ./install-caddy-frps.sh

# 服务管理
systemctl status frps-https
systemctl status caddy
journalctl -u frps-https -f
```

## 🔍 服务冲突检测

脚本会自动检测服务名是否已存在：

```bash
export SERVICE_NAME="frps"
sudo ./install-frps.sh
```

如果 `frps.service` 已存在，脚本会提示：

```
[WARN] 服务 frps.service 已存在
是否覆盖现有服务？(y/N)
```

- 选择 `y`：停止并覆盖现有服务
- 选择 `N`：取消安装，提示使用不同的 `SERVICE_NAME`

## 📂 服务文件位置

自定义服务名后，systemd 服务文件的位置：

```
/etc/systemd/system/${SERVICE_NAME}.service
```

例如：
- `SERVICE_NAME=frps-new` → `/etc/systemd/system/frps-new.service`
- `SERVICE_NAME=frpc-app1` → `/etc/systemd/system/frpc-app1.service`

## 🛠️ 管理自定义服务

### 查看服务状态

```bash
systemctl status ${SERVICE_NAME}

# 示例
systemctl status frps-new
systemctl status frpc-app1
```

### 启动/停止/重启服务

```bash
systemctl start ${SERVICE_NAME}
systemctl stop ${SERVICE_NAME}
systemctl restart ${SERVICE_NAME}

# 示例
systemctl start frps-new
systemctl restart frpc-app1
```

### 查看日志

```bash
journalctl -u ${SERVICE_NAME} -f
journalctl -u ${SERVICE_NAME} -n 100
journalctl -u ${SERVICE_NAME} --since today

# 示例
journalctl -u frps-new -f
journalctl -u frpc-app1 -n 100
```

### 启用/禁用开机自启

```bash
systemctl enable ${SERVICE_NAME}
systemctl disable ${SERVICE_NAME}

# 示例
systemctl enable frps-new
systemctl disable frpc-app1
```

## 📊 查看所有 FRP 服务

列出系统中所有的 FRP 服务：

```bash
# 查看所有 frps 服务
systemctl list-units 'frps*' --all

# 查看所有 frpc 服务
systemctl list-units 'frpc*' --all

# 查看所有 FRP 相关服务
systemctl list-units 'frp*' --all
```

## 🗑️ 卸载自定义服务

```bash
# 停止并禁用服务
sudo systemctl stop ${SERVICE_NAME}
sudo systemctl disable ${SERVICE_NAME}

# 删除服务文件
sudo rm -f /etc/systemd/system/${SERVICE_NAME}.service

# 重载 systemd
sudo systemctl daemon-reload

# 示例
sudo systemctl stop frps-new
sudo systemctl disable frps-new
sudo rm -f /etc/systemd/system/frps-new.service
sudo systemctl daemon-reload
```

## ⚠️ 注意事项

### 1. 服务名命名规范

- 只能包含字母、数字、连字符 `-` 和下划线 `_`
- 不能以数字开头
- 建议使用有意义的名称，如 `frps-prod`、`frpc-app1`

### 2. 端口冲突

使用不同的服务名时，确保端口不冲突：

```bash
# 服务 1
export SERVICE_NAME="frps-1"
export BIND_PORT=7000
export VHOST_HTTP_PORT=8080

# 服务 2（使用不同端口）
export SERVICE_NAME="frps-2"
export BIND_PORT=7001
export VHOST_HTTP_PORT=8081
```

### 3. 配置文件位置

所有 FRP 实例共享相同的配置文件位置：
- `/etc/frp/frps.toml`
- `/etc/frp/frpc.toml`

如果需要运行多个实例，建议：
1. 使用不同的配置文件路径
2. 手动修改服务文件中的 `ExecStart` 参数

示例：

```bash
# 创建独立的配置目录
sudo mkdir -p /etc/frp-new

# 复制配置文件
sudo cp /etc/frp/frps.toml /etc/frp-new/frps.toml

# 修改服务文件
sudo nano /etc/systemd/system/frps-new.service

# 将 ExecStart 修改为：
ExecStart=/usr/local/bin/frps -c /etc/frp-new/frps.toml

# 重载并重启
sudo systemctl daemon-reload
sudo systemctl restart frps-new
```

## 💡 最佳实践

### 1. 使用描述性服务名

```bash
# ✅ 好的命名
frps-prod
frps-test
frpc-web-app
frpc-api-service
frps-client-acme

# ❌ 不好的命名
frps1
frps2
test
my-service
```

### 2. 记录服务配置

创建一个配置清单文件：

```bash
# /etc/frp/services.txt
frps-prod: port=7000, vhost=8080, token=xxx
frps-test: port=17000, vhost=18080, token=yyy
frpc-web: server=vps1, domain=app.example.com
frpc-api: server=vps2, domain=api.example.com
```

### 3. 使用脚本批量管理

```bash
#!/bin/bash
# manage-frp-services.sh

SERVICES=("frps-prod" "frps-test" "frpc-web" "frpc-api")

case "$1" in
    status)
        for svc in "${SERVICES[@]}"; do
            echo "=== $svc ==="
            systemctl status $svc --no-pager
        done
        ;;
    restart)
        for svc in "${SERVICES[@]}"; do
            echo "Restarting $svc..."
            systemctl restart $svc
        done
        ;;
    logs)
        for svc in "${SERVICES[@]}"; do
            echo "=== $svc logs ==="
            journalctl -u $svc -n 10 --no-pager
        done
        ;;
    *)
        echo "Usage: $0 {status|restart|logs}"
        exit 1
        ;;
esac
```

## 📚 相关文档

- [README.md](./README.md) - 完整使用指南
- [MULTI-DOMAIN.md](./MULTI-DOMAIN.md) - 多域名配置指南
- [examples/usage-examples.sh](./examples/usage-examples.sh) - 使用场景示例
