#!/bin/bash
# Caddy + FRP 集成安装脚本（HTTPS 场景）
# 用途：在公网 VPS 上部署 Caddy + FRP，实现自动 HTTPS 证书管理

set -e

# 配置变量
FRP_VERSION="${FRP_VERSION:-0.65.0}"
FRP_ARCH="${FRP_ARCH:-linux_amd64}"
SERVICE_NAME="${SERVICE_NAME:-frps}"  # systemd 服务名称
BIND_PORT="${BIND_PORT:-7000}"
VHOST_HTTP_PORT="${VHOST_HTTP_PORT:-8080}"  # Caddy 转发到此端口
AUTH_TOKEN="${AUTH_TOKEN:-}"
DOMAINS="${DOMAINS:-}"  # 多个域名，用空格或逗号分隔
EMAIL="${EMAIL:-}"  # Let's Encrypt 邮箱（可选）

# 颜色输出
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m'

log_info() {
    echo -e "${GREEN}[INFO]${NC} $1"
}

log_warn() {
    echo -e "${YELLOW}[WARN]${NC} $1"
}

log_error() {
    echo -e "${RED}[ERROR]${NC} $1"
}

# 检查是否为 root 用户
check_root() {
    if [ "$EUID" -ne 0 ]; then
        log_error "请使用 root 用户或 sudo 运行此脚本"
        exit 1
    fi
}

# 检查必需参数
check_params() {
    if [ -z "$DOMAINS" ]; then
        log_error "必须设置 DOMAINS 环境变量（您的域名）"
        echo "示例（单个域名）: export DOMAINS=app.yourdomain.com"
        echo "示例（多个域名）: export DOMAINS='app.yourdomain.com,api.yourdomain.com'"
        echo "示例（多个域名）: export DOMAINS='app.yourdomain.com api.yourdomain.com'"
        exit 1
    fi
    
    # 将逗号分隔转换为空格分隔
    DOMAINS=$(echo "$DOMAINS" | tr ',' ' ')
    
    log_info "检查域名解析..."
    local all_ok=true
    for domain in $DOMAINS; do
        if ! host "$domain" > /dev/null 2>&1; then
            log_warn "域名 ${domain} 解析失败，请确保 DNS 记录已正确配置"
            all_ok=false
        else
            log_info "域名 ${domain} 解析正常"
        fi
    done
    
    if [ "$all_ok" = false ]; then
        log_warn "部分域名解析失败，Caddy 需要域名解析正确才能获取 HTTPS 证书"
        read -p "是否继续安装？(y/N) " -n 1 -r
        echo
        if [[ ! $REPLY =~ ^[Yy]$ ]]; then
            exit 1
        fi
    fi
}

# 检测系统类型
detect_os() {
    if [ -f /etc/os-release ]; then
        . /etc/os-release
        OS=$ID
        VERSION=$VERSION_ID
    else
        log_error "无法检测系统类型"
        exit 1
    fi
    log_info "检测到系统: $OS $VERSION"
}

# 安装 Caddy
install_caddy() {
    log_info "开始安装 Caddy..."
    
    case $OS in
        ubuntu|debian)
            log_info "使用 apt 安装 Caddy..."
            apt install -y debian-keyring debian-archive-keyring apt-transport-https curl
            curl -1sLf 'https://dl.cloudsmith.io/public/caddy/stable/gpg.key' | gpg --dearmor -o /usr/share/keyrings/caddy-archive-keyring.gpg
            curl -1sLf 'https://dl.cloudsmith.io/public/caddy/stable/debian.deb.txt' | tee /etc/apt/sources.list.d/caddy-stable.list
            apt update
            apt install -y caddy
            ;;
        centos|rhel|fedora)
            log_info "使用 yum/dnf 安装 Caddy..."
            dnf install -y 'dnf-command(copr)' || yum install -y yum-plugin-copr
            dnf copr enable @caddy/caddy -y || yum copr enable @caddy/caddy -y
            dnf install -y caddy || yum install -y caddy
            ;;
        *)
            log_error "不支持的系统类型: $OS"
            exit 1
            ;;
    esac
    
    log_info "Caddy 安装完成"
}

# 安装 FRP
install_frp() {
    log_info "开始安装 FRP v${FRP_VERSION}..."
    
    local download_url="https://github.com/fatedier/frp/releases/download/v${FRP_VERSION}/frp_${FRP_VERSION}_${FRP_ARCH}.tar.gz"
    local tmp_dir="/tmp/frp_install"
    
    mkdir -p "$tmp_dir"
    cd "$tmp_dir"
    
    log_info "下载 FRP..."
    wget -q --show-progress "$download_url" -O frp.tar.gz
    
    log_info "解压文件..."
    tar -zxf frp.tar.gz
    cd "frp_${FRP_VERSION}_${FRP_ARCH}"
    
    log_info "安装 frps 到系统路径..."
    cp frps /usr/local/bin/
    chmod +x /usr/local/bin/frps
    
    mkdir -p /etc/frp
    
    log_info "清理临时文件..."
    cd /
    rm -rf "$tmp_dir"
    
    log_info "FRP 安装完成"
}

