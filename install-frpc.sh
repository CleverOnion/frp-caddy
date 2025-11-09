#!/bin/bash
# FRP 客户端安装脚本
# 用途：在内网机器上部署 FRP 客户端，连接到 FRP 服务端

set -e

# 配置变量
FRP_VERSION="${FRP_VERSION:-0.65.0}"
FRP_ARCH="${FRP_ARCH:-linux_amd64}"
SERVICE_NAME="${SERVICE_NAME:-frpc}"  # systemd 服务名称
SERVER_ADDR="${SERVER_ADDR:-}"
SERVER_PORT="${SERVER_PORT:-7000}"
AUTH_TOKEN="${AUTH_TOKEN:-}"
PROXY_NAME="${PROXY_NAME:-web-service}"
PROXY_TYPE="${PROXY_TYPE:-http}"
LOCAL_IP="${LOCAL_IP:-127.0.0.1}"
LOCAL_PORT="${LOCAL_PORT:-8080}"
CUSTOM_DOMAIN="${CUSTOM_DOMAIN:-}"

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
    if [ -z "$SERVER_ADDR" ]; then
        log_error "必须设置 SERVER_ADDR 环境变量（FRP 服务端地址）"
        echo "示例: export SERVER_ADDR=your.vps.ip"
        exit 1
    fi
    
    if [ -z "$AUTH_TOKEN" ]; then
        log_error "必须设置 AUTH_TOKEN 环境变量（与服务端一致）"
        echo "示例: export AUTH_TOKEN=your_token_here"
        exit 1
    fi
    
    if [ "$PROXY_TYPE" = "http" ] && [ -z "$CUSTOM_DOMAIN" ]; then
        log_warn "HTTP 代理建议设置 CUSTOM_DOMAIN 环境变量"
        log_warn "示例: export CUSTOM_DOMAIN=app.yourdomain.com"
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
    
    log_info "安装 frpc 到系统路径..."
    cp frpc /usr/local/bin/
    chmod +x /usr/local/bin/frpc
    
    mkdir -p /etc/frp
    
    log_info "清理临时文件..."
    cd /
    rm -rf "$tmp_dir"
    
    log_info "FRP 客户端安装完成"
}

# 生成配置文件
generate_config() {
    log_info "生成 FRP 客户端配置文件..."
    
    cat > /etc/frp/frpc.toml <<EOF
# FRP 客户端配置文件
# 生成时间: $(date)

# 服务端连接配置
serverAddr = "${SERVER_ADDR}"
serverPort = ${SERVER_PORT}

# 认证配置
auth.method = "token"
auth.token = "${AUTH_TOKEN}"

# 日志配置
log.to = "/var/log/frp/frpc.log"
log.level = "info"
log.maxDays = 7

# 代理配置
[[proxies]]
name = "${PROXY_NAME}"
type = "${PROXY_TYPE}"
localIP = "${LOCAL_IP}"
localPort = ${LOCAL_PORT}

EOF

    # 根据代理类型添加额外配置
    if [ "$PROXY_TYPE" = "http" ] && [ -n "$CUSTOM_DOMAIN" ]; then
        cat >> /etc/frp/frpc.toml <<EOF
# HTTP 代理需要指定自定义域名
customDomains = ["${CUSTOM_DOMAIN}"]

EOF
    elif [ "$PROXY_TYPE" = "https" ] && [ -n "$CUSTOM_DOMAIN" ]; then
        cat >> /etc/frp/frpc.toml <<EOF
# HTTPS 代理需要指定自定义域名
customDomains = ["${CUSTOM_DOMAIN}"]

EOF
    elif [ "$PROXY_TYPE" = "tcp" ]; then
        # TCP 代理需要指定远程端口
        REMOTE_PORT="${REMOTE_PORT:-6000}"
        cat >> /etc/frp/frpc.toml <<EOF
# TCP 代理需要指定远程端口
remotePort = ${REMOTE_PORT}

EOF
    fi
    
    # 创建日志目录
    mkdir -p /var/log/frp
    
    log_info "配置文件已生成: /etc/frp/frpc.toml"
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
Description=FRP Client Service
After=network.target
Wants=network.target

[Service]
Type=simple
Restart=on-failure
RestartSec=5s
ExecStart=/usr/local/bin/frpc -c /etc/frp/frpc.toml
LimitNOFILE=1048576

[Install]
WantedBy=multi-user.target
EOF

    systemctl daemon-reload
    log_info "systemd 服务已创建"
}

# 启动服务
start_service() {
    log_info "启动 FRP 客户端服务..."
    systemctl enable ${SERVICE_NAME}
    systemctl start ${SERVICE_NAME}
    
    sleep 2
    
    if systemctl is-active --quiet ${SERVICE_NAME}; then
        log_info "FRP 客户端服务启动成功！"
    else
        log_error "FRP 客户端服务启动失败，请检查日志: journalctl -u ${SERVICE_NAME} -n 50"
        exit 1
    fi
}

# 显示安装信息
show_info() {
    echo ""
    echo "=========================================="
    log_info "FRP 客户端安装完成！"
    echo "=========================================="
    echo ""
    echo "配置信息："
    echo "  - 服务端地址: ${SERVER_ADDR}:${SERVER_PORT}"
    echo "  - 代理名称: ${PROXY_NAME}"
    echo "  - 代理类型: ${PROXY_TYPE}"
    echo "  - 本地服务: ${LOCAL_IP}:${LOCAL_PORT}"
    [ -n "$CUSTOM_DOMAIN" ] && echo "  - 自定义域名: ${CUSTOM_DOMAIN}"
    [ "$PROXY_TYPE" = "tcp" ] && [ -n "$REMOTE_PORT" ] && echo "  - 远程端口: ${REMOTE_PORT}"
    echo ""
    echo "服务名称: ${SERVICE_NAME}"
    echo "配置文件: /etc/frp/frpc.toml"
    echo "日志文件: /var/log/frp/frpc.log"
    echo ""
    echo "常用命令："
    echo "  - 查看状态: systemctl status ${SERVICE_NAME}"
    echo "  - 查看日志: journalctl -u ${SERVICE_NAME} -f"
    echo "  - 重启服务: systemctl restart ${SERVICE_NAME}"
    echo "  - 停止服务: systemctl stop ${SERVICE_NAME}"
    echo ""
    if [ "$PROXY_TYPE" = "http" ] && [ -n "$CUSTOM_DOMAIN" ]; then
        echo "访问地址: http://${CUSTOM_DOMAIN}"
    elif [ "$PROXY_TYPE" = "https" ] && [ -n "$CUSTOM_DOMAIN" ]; then
        echo "访问地址: https://${CUSTOM_DOMAIN}"
    elif [ "$PROXY_TYPE" = "tcp" ] && [ -n "$REMOTE_PORT" ]; then
        echo "访问地址: ${SERVER_ADDR}:${REMOTE_PORT}"
    fi
    echo ""
}

# 主函数
main() {
    log_info "FRP 客户端安装脚本 v1.0"
    log_info "FRP 版本: ${FRP_VERSION}"
    echo ""
    
    check_root
    check_params
    install_frp
    generate_config
    create_systemd_service
    start_service
    show_info
}

# 运行主函数
main
