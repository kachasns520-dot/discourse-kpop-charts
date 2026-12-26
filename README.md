# discourse-kpop-charts

K-pop 榜单展示与专辑/艺人自动关联的 Discourse 插件。

## 功能

- 抓取与同步 iChart、Hanteo（实时/日/周/月/首周）、Circle Chart 与 YouTube 打歌舞台数据。
- 通过艺人别名、专辑别名、曲目与标题解析自动关联话题与榜单实体。
- 支持帖子正文 `[kpop-chart]` 内联榜单块、发帖编辑器插入弹窗、话题页脚榜单模块。
- 可选接入 Discourse Workflows，用决策模型对未匹配的榜单行给出候选并记录人工/AI 决策。
- 支持深色模式、390px 移动端布局，以及中文（zh_CN）与英文（en）界面。

## 环境要求

- Discourse `2026.11.0-latest.1` 及以上（`plugin.rb` 中的 `required_version`）。
- 服务端 Ruby / Rails 与 Discourse 版本一致。
- 可选：`discourse-workflows` 与 `discourse-ai` 用于 Workflows 匹配节点；缺失时插件正常加载，节点会不可用。

## 安装

把本仓库放到 Discourse 的 `plugins/discourse-kpop-charts` 目录，然后按 Discourse 常规方式重新构建/重启：

```bash
# 在 Discourse 容器内
RAILS_ENV=production LOAD_PLUGINS=1 bin/rails db:migrate
```

默认插件总开关 `kpop_charts_enabled` 为关闭，需要在后台设置中启用并配置同步源与匹配分类。

## 主要设置

- `kpop_charts_enabled`：总开关。
- `kpop_charts_topic_footer_enabled` / `kpop_charts_inline_enabled`：页脚与正文榜单块开关。
- `kpop_charts_auto_sync_enabled` 与各同步周期设置：控制定时抓取。
- `kpop_charts_match_category_id`、`kpop_charts_match_batch_size`、`kpop_charts_match_confidence`：匹配复核相关。
- `kpop_charts_retention_days`：非最新快照保留天数。

## 数据与迁移

- 迁移支持重复执行保护（`if_not_exists` / `column_exists?` / `index_exists?`），并在 1.0.0 为内部关联补充了唯一索引、查询索引和外键。
- 历史快照清理会保留 `latest` 快照以及被匹配决策引用的快照，并按批删除。

## 开发与测试

在 Discourse 开发环境（容器内）执行：

```bash
# 迁入测试库并运行 RSpec
RAILS_ENV=test LOAD_PLUGINS=1 bin/rails db:migrate
RAILS_ENV=test LOAD_PLUGINS=1 bin/rspec plugins/discourse-kpop-charts/spec

# 运行 QUnit 前端测试
RAILS_ENV=test LOAD_PLUGINS=1 QUNIT_REUSE_BUILD=1 bin/qunit --standalone --target discourse-kpop-charts

# 规范检查
bundle exec rubocop plugins/discourse-kpop-charts
pnpm exec eslint plugins/discourse-kpop-charts/assets/javascripts
pnpm exec stylelint "plugins/discourse-kpop-charts/assets/stylesheets/*.scss"
```

## 本地化

- 客户端文案在 `config/locales/client.en.yml` 与 `client.zh_CN.yml`。
- 服务端设置、数据源与 iChart 明细在 `server.en.yml` 与 `server.zh_CN.yml`。
- Workflows 节点标签与描述使用 `js.discourse_workflows.nodes."action:kpop_resolve_matches"` 与 `js.discourse_workflows.node_descriptions."action:kpop_resolve_matches"` 两个翻译键。
- 测试 `spec/i18n_spec.rb` 会检查设置翻译、en/zh_CN 键一致以及前端组件不残留硬编码中文。

## 安全说明

- 所有外网抓取统一经过 `FinalDestination::HTTP`（连接时校验并拦截内网地址），并设置连接/读取/总超时与响应体大小上限。
- 公开话题关联接口校验话题可见性（`Guardian`）并做限流；`source_url` 仅接受 http/https。
- `[kpop-chart]` Markdown 扩展只接受白名单属性并转义输出。

## 版本

当前版本：`1.0.0`（详见 `CHANGELOG.md`）。