# 生成 FRP 配置
generate_frp_config() {
    log_info "生成 FRP 服务端配置文件..."
    
    if [ -z "$AUTH_TOKEN" ]; then
        log_warn "未设置 AUTH_TOKEN，将生成随机 token"
        AUTH_TOKEN=$(openssl rand -hex 16)
        log_info "生成的 Token: ${AUTH_TOKEN}"
        echo "$AUTH_TOKEN" > /etc/frp/token.txt
        log_info "Token 已保存到 /etc/frp/token.txt"
    fi
    
    cat > /etc/frp/frps.toml <<EOF
# FRP 服务端配置文件（Caddy 集成模式）
# 生成时间: $(date)

# 客户端连接端口
bindPort = ${BIND_PORT}

# 认证配置
auth.method = "token"
auth.token = "${AUTH_TOKEN}"

# HTTP 虚拟主机端口（接收 Caddy 转发的流量）
# 注意：此端口仅监听 localhost，不对外暴露
vhostHTTPPort = ${VHOST_HTTP_PORT}

# 日志配置
log.to = "/var/log/frp/frps.log"
log.level = "info"
log.maxDays = 7

EOF

    mkdir -p /var/log/frp
    log_info "FRP 配置文件已生成: /etc/frp/frps.toml"
}

# 生成 Caddy 配置
generate_caddy_config() {
    log_info "生成 Caddy 配置文件..."
    
    # 备份原配置
    if [ -f /etc/caddy/Caddyfile ]; then
        cp /etc/caddy/Caddyfile /etc/caddy/Caddyfile.backup.$(date +%s)
        log_info "已备份原配置文件"
    fi
    
    cat > /etc/caddy/Caddyfile <<EOF
# Caddy 配置文件（FRP 集成模式）
# 生成时间: $(date)

# 自动 HTTPS 配置
{
    # 全局选项
EOF

    if [ -n "$EMAIL" ]; then
        echo "    email ${EMAIL}" >> /etc/caddy/Caddyfile
    fi

    echo "}" >> /etc/caddy/Caddyfile
    echo "" >> /etc/caddy/Caddyfile
    
    # 为每个域名生成配置块
    log_info "配置域名: $DOMAINS"
    for domain in $DOMAINS; do
        log_info "  - 添加域名: ${domain}"
        cat >> /etc/caddy/Caddyfile <<EOF
# 域名配置: ${domain}
${domain} {
    # Caddy 会自动处理 HTTPS 证书（Let's Encrypt）
    
    # 反向代理到 FRP 的 vhostHTTPPort
    reverse_proxy localhost:${VHOST_HTTP_PORT} {
        # 保持原始 Host 头，FRP 需要此信息来路由请求
        header_up Host {host}
        
        # 传递真实客户端 IP
        header_up X-Real-IP {remote_host}
        header_up X-Forwarded-For {remote_host}
        header_up X-Forwarded-Proto {scheme}
    }
    
    # 日志配置
    log {
        output file /var/log/caddy/${domain}.log
        format console
    }
}

EOF
    done
    
    echo "# Caddy 会自动监听 80 端口并重定向到 HTTPS (443)" >> /etc/caddy/Caddyfile

    mkdir -p /var/log/caddy
    log_info "Caddy 配置文件已生成: /etc/caddy/Caddyfile"
}

# 创建 FRP systemd 服务
create_frp_service() {
    log_info "创建 FRP systemd 服务: ${SERVICE_NAME}.service"
    
    # 检查服务是否已存在
    if systemctl list-unit-files | grep -q "^${SERVICE_NAME}.service"; then
        log_warn "服务 ${SERVICE_NAME}.service 已存在"
        read -p "是否覆盖现有服务？(y/N) " -n 1 -r
        echo
        if [[ ! $REPLY =~ ^[Yy]$ ]]; then
            log_error "安装已取消。请使用不同的 SERVICE_NAME"
            exit 1
        fi
        log_info "停止现有服务..."
        systemctl stop ${SERVICE_NAME} 2>/dev/null || true
        systemctl disable ${SERVICE_NAME} 2>/dev/null || true
    fi
    
    cat > /etc/systemd/system/${SERVICE_NAME}.service <<EOF
[Unit]
Description=FRP Server Service
After=network.target
Wants=network.target

[Service]
Type=simple
Restart=on-failure
RestartSec=5s
ExecStart=/usr/local/bin/frps -c /etc/frp/frps.toml
LimitNOFILE=1048576

[Install]
WantedBy=multi-user.target
EOF

    systemctl daemon-reload
    log_info "FRP systemd 服务已创建"
}

# 配置防火墙
configure_firewall() {
    log_info "配置防火墙规则..."
    
    if command -v ufw &> /dev/null; then
        log_info "检测到 UFW 防火墙"
        ufw allow 80/tcp comment 'HTTP'
        ufw allow 443/tcp comment 'HTTPS'
        ufw allow ${BIND_PORT}/tcp comment 'FRP Server'
    elif command -v firewall-cmd &> /dev/null; then
        log_info "检测到 firewalld 防火墙"
        firewall-cmd --permanent --add-service=http
        firewall-cmd --permanent --add-service=https
        firewall-cmd --permanent --add-port=${BIND_PORT}/tcp
        firewall-cmd --reload
    else
        log_warn "未检测到防火墙，请手动开放以下端口："
        log_warn "  - 80/tcp (HTTP)"
        log_warn "  - 443/tcp (HTTPS)"
        log_warn "  - ${BIND_PORT}/tcp (FRP 服务端口)"
    fi
}

# 启动服务
start_services() {
    log_info "启动服务..."
    
    # 启动 FRP
    systemctl enable ${SERVICE_NAME}
    systemctl start ${SERVICE_NAME}
    
    # 启动 Caddy
    systemctl enable caddy
    systemctl restart caddy
    
    sleep 3
    
    # 检查服务状态
    if systemctl is-active --quiet ${SERVICE_NAME}; then
        log_info "FRP 服务启动成功"
    else
        log_error "FRP 服务启动失败，请检查日志: journalctl -u ${SERVICE_NAME} -n 50"
    fi
    
    if systemctl is-active --quiet caddy; then
        log_info "Caddy 服务启动成功"
    else
        log_error "Caddy 服务启动失败，请检查日志: journalctl -u caddy -n 50"
    fi
}

# 显示安装信息
show_info() {
    echo ""
    echo "=========================================="
    log_info "Caddy + FRP 安装完成！"
    echo "=========================================="
    echo ""
    echo "配置信息："
    echo "  - 域名数量: $(echo $DOMAINS | wc -w)"
    for domain in $DOMAINS; do
        echo "    * ${domain}"
    done
    echo "  - FRP 服务端口: ${BIND_PORT}"
    echo "  - FRP Vhost 端口: ${VHOST_HTTP_PORT} (内部)"
    echo "  - 认证 Token: ${AUTH_TOKEN}"
    echo ""
    echo "服务名称："
    echo "  - FRP: ${SERVICE_NAME}"
    echo "  - Caddy: caddy"
    echo ""
    echo "配置文件："
    echo "  - FRP: /etc/frp/frps.toml"
    echo "  - Caddy: /etc/caddy/Caddyfile"
    echo ""
    echo "日志文件："
    echo "  - FRP: /var/log/frp/frps.log"
    for domain in $DOMAINS; do
        echo "  - Caddy (${domain}): /var/log/caddy/${domain}.log"
    done
    echo ""
    echo "常用命令："
    echo "  - 查看 FRP 状态: systemctl status ${SERVICE_NAME}"
    echo "  - 查看 Caddy 状态: systemctl status caddy"
    echo "  - 查看 FRP 日志: journalctl -u ${SERVICE_NAME} -f"
    echo "  - 查看 Caddy 日志: journalctl -u caddy -f"
    echo "  - 重启 FRP: systemctl restart ${SERVICE_NAME}"
    echo "  - 重启 Caddy: systemctl restart caddy"
    echo ""
    echo "客户端配置示例："
    echo "-----------------------------------"
    echo "serverAddr = \"$(hostname -I | awk '{print $1}')\""
    echo "serverPort = ${BIND_PORT}"
    echo "auth.method = \"token\""
    echo "auth.token = \"${AUTH_TOKEN}\""
    echo ""
    
    # 为每个域名生成示例配置
    local count=1
    for domain in $DOMAINS; do
        echo "# 代理 ${count}: ${domain}"
        echo "[[proxies]]"
        echo "name = \"web-app-${count}\""
        echo "type = \"http\""
        echo "localIP = \"127.0.0.1\""
        echo "localPort = 808${count}  # 修改为实际端口"
        echo "customDomains = [\"${domain}\"]"
        echo ""
        count=$((count + 1))
    done
    echo "-----------------------------------"
    echo ""
    log_info "访问地址："
    for domain in $DOMAINS; do
        echo "  - https://${domain}"
    done
    echo ""
    log_warn "首次访问时 Caddy 会自动申请 HTTPS 证书，可能需要几秒钟"
    echo ""
}

# 主函数
main() {
    log_info "Caddy + FRP 集成安装脚本 v1.0"
    log_info "FRP 版本: ${FRP_VERSION}"
    echo ""
    
    check_root
    check_params
    detect_os
    install_caddy
    install_frp
    generate_frp_config
    generate_caddy_config
    create_frp_service
    configure_firewall
    start_services
    show_info
}

# 运行主函数
main
