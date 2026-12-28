# frozen_string_literal: true

describe Submissions::SerializeForApi do
  let(:account) { create(:account) }
  let(:author) { create(:user, account:) }

  describe '.build_status' do
    it 'returns completed for a single signer when submitters are done but completed_at is unset' do
      template = create(:template, submitter_count: 1, account:, author:)
      submission = create(:submission, :with_submitters, template:, created_by_user: author)
      submission.submitters.sole.update!(completed_at: 1.hour.ago)
      submission.update!(completed_at: nil)

      status = described_class.build_status(submission, submission.submitters)

      expect(status).to eq('completed')
    end

    it 'returns completed when all required signers are done but completed_at is unset' do
      template = create(:template, submitter_count: 3, account:, author:)
      submission = create(:submission, :with_submitters, template:, created_by_user: author)
      submission.submitters.each { |s| s.update!(completed_at: 1.hour.ago) }
      submission.update!(completed_at: nil)

      status = described_class.build_status(submission, submission.submitters)

      expect(status).to eq('completed')
    end

    it 'returns pending when at least one required signer has not completed' do
      template = create(:template, submitter_count: 2, account:, author:)
      submission = create(:submission, :with_submitters, template:, created_by_user: author)
      submitters = submission.submitters.order(:id).to_a
      submitters.first.update!(completed_at: 1.hour.ago)
      submitters.second.update!(completed_at: nil, opened_at: 30.minutes.ago)
      submission.update!(completed_at: nil)

      status = described_class.build_status(submission, submission.submitters)

      expect(status).to eq('pending')
    end

    it 'returns completed when only viewers remain incomplete' do
      template = create(:template, submitter_count: 1, account:, author:)
      submission = create(:submission, :with_submitters, template:, created_by_user: author)
      signer = submission.submitters.sole
      signer.update!(completed_at: 1.hour.ago)

      viewer_uuid = SecureRandom.uuid
      submission.template_submitters << { 'name' => 'CC', 'uuid' => viewer_uuid, 'is_viewer' => true }
      submission.save!
      create(:submitter, submission:, account_id: submission.account_id, uuid: viewer_uuid, completed_at: nil)
      submission.update!(completed_at: nil)

      status = described_class.build_status(submission, submission.reload.submitters)

      expect(status).to eq('completed')
    end

    it 'returns completed for optional invite roles that were never added as submitters' do
      template = create(:template, submitter_count: 1, account:, author:)
      first_role = template.submitters.first
      optional_uuid = SecureRandom.uuid
      template.submitters << {
        'name' => 'Optional Party',
        'uuid' => optional_uuid,
        'optional_invite_by_uuid' => first_role['uuid']
      }
      template.save!

      submission = create(:submission, template:, created_by_user: author)
      submitter = create(:submitter, submission:, account_id: submission.account_id,
                                     uuid: first_role['uuid'], completed_at: 1.hour.ago)
      submission.update!(completed_at: nil)

      status = described_class.build_status(submission, [submitter])

      expect(status).to eq('completed')
    end
  end
end
