# frozen_string_literal: true

require "rails_helper"

RSpec.describe Jobs::KpopChartsSyncAll do
  it "runs the coordinator immediately" do
    allow(DiscourseKpopCharts::SyncCoordinator).to receive(:run_due!).and_return({})

    described_class.new.execute({})

    expect(DiscourseKpopCharts::SyncCoordinator).to have_received(:run_due!).with(
      force: true,
    )
  end
end
