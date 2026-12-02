# frozen_string_literal: true

# Sapir fork: lets the signing pages be shown in a frame by the sites listed in
# EMBED_FRAME_ANCESTORS (space or comma separated origins, e.g. "https://app.example.com").
# Unset, nothing changes and the pages keep refusing to be framed.
module FrameableForm
  extend ActiveSupport::Concern

  included do
    after_action :allow_listed_frame_ancestors
  end

  private

  def allow_listed_frame_ancestors
    origins = ENV['EMBED_FRAME_ANCESTORS'].to_s.split(/[\s,]+/).compact_blank
    return if origins.empty?

    response.headers.delete('X-Frame-Options')
    request.content_security_policy&.frame_ancestors(:self, *origins)
  end
end
