import { Controller } from "@hotwired/stimulus";

// Shows only the property fields that apply: purchase price for a purchase,
// rental income for a rented property, and the change details when the
// purpose has changed. The classification itself is decided on the server.
export default class extends Controller {
  static targets = [
    "track",
    "fields",
    "acquisition",
    "purchasePrice",
    "currentUse",
    "rent",
    "changed",
    "change",
  ];

  connect() {
    this.update();
  }

  update() {
    this.fieldsTarget.hidden = !this.trackTarget.checked;
    this.purchasePriceTarget.hidden =
      this.acquisitionTarget.value !== "purchased";
    this.rentTarget.hidden = this.currentUseTarget.value !== "rented_out";
    const changed = this.changedTargets.find((radio) => radio.checked);
    this.changeTarget.hidden = changed?.value !== "1";
  }
}
