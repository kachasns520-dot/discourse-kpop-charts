# frozen_string_literal: true

module DiscourseKpopCharts
  class SyncController < ::ApplicationController
    requires_plugin DiscourseKpopCharts::PLUGIN_NAME

    skip_before_action :check_xhr, only: :create

    before_action :ensure_admin
    before_action :ensure_enabled

    def create
      job = Jobs.enqueue(:kpop_charts_sync_all)
      job_id = job.respond_to?(:id) ? job.id : job
      render json: { queued: true, job_id: job_id }, status: :accepted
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
