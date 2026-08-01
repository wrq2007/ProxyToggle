#!/bin/bash
PROXY_IP="192.168.124.26"
PROXY_PORT="8080"

# 自动获取活跃 Wi-Fi 服务名
SERVICE=$(networksetup -listallnetworkservices | grep -m1 "Wi-Fi")
[ -z "$SERVICE" ] && SERVICE="Wi-Fi"

# 临时脚本（避免引号嵌套）
TMPSCRIPT=$(mktemp /tmp/proxy_toggle.XXXXXX.sh)
chmod +x "$TMPSCRIPT"

# 检查代理是否真正有效（非空地址）
WEBPROXY_INFO=$(networksetup -getwebproxy "$SERVICE")
if echo "$WEBPROXY_INFO" | grep -q "Enabled: Yes" && \
   echo "$WEBPROXY_INFO" | grep -q "Server: " && \
   ! echo "$WEBPROXY_INFO" | grep -q "Server: $"; then
    # 真正开启 → 关闭
    cat > "$TMPSCRIPT" << EOF
#!/bin/bash
networksetup -setwebproxystate '$SERVICE' off
networksetup -setsecurewebproxystate '$SERVICE' off
EOF
    MESSAGE="🔒 代理已关闭"
else
    # 关闭或空代理 → 开启
    cat > "$TMPSCRIPT" << EOF
#!/bin/bash
networksetup -setwebproxy '$SERVICE' '$PROXY_IP' '$PROXY_PORT'
networksetup -setsecurewebproxy '$SERVICE' '$PROXY_IP' '$PROXY_PORT'
EOF
    MESSAGE="🌐 代理已开启 → $PROXY_IP:$PROXY_PORT"
fi

# 以管理员权限执行
osascript -e "do shell script \"bash '$TMPSCRIPT'\" with administrator privileges" 2>/dev/null

if [ $? -eq 0 ]; then
    echo "$MESSAGE"
else
    echo "❌ 操作失败或已取消"
fi

# 清理临时文件
rm -f "$TMPSCRIPT"

# 关闭当前终端窗口（只针对这个 .command 文件的窗口）
osascript -e "tell application \"Terminal\" to close (first window whose name contains \"toggle_proxy.command\")" 2>/dev/null &
exit 0
