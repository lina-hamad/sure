# How one account counts toward its owner's Zakat. Without a saved row the
# account takes default_category_for, which is nil whenever the records alone
# cannot settle the question.
class Zakat::Classification < ApplicationRecord
  ZAKATABLE = %w[cash crypto gold_silver trading trade_goods receivable long_term].freeze
  EXEMPT = %w[personal_use rental doubtful_receivable].freeze
  DEBTS = %w[debt_due debt_deferred].freeze

  PROPERTY_CATEGORIES = %w[personal_use rental trade_goods].freeze
  ALLOWED = {
    "Depository" => %w[cash not_supported],
    "Crypto" => %w[crypto not_supported],
    "Investment" => %w[trading long_term gold_silver not_supported],
    "Property" => PROPERTY_CATEGORIES,
    "Vehicle" => PROPERTY_CATEGORIES,
    "OtherAsset" => %w[gold_silver trade_goods receivable doubtful_receivable personal_use not_supported],
    "CreditCard" => DEBTS,
    "Loan" => DEBTS,
    "OtherLiability" => DEBTS
  }.freeze

  GOLD_SUBTYPES = %w[gold gold_etf gold_mf].freeze
  # Retirement, insurance and interest-bearing products have rulings that
  # depend on facts the app does not record.
  UNSUPPORTED_SUBTYPES = %w[
    401k roth_401k 403b 457b tsp ira roth_ira sep_ira simple_ira sipp workplace_pension_uk
    rrsp dpsp prpp lira rrif lif lrif prif rlif super smsf pillar_3a riester nps apy epf ppf
    pension retirement
    assurance_vie life_insurance
    fd rd nsc scss pomis kvp g_sec sdl corporate_bond infrastructure_bond tax_free_bond sgb
  ].freeze

  belongs_to :user
  belongs_to :account

  validates :account_id, uniqueness: { scope: :user_id }
  validates :zakatable_percentage, numericality: { in: 0..100 }, allow_nil: true
  validates :zakatable_percentage, presence: true, if: -> { category == "long_term" }
  validates :due_amount, numericality: { greater_than_or_equal_to: 0 }, allow_nil: true
  validate :category_fits_account
  validate :account_owned_by_user

  def self.allowed_categories_for(account)
    ALLOWED.fetch(account.accountable_type)
  end

  def self.default_category_for(account)
    case account.accountable_type
    when "Depository" then account.subtype == "hsa" ? nil : "cash"
    when "Crypto" then "crypto"
    when "CreditCard" then "debt_due"
    when "Investment"
      if GOLD_SUBTYPES.include?(account.subtype)
        "gold_silver"
      elsif UNSUPPORTED_SUBTYPES.include?(account.subtype)
        "not_supported"
      end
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
