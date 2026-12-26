# frozen_string_literal: true

module DiscourseKpopCharts
  class IchartDetail
    ENDPOINT = "https://api.instiz.net/v2/ichart/score/detail/%s"
    REFERER = "https://ichart.kr/"

    PLATFORM_KEYS = {
      "멜론" => "melon",
      "지니" => "genie",
      "유튜브 뮤직" => "youtube_music",
      "스포티파이" => "spotify",
      "플로" => "flo",
      "벅스" => "bugs",
      "바이브" => "vibe",
      "iChart" => "ichart",
    }.freeze

    CHART_KEYS = {
      "일간 차트" => "daily",
      "주간 차트" => "weekly",
      "실시간 차트" => "realtime",
      "인기곡" => "popular",
      "대한민국 TOP 50" => "kr_top50",
      "24시간 인기곡" => "hourly_popular",
      "오늘 TOP 100" => "today_top100",
    }.freeze

    def self.fetch(song_id)
      new(song_id).fetch
    end

    def initialize(song_id)
      @song_id = song_id.to_s[/\A\d+\z/]
    end

    def fetch
      return nil if @song_id.blank?

      uri = URI(format(ENDPOINT, @song_id))
      http = HttpClient.build(uri, read_timeout: 15)

      request = Net::HTTP::Get.new(uri)
      request["Accept"] = "application/json"
      request["Referer"] = REFERER
      request["User-Agent"] = "DiscourseKpopCharts/1.0.0"

      response = http.request(request)
      raise "iChart detail HTTP #{response.code}" unless response.is_a?(Net::HTTPSuccess)

      data = JSON.parse(HttpClient.body(response))
      rows = Array(data["rows"]).flat_map do |group|
        platform = translate(PLATFORM_KEYS, group["label"], "platforms")
        Array(group["data"]).map do |row|
          {
            "platform" => platform,
            "chart" => translate(CHART_KEYS, row["chart"], "charts"),
            "rank" => row["rank"],
            "score" => row["score"],
            "advantage" => row["advantage"],
            "change" => row["change"],
          }
        end
      end

      { "song_id" => @song_id, "rows" => rows }
    end

    private

    def translate(mapping, value, scope)
      text = value.to_s
      key = mapping[text]
      return text if key.nil?

      I18n.t("kpop_charts.ichart_detail.#{scope}.#{key}", default: text)
    end
  end
end
