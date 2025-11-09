#!/bin/bash
# FRP + Caddy 使用示例脚本
# 展示各种常见使用场景

# ========================================
# 场景 1: 基础 HTTP 穿透（纯 FRP）
# ========================================
scenario_1_basic_http() {
    echo "场景 1: 基础 HTTP 穿透"
    echo "适用：不需要 HTTPS，直接暴露 HTTP 服务"
    echo ""
    
    # VPS 端
    echo "=== VPS 端 ==="
    echo "export AUTH_TOKEN='my_token_123'"
    echo "sudo ./install-frps.sh"
    echo ""
    
    # 内网端
    echo "=== 内网端 ==="
    echo "export SERVER_ADDR='1.2.3.4'"
    echo "export AUTH_TOKEN='my_token_123'"
    echo "export CUSTOM_DOMAIN='app.example.com'"
    echo "export LOCAL_PORT='8080'"
    echo "sudo ./install-frpc.sh"
    echo ""
    echo "访问: http://app.example.com"
    echo ""
}

# ========================================
# 场景 2: HTTPS 穿透（Caddy + FRP）
# ========================================
scenario_2_https() {
    echo "场景 2: HTTPS 穿透（自动证书）"
    echo "适用：需要 HTTPS，自动管理证书"
    echo ""
    
    # VPS 端
    echo "=== VPS 端 ==="
    echo "export DOMAIN='app.example.com'"
    echo "export EMAIL='admin@example.com'"
    echo "export AUTH_TOKEN='my_token_123'"
    echo "sudo ./install-caddy-frps.sh"
    echo ""
    
    # 内网端
    echo "=== 内网端 ==="
    echo "export SERVER_ADDR='1.2.3.4'"
    echo "export AUTH_TOKEN='my_token_123'"
    echo "export CUSTOM_DOMAIN='app.example.com'"
    echo "export LOCAL_PORT='8080'"
    echo "sudo ./install-frpc.sh"
    echo ""
    echo "访问: https://app.example.com"
    echo ""
}

# ========================================
# 场景 3: SSH 穿透
# ========================================
scenario_3_ssh() {
    echo "场景 3: SSH 穿透"
    echo "适用：远程访问内网机器的 SSH"
    echo ""
    
    # VPS 端
    echo "=== VPS 端 ==="
    echo "export AUTH_TOKEN='my_token_123'"
    echo "sudo ./install-frps.sh"
    echo ""
    
    # 内网端
    echo "=== 内网端 ==="
    echo "export SERVER_ADDR='1.2.3.4'"
    echo "export AUTH_TOKEN='my_token_123'"
    echo "export PROXY_TYPE='tcp'"
    echo "export PROXY_NAME='ssh'"
    echo "export LOCAL_PORT='22'"
    echo "export REMOTE_PORT='6000'"
    echo "sudo ./install-frpc.sh"
    echo ""
    echo "连接: ssh -p 6000 user@1.2.3.4"
    echo ""
}

# ========================================
# 场景 4: 多域名穿透（推荐）
# ========================================
scenario_4_multiple_domains() {
    echo "场景 4: 多域名穿透（推荐）"
    echo "适用：多个域名指向不同的内网服务"
    echo ""
    
    echo "=== VPS 端 ==="
    echo "# 一次性配置多个域名"
    echo "export DOMAINS='app.example.com,api.example.com,admin.example.com'"
    echo "export EMAIL='admin@example.com'"
    echo "sudo ./install-caddy-frps.sh"
    echo ""
    
    echo "=== 内网端 ==="
    echo "# 配置多个代理，对应不同域名"
    echo "export SERVER_ADDR='1.2.3.4'"
    echo "export AUTH_TOKEN='生成的token'"
    echo "export PROXY_NAME='web-app'"
    echo "export CUSTOM_DOMAIN='app.example.com'"
    echo "export LOCAL_PORT='3000'"
    echo "sudo ./install-frpc.sh"
    echo ""
    
    echo "# 手动编辑 /etc/frp/frpc.toml 添加其他域名的代理："
    cat << 'EOF'

[[proxies]]
name = "api"
type = "http"
localIP = "127.0.0.1"
localPort = 8080
customDomains = ["api.example.com"]

[[proxies]]
name = "admin"
type = "http"
localIP = "127.0.0.1"
localPort = 9000
customDomains = ["admin.example.com"]
EOF
    echo ""
    echo "# 重启服务"
    echo "sudo systemctl restart frpc"
    echo ""
    echo "访问地址："
    echo "  - https://app.example.com"
    echo "  - https://api.example.com"
    echo "  - https://admin.example.com"
    echo ""
}

# ========================================
# 场景 5: 多服务穿透（单域名）
# ========================================
scenario_5_multiple_services() {
    echo "场景 5: 多服务穿透（单域名）"
    echo "适用：一台内网机器暴露多个服务到同一域名"
    echo ""
    
    echo "=== VPS 端 ==="
    echo "export DOMAINS='app.example.com'"
    echo "sudo ./install-caddy-frps.sh"
    echo ""
    
    echo "=== 内网端 ==="
    echo "# 先安装第一个服务"
    echo "export SERVER_ADDR='1.2.3.4'"
    echo "export AUTH_TOKEN='my_token_123'"
    echo "export PROXY_NAME='web-app'"
    echo "export CUSTOM_DOMAIN='app.example.com'"
    echo "export LOCAL_PORT='3000'"
    echo "sudo ./install-frpc.sh"
    echo ""
    
    echo "# 然后手动编辑 /etc/frp/frpc.toml 添加更多服务："
    cat << 'EOF'

[[proxies]]
name = "api"
type = "http"
localIP = "127.0.0.1"
localPort = 8080
customDomains = ["api.example.com"]

[[proxies]]
name = "admin"
type = "http"
localIP = "127.0.0.1"
localPort = 9000
customDomains = ["admin.example.com"]
EOF
    echo ""
    echo "# 重启服务"
    echo "sudo systemctl restart frpc"
    echo ""
    
    echo "# 更新 Caddy 配置 /etc/caddy/Caddyfile："
    cat << 'EOF'

api.example.com {
    reverse_proxy localhost:8080 {
        header_up Host {host}
    }
}

admin.example.com {
    reverse_proxy localhost:8080 {
        header_up Host {host}
    }
}
EOF
    echo ""
    echo "# 重载 Caddy"
    echo "sudo systemctl reload caddy"
    echo ""
}

