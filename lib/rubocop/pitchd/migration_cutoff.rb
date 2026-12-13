# frozen_string_literal: true

module RuboCop
  module Cop
    module Pitchd
      # A migration that has run is history: changing it changes nothing in any
      # database. A cop that checks how a migration is written takes a
      # `CheckedSince` version (the leading timestamp of the file name), so an
      # app can adopt it without rewriting the migrations it has already run.
      # Unset, every migration is checked.
      module MigrationCutoff
        VERSION = /\A(\d{14})_/

        private

        def before_cutoff?
          cutoff = cop_config["CheckedSince"]
          return false if cutoff.nil?

          version = File.basename(processed_source.file_path.to_s)[VERSION, 1]
          !version.nil? && version < cutoff.to_s
        end
      end
    end
  end
end
