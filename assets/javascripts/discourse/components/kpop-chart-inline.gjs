import Component from "@glimmer/component";
import { tracked } from "@glimmer/tracking";
import { on } from "@ember/modifier";
import { action } from "@ember/object";
import { service } from "@ember/service";
import { ajax } from "discourse/lib/ajax";
import dIcon from "discourse/ui-kit/helpers/d-icon";
import I18n, { i18n } from "discourse-i18n";
import { fetchDraftMatch, fetchEmbed } from "../lib/kpop-chart-preview-cache.js";
import KpopChartInlineDetail from "./kpop-chart-inline-detail.gjs";

const STYLES = ["table", "list", "timeline"];
const SECTIONS = ["ichart", "sales", "stage"];
const STAGE_RESULTS = ["win", "candidate", "appearance"];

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

  get isEmptyAlbum() {
    return Boolean(this.payload?.album) && !this.hasData;
  }

  get showArtistFallback() {
    return this.payload?.context?.fallback === "artist";
  }

  get editorialStatusNote() {
    const sections = [];
    if (this.showIchart) {
      sections.push("iChart");
    }
    if (this.showSales) {
      sections.push(i18n("kpop_charts.inline.table.sales"));
    }
    if (this.showStage) {
      sections.push(i18n("kpop_charts.inline.table.stage"));
    }
    if (!sections.length) {
      return "";
    }
    return i18n(
      this.showArtistFallback
        ? "kpop_charts.inline.editorial.artist_status"
        : "kpop_charts.inline.editorial.status",
      { sections: sections.join(" / ") }
    );
  }

  get ichartOpen() {
    return this.openPanel === "ichart";
  }

  get salesOpen() {
    return this.openPanel === "sales";
  }

  get stageOpen() {
    return this.openPanel === "stage";
  }

  get hasStageWinDetail() {
    return this.showStage && this.stageWinRows.length > 0;
  }

  get stageDrawerToggleLabel() {
    return this.stageOpen
      ? i18n("kpop_charts.inline.toggle.collapse_stage")
      : i18n("kpop_charts.inline.toggle.expand_stage");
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
    return i18n("kpop_charts.inline.ichart.meta", {
      days: ichart.days,
      peak: ichart.peak,
    });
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

  get ichartToggleLabel() {
    return this.ichartOpen
      ? i18n("kpop_charts.inline.toggle.collapse_detail")
      : i18n("kpop_charts.inline.toggle.expand_detail");
  }

  get ichartDrawerToggleLabel() {
    return this.ichartOpen
      ? i18n("kpop_charts.inline.toggle.collapse_ichart")
      : i18n("kpop_charts.inline.toggle.expand_ichart");
  }

  get salesDrawerToggleLabel() {
    return this.salesOpen
      ? i18n("kpop_charts.inline.toggle.collapse_sales")
      : i18n("kpop_charts.inline.toggle.expand_sales");
  }

  get salesRows() {
    return this.payload?.sales?.rows || [];
  }

  get salesScopeDefinitions() {
    return [
      {
        key: "realtime",
        label: i18n("kpop_charts.sales_scopes.realtime.label"),
        note: i18n("kpop_charts.sales_scopes.realtime.note"),
      },
      {
        key: "daily",
        label: i18n("kpop_charts.sales_scopes.daily.label"),
        note: i18n("kpop_charts.sales_scopes.daily.note"),
      },
      {
        key: "weekly",
        label: i18n("kpop_charts.sales_scopes.weekly.label"),
        note: i18n("kpop_charts.sales_scopes.weekly.note"),
      },
      {
        key: "monthly",
        label: i18n("kpop_charts.sales_scopes.monthly.label"),
        note: i18n("kpop_charts.sales_scopes.monthly.note"),
      },
      {
        key: "hanteo_detail",
        label: i18n("kpop_charts.sales_scopes.hanteo_detail.label"),
        note: i18n("kpop_charts.sales_scopes.hanteo_detail.note"),
      },
      {
        key: "circle",
        label: i18n("kpop_charts.sales_scopes.circle.label"),
        note: i18n("kpop_charts.sales_scopes.circle.note"),
      },
    ];
  }

  get primarySalesScope() {
    return (
      this.salesScopeDefinitions.find(
        (scope) => scope.key === this.primarySalesScopeKey
      ) || this.salesScopeDefinitions[2]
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

  get primarySalesValue() {
    const row = this.primarySalesRow;
    if (!row) {
      return i18n("kpop_charts.inline.tbd");
    }
    const rank = Number(row.rank);
    return rank > 0 ? `#${rank}` : this.salesVolumeLabel(row);
  }

  get primarySalesNote() {
    const row = this.primarySalesRow;
    if (!row || Number(row.rank) <= 0) {
      return "";
    }
    return Number(row.sales_volume) > 0 ? this.salesVolumeLabel(row) : "";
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
    return this.salesScopeDefinitions
      .map((scope) => {
        const row = this.salesRows.find(
          (item) => this.salesScopeKey(item) === scope.key
        );
        return {
          ...scope,
          available: Boolean(row),
          value: row
            ? this.salesScopeValue(row, scope.key)
            : i18n("kpop_charts.inline.tbd"),
        };
      });
  }

  get summaryTitle() {
    const title = this.payload?.album?.title;
    if (title) {
      return i18n("kpop_charts.inline.album_title", { title });
    }
    return (
      this.payload?.artist_names?.[0] || i18n("kpop_charts.inline.summary_fallback")
    );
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
            ? ` · ${this.salesVolumeLabel(row)}`
            : "";
        return `${row.label} #${row.rank}${volume}`;
      })
      .join(" · ");
  }

  get stage() {
    return this.payload?.stage;
  }

  get stageCountLabel() {
    return this.stage
      ? i18n("kpop_charts.stage.shows_count", { value: this.stage.count })
      : "";
  }

  get stageWinLabel() {
    return this.stage
      ? i18n("kpop_charts.stage.wins_count", { value: this.stage.wins })
      : "";
  }

  get stageLabel() {
    if (!this.stage) {
      return "";
    }
    return i18n("kpop_charts.stage.summary", {
      value: this.stage.count,
      wins: this.stage.wins,
    });
  }

  get stageShowItems() {
    return [
      ...new Set(
        (this.stage?.shows || [])
          .map((show) => show.show)
          .filter(Boolean)
      ),
    ];
  }

  get stageShows() {
    return this.stageShowItems.join(" · ");
  }

  get stageVideoUrl() {
    return (
      this.stage?.shows?.find((show) => show.result === "win" && show.url)
        ?.url ||
      this.stage?.shows?.find((show) => show.url)?.url ||
      ""
    );
  }

  get stageWinRows() {
    return [...(this.stage?.shows || [])]
      .filter((show) => show.result === "win")
      .sort((a, b) => String(b.date).localeCompare(String(a.date)));
  }

  get stageWinVideos() {
    return this.stageWinRows.filter((show) => show.url);
  }

  get platforms() {
    return this.payload?.platforms || [];
  }

  get timelineShows() {
    return [...(this.stage?.shows || [])].sort((a, b) =>
      String(a.date).localeCompare(String(b.date))
    );
  }

  get timelineIchartText() {
    if (!this.showIchart) {
      return "";
    }
    return i18n("kpop_charts.inline.timeline.ichart", {
      label: this.ichartLabel,
      meta: this.ichartMeta,
      pak: this.ichartPak,
      ak: this.ichartAk,
    });
  }

  get timelineSalesText() {
    if (!this.showSales) {
      return "";
    }
    return i18n("kpop_charts.inline.timeline.sales", {
      sales: this.salesLabel,
    });
  }

  get timelineStageText() {
    if (!this.showStage) {
      return "";
    }
    return i18n("kpop_charts.inline.timeline.stage", {
      stage: this.stageLabel,
      shows: this.stageShows,
    });
  }

  get previewEmptyText() {
    return i18n("kpop_charts.inline.preview_empty");
  }

  formatNumber(value) {
    const locale = I18n.currentLocale?.()?.replace("_", "-") || undefined;
    try {
      return new Intl.NumberFormat(locale).format(value);
    } catch {
      return new Intl.NumberFormat().format(value);
    }
  }

  resultLabel(result) {
    if (STAGE_RESULTS.includes(result)) {
      return i18n(`kpop_charts.stage.result.${result}`);
    }
    return i18n("kpop_charts.stage.result.appearance");
  }

  salesScopeKey(row) {
    const source = String(row.source || "").toLowerCase();
    const label = String(row.label || "");
    if (source.startsWith("circle.") || label.includes("Circle")) {
      return "circle";
    }
    if (source.includes("hanteo")) {
      if (source.includes("detail") || source.includes("initial")) {
        return "hanteo_detail";
      }
      if (source.includes("month")) {
        return "monthly";
      }
      if (source.includes("daily")) {
        return "daily";
      }
      if (source.includes("real")) {
        return "realtime";
      }
      if (source.includes("week")) {
        return "weekly";
      }
    }
    return null;
  }

  salesScopeValue(row, scopeKey) {
    const volume = Number(row.sales_volume);
    if (!(volume > 0)) {
      return i18n("kpop_charts.inline.tbd");
    }
    const count = this.salesVolumeLabel(row);
    const rank = Number(row.rank);
    if (
      ["realtime", "daily", "weekly", "monthly", "circle"].includes(
        scopeKey
      ) &&
      rank > 0
    ) {
      return `#${rank} · ${count}`;
    }
    return count;
  }

  salesVolumeLabel(row) {
    const volume = Number(row.sales_volume);
    return volume > 0
      ? i18n("kpop_charts.units.sales", {
          value: this.formatNumber(volume),
        })
      : i18n("kpop_charts.inline.tbd");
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
  toggleSales(event) {
    this.togglePanel("sales", event);
  }

  @action
  async toggleIchart(event) {
    this.togglePanel("ichart", event);
    if (this.ichartOpen) {
      await this.prefetchDetail();
    }
  }

  @action
  toggleStage(event) {
    this.togglePanel("stage", event);
  }

  togglePanel(panel, event) {
    const button = event?.currentTarget;
    const beforeTop = button?.getBoundingClientRect().top;
    this.openPanel = this.openPanel === panel ? null : panel;
    if (!button || beforeTop == null) {
      return;
    }
    const adjust = () => {
      if (!button.isConnected) {
        return;
      }
      const delta = button.getBoundingClientRect().top - beforeTop;
      if (Math.abs(delta) > 1) {
        window.scrollBy(0, delta);
      }
    };
    requestAnimationFrame(() => requestAnimationFrame(adjust));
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
      this.payload = await fetchEmbed(data);
    } catch {
      this.payload = null;
    } finally {
      this.loading = false;
      if (this.openPanel === "ichart" && !this.showIchart) {
        this.openPanel = null;
      }
    }
  }

  <template>
    <div class="kpop-chart-inline" ...attributes>
      {{#if this.loading}}
        {{#if this.isPreview}}
          <p class="kpop-chart-inline__notice">{{i18n "kpop_charts.inline.loading"}}</p>
        {{/if}}
      {{else if this.hasData}}
        {{#if this.isTable}}
          <table class="kpop-chart-inline__table">
            <thead>
              <tr>
                <th>{{i18n "kpop_charts.inline.table.dimension"}}</th>
                <th>{{i18n "kpop_charts.inline.table.result"}}</th>
                <th>{{i18n "kpop_charts.inline.table.extra"}}</th>
              </tr>
            </thead>
            <tbody>
              {{#if this.showIchart}}
                <tr>
                  <th scope="row">{{i18n "kpop_charts.inline.table.audio"}}</th>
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
                      {{this.ichartToggleLabel}}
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
                  <th scope="row">{{i18n "kpop_charts.inline.table.sales"}}</th>
                  <td>{{this.salesLabel}}</td>
                  <td></td>
                </tr>
              {{/if}}
              {{#if this.showStage}}
                <tr>
                  <th scope="row">{{i18n "kpop_charts.inline.table.stage"}}</th>
                  <td>{{this.stageLabel}}</td>
                  <td>{{this.stageShows}}</td>
                </tr>
              {{/if}}
            </tbody>
          </table>
        {{else if this.isTimeline}}
          {{#if this.showIchart}}
            <p class="kpop-chart-inline__prose">
              {{this.timelineIchartText}}
            </p>
            <button
              aria-expanded={{if this.ichartOpen "true" "false"}}
              class="kpop-chart-inline__toggle"
              type="button"
              {{on "click" this.toggleIchart}}
            >
              {{this.ichartToggleLabel}}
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
              {{this.timelineSalesText}}
            </p>
          {{/if}}
          {{#if this.showStage}}
            <p class="kpop-chart-inline__prose">
              {{this.timelineStageText}}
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
                    >{{i18n "kpop_charts.stage.watch"}}</a>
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
              {{#if this.editorialStatusNote}}
                <span class="kpop-chart-inline__summary-status">{{this.editorialStatusNote}}</span>
              {{/if}}
            </header>

            <div class="kpop-chart-inline__summary-sections">
              {{#if this.showIchart}}
                <div class="kpop-chart-inline__summary-section kpop-chart-inline__summary-section--ichart">
                  <div class="kpop-chart-inline__summary-metric">
                    <span class="kpop-chart-inline__metric-label">{{this.payload.ichart.source}}</span>
                    <div class="kpop-chart-inline__metric-value-line">
                      <strong class="kpop-chart-inline__metric-value">{{this.ichartRankText}}</strong>
                      <span class="kpop-chart-inline__metric-note">PAK {{this.ichartPak}} · AK {{this.ichartAk}}</span>
                    </div>
                  </div>
                  <button
                    aria-expanded={{if this.ichartOpen "true" "false"}}
                    class="kpop-chart-inline__drawer-toggle kpop-chart-inline__section-toggle"
                    type="button"
                    {{on "click" this.toggleIchart}}
                  >
                    <span>{{this.ichartDrawerToggleLabel}}</span>
                    <span class="kpop-chart-inline__drawer-icon {{if this.ichartOpen 'is-open'}}">
                      {{dIcon "angle-down"}}
                    </span>
                  </button>
                  {{#if this.ichartOpen}}
                    <div class="kpop-chart-inline__drawer kpop-chart-inline__section-drawer">
                      <div class="kpop-chart-inline__drawer-head">
                        <span class="kpop-chart-inline__drawer-title">{{i18n "kpop_charts.inline.ichart.drawer_title"}}</span>
                        <span class="kpop-chart-inline__drawer-note">{{i18n "kpop_charts.inline.ichart.drawer_note"}}</span>
                      </div>
                      <div class="kpop-chart-inline__panel-box">
                        <KpopChartInlineDetail
                          @loading={{this.detailLoading}}
                          @platforms={{this.platforms}}
                          @rows={{this.detailRows}}
                        />
                      </div>
                    </div>
                  {{/if}}
                </div>
              {{/if}}

              {{#if this.showSales}}
                <div class="kpop-chart-inline__summary-section kpop-chart-inline__summary-section--sales">
                  <div class="kpop-chart-inline__summary-metric">
                    <span class="kpop-chart-inline__metric-label">{{this.primarySalesScope.label}}</span>
                    <div class="kpop-chart-inline__metric-value-line">
                      <strong class="kpop-chart-inline__metric-value">{{this.primarySalesValue}}</strong>
                      {{#if this.primarySalesNote}}
                        <span class="kpop-chart-inline__metric-note">{{this.primarySalesNote}}</span>
                      {{/if}}
                    </div>
                  </div>
                  <button
                    aria-expanded={{if this.salesOpen "true" "false"}}
                    class="kpop-chart-inline__drawer-toggle kpop-chart-inline__section-toggle"
                    type="button"
                    {{on "click" this.toggleSales}}
                  >
                    <span>{{this.salesDrawerToggleLabel}}</span>
                    <span class="kpop-chart-inline__drawer-icon {{if this.salesOpen 'is-open'}}">
                      {{dIcon "angle-down"}}
                    </span>
                  </button>
                  {{#if this.salesOpen}}
                    <div class="kpop-chart-inline__drawer kpop-chart-inline__section-drawer">
                      <div class="kpop-chart-inline__drawer-head">
                        <span class="kpop-chart-inline__drawer-title">{{i18n "kpop_charts.inline.sales_drawer.title"}}</span>
                        <span class="kpop-chart-inline__drawer-note">{{i18n "kpop_charts.inline.sales_drawer.note"}}</span>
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
                </div>
              {{/if}}

              {{#if this.showStage}}
                <div class="kpop-chart-inline__summary-section kpop-chart-inline__summary-section--stage">
                  <div class="kpop-chart-inline__summary-metric">
                    <span class="kpop-chart-inline__metric-label">{{i18n "kpop_charts.inline.editorial.stage_label"}}</span>
                    <div class="kpop-chart-inline__metric-value-line">
                      <strong class="kpop-chart-inline__metric-value">{{this.stageCountLabel}}</strong>
                      <span class="kpop-chart-inline__metric-note">{{this.stageWinLabel}}</span>
                    </div>
                  </div>
                  {{#if this.hasStageWinDetail}}
                    <button
                      aria-expanded={{if this.stageOpen "true" "false"}}
                      class="kpop-chart-inline__drawer-toggle kpop-chart-inline__section-toggle"
                      type="button"
                      {{on "click" this.toggleStage}}
                    >
                      <span>{{this.stageDrawerToggleLabel}}</span>
                      <span class="kpop-chart-inline__drawer-icon {{if this.stageOpen 'is-open'}}">
                        {{dIcon "angle-down"}}
                      </span>
                    </button>
                    {{#if this.stageOpen}}
                      <div class="kpop-chart-inline__drawer kpop-chart-inline__section-drawer">
                        <div class="kpop-chart-inline__drawer-head">
                          <span class="kpop-chart-inline__drawer-title">{{i18n "kpop_charts.inline.stage_drawer.title"}}</span>
                          <span class="kpop-chart-inline__drawer-note">{{i18n "kpop_charts.inline.stage_drawer.note"}}</span>
                        </div>
                        <div class="kpop-chart-inline__stage-win-list">
                          {{#each this.stageWinRows as |win|}}
                            <div class="kpop-chart-inline__stage-win-row">
                              <div class="kpop-chart-inline__stage-win-main">
                                <span class="kpop-chart-inline__stage-win-show">{{win.show}}</span>
                                <span class="kpop-chart-inline__stage-win-date">{{win.date}}</span>
                              </div>
                              {{#if win.url}}
                                <a
                                  class="kpop-chart-inline__stage-win-video"
                                  href={{win.url}}
                                  rel="noopener noreferrer"
                                  target="_blank"
                                >{{i18n "kpop_charts.inline.editorial.win_video"}} ↗</a>
                              {{else}}
                                <span class="kpop-chart-inline__stage-win-empty">{{i18n "kpop_charts.inline.stage_drawer.no_video"}}</span>
                              {{/if}}
                            </div>
                          {{/each}}
                        </div>
                      </div>
                    {{/if}}
                  {{/if}}
                </div>
              {{/if}}
            </div>
          </section>
        {{/if}}
      {{else if this.isPreview}}
        <p class="kpop-chart-inline__notice">
          {{this.previewEmptyText}}
        </p>
      {{else if this.isEmptyAlbum}}
        <p class="kpop-chart-inline__notice">
          {{i18n "kpop_charts.inline.empty_album"}}
        </p>
      {{/if}}
    </div>
  </template>
}
