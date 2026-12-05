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

  # Gold and silver entered by weight. The purity is the share of pure metal,
  # read from the hallmark stamp (999, 916, 875, 750, 585 for gold; 999, 925 for silver).
  METAL_TYPES = {
    "gold_24" => { metal: "gold", purity: BigDecimal("0.999") },
    "gold_22" => { metal: "gold", purity: BigDecimal("0.916") },
    "gold_21" => { metal: "gold", purity: BigDecimal("0.875") },
    "gold_18" => { metal: "gold", purity: BigDecimal("0.750") },
    "gold_14" => { metal: "gold", purity: BigDecimal("0.585") },
    "silver_999" => { metal: "silver", purity: BigDecimal("0.999") },
    "silver_925" => { metal: "silver", purity: BigDecimal("0.925") }
  }.freeze

  belongs_to :user
  belongs_to :account

  validates :account_id, uniqueness: { scope: :user_id }
  validates :due_amount, numericality: { greater_than_or_equal_to: 0 }, allow_nil: true
  validates :metal_type, inclusion: { in: METAL_TYPES.keys }, allow_nil: true
  validates :weight_grams, numericality: { greater_than: 0 }, allow_nil: true
  validates :weight_grams, presence: true, if: :metal_type?
  validates :zakatable_percentage, numericality: { greater_than_or_equal_to: 0, less_than_or_equal_to: 100 }, allow_nil: true
  validates :ownership_percentage, numericality: { greater_than: 0, less_than_or_equal_to: 100 }, allow_nil: true
  validates :acquisition_method, inclusion: { in: Zakat::PropertyClassifier::ACQUISITION_METHODS }, allow_blank: true
  validates :original_purpose, :previous_purpose, :new_purpose, inclusion: { in: Zakat::PropertyClassifier::PURPOSES }, allow_blank: true
  validates :current_use, inclusion: { in: Zakat::PropertyClassifier::CURRENT_USES }, allow_blank: true
  validates :purchase_price, :monthly_rental_income, :annual_expenses, numericality: { greater_than_or_equal_to: 0 }, allow_nil: true
  validate :dates_not_in_future
  validate :asset_type_fits_account
  validate :category_fits_account
  validate :account_owned_by_user

  def metal
    METAL_TYPES.dig(metal_type, :metal)
  end

  def type
    Zakat::AssetType.find(asset_type)
  end

  # The share of the value that counts: the chosen percentage, or the type's
  # default, times the user's own share of the asset.
  def zakatable_share
    percent = zakatable_percentage || type&.percent || 100
    ownership = ownership_percentage || 100
    (BigDecimal(percent.to_s) / 100) * (BigDecimal(ownership.to_s) / 100)
  end

  # Grams of pure gold or silver: the weight times the purity of its karat.
  def pure_grams
    weight_grams * METAL_TYPES.fetch(metal_type).fetch(:purity) if metal_type && weight_grams
  end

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

  def property_result
    Zakat::PropertyClassifier.new(self).call if account&.accountable_type == "Property" && asset_type.present?
  end

  private
    def dates_not_in_future
      %i[acquired_on purpose_changed_on].each do |attribute|
        errors.add(attribute, :in_future) if self[attribute]&.future?
      end
    end

    def asset_type_fits_account
      return if asset_type.nil?
      return if type && account && type.accountable == account.accountable_type

      errors.add(:asset_type, :inclusion)
    end

    def category_fits_account
      return if account && self.class.allowed_categories_for(account).include?(category)

      errors.add(:category, :inclusion)
    end

    def account_owned_by_user
      errors.add(:account, :invalid) unless account&.owned_by?(user)
    end
end
