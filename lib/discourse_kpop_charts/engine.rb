# frozen_string_literal: true

module ::DiscourseKpopCharts
  class Engine < ::Rails::Engine
    engine_name PLUGIN_NAME
    isolate_namespace DiscourseKpopCharts

    config.autoload_paths << File.join(config.root, "lib")
  end
end
