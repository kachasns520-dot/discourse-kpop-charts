import { apiInitializer } from "discourse/lib/api";
import KpopChartInline from "../components/kpop-chart-inline.gjs";
import KpopChartInsertModal from "../components/kpop-chart-insert-modal.gjs";

export default apiInitializer((api) => {
  const siteSettings = api.container.lookup("service:site-settings");
  const modal = api.container.lookup("service:modal");
  const currentUser = api.getCurrentUser();

  if (!siteSettings.kpop_charts_enabled) {
    return;
  }

  api.addComposerToolbarPopupMenuOption({
    name: "kpop-chart",
    icon: "chart-line",
    label: "kpop_charts.composer.insert",
    group: "insertions",
    condition: (composer) => {
      return Boolean(
        currentUser &&
          siteSettings.kpop_charts_inline_enabled &&
          composer?.model
      );
    },
    action: (toolbarEvent) => {
      modal.show(KpopChartInsertModal, {
        model: { toolbarEvent },
      });
    },
  });

  api.decorateCookedElement((cooked, helper) => {
    if (!helper?.renderGlimmer || !siteSettings.kpop_charts_inline_enabled) {
      return;
    }

    const isPreview = cooked.classList.contains("d-editor-preview");
    const model = helper.getModel?.();
    const topicId =
      helper.post?.topic_id || model?.topic_id || model?.topic?.id || null;

    cooked.querySelectorAll(".kpop-chart-embed").forEach((element) => {
      if (element.dataset.kpopMounted === "1") {
        return;
      }
      element.dataset.kpopMounted = "1";

      helper.renderGlimmer(element, KpopChartInline, {
        artist: element.dataset.artist,
        album: element.dataset.album,
        style: element.dataset.style,
        sections: element.dataset.sections,
        topicId,
        isPreview,
      });
    });
  });
});

