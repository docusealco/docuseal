# frozen_string_literal: true

class SubmissionDocumentsMetadataController < ApplicationController
  load_and_authorize_resource :submission

  def index
    text_runs = @submission.schema_documents.preload(:blob).to_h do |document|
      [
        document.uuid,
        DocumentMetadatas.find_or_create_for_document(document, account_id: @submission.account_id).text_runs
      ]
    end

    render json: { text_runs: }
  end
end
