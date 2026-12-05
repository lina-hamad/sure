# Saves the Zakat section of Sure's own account form. The account itself (name,
# value, notes) is saved by Sure as usual; this keeps only what Zakat adds, on
# the user's classification of that account.
class Zakat::AssetDetails
  FIELDS = %i[asset_type metal_type weight_grams personal_jewelry zakatable_percentage ownership_percentage include_in_zakat already_paid].freeze
  # The facts a property is classified from (see Zakat::PropertyClassifier).
  PROPERTY_FIELDS = %i[
    acquisition_method acquired_on original_purpose purchase_price current_use monthly_rental_income
    annual_expenses mixed_use purpose_changed previous_purpose new_purpose purpose_changed_on
  ].freeze

  attr_reader :user, :account

  def initialize(user:, account:)
    @user = user
    @account = account
  end

  def classification
    @classification ||= Zakat::Classification.find_or_initialize_by(user: user, account: account)
  end

  # Unticking "Track for Zakat" removes the Zakat details.
  def save(params)
    return untrack unless ActiveModel::Type::Boolean.new.cast(params[:track])

    classification.assign_attributes(params.slice(*(FIELDS + PROPERTY_FIELDS)).to_h.transform_values(&:presence))
    classification.asset_type ||= Zakat::AssetType.default_key_for(account)
    type = classification.type
    clear_unused(type)
    classification.category = category_for(type)
    classification.save
  end

  private
    def untrack
      classification.destroy! if classification.persisted?
      true
    end

    def property?
      account.accountable_type == "Property"
    end

    # Weight and karat belong to gold and silver; the share to assets held with
    # others; the facts to property. A property is decided from its facts only,
    # so it keeps no percentage or toggle of its own.
    def clear_unused(type)
      unless type&.metal
        classification.metal_type = nil
        classification.weight_grams = nil
        classification.personal_jewelry = false
      end
      classification.ownership_percentage = nil unless type&.ownership

      if property?
        classification.zakatable_percentage = nil
        classification.include_in_zakat = true
        classification.already_paid = false
        classification.purchase_price = nil unless classification.acquisition_method == "purchased"
        classification.monthly_rental_income = nil unless classification.current_use == "rented_out"
        unless classification.purpose_changed
          classification.previous_purpose = classification.new_purpose = classification.purpose_changed_on = nil
        end
      else
        PROPERTY_FIELDS.each { |field| classification[field] = nil unless field.in?(%i[mixed_use purpose_changed]) }
      end
      classification.mixed_use ||= false
      classification.purpose_changed ||= false
    end

    # Gold or silver worn as jewelry follows the jewelry rule; a property its
    # classification; otherwise the type decides.
    def category_for(type)
      return classification.category.presence || "gold_silver" unless type
      return "jewelry_worn" if type.metal && classification.personal_jewelry?
      return property_category if property?

      type.category
    end

    def property_category
      case classification.property_result&.status
      when :trade_asset then "trade_goods"
      when :non_zakatable_property then classification.original_purpose == "rental" ? "rental" : "personal_use"
      else "personal_use"
      end
    end
end
