# Releasing Loom / Loom 发布流程

The first releases are development previews, not production readiness claims.

1. Review open release blockers, update package and CLI versions together, and merge changes through CI.
2. Confirm the intended main commit passed Linux integration and Windows/macOS portable acceptance.
3. Create a tag matching the package version (for example, v0.0.1) on that main commit and push the tag.
4. The Release workflow reruns the entire CI matrix on the tagged revision, checks main ancestry and package/CLI/tag consistency, then creates a GitHub prerelease. It refuses to overwrite an existing release.
5. Verify the published source archives and install from the tagged revision before registering or updating the Racket package catalog. Catalog registration is manual and is not performed by the workflow.

Do not move a published tag. Fix failures in a new commit and release under an appropriate new version. Do not publish stable releases until deployment, security, performance and documentation gates have been reviewed.

首批版本定位为开发预览。同步更新包及 CLI 版本，确认目标 main 提交通过三平台 CI，再推送匹配版本号的标签。发布工作流重新运行完整 CI、检查主分支归属及版本一致性，然后创建 GitHub 预发布版本，不覆盖已有发布。发布后验证源码归档和指定标签安装，再手动注册或更新 Racket Package Catalog。不得移动已发布标签。正式稳定版仍须完成部署、安全、性能和文档验收。
