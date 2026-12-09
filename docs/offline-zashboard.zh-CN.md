# 固件内置 Zashboard

所有经过 `diy-part1.sh` 的构建，在获取 Nikki 后由 GitHub runner 下载
`https://github.com/Zephyruso/zashboard/releases/latest/download/dist.zip`。
使用包含字体的版本，路由器无需另外下载面板或 CDN 字体。

脚本验证 ZIP 中存在 `index.html`，去掉压缩包的 `dist/` 外层目录，
将完整文件安装到 `/etc/nikki/run/ui/zashboard/`。
Nikki 的新配置默认使用 `ui_path=ui`、`ui_name=zashboard`，点击打开面板即可使用。
下载失败或压缩包结构变化会明确停止构建，避免发布缺少面板的固件。
构建日志记录 ZIP 的 SHA256；每次构建获取当时的最新发布包。

此变更需要重新编译并刷入固件。保留旧配置升级时，旧的 Nikki 配置仍可能保留；
如路径不同，在 Nikki 的混入配置中将 UI 路径设为 `ui`、UI 名称设为 `zashboard`。
本地内置面板不等于已经配置代理：订阅、节点和规则仍需按实际环境设置。
