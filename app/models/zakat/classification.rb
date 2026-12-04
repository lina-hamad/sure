# How one account counts toward its owner's Zakat. Without a saved row the
# account takes default_category_for, which is nil whenever the records alone
# cannot settle the question.
class Zakat::Classification < ApplicationRecord
  ZAKATABLE = %w[cash crypto gold_silver trading trade_goods].freeze
  EXEMPT = %w[
    personal_use rental receivable time_deposit guarantee_deposit inheritance_undivided
    long_term retirement life_insurance bond
  ].freeze
  DEBTS = %w[debt_due debt_deferred].freeze

  PROPERTY_CATEGORIES = %w[personal_use rental trade_goods inheritance_undivided].freeze
  ALLOWED = {
    "Depository" => %w[cash time_deposit guarantee_deposit inheritance_undivided not_supported],
    "Crypto" => %w[crypto not_supported],
    "Investment" => %w[trading long_term gold_silver time_deposit bond retirement life_insurance not_supported],
    "Property" => PROPERTY_CATEGORIES,
    "Vehicle" => PROPERTY_CATEGORIES,
    "OtherAsset" => %w[
      gold_silver jewelry_worn trade_goods receivable guarantee_deposit inheritance_undivided
      personal_use not_supported
    ],
    "CreditCard" => DEBTS,
    "Loan" => DEBTS,
    "OtherLiability" => DEBTS
  }.freeze

  # Defaults for investment subtypes whose name alone settles the category.
  # Anything not listed needs the user's answer.
  INVESTMENT_DEFAULTS = {
    "gold_silver" => %w[gold gold_etf gold_mf],
    "retirement" => %w[
      401k roth_401k 403b 457b tsp ira roth_ira sep_ira simple_ira sipp workplace_pension_uk
      rrsp dpsp prpp lira rrif lif lrif prif rlif super smsf pillar_3a riester nps apy epf ppf
      pension retirement
    ],
    "life_insurance" => %w[assurance_vie life_insurance],
    "time_deposit" => %w[fd rd scss pomis ssy],
    "bond" => %w[nsc kvp g_sec sdl corporate_bond infrastructure_bond tax_free_bond],
    # Sovereign gold bonds are both gold-linked and interest-bearing.
    "not_supported" => %w[sgb]
  }.freeze

  belongs_to :user
  belongs_to :account

  validates :account_id, uniqueness: { scope: :user_id }
  validates :due_amount, numericality: { greater_than_or_equal_to: 0 }, allow_nil: true
  validate :category_fits_account
  validate :account_owned_by_user

  def self.allowed_categories_for(account)
    ALLOWED.fetch(account.accountable_type)
  end

  def self.default_category_for(account)
    case account.accountable_type
    when "Depository"
      case account.subtype
      when "hsa" then nil
      when "cd" then "time_deposit"
      else "cash"
      end
    when "Crypto" then "crypto"
    when "CreditCard" then "debt_due"
    when "Investment"
      INVESTMENT_DEFAULTS.find { |_, subtypes| subtypes.include?(account.subtype) }&.first
    end
  end

  private
    def category_fits_account
      return if account && self.class.allowed_categories_for(account).include?(category)

      errors.add(:category, :inclusion)
    end

    def account_owned_by_user
      errors.add(:account, :invalid) unless account&.owned_by?(user)
    end
end
