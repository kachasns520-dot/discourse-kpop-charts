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

  get salesSummaryItems() {
    return this.salesRows.map((row) => ({
      label: row.label,
      value: this.salesSummaryValue(row),
    }));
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
      })
      .filter((scope) => scope.available);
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

  salesSummaryValue(row) {
    const rank = Number(row.rank);
    const volume = Number(row.sales_volume);
    if (rank > 0 && volume > 0) {
      return i18n("kpop_charts.inline.rank_value", {
        rank,
        value: this.salesVolumeLabel(row),
      });
    }
    if (rank > 0) {
      return `#${rank}`;
    }
    if (volume > 0) {
      return this.salesVolumeLabel(row);
    }
    return i18n("kpop_charts.inline.tbd");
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
      ["realtime", "daily", "weekly", "monthly"].includes(scopeKey) &&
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
        {{#if this.showArtistFallback}}
          <p class="kpop-chart-inline__fallback-note">
            {{i18n "kpop_charts.inline.artist_fallback"}}
          </p>
        {{/if}}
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
            <p class="kpop-chart-inline__summary-title-line">
              {{#if this.summaryArtist}}
                <span class="kpop-chart-inline__summary-artist">{{this.summaryArtist}}</span>
              {{/if}}
              <strong class="kpop-chart-inline__summary-title">{{this.summaryTitle}}</strong>
            </p>

            {{#if this.showIchart}}
              <p class="kpop-chart-inline__summary-paragraph">
                <strong class="kpop-chart-inline__summary-label">{{i18n "kpop_charts.inline.summary.audio"}}</strong>
                <span class="kpop-chart-inline__summary-strong">{{this.ichartLabel}}</span>
                {{#if this.ichartMeta}}
                  <span class="kpop-chart-inline__summary-muted">{{this.ichartMeta}}</span>
                {{/if}}
                <span class="kpop-chart-inline__summary-muted">PAK {{this.ichartPak}} · AK {{this.ichartAk}}</span>
                {{#if this.platforms.length}}
                  <span class="kpop-chart-inline__summary-separator">·</span>
                  <span class="kpop-chart-inline__summary-inline-list">
                    {{#each this.platforms as |platform|}}
                      <span class="kpop-chart-inline__summary-inline-item">
                        <span class="kpop-chart-inline__summary-muted">{{platform.label}}</span> #{{platform.rank}}
                      </span>
                    {{/each}}
                  </span>
                {{/if}}
              </p>
            {{/if}}
            {{#if this.showSales}}
              <p class="kpop-chart-inline__summary-paragraph">
                <strong class="kpop-chart-inline__summary-label">{{i18n "kpop_charts.inline.summary.sales"}}</strong>
                <span class="kpop-chart-inline__summary-inline-list">
                  {{#each this.salesSummaryItems as |item|}}
                    <span class="kpop-chart-inline__summary-inline-item">
                      <span class="kpop-chart-inline__summary-muted">{{item.label}}</span> {{item.value}}
                    </span>
                  {{/each}}
                </span>
              </p>
            {{/if}}
            {{#if this.showStage}}
              <p class="kpop-chart-inline__summary-paragraph">
                <strong class="kpop-chart-inline__summary-label">{{i18n "kpop_charts.inline.summary.stage"}}</strong>
                <span class="kpop-chart-inline__summary-strong">{{this.stageCountLabel}} · {{this.stageWinLabel}}</span>
                {{#if this.timelineShows.length}}
                  <span class="kpop-chart-inline__summary-separator">·</span>
                  <span class="kpop-chart-inline__summary-inline-list">
                    {{#each this.timelineShows as |show|}}
                      <span class="kpop-chart-inline__summary-inline-item kpop-chart-inline__summary-stage-item">
                        {{#if show.url}}
                          <a
                            class="kpop-chart-inline__summary-link"
                            href={{show.url}}
                            rel="noopener noreferrer"
                            target="_blank"
                          >{{show.show}} {{show.date}} {{this.resultLabel show.result}}</a>
                        {{else}}
                          <span class="kpop-chart-inline__summary-muted">{{show.show}}</span> {{show.date}} {{this.resultLabel show.result}}
                        {{/if}}
                      </span>
                    {{/each}}
                  </span>
                {{/if}}
              </p>
            {{/if}}

            {{#if (or this.showSales this.showIchart)}}
              <div class="kpop-chart-inline__summary-actions">
                {{#if this.showSales}}
                  <button
                    aria-expanded={{if this.salesOpen "true" "false"}}
                    class="kpop-chart-inline__drawer-toggle"
                    type="button"
                    {{on "click" this.toggleSales}}
                  >
                    {{this.salesDrawerToggleLabel}}
                    <span class="kpop-chart-inline__drawer-icon {{if this.salesOpen 'is-open'}}">
                      {{dIcon "angle-down"}}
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
                    {{this.ichartDrawerToggleLabel}}
                    <span class="kpop-chart-inline__drawer-icon {{if this.ichartOpen 'is-open'}}">
                      {{dIcon "angle-down"}}
                    </span>
                  </button>
                {{/if}}
              </div>
            {{/if}}

            {{#if this.salesOpen}}
              <div class="kpop-chart-inline__drawer">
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

            {{#if this.ichartOpen}}
              <div class="kpop-chart-inline__drawer">
                <div class="kpop-chart-inline__drawer-head">
                  <span class="kpop-chart-inline__drawer-title">{{i18n "kpop_charts.inline.ichart.drawer_title"}}</span>
                  <span class="kpop-chart-inline__drawer-note">{{i18n "kpop_charts.inline.ichart.drawer_note"}}</span>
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
