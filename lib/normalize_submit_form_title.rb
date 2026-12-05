# frozen_string_literal: true

module NormalizeSubmitFormTitle
  HIDE_AFTER = 2.months

  module_function

  def call(submitter, current_user = nil, current_ability = nil, check_two_factor: false, check_archived: false)
    submission = submitter&.submission
    hidden = hide_submission_name?(submitter) || (check_archived && hide_archived_name?(submitter))

    return I18n.t('document') if hidden && !with_title?(submitter, current_user, current_ability, check_two_factor:)
    return submission.name if submission&.name.present?

    template = submission&.template

    return I18n.t('document') if hide_template_name?(template) &&
                                 !with_title?(submitter, current_user, current_ability, check_two_factor:)

    template&.name.presence
  end

  def with_title?(submitter, current_user, current_ability, check_two_factor: false)
    return true if check_two_factor && two_factor_required?(submitter)
    return false if current_user.nil? || current_ability.nil?
    return false if current_user.account_id != submitter.account_id

    current_ability.can?(:read, submitter.submission)
  end

  def two_factor_required?(submitter)
    submission = submitter.submission
    template_preferences = submission.template&.preferences || {}

    return true if submitter.preferences['require_email_2fa'] == true
    return true if submitter.preferences['require_phone_2fa'] == true
    return true if template_preferences['require_email_2fa'] == true
    return true if template_preferences['require_phone_2fa'] == true

    submission.source == 'link' && template_preferences['shared_link_2fa'] == true
  end

  def template_title(template, current_user = nil, current_ability = nil)
    return template.name if !hide_template_name?(template) && !hide_for_archived_account?(template.account)
    return I18n.t('document') if current_user.nil? || current_ability.nil?
    return I18n.t('document') if current_user.account_id != template.account_id

    current_ability.can?(:read, template) ? template.name : I18n.t('document')
  end

  def hide_template_name?(template)
    template&.archived_at.present? && template.archived_at < HIDE_AFTER.ago
  end

  def hide_for_archived_account?(account)
    account&.archived_at.present?
  end

  def hide_archived_name?(submitter)
    return false unless submitter

    hide_template_name?(submitter.submission.template) || hide_for_archived_account?(submitter.account)
  end

  def hide_submission_name?(submitter)
    return false unless submitter

    submission = submitter.submission

    return true if submission.archived_at.present? && submission.archived_at < HIDE_AFTER.ago
    return true if submission.expire_at.present? && submission.expire_at < HIDE_AFTER.ago
    return true if submitter.declined_at.present? && submitter.declined_at < HIDE_AFTER.ago

    completed_at = submission.completed_at || submitter.completed_at

    completed_at.present? && completed_at < HIDE_AFTER.ago
  end

  def hide_completed_page_name?(submission)
    return true if submission.archived_at.present? && submission.archived_at < HIDE_AFTER.ago
    return true if submission.expire_at.present? && submission.expire_at < HIDE_AFTER.ago

    submission.completed_at.present? && submission.completed_at < HIDE_AFTER.ago
  end
end
