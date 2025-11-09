# 多域名配置指南

`install-caddy-frps.sh` 脚本现已支持一次性配置多个域名，Caddy 会自动为每个域名申请独立的 HTTPS 证书。

## 🎯 使用方法

### 方式 1：逗号分隔

```bash
export DOMAINS="app.example.com,api.example.com,admin.example.com"
export EMAIL="admin@example.com"
sudo ./install-caddy-frps.sh
```

### 方式 2：空格分隔

```bash
export DOMAINS="app.example.com api.example.com admin.example.com"
export EMAIL="admin@example.com"
sudo ./install-caddy-frps.sh
```

## 📋 完整示例

### 1. VPS 端配置

```bash
# 配置 3 个域名
export DOMAINS="app.example.com,api.example.com,admin.example.com"
export EMAIL="admin@example.com"
export AUTH_TOKEN="my_secure_token_123"

# 运行安装脚本
sudo ./install-caddy-frps.sh
```

脚本会自动：
- ✅ 检查所有域名的 DNS 解析
- ✅ 为每个域名生成独立的 Caddy 配置块
- ✅ 为每个域名创建独立的日志文件
- ✅ Caddy 自动为每个域名申请 HTTPS 证书

### 2. 内网端配置

在内网机器上配置对应的 FRP 客户端代理：

```bash
# 第一个服务（app.example.com）
export SERVER_ADDR="your.vps.ip"
export AUTH_TOKEN="my_secure_token_123"
export PROXY_NAME="web-app"
export CUSTOM_DOMAIN="app.example.com"
export LOCAL_PORT="3000"
sudo ./install-frpc.sh
```

然后编辑 `/etc/frp/frpc.toml` 添加其他域名的代理：

```toml
# 已有的配置...

# API 服务
[[proxies]]
name = "api"
type = "http"
localIP = "127.0.0.1"
localPort = 8080
customDomains = ["api.example.com"]

# 管理后台
[[proxies]]
name = "admin"
type = "http"
localIP = "127.0.0.1"
localPort = 9000
customDomains = ["admin.example.com"]
```

重启 FRP 客户端：

```bash
sudo systemctl restart frpc
```

## 🔍 生成的配置文件

### Caddy 配置 (`/etc/caddy/Caddyfile`)

```
{
    email admin@example.com
}

# 域名配置: app.example.com
app.example.com {
    reverse_proxy localhost:8080 {
        header_up Host {host}
        header_up X-Real-IP {remote_host}
        header_up X-Forwarded-For {remote_host}
        header_up X-Forwarded-Proto {scheme}
    }
    
    log {
        output file /var/log/caddy/app.example.com.log
        format console
    }
}

# 域名配置: api.example.com
api.example.com {
    reverse_proxy localhost:8080 {
        header_up Host {host}
        header_up X-Real-IP {remote_host}
        header_up X-Forwarded-For {remote_host}
        header_up X-Forwarded-Proto {scheme}
    }
    
    log {
        output file /var/log/caddy/api.example.com.log
        format console
    }
}

# 域名配置: admin.example.com
admin.example.com {
    reverse_proxy localhost:8080 {
        header_up Host {host}
        header_up X-Real-IP {remote_host}
        header_up X-Forwarded-For {remote_host}
        header_up X-Forwarded-Proto {scheme}
    }
    
    log {
        output file /var/log/caddy/admin.example.com.log
        format console
    }
}
```

### FRP 客户端配置 (`/etc/frp/frpc.toml`)

```toml
serverAddr = "your.vps.ip"
serverPort = 7000

auth.method = "token"
auth.token = "my_secure_token_123"

log.to = "/var/log/frp/frpc.log"
log.level = "info"
log.maxDays = 7

# Web 应用
[[proxies]]
name = "web-app"
type = "http"
localIP = "127.0.0.1"
localPort = 3000
customDomains = ["app.example.com"]

# API 服务
[[proxies]]
name = "api"
type = "http"
localIP = "127.0.0.1"
localPort = 8080
customDomains = ["api.example.com"]

# 管理后台
[[proxies]]
name = "admin"
type = "http"
localIP = "127.0.0.1"
localPort = 9000
customDomains = ["admin.example.com"]
```

