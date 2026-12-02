# Website deployment / 官网部署

Loom uses GitHub Pages, matching Rivet. The static website is in `site/`; no Racket runtime, database or separate server is required.

1. In repository Settings → Pages, choose GitHub Actions as the build source.
2. Set the custom domain to `loom.jrtx.site` in Pages settings. The site also includes `site/CNAME`.
3. In Cloudflare DNS, configure the `loom` CNAME to `turlamai.github.io` (DNS only initially, for domain and HTTPS verification). Do not create a Cloudflare Pages project.
4. Run the Pages workflow on main. Later changes to `site/` automatically trigger deployment.
5. Confirm Pages deployment succeeded, the custom domain is verified, HTTPS is enabled, and both `/` and `/zh.html` load with their stylesheet.

中文：采用与 Rivet 一致的 GitHub Pages 静态托管方式，Cloudflare 仅负责 DNS。仓库 Pages 设置选择 GitHub Actions，配置自定义域名，DNS CNAME 指向 `turlamai.github.io`。初始验证期间使用 DNS only。无需独立服务器。实际部署、域名解析及 HTTPS 已于 2026-12-02 验证通过。
