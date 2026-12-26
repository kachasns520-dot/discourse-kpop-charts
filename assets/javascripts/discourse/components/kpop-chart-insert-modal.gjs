import Component from "@glimmer/component";
import { tracked } from "@glimmer/tracking";
import { fn } from "@ember/helper";
import { on } from "@ember/modifier";
import { action } from "@ember/object";
import { service } from "@ember/service";
import { ajax } from "discourse/lib/ajax";
import DModal from "discourse/ui-kit/d-modal";
import { fetchDraftMatch } from "../lib/kpop-chart-preview-cache.js";


export default class KpopChartInsertModal extends Component {
  @service composer;
  @service siteSettings;

  @tracked loading = true;
  @tracked match = null;
  @tracked mode = "dynamic";
  @tracked style = "list";
  @tracked sections = ["ichart", "sales", "stage"];
  @tracked searchQuery = "";
  @tracked searchResults = { artists: [], albums: [] };
  @tracked searching = false;
  @tracked selectedArtistKey = null;
  @tracked selectedAlbum = null;

  searchTimer = null;

  constructor() {
    super(...arguments);
    this.style = this.siteSettings.kpop_charts_inline_default_style || "list";
    this.loadMatch();
  }

  willDestroy() {
    super.willDestroy(...arguments);
    if (this.searchTimer) {
      clearTimeout(this.searchTimer);
    }
  }


  get isDynamicMode() {
    return this.mode === "dynamic";
  }

  get isFixedMode() {
    return this.mode === "fixed";
  }

  get cannotInsert() {
    return !this.canInsert;
  }

  get composerModel() {
    return this.composer?.model;
  }

  get topicId() {
    return this.composerModel?.topic?.id || this.composerModel?.post?.topic_id || null;
  }

  get title() {
    return this.composerModel?.title || "";
  }

  get tags() {
    return Array(this.composerModel?.tags || []);
  }

  get raw() {
    return (
      this.composerModel?.reply ||
      document.querySelector(".d-editor-input")?.value ||
      ""
    );
  }

  get detectedArtists() {
    return this.match?.artists || [];
  }

  get detectedAlbum() {
    return this.match?.album;
  }

  get isLocked() {
    return Boolean(this.match?.locked);
  }

  get canInsert() {
    if (this.mode === "dynamic") {
      return Boolean(this.detectedArtists.length || this.detectedAlbum);
    }
    return Boolean(this.selectedArtistKey || this.selectedAlbum);
  }

  get selectedLabel() {
    if (this.selectedAlbum) {
      return `${this.selectedAlbum.title} · ${this.selectedAlbum.artist_name}`;
    }
    if (this.selectedArtistKey) {
      return this.selectedArtistKey;
    }
    return "";
  }

  get fixedArtistKey() {
    return this.selectedAlbum?.artist_key || this.selectedArtistKey;
  }

  get fixedAlbumKey() {
    return this.selectedAlbum?.key || null;
  }

  get isTableStyle() {
    return this.style === "table";
  }

  get isListStyle() {
    return this.style === "list";
  }

  get isTimelineStyle() {
    return this.style === "timeline";
  }

  get hasIchartSection() {
    return this.sections.includes("ichart");
  }

  get hasSalesSection() {
    return this.sections.includes("sales");
  }

  get hasStageSection() {
    return this.sections.includes("stage");
  }


  async loadMatch() {
    try {
      this.match = await fetchDraftMatch({
        title: this.title,
        tags: this.tags,
        raw: this.raw,
        topicId: this.topicId,
      });
      if (this.match?.artists?.length) {
        this.selectedArtistKey = this.match.artists[0].key;
      }
      if (this.match?.album) {
        this.selectedAlbum = this.match.album;
      }
    } catch {
      this.match = null;
    } finally {
      this.loading = false;
    }
  }

  @action
  setMode(mode) {
    this.mode = mode;
  }

  @action
  setStyle(style) {
    this.style = style;
  }

