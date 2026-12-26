import { render } from "@ember/test-helpers";
import { module, test } from "qunit";
import { setupRenderingTest } from "discourse/tests/helpers/component-test";
import KpopChartInlineDetail from "discourse/plugins/discourse-kpop-charts/discourse/components/kpop-chart-inline-detail";

module("Integration | Component | kpop-chart-inline-detail", function (hooks) {
  setupRenderingTest(hooks);

  test("renders translated table headers and rows", async function (assert) {
    this.rows = [
      { platform: "Melon", chart: "Daily chart", rank: 3, change: 2 },
    ];

    await render(
      <template>
        <KpopChartInlineDetail @rows={{this.rows}} />
      </template>
    );

    assert.strictEqual(
      this.element.querySelectorAll(".kpop-chart-inline__detail-table thead th")
        .length,
      4
    );
    assert.strictEqual(
      this.element
        .querySelector(".kpop-chart-inline__detail-table thead th")
        .textContent.trim(),
      "Platform"
    );
    assert.true(this.element.textContent.includes("Melon"));
    assert.true(this.element.textContent.includes("#3"));
    assert.strictEqual(
      this.element.querySelector(".kpop-chart-inline__change").textContent.trim(),
      "+2"
    );
  });

  test("shows the loading label", async function (assert) {
    this.rows = [];

    await render(
      <template>
        <KpopChartInlineDetail @loading={{true}} @rows={{this.rows}} />
      </template>
    );

    assert.strictEqual(
      this.element.querySelector(".kpop-chart-inline__notice").textContent.trim(),
      "Loading detailed ranking…"
    );
  });
});
