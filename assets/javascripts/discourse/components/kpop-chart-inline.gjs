import Component from "@glimmer/component";
import { tracked } from "@glimmer/tracking";
import { on } from "@ember/modifier";
import { action } from "@ember/object";
import { service } from "@ember/service";
import { ajax } from "discourse/lib/ajax";
import dIcon from "discourse/ui-kit/helpers/d-icon";
import { fetchDraftMatch } from "../lib/kpop-chart-preview-cache.js";
import KpopChartInlineDetail from "./kpop-chart-inline-detail.gjs";

const STYLES = ["table", "list", "timeline"];
const SECTIONS = ["ichart", "sales", "stage"];
const SALES_SCOPE_DEFINITIONS = [
  {
    key: "realtime",
    label: "Hanteo 实时销量",
    note: "实际零售张数 · 实时周期",
  },
  {
    key: "daily",
    label: "Hanteo 日榜销量",
    note: "实际零售张数 · 单日周期",
  },
  {
    key: "weekly",
    label: "Hanteo 周榜（实际零售）",
    note: "实际零售张数 · 自然周周期",
  },
  {
    key: "monthly",
    label: "Hanteo 月榜销量",
    note: "实际零售张数 · 自然月周期",
  },
  {
    key: "hanteo_detail",
    label: "Hanteo 首周销量",
    note: "发行后 7 日累计 · 非周榜",
  },
  {
    key: "circle",
    label: "Circle Chart 专辑出货量",
    note: "出货量 · 非零售销量",
  },
];

export default class KpopChartInline extends Component {
  @service composer;
  @service siteSettings;

  @tracked payload = null;
  @tracked loading = true;
  @tracked openPanel = null;
  @tracked detail = null;
  @tracked detailLoading = false;

  timer = null;

  constructor() {
    super(...arguments);
    this.load();
  }

  willDestroy() {
    super.willDestroy(...arguments);
    if (this.timer) {
      clearTimeout(this.timer);
    }
  }

  get data() {
    return this.args.data || {};
  }

  get isPreview() {
    return Boolean(this.data.isPreview);
  }

  get style() {
    const style = this.data.style;
    if (STYLES.includes(style)) {
      return style;
    }
    return STYLES.includes(this.siteSettings.kpop_charts_inline_default_style)
      ? this.siteSettings.kpop_charts_inline_default_style
      : "list";
  }

  get isTable() {
    return this.style === "table";
  }

  get isTimeline() {
    return this.style === "timeline";
  }

  get sections() {
    const raw = this.data.sections;
    if (!raw) {
      return SECTIONS;
    }
    const parsed = raw
      .split(",")
      .map((section) => section.trim())
      .filter((section) => SECTIONS.includes(section));
    return parsed.length ? parsed : SECTIONS;
  }

  get showIchart() {
    return this.sections.includes("ichart") && Boolean(this.payload?.ichart);
  }

  get showSales() {
    return this.sections.includes("sales") && Boolean(this.salesRows.length);
  }

  get showStage() {
    return this.sections.includes("stage") && Boolean(this.payload?.stage);
  }

  get hasData() {
    return Boolean(this.payload && !this.payload.empty);
  }

  get ichartOpen() {
    return this.openPanel === "ichart";
  }

  get salesOpen() {
    return this.openPanel === "sales";
  }

  get ichartLabel() {
    const ichart = this.payload?.ichart;
    if (!ichart) {
      return "";
    }
    return `${ichart.source || "iChart"} #${ichart.rank}`;
  }

  get ichartMeta() {
    const ichart = this.payload?.ichart;
    if (!ichart) {
      return "";
    }
    return `在榜 ${ichart.days} 天，峰值 #${ichart.peak}`;
  }

  get ichartPak() {
    return Number(this.payload?.ichart?.pak_count) || 0;
  }

  get ichartAk() {
    return Number(this.payload?.ichart?.ak_count) || 0;
  }

  get ichartHasPak() {
    return this.ichartPak > 0;
  }

  get ichartHasAk() {
    return this.ichartAk > 0;
  }

  get ichartRankText() {
    const ichart = this.payload?.ichart;
    return ichart ? `#${ichart.rank}` : "";
  }

  get salesRows() {
    return this.payload?.sales?.rows || [];
  }

  get primarySalesScope() {
    return (
      SALES_SCOPE_DEFINITIONS.find(
        (scope) => scope.key === this.primarySalesScopeKey
      ) || SALES_SCOPE_DEFINITIONS[2]
    );
  }

