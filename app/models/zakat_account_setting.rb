# The zakat answers a user gives about one account: its category when the
# default does not fit, and for long-term shares whether the company pays zakat.
class ZakatAccountSetting < ApplicationRecord
  COMPANY_PAYS = %w[yes no unknown].freeze

  belongs_to :account

  normalizes :category, :company_pays_zakat, with: ->(value) { value.presence }

  validates :category, inclusion: { in: ->(_) { Zakat::Category.keys } }, allow_nil: true
  validates :company_pays_zakat, inclusion: { in: COMPANY_PAYS }, allow_nil: true
  validates :zakatable_percent, numericality: { greater_than_or_equal_to: 0, less_than_or_equal_to: 100 }, allow_nil: true
end
