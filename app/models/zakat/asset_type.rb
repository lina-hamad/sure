# What an asset is for Zakat, chosen in the Zakat section of Sure's account
# form. Each type sets the Zakat category and the default zakatable percentage,
# following the rulings our scholar approved (see docs/zakat.md); the user can
# change the percentage under "Customize".
#
# percent:   default zakatable share of the value; nil when a rule decides it
#            instead (long-term shares: only uninvested cash counts)
# metal:     entered by weight and karat
# ownership: held with others, so the user's share is asked
class Zakat::AssetType
  Definition = Data.define(:key, :accountable, :category, :percent, :rule, :metal, :ownership)

  def self.define(key, accountable, category, percent, rule, metal: false, ownership: false)
    Definition.new(key: key, accountable: accountable, category: category, percent: percent, rule: rule, metal: metal, ownership: ownership)
  end

  ALL = [
    define("gold_silver", "OtherAsset", "gold_silver", 100, "R28", metal: true),
    define("business_inventory", "OtherAsset", "trade_goods", 100, "R39", ownership: true),
    define("business_cash", "OtherAsset", "trade_goods", 100, "R19", ownership: true),
    define("business_equipment", "OtherAsset", "personal_use", 0, "R41", ownership: true),
    define("money_owed", "OtherAsset", "receivable", 0, "Q3"),
    define("other_personal", "OtherAsset", "personal_use", 0, "R31"),
    # Anything else held as wealth: counted in full unless the user sets a share.
    define("other", "OtherAsset", "trade_goods", 100, "default"),
    define("crypto_held", "Crypto", "crypto", 100, "Q9"),
    define("crypto_traded", "Crypto", "crypto", 100, "Q9"),
    define("retirement_pretax", "Investment", "retirement", 0, "Q8"),
    define("retirement_after_tax", "Investment", "retirement", 0, "Q8"),
    define("trading_shares", "Investment", "trading", 100, "R23"),
    define("long_term_shares", "Investment", "long_term", nil, "Q5"),
    define("gold_fund", "Investment", "gold_silver", 100, "Q12"),
    # Property is decided by Zakat::PropertyClassifier from the facts the user
    # gives (purpose, use, acquisition), never by a percentage.
    define("primary_residence", "Property", "personal_use", nil, "R32", ownership: true),
    define("rental_property", "Property", "rental", nil, "R33", ownership: true),
    define("second_home", "Property", "personal_use", nil, "R32", ownership: true),
    define("commercial_property", "Property", "personal_use", nil, "R32", ownership: true),
    define("vacant_land", "Property", "personal_use", nil, "R35", ownership: true),
    define("development_flip", "Property", "trade_goods", nil, "R34", ownership: true),
    define("other_property", "Property", "personal_use", nil, "R32", ownership: true)
  ].index_by(&:key).freeze

  RETIREMENT_AFTER_TAX = %w[roth_401k roth_ira isa lisa tfsa].freeze

  class << self
    def find(key)
      ALL[key.to_s]
    end

    def for(account)
      ALL.values.select { |type| type.accountable == account.accountable_type }
    end

    def supports?(account)
      self.for(account).any?
    end

    # The type to preselect for an account, from what Sure already knows about it.
    def default_key_for(account)
      case account.accountable_type
      when "OtherAsset" then "gold_silver"
      when "Crypto" then "crypto_held"
      when "Property"
        case account.subtype
        when "investment_property" then "rental_property"
        when "second_home" then "second_home"
        when "commercial" then "commercial_property"
        when "plot", "agri_land" then "vacant_land"
        else "primary_residence"
        end
      when "Investment"
        case Zakat::Classification.default_category_for(account)
        when "retirement" then RETIREMENT_AFTER_TAX.include?(account.subtype) ? "retirement_after_tax" : "retirement_pretax"
        when "gold_silver" then "gold_fund"
        else "long_term_shares"
        end
      end
    end
  end
end
