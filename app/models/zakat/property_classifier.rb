# Decides a property's Zakat treatment from the facts the user gave, under the
# Shafi'i school (spec: docs/zakat-property.md). The user states facts; this
# decides. It never invents a ruling: incomplete facts give REQUIRES_INFORMATION,
# and cases without a scholar-approved rule give REQUIRES_FIQH_REVIEW, so no
# final Zakat figure is shown for them.
#
# The property value and the rent are separate: rent received is cash, already
# counted in the account it is paid into, so it is never added here (no double count).
class Zakat::PropertyClassifier
  ACQUISITION_METHODS = %w[purchased inherited gifted other].freeze
  PURPOSES = %w[personal_use rental trade_resale business_use not_sure].freeze
  CURRENT_USES = %w[personal_use rented_out business_use held_for_sale vacant under_development mixed_use other].freeze

  STATUSES = %i[non_zakatable non_zakatable_property trade_asset non_trade_property requires_information requires_fiqh_review].freeze
  # Statuses that hold back a final Zakat figure until resolved.
  UNRESOLVED = %i[requires_information requires_fiqh_review].freeze

  # case_key names the reason shown to the user (zakat_property.reasons.<case_key>).
  Result = Data.define(:status, :case_key, :missing) do
    def value_included? = status == :trade_asset
    def rent_as_cash? = case_key.in?(%i[rental rental_vacant rental_land])
    def unresolved? = status.in?(UNRESOLVED)
  end

  attr_reader :facts

  # facts: a Zakat::Classification of a Property account (or anything that
  # answers the same fields).
  def initialize(facts)
    @facts = facts
  end

  def call
    return result(:requires_information, :missing, missing: missing_fields) if missing_fields.any?
    return result(:requires_fiqh_review, :intention_changed) if facts.purpose_changed
    return result(:requires_fiqh_review, :mixed_use) if facts.mixed_use || current == "mixed_use"
    return trade_purpose if original == "trade_resale"
    return offered_for_sale if current == "held_for_sale"

    clear_case || result(:requires_fiqh_review, :conflict)
  end

  # The fields a decision cannot be made without.
  def missing_fields
    @missing_fields ||= begin
      missing = []
      missing << :acquisition_method unless facts.acquisition_method.in?(ACQUISITION_METHODS)
      missing << :original_purpose unless facts.original_purpose.in?(PURPOSES - %w[not_sure])
      missing << :current_use unless facts.current_use.in?(CURRENT_USES)
      missing << :acquired_on if acquisition == "purchased" && facts.acquired_on.blank?
      if facts.purpose_changed
        missing << :previous_purpose if facts.previous_purpose.blank?
        missing << :new_purpose if facts.new_purpose.blank?
        missing << :purpose_changed_on if facts.purpose_changed_on.blank?
      end
      missing
    end
  end

  private
    def acquisition = facts.acquisition_method
    def original = facts.original_purpose
    def current = facts.current_use
    def type = facts.asset_type

    # Cases 7 and 8. In the Shafi'i school, trade goods are what was acquired by
    # an exchange (a purchase) with the intention of trade; inherited or gifted
    # property is not trade goods even if the heir means to sell it.
    def trade_purpose
      return result(:non_trade_property, :not_acquired_by_purchase) unless acquisition == "purchased"
      return result(:trade_asset, :development) if current == "under_development"
      return result(:trade_asset, :trade) if current.in?(%w[held_for_sale vacant])

      # Bought to sell, now lived in or rented, with no change of purpose reported.
      result(:requires_fiqh_review, :conflict)
    end

    # Cases 9, 10 and 11: offered for sale, but not bought for trade.
    def offered_for_sale
      return result(:non_trade_property, :inherited_or_gifted_for_sale) if acquisition.in?(%w[inherited gifted])

      result(:requires_fiqh_review, :later_offered_for_sale)
    end

    # Cases 1 to 6: purpose and use agree, and neither is trade.
    def clear_case
      if type.in?(%w[primary_residence second_home]) && current == "personal_use"
        result(:non_zakatable, :residence)
      elsif type == "vacant_land" && original == "rental" && current == "rented_out"
        result(:non_zakatable_property, :rental_land)
      elsif type == "vacant_land" && original == "personal_use" && current.in?(%w[vacant personal_use under_development])
        result(:non_zakatable, :land_for_personal_use)
      elsif original == "rental" && current == "rented_out"
        result(:non_zakatable_property, :rental)
      elsif original == "rental" && current == "vacant"
        result(:non_zakatable_property, :rental_vacant)
      elsif original == "business_use" && current == "business_use"
        result(:non_zakatable_property, :business_premises)
      elsif original == "personal_use" && current.in?(%w[personal_use vacant under_development])
        result(:non_zakatable, :personal_use)
      end
    end

    def result(status, case_key, missing: [])
      Result.new(status: status, case_key: case_key, missing: missing)
    end
end