  get primarySalesScopeKey() {
    const detail = this.salesRows.find(
      (row) => this.salesScopeKey(row) === "hanteo_detail"
    );
    const weekly = this.salesRows.find(
      (row) => this.salesScopeKey(row) === "weekly"
    );
    const row = detail || weekly || this.salesRows[0];
    return row ? this.salesScopeKey(row) : "weekly";
  }

  get primarySalesRank() {
    const row = this.primarySalesRow;
    return row && Number(row.rank) > 0 ? `#${row.rank}` : "";
  }

  get primarySalesValue() {
    const row = this.primarySalesRow;
    return row ? this.salesVolumeLabel(row) : "待补";
  }

  get primarySalesRow() {
    const detail = this.salesRows.find(
      (row) => this.salesScopeKey(row) === "hanteo_detail"
    );
    const weekly = this.salesRows.find(
      (row) => this.salesScopeKey(row) === "weekly"
    );
    return detail || weekly || this.salesRows[0];
  }

  get salesScopes() {
    return SALES_SCOPE_DEFINITIONS.map((scope) => {
      const row = this.salesRows.find(
        (item) => this.salesScopeKey(item) === scope.key
      );
      return {
        ...scope,
        available: Boolean(row),
        value: row ? this.salesScopeValue(row, scope.key) : "待补",
      };
    }).filter((scope) => scope.available);
  }

  get summaryTitle() {
    const title = this.payload?.album?.title;
    if (title) {
      return `《${title}》`;
    }
    return this.payload?.artist_names?.[0] || "成绩速览";
  }

  get summaryArtist() {
    return this.payload?.album?.artist_name || "";
  }

  get ichartSongId() {
    return this.payload?.ichart?.song_id;
  }

  get detailRows() {
    return this.detail?.rows || [];
  }

  get salesLabel() {
    return this.salesRows
      .map((row) => {
        const volume =
          row.sales_volume != null && row.sales_volume > 0
            ? ` · ${Number(row.sales_volume).toLocaleString("zh-CN")} 张`
            : "";
        return `${row.label} #${row.rank}${volume}`;
      })
      .join(" · ");
  }

  get stage() {
    return this.payload?.stage;
  }

  get stageCountLabel() {
    return this.stage ? `${this.stage.count} 场` : "";
  }

  get stageWinLabel() {
    return this.stage ? `${this.stage.wins} 个一位` : "";
  }

  get stageLabel() {
    if (!this.stage) {
      return "";
    }
    return `${this.stage.count} 场舞台，${this.stage.wins} 个一位`;
  }

  get stageShows() {
    return [...new Set(
      (this.stage?.shows || [])
        .map((show) => show.show)
        .filter(Boolean)
    )].join(" · ");
  }

  get stageVideoUrl() {
    return (
      this.stage?.shows?.find((show) => show.result === "win" && show.url)?.url ||
      this.stage?.shows?.find((show) => show.url)?.url ||
      ""
    );
  }

  get stageWinRows() {
    return [...(this.stage?.shows || [])]
      .filter((show) => show.result === "win")
      .sort((a, b) => String(b.date).localeCompare(String(a.date)));
  }

  get platforms() {
    return this.payload?.platforms || [];
  }

  get timelineShows() {
    return [...(this.stage?.shows || [])].sort((a, b) =>
      String(a.date).localeCompare(String(b.date))
    );
  }

  resultLabel(result) {
    if (result === "win") {
      return "1 位";
    }
    if (result === "candidate") {
      return "1 位候补";
    }
    return "打歌舞台";
  }

  salesScopeKey(row) {
    const source = String(row.source || "").toLowerCase();
    const label = String(row.label || "");
    if (source.startsWith("circle.") || label.includes("Circle")) {
      return "circle";
    }
    if (source.includes("hanteo")) {
      if (
        source.includes("detail") ||
        source.includes("initial") ||
        label.includes("首周")
      ) {
        return "hanteo_detail";
      }
      if (source.includes("month") || label.includes("月")) {
        return "monthly";
      }
      if (source.includes("daily") || label.includes("日")) {
        return "daily";
      }
      if (source.includes("real") || label.includes("实时")) {
        return "realtime";
      }
      if (source.includes("week") || label.includes("周")) {
        return "weekly";
      }
    }
    return null;
  }