  @action
  toggleSection(section) {
    if (this.sections.includes(section)) {
      if (this.sections.length > 1) {
        this.sections = this.sections.filter((item) => item !== section);
      }
    } else {
      this.sections = [...this.sections, section];
    }
  }

  @action
  onSearchInput(event) {
    this.searchQuery = event.target.value;
    if (this.searchTimer) {
      clearTimeout(this.searchTimer);
    }
    if (!this.searchQuery.trim()) {
      this.searchResults = { artists: [], albums: [] };
      this.searching = false;
      return;
    }
    this.searchTimer = setTimeout(() => this.search(), 250);
  }

  async search() {
    const query = this.searchQuery.trim();
    if (!query) {
      return;
    }
    this.searching = true;
    try {
      this.searchResults = await ajax("/kpop-charts/search.json", {
        data: { q: query },
      });
    } catch {
      this.searchResults = { artists: [], albums: [] };
    } finally {
      this.searching = false;
    }
  }

  @action
  selectArtist(artist) {
    this.selectedArtistKey = artist.key;
    this.selectedAlbum = null;
    this.mode = "fixed";
  }

  @action
  selectAlbum(album) {
    this.selectedAlbum = album;
    this.selectedArtistKey = album.artist_key;
    this.mode = "fixed";
  }

  @action
  insert() {
    if (!this.canInsert) {
      return;
    }

    const attrs = [
      `style="${this.style}"`,
      `sections="${this.sections.join(",")}"`,
    ];

    if (this.mode === "fixed") {
      if (this.fixedArtistKey) {
        attrs.push(`artist="${this.fixedArtistKey}"`);
      }
      if (this.fixedAlbumKey) {
        attrs.push(`album="${this.fixedAlbumKey}"`);
      }
    }

    this.args.model.toolbarEvent.addText(`\n[kpop-chart ${attrs.join(" ")}]\n`);
    this.args.closeModal?.();
  }

