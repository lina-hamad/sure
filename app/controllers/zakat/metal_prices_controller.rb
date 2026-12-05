# Today's price of a gram of pure gold and silver in the family currency, as
# JSON. The asset form asks for it only when "Track for Zakat" is ticked, so
# opening Sure's form never waits on a price provider.
class Zakat::MetalPricesController < ApplicationController
  include ZakatHelper

  def show
    render json: zakat_gram_prices(Current.family.currency)
  end
end
