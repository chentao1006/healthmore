# HealthMore 官网迁移兼容计划

- 中文品牌：健康+；英文品牌：HealthMore；应用标识：`com.ct106.healthmore`；仓库：`chentao1006/healthmore`；正式域名：`https://healthmore.ct106.com/`。
- 所有生成页面的 canonical、hreflang、OG/Twitter、sitemap、robots 与 CNAME 使用新域名。固定语言 URL、指南、隐私政策 `/privacy.html` 兼容入口以及现有图片相对路径保持不变。
- 先建立新域名解析、GitHub Pages 自定义域名并验证 TLS 与六语主页、隐私、指南、帮助和图像资源。确认新域名可访问之后，在 Cloudflare 对旧 `healthset.ct106.com` 的 HTTP(S) 请求设置 301 至 `healthmore.ct106.com`，保留原始 path 和 query；避免影响 `ct106.com` 其他子域。旧域名及历史链接的解析/重定向需公网实测，未验证前不要删除旧 DNS。仓库改名后，也应检查原 GitHub URL 的平台重定向是否可用。
- 本地语言偏好使用新的 `healthmore-language` 键，仍读取浏览器已有旧键作为兼容回退；固定语言深链接不做自动跳转。
- 新加密备份建议 `.healthmore`，旧 `.healthset` 仍可导入，内部 HSET1 与原始数据 ID 不变。应用 ID 已变更，旧安装属于不同应用标识；迁移真实记录必须通过用户自主备份与导入，不宣称系统自动迁移旧应用容器。

本文件是迁移操作与验收约定，不表示 DNS、GitHub Pages 或旧域重定向已在线生效；上线状态以实际测试为准。