## 📊 日志文件位置

每个域名都有独立的日志文件：

```
/var/log/caddy/
├── app.example.com.log
├── api.example.com.log
└── admin.example.com.log
```

查看特定域名的日志：

```bash
tail -f /var/log/caddy/app.example.com.log
```

## ✅ 验证配置

### 1. 检查 Caddy 配置

```bash
# 查看配置文件
cat /etc/caddy/Caddyfile

# 验证配置语法
caddy validate --config /etc/caddy/Caddyfile

# 查看 Caddy 状态
systemctl status caddy
```

### 2. 检查证书申请

```bash
# 查看 Caddy 日志
journalctl -u caddy -f

# 证书存储位置
ls -la /var/lib/caddy/.local/share/caddy/certificates/
```

### 3. 测试访问

```bash
# 测试 HTTPS 连接
curl -I https://app.example.com
curl -I https://api.example.com
curl -I https://admin.example.com
```

## 🔧 添加新域名

如果需要添加新域名，有两种方式：

### 方式 1：重新运行脚本（推荐）

```bash
# 添加新域名到列表
export DOMAINS="app.example.com,api.example.com,admin.example.com,new.example.com"
export EMAIL="admin@example.com"
sudo ./install-caddy-frps.sh
```

脚本会自动备份原配置并生成新配置。

### 方式 2：手动编辑配置

编辑 `/etc/caddy/Caddyfile`，添加新域名配置块：

```
new.example.com {
    reverse_proxy localhost:8080 {
        header_up Host {host}
        header_up X-Real-IP {remote_host}
        header_up X-Forwarded-For {remote_host}
        header_up X-Forwarded-Proto {scheme}
    }
    
    log {
        output file /var/log/caddy/new.example.com.log
        format console
    }
}
```

重载 Caddy：

```bash
sudo systemctl reload caddy
```

## ❓ 常见问题

### Q1: 域名解析失败怎么办？

脚本会检查每个域名的 DNS 解析，如果失败会提示。确保所有域名的 A 记录都指向 VPS IP：

```
app.example.com    →  A  →  1.2.3.4
api.example.com    →  A  →  1.2.3.4
admin.example.com  →  A  →  1.2.3.4
```

### Q2: 证书申请失败？

常见原因：
1. 域名解析未生效（等待 DNS 传播）
2. 80/443 端口未开放
3. 防火墙阻止了 Let's Encrypt 验证

查看详细错误：
```bash
journalctl -u caddy -n 100
```

### Q3: 如何限制某个域名的访问？

编辑对应域名的配置块，添加 IP 白名单或基本认证：

```
admin.example.com {
    # IP 白名单
    @allowed {
        remote_ip 1.2.3.4 5.6.7.8
    }
    
    handle @allowed {
        reverse_proxy localhost:8080 {
            header_up Host {host}
        }
    }
    
    handle {
        respond "Access Denied" 403
    }
}
```

### Q4: 不同域名可以指向不同的内网服务吗？

可以！在 FRP 客户端配置中，为每个域名指定不同的 `localPort`：

```toml
[[proxies]]
name = "web-app"
type = "http"
localIP = "127.0.0.1"
localPort = 3000  # Web 应用端口
customDomains = ["app.example.com"]

[[proxies]]
name = "api"
type = "http"
localIP = "127.0.0.1"
localPort = 8080  # API 服务端口
customDomains = ["api.example.com"]
```

### Q5: 可以混合使用不同的内网机器吗？

可以！在不同的内网机器上运行 FRP 客户端，使用相同的 `SERVER_ADDR` 和 `AUTH_TOKEN`，但配置不同的域名：

**内网机器 A**：
```bash
export CUSTOM_DOMAIN="app.example.com"
export LOCAL_PORT="3000"
sudo ./install-frpc.sh
```

**内网机器 B**：
```bash
export CUSTOM_DOMAIN="api.example.com"
export LOCAL_PORT="8080"
sudo ./install-frpc.sh
```

## 📚 相关文档

- [README.md](./README.md) - 完整使用指南
- [examples/usage-examples.sh](./examples/usage-examples.sh) - 使用场景示例
- [examples/Caddyfile](./examples/Caddyfile) - Caddy 配置模板
