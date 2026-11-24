# frozen_string_literal: true

class TemplateDocumentsMetadataController < ApplicationController
  load_and_authorize_resource :template

  def index
    documents = @template.documents_attachments.where(uuid: params[:attachment_uuids]).preload(:blob)

    text_runs = documents.to_h do |document|
      [
        document.uuid,
        DocumentMetadatas.find_or_create_for_document(document, account_id: @template.account_id).text_runs
      ]
    end

    render json: { text_runs: }
  end
end
