import Component from "@glimmer/component";
import { i18n } from "discourse-i18n";

export default class KpopChartInlineDetail extends Component {
  get rows() {
    return this.args.rows || [];
  }

  get platforms() {
    return this.args.platforms || [];
  }

  get loadingLabel() {
    return i18n("kpop_charts.detail.loading");
  }

  changeLabel(value) {
    const change = Number(value) || 0;
    if (change === 0) {
      return "=";
    }
    return change > 0 ? `+${change}` : `${change}`;
  }

  changeClass(value) {
    const change = Number(value) || 0;
    if (change === 0) {
      return "is-flat";
    }
    return change > 0 ? "is-up" : "is-down";
  }

  <template>
    {{#if @loading}}
      <p class="kpop-chart-inline__notice">{{this.loadingLabel}}</p>
    {{else if this.rows.length}}
      <table class="kpop-chart-inline__detail-table">
        <thead>
          <tr>
            <th>{{i18n "kpop_charts.detail.platform"}}</th>
            <th>{{i18n "kpop_charts.detail.chart"}}</th>
            <th>{{i18n "kpop_charts.detail.change"}}</th>
            <th>{{i18n "kpop_charts.detail.rank"}}</th>
          </tr>
        </thead>
        <tbody>
          {{#each this.rows as |row|}}
            <tr>
              <td>{{row.platform}}</td>
              <td>{{row.chart}}</td>
              <td class="kpop-chart-inline__change {{this.changeClass row.change}}">
                {{this.changeLabel row.change}}
              </td>
              <td>#{{row.rank}}</td>
            </tr>
          {{/each}}
        </tbody>
      </table>
    {{else if this.platforms.length}}
      <p class="kpop-chart-inline__platforms">
        {{#each this.platforms as |platform|}}
          <span class="kpop-chart-inline__platform">
            {{platform.label}} #{{platform.rank}}
          </span>
        {{/each}}
      </p>
    {{/if}}
  </template>
}
