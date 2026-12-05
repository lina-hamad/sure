class CryptosController < ApplicationController
  include AccountableResource
  include ZakatAccountFields

  permitted_accountable_attributes :id, :subtype, :tax_treatment
end