  <template>
    <DModal
      class="kpop-chart-insert"
      @closeModal={{@closeModal}}
      @hideFooter={{true}}
      @title="插入成绩块"
    >
      <:body>
        <div class="kpop-chart-insert__body">
          {{#if this.loading}}
            <p class="kpop-chart-insert__hint">正在识别当前帖…</p>
          {{else}}
            <section class="kpop-chart-insert__section">
              <h3>当前帖</h3>
              {{#if this.detectedArtists.length}}
                <p class="kpop-chart-insert__detected">
                  <strong>艺人：</strong>
                  {{#each this.detectedArtists as |artist|}}
                    <span class="kpop-chart-insert__chip">{{artist.name}}</span>
                  {{/each}}
                  {{#if this.isLocked}}
                    <span class="kpop-chart-insert__lock">已锁定</span>
                  {{/if}}
                </p>
              {{else}}
                <p class="kpop-chart-insert__hint">
                  没识别到当前帖的艺人，请在下面手动搜索。
                </p>
              {{/if}}
              {{#if this.detectedAlbum}}
                <p class="kpop-chart-insert__detected">
                  <strong>专辑：</strong>{{this.detectedAlbum.title}}
                  <span class="kpop-chart-insert__muted">
                    {{this.detectedAlbum.artist_name}}
                  </span>
                </p>
              {{/if}}
            </section>

            <section class="kpop-chart-insert__section">
              <h3>关联方式</h3>
              <label class="kpop-chart-insert__radio">
                <input
                  checked={{this.isDynamicMode}}
                  name="kpop-chart-mode"
                  type="radio"
                  {{on "click" (fn this.setMode "dynamic")}}
                />
                <span>
                  <strong>随当前帖动态关联</strong>
                  <small>插入 [kpop-chart]；帖子关联变了，块也跟着变。</small>
                </span>
              </label>
              <label class="kpop-chart-insert__radio">
                <input
                  checked={{this.isFixedMode}}
                  name="kpop-chart-mode"
                  type="radio"
                  {{on "click" (fn this.setMode "fixed")}}
                />
                <span>
                  <strong>固定写入指定 key</strong>
                  <small>插入 artist / album 参数；引用别的艺人或专辑时用这个。</small>
                </span>
              </label>
            </section>

            <section class="kpop-chart-insert__section">
              <h3>换一个艺人或专辑</h3>
              <input
                class="kpop-chart-insert__search"
                placeholder="搜韩文、中文、英文或罗马音"
                type="search"
                value={{this.searchQuery}}
                {{on "input" this.onSearchInput}}
              />
              {{#if this.searching}}
                <p class="kpop-chart-insert__hint">搜索中…</p>
              {{/if}}
              {{#if this.searchResults.albums.length}}
                <div class="kpop-chart-insert__results">
                  <h4>专辑</h4>
                  {{#each this.searchResults.albums as |album|}}
                    <button
                      class="kpop-chart-insert__result"
                      type="button"
                      {{on "click" (fn this.selectAlbum album)}}
                    >
                      <span>{{album.title}}</span>
                      <small>{{album.artist_name}} · {{album.release_date}}</small>
                    </button>
                  {{/each}}
                </div>
              {{/if}}
              {{#if this.searchResults.artists.length}}
                <div class="kpop-chart-insert__results">
                  <h4>艺人</h4>
                  {{#each this.searchResults.artists as |artist|}}
                    <button
                      class="kpop-chart-insert__result"
                      type="button"
                      {{on "click" (fn this.selectArtist artist)}}
                    >
                      <span>{{artist.name}}</span>
                      <small>{{artist.aliases}}</small>
                    </button>
                  {{/each}}
                </div>
              {{/if}}
              {{#if this.selectedLabel}}
                <p class="kpop-chart-insert__selected">
                  已选：<strong>{{this.selectedLabel}}</strong>
                </p>
              {{/if}}
            </section>

            <section class="kpop-chart-insert__section">
              <h3>版式</h3>
              <div class="kpop-chart-insert__styles">
                <label class="kpop-chart-insert__style">
                  <input checked={{this.isTableStyle}} name="kpop-chart-style" type="radio" value="table" {{on "click" (fn this.setStyle "table")}} />
                  A · 三行小表
                </label>
                <label class="kpop-chart-insert__style">
                  <input checked={{this.isListStyle}} name="kpop-chart-style" type="radio" value="list" {{on "click" (fn this.setStyle "list")}} />
                  B · 主方案
                </label>
                <label class="kpop-chart-insert__style">
                  <input checked={{this.isTimelineStyle}} name="kpop-chart-style" type="radio" value="timeline" {{on "click" (fn this.setStyle "timeline")}} />
                  C · 叙事时间线
                </label>
              </div>
            </section>

            <section class="kpop-chart-insert__section">
              <h3>显示哪几块</h3>
              <div class="kpop-chart-insert__sections">
                <label class="kpop-chart-insert__section-toggle">
                  <input checked={{this.hasIchartSection}} type="checkbox" value="ichart" {{on "click" (fn this.toggleSection "ichart")}} />
                  iChart 综合
                </label>
                <label class="kpop-chart-insert__section-toggle">
                  <input checked={{this.hasSalesSection}} type="checkbox" value="sales" {{on "click" (fn this.toggleSection "sales")}} />
                  销量
                </label>
                <label class="kpop-chart-insert__section-toggle">
                  <input checked={{this.hasStageSection}} type="checkbox" value="stage" {{on "click" (fn this.toggleSection "stage")}} />
                  打歌舞台
                </label>
              </div>
            </section>

            <div class="kpop-chart-insert__footer">
              <button
                class="btn btn-primary"
                disabled={{this.cannotInsert}}
                type="button"
                {{on "click" this.insert}}
              >
                插入成绩块
              </button>
              <button class="btn btn-default" type="button" {{on "click" @closeModal}}>
                取消
              </button>
            </div>
          {{/if}}
        </div>
      </:body>
    </DModal>
  </template>
}