# ========================================
# 场景 6: 数据库穿透（MySQL）
# ========================================
scenario_6_database() {
    echo "场景 5: 数据库穿透（MySQL）"
    echo "适用：远程访问内网数据库"
    echo ""
    
    echo "=== VPS 端 ==="
    echo "export AUTH_TOKEN='my_token_123'"
    echo "sudo ./install-frps.sh"
    echo ""
    
    echo "=== 内网端 ==="
    echo "export SERVER_ADDR='1.2.3.4'"
    echo "export AUTH_TOKEN='my_token_123'"
    echo "export PROXY_TYPE='tcp'"
    echo "export PROXY_NAME='mysql'"
    echo "export LOCAL_PORT='3306'"
    echo "export REMOTE_PORT='6001'"
    echo "sudo ./install-frpc.sh"
    echo ""
    echo "连接: mysql -h 1.2.3.4 -P 6001 -u user -p"
    echo ""
}

# ========================================
# 场景 7: 开发环境穿透（临时测试）
# ========================================
scenario_7_dev_environment() {
    echo "场景 6: 开发环境穿透"
    echo "适用：临时分享本地开发服务器"
    echo ""
    
    echo "=== 内网端（假设 VPS 已部署）==="
    echo "export SERVER_ADDR='1.2.3.4'"
    echo "export AUTH_TOKEN='my_token_123'"
    echo "export PROXY_NAME='dev-$(date +%s)'"
    echo "export CUSTOM_DOMAIN='dev.example.com'"
    echo "export LOCAL_PORT='3000'  # 本地开发服务器端口"
    echo "sudo ./install-frpc.sh"
    echo ""
    echo "访问: https://dev.example.com"
    echo ""
}

# ========================================
# 场景 8: 启用管理面板
# ========================================
scenario_8_dashboard() {
    echo "场景 7: 启用 FRP 管理面板"
    echo "适用：监控连接状态和流量"
    echo ""
    
    echo "=== VPS 端 ==="
    echo "export AUTH_TOKEN='my_token_123'"
    echo "export DASHBOARD_PASSWORD='admin123'"
    echo "sudo ./install-frps.sh"
    echo ""
    echo "访问管理面板: http://1.2.3.4:7500"
    echo "用户名: admin"
    echo "密码: admin123"
    echo ""
}

# ========================================
# 场景 9: 自定义端口（避免冲突）
# ========================================
scenario_9_custom_ports() {
    echo "场景 8: 自定义端口"
    echo "适用：默认端口被占用"
    echo ""
    
    echo "=== VPS 端 ==="
    echo "export BIND_PORT='17000'        # FRP 服务端口"
    echo "export VHOST_HTTP_PORT='18080'  # HTTP Vhost 端口"
    echo "export VHOST_HTTPS_PORT='18443' # HTTPS Vhost 端口"
    echo "export AUTH_TOKEN='my_token_123'"
    echo "sudo ./install-frps.sh"
    echo ""
    
    echo "=== 内网端 ==="
    echo "export SERVER_ADDR='1.2.3.4'"
    echo "export SERVER_PORT='17000'  # 与 VPS 的 BIND_PORT 一致"
    echo "export AUTH_TOKEN='my_token_123'"
    echo "export CUSTOM_DOMAIN='app.example.com'"
    echo "export LOCAL_PORT='8080'"
    echo "sudo ./install-frpc.sh"
    echo ""
}

# ========================================
# 主菜单
# ========================================
show_menu() {
    echo "=========================================="
    echo "FRP + Caddy 使用示例"
    echo "=========================================="
    echo "1. 基础 HTTP 穿透（纯 FRP）"
    echo "2. HTTPS 穿透（Caddy + FRP）"
    echo "3. SSH 穿透"
    echo "4. 多域名穿透（推荐）"
    echo "5. 多服务穿透（单域名）"
    echo "6. 数据库穿透（MySQL）"
    echo "7. 开发环境穿透"
    echo "8. 启用管理面板"
    echo "9. 自定义端口"
    echo "0. 退出"
    echo "=========================================="
    echo ""
}

main() {
    while true; do
        show_menu
        read -p "请选择场景 (0-9): " choice
        echo ""
        
        case $choice in
            1) scenario_1_basic_http ;;
            2) scenario_2_https ;;
            3) scenario_3_ssh ;;
            4) scenario_4_multiple_domains ;;
            5) scenario_5_multiple_services ;;
            6) scenario_6_database ;;
            7) scenario_7_dev_environment ;;
            8) scenario_8_dashboard ;;
            9) scenario_9_custom_ports ;;
            0) echo "退出"; exit 0 ;;
            *) echo "无效选择，请重试" ;;
        esac
        
        echo ""
        read -p "按回车键继续..."
        clear
    done
}

# 如果直接运行脚本，显示菜单
if [ "${BASH_SOURCE[0]}" = "${0}" ]; then
    main
fi
