# frozen_string_literal: true

class ReindexSearchEntryJob
  include Sidekiq::Job

  def perform(params = {})
    entry = SearchEntry.find_or_initialize_by(params.slice('record_type', 'record_id'))

    if entry.record.nil?
      if defined?(Rollbar)
        Rollbar.warning("ReindexSearchEntryJob skipped: #{params['record_type']} #{params['record_id']} not found")
      end

      return
    end

    SearchEntries.reindex_record(entry.record)
  end
end
