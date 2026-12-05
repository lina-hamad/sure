import { Controller } from "@hotwired/stimulus";

// Lets the Calculate Zakat form go out once. Turbo disables the button only
// after the request starts, so presses in the same instant would all go out;
// this stops every press after the first at once, until the request ends.
export default class extends Controller {
  guard(event) {
    if (this.busy) {
      event.preventDefault();
      event.stopImmediatePropagation();
      return;
    }
    this.busy = true;
  }

  reset() {
    this.busy = false;
  }
}
