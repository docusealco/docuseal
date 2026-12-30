# frozen_string_literal: true

describe 'Submit Form' do
  let(:account) { create(:account) }
  let(:author) { create(:user, account:) }
  let(:template) { create(:template, account:, author:, submitter_count: 2, only_field_types: %w[text]) }
  let(:viewer_uuid) { template.submitters.second['uuid'] }
  let(:submission) do
    create(:submission, :with_submitters, template:).tap do |s|
      s.update!(template_submitters: s.template_submitters.map do |ts|
        ts['uuid'] == viewer_uuid ? ts.merge('is_viewer' => true) : ts
      end)
    end
  end
  let(:viewer) { submission.submitters.find { |e| e.uuid == viewer_uuid } }

  describe 'PUT /s/:slug' do
    it 'blocks form submission for a view-only party' do
      put submit_form_path(slug: viewer.slug), params: { completed: 'true' }

      expect(response).to have_http_status(:unprocessable_content)
      expect(response.parsed_body['error']).to eq(I18n.t('form_is_view_only'))
    end
  end

  describe 'GET /s/:slug' do
    let(:template) { create(:template, account:, author:, only_field_types: %w[stamp]) }
    let(:submitter) { create(:submission, :with_submitters, template:).submitters.first }

    it 'displays a placeholder for the stamp field assigned to the recipient' do
      get submit_form_path(slug: submitter.slug)

      expect(response).to have_http_status(:ok)
      expect(response.body).to include('data-stamp-placeholder')
    end
  end
end