  salesScopeValue(row, scopeKey) {
    const volume = Number(row.sales_volume);
    if (!(volume > 0)) {
      return "待补";
    }
    const count = `${volume.toLocaleString("zh-CN")} 张`;
    const rank = Number(row.rank);
    if (
      ["realtime", "daily", "weekly", "monthly"].includes(scopeKey) &&
      rank > 0
    ) {
      return `#${rank} · ${count}`;
    }
    return count;
  }

  salesVolumeLabel(row) {
    const volume = Number(row.sales_volume);
    return volume > 0 ? `${volume.toLocaleString("zh-CN")} 张` : "待补";
  }

  async prefetchDetail() {
    if (this.detail || this.detailLoading || !this.ichartSongId) {
      return;
    }

    this.detailLoading = true;
    try {
      this.detail = await ajax("/kpop-charts/ichart-detail.json", {
        data: { song_id: this.ichartSongId },
      });
    } catch {
      this.detail = { rows: [] };
    } finally {
      this.detailLoading = false;
    }
  }

  @action
  async toggleSales() {
    this.openPanel = this.salesOpen ? null : "sales";
  }

  @action
  async toggleIchart() {
    this.openPanel = this.ichartOpen ? null : "ichart";
    if (this.ichartOpen) {
      await this.prefetchDetail();
    }
  }

  async load() {
    const artist = this.data.artist;
    const album = this.data.album;
    const topicId = this.data.topicId;

    if (artist || album) {
      await this.fetchEmbed({ artist, album });
      return;
    }

    if (topicId) {
      await this.fetchEmbed({ topicId });
      return;
    }

    if (!this.isPreview) {
      this.loading = false;
      return;
    }

    const model = this.composer?.model;
    const raw =
      model?.reply || document.querySelector(".d-editor-input")?.value || "";

    if (!model?.title && !raw) {
      this.loading = false;
      return;
    }

    this.timer = setTimeout(async () => {
      try {
        const match = await fetchDraftMatch({
          title: model?.title || "",
          tags: Array(model?.tags || []),
          raw,
          topicId: null,
        });
        const artistKeys = (match.artists || []).map((item) => item.key).join(",");
        const albumKey = match.album?.key;
        if (!artistKeys && !albumKey) {
          this.payload = { empty: true };
          this.loading = false;
          return;
        }
        await this.fetchEmbed({ artist: artistKeys, album: albumKey });
      } catch {
        this.loading = false;
      }
    }, 300);
  }

  async fetchEmbed({ artist, album, topicId }) {
    const data = {};
    if (topicId) {
      data.topic_id = topicId;
    }
    if (artist) {
      data.artist = artist;
    }
    if (album) {
      data.album = album;
    }

    try {
      this.payload = await ajax("/kpop-charts/embed.json", { data });
    } catch {
      this.payload = null;
    } finally {
      this.loading = false;
      if (this.openPanel === "ichart" && !this.showIchart) {
        this.openPanel = null;
      }
      this.prefetchDetail();
    }
  }

