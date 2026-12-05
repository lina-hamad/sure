import { Controller } from "@hotwired/stimulus";

// Turns the pages of the Zakat booklet, showing one at a time.
export default class extends Controller {
  static targets = ["page", "previous", "next", "position"];
  static values = { index: Number };

  connect() {
    this.show();
  }

  previous() {
    this.indexValue = Math.max(this.indexValue - 1, 0);
    this.show();
  }

  next() {
    this.indexValue = Math.min(this.indexValue + 1, this.pageTargets.length - 1);
    this.show();
  }

  show() {
    this.pageTargets.forEach((page, index) => {
      page.classList.toggle("hidden", index !== this.indexValue);
    });
    this.previousTarget.disabled = this.indexValue === 0;
    this.nextTarget.disabled = this.indexValue === this.pageTargets.length - 1;
    this.positionTarget.textContent = `${this.indexValue + 1} / ${this.pageTargets.length}`;
  }
}
