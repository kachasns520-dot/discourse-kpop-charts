# frozen_string_literal: true

module DiscourseKpopCharts
  class SyncController < ::ApplicationController
    requires_plugin DiscourseKpopCharts::PLUGIN_NAME

    skip_before_action :check_xhr, only: :create

    before_action :ensure_admin
    before_action :ensure_enabled

    def create
      render json: {
               "ichart" => IchartImporter.sync!,
               "hanteo" => HanteoSync.sync!,
               "hanteo_detail" => HanteoDetailSync.sync!,
               "stage" => StageSync.sync!,
               "circle" => CircleSync.sync!,
             }
    end

    private

    def ensure_admin
      raise Discourse::InvalidAccess unless current_user&.admin?
    end

    def ensure_enabled
      raise Discourse::NotFound unless SiteSetting.kpop_charts_enabled
    end
  end
end