  <template>
    <div class="kpop-chart-inline" ...attributes>
      {{#if this.loading}}
        {{#if this.isPreview}}
          <p class="kpop-chart-inline__notice">正在读取榜单…</p>
        {{/if}}
      {{else if this.hasData}}
        {{#if this.isTable}}
          <table class="kpop-chart-inline__table">
            <thead>
              <tr>
                <th>维度</th>
                <th>成绩</th>
                <th>补充</th>
              </tr>
            </thead>
            <tbody>
              {{#if this.showIchart}}
                <tr>
                  <th scope="row">音源</th>
                  <td>{{this.ichartLabel}}</td>
                  <td>
                    {{this.ichartMeta}}
                    <span class="kpop-chart-inline__kills">
                      <span class="kpop-chart-inline__badge kpop-chart-inline__badge--pak {{if this.ichartHasPak 'is-active' 'is-zero'}}">PAK {{this.ichartPak}}</span>
                      <span class="kpop-chart-inline__badge kpop-chart-inline__badge--ak {{if this.ichartHasAk 'is-active' 'is-zero'}}">AK {{this.ichartAk}}</span>
                    </span>
                    <button
                      aria-expanded={{if this.ichartOpen "true" "false"}}
                      class="kpop-chart-inline__toggle"
                      type="button"
                      {{on "click" this.toggleIchart}}
                    >
                      {{if this.ichartOpen "收起详细" "详细排行"}}
                    </button>
                  </td>
                </tr>
                {{#if this.ichartOpen}}
                  <tr class="kpop-chart-inline__detail-row">
                    <td colspan="3">
                      <div class="kpop-chart-inline__detail">
                        <KpopChartInlineDetail
                          @loading={{this.detailLoading}}
                          @platforms={{this.platforms}}
                          @rows={{this.detailRows}}
                        />
                      </div>
                    </td>
                  </tr>
                {{/if}}
              {{/if}}
              {{#if this.showSales}}
                <tr>
                  <th scope="row">销量</th>
                  <td>{{this.salesLabel}}</td>
                  <td></td>
                </tr>
              {{/if}}
              {{#if this.showStage}}
                <tr>
                  <th scope="row">打歌</th>
                  <td>{{this.stageLabel}}</td>
                  <td>{{this.stageShows}}</td>
                </tr>
              {{/if}}
            </tbody>
          </table>
        {{else if this.isTimeline}}
          {{#if this.showIchart}}
            <p class="kpop-chart-inline__prose">
              具体来看，音源端最高冲上
              <strong>{{this.ichartLabel}}</strong>
              （{{this.ichartMeta}}，PAK {{this.ichartPak}}，AK {{this.ichartAk}}）。
            </p>
            <button
              aria-expanded={{if this.ichartOpen "true" "false"}}
              class="kpop-chart-inline__toggle"
              type="button"
              {{on "click" this.toggleIchart}}
            >
              {{if this.ichartOpen "收起详细" "详细排行"}}
            </button>
            {{#if this.ichartOpen}}
              <div class="kpop-chart-inline__detail">
                <KpopChartInlineDetail
                  @loading={{this.detailLoading}}
                  @platforms={{this.platforms}}
                  @rows={{this.detailRows}}
                />
              </div>
            {{/if}}
          {{/if}}
          {{#if this.showSales}}
            <p class="kpop-chart-inline__prose">
              实体销量 <strong>{{this.salesLabel}}</strong>{{#if this.showStage}}；打歌端累计
                <strong>{{this.stageLabel}}</strong>（{{this.stageShows}}）{{/if}}。
            </p>
          {{else if this.showStage}}
            <p class="kpop-chart-inline__prose">
              打歌端累计 <strong>{{this.stageLabel}}</strong>（{{this.stageShows}}）。
            </p>
          {{/if}}
          {{#if this.timelineShows.length}}
            <div class="kpop-chart-inline__timeline">
              {{#each this.timelineShows as |show|}}
                <span class="kpop-chart-inline__timeline-item">
                  <span class="kpop-chart-inline__timeline-date">{{show.date}}</span>
                  <span>{{show.show}}</span>
                  <span class="kpop-chart-inline__timeline-result">{{this.resultLabel show.result}}</span>
                  {{#if show.url}}
                    <a
                      class="kpop-chart-inline__timeline-link"
                      href={{show.url}}
                      rel="noopener noreferrer"
                      target="_blank"
                    >看舞台</a>
                  {{/if}}
                </span>
              {{/each}}
            </div>
          {{/if}}
        {{else}}
          <section class="kpop-chart-inline__summary">
            <header class="kpop-chart-inline__summary-head">
              <div class="kpop-chart-inline__summary-identity">
                {{#if this.summaryArtist}}
                  <span class="kpop-chart-inline__summary-artist">{{this.summaryArtist}}</span>
                  <span class="kpop-chart-inline__summary-separator">/</span>
                {{/if}}
                <strong class="kpop-chart-inline__summary-title">{{this.summaryTitle}}</strong>
              </div>
            </header>

            <div class="kpop-chart-inline__summary-metrics">
              {{#if this.showIchart}}
                <div class="kpop-chart-inline__summary-metric">
                  <span class="kpop-chart-inline__metric-label">{{this.payload.ichart.source}}</span>
                  <strong class="kpop-chart-inline__metric-value">{{this.ichartRankText}}</strong>
                  <span class="kpop-chart-inline__metric-note">PAK {{this.ichartPak}} · AK {{this.ichartAk}}</span>
                </div>
              {{/if}}
              {{#if this.showSales}}
                <div class="kpop-chart-inline__summary-metric">
                  <span class="kpop-chart-inline__metric-label">{{this.primarySalesScope.label}}</span>
                  <strong class="kpop-chart-inline__metric-value">{{this.primarySalesRank}}</strong>
                  <span class="kpop-chart-inline__metric-note">{{this.primarySalesValue}}</span>
                </div>
              {{/if}}
              {{#if this.showStage}}
                <div class="kpop-chart-inline__summary-metric">
                  <span class="kpop-chart-inline__metric-label">打歌舞台</span>
                  <strong class="kpop-chart-inline__metric-value">{{this.stageCountLabel}} · {{this.stageWinLabel}}</strong>
                  <span class="kpop-chart-inline__metric-note">{{this.stageShows}}</span>
                  {{#if this.stageWinRows.length}}
                    <div class="kpop-chart-inline__stage-wins">
                      {{#each this.stageWinRows as |win|}}
                        {{#if win.url}}
                          <a
                            class="kpop-chart-inline__stage-win"
                            href={{win.url}}
                            rel="noopener noreferrer"
                            target="_blank"
                          >{{win.show}} {{win.date}} 1位</a>
                        {{else}}
                          <span class="kpop-chart-inline__stage-win">{{win.show}} {{win.date}} 1位</span>
                        {{/if}}
                      {{/each}}
                    </div>
                  {{else if this.stageVideoUrl}}
                    <a
                      class="kpop-chart-inline__timeline-link"
                      href={{this.stageVideoUrl}}
                      rel="noopener noreferrer"
                      target="_blank"
                    >看舞台</a>
                  {{/if}}
                </div>
              {{/if}}
            </div>

            {{#if (or this.showSales this.showIchart)}}
              <div class="kpop-chart-inline__summary-actions">
                {{#if this.showSales}}
                  <button
                    aria-expanded={{if this.salesOpen "true" "false"}}
                    class="kpop-chart-inline__drawer-toggle"
                    type="button"
                    {{on "click" this.toggleSales}}
                  >
                    {{if this.salesOpen "收起全部销量口径" "展开全部销量口径"}}
                    <span class="kpop-chart-inline__drawer-icon {{if this.salesOpen 'is-open'}}">
                      {{dIcon "chevron-down"}}
                    </span>
                  </button>
                {{/if}}
                {{#if this.showIchart}}
                  <button
                    aria-expanded={{if this.ichartOpen "true" "false"}}
                    class="kpop-chart-inline__drawer-toggle"
                    type="button"
                    {{on "click" this.toggleIchart}}
                  >
                    {{if this.ichartOpen "收起 iChart 平台明细" "展开 iChart 平台明细"}}
                    <span class="kpop-chart-inline__drawer-icon {{if this.ichartOpen 'is-open'}}">
                      {{dIcon "chevron-down"}}
                    </span>
                  </button>
                {{/if}}
              </div>
            {{/if}}

            {{#if this.salesOpen}}
              <div class="kpop-chart-inline__drawer">
                <div class="kpop-chart-inline__drawer-head">
                  <span class="kpop-chart-inline__drawer-title">全部销量口径</span>
                  <span class="kpop-chart-inline__drawer-note">区分零售销量 / 出货量 / 各统计周期</span>
                </div>
                <ul class="kpop-chart-inline__sales-list">
                  {{#each this.salesScopes as |scope|}}
                    <li class="kpop-chart-inline__sales-row {{unless scope.available 'is-pending'}}">
                      <div class="kpop-chart-inline__sales-main">
                        <span class="kpop-chart-inline__sales-label">{{scope.label}}</span>
                        <span class="kpop-chart-inline__sales-note">{{scope.note}}</span>
                      </div>
                      <span class="kpop-chart-inline__sales-value">{{scope.value}}</span>
                    </li>
                  {{/each}}
                </ul>
              </div>
            {{/if}}

            {{#if this.ichartOpen}}
              <div class="kpop-chart-inline__drawer">
                <div class="kpop-chart-inline__drawer-head">
                  <span class="kpop-chart-inline__drawer-title">iChart 平台明细</span>
                  <span class="kpop-chart-inline__drawer-note">仅含平台、榜单、涨跌、名次</span>
                </div>
                <KpopChartInlineDetail
                  @loading={{this.detailLoading}}
                  @platforms={{this.platforms}}
                  @rows={{this.detailRows}}
                />
              </div>
            {{/if}}
          </section>
        {{/if}}
      {{else if this.isPreview}}
        <p class="kpop-chart-inline__notice">
          这里暂时没有榜单数据，发布后会自动更新。
        </p>
      {{/if}}
    </div>
  </template>
}
