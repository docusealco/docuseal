# frozen_string_literal: true

class SubmitFormDownloadController < ApplicationController
  skip_before_action :authenticate_user!
  skip_authorization_check

  FILES_TTL = 5.minutes

  def index
    @submitter = Submitter.find_by!(slug: params[:submit_form_slug])

    return redirect_to submit_form_documents_path(@submitter.slug) if @submitter.completed_at?

    return head :unprocessable_content if @submitter.declined_at? ||
                                          @submitter.submission.archived_at? ||
                                          @submitter.submission.expired? ||
                                          @submitter.submission.completed_at? ||
                                          @submitter.submission.template&.archived_at? ||
                                          AccountConfig.exists?(account_id: @submitter.account_id,
                                                                key: AccountConfig::ALLOW_TO_PARTIAL_DOWNLOAD_KEY,
                                                                value: false) ||
                                          !Submitters::AuthorizedForForm.call(@submitter, current_user, request,
                                                                              with_order: true)

    last_completed_submitter = @submitter.submission.submitters
                                         .where.not(id: @submitter.id)
                                         .where.not(completed_at: nil)
                                         .max_by(&:completed_at)

    attachments =
      if last_completed_submitter
        Submitters.select_attachments_for_download(last_completed_submitter)
      else
        schema = Submissions.filtered_conditions_schema(@submitter.submission, include_submitter_uuid: @submitter.uuid)
        documents_index = @submitter.submission.schema_documents.preload(:blob).index_by(&:uuid)

        schema.filter_map { |item| documents_index[item['attachment_uuid']] }
      end

    urls = attachments.map do |attachment|
      ActiveStorage::Blob.proxy_path(attachment.blob, expires_at: FILES_TTL.from_now.to_i)
    end

    render json: urls
  end
end
