import { Controller } from "@hotwired/stimulus";

// The Zakat section of Sure's account form. Ticking "Track for Zakat" shows it.
// The Zakat type sets the default zakatable percentage and which extra fields
// apply (weight and karat for gold and silver, the user's share for property and
// businesses). For gold and silver it works out the value (weight × purity ×
// today's gram price) and writes it into Sure's own Value field. Prices are
// fetched once, when needed, so the form itself opens at once.
export default class extends Controller {
  static targets = [
    "track",
    "fields",
    "type",
    "metal",
    "metalType",
    "weight",
    "estimate",
    "ownership",
    "summary",
    "ruling",
    "percent",
    "percentField",
    "jewelry",
  ];
  static values = {
    pricesUrl: String,
    purities: Object,
    types: Object,
    currency: String,
    summary: String,
    rule: String,
  };

  connect() {
    this.isCustomized = this.percentTarget.value !== "";
    this.toggle();
    this.render();
  }

  toggle() {
    this.fieldsTarget.hidden = !this.trackTarget.checked;
    if (this.trackTarget.checked && this.currentType()?.metal)
      this.loadPrices();
  }

  changeType() {
    const type = this.currentType();
    // A new type brings its own default, unless the user set their own.
    if (!this.isCustomized || type?.percent === null) {
      this.percentTarget.value = type?.percent ?? "";
      this.isCustomized = false;
    }
    this.render();
    if (type?.metal) this.loadPrices();
  }

  customized() {
    this.isCustomized = true;
    this.render();
  }

  render() {
    const type = this.currentType();
    if (!type) return;

    this.metalTarget.hidden = !type.metal;
    this.jewelryTarget.hidden = !type.metal;
    this.ownershipTarget.hidden = !type.ownership;
    this.percentFieldTarget.hidden = type.percent === null;
    this.rulingTarget.textContent = type.ruling;

    const percent =
      type.percent === null
        ? this.ruleValue
        : `${this.percentTarget.value || type.percent}%`;
    this.summaryTarget.textContent = this.summaryValue
      .replace("__TYPE__", type.name)
      .replace("__PERCENT__", percent);
  }

  currentType() {
    return this.typesValue[this.typeTarget.value];
  }

  loadPrices() {
    this.prices ||= fetch(this.pricesUrlValue, {
      headers: { Accept: "application/json" },
    })
      .then((response) => (response.ok ? response.json() : {}))
      .catch(() => ({}));
    return this.prices;
  }

  async compute() {
    const metal = this.puritiesValue[this.metalTypeTarget.value];
    const weight = Number.parseFloat(this.weightTarget.value);
    if (!metal || !(weight > 0)) return;

    const prices = await this.loadPrices();
    const price = prices[metal.metal];
    if (!(price > 0)) {
      this.estimateTarget.textContent = this.estimateTarget.dataset.noPrice;
      return;
    }

    const value = Math.round(weight * metal.purity * price * 100) / 100;
    const balance = this.element
      .closest("form")
      ?.querySelector("input[name='account[balance]']");
    if (balance) {
      balance.value = value.toFixed(2);
      balance.dispatchEvent(new Event("input", { bubbles: true }));
    }

    const formatted = new Intl.NumberFormat(undefined, {
      style: "currency",
      currency: this.currencyValue,
    }).format(value);
    this.estimateTarget.textContent = `${(weight * metal.purity).toFixed(2)} g pure × ${price.toFixed(2)} = ${formatted}`;
  }
}
