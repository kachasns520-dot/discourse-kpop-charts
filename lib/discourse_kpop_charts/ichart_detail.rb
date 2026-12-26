# frozen_string_literal: true

module DiscourseKpopCharts
  class IchartDetail
    ENDPOINT = "https://api.instiz.net/v2/ichart/score/detail/%s"
    REFERER = "https://ichart.kr/"

    PLATFORM_LABELS = {
      "멜론" => "Melon",
      "지니" => "Genie",
      "유튜브 뮤직" => "YouTube Music",
      "스포티파이" => "Spotify",
      "플로" => "FLO",
      "벅스" => "Bugs",
      "바이브" => "VIBE",
      "iChart" => "iChart",
    }.freeze

    CHART_LABELS = {
      "일간 차트" => "日榜",
      "주간 차트" => "周榜",
      "실시간 차트" => "实时榜",
      "인기곡" => "热门歌曲",
      "대한민국 TOP 50" => "韩国 TOP 50",
      "24시간 인기곡" => "24 小时热门",
      "오늘 TOP 100" => "今日 TOP 100",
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
      http = FinalDestination::HTTP.new(uri.host, uri.port)
      http.use_ssl = uri.scheme == "https"
      http.open_timeout = 10
      http.read_timeout = 15

      request = Net::HTTP::Get.new(uri)
      request["Accept"] = "application/json"
      request["Referer"] = REFERER
      request["User-Agent"] = "DiscourseKpopCharts/0.2"

      response = http.request(request)
      raise "iChart detail HTTP #{response.code}" unless response.is_a?(Net::HTTPSuccess)

      data = JSON.parse(response.body.to_s.force_encoding(Encoding::UTF_8))
      rows = Array(data["rows"]).flat_map do |group|
        platform = translate(PLATFORM_LABELS, group["label"])
        Array(group["data"]).map do |row|
          {
            "platform" => platform,
            "chart" => translate(CHART_LABELS, row["chart"]),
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

    def translate(mapping, value)
      text = value.to_s
      mapping[text] || text
    end
  end
end
