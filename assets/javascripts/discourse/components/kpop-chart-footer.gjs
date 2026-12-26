import Component from "@glimmer/component";
import { tracked } from "@glimmer/tracking";
import { fn } from "@ember/helper";
import { on } from "@ember/modifier";
import { action } from "@ember/object";
import { service } from "@ember/service";
import { ajax } from "discourse/lib/ajax";
import I18n, { i18n } from "discourse-i18n";

const CADENCES = ["hourly", "daily", "weekly", "monthly", "release"];

export default class KpopChartFooter extends Component {
  @service siteSettings;

  @tracked payload = null;
  @tracked tabs = [];
  @tracked activeTab = null;
  @tracked expandedGroups = [];
  @tracked loading = true;

  constructor() {
    super(...arguments);
    this.load();
  }

  get labels() {
    return {
      title: i18n("kpop_charts.footer.title"),
      albumCharts: i18n("kpop_charts.footer.album_charts"),
      trackCharts: i18n("kpop_charts.footer.track_charts"),
      artistOther: i18n("kpop_charts.footer.artist_other"),
      emptyAlbum: i18n("kpop_charts.footer.empty_album"),
      emptyArtist: i18n("kpop_charts.footer.empty_artist"),
      updated: i18n("kpop_charts.footer.updated"),
      peak: i18n("kpop_charts.footer.peak"),
    };
  }

  get topicId() {
    return this.args.outletArgs?.model?.id;
  }

  get album() {
    return this.payload?.album;
  }

  get currentTab() {
    if (!this.tabs.length) {
      return null;
    }
    return this.tabs.find((tab) => tab.active) || this.tabs[0];
  }

  get hasContent() {
    return this.tabs.length > 0;
  }

  get isEmptyAlbum() {
    return Boolean(
      this.album &&
        !this.tabs.some((tab) => tab.key === "album" || tab.key === "track")
    );
  }

  get updatedLabel() {
    if (!this.payload?.updated_at) {
      return "";
    }
    const locale = I18n.currentLocale?.()?.replace("_", "-") || undefined;
    return new Date(this.payload.updated_at).toLocaleString(locale);
  }

  async load() {
    if (
      !this.siteSettings.kpop_charts_enabled ||
      !this.siteSettings.kpop_charts_topic_footer_enabled
    ) {
      this.loading = false;
      return;
    }

    const id = this.topicId;
    if (!id) {
      this.loading = false;
      return;
    }

    try {
      const payload = await ajax(`/kpop-charts/topic/${id}.json`);
      this.payload = payload;
      this.tabs = this.#buildTabs(payload);
    } catch {
      this.payload = null;
      this.tabs = [];
    } finally {
      this.loading = false;
    }
  }

  isActive(key) {
    return this.currentTab?.key === key;
  }

  isExpanded(source) {
    return this.expandedGroups.includes(source);
  }

  isVisible(group, index) {
    return index < 5 || this.isExpanded(group.source);
  }

  totalLabel(count) {
    return i18n("kpop_charts.footer.total", { count });
  }

  cadenceLabel(cadence) {
    const value = String(cadence || "");
    if (!CADENCES.includes(value)) {
      return value;
    }
    return i18n(`kpop_charts.cadence.${value}`);
  }

  @action
  selectTab(key) {
    this.activeTab = key;
    this.tabs = this.tabs.map((tab) => ({ ...tab, active: tab.key === key }));
  }

  @action
  toggleGroup(source) {
    if (this.isExpanded(source)) {
      this.expandedGroups = this.expandedGroups.filter((key) => key !== source);
    } else {
      this.expandedGroups = [...this.expandedGroups, source];
    }
  }

  formatChange(value) {
    const number = Number(value) || 0;
    if (number === 0) {
      return "=";
    }
    return number > 0 ? `▲${number}` : `▼${Math.abs(number)}`;
  }

  changeClass(value) {
    const number = Number(value) || 0;
    return number > 0 ? "is-up" : number < 0 ? "is-down" : "is-flat";
  }

  #buildTabs(payload) {
    const tabs = [];
    const albumCharts = payload?.album?.album_charts || [];
    const trackCharts = payload?.album?.track_charts || [];
    const artistOther = payload?.artist_other || [];

    if (albumCharts.length) {
      tabs.push({
        key: "album",
        label: this.labels.albumCharts,
        groups: albumCharts,
        active: tabs.length === 0,
      });
    }
    if (trackCharts.length) {
      tabs.push({
        key: "track",
        label: this.labels.trackCharts,
        groups: trackCharts,
        active: tabs.length === 0,
      });
    }
    if (artistOther.length) {
      tabs.push({
        key: "artist",
        label: this.labels.artistOther,
        groups: artistOther,
        active: tabs.length === 0,
      });
    }
    return tabs;
  }

  <template>
    {{#if this.loading}}
      <section aria-hidden="true" class="kpop-chart-footer is-loading"></section>
    {{else}}
      {{#if this.hasContent}}
        <section class="kpop-chart-footer" data-kpop-chart>
          <header class="kpop-chart-footer__head">
            <div class="kpop-chart-footer__heading">
              <h2 class="kpop-chart-footer__title">{{this.labels.title}}</h2>
              {{#if this.album}}
                <p class="kpop-chart-footer__album">
                  {{this.album.title}} · {{this.album.artist_name}}
                </p>
              {{/if}}
            </div>
            {{#if this.updatedLabel}}
              <span class="kpop-chart-footer__updated">
                {{this.labels.updated}} {{this.updatedLabel}}
              </span>
            {{/if}}
          </header>
          <div class="kpop-chart-footer__tabs">
            {{#each this.tabs as |tab|}}
              <button class="kpop-chart-footer__tab {{if tab.active 'is-active'}}" type="button" {{on "click" (fn this.selectTab tab.key)}}>
                {{tab.label}}
              </button>
            {{/each}}
          </div>

          <div class="kpop-chart-footer__panels">
            {{#each this.currentTab.groups as |group|}}
              <div class="kpop-chart-footer__group">
                <div class="kpop-chart-footer__group-head">
                  <span class="kpop-chart-footer__source">{{group.label}}</span>
                  <span class="kpop-chart-footer__cadence">{{this.cadenceLabel group.cadence}}</span>
                </div>
                <ol class="kpop-chart-footer__list">
                  {{#each group.rows as |row index|}}
                    {{#if (this.isVisible group index)}}
                      <li class="kpop-chart-footer__row">
                        <span class="kpop-chart-footer__rank">{{row.rank}}</span>
                        <span class="kpop-chart-footer__main">
                          <span class="kpop-chart-footer__song">{{row.title}}</span>
                          <span class="kpop-chart-footer__artist">{{row.artist}}</span>
                        </span>
                        <span class="kpop-chart-footer__change {{this.changeClass row.change}}">
                          {{this.formatChange row.change}}
                        </span>
                        {{#if row.peak}}
                          <span class="kpop-chart-footer__peak">
                            {{this.labels.peak}} {{row.peak}}
                          </span>
                        {{/if}}
                      </li>
                    {{/if}}
                  {{/each}}
                </ol>
                {{#if group.more}}
                  <button class="kpop-chart-footer__more" type="button" {{on "click" (fn this.toggleGroup group.source)}}>
                  {{this.totalLabel group.total_count}}
                </button>
                {{/if}}
              </div>
            {{/each}}
          </div>

          {{#if this.isEmptyAlbum}}
            <p class="kpop-chart-footer__empty">{{this.labels.emptyAlbum}}</p>
          {{/if}}
        </section>
      {{/if}}
    {{/if}}
  </template>
}
