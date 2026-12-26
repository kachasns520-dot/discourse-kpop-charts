# frozen_string_literal: true

if defined?(DiscourseWorkflows)
  module DiscourseKpopCharts
    module Workflows
      module ResolveMatches
        class V1 < DiscourseWorkflows::NodeType
          OUTPUT_SCHEMA =
            DiscourseWorkflows::Schema.document(
              "resolved" => {
                "type" => "integer",
              },
              "review" => {
                "type" => "integer",
              },
              "skipped" => {
                "type" => "integer",
              },
              "errors" => {
                "type" => "array",
              },
            )

          description(
            name: "action:kpop_resolve_matches",
            version: "1.0",
            defaults: {
              icon: "wand-magic-sparkles",
              color: "violet",
            },
            group: "discourse_actions",
            available: -> do
              SiteSetting.kpop_charts_enabled && defined?(DecisionModel).present? &&
                DecisionModel.respond_to?(:exists?) && DecisionModel.exists?
            end,
            unavailable_reason_key: "discourse_workflows.node_unavailable.requires_decision_model",
            capabilities: {
              run_scope: "all_items",
            },
            output_contracts: [{ schema: OUTPUT_SCHEMA }],
            properties: {},
          )

          def execute(_exec_ctx)
            if !defined?(DecisionModel) || !DecisionModel.respond_to?(:order)
              raise_node_error!("Decision model is not available")
            end

            model = DecisionModel.order(:id).first
            raise_node_error!("No DecisionModel configured") if model.nil?

            summary = { resolved: 0, review: 0, skipped: 0, errors: [] }
            pending_snapshots.each do |snapshot|
              result = resolve_snapshot(snapshot, model)
              case result[:status]
              when "accepted"
                summary[:resolved] += 1
              when "review"
                summary[:review] += 1
              else
                summary[:skipped] += 1
              end
            rescue => e
              summary[:errors] << { snapshot_id: snapshot.id, error: e.message }
            end

            [[wrap(summary)]]
          end

          private

          def pending_snapshots
            limit = SiteSetting.kpop_charts_match_batch_size.to_i.clamp(1, 50)
            KpopChartSnapshot
              .latest
              .where(album_key: nil)
              .where.not(artist_key: nil)
              .order(:id)
              .limit(limit * 3)
              .select do |snapshot|
                candidates = MatchCandidateBuilder.new(snapshot, category_id: SiteSetting.kpop_charts_match_category_id).candidates
                decision = KpopMatchDecision.find_by(
                  source_key: snapshot.source&.key,
                  identity_key: MatchCandidateBuilder.identity_key(snapshot),
                )
                candidates.any? && !decision&.status.in?(%w[rejected review])
              end
              .first(limit)
          end

          def resolve_snapshot(snapshot, model)
            candidates = MatchCandidateBuilder.new(snapshot, category_id: SiteSetting.kpop_charts_match_category_id).candidates
            choices = (1..candidates.length).map(&:to_s) + ["no_match"]
            prompt = build_prompt(snapshot, candidates)
            result = model.decide(
              prompt,
              questions: [
                {
                  name: "match",
                  type: "choice",
                  choices: choices,
                  instructions:
                    "Choose the single best album candidate, or no_match when none fits. Never invent an album key.",
                },
              ],
              feature_name: "kpop_chart_match",
            )
            answer = result.answers["match"]
            if answer.nil? || answer.refusal?
              refusal_reason = "AI returned no answer"
              if answer && answer.respond_to?(:reason) && answer.reason.presence
                refusal_reason = answer.reason
              end
              return apply(
                snapshot,
                status: "review",
                confidence: 0,
                reason: refusal_reason,
                model: model.display_name,
              )
            end

            choice = answer.respond_to?(:choice) ? answer.choice.to_s : ""
            confidence = answer.respond_to?(:confidence) ? answer.confidence.to_f : 0.0
            reason = answer.respond_to?(:reason) ? answer.reason.presence : nil
            reason ||= "AI matching"
            if choice.blank?
              return apply(
                snapshot,
                status: "review",
                confidence: confidence,
                reason: reason,
                model: model.display_name,
              )
            end

            if choice == "no_match"
              return apply(snapshot, status: "rejected", confidence: confidence, reason: reason, model: model.display_name)
            end

            index = choice.to_i - 1
            album = candidates[index]
            if album.nil?
              return apply(snapshot, status: "review", confidence: confidence, reason: reason, model: model.display_name)
            end

            status = confidence >= SiteSetting.kpop_charts_match_confidence.to_f ? "accepted" : "review"
            apply(
              snapshot,
              status: status,
              album_key: album[:key],
              confidence: confidence,
              reason: reason,
              model: model.display_name,
            )
          end

          def apply(snapshot, **attrs)
            MatchDecisionApplier.new.apply(snapshot, **attrs)
          end

          def build_prompt(snapshot, candidates)
            lines = [
              "Match this K-pop chart row to one album.",
              "Artist: #{snapshot.artist_raw}",
              "Chart title: #{snapshot.title}",
              "Chart album: #{snapshot.album_raw.presence || "(not provided)"}",
              "Candidates:",
            ]
            candidates.each_with_index do |candidate, index|
              lines << "#{index + 1}. #{candidate[:title]} (#{candidate[:key]}, #{candidate[:release_date] || "date unknown"})"
            end
            lines << "Choose one candidate number or no_match."
            lines.join("\n")
          end
        end
      end
    end
  end
end
