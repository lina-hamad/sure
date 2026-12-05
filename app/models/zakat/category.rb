# The zakat categories an account can fall into, with how each one counts and
# the rulings behind it. Names, rulings and sources are translated under
# zakat.categories.<key>; docs/zakat/rules.md lists them with their sources.
class Zakat::Category
  # counts:
  #   :full    - the whole balance counts (market value on the zakat date)
  #   :jewelry - counts only if the user's setting makes worn jewelry zakatable
  #   :shares  - cash part counts; holdings count unless the company pays zakat
  #   :none    - nothing counts
  #   :debt    - a debt the user owes, deducted only if the user chose so
  Definition = Data.define(:key, :counts, :rules, :notice) do
    def zakatable? = counts != :none && counts != :debt
    def needs_answer? = key == "unclassified"
  end

  ALL = [
    Definition.new("cash", :full, %w[R19 R20 Q11], nil),
    Definition.new("trade", :full, %w[R23 R34 R38 R39], nil),
    Definition.new("gold_silver", :full, %w[R28 Q12], nil),
    Definition.new("crypto", :full, %w[Q9], nil),
    Definition.new("jewelry", :jewelry, %w[Q10 R30], nil),
    Definition.new("shares", :shares, %w[Q5 Q6 F1 R24], nil),
    Definition.new("retirement", :none, %w[Q8], "retirement"),
    Definition.new("term_deposit", :none, %w[Q4], nil),
    Definition.new("life_insurance", :none, %w[Q13], "life_insurance"),
    Definition.new("bonds", :none, %w[Q7 R22], "dispose_interest"),
    Definition.new("receivable", :none, %w[Q3], nil),
    Definition.new("restricted", :none, %w[Q14 F4], "restricted_refund"),
    Definition.new("inheritance", :none, %w[Q15 F2], "inheritance"),
    Definition.new("personal_use", :none, %w[R32 R35 R36 R37], nil),
    Definition.new("rental", :none, %w[R33], nil),
    Definition.new("unclassified", :none, [], "unclassified"),
    Definition.new("debt", :debt, %w[Q2], nil)
  ].index_by(&:key).freeze

  ASSET_KEYS = (ALL.keys - %w[debt]).freeze

  INVESTMENT_GOLD = %w[gold gold_etf gold_mf sgb].freeze
  INVESTMENT_TERM_DEPOSITS = %w[fd rd].freeze
  INVESTMENT_BONDS = %w[g_sec sdl corporate_bond infrastructure_bond tax_free_bond].freeze
  INVESTMENT_LIFE_INSURANCE = %w[life_insurance assurance_vie].freeze
  INVESTMENT_CASH = %w[cash_management].freeze

  class << self
    def keys = ALL.keys

    def find(key) = ALL.fetch(key.to_s)

    # The category Sure picks from the account type when the user has not chosen one.
    def default_key_for(account)
      return "debt" if account.classification == "liability"

      subtype = account.subtype.to_s

      case account.accountable_type
      when "Depository"
        case subtype
        when "cd", "money_market" then "term_deposit"
        when "hsa" then "retirement"
        else "cash"
        end
      when "Investment" then investment_key(subtype, account.accountable)
      when "Crypto" then "crypto"
      when "Property" then %w[investment_property commercial].include?(subtype) ? "rental" : "personal_use"
      when "Vehicle" then "personal_use"
      else "unclassified"
      end
    end

    def for(account)
      find(account.zakat_account_setting&.category || default_key_for(account))
    end

    private
      def investment_key(subtype, investment)
        return "gold_silver" if INVESTMENT_GOLD.include?(subtype)
        return "term_deposit" if INVESTMENT_TERM_DEPOSITS.include?(subtype)
        return "bonds" if INVESTMENT_BONDS.include?(subtype)
        return "life_insurance" if INVESTMENT_LIFE_INSURANCE.include?(subtype)
        return "cash" if INVESTMENT_CASH.include?(subtype)
        return "retirement" if investment && investment.tax_treatment != :taxable

        "shares"
      end
  end
end
