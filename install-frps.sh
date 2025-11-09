#!/bin/bash
# FRP 服务端安装脚本（独立使用，不依赖 Caddy）
# 用途：在公网 VPS 上部署 FRP 服务端，支持 HTTP/HTTPS 虚拟主机

set -e

# 配置变量
FRP_VERSION="${FRP_VERSION:-0.65.0}"
FRP_ARCH="${FRP_ARCH:-linux_amd64}"
SERVICE_NAME="${SERVICE_NAME:-frps}"  # systemd 服务名称
BIND_PORT="${BIND_PORT:-7000}"
VHOST_HTTP_PORT="${VHOST_HTTP_PORT:-80}"
VHOST_HTTPS_PORT="${VHOST_HTTPS_PORT:-443}"
AUTH_TOKEN="${AUTH_TOKEN:-}"
DASHBOARD_PORT="${DASHBOARD_PORT:-7500}"
DASHBOARD_USER="${DASHBOARD_USER:-admin}"
DASHBOARD_PASSWORD="${DASHBOARD_PASSWORD:-}"

# 颜色输出
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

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

# 下载并安装 FRP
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

# 生成配置文件
generate_config() {
    log_info "生成 FRP 服务端配置文件..."
    
    if [ -z "$AUTH_TOKEN" ]; then
        log_warn "未设置 AUTH_TOKEN，将生成随机 token"
        AUTH_TOKEN=$(openssl rand -hex 16)
        log_info "生成的 Token: ${AUTH_TOKEN}"
        echo "$AUTH_TOKEN" > /etc/frp/token.txt
        log_info "Token 已保存到 /etc/frp/token.txt"
    fi
    
    cat > /etc/frp/frps.toml <<EOF
# FRP 服务端配置文件
# 生成时间: $(date)

# 客户端连接端口
bindPort = ${BIND_PORT}

# 认证配置
auth.method = "token"
auth.token = "${AUTH_TOKEN}"

# HTTP 虚拟主机端口（用于 HTTP 穿透）
vhostHTTPPort = ${VHOST_HTTP_PORT}

# HTTPS 虚拟主机端口（用于 HTTPS 穿透）
vhostHTTPSPort = ${VHOST_HTTPS_PORT}

# 日志配置
log.to = "/var/log/frp/frps.log"
log.level = "info"
log.maxDays = 7

EOF

    # 可选：添加仪表板配置
    if [ -n "$DASHBOARD_PASSWORD" ]; then
        cat >> /etc/frp/frps.toml <<EOF
# 管理仪表板（可选）
webServer.addr = "0.0.0.0"
webServer.port = ${DASHBOARD_PORT}
webServer.user = "${DASHBOARD_USER}"
webServer.password = "${DASHBOARD_PASSWORD}"

EOF
        log_info "已启用管理仪表板，访问地址: http://YOUR_IP:${DASHBOARD_PORT}"
        log_info "用户名: ${DASHBOARD_USER}, 密码: ${DASHBOARD_PASSWORD}"
    fi
    
    # 创建日志目录
    mkdir -p /var/log/frp
    
    log_info "配置文件已生成: /etc/frp/frps.toml"
}

# 创建 systemd 服务
create_systemd_service() {
    log_info "创建 systemd 服务: ${SERVICE_NAME}.service"
    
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
    log_info "systemd 服务已创建"
}

# 配置防火墙
configure_firewall() {
    log_info "配置防火墙规则..."
    
    # 检测防火墙类型
    if command -v ufw &> /dev/null; then
        log_info "检测到 UFW 防火墙"
        ufw allow ${BIND_PORT}/tcp comment 'FRP Server'
        ufw allow ${VHOST_HTTP_PORT}/tcp comment 'FRP HTTP'
        ufw allow ${VHOST_HTTPS_PORT}/tcp comment 'FRP HTTPS'
        [ -n "$DASHBOARD_PASSWORD" ] && ufw allow ${DASHBOARD_PORT}/tcp comment 'FRP Dashboard'
    elif command -v firewall-cmd &> /dev/null; then
        log_info "检测到 firewalld 防火墙"
        firewall-cmd --permanent --add-port=${BIND_PORT}/tcp
        firewall-cmd --permanent --add-port=${VHOST_HTTP_PORT}/tcp
        firewall-cmd --permanent --add-port=${VHOST_HTTPS_PORT}/tcp
        [ -n "$DASHBOARD_PASSWORD" ] && firewall-cmd --permanent --add-port=${DASHBOARD_PORT}/tcp
        firewall-cmd --reload
    else
        log_warn "未检测到防火墙，请手动开放以下端口："
        log_warn "  - ${BIND_PORT}/tcp (FRP 服务端口)"
        log_warn "  - ${VHOST_HTTP_PORT}/tcp (HTTP 虚拟主机)"
        log_warn "  - ${VHOST_HTTPS_PORT}/tcp (HTTPS 虚拟主机)"
        [ -n "$DASHBOARD_PASSWORD" ] && log_warn "  - ${DASHBOARD_PORT}/tcp (管理仪表板)"
    fi
}

# 启动服务
start_service() {
    log_info "启动 FRP 服务..."
    systemctl enable ${SERVICE_NAME}
    systemctl start ${SERVICE_NAME}
    
    sleep 2
    
    if systemctl is-active --quiet ${SERVICE_NAME}; then
        log_info "FRP 服务启动成功！"
    else
        log_error "FRP 服务启动失败，请检查日志: journalctl -u ${SERVICE_NAME} -n 50"
        exit 1
    fi
}

# 显示安装信息
show_info() {
    echo ""
    echo "=========================================="
    log_info "FRP 服务端安装完成！"
    echo "=========================================="
    echo ""
    echo "配置信息："
    echo "  - 服务端口: ${BIND_PORT}"
    echo "  - HTTP 端口: ${VHOST_HTTP_PORT}"
    echo "  - HTTPS 端口: ${VHOST_HTTPS_PORT}"
    echo "  - 认证 Token: ${AUTH_TOKEN}"
    [ -n "$DASHBOARD_PASSWORD" ] && echo "  - 仪表板: http://YOUR_IP:${DASHBOARD_PORT}"
    echo ""
    echo "服务名称: ${SERVICE_NAME}"
    echo "配置文件: /etc/frp/frps.toml"
    echo "日志文件: /var/log/frp/frps.log"
    echo ""
    echo "常用命令："
    echo "  - 查看状态: systemctl status ${SERVICE_NAME}"
    echo "  - 查看日志: journalctl -u ${SERVICE_NAME} -f"
    echo "  - 重启服务: systemctl restart ${SERVICE_NAME}"
    echo "  - 停止服务: systemctl stop ${SERVICE_NAME}"
    echo ""
    echo "客户端配置示例："
    echo "  serverAddr = \"YOUR_VPS_IP\""
    echo "  serverPort = ${BIND_PORT}"
    echo "  auth.token = \"${AUTH_TOKEN}\""
    echo ""
}

# 主函数
main() {
    log_info "FRP 服务端安装脚本 v1.0"
    log_info "FRP 版本: ${FRP_VERSION}"
    echo ""
    
    check_root
    install_frp
    generate_config
    create_systemd_service
    configure_firewall
    start_service
    show_info
}

# 运行主函数
main
